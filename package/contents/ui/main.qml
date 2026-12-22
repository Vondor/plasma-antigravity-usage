// SPDX-FileCopyrightText: 2025-2026 izll
// SPDX-FileCopyrightText: 2026 Fabian Drywa
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as Plasma5Support
import "usageparser.js" as UsageParser

PlasmoidItem {
    id: root

    // Public data-layer contract consumed by CompactView (M1.3) and FullView (M1.4).
    property var primaryPool: null
    property var extraPools: []
    property var allPools: []
    property var trendHistory: []
    property bool hasData: false
    property bool isLoading: false
    property string lastFetchedAt: ""
    property double lastSuccessMs: 0
    property string dataSourceLabel: ""
    property string errorCode: ""
    property string errorMessage: ""
    property bool isStale: false
    property double nowTick: Date.now()

    // Configuration accessors with safe defaults matching main.xml.
    readonly property string dataSourceMode: (Plasmoid.configuration.dataSourceMode || "agy") === "snapshot"
        ? "snapshot"
        : "agy"
    readonly property string configuredSnapshotPath: (Plasmoid.configuration.snapshotPath || "").trim()
    readonly property bool autoRefreshEnabled: Plasmoid.configuration.autoRefreshEnabled === true
    readonly property int refreshIntervalMinutes: Math.max(5, Math.min(120, Number(Plasmoid.configuration.refreshIntervalMinutes) || 15))
    readonly property bool showRemaining: Plasmoid.configuration.showRemaining !== false
    readonly property double staleThresholdMs: Math.max(root.refreshIntervalMinutes, 15) * 60000 * 3

    // Internal cache tracking state.
    property bool cacheInitialized: false
    property string lastSavedUsageJson: ""
    property string lastSavedHistoryJson: ""

    // Helper for POSIX-safe shell quoting of a configured filesystem path.
    function shQuotePath(pathStr) {
        var quoted = function(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
        if (pathStr === "~") {
            return "\"$HOME\""
        }
        if (pathStr.indexOf("~/") === 0) {
            return "\"$HOME\"" + quoted(pathStr.substring(1))
        }
        return quoted(pathStr)
    }

    // Strictly constant DataSource commands (D-009 guardrail #1):
    // never interpolate timestamps or per-call arguments into executable source names.
    readonly property string fetchScriptPath: Qt.resolvedUrl("../scripts/fetch_usage.sh").toString().replace(/^file:\/\//, "")
    readonly property string fetchAgyCmd: "sh " + shQuotePath(root.fetchScriptPath) + " --mode agy"
    readonly property string fetchSnapshotCmd: root.configuredSnapshotPath !== ""
        ? "env SNAPSHOT_FILE=" + shQuotePath(root.configuredSnapshotPath) + " sh " + shQuotePath(root.fetchScriptPath) + " --mode snapshot"
        : "sh " + shQuotePath(root.fetchScriptPath) + " --mode snapshot"
    readonly property string activeFetchCmd: root.dataSourceMode === "snapshot"
        ? root.fetchSnapshotCmd
        : root.fetchAgyCmd

    // Shared in-widget translations instance for panel, popup, and tooltip text.
    // qmllint disable
    Translations {
    // qmllint enable
        id: trans
        currentLanguage: Plasmoid.configuration.language || "auto"
    }

    readonly property var translations: trans

    function tr(text, params) {
        return trans.tr(text, params)
    }

    // Lazy Loader for optional QtQuick.LocalStorage (D-009 guardrail #3).
    // qmllint disable
    Loader {
    // qmllint enable
        id: cacheLoader
        source: Qt.resolvedUrl("CacheStore.qml")
        onStatusChanged: {
            if (status === Loader.Ready && item) {
                item.dbName = "AntigravityUsageWidget"
                if (!root.cacheInitialized) {
                    root.loadCache()
                }
            } else if (status === Loader.Error) {
                if (!root.cacheInitialized) {
                    root.loadCache()
                }
            }
        }
    }

    function dropConfigFallbackCache() {
        if ((Plasmoid.configuration.usageCache || "") !== "") {
            Plasmoid.configuration.usageCache = ""
        }
        if ((Plasmoid.configuration.historyCache || "") !== "") {
            Plasmoid.configuration.historyCache = ""
        }
    }

    function updateStaleState() {
        if (root.lastSuccessMs > 0) {
            root.isStale = (root.nowTick - root.lastSuccessMs) > root.staleThresholdMs
        } else {
            root.isStale = false
        }
    }

    function applyParsedUsage(parsed, recordTrend) {
        root.primaryPool = parsed.primaryPool
        root.extraPools = parsed.extraPools
        root.allPools = parsed.allPools
        root.hasData = parsed.primaryPool !== null
        root.dataSourceLabel = parsed.source || root.dataSourceMode
        root.lastFetchedAt = parsed.fetchedAt || new Date().toISOString()

        var parsedMs = Date.parse(root.lastFetchedAt)
        root.lastSuccessMs = isFinite(parsedMs) && parsedMs > 0 ? parsedMs : Date.now()
        root.nowTick = Date.now()
        root.errorCode = ""
        root.errorMessage = ""
        root.updateStaleState()

        if (recordTrend && root.primaryPool) {
            root.trendHistory = UsageParser.appendTrendPoint(
                root.trendHistory,
                root.lastFetchedAt,
                root.primaryPool.fiveHourRemainingPct,
                root.primaryPool.weeklyRemainingPct
            )
        }
    }

    function loadCache() {
        root.cacheInitialized = true

        // Read the Loader directly: a property bound to its status is not updated yet
        // when onStatusChanged calls this function, which skipped the saved cache.
        var store = cacheLoader.item
        var usageRaw = ""
        var historyRaw = ""
        var loadedFromSqlite = false

        if (store) {
            usageRaw = store.read("usageCache") || ""
            historyRaw = store.read("historyCache") || ""
            loadedFromSqlite = usageRaw.length > 0 || historyRaw.length > 0
        }

        if (usageRaw.length === 0) {
            usageRaw = Plasmoid.configuration.usageCache || ""
            if (usageRaw.length > 0) {
                root.lastSavedUsageJson = usageRaw
            }
        }
        if (historyRaw.length === 0) {
            historyRaw = Plasmoid.configuration.historyCache || ""
            if (historyRaw.length > 0) {
                root.lastSavedHistoryJson = historyRaw
            }
        }

        if (historyRaw.length > 0) {
            root.trendHistory = UsageParser.parseHistoryJson(historyRaw)
        }

        if (usageRaw.length > 0) {
            var parsed = UsageParser.parseUsagePayload(usageRaw)
            if (parsed.ok) {
                root.applyParsedUsage(parsed, false)
            }
        }

        if (loadedFromSqlite) {
            root.dropConfigFallbackCache()
        }
    }

    function saveCache(rawUsageJson) {
        var historyJson = UsageParser.serializeHistoryJson(root.trendHistory)
        var usageJson = typeof rawUsageJson === "string" ? rawUsageJson : ""

        var store = cacheLoader.item
        if (store) {
            var usageOk = usageJson === "" || store.write("usageCache", usageJson)
            var historyOk = store.write("historyCache", historyJson)
            if (usageOk && historyOk) {
                root.dropConfigFallbackCache()
                return
            }
        }

        // Hidden KConfigXT fallback when QtQuick.LocalStorage is unavailable.
        if (usageJson !== "" && usageJson !== root.lastSavedUsageJson) {
            Plasmoid.configuration.usageCache = usageJson
            root.lastSavedUsageJson = usageJson
        }
        if (historyJson !== root.lastSavedHistoryJson) {
            Plasmoid.configuration.historyCache = historyJson
            root.lastSavedHistoryJson = historyJson
        }
    }

    function handleFetchOutput(stdoutText, stderrText, exitCode) {
        root.isLoading = false
        root.nowTick = Date.now()

        if (stdoutText.length > 0) {
            var parsed = UsageParser.parseUsagePayload(stdoutText)
            if (parsed.ok) {
                root.applyParsedUsage(parsed, true)
                root.saveCache(stdoutText)
                return
            }
            // Surface structured error from JSON payload when present.
            if (parsed.errorCode !== "invalid_json" || exitCode === 0) {
                root.errorCode = parsed.errorCode
                root.errorMessage = parsed.errorMessage
                root.updateStaleState()
                return
            }
        }

        if (exitCode !== 0) {
            root.errorCode = "fetch_failed"
            root.errorMessage = stderrText !== ""
                ? stderrText
                : ("Fetcher exited with status " + exitCode)
        } else {
            root.errorCode = "empty_output"
            root.errorMessage = "No usage data returned"
        }
        root.updateStaleState()
    }

    // Executable DataSource running strictly constant fetcher commands.
    // qmllint disable
    Plasma5Support.DataSource {
    // qmllint enable
        id: usageFetcher
        engine: "executable"
        connectedSources: []

        onNewData: function(sourceName, data) {
            disconnectSource(sourceName)
            var stdoutText = (data["stdout"] || "").trim()
            var stderrText = (data["stderr"] || "").trim()
            var exitCode = data["exit code"] !== undefined ? Number(data["exit code"]) : 0
            root.handleFetchOutput(stdoutText, stderrText, exitCode)
        }
    }

    function refreshUsage() {
        if (root.isLoading) {
            return
        }
        var cmd = root.activeFetchCmd
        if (!cmd) {
            root.errorCode = "missing_fetcher"
            root.errorMessage = "Unable to locate fetch_usage.sh"
            return
        }
        root.isLoading = true
        root.errorCode = ""
        root.errorMessage = ""
        usageFetcher.disconnectSource(cmd)
        usageFetcher.connectSource(cmd)
    }

    // Convenience formatting helpers for views.
    function displayPct(remainingPct) {
        return UsageParser.displayPct(remainingPct, root.showRemaining)
    }

    function formatResetCountdown(isoStr) {
        return UsageParser.formatResetCountdown(isoStr, root.nowTick)
    }

    function formatRelativeAge(isoStr) {
        return UsageParser.formatRelativeAge(isoStr, root.nowTick)
    }

    function elapsedWindowPct(resetIsoStr, windowMs) {
        return UsageParser.elapsedWindowPct(resetIsoStr, windowMs, root.nowTick)
    }

    // Optional auto-refresh timer; off by default per D-005 (manual on-click refresh).
    // qmllint disable
    Timer {
    // qmllint enable
        id: autoRefreshTimer
        interval: root.refreshIntervalMinutes * 60000
        running: root.autoRefreshEnabled
        repeat: true
        onTriggered: root.refreshUsage()
    }

    // Local UI clock for countdowns, relative age, and stale indicator.
    // qmllint disable
    Timer {
    // qmllint enable
        id: clockTimer
        interval: 30000
        running: true
        repeat: true
        onTriggered: {
            root.nowTick = Date.now()
            root.updateStaleState()
        }
    }

    Component.onCompleted: {
        if (!root.cacheInitialized) {
            root.loadCache()
        }
        // Respect D-005 manual-only default: fetch automatically on startup only if opted in.
        if (root.autoRefreshEnabled) {
            root.refreshUsage()
        }
    }

    compactRepresentation: CompactView {
        rootItem: root
        tr: function(k, p) {
            return root.tr(k, p)
        }
    }

    fullRepresentation: FullView {
        rootItem: root
        // Not "trans: trans": inside FullView that name is its own property (binding loop).
        trans: root.translations
    }

    toolTipMainText: root.tr("Antigravity Usage")
    toolTipSubText: {
        var ver = trans.version
        if (root.hasData && root.primaryPool) {
            var fivePct = root.displayPct(root.primaryPool.fiveHourRemainingPct)
            var weekPct = root.displayPct(root.primaryPool.weeklyRemainingPct)
            var labelSuffix = " " + root.tr(root.showRemaining ? "left" : "used")
            var poolName = root.primaryPool.label === "Gemini Models"
                ? root.tr("Gemini Models")
                : root.primaryPool.label
            var summary = poolName
                + " — " + root.tr("5h") + ": " + (fivePct !== null ? Math.round(fivePct) + "%" + labelSuffix : "--")
                + " | " + root.tr("7d") + ": " + (weekPct !== null ? Math.round(weekPct) + "%" + labelSuffix : "--")
            return ver >= 0 ? summary : summary
        }
        if (root.errorCode !== "") {
            return ver >= 0 ? trans.errorTitle(root.errorCode) : root.errorMessage
        }
        if (root.errorMessage !== "") {
            return root.errorMessage
        }
        return ver >= 0 ? root.tr("Click to open and refresh Gemini quota usage") : ""
    }
}
