#!/bin/sh
# SPDX-FileCopyrightText: 2026 Fabian Drywa
# SPDX-License-Identifier: GPL-3.0-or-later
#
# M0 stub quota fetcher for Antigravity Usage (Gemini pools only, D-005/D-006).
# Full `agy usage --json`, `agy -p "/usage"`, and passive snapshot parsing
# land in M1.1.
#
# Usage:
#   fetch_usage.sh                    Emit normalized stub JSON
#   fetch_usage.sh --fixture <path>   Validate and emit a synthetic JSON fixture

set -eu

# Prevent any future CLI invocation from launching an interactive browser window.
BROWSER=/bin/false
export BROWSER

MAX_BYTES=65536

emit_stub() {
    cat <<'JSON'
{
    "schema_version": 1,
    "source": "stub",
    "fetched_at": "1970-01-01T00:00:00Z",
    "pools": [
        {
            "id": "gemini-models",
            "label": "Gemini Models",
            "five_hour_remaining_pct": 100,
            "five_hour_reset_at": null,
            "weekly_remaining_pct": 100,
            "weekly_reset_at": null
        }
    ]
}
JSON
}

emit_fixture() {
    fixture_path="$1"
    if [ ! -f "$fixture_path" ] || [ ! -r "$fixture_path" ]; then
        echo "Error: fixture file not found or unreadable: $fixture_path" >&2
        exit 1
    fi

    byte_count=$(wc -c < "$fixture_path" | tr -d '[:space:]')
    if [ "$byte_count" -eq 0 ] || [ "$byte_count" -gt "$MAX_BYTES" ]; then
        echo "Error: fixture size ($byte_count bytes) out of allowed bounds (1..$MAX_BYTES)" >&2
        exit 1
    fi

    content=$(head -c "$MAX_BYTES" "$fixture_path")

    # Verify required top-level contract keys exist.
    for required_key in '"schema_version"' '"source"' '"fetched_at"' '"pools"'; do
        if ! printf '%s\n' "$content" | grep -q "$required_key"; then
            echo "Error: fixture missing required key $required_key" >&2
            exit 1
        fi
    done

    # Enforce strict Gemini-only pool scope (D-006): reject Claude or Codex/GPT pools.
    if printf '%s\n' "$content" | grep -Eiq '"(id|label)"[[:space:]]*:[[:space:]]*"[^"]*(claude|codex|gpt)'; then
        echo "Error: non-Gemini quota pool rejected (Gemini pools only, D-006)" >&2
        exit 1
    fi

    printf '%s\n' "$content"
}

if [ "$#" -eq 0 ]; then
    emit_stub
    exit 0
fi

case "$1" in
    --fixture)
        if [ "$#" -ne 2 ] || [ -z "$2" ]; then
            echo "Usage: $0 --fixture <path>" >&2
            exit 2
        fi
        emit_fixture "$2"
        ;;
    -h|--help)
        echo "Usage: $0 [--fixture <path>]"
        ;;
    *)
        echo "Error: unknown argument '$1'" >&2
        exit 2
        ;;
esac
