// SPDX-FileCopyrightText: 2026 Hody
// SPDX-FileCopyrightText: 2026 Fabian Drywa
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

// Reusable anti-aliased circular quota progress ring for compact panel and popup views.
//
// Contract:
// - `percentage` is the displayed quota value in [0, 100], or < 0 when unavailable.
// - `showRemaining` sets color polarity and pacing marker direction:
//   * true  -> high percentage is healthy (remaining quota), marker sits at (100 - elapsedPct).
//   * false -> low percentage is healthy (used quota), marker sits at elapsedPct.
// - `timeProportionalColors` + `elapsedPct` (0..100, or < 0 to disable) select pacing colors
//   and place the optional pacing marker dot along the ring track.
Item {
    id: ring

    property real percentage: -1
    property bool showRemaining: true
    property bool timeProportionalColors: true
    property real elapsedPct: -1
    property bool showPacingMarker: true

    // Center presentation: "percent", "logo", or "both".
    property string centerMode: "percent"
    property url centerIconSource: Qt.resolvedUrl("../icons/antigravity-usage-widget.svg")
    property real logoScale: 0.78

    // Optional short corner label (e.g. "5h" / "7d") and optional inner subtitle for larger rings.
    property string label: ""
    property string subtitle: ""
    property bool showPercentSign: false

    property real lineWidth: 4
    property real fontScale: 0.30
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

    readonly property string effectiveCenterMode: (centerMode === "logo" || centerMode === "both")
        ? centerMode
        : (centerMode === "logo_percent" ? "both" : "percent")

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

    property color animatedRingColor: effectiveColor
    Behavior on animatedRingColor {
        ColorAnimation {
            duration: Kirigami.Units.shortDuration
        }
    }

    // Pacing marker position along the ring [0, 1], or < 0 when hidden.
    readonly property real markerFraction: (showPacingMarker && timeProportionalColors && hasValue && hasElapsed)
        ? Math.max(0, Math.min(100, showRemaining ? (100 - clampedElapsed) : clampedElapsed)) / 100
        : -1

    readonly property real ringDiameter: Math.min(width, height)
    readonly property real clampedLineWidth: Math.max(1, Math.min(lineWidth, ringDiameter / 3))
    readonly property real arcRadius: Math.max(1, ringDiameter / 2 - clampedLineWidth / 2)
    readonly property bool showSubtitle: subtitle !== "" && effectiveCenterMode !== "logo" && ringDiameter >= 44

    implicitWidth: 28
    implicitHeight: 28

    Accessible.role: Accessible.ProgressBar
    Accessible.name: (label !== "" ? label + " " : "")
        + (hasValue ? (Math.round(clampedPercentage) + "%") : "--")

    onClampedPercentageChanged: ringCanvas.requestPaint()
    onHasValueChanged: ringCanvas.requestPaint()
    onAnimatedRingColorChanged: ringCanvas.requestPaint()
    onTrackColorChanged: ringCanvas.requestPaint()
    onClampedLineWidthChanged: ringCanvas.requestPaint()
    onWidthChanged: ringCanvas.requestPaint()
    onHeightChanged: ringCanvas.requestPaint()
    onVisibleChanged: {
        if (visible) {
            ringCanvas.requestPaint()
        }
    }

    Canvas {
        id: ringCanvas
        anchors.fill: parent
        antialiasing: true
        renderStrategy: Canvas.Cooperative

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            if (width <= 0 || height <= 0 || ring.arcRadius <= 0) {
                return
            }

            var cx = width / 2
            var cy = height / 2
            var r = ring.arcRadius
            var lw = ring.clampedLineWidth

            // Background circular track
            ctx.beginPath()
            ctx.arc(cx, cy, r, 0, Math.PI * 2, false)
            ctx.lineWidth = lw
            ctx.strokeStyle = ring.trackColor.toString()
            ctx.lineCap = "round"
            ctx.stroke()

            // Foreground quota arc starting at 12 o'clock clockwise
            if (ring.hasValue && ring.clampedPercentage > 0) {
                var startAngle = -Math.PI / 2
                var sweep = ring.clampedPercentage >= 99.95
                    ? (Math.PI * 2)
                    : (Math.PI * 2 * (ring.clampedPercentage / 100))
                ctx.beginPath()
                ctx.arc(cx, cy, r, startAngle, startAngle + sweep, false)
                ctx.lineWidth = lw
                ctx.strokeStyle = ring.animatedRingColor.toString()
                ctx.lineCap = "round"
                ctx.stroke()
            }
        }

        Component.onCompleted: requestPaint()
    }

    // Optional elapsed-time pacing marker dot on the ring track
    Rectangle {
        visible: ring.markerFraction >= 0 && ring.ringDiameter >= 16
        width: Math.max(3, Math.round(ring.clampedLineWidth * 0.85))
        height: width
        radius: width / 2
        color: Kirigami.Theme.textColor
        border.color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.75)
        border.width: 0.75
        x: ring.width / 2 + ring.arcRadius * Math.cos(ring.markerFraction * 2 * Math.PI - Math.PI / 2) - width / 2
        y: ring.height / 2 + ring.arcRadius * Math.sin(ring.markerFraction * 2 * Math.PI - Math.PI / 2) - height / 2
        z: 1
    }

    // Optional center widget SVG icon ("logo" or "both" mode)
    Image {
        visible: ring.effectiveCenterMode === "logo" || ring.effectiveCenterMode === "both"
        anchors.centerIn: parent
        width: Math.max(8, Math.round(2 * Math.max(1, ring.arcRadius - ring.clampedLineWidth / 2) * ring.logoScale))
        height: width
        source: ring.centerIconSource
        sourceSize: Qt.size(Math.max(16, Math.round(width * 2)), Math.max(16, Math.round(height * 2)))
        fillMode: Image.PreserveAspectFit
        smooth: true
        opacity: ring.effectiveCenterMode === "both" ? 0.45 : 1.0
    }

    // Glyph-ink metrics for optical centering of digits inside the ring
    TextMetrics {
        id: percentMetrics
        font: percentLabel.font
        text: percentLabel.text
    }

    FontMetrics {
        id: percentFont
        font: percentLabel.font
    }

    PlasmaComponents.Label {
        id: percentLabel
        visible: ring.effectiveCenterMode === "percent" || ring.effectiveCenterMode === "both"
        z: 2

        x: ring.width / 2
           - percentMetrics.tightBoundingRect.x
           - percentMetrics.tightBoundingRect.width / 2
        y: ring.height / 2
           - (ring.showSubtitle ? Math.round(ring.ringDiameter * 0.09) : 0)
           - percentMetrics.tightBoundingRect.y
           - percentMetrics.tightBoundingRect.height / 2
           - percentFont.ascent

        text: ring.hasValue
            ? (Math.round(ring.clampedPercentage) + (ring.showPercentSign ? "%" : ""))
            : "--"
        textFormat: Text.PlainText
        font.pixelSize: Math.max(8, Math.round(ring.ringDiameter * ring.fontScale))
        font.bold: true
        color: ring.hasValue ? Kirigami.Theme.textColor : ring.unavailableColor
        style: ring.effectiveCenterMode === "both" ? Text.Outline : Text.Normal
        styleColor: Kirigami.Theme.backgroundColor
    }

    // Optional subtitle beneath the center percentage for larger popup hero rings
    PlasmaComponents.Label {
        visible: ring.showSubtitle
        z: 2
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(ring.height / 2 + ring.ringDiameter * 0.11)
        text: ring.subtitle
        textFormat: Text.PlainText
        font.pixelSize: Math.max(8, Math.round(ring.ringDiameter * 0.16))
        color: Kirigami.Theme.textColor
        opacity: 0.72
    }

    // Optional short corner label (e.g. "5h" / "7d") in the bottom-right corner
    PlasmaComponents.Label {
        visible: ring.label !== ""
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: -1
        anchors.bottomMargin: -1
        z: 3
        text: ring.label
        textFormat: Text.PlainText
        font.pixelSize: Math.max(7, Math.round(ring.ringDiameter * 0.25))
        font.bold: true
        color: Kirigami.Theme.textColor
        style: Text.Outline
        styleColor: Kirigami.Theme.backgroundColor
        opacity: 0.88
    }
}
