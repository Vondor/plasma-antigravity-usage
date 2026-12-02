#!/bin/sh
# SPDX-FileCopyrightText: 2026 Fabian Drywa
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Computes the per-build version <major>.YYMMDD.N from git history (D-010):
#   - major: read from package/metadata.json KPlugin.Version leading integer (default 0)
#   - YYMMDD: UTC date of the checked-out commit
#   - N: 0-based count of commits on that UTC day along the first-parent line
#
# Usage:
#   ci/build-version.sh             Print numeric version (0.YYMMDD.N) for metadata/filenames
#   ci/build-version.sh --display   Append " (PR)" when building outside main / release tag
#   ci/build-version.sh --flag-pr   Alias for --display

set -eu

MODE="numeric"
if [ "$#" -gt 0 ]; then
    case "$1" in
        --display|--flag-pr)
            MODE="display"
            ;;
        -h|--help)
            echo "Usage: $0 [--display|--flag-pr]"
            exit 0
            ;;
        *)
            echo "Error: unknown option '$1'" >&2
            exit 2
            ;;
    esac
fi

SCRIPT_DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH='' cd -- "$SCRIPT_DIR/.." && pwd)
cd "$REPO_ROOT"

# Read major version from package/metadata.json if available, defaulting to 0.
MAJOR="0"
if [ -f package/metadata.json ]; then
    parsed_major=$(sed -n 's/.*"Version"[[:space:]]*:[[:space:]]*"\([0-9][0-9]*\)\..*/\1/p' package/metadata.json | head -n 1)
    if [ -n "$parsed_major" ]; then
        MAJOR="$parsed_major"
    fi
fi

# Fallback version when git history is unavailable (for example, source tarball).
fallback_version() {
    if [ -f package/metadata.json ]; then
        fb=$(sed -n 's/.*"Version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' package/metadata.json | head -n 1)
        if [ -n "$fb" ]; then
            printf '%s\n' "$fb"
            return
        fi
    fi
    printf '%s.000000.0\n' "$MAJOR"
}

is_non_main_build() {
    # GitHub Actions PR events are always non-main builds.
    if [ "${GITHUB_EVENT_NAME:-}" = "pull_request" ] || [ "${GITHUB_EVENT_NAME:-}" = "pull_request_target" ]; then
        return 0
    fi
    # GitHub Actions tag builds (v*) count as main/release builds.
    if [ "${GITHUB_REF_TYPE:-}" = "tag" ]; then
        return 1
    fi
    # Explicit branch ref from CI if present.
    if [ -n "${GITHUB_REF_NAME:-}" ]; then
        [ "$GITHUB_REF_NAME" != "main" ]
        return
    fi
    # Local git checkout: check symbolic branch name.
    branch=$(git symbolic-ref --short HEAD 2>/dev/null || true)
    if [ -n "$branch" ]; then
        [ "$branch" != "main" ]
        return
    fi
    # Detached HEAD: check whether it sits on an exact v* release tag.
    tag=$(git describe --tags --exact-match HEAD 2>/dev/null || true)
    case "$tag" in
        v*)
            return 1
            ;;
    esac
    return 0
}

commit_date=$(TZ=UTC git log -1 --date=format-local:%y%m%d --format=%cd 2>/dev/null || true)
if [ -z "$commit_date" ]; then
    VERSION=$(fallback_version)
else
    is_shallow=$(git rev-parse --is-shallow-repository 2>/dev/null || echo "false")
    if [ "$is_shallow" = "true" ]; then
        echo "Warning: shallow git clone detected; commit counter N may be incomplete." >&2
    fi

    count=$(TZ=UTC git log --first-parent --date=format-local:%y%m%d --format=%cd 2>/dev/null |
        grep -c "^${commit_date}\$" || true)
    if [ -z "$count" ] || [ "$count" -lt 1 ]; then
        count=1
    fi
    VERSION="${MAJOR}.${commit_date}.$((count - 1))"
fi

if [ "$MODE" = "display" ] && is_non_main_build; then
    printf '%s (PR)\n' "$VERSION"
else
    printf '%s\n' "$VERSION"
fi
