// SPDX-FileCopyrightText: 2025 izll
// SPDX-FileCopyrightText: 2026 Fabian Drywa
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: configPage

    property string cfg_language
    property bool cfg_autoRefreshEnabled
    property int cfg_refreshIntervalMinutes

    // qmllint disable
    Translations {
    // qmllint enable
        id: trans
        currentLanguage: configPage.cfg_language || "auto"
    }

    function tr(text) {
        return trans.tr(text)
    }

    // qmllint disable
    Kirigami.FormLayout {
    // qmllint enable
        id: formLayout

        // qmllint disable
        QQC2.ComboBox {
        // qmllint enable
            id: languageCombo
            Kirigami.FormData.label: configPage.tr("Language:")
            model: trans.languageDisplayNames()
            currentIndex: Math.max(
                0,
                trans.supportedLanguageValues.indexOf(
                    trans.normalizeLanguageCode(configPage.cfg_language)
                )
            )
            onActivated: function(index) {
                configPage.cfg_language = trans.supportedLanguageValues[index]
            }
        }

        // qmllint disable
        Kirigami.Separator {
        // qmllint enable
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: configPage.tr("Refresh behavior")
        }

        // qmllint disable
        QQC2.CheckBox {
        // qmllint enable
            id: autoRefreshCheck
            Kirigami.FormData.label: configPage.tr("Refresh mode:")
            text: configPage.tr("Auto-refresh (opt-in)")
            checked: configPage.cfg_autoRefreshEnabled
            onToggled: configPage.cfg_autoRefreshEnabled = checked
        }

        // qmllint disable
        QQC2.Label {
        // qmllint enable
            text: configPage.tr("Manual on-click refresh is active by default.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 28
            textFormat: Text.PlainText
        }

        // qmllint disable
        RowLayout {
        // qmllint enable
            Kirigami.FormData.label: configPage.tr("Refresh interval:")
            enabled: configPage.cfg_autoRefreshEnabled
            spacing: Kirigami.Units.smallSpacing

            // qmllint disable
            QQC2.SpinBox {
            // qmllint enable
                id: refreshSpinBox
                from: 5
                to: 120
                stepSize: 1
                value: Math.max(5, Math.min(120, configPage.cfg_refreshIntervalMinutes || 15))
                onValueModified: configPage.cfg_refreshIntervalMinutes = value
            }

            // qmllint disable
            QQC2.Label {
            // qmllint enable
                text: configPage.tr("minutes")
                textFormat: Text.PlainText
            }
        }

        // qmllint disable
        Kirigami.InlineMessage {
        // qmllint enable
            visible: true
            type: configPage.cfg_autoRefreshEnabled
                ? Kirigami.MessageType.Warning
                : Kirigami.MessageType.Information
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 28
            text: configPage.tr("Consumer ToS notice: Automated background polling is not officially supported on consumer Google AI Pro plans (Google AI Developers Forum #203369). Manual on-click refresh or passive local snapshot mode is recommended.")
        }
    }
}
