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
    property string cfg_dataSourceMode
    property string cfg_snapshotPath

    readonly property bool snapshotMode: configPage.cfg_dataSourceMode === "snapshot"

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
        Kirigami.Separator {
        // qmllint enable
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: configPage.tr("Data source")
        }

        // qmllint disable
        QQC2.ComboBox {
        // qmllint enable
            Kirigami.FormData.label: configPage.tr("Source mode:")
            model: [
                configPage.tr("Official agy CLI"),
                configPage.tr("Passive local snapshot file")
            ]
            currentIndex: configPage.snapshotMode ? 1 : 0
            onActivated: function(index) {
                configPage.cfg_dataSourceMode = index === 1 ? "snapshot" : "agy"
            }
        }

        // qmllint disable
        QQC2.TextField {
        // qmllint enable
            id: snapshotPathField
            Kirigami.FormData.label: configPage.tr("Snapshot path:")
            enabled: configPage.snapshotMode
            text: configPage.cfg_snapshotPath
            placeholderText: "~/.cache/plasma-antigravity-usage/usage.json"
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 28
            onTextEdited: configPage.cfg_snapshotPath = text
        }

        // qmllint disable
        QQC2.Label {
        // qmllint enable
            text: configPage.tr("Leave empty to use the default path (~/.cache/plasma-antigravity-usage/usage.json).")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 28
            textFormat: Text.PlainText
        }

        // qmllint disable
        Kirigami.Separator {
        // qmllint enable
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: configPage.tr("Passive snapshot setup")
        }

        // qmllint disable
        QQC2.Label {
        // qmllint enable
            text: configPage.tr("To update the passive snapshot file manually or from your own script, run:")
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 28
            textFormat: Text.PlainText
        }

        // qmllint disable
        QQC2.TextField {
        // qmllint enable
            readOnly: true
            selectByMouse: true
            font.family: "monospace"
            text: "mkdir -p ~/.cache/plasma-antigravity-usage && agy usage --json > ~/.cache/plasma-antigravity-usage/usage.json"
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 28
        }

        // qmllint disable
        Kirigami.Separator {
        // qmllint enable
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: configPage.tr("Privacy & scope")
        }

        // qmllint disable
        QQC2.Label {
        // qmllint enable
            text: configPage.tr("This widget reads only official agy CLI output or your chosen local snapshot file. It never reads, stores, or transmits OAuth tokens or account credentials.")
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 28
            textFormat: Text.PlainText
        }

        // qmllint disable
        QQC2.Label {
        // qmllint enable
            text: configPage.tr("Only Gemini quota pools are shown; other model families are ignored.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 28
            textFormat: Text.PlainText
        }
    }
}
