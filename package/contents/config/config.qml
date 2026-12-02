// SPDX-FileCopyrightText: 2025-2026 izll
// SPDX-FileCopyrightText: 2026 Fabian Drywa
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import org.kde.plasma.configuration
import org.kde.plasma.plasmoid
import "../ui" as UI

ConfigModel {
    id: configModel

    // Tab names follow the widget's configured language, matching the settings pages.
    // qmllint disable
    property QtObject trans: UI.Translations {
    // qmllint enable
        currentLanguage: configModel.widgetLanguage()
    }

    function widgetLanguage() {
        try {
            return Plasmoid.configuration.language || "auto"
        } catch (e) {
            return "auto"
        }
    }

    // qmllint disable
    ConfigCategory {
    // qmllint enable
        name: configModel.trans.tr("General")
        icon: "configure"
        source: "configGeneral.qml"
    }
    // qmllint disable
    ConfigCategory {
    // qmllint enable
        name: configModel.trans.tr("Panel")
        icon: "preferences-desktop-display"
        source: "configPanel.qml"
    }
    // qmllint disable
    ConfigCategory {
    // qmllint enable
        name: configModel.trans.tr("Popup")
        icon: "window"
        source: "configPopup.qml"
    }
    // qmllint disable
    ConfigCategory {
    // qmllint enable
        name: configModel.trans.tr("Source")
        icon: "document-properties"
        source: "configSource.qml"
    }
}
