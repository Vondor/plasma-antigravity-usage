#!/bin/sh
# SPDX-FileCopyrightText: 2026 Fabian Drywa
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Builds a versioned .plasmoid archive in dist/ (or $1) by staging package/,
# stamping the computed 0.YYMMDD.N version into the staged metadata.json,
# validating the staged package, and verifying tracked package/metadata.json
# remains untouched (D-010).
#
# Usage:
#   ci/build-plasmoid.sh [output_dir]

set -eu

SCRIPT_DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH='' cd -- "$SCRIPT_DIR/.." && pwd)
OUT_DIR="${1:-$REPO_ROOT/dist}"

VERSION=$(sh "$REPO_ROOT/ci/build-version.sh")
if ! printf '%s\n' "$VERSION" | grep -Eq '^[0-9]+\.[0-9]{6}\.[0-9]+$'; then
    echo "Error: computed version '$VERSION' does not match <major>.YYMMDD.N" >&2
    exit 1
fi

TRACKED_META="$REPO_ROOT/package/metadata.json"
BEFORE_HASH=$(python3 - "$TRACKED_META" <<'PY'
import hashlib, pathlib, sys
print(hashlib.sha256(pathlib.Path(sys.argv[1]).read_bytes()).hexdigest())
PY
)

STAGE_DIR=$(mktemp -d)
cleanup() {
    rm -rf "$STAGE_DIR"
}
trap cleanup EXIT INT TERM

cp -R -p "$REPO_ROOT/package" "$STAGE_DIR/package"

# Stamp computed version into the staged metadata.json only.
python3 - "$STAGE_DIR/package/metadata.json" "$VERSION" <<'PY'
import json, pathlib, sys

meta_path = pathlib.Path(sys.argv[1])
version = sys.argv[2]
data = json.loads(meta_path.read_text(encoding="utf-8"))
data["KPlugin"]["Version"] = version
meta_path.write_text(json.dumps(data, indent=4, ensure_ascii=False) + "\n", encoding="utf-8")
PY

# Validate the staged package before archiving.
python3 "$REPO_ROOT/ci/check-package.py" "$STAGE_DIR/package"

mkdir -p "$OUT_DIR"
ARCHIVE_PATH="$OUT_DIR/antigravity-usage-${VERSION}.plasmoid"

# Create deterministic .plasmoid zip preserving Unix file permissions (e.g. +x on fetch_usage.sh).
python3 - "$STAGE_DIR/package" "$ARCHIVE_PATH" <<'PY'
import os, pathlib, sys, zipfile

src_root = pathlib.Path(sys.argv[1])
archive_path = pathlib.Path(sys.argv[2])

with zipfile.ZipFile(archive_path, "w", compression=zipfile.ZIP_DEFLATED) as zf:
    for path in sorted(src_root.rglob("*")):
        if path.is_dir():
            continue
        rel = path.relative_to(src_root).as_posix()
        st = path.stat()
        info = zipfile.ZipInfo(rel)
        info.compress_type = zipfile.ZIP_DEFLATED
        info.external_attr = (st.st_mode & 0xFFFF) << 16
        zf.writestr(info, path.read_bytes())
PY

AFTER_HASH=$(python3 - "$TRACKED_META" <<'PY'
import hashlib, pathlib, sys
print(hashlib.sha256(pathlib.Path(sys.argv[1]).read_bytes()).hexdigest())
PY
)

if [ "$BEFORE_HASH" != "$AFTER_HASH" ]; then
    echo "Error: tracked package/metadata.json was modified during build!" >&2
    exit 1
fi

printf 'Built %s (version %s)\n' "$ARCHIVE_PATH" "$VERSION"
