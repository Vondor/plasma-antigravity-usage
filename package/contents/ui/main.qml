// SPDX-FileCopyrightText: 2025-2026 izll
// SPDX-FileCopyrightText: 2026 Fabian Drywa
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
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
        ? "env ANTIGRAVITY_USAGE_SNAPSHOT=" + shQuotePath(root.configuredSnapshotPath) + " sh " + shQuotePath(root.fetchScriptPath) + " --mode snapshot"
        : "sh " + shQuotePath(root.fetchScriptPath) + " --mode snapshot"
    readonly property string activeFetchCmd: root.dataSourceMode === "snapshot"
        ? root.fetchSnapshotCmd
        : root.fetchAgyCmd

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

    readonly property var cacheStore: cacheLoader.status === Loader.Ready ? cacheLoader.item : null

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

        var usageRaw = ""
        var historyRaw = ""
        var loadedFromSqlite = false

        if (root.cacheStore) {
            usageRaw = root.cacheStore.read("usageCache") || ""
            historyRaw = root.cacheStore.read("historyCache") || ""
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

        if (root.cacheStore) {
            var usageOk = usageJson === "" || root.cacheStore.write("usageCache", usageJson)
            var historyOk = root.cacheStore.write("historyCache", historyJson)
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

    // Minimal M1.2 stub representations (replaced by CompactView in M1.3 and FullView in M1.4).
    compactRepresentation: Item {
        implicitWidth: compactLabel.implicitWidth + Kirigami.Units.smallSpacing * 2
        implicitHeight: compactLabel.implicitHeight + Kirigami.Units.smallSpacing * 2

        PlasmaComponents.Label {
            id: compactLabel
            anchors.centerIn: parent
            text: {
                if (root.isLoading) {
                    return "..."
                }
                if (root.primaryPool && root.primaryPool.fiveHourRemainingPct !== null) {
                    var pct = root.displayPct(root.primaryPool.fiveHourRemainingPct)
                    return pct !== null ? (Math.round(pct) + "%") : "--"
                }
                return "AGY"
            }
            textFormat: Text.PlainText
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.expanded = !root.expanded
        }
    }

    fullRepresentation: Item {
        id: fullStub
        Layout.minimumWidth: Kirigami.Units.gridUnit * 14
        Layout.preferredWidth: Kirigami.Units.gridUnit * 16
        Layout.preferredHeight: stubColumn.implicitHeight + Kirigami.Units.largeSpacing * 2

        Column {
            id: stubColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents.Label {
                width: stubColumn.width
                text: "Antigravity Usage"
                font.bold: true
                textFormat: Text.PlainText
            }

            PlasmaComponents.Label {
                width: stubColumn.width
                visible: root.hasData && root.primaryPool !== null
                text: {
                    if (!root.primaryPool) {
                        return ""
                    }
                    var fivePct = root.displayPct(root.primaryPool.fiveHourRemainingPct)
                    var weekPct = root.displayPct(root.primaryPool.weeklyRemainingPct)
                    var suffix = root.showRemaining ? " remaining" : " used"
                    return root.primaryPool.label + ": 5h "
                        + (fivePct !== null ? Math.round(fivePct) + "%" : "--")
                        + " / 7d "
                        + (weekPct !== null ? Math.round(weekPct) + "%" : "--")
                        + suffix
                }
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
            }

            PlasmaComponents.Label {
                width: stubColumn.width
                visible: !root.hasData && root.errorMessage === ""
                text: "No quota data loaded yet. Click Refresh to fetch Gemini usage."
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
            }

            PlasmaComponents.Label {
                width: stubColumn.width
                visible: root.errorMessage !== ""
                text: root.errorMessage
                color: Kirigami.Theme.negativeTextColor
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
            }

            PlasmaComponents.Label {
                width: stubColumn.width
                visible: root.lastFetchedAt !== ""
                text: "Updated: " + root.formatRelativeAge(root.lastFetchedAt)
                    + (root.dataSourceLabel !== "" ? " (" + root.dataSourceLabel + ")" : "")
                    + (root.isStale ? " [stale]" : "")
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.75
                textFormat: Text.PlainText
            }

            PlasmaComponents.Button {
                text: root.isLoading ? "Refreshing..." : "Refresh"
                enabled: !root.isLoading
                onClicked: root.refreshUsage()
            }
        }
    }

    toolTipMainText: "Antigravity Usage"
    toolTipSubText: {
        if (root.hasData && root.primaryPool) {
            var fivePct = root.displayPct(root.primaryPool.fiveHourRemainingPct)
            var weekPct = root.displayPct(root.primaryPool.weeklyRemainingPct)
            var labelSuffix = root.showRemaining ? " left" : " used"
            return root.primaryPool.label
                + " — 5h: " + (fivePct !== null ? Math.round(fivePct) + "%" + labelSuffix : "--")
                + " | 7d: " + (weekPct !== null ? Math.round(weekPct) + "%" + labelSuffix : "--")
        }
        if (root.errorMessage !== "") {
            return root.errorMessage
        }
        return "Click to open and refresh Gemini quota usage"
    }
}
