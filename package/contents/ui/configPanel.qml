// SPDX-FileCopyrightText: 2025 izll
// SPDX-FileCopyrightText: 2026 Fabian Drywa
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore

KCM.SimpleKCM {
    id: configPage

    property string cfg_language
    property string cfg_panelStyle
    property int cfg_panelScale
    property bool cfg_showRemaining
    property bool cfg_showWindowLabels
    property string cfg_ringCenterMode
    property bool cfg_showFiveHourInPanel
    property bool cfg_showWeeklyInPanel
    property bool cfg_timeProportionalColors
    property bool ready: false

    Component.onCompleted: {
        configPage.ready = true
    }

    readonly property bool ringStyle: (cfg_panelStyle || "ring") === "ring"
    readonly property bool onPanel: [
        PlasmaCore.Types.TopEdge,
        PlasmaCore.Types.BottomEdge,
        PlasmaCore.Types.LeftEdge,
        PlasmaCore.Types.RightEdge
    ].indexOf(Plasmoid.location) >= 0

    // qmllint disable
    Translations {
    // qmllint enable
        id: trans
        currentLanguage: configPage.cfg_language || "auto"
    }

    function tr(text) {
        return trans.tr(text)
    }

    header: Kirigami.InlineMessage {
        visible: !configPage.onPanel
        type: Kirigami.MessageType.Information
        text: configPage.tr("These options apply only when the widget is in a panel.")
    }

    // qmllint disable
    Kirigami.FormLayout {
    // qmllint enable
        id: formLayout

        // qmllint disable
        Kirigami.Separator {
        // qmllint enable
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: configPage.tr("Panel display")
        }

        // qmllint disable
        QQC2.ComboBox {
        // qmllint enable
            Kirigami.FormData.label: configPage.tr("Style:")
            model: [
                configPage.tr("Ring"),
                configPage.tr("Text"),
                configPage.tr("Bar")
            ]
            currentIndex: configPage.cfg_panelStyle === "text"
                ? 1
                : configPage.cfg_panelStyle === "bar" ? 2 : 0
            onActivated: function(index) {
                var styles = ["ring", "text", "bar"]
                configPage.cfg_panelStyle = styles[index]
            }
        }

        // qmllint disable
        QQC2.CheckBox {
        // qmllint enable
            Kirigami.FormData.label: configPage.tr("Show in panel:")
            text: configPage.tr("5-Hour Window")
            checked: configPage.cfg_showFiveHourInPanel
            onToggled: configPage.cfg_showFiveHourInPanel = checked
        }

        // qmllint disable
        QQC2.CheckBox {
        // qmllint enable
            text: configPage.tr("Weekly Window")
            checked: configPage.cfg_showWeeklyInPanel
            onToggled: configPage.cfg_showWeeklyInPanel = checked
        }

        // qmllint disable
        RowLayout {
        // qmllint enable
            Kirigami.FormData.label: configPage.tr("Metrics scale:")
            spacing: Kirigami.Units.smallSpacing

            // qmllint disable
            QQC2.Slider {
            // qmllint enable
                id: panelScaleSlider
                from: 50
                to: 200
                stepSize: 10
                snapMode: QQC2.Slider.SnapAlways
                value: Math.max(50, Math.min(200, configPage.cfg_panelScale || 100))
                Layout.preferredWidth: Kirigami.Units.gridUnit * 10

                onValueChanged: {
                    var rounded = Math.round(value)
                    if (configPage.ready && configPage.cfg_panelScale !== rounded) {
                        configPage.cfg_panelScale = rounded
                    }
                }
            }

            // qmllint disable
            QQC2.Label {
            // qmllint enable
                text: Math.round(panelScaleSlider.value) + "%"
                Layout.preferredWidth: Kirigami.Units.gridUnit * 3
                textFormat: Text.PlainText
            }
        }

        // qmllint disable
        Kirigami.Separator {
        // qmllint enable
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: configPage.tr("Display")
        }

        // qmllint disable
        QQC2.CheckBox {
        // qmllint enable
            Kirigami.FormData.label: configPage.tr("Percentages:")
            text: configPage.tr("Show remaining instead of used")
            checked: configPage.cfg_showRemaining
            onToggled: configPage.cfg_showRemaining = checked
        }

        // qmllint disable
        QQC2.CheckBox {
        // qmllint enable
            Kirigami.FormData.label: configPage.tr("Colors:")
            text: configPage.tr("Time-proportional warnings")
            checked: configPage.cfg_timeProportionalColors
            onToggled: configPage.cfg_timeProportionalColors = checked
        }

        // qmllint disable
        Kirigami.Separator {
        // qmllint enable
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: configPage.tr("Ring")
        }

        // qmllint disable
        QQC2.ComboBox {
        // qmllint enable
            Kirigami.FormData.label: configPage.tr("Ring center:")
            enabled: configPage.ringStyle
            model: [
                configPage.tr("Percent"),
                configPage.tr("Logo"),
                configPage.tr("Logo + %")
            ]
            currentIndex: configPage.cfg_ringCenterMode === "logo"
                ? 1
                : configPage.cfg_ringCenterMode === "both" ? 2 : 0
            onActivated: function(index) {
                var modes = ["percent", "logo", "both"]
                configPage.cfg_ringCenterMode = modes[index]
            }
        }

        // qmllint disable
        QQC2.CheckBox {
        // qmllint enable
            Kirigami.FormData.label: configPage.tr("Window labels:")
            text: configPage.tr("Show 5h/7d labels")
            checked: configPage.cfg_showWindowLabels
            onToggled: configPage.cfg_showWindowLabels = checked
        }
    }
}
