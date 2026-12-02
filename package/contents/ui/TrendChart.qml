// SPDX-FileCopyrightText: 2026 Hody
// SPDX-FileCopyrightText: 2026 Fabian Drywa
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

// Pure QtQuick Canvas 7-day quota trend chart for primary Gemini 5-hour and weekly pools.
//
// Contract:
// - `history` is an array of `{ t, fiveHourRemainingPct, weeklyRemainingPct }` points.
// - `showRemaining` plots remaining % when true, or used % (100 - remaining) when false.
// - Renders a clean placeholder when fewer than 2 valid data points exist.
// - Uses explicit top-down width and bottom-up implicitHeight to guarantee zero layout loops.
Item {
    id: chartRoot

    property var history: []
    property bool showRemaining: true
    property var tr: null

    property string fiveHourLabel: ""
    property string weeklyLabel: ""
    property string emptyLabel: ""

    property int chartHeight: Math.round(Kirigami.Units.gridUnit * 3.8)
    property color fiveHourColor: Kirigami.Theme.highlightColor
    property color weeklyColor: Kirigami.Theme.positiveTextColor
    property color gridColor: Qt.alpha(Kirigami.Theme.textColor, 0.14)
    property color axisTextColor: Qt.alpha(Kirigami.Theme.textColor, 0.55)

    function t(textKey, params) {
        if (typeof chartRoot.tr === "function") {
            return chartRoot.tr(textKey, params)
        }
        return textKey
    }

    function toPlotValue(remainingVal) {
        if (remainingVal === null || remainingVal === undefined || remainingVal === "") {
            return null
        }
        var num = Number(remainingVal)
        if (!isFinite(num)) {
            return null
        }
        var clamped = Math.max(0, Math.min(100, num))
        return chartRoot.showRemaining ? clamped : (100 - clamped)
    }

    readonly property var normalizedPoints: {
        var raw = chartRoot.history
        if (!Array.isArray(raw) || raw.length === 0) {
            return []
        }
        var list = []
        for (var i = 0; i < raw.length; i++) {
            var entry = raw[i]
            if (!entry || typeof entry !== "object") {
                continue
            }
            var ts = Number(entry.t)
            if (!isFinite(ts) || ts <= 0) {
                continue
            }
            var fiveVal = chartRoot.toPlotValue(entry.fiveHourRemainingPct)
            var weekVal = chartRoot.toPlotValue(entry.weeklyRemainingPct)
            if (fiveVal === null && weekVal === null) {
                continue
            }
            list.push({
                t: ts,
                fiveHour: fiveVal,
                weekly: weekVal
            })
        }
        list.sort(function(a, b) {
            return a.t - b.t
        })
        return list
    }

    readonly property bool hasEnoughData: {
        var pts = chartRoot.normalizedPoints
        if (pts.length < 2) {
            return false
        }
        var fiveCount = 0
        var weekCount = 0
        for (var i = 0; i < pts.length; i++) {
            if (pts[i].fiveHour !== null) {
                fiveCount++
            }
            if (pts[i].weekly !== null) {
                weekCount++
            }
        }
        return fiveCount >= 2 || weekCount >= 2
    }

    readonly property string resolvedFiveHourLabel: chartRoot.fiveHourLabel !== ""
        ? chartRoot.fiveHourLabel
        : chartRoot.t("5h")
    readonly property string resolvedWeeklyLabel: chartRoot.weeklyLabel !== ""
        ? chartRoot.weeklyLabel
        : chartRoot.t("7d")
    readonly property string resolvedEmptyLabel: chartRoot.emptyLabel !== ""
        ? chartRoot.emptyLabel
        : chartRoot.t("No trend data yet")

    implicitWidth: Kirigami.Units.gridUnit * 14
    implicitHeight: chartContent.implicitHeight

    Accessible.role: Accessible.Graphic
    Accessible.name: chartRoot.hasEnoughData
        ? (chartRoot.t("7-Day Trend") + " (" + chartRoot.resolvedFiveHourLabel + ", " + chartRoot.resolvedWeeklyLabel + ")")
        : chartRoot.resolvedEmptyLabel

    onNormalizedPointsChanged: trendCanvas.requestPaint()
    onShowRemainingChanged: trendCanvas.requestPaint()
    onFiveHourColorChanged: trendCanvas.requestPaint()
    onWeeklyColorChanged: trendCanvas.requestPaint()
    onGridColorChanged: trendCanvas.requestPaint()
    onVisibleChanged: {
        if (visible) {
            trendCanvas.requestPaint()
        }
    }

    Column {
        id: chartContent
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Kirigami.Units.smallSpacing

        Item {
            id: plotArea
            width: chartContent.width
            height: chartRoot.chartHeight

            Canvas {
                id: trendCanvas
                anchors.fill: parent
                visible: chartRoot.hasEnoughData
                antialiasing: true
                renderStrategy: Canvas.Cooperative

                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()

                onPaint: {
                    var ctx = getContext("2d")
                    ctx.reset()
                    var pts = chartRoot.normalizedPoints
                    if (!chartRoot.hasEnoughData || width <= 8 || height <= 8) {
                        return
                    }

                    var padLeft = 4
                    var padRight = 4
                    var padTop = 5
                    var padBottom = 5
                    var plotW = Math.max(1, width - padLeft - padRight)
                    var plotH = Math.max(1, height - padTop - padBottom)

                    // Subtle horizontal guide lines at 0%, 50%, 100%
                    ctx.strokeStyle = chartRoot.gridColor.toString()
                    ctx.lineWidth = 1
                    var guides = [0, 50, 100]
                    for (var g = 0; g < guides.length; g++) {
                        var gy = Math.round(padTop + plotH * (1 - guides[g] / 100)) + 0.5
                        ctx.beginPath()
                        ctx.moveTo(padLeft, gy)
                        ctx.lineTo(width - padRight, gy)
                        ctx.stroke()
                    }

                    var tMin = pts[0].t
                    var tMax = pts[pts.length - 1].t
                    var span = tMax - tMin
                    var denom = Math.max(1, pts.length - 1)

                    function mapX(index, ts) {
                        var frac = span > 0 ? ((ts - tMin) / span) : (index / denom)
                        return padLeft + plotW * Math.max(0, Math.min(1, frac))
                    }

                    function mapY(pct) {
                        return padTop + plotH * (1 - Math.max(0, Math.min(100, pct)) / 100)
                    }

                    function buildSeries(fieldName) {
                        var out = []
                        for (var i = 0; i < pts.length; i++) {
                            var val = pts[i][fieldName]
                            if (val !== null) {
                                out.push({
                                    x: mapX(i, pts[i].t),
                                    y: mapY(val)
                                })
                            }
                        }
                        return out
                    }

                    function drawSeries(series, colorObj, drawArea) {
                        if (series.length < 2) {
                            return
                        }
                        if (drawArea) {
                            ctx.beginPath()
                            ctx.moveTo(series[0].x, padTop + plotH)
                            for (var a = 0; a < series.length; a++) {
                                ctx.lineTo(series[a].x, series[a].y)
                            }
                            ctx.lineTo(series[series.length - 1].x, padTop + plotH)
                            ctx.closePath()
                            ctx.fillStyle = Qt.alpha(colorObj, 0.14).toString()
                            ctx.fill()
                        }

                        ctx.beginPath()
                        ctx.moveTo(series[0].x, series[0].y)
                        for (var j = 1; j < series.length; j++) {
                            ctx.lineTo(series[j].x, series[j].y)
                        }
                        ctx.strokeStyle = colorObj.toString()
                        ctx.lineWidth = 2
                        ctx.lineCap = "round"
                        ctx.lineJoin = "round"
                        ctx.stroke()

                        // Emphasize latest data point
                        var lastPt = series[series.length - 1]
                        ctx.beginPath()
                        ctx.arc(lastPt.x, lastPt.y, 2.5, 0, Math.PI * 2, false)
                        ctx.fillStyle = colorObj.toString()
                        ctx.fill()
                    }

                    var weeklySeries = buildSeries("weekly")
                    var fiveHourSeries = buildSeries("fiveHour")

                    drawSeries(weeklySeries, chartRoot.weeklyColor, true)
                    drawSeries(fiveHourSeries, chartRoot.fiveHourColor, false)
                }

                Component.onCompleted: requestPaint()
            }

            PlasmaComponents.Label {
                visible: !chartRoot.hasEnoughData
                anchors.centerIn: parent
                width: Math.max(0, parent.width - Kirigami.Units.mediumSpacing * 2)
                horizontalAlignment: Text.AlignHCenter
                text: chartRoot.resolvedEmptyLabel
                textFormat: Text.PlainText
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                color: chartRoot.axisTextColor
                wrapMode: Text.WordWrap
            }
        }

        // Compact legend row for 5-hour and weekly series
        Item {
            id: legendContainer
            visible: chartRoot.hasEnoughData
            width: chartContent.width
            implicitHeight: legendRow.implicitHeight
            height: implicitHeight

            Row {
                id: legendRow
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Kirigami.Units.largeSpacing

                Row {
                    spacing: Kirigami.Units.smallSpacing
                    Rectangle {
                        width: 10
                        height: 3
                        radius: 1.5
                        anchors.verticalCenter: parent.verticalCenter
                        color: chartRoot.fiveHourColor
                    }
                    PlasmaComponents.Label {
                        text: chartRoot.resolvedFiveHourLabel
                        textFormat: Text.PlainText
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        opacity: 0.78
                    }
                }

                Row {
                    spacing: Kirigami.Units.smallSpacing
                    Rectangle {
                        width: 10
                        height: 3
                        radius: 1.5
                        anchors.verticalCenter: parent.verticalCenter
                        color: chartRoot.weeklyColor
                    }
                    PlasmaComponents.Label {
                        text: chartRoot.resolvedWeeklyLabel
                        textFormat: Text.PlainText
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        opacity: 0.78
                    }
                }
            }
        }
    }
}
