// SPDX-FileCopyrightText: 2025 izll
// SPDX-FileCopyrightText: 2026 Fabian Drywa
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: configPage

    property string cfg_language
    property string cfg_popupStyle
    property bool cfg_showExtraPools
    property bool cfg_showTrendChart
    property bool cfg_showSourceFooter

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
            Kirigami.FormData.label: configPage.tr("Popup display")
        }

        // qmllint disable
        QQC2.ComboBox {
        // qmllint enable
            Kirigami.FormData.label: configPage.tr("Popup style:")
            model: [
                configPage.tr("Card"),
                configPage.tr("Classic")
            ]
            currentIndex: configPage.cfg_popupStyle === "classic" ? 1 : 0
            onActivated: function(index) {
                configPage.cfg_popupStyle = index === 1 ? "classic" : "card"
            }
        }

        // qmllint disable
        Kirigami.Separator {
        // qmllint enable
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: configPage.tr("Sections")
        }

        // qmllint disable
        QQC2.CheckBox {
        // qmllint enable
            Kirigami.FormData.label: configPage.tr("Other Gemini Pools:")
            text: configPage.tr("Show other Gemini pools when available")
            checked: configPage.cfg_showExtraPools
            onToggled: configPage.cfg_showExtraPools = checked
        }

        // qmllint disable
        QQC2.CheckBox {
        // qmllint enable
            Kirigami.FormData.label: configPage.tr("7-Day Trend:")
            text: configPage.tr("Show 7-day usage trend chart")
            checked: configPage.cfg_showTrendChart
            onToggled: configPage.cfg_showTrendChart = checked
        }

        // qmllint disable
        QQC2.CheckBox {
        // qmllint enable
            Kirigami.FormData.label: configPage.tr("Footer:")
            text: configPage.tr("Show data source and last-updated time")
            checked: configPage.cfg_showSourceFooter
            onToggled: configPage.cfg_showSourceFooter = checked
        }
    }
}
