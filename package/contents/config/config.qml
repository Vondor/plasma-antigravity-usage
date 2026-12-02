// SPDX-FileCopyrightText: 2025-2026 izll
// SPDX-FileCopyrightText: 2026 Fabian Drywa
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import org.kde.plasma.configuration

ConfigModel {
    // qmllint disable
    ConfigCategory {
    // qmllint enable
        name: "General"
        icon: "configure"
        source: "configGeneral.qml"
    }
    // qmllint disable
    ConfigCategory {
    // qmllint enable
        name: "Panel"
        icon: "preferences-desktop-display"
        source: "configPanel.qml"
    }
    // qmllint disable
    ConfigCategory {
    // qmllint enable
        name: "Popup"
        icon: "window"
        source: "configPopup.qml"
    }
    // qmllint disable
    ConfigCategory {
    // qmllint enable
        name: "Source"
        icon: "document-properties"
        source: "configSource.qml"
    }
}
