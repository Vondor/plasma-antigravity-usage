// SPDX-FileCopyrightText: 2025 izll
// SPDX-FileCopyrightText: 2026 Hody
// SPDX-FileCopyrightText: 2026 Fabian Drywa
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import "usageparser.js" as UsageParser

// Plasma 6 popup view for Google Antigravity / Gemini quota usage.
//
// Layout-loop safety (AGENTS.md D-009 guardrail #4):
// - Width flows strictly top-down: scrollContent.width === cardFlickable.width and NEVER
//   subtracts scrollbar visibility.
// - Height flows strictly bottom-up: every card uses a top-anchored Column whose
//   implicitHeight determines the card's implicitHeight without parent.height feedback.
// - Uses pure QtQuick Item/Column/Row/anchors internally so qmllint passes cleanly on
//   both Qt 6.4 and Qt 6.6+ while exposing Layout.* hints on the root Item for Plasma.
Item {
    id: full
    clip: true

    property var rootItem: null
    property var trans: null

    // Data bindings from main.qml's PlasmoidItem root with safe standalone fallbacks.
    readonly property var primaryPool: full.rootItem ? full.rootItem.primaryPool : null
    readonly property var extraPools: full.rootItem && Array.isArray(full.rootItem.extraPools) ? full.rootItem.extraPools : []
    readonly property var trendHistory: full.rootItem && Array.isArray(full.rootItem.trendHistory) ? full.rootItem.trendHistory : []
    readonly property bool hasData: full.rootItem ? Boolean(full.rootItem.hasData) : (full.primaryPool !== null)
    readonly property bool isLoading: full.rootItem ? Boolean(full.rootItem.isLoading) : false
    readonly property bool isStale: full.rootItem ? Boolean(full.rootItem.isStale) : false
    readonly property string errorCode: full.rootItem ? (full.rootItem.errorCode || "") : ""
    readonly property string errorMessage: full.rootItem ? (full.rootItem.errorMessage || "") : ""
    readonly property string dataSourceLabel: full.rootItem ? (full.rootItem.dataSourceLabel || "") : ""
    readonly property double lastSuccessMs: full.rootItem ? Number(full.rootItem.lastSuccessMs || 0) : 0

    // Configuration properties matching package/contents/config/main.xml.
    readonly property string popupStyle: (Plasmoid.configuration.popupStyle || "card") === "classic"
        ? "classic"
        : "card"
    readonly property bool showRemaining: Plasmoid.configuration.showRemaining !== false
    readonly property bool timeProportionalColors: Plasmoid.configuration.timeProportionalColors !== false
    readonly property bool showExtraPools: Plasmoid.configuration.showExtraPools !== false
    readonly property bool showTrendChart: Plasmoid.configuration.showTrendChart !== false
    readonly property bool showSourceFooter: Plasmoid.configuration.showSourceFooter !== false
    readonly property string dataSourceMode: (Plasmoid.configuration.dataSourceMode || "agy") === "snapshot"
        ? "snapshot"
        : "agy"

    // Reactive clock ticked only while the popup is visible to keep age/countdowns fresh.
    property double localNow: Date.now()
    readonly property double effectiveNow: Math.max(
        full.localNow,
        full.rootItem ? Number(full.rootItem.nowTick || 0) : 0
    )

    Timer {
        interval: 15000
        running: full.visible
        repeat: true
        onTriggered: full.localNow = Date.now()
    }

    onVisibleChanged: {
        if (visible) {
            full.localNow = Date.now()
        }
    }

    // Window durations (milliseconds) for elapsed-time pacing calculation.
    readonly property double fiveHourWindowMs: 5 * 60 * 60 * 1000
    readonly property double weeklyWindowMs: 7 * 24 * 60 * 60 * 1000

    readonly property color cardBg: Qt.alpha(Kirigami.Theme.textColor, 0.06)
    readonly property color cardBorder: Qt.alpha(Kirigami.Theme.textColor, 0.12)
    readonly property url widgetIconSource: Qt.resolvedUrl("../icons/antigravity-usage-widget.svg")
    readonly property int cardPad: Kirigami.Units.mediumSpacing
    readonly property int heroRingSize: 72
    readonly property int outerPadH: Kirigami.Units.mediumSpacing
    readonly property int outerPadV: Kirigami.Units.smallSpacing
    readonly property int maxPopupHeight: Kirigami.Units.gridUnit * 34

    // Explicit translation reactivity handle when user switches language live in Settings.
    readonly property int trVersion: full.trans ? full.trans.version : 0

    function t(textKey, params) {
        var ver = full.trVersion
        if (full.trans && typeof full.trans.tr === "function") {
            return ver >= 0 ? full.trans.tr(textKey, params) : textKey
        }
        if (full.rootItem && typeof full.rootItem.tr === "function") {
            return full.rootItem.tr(textKey, params)
        }
        var out = textKey
        if (params && typeof params === "object") {
            for (var key in params) {
                out = out.split("{" + key + "}").join(String(params[key]))
            }
        }
        return out
    }

    function errTitle(code) {
        var ver = full.trVersion
        if (full.trans && typeof full.trans.errorTitle === "function") {
            return ver >= 0 ? full.trans.errorTitle(code) : code
        }
        return code || full.t("Refresh failed")
    }

    function errDetail(code) {
        var ver = full.trVersion
        if (full.trans && typeof full.trans.errorDetail === "function") {
            return ver >= 0 ? full.trans.errorDetail(code) : ""
        }
        return full.errorMessage
    }

    function formatUnit(amount, unitKey) {
        var unit = full.t(unitKey)
        return unit.length > 1 ? (amount + " " + unit) : (amount + unit)
    }

    function formatCountdown(isoStr) {
        if (typeof isoStr !== "string" || isoStr.trim() === "") {
            return ""
        }
        var targetMs = Date.parse(isoStr.trim())
        if (!isFinite(targetMs)) {
            return ""
        }
        var diff = targetMs - full.effectiveNow
        if (diff <= 0) {
            return ""
        }
        if (diff < 60000) {
            return "< " + full.formatUnit(1, "m")
        }
        var totalMinutes = Math.floor(diff / 60000)
        var totalHours = Math.floor(totalMinutes / 60)
        if (totalHours >= 24) {
            var days = Math.floor(totalHours / 24)
            var remHours = totalHours % 24
            return remHours > 0
                ? (full.formatUnit(days, "d") + " " + full.formatUnit(remHours, "h"))
                : full.formatUnit(days, "d")
        }
        if (totalHours > 0) {
            var remMinutes = totalMinutes % 60
            return remMinutes > 0
                ? (full.formatUnit(totalHours, "h") + " " + full.formatUnit(remMinutes, "m"))
                : full.formatUnit(totalHours, "h")
        }
        return full.formatUnit(totalMinutes, "m")
    }

    function formatResetLine(isoStr) {
        var duration = full.formatCountdown(isoStr)
        return duration !== "" ? full.t("Resets in {duration}", { duration: duration }) : ""
    }

    function computeDisplayPct(remainingPct) {
        var val = UsageParser.displayPct(remainingPct, full.showRemaining)
        return val === null ? -1 : val
    }

    function computeElapsedPct(resetIsoStr, windowMs) {
        if (!full.timeProportionalColors || !resetIsoStr) {
            return -1
        }
        return UsageParser.elapsedWindowPct(resetIsoStr, windowMs, full.effectiveNow)
    }

    function triggerRefresh() {
        if (full.rootItem && typeof full.rootItem.refreshUsage === "function") {
            full.rootItem.refreshUsage()
        }
    }

    // Derived metrics for the primary Gemini pool.
    readonly property string primaryPoolTitle: {
        if (!full.primaryPool) {
            return full.t("Gemini Models")
        }
        return full.primaryPool.label === "Gemini Models"
            ? full.t("Gemini Models")
            : full.primaryPool.label
    }
    readonly property real fiveHourPct: full.primaryPool
        ? full.computeDisplayPct(full.primaryPool.fiveHourRemainingPct)
        : -1
    readonly property real weeklyPct: full.primaryPool
        ? full.computeDisplayPct(full.primaryPool.weeklyRemainingPct)
        : -1
    readonly property real fiveHourElapsedPct: (full.primaryPool && full.primaryPool.fiveHourResetAt)
        ? full.computeElapsedPct(full.primaryPool.fiveHourResetAt, full.fiveHourWindowMs)
        : -1
    readonly property real weeklyElapsedPct: (full.primaryPool && full.primaryPool.weeklyResetAt)
        ? full.computeElapsedPct(full.primaryPool.weeklyResetAt, full.weeklyWindowMs)
        : -1
    readonly property string fiveHourResetLine: (full.primaryPool && full.primaryPool.fiveHourResetAt)
        ? full.formatResetLine(full.primaryPool.fiveHourResetAt)
        : ""
    readonly property string weeklyResetLine: (full.primaryPool && full.primaryPool.weeklyResetAt)
        ? full.formatResetLine(full.primaryPool.weeklyResetAt)
        : ""

    // Flattened rows for additional Gemini pools (skips null windows cleanly).
    readonly property var extraPoolRows: {
        var ver = full.trVersion
        var nowMark = full.effectiveNow
        var rows = []
        if (!full.showExtraPools || !Array.isArray(full.extraPools)) {
            return rows
        }
        for (var i = 0; i < full.extraPools.length; i++) {
            var pool = full.extraPools[i]
            if (!pool || typeof pool !== "object") {
                continue
            }
            if (pool.fiveHourRemainingPct !== null && pool.fiveHourRemainingPct !== undefined) {
                var fiveVal = full.computeDisplayPct(pool.fiveHourRemainingPct)
                if (fiveVal >= 0) {
                    rows.push({
                        label: pool.label,
                        windowLabel: full.t("5h"),
                        percentage: fiveVal,
                        elapsedPct: full.computeElapsedPct(pool.fiveHourResetAt, full.fiveHourWindowMs),
                        resetText: full.formatCountdown(pool.fiveHourResetAt)
                    })
                }
            }
            if (pool.weeklyRemainingPct !== null && pool.weeklyRemainingPct !== undefined) {
                var weekVal = full.computeDisplayPct(pool.weeklyRemainingPct)
                if (weekVal >= 0) {
                    rows.push({
                        label: pool.label,
                        windowLabel: full.t("7d"),
                        percentage: weekVal,
                        elapsedPct: full.computeElapsedPct(pool.weeklyResetAt, full.weeklyWindowMs),
                        resetText: full.formatCountdown(pool.weeklyResetAt)
                    })
                }
            }
        }
        return (ver >= 0 && nowMark >= 0) ? rows : rows
    }

    readonly property string activeSourceText: {
        var ver = full.trVersion
        var useSnapshot = full.dataSourceLabel === "snapshot"
            || full.dataSourceLabel === "fixture"
            || (full.dataSourceLabel === "" && full.dataSourceMode === "snapshot")
        var name = useSnapshot ? full.t("Passive local snapshot file") : full.t("Official agy CLI")
        return ver >= 0 ? name : name
    }

    readonly property string relativeUpdatedText: {
        var ver = full.trVersion
        if (full.lastSuccessMs <= 0) {
            return ver >= 0 ? full.t("Manual refresh") : ""
        }
        var diff = Math.max(0, full.effectiveNow - full.lastSuccessMs)
        if (diff < 60000) {
            return full.t("Updated:") + " " + full.t("just now")
        }
        var minutes = Math.floor(diff / 60000)
        var duration
        if (minutes < 60) {
            duration = full.formatUnit(minutes, "m")
        } else if (minutes < 1440) {
            var hours = Math.floor(minutes / 60)
            var remMin = minutes % 60
            duration = remMin > 0
                ? (full.formatUnit(hours, "h") + " " + full.formatUnit(remMin, "m"))
                : full.formatUnit(hours, "h")
        } else {
            var days = Math.floor(minutes / 1440)
            duration = full.formatUnit(days, "d")
        }
        return full.t("Updated {duration} ago", { duration: duration })
    }

    // Bottom-up height calculation derived strictly from concrete children (zero layout loop).
    readonly property int naturalHeight: headerRow.implicitHeight
        + Kirigami.Units.smallSpacing
        + scrollContent.implicitHeight
        + (footerBlock.visible ? (footerBlock.implicitHeight + Kirigami.Units.smallSpacing) : 0)
        + full.outerPadV * 2

    implicitWidth: Kirigami.Units.gridUnit * 22
    implicitHeight: Math.min(full.maxPopupHeight, Math.max(Kirigami.Units.gridUnit * 10, full.naturalHeight))

    Layout.minimumWidth: Kirigami.Units.gridUnit * 20
    Layout.preferredWidth: Kirigami.Units.gridUnit * 22
    Layout.minimumHeight: Math.min(Kirigami.Units.gridUnit * 12, full.implicitHeight)
    Layout.preferredHeight: full.implicitHeight

    Item {
        id: mainArea
        anchors.fill: parent
        anchors.leftMargin: full.outerPadH
        anchors.rightMargin: full.outerPadH
        anchors.topMargin: full.outerPadV
        anchors.bottomMargin: full.outerPadV

        // ===== Header =====
        Item {
            id: headerRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            implicitHeight: Math.max(
                headerIcon.height,
                headerTitle.implicitHeight,
                headerActions.implicitHeight
            )
            height: implicitHeight

            Image {
                id: headerIcon
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: Kirigami.Units.iconSizes.smallMedium
                height: Kirigami.Units.iconSizes.smallMedium
                source: full.widgetIconSource
                sourceSize: Qt.size(Kirigami.Units.iconSizes.smallMedium * 2, Kirigami.Units.iconSizes.smallMedium * 2)
                fillMode: Image.PreserveAspectFit
                smooth: true
            }

            Row {
                id: headerActions
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Kirigami.Units.smallSpacing

                Rectangle {
                    id: staleBadge
                    visible: full.isStale
                    anchors.verticalCenter: parent.verticalCenter
                    width: staleBadgeLabel.implicitWidth + Kirigami.Units.mediumSpacing * 2
                    height: staleBadgeLabel.implicitHeight + Kirigami.Units.smallSpacing
                    radius: height / 2
                    color: Qt.alpha(Kirigami.Theme.neutralTextColor, 0.18)
                    border.color: Qt.alpha(Kirigami.Theme.neutralTextColor, 0.45)
                    border.width: 1

                    PlasmaComponents.Label {
                        id: staleBadgeLabel
                        anchors.centerIn: parent
                        text: full.t("Stale")
                        textFormat: Text.PlainText
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        font.bold: true
                        color: Kirigami.Theme.neutralTextColor
                    }
                }

                PlasmaComponents.ToolButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon.name: "view-refresh"
                    text: full.isLoading ? full.t("Refreshing...") : full.t("Refresh")
                    enabled: !full.isLoading
                    onClicked: full.triggerRefresh()
                }
            }

            PlasmaComponents.Label {
                id: headerTitle
                anchors.left: headerIcon.right
                anchors.leftMargin: Kirigami.Units.smallSpacing
                anchors.right: headerActions.left
                anchors.rightMargin: Kirigami.Units.smallSpacing
                anchors.verticalCenter: parent.verticalCenter
                text: full.t("Antigravity Usage")
                textFormat: Text.PlainText
                font.bold: true
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
                elide: Text.ElideRight
            }
        }

        // ===== Footer (anchored to bottom when visible) =====
        Column {
            id: footerBlock
            visible: full.showSourceFooter
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            spacing: Kirigami.Units.smallSpacing

            Rectangle {
                width: footerBlock.width
                height: 1
                color: full.cardBorder
            }

            Item {
                id: footerRow
                width: footerBlock.width
                implicitHeight: Math.max(footerTextCol.implicitHeight, footerRefreshBtn.implicitHeight)
                height: implicitHeight

                PlasmaComponents.ToolButton {
                    id: footerRefreshBtn
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    icon.name: "view-refresh"
                    enabled: !full.isLoading
                    Accessible.name: full.t("Refresh")
                    PlasmaComponents.ToolTip.visible: hovered
                    PlasmaComponents.ToolTip.text: full.isLoading ? full.t("Refreshing...") : full.t("Refresh")
                    onClicked: full.triggerRefresh()
                }

                Column {
                    id: footerTextCol
                    anchors.left: parent.left
                    anchors.right: footerRefreshBtn.left
                    anchors.rightMargin: Kirigami.Units.smallSpacing
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1

                    PlasmaComponents.Label {
                        width: footerTextCol.width
                        text: full.t("Source:") + " " + full.activeSourceText
                        textFormat: Text.PlainText
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        opacity: 0.72
                        elide: Text.ElideRight
                    }

                    PlasmaComponents.Label {
                        width: footerTextCol.width
                        text: full.relativeUpdatedText
                        textFormat: Text.PlainText
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        opacity: 0.62
                        elide: Text.ElideRight
                    }
                }
            }
        }

        // ===== Scrollable body =====
        Flickable {
            id: cardFlickable
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: headerRow.bottom
            anchors.topMargin: Kirigami.Units.smallSpacing
            anchors.bottom: footerBlock.visible ? footerBlock.top : parent.bottom
            anchors.bottomMargin: footerBlock.visible ? Kirigami.Units.smallSpacing : 0
            contentWidth: cardFlickable.width
            contentHeight: scrollContent.implicitHeight
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds

            PlasmaComponents.ScrollBar.vertical: PlasmaComponents.ScrollBar {
                policy: cardFlickable.contentHeight > cardFlickable.height
                    ? PlasmaComponents.ScrollBar.AsNeeded
                    : PlasmaComponents.ScrollBar.AlwaysOff
            }

            Column {
                id: scrollContent
                // Strictly constant top-down width (never coupled to scrollbar visibility).
                width: cardFlickable.width
                spacing: Kirigami.Units.smallSpacing

                // ----- Plain-language Error Banner (zero dead ends) -----
                Rectangle {
                    visible: full.errorCode !== ""
                    width: scrollContent.width
                    implicitHeight: errorInner.implicitHeight + full.cardPad * 2
                    height: implicitHeight
                    radius: Kirigami.Units.cornerRadius
                    color: Qt.alpha(Kirigami.Theme.negativeTextColor, 0.12)
                    border.color: Qt.alpha(Kirigami.Theme.negativeTextColor, 0.35)
                    border.width: 1

                    Column {
                        id: errorInner
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: full.cardPad
                        spacing: Kirigami.Units.smallSpacing

                        PlasmaComponents.Label {
                            width: errorInner.width
                            text: full.errTitle(full.errorCode)
                            textFormat: Text.PlainText
                            font.bold: true
                            color: Kirigami.Theme.negativeTextColor
                            wrapMode: Text.WordWrap
                        }

                        PlasmaComponents.Label {
                            width: errorInner.width
                            text: full.errDetail(full.errorCode)
                            textFormat: Text.PlainText
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            color: Kirigami.Theme.textColor
                            wrapMode: Text.WordWrap
                        }

                        PlasmaComponents.Label {
                            visible: full.hasData
                            width: errorInner.width
                            text: full.t("Showing cached data")
                            textFormat: Text.PlainText
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            font.italic: true
                            opacity: 0.72
                            wrapMode: Text.WordWrap
                        }

                        PlasmaComponents.Button {
                            icon.name: "view-refresh"
                            text: full.isLoading ? full.t("Refreshing...") : full.t("Refresh")
                            enabled: !full.isLoading
                            onClicked: full.triggerRefresh()
                        }
                    }
                }

                // ----- Initial Loading State (first refresh before data arrives) -----
                Rectangle {
                    visible: !full.hasData && full.isLoading && full.errorCode === ""
                    width: scrollContent.width
                    implicitHeight: loadingInner.implicitHeight + Kirigami.Units.largeSpacing * 2
                    height: implicitHeight
                    radius: Kirigami.Units.cornerRadius
                    color: full.cardBg
                    border.color: full.cardBorder
                    border.width: 1

                    Column {
                        id: loadingInner
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Kirigami.Units.largeSpacing
                        spacing: Kirigami.Units.smallSpacing

                        PlasmaComponents.BusyIndicator {
                            anchors.horizontalCenter: parent.horizontalCenter
                            running: parent.visible
                        }

                        PlasmaComponents.Label {
                            width: loadingInner.width
                            horizontalAlignment: Text.AlignHCenter
                            text: full.t("Loading...")
                            textFormat: Text.PlainText
                            opacity: 0.75
                        }
                    }
                }

                // ----- Empty State -----
                Rectangle {
                    visible: !full.hasData && !full.isLoading && full.errorCode === ""
                    width: scrollContent.width
                    implicitHeight: emptyInner.implicitHeight + Kirigami.Units.largeSpacing * 2
                    height: implicitHeight
                    radius: Kirigami.Units.cornerRadius
                    color: full.cardBg
                    border.color: full.cardBorder
                    border.width: 1

                    Column {
                        id: emptyInner
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Kirigami.Units.largeSpacing
                        spacing: Kirigami.Units.smallSpacing

                        PlasmaComponents.Label {
                            width: emptyInner.width
                            horizontalAlignment: Text.AlignHCenter
                            text: full.t("No quota data yet")
                            textFormat: Text.PlainText
                            font.bold: true
                            wrapMode: Text.WordWrap
                        }

                        PlasmaComponents.Label {
                            width: emptyInner.width
                            horizontalAlignment: Text.AlignHCenter
                            text: full.t("Click Refresh to load Gemini quota usage.")
                            textFormat: Text.PlainText
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            opacity: 0.75
                            wrapMode: Text.WordWrap
                        }

                        PlasmaComponents.Button {
                            anchors.horizontalCenter: parent.horizontalCenter
                            icon.name: "view-refresh"
                            text: full.t("Refresh")
                            onClicked: full.triggerRefresh()
                        }
                    }
                }

                // ----- Primary Pool: Card Style (dual hero UsageRings) -----
                Column {
                    visible: full.primaryPool !== null && full.popupStyle === "card"
                    width: scrollContent.width
                    spacing: Kirigami.Units.smallSpacing

                    Item {
                        width: parent.width
                        implicitHeight: Math.max(cardSectionTitle.implicitHeight, cardSectionMode.implicitHeight)
                        height: implicitHeight

                        PlasmaComponents.Label {
                            id: cardSectionMode
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: full.t(full.showRemaining ? "remaining" : "used")
                            textFormat: Text.PlainText
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            opacity: 0.58
                        }

                        PlasmaComponents.Label {
                            id: cardSectionTitle
                            anchors.left: parent.left
                            anchors.right: cardSectionMode.left
                            anchors.rightMargin: Kirigami.Units.smallSpacing
                            anchors.verticalCenter: parent.verticalCenter
                            text: full.primaryPoolTitle
                            textFormat: Text.PlainText
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            font.capitalization: Font.AllUppercase
                            font.letterSpacing: 0.8
                            font.bold: true
                            opacity: 0.65
                            elide: Text.ElideRight
                        }
                    }

                    Row {
                        id: heroCardsRow
                        width: parent.width
                        spacing: Kirigami.Units.smallSpacing

                        readonly property real cardWidth: Math.max(80, Math.floor((width - spacing) / 2))
                        readonly property real equalCardHeight: Math.max(fiveHourHeroCol.implicitHeight, weeklyHeroCol.implicitHeight)
                            + full.cardPad * 2

                        // 5-Hour Window Hero Card
                        Rectangle {
                            width: heroCardsRow.cardWidth
                            height: heroCardsRow.equalCardHeight
                            radius: Kirigami.Units.cornerRadius
                            color: full.cardBg
                            border.color: full.cardBorder
                            border.width: 1

                            Column {
                                id: fiveHourHeroCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: full.cardPad
                                spacing: Kirigami.Units.smallSpacing

                                UsageRing {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: full.heroRingSize
                                    height: full.heroRingSize
                                    percentage: full.fiveHourPct
                                    showRemaining: full.showRemaining
                                    timeProportionalColors: full.timeProportionalColors
                                    elapsedPct: full.fiveHourElapsedPct
                                    showPercentSign: true
                                    lineWidth: 6
                                    fontScale: 0.24
                                    subtitle: full.fiveHourPct >= 0 ? full.t(full.showRemaining ? "left" : "used") : ""
                                }

                                PlasmaComponents.Label {
                                    width: fiveHourHeroCol.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: full.t("5-Hour Window")
                                    textFormat: Text.PlainText
                                    font.bold: true
                                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                                    elide: Text.ElideRight
                                }

                                PlasmaComponents.Label {
                                    width: fiveHourHeroCol.width
                                    horizontalAlignment: Text.AlignHCenter
                                    visible: text !== ""
                                    text: full.fiveHourResetLine !== ""
                                        ? full.fiveHourResetLine
                                        : (full.fiveHourPct < 0 ? full.t("Not available") : "")
                                    textFormat: Text.PlainText
                                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                                    opacity: 0.7
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        // Weekly Window Hero Card
                        Rectangle {
                            width: Math.max(80, heroCardsRow.width - heroCardsRow.cardWidth - heroCardsRow.spacing)
                            height: heroCardsRow.equalCardHeight
                            radius: Kirigami.Units.cornerRadius
                            color: full.cardBg
                            border.color: full.cardBorder
                            border.width: 1

                            Column {
                                id: weeklyHeroCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: full.cardPad
                                spacing: Kirigami.Units.smallSpacing

                                UsageRing {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: full.heroRingSize
                                    height: full.heroRingSize
                                    percentage: full.weeklyPct
                                    showRemaining: full.showRemaining
                                    timeProportionalColors: full.timeProportionalColors
                                    elapsedPct: full.weeklyElapsedPct
                                    showPercentSign: true
                                    lineWidth: 6
                                    fontScale: 0.24
                                    subtitle: full.weeklyPct >= 0 ? full.t(full.showRemaining ? "left" : "used") : ""
                                }

                                PlasmaComponents.Label {
                                    width: weeklyHeroCol.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: full.t("Weekly Window")
                                    textFormat: Text.PlainText
                                    font.bold: true
                                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                                    elide: Text.ElideRight
                                }

                                PlasmaComponents.Label {
                                    width: weeklyHeroCol.width
                                    horizontalAlignment: Text.AlignHCenter
                                    visible: text !== ""
                                    text: full.weeklyResetLine !== ""
                                        ? full.weeklyResetLine
                                        : (full.weeklyPct < 0 ? full.t("Not available") : "")
                                    textFormat: Text.PlainText
                                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                                    opacity: 0.7
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }

                // ----- Primary Pool: Classic Style (compact ModelRow bars) -----
                Rectangle {
                    visible: full.primaryPool !== null && full.popupStyle === "classic"
                    width: scrollContent.width
                    implicitHeight: classicInner.implicitHeight + full.cardPad * 2
                    height: implicitHeight
                    radius: Kirigami.Units.cornerRadius
                    color: full.cardBg
                    border.color: full.cardBorder
                    border.width: 1

                    Column {
                        id: classicInner
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: full.cardPad
                        spacing: Kirigami.Units.mediumSpacing

                        Item {
                            width: classicInner.width
                            implicitHeight: Math.max(classicSectionTitle.implicitHeight, classicSectionMode.implicitHeight)
                            height: implicitHeight

                            PlasmaComponents.Label {
                                id: classicSectionMode
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: full.t(full.showRemaining ? "remaining" : "used")
                                textFormat: Text.PlainText
                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                opacity: 0.58
                            }

                            PlasmaComponents.Label {
                                id: classicSectionTitle
                                anchors.left: parent.left
                                anchors.right: classicSectionMode.left
                                anchors.rightMargin: Kirigami.Units.smallSpacing
                                anchors.verticalCenter: parent.verticalCenter
                                text: full.primaryPoolTitle
                                textFormat: Text.PlainText
                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                font.capitalization: Font.AllUppercase
                                font.letterSpacing: 0.8
                                font.bold: true
                                opacity: 0.65
                                elide: Text.ElideRight
                            }
                        }

                        ModelRow {
                            width: classicInner.width
                            label: full.t("5-Hour Window")
                            windowLabel: full.t("5h")
                            percentage: full.fiveHourPct
                            resetText: full.fiveHourResetLine
                            showRemaining: full.showRemaining
                            timeProportionalColors: full.timeProportionalColors
                            elapsedPct: full.fiveHourElapsedPct
                            barHeight: 7
                        }

                        ModelRow {
                            width: classicInner.width
                            label: full.t("Weekly Window")
                            windowLabel: full.t("7d")
                            percentage: full.weeklyPct
                            resetText: full.weeklyResetLine
                            showRemaining: full.showRemaining
                            timeProportionalColors: full.timeProportionalColors
                            elapsedPct: full.weeklyElapsedPct
                            barHeight: 7
                        }
                    }
                }

                // ----- Other Gemini Pools (e.g. Gemini 4 Argon) -----
                Rectangle {
                    visible: full.showExtraPools && full.extraPoolRows.length > 0
                    width: scrollContent.width
                    implicitHeight: extraInner.implicitHeight + full.cardPad * 2
                    height: implicitHeight
                    radius: Kirigami.Units.cornerRadius
                    color: full.cardBg
                    border.color: full.cardBorder
                    border.width: 1

                    Column {
                        id: extraInner
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: full.cardPad
                        spacing: Kirigami.Units.smallSpacing

                        PlasmaComponents.Label {
                            width: extraInner.width
                            text: full.t("Other Gemini Pools")
                            textFormat: Text.PlainText
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            font.capitalization: Font.AllUppercase
                            font.letterSpacing: 0.8
                            font.bold: true
                            opacity: 0.65
                            elide: Text.ElideRight
                        }

                        Repeater {
                            model: full.extraPoolRows

                            delegate: ModelRow {
                                required property var modelData
                                width: extraInner.width
                                label: modelData.label
                                windowLabel: modelData.windowLabel
                                percentage: modelData.percentage
                                resetText: modelData.resetText
                                showRemaining: full.showRemaining
                                timeProportionalColors: full.timeProportionalColors
                                elapsedPct: modelData.elapsedPct
                                barHeight: 6
                            }
                        }
                    }
                }

                // ----- 7-Day Trend Card -----
                Rectangle {
                    visible: full.showTrendChart
                    width: scrollContent.width
                    implicitHeight: trendInner.implicitHeight + full.cardPad * 2
                    height: implicitHeight
                    radius: Kirigami.Units.cornerRadius
                    color: full.cardBg
                    border.color: full.cardBorder
                    border.width: 1

                    Column {
                        id: trendInner
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: full.cardPad
                        spacing: Kirigami.Units.smallSpacing

                        Item {
                            width: trendInner.width
                            implicitHeight: Math.max(trendSectionTitle.implicitHeight, trendSectionMode.implicitHeight)
                            height: implicitHeight

                            PlasmaComponents.Label {
                                id: trendSectionMode
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: full.t(full.showRemaining ? "remaining" : "used")
                                textFormat: Text.PlainText
                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                opacity: 0.58
                            }

                            PlasmaComponents.Label {
                                id: trendSectionTitle
                                anchors.left: parent.left
                                anchors.right: trendSectionMode.left
                                anchors.rightMargin: Kirigami.Units.smallSpacing
                                anchors.verticalCenter: parent.verticalCenter
                                text: full.t("7-Day Trend")
                                textFormat: Text.PlainText
                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                font.capitalization: Font.AllUppercase
                                font.letterSpacing: 0.8
                                font.bold: true
                                opacity: 0.65
                                elide: Text.ElideRight
                            }
                        }

                        TrendChart {
                            width: trendInner.width
                            history: full.trendHistory
                            showRemaining: full.showRemaining
                            tr: function(key, params) {
                                return full.t(key, params)
                            }
                        }
                    }
                }
            }
        }
    }
}
