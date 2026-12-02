// SPDX-FileCopyrightText: 2025-2026 izll
// SPDX-FileCopyrightText: 2026 Fabian Drywa
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import "usageparser.js" as UsageParser

// Compact panel representation for Google Antigravity / Gemini quota usage.
//
// Adapts izll's horizontal/vertical panel sizing while enforcing AGENTS.md D-009 guardrail #4:
// no child item binds its size to parent.height inside vertical (or horizontal) layouts,
// preventing layout-feedback hangs in plasmashell.
Item {
    id: compact

    // Optional binding to main.qml's PlasmoidItem root (wired in M1.4).
    // All data properties also accept explicit overrides for standalone preview or tests.
    property var rootItem: null
    property var tr: null

    property var primaryPool: rootItem ? rootItem.primaryPool : null
    property bool hasData: rootItem ? Boolean(rootItem.hasData) : (primaryPool !== null)
    property bool isLoading: rootItem ? Boolean(rootItem.isLoading) : false
    property bool isStale: rootItem ? Boolean(rootItem.isStale) : false
    property string errorMessage: rootItem ? (rootItem.errorMessage || "") : ""
    property double nowTick: rootItem ? Number(rootItem.nowTick || 0) : 0

    // Panel configuration with safe defaults matching package/contents/config/main.xml.
    readonly property string panelStyle: {
        var raw = Plasmoid.configuration.panelStyle || "ring"
        return (raw === "text" || raw === "bar" || raw === "ring") ? raw : "ring"
    }
    readonly property real metricsScale: Math.max(50, Math.min(200, Number(Plasmoid.configuration.panelScale) || 100)) / 100.0
    readonly property bool showRemaining: Plasmoid.configuration.showRemaining !== false
    readonly property bool showWindowLabels: Plasmoid.configuration.showWindowLabels !== false
    readonly property string ringCenterMode: {
        var raw = Plasmoid.configuration.ringCenterMode || "percent"
        return (raw === "logo" || raw === "both" || raw === "percent") ? raw : "percent"
    }
    readonly property bool showFiveHourInPanel: Plasmoid.configuration.showFiveHourInPanel !== false
    readonly property bool showWeeklyInPanel: Plasmoid.configuration.showWeeklyInPanel !== false
    readonly property bool timeProportionalColors: Plasmoid.configuration.timeProportionalColors !== false

    readonly property url widgetIconSource: Qt.resolvedUrl("../icons/antigravity-usage-widget.svg")
    readonly property int panelMargin: 4

    // Window durations (milliseconds) for elapsed-time pacing calculation.
    readonly property double fiveHourWindowMs: 5 * 60 * 60 * 1000
    readonly property double weeklyWindowMs: 7 * 24 * 60 * 60 * 1000

    function t(textKey) {
        return typeof compact.tr === "function" ? compact.tr(textKey) : textKey
    }

    function computeDisplayPct(remainingPct) {
        var val = UsageParser.displayPct(remainingPct, compact.showRemaining)
        return val === null ? -1 : val
    }

    function computeElapsedPct(resetIsoStr, windowMs) {
        if (!compact.timeProportionalColors || !resetIsoStr) {
            return -1
        }
        return UsageParser.elapsedWindowPct(resetIsoStr, windowMs, compact.nowTick > 0 ? compact.nowTick : Date.now())
    }

    function pacingColor(displayedPct, elapsedPct) {
        if (!(displayedPct >= 0)) {
            return Kirigami.Theme.disabledTextColor
        }
        var used = compact.showRemaining ? (100 - displayedPct) : displayedPct
        if (!compact.timeProportionalColors || !(elapsedPct >= 0)) {
            if (used < 50) {
                return Kirigami.Theme.positiveTextColor
            }
            if (used < 80) {
                return Kirigami.Theme.neutralTextColor
            }
            return Kirigami.Theme.negativeTextColor
        }
        if (used >= 100 || used > elapsedPct) {
            return Kirigami.Theme.negativeTextColor
        }
        if (used > elapsedPct * 0.75) {
            return Kirigami.Theme.neutralTextColor
        }
        return Kirigami.Theme.positiveTextColor
    }

    function markerFraction(elapsedPct) {
        if (!compact.timeProportionalColors || !(elapsedPct >= 0)) {
            return -1
        }
        var clamped = Math.max(0, Math.min(100, elapsedPct))
        return (compact.showRemaining ? (100 - clamped) : clamped) / 100
    }

    readonly property real fiveHourPct: (primaryPool && primaryPool.fiveHourRemainingPct !== undefined)
        ? computeDisplayPct(primaryPool.fiveHourRemainingPct)
        : -1
    readonly property real weeklyPct: (primaryPool && primaryPool.weeklyRemainingPct !== undefined)
        ? computeDisplayPct(primaryPool.weeklyRemainingPct)
        : -1
    readonly property real fiveHourElapsedPct: (primaryPool && primaryPool.fiveHourResetAt)
        ? computeElapsedPct(primaryPool.fiveHourResetAt, fiveHourWindowMs)
        : -1
    readonly property real weeklyElapsedPct: (primaryPool && primaryPool.weeklyResetAt)
        ? computeElapsedPct(primaryPool.weeklyResetAt, weeklyWindowMs)
        : -1

    readonly property bool showFiveHourMetric: hasData && showFiveHourInPanel
    readonly property bool showWeeklyMetric: hasData && showWeeklyInPanel
    readonly property bool anyMetricVisible: showFiveHourMetric || showWeeklyMetric
    readonly property bool hasError: errorMessage !== ""
    readonly property real metricOpacity: isLoading ? 0.65 : (isStale ? 0.6 : 1.0)

    // Show leading widget icon whenever no metrics are displayed, or in text/bar modes,
    // or in ring mode when the logo is not already embedded inside the ring center.
    readonly property bool showLeadingIcon: !anyMetricVisible
        || panelStyle !== "ring"
        || ringCenterMode === "percent"

    // Panel orientation & thickness cap derived strictly from the panel-fixed axis
    // (height in horizontal panels, width in vertical panels) to avoid layout feedback loops.
    readonly property bool inHorizontalPanel: Plasmoid.formFactor === PlasmaCore.Types.Horizontal
    readonly property bool inVerticalPanel: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property bool isVertical: inVerticalPanel

    readonly property int availableExtent: {
        if (inHorizontalPanel && compact.height > 0) {
            return Math.max(14, Math.floor(compact.height) - 2)
        }
        if (inVerticalPanel && compact.width > 0) {
            return Math.max(14, Math.floor(compact.width) - 4)
        }
        return -1
    }

    function fitted(size) {
        return compact.availableExtent < 0 ? size : Math.min(size, compact.availableExtent)
    }

    readonly property int effectiveIconSize: fitted(Math.round(Kirigami.Units.iconSizes.smallMedium * metricsScale))
    readonly property int ringSize: fitted(Math.round(28 * metricsScale))
    readonly property int ringLineWidth: Math.max(2, Math.round(3 + (ringSize - 28) * 0.06))
    readonly property real ringFontScale: Math.min(0.36, 0.30 + (metricsScale - 1.0) * 0.04)

    readonly property int barWidth: inVerticalPanel
        ? fitted(Math.round(32 * metricsScale))
        : Math.round(32 * metricsScale)
    readonly property int barHeight: inHorizontalPanel
        ? fitted(Math.round(Kirigami.Units.iconSizes.medium * metricsScale))
        : Math.round(Kirigami.Units.iconSizes.medium * metricsScale)
    readonly property int barFontSize: availableExtent < 0
        ? Math.max(8, Math.round(9 * metricsScale))
        : Math.max(7, Math.min(Math.round(9 * metricsScale), Math.round(barHeight * 0.45)))

    readonly property int dotSize: fitted(Math.max(6, Math.round(9 * metricsScale)))
    readonly property int textFontSize: availableExtent < 0
        ? Math.max(8, Math.round(Kirigami.Theme.defaultFont.pixelSize * metricsScale))
        : Math.max(8, Math.min(
            Math.round(Kirigami.Theme.defaultFont.pixelSize * metricsScale),
            Math.max(Kirigami.Theme.smallFont.pixelSize, Math.floor(availableExtent / 1.4))
        ))
    readonly property int windowTagFontSize: Math.max(7, Math.round(textFontSize * 0.78))

    readonly property real contentWidth: usageGrid.implicitWidth + panelMargin * 2
    readonly property real contentHeight: usageGrid.implicitHeight + panelMargin * 2

    implicitWidth: contentWidth
    implicitHeight: contentHeight

    // Bind only the free axis to content size; leave the panel-fixed axis unconstrained (-1).
    Layout.minimumWidth: inVerticalPanel ? Kirigami.Units.iconSizes.smallMedium : contentWidth
    Layout.preferredWidth: inVerticalPanel ? -1 : contentWidth
    Layout.minimumHeight: inHorizontalPanel ? Kirigami.Units.iconSizes.smallMedium : contentHeight
    Layout.preferredHeight: inHorizontalPanel ? -1 : contentHeight

    Accessible.role: Accessible.Button
    Accessible.name: "Antigravity Usage"

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (compact.rootItem) {
                compact.rootItem.expanded = !compact.rootItem.expanded
            }
        }
    }

    Grid {
        id: usageGrid
        anchors.centerIn: parent
        columns: compact.isVertical ? 1 : 12
        columnSpacing: Kirigami.Units.smallSpacing
        rowSpacing: Math.max(2, Math.round(Kirigami.Units.smallSpacing / 2))
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        // Dedicated Antigravity Usage widget icon with error status dot
        Item {
            visible: compact.showLeadingIcon
            width: compact.effectiveIconSize
            height: compact.effectiveIconSize

            Image {
                anchors.fill: parent
                source: compact.widgetIconSource
                sourceSize: Qt.size(Math.max(16, Math.round(width * 2)), Math.max(16, Math.round(height * 2)))
                fillMode: Image.PreserveAspectFit
                smooth: true
                opacity: compact.isLoading ? 0.6 : 1.0
            }

            Rectangle {
                visible: compact.hasError
                width: Math.max(6, Math.round(compact.effectiveIconSize * 0.34))
                height: width
                radius: width / 2
                color: Kirigami.Theme.negativeTextColor
                border.color: Kirigami.Theme.backgroundColor
                border.width: 1
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: -1
                anchors.bottomMargin: -1
            }
        }

        // Compact error indicator when the leading icon is hidden (e.g. logo-in-ring mode)
        PlasmaComponents.Label {
            visible: !compact.showLeadingIcon && compact.hasError
            text: "!"
            textFormat: Text.PlainText
            font.pixelSize: compact.textFontSize
            font.bold: true
            color: Kirigami.Theme.negativeTextColor
        }

        // === RING STYLE ===

        UsageRing {
            visible: compact.panelStyle === "ring" && compact.showFiveHourMetric
            width: compact.ringSize
            height: compact.ringSize
            opacity: compact.metricOpacity
            percentage: compact.fiveHourPct
            showRemaining: compact.showRemaining
            timeProportionalColors: compact.timeProportionalColors
            elapsedPct: compact.fiveHourElapsedPct
            centerMode: compact.ringCenterMode
            centerIconSource: compact.widgetIconSource
            lineWidth: compact.ringLineWidth
            fontScale: compact.ringFontScale
            label: compact.showWindowLabels ? compact.t("5h") : ""
        }

        UsageRing {
            visible: compact.panelStyle === "ring" && compact.showWeeklyMetric
            width: compact.ringSize
            height: compact.ringSize
            opacity: compact.metricOpacity
            percentage: compact.weeklyPct
            showRemaining: compact.showRemaining
            timeProportionalColors: compact.timeProportionalColors
            elapsedPct: compact.weeklyElapsedPct
            centerMode: compact.ringCenterMode
            centerIconSource: compact.widgetIconSource
            lineWidth: compact.ringLineWidth
            fontScale: compact.ringFontScale
            label: compact.showWindowLabels ? compact.t("7d") : ""
        }

        // === TEXT STYLE ===

        Row {
            visible: compact.panelStyle === "text" && compact.showFiveHourMetric
            spacing: Math.max(2, Math.round(Kirigami.Units.smallSpacing / 2))
            opacity: compact.metricOpacity

            Rectangle {
                width: compact.dotSize
                height: compact.dotSize
                radius: width / 2
                anchors.verticalCenter: parent.verticalCenter
                color: compact.pacingColor(compact.fiveHourPct, compact.fiveHourElapsedPct)
            }

            PlasmaComponents.Label {
                visible: compact.showWindowLabels && !compact.isVertical
                anchors.verticalCenter: parent.verticalCenter
                text: compact.t("5h")
                textFormat: Text.PlainText
                font.pixelSize: compact.windowTagFontSize
                opacity: 0.72
            }

            PlasmaComponents.Label {
                anchors.verticalCenter: parent.verticalCenter
                text: compact.fiveHourPct >= 0 ? (Math.round(compact.fiveHourPct) + "%") : compact.t("--")
                textFormat: Text.PlainText
                font.pixelSize: compact.textFontSize
                font.bold: true
                color: compact.fiveHourPct >= 0 && compact.timeProportionalColors
                    ? compact.pacingColor(compact.fiveHourPct, compact.fiveHourElapsedPct)
                    : (compact.fiveHourPct >= 0 ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor)
            }
        }

        PlasmaComponents.Label {
            visible: compact.panelStyle === "text"
                && !compact.isVertical
                && compact.showFiveHourMetric
                && compact.showWeeklyMetric
            text: "|"
            textFormat: Text.PlainText
            font.pixelSize: compact.textFontSize
            opacity: compact.isStale ? 0.3 : 0.45
        }

        Row {
            visible: compact.panelStyle === "text" && compact.showWeeklyMetric
            spacing: Math.max(2, Math.round(Kirigami.Units.smallSpacing / 2))
            opacity: compact.metricOpacity

            Rectangle {
                width: compact.dotSize
                height: compact.dotSize
                radius: width / 2
                anchors.verticalCenter: parent.verticalCenter
                color: compact.pacingColor(compact.weeklyPct, compact.weeklyElapsedPct)
            }

            PlasmaComponents.Label {
                visible: compact.showWindowLabels && !compact.isVertical
                anchors.verticalCenter: parent.verticalCenter
                text: compact.t("7d")
                textFormat: Text.PlainText
                font.pixelSize: compact.windowTagFontSize
                opacity: 0.72
            }

            PlasmaComponents.Label {
                anchors.verticalCenter: parent.verticalCenter
                text: compact.weeklyPct >= 0 ? (Math.round(compact.weeklyPct) + "%") : compact.t("--")
                textFormat: Text.PlainText
                font.pixelSize: compact.textFontSize
                font.bold: true
                color: compact.weeklyPct >= 0 && compact.timeProportionalColors
                    ? compact.pacingColor(compact.weeklyPct, compact.weeklyElapsedPct)
                    : (compact.weeklyPct >= 0 ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor)
            }
        }

        // === BAR STYLE ===

        Item {
            id: fiveHourBarItem
            visible: compact.panelStyle === "bar" && compact.showFiveHourMetric
            width: compact.barWidth
            height: compact.barHeight
            opacity: compact.metricOpacity

            readonly property real markerFrac: compact.markerFraction(compact.fiveHourElapsedPct)

            Rectangle {
                anchors.fill: parent
                radius: 3
                color: Kirigami.Theme.backgroundColor
                border.color: Qt.alpha(Kirigami.Theme.textColor, 0.28)
                border.width: 1

                Rectangle {
                    visible: compact.fiveHourPct > 0
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: 1
                    height: Math.max(1, Math.round((parent.height - 2) * Math.min(compact.fiveHourPct, 100) / 100))
                    radius: 2
                    color: compact.pacingColor(compact.fiveHourPct, compact.fiveHourElapsedPct)
                }

                Rectangle {
                    visible: compact.fiveHourPct >= 0 && fiveHourBarItem.markerFrac >= 0
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: 1
                    y: Math.max(1, Math.min(parent.height - 3, Math.round(parent.height - 1 - (parent.height - 2) * fiveHourBarItem.markerFrac)))
                    height: 2
                    color: Kirigami.Theme.textColor
                    opacity: 0.65
                }
            }

            PlasmaComponents.Label {
                anchors.centerIn: parent
                text: compact.fiveHourPct >= 0 ? String(Math.round(compact.fiveHourPct)) : compact.t("--")
                textFormat: Text.PlainText
                font.pixelSize: compact.barFontSize
                font.bold: true
                color: Kirigami.Theme.textColor
                style: Text.Outline
                styleColor: Kirigami.Theme.backgroundColor
            }

            PlasmaComponents.Label {
                visible: compact.showWindowLabels && compact.barHeight >= 18
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: -1
                anchors.bottomMargin: -2
                text: compact.t("5h")
                textFormat: Text.PlainText
                font.pixelSize: Math.max(7, Math.round(compact.barHeight * 0.26))
                font.bold: true
                color: Kirigami.Theme.textColor
                style: Text.Outline
                styleColor: Kirigami.Theme.backgroundColor
                opacity: 0.88
            }
        }

        Item {
            id: weeklyBarItem
            visible: compact.panelStyle === "bar" && compact.showWeeklyMetric
            width: compact.barWidth
            height: compact.barHeight
            opacity: compact.metricOpacity

            readonly property real markerFrac: compact.markerFraction(compact.weeklyElapsedPct)

            Rectangle {
                anchors.fill: parent
                radius: 3
                color: Kirigami.Theme.backgroundColor
                border.color: Qt.alpha(Kirigami.Theme.textColor, 0.28)
                border.width: 1

                Rectangle {
                    visible: compact.weeklyPct > 0
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: 1
                    height: Math.max(1, Math.round((parent.height - 2) * Math.min(compact.weeklyPct, 100) / 100))
                    radius: 2
                    color: compact.pacingColor(compact.weeklyPct, compact.weeklyElapsedPct)
                }

                Rectangle {
                    visible: compact.weeklyPct >= 0 && weeklyBarItem.markerFrac >= 0
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: 1
                    y: Math.max(1, Math.min(parent.height - 3, Math.round(parent.height - 1 - (parent.height - 2) * weeklyBarItem.markerFrac)))
                    height: 2
                    color: Kirigami.Theme.textColor
                    opacity: 0.65
                }
            }

            PlasmaComponents.Label {
                anchors.centerIn: parent
                text: compact.weeklyPct >= 0 ? String(Math.round(compact.weeklyPct)) : compact.t("--")
                textFormat: Text.PlainText
                font.pixelSize: compact.barFontSize
                font.bold: true
                color: Kirigami.Theme.textColor
                style: Text.Outline
                styleColor: Kirigami.Theme.backgroundColor
            }

            PlasmaComponents.Label {
                visible: compact.showWindowLabels && compact.barHeight >= 18
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: -1
                anchors.bottomMargin: -2
                text: compact.t("7d")
                textFormat: Text.PlainText
                font.pixelSize: Math.max(7, Math.round(compact.barHeight * 0.26))
                font.bold: true
                color: Kirigami.Theme.textColor
                style: Text.Outline
                styleColor: Kirigami.Theme.backgroundColor
                opacity: 0.88
            }
        }
    }
}
