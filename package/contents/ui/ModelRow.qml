// SPDX-FileCopyrightText: 2026 Hody
// SPDX-FileCopyrightText: 2026 Fabian Drywa
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

// Reusable horizontal quota progress bar row for any Gemini pool or window.
//
// Contract:
// - `percentage` is the displayed quota value in [0, 100], or < 0 when unavailable.
// - `showRemaining` controls color polarity and pacing tick direction:
//   * true  -> remaining quota (high is positive/green, pacing tick at 100 - elapsedPct).
//   * false -> used quota (low is positive/green, pacing tick at elapsedPct).
// - Uses an Item root with Column-driven implicitHeight to guarantee zero layout loops
//   and clean qmllint compatibility across Qt 6.4 and Qt 6.6+.
Item {
    id: row

    property string label: ""
    property real percentage: -1
    property string resetText: ""
    property string windowLabel: ""
    property bool showRemaining: true
    property real elapsedPct: -1
    property bool timeProportionalColors: true
    property bool showPacingMarker: true
    property int barHeight: 6

    property color trackColor: Qt.alpha(Kirigami.Theme.textColor, 0.16)
    property color positiveColor: Kirigami.Theme.positiveTextColor
    property color neutralColor: Kirigami.Theme.neutralTextColor
    property color negativeColor: Kirigami.Theme.negativeTextColor
    property color unavailableColor: Kirigami.Theme.disabledTextColor
    property color colorOverride: "transparent"

    readonly property bool hasValue: typeof percentage === "number" && isFinite(percentage) && percentage >= 0
    readonly property real clampedPercentage: hasValue ? Math.max(0, Math.min(100, percentage)) : 0
    readonly property real usedPercentage: hasValue ? (showRemaining ? (100 - clampedPercentage) : clampedPercentage) : -1
    readonly property bool hasElapsed: typeof elapsedPct === "number" && isFinite(elapsedPct) && elapsedPct >= 0
    readonly property real clampedElapsed: hasElapsed ? Math.max(0, Math.min(100, elapsedPct)) : -1

    readonly property color effectiveColor: {
        if (colorOverride.a > 0) {
            return colorOverride
        }
        if (!hasValue) {
            return unavailableColor
        }
        var used = usedPercentage
        if (!timeProportionalColors || !hasElapsed) {
            if (used < 50) {
                return positiveColor
            }
            if (used < 80) {
                return neutralColor
            }
            return negativeColor
        }
        var elapsed = clampedElapsed
        if (used >= 100 || used > elapsed) {
            return negativeColor
        }
        if (used > elapsed * 0.75) {
            return neutralColor
        }
        return positiveColor
    }

    readonly property real markerFraction: (showPacingMarker && timeProportionalColors && hasValue && hasElapsed)
        ? Math.max(0, Math.min(100, showRemaining ? (100 - clampedElapsed) : clampedElapsed)) / 100
        : -1

    implicitWidth: Math.max(Kirigami.Units.gridUnit * 10, headerLine.implicitWidth)
    implicitHeight: contentColumn.implicitHeight

    Accessible.role: Accessible.ProgressBar
    Accessible.name: (row.label !== "" ? row.label : "")
        + (row.windowLabel !== "" ? " (" + row.windowLabel + ")" : "")
        + ": " + (row.hasValue ? (Math.round(row.clampedPercentage) + "%") : "--")

    Column {
        id: contentColumn
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Math.max(2, Math.round(Kirigami.Units.smallSpacing / 2))

        // Header line: [windowBadge] label     [resetText] percentage
        Item {
            id: headerLine
            width: contentColumn.width
            implicitWidth: leftContentWidth + rightMetrics.implicitWidth + Kirigami.Units.largeSpacing
            implicitHeight: Math.max(leftLabel.implicitHeight, windowBadge.implicitHeight, rightMetrics.implicitHeight)
            height: implicitHeight

            readonly property real leftContentWidth: (windowBadge.visible ? windowBadge.implicitWidth + Kirigami.Units.smallSpacing : 0)
                + leftLabel.implicitWidth

            Row {
                id: rightMetrics
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Kirigami.Units.smallSpacing

                PlasmaComponents.Label {
                    visible: row.resetText !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.resetText
                    textFormat: Text.PlainText
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    color: Kirigami.Theme.textColor
                    opacity: 0.72
                }

                PlasmaComponents.Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.hasValue ? (Math.round(row.clampedPercentage) + "%") : "--"
                    textFormat: Text.PlainText
                    font.bold: true
                    color: !row.hasValue
                        ? row.unavailableColor
                        : (row.timeProportionalColors ? row.effectiveColor : Kirigami.Theme.textColor)
                }
            }

            Item {
                id: leftBox
                anchors.left: parent.left
                anchors.right: rightMetrics.left
                anchors.rightMargin: Kirigami.Units.smallSpacing
                anchors.verticalCenter: parent.verticalCenter
                height: headerLine.height

                Rectangle {
                    id: windowBadge
                    visible: row.windowLabel !== ""
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: windowBadgeText.implicitWidth + Kirigami.Units.smallSpacing * 1.5
                    implicitHeight: windowBadgeText.implicitHeight + 2
                    width: implicitWidth
                    height: implicitHeight
                    radius: Math.max(3, Math.round(height / 4))
                    color: Qt.alpha(Kirigami.Theme.textColor, 0.10)

                    PlasmaComponents.Label {
                        id: windowBadgeText
                        anchors.centerIn: parent
                        text: row.windowLabel
                        textFormat: Text.PlainText
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        font.bold: true
                        opacity: 0.85
                    }
                }

                PlasmaComponents.Label {
                    id: leftLabel
                    anchors.left: windowBadge.visible ? windowBadge.right : parent.left
                    anchors.leftMargin: windowBadge.visible ? Kirigami.Units.smallSpacing : 0
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.label
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                }
            }
        }

        // Horizontal progress track + fill + optional pacing tick
        Item {
            id: barContainer
            width: contentColumn.width
            height: Math.max(4, row.barHeight)

            Rectangle {
                id: barTrack
                anchors.fill: parent
                radius: height / 2
                color: row.trackColor

                Rectangle {
                    visible: row.hasValue && row.clampedPercentage > 0
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Math.min(parent.width, Math.max(height, Math.round(parent.width * row.clampedPercentage / 100)))
                    radius: height / 2
                    color: row.effectiveColor

                    Behavior on color {
                        ColorAnimation {
                            duration: Kirigami.Units.shortDuration
                        }
                    }
                }
            }

            Rectangle {
                visible: row.markerFraction >= 0 && barContainer.width > 4
                width: 2
                height: barContainer.height + 4
                anchors.verticalCenter: parent.verticalCenter
                x: Math.max(0, Math.min(barContainer.width - width, Math.round(barContainer.width * row.markerFraction - width / 2)))
                radius: 1
                color: Kirigami.Theme.textColor
                opacity: 0.72
            }
        }
    }
}
