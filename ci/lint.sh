#!/bin/sh
# SPDX-FileCopyrightText: 2026 Fabian Drywa
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Shared lint runner for local verification and GitHub Actions CI parity (D-041, Q-20).
# Runs ShellCheck, Python bytecode syntax checks, and Qt 6 qmllint with runtime
# CLI-flag detection across Qt 6.4 and Qt 6.6+.

set -eu

SCRIPT_DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH='' cd -- "$SCRIPT_DIR/.." && pwd)

# 1. ShellCheck across CI scripts, test scripts, package scripts, and optional install.sh.
if ! command -v shellcheck >/dev/null 2>&1; then
    echo "Error: shellcheck not found on PATH" >&2
    exit 1
fi

set --
for dir in "$REPO_ROOT/ci" "$REPO_ROOT/tests" "$REPO_ROOT/package/contents/scripts"; do
    if [ -d "$dir" ]; then
        for script in "$dir"/*.sh; do
            if [ -f "$script" ]; then
                set -- "$@" "$script"
            fi
        done
    fi
done
if [ -f "$REPO_ROOT/install.sh" ]; then
    set -- "$@" "$REPO_ROOT/install.sh"
fi

if [ "$#" -eq 0 ]; then
    echo "Error: no shell scripts found to lint" >&2
    exit 1
fi

echo "[lint] Running shellcheck on $# script(s)..."
shellcheck "$@"

# 2. Python syntax check for the package validator.
echo "[lint] Running python3 -m py_compile ci/check-package.py..."
python3 -m py_compile "$REPO_ROOT/ci/check-package.py"

# 3. QML lint with runtime Qt 6.4 / Qt 6.6+ flag detection.
QMLLINT=$(command -v qmllint6 || command -v qmllint || echo /usr/lib/qt6/bin/qmllint)
if [ ! -x "$QMLLINT" ]; then
    echo "Error: qmllint not found (checked qmllint6, qmllint, /usr/lib/qt6/bin/qmllint)" >&2
    exit 1
fi

"$QMLLINT" --version
HELP=$("$QMLLINT" --help 2>&1 || true)

set --
if printf '%s\n' "$HELP" | grep -Eq '(^|[[:space:]])--import([[:space:]]|=)'; then
    set -- "$@" --import info
fi
if printf '%s\n' "$HELP" | grep -Eq '(^|[[:space:]])--missing-type([[:space:]]|=)'; then
    set -- "$@" --missing-type info
elif printf '%s\n' "$HELP" | grep -Eq '(^|[[:space:]])--type([[:space:]]|=)'; then
    set -- "$@" --type info
fi
if printf '%s\n' "$HELP" | grep -Eq '(^|[[:space:]])--unqualified([[:space:]]|=)'; then
    set -- "$@" --unqualified info
fi

UI_DIR="$REPO_ROOT/package/contents/ui"
CONFIG_DIR="$REPO_ROOT/package/contents/config"

if [ ! -d "$UI_DIR" ]; then
    echo "Error: QML directory not found: $UI_DIR" >&2
    exit 1
fi

if [ -d "$CONFIG_DIR" ]; then
    QML_COUNT=$(find "$UI_DIR" "$CONFIG_DIR" -type f -name '*.qml' | wc -l | tr -d '[:space:]')
else
    QML_COUNT=$(find "$UI_DIR" -type f -name '*.qml' | wc -l | tr -d '[:space:]')
fi

if [ "$QML_COUNT" -eq 0 ]; then
    echo "Error: no QML files found under $UI_DIR" >&2
    exit 1
fi

echo "[lint] Running: $QMLLINT $* ($QML_COUNT QML file(s))"
if [ -d "$CONFIG_DIR" ]; then
    find "$UI_DIR" "$CONFIG_DIR" -type f -name '*.qml' -exec "$QMLLINT" "$@" {} +
else
    find "$UI_DIR" -type f -name '*.qml' -exec "$QMLLINT" "$@" {} +
fi

echo "[lint] OK: ShellCheck, py_compile, and qmllint passed"
