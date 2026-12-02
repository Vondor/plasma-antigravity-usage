#!/bin/sh
# SPDX-FileCopyrightText: 2026 Fabian Drywa
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Local developer installer and uninstaller for Antigravity Usage (Plasma 6).
# Installs or upgrades package/ via kpackagetool6 --type Plasma/Applet.

set -eu

PLUGIN_ID="io.github.vondor.antigravityusage"
SCRIPT_DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
PACKAGE_DIR="$SCRIPT_DIR/package"

usage() {
    cat <<'EOF'
Usage: ./install.sh [OPTION]

Install, upgrade, or remove the Antigravity Usage Plasma 6 widget for the
current user using kpackagetool6.

Options:
  --install   Install or upgrade the widget from ./package (default)
  --remove    Uninstall the widget (alias: --uninstall)
  -h, --help  Show this help message
EOF
}

ACTION="install"
if [ "$#" -gt 1 ]; then
    usage >&2
    exit 2
fi

if [ "$#" -eq 1 ]; then
    case "$1" in
        --install)
            ACTION="install"
            ;;
        --remove|--uninstall)
            ACTION="remove"
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            printf 'Error: unknown option: %s\n\n' "$1" >&2
            usage >&2
            exit 2
            ;;
    esac
fi

if ! command -v kpackagetool6 >/dev/null 2>&1; then
    printf 'Error: kpackagetool6 was not found on PATH.\n' >&2
    printf 'Install KDE Plasma 6 KPackage tools (e.g. kpackage / plasma-workspace) and try again.\n' >&2
    exit 1
fi

if [ "$ACTION" = "remove" ]; then
    if kpackagetool6 --type Plasma/Applet --show "$PLUGIN_ID" >/dev/null 2>&1; then
        printf 'Removing Antigravity Usage (%s)...\n' "$PLUGIN_ID"
        kpackagetool6 --type Plasma/Applet --remove "$PLUGIN_ID"
        printf 'Removed %s.\n' "$PLUGIN_ID"
    else
        printf 'Antigravity Usage (%s) is not currently installed.\n' "$PLUGIN_ID"
    fi
    exit 0
fi

if [ ! -f "$PACKAGE_DIR/metadata.json" ]; then
    printf 'Error: missing package metadata at %s/metadata.json\n' "$PACKAGE_DIR" >&2
    exit 1
fi

if kpackagetool6 --type Plasma/Applet --show "$PLUGIN_ID" >/dev/null 2>&1; then
    printf 'Upgrading Antigravity Usage (%s) from %s...\n' "$PLUGIN_ID" "$PACKAGE_DIR"
    kpackagetool6 --type Plasma/Applet --upgrade "$PACKAGE_DIR"
else
    printf 'Installing Antigravity Usage (%s) from %s...\n' "$PLUGIN_ID" "$PACKAGE_DIR"
    kpackagetool6 --type Plasma/Applet --install "$PACKAGE_DIR"
fi

cat <<'EOF'

Done. Next steps in KDE Plasma 6:
  1. If you upgraded an already loaded widget, reload Plasma:
       plasmashell --replace &
     (or: systemctl --user restart plasma-plasmashell.service)
  2. Right-click a panel or the desktop -> Enter Edit Mode -> Add Widgets -> "Antigravity Usage".
  3. For standalone testing without restarting your desktop shell:
       plasmoidviewer -a io.github.vondor.antigravityusage
EOF
