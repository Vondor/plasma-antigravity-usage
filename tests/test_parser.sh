#!/bin/sh
# SPDX-FileCopyrightText: 2026 Fabian Drywa
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Synthetic smoke test harness for M0 versioning, fetcher schema, package
# guardrails, and .plasmoid version-stamping pipeline.

set -eu

SCRIPT_DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH='' cd -- "$SCRIPT_DIR/.." && pwd)
TMP_DIR=$(mktemp -d)
cleanup() {
    rm -rf "$TMP_DIR"
}
trap cleanup EXIT INT TERM

fail() {
    echo "FAIL: $*" >&2
    exit 1
}

echo "[1/6] Testing ci/build-version.sh format and PR display flag..."
VERSION=$(sh "$REPO_ROOT/ci/build-version.sh")
if ! printf '%s\n' "$VERSION" | grep -Eq '^0\.[0-9]{6}\.[0-9]+$'; then
    fail "build-version.sh output '$VERSION' did not match ^0\\.[0-9]{6}\\.[0-9]+$"
fi

PR_DISPLAY=$(GITHUB_EVENT_NAME=pull_request sh "$REPO_ROOT/ci/build-version.sh" --display)
if [ "$PR_DISPLAY" != "$VERSION (PR)" ]; then
    fail "expected '$VERSION (PR)' for pull_request event, got '$PR_DISPLAY'"
fi

MAIN_DISPLAY=$(GITHUB_EVENT_NAME=push GITHUB_REF_TYPE=branch GITHUB_REF_NAME=main sh "$REPO_ROOT/ci/build-version.sh" --display)
if [ "$MAIN_DISPLAY" != "$VERSION" ]; then
    fail "expected '$VERSION' for main push event, got '$MAIN_DISPLAY'"
fi
echo "  OK: version=$VERSION (PR display='$PR_DISPLAY')"

echo "[2/6] Testing fetch_usage.sh --fixture synthetic Gemini-only JSON contract..."
FIXTURE_OUT=$(sh "$REPO_ROOT/package/contents/scripts/fetch_usage.sh" --fixture "$REPO_ROOT/tests/fixtures/sample-usage.json")
STUB_OUT=$(sh "$REPO_ROOT/package/contents/scripts/fetch_usage.sh")

python3 - "$FIXTURE_OUT" "$STUB_OUT" <<'PY'
import json, sys

FORBIDDEN_TERMS = ("claude", "codex", "gpt")
REQUIRED_POOL_KEYS = {
    "id",
    "label",
    "five_hour_remaining_pct",
    "five_hour_reset_at",
    "weekly_remaining_pct",
    "weekly_reset_at",
}

def validate_payload(raw: str, name: str) -> None:
    data = json.loads(raw)
    assert isinstance(data, dict), f"{name}: root must be object"
    assert data.get("schema_version") == 1, f"{name}: schema_version must be 1"
    assert isinstance(data.get("source"), str) and data["source"], f"{name}: missing source"
    assert isinstance(data.get("fetched_at"), str) and data["fetched_at"], f"{name}: missing fetched_at"
    pools = data.get("pools")
    assert isinstance(pools, list) and len(pools) >= 1, f"{name}: pools must be non-empty list"
    for pool in pools:
        assert isinstance(pool, dict), f"{name}: pool entry must be object"
        missing = REQUIRED_POOL_KEYS - set(pool.keys())
        assert not missing, f"{name}: pool missing keys {missing}"
        for field in ("id", "label"):
            val = pool[field]
            assert isinstance(val, str) and val, f"{name}: pool.{field} must be non-empty string"
            low = val.lower()
            for bad in FORBIDDEN_TERMS:
                assert bad not in low, f"{name}: forbidden non-Gemini pool term {bad!r} in {val!r}"
        for pct_field in ("five_hour_remaining_pct", "weekly_remaining_pct"):
            pct = pool[pct_field]
            assert isinstance(pct, int) and not isinstance(pct, bool), f"{name}: {pct_field} must be int"
            assert 0 <= pct <= 100, f"{name}: {pct_field} out of range 0..100: {pct}"

validate_payload(sys.argv[1], "fixture")
validate_payload(sys.argv[2], "stub")
PY
echo "  OK: fixture and stub outputs satisfy Gemini-only JSON schema"

echo "[3/6] Testing fetch_usage.sh rejects non-Gemini pool fixture..."
cat > "$TMP_DIR/non-gemini.json" <<'JSON'
{
    "schema_version": 1,
    "source": "fixture",
    "fetched_at": "2026-01-15T12:00:00Z",
    "pools": [
        {
            "id": "claude-models",
            "label": "Claude Models",
            "five_hour_remaining_pct": 50,
            "five_hour_reset_at": null,
            "weekly_remaining_pct": 50,
            "weekly_reset_at": null
        }
    ]
}
JSON
if sh "$REPO_ROOT/package/contents/scripts/fetch_usage.sh" --fixture "$TMP_DIR/non-gemini.json" >/dev/null 2>&1; then
    fail "fetch_usage.sh accepted a non-Gemini (Claude) pool fixture"
fi
echo "  OK: non-Gemini pool fixture rejected"

echo "[4/6] Testing ci/check-package.py on real package/..."
python3 "$REPO_ROOT/ci/check-package.py" "$REPO_ROOT/package"

echo "[5/6] Testing ci/check-package.py static Plasma 6 guardrails (negative cases)..."
# 5a. XMLHttpRequest rejection
cp -R -p "$REPO_ROOT/package" "$TMP_DIR/pkg_xhr"
printf '\n// test\nItem { Component.onCompleted: { var x = new XMLHttpRequest(); } }\n' >> "$TMP_DIR/pkg_xhr/contents/ui/main.qml"
if python3 "$REPO_ROOT/ci/check-package.py" "$TMP_DIR/pkg_xhr" >/dev/null 2>&1; then
    fail "check-package.py failed to reject XMLHttpRequest"
fi

# 5b. cfg_usageCache rejection in configGeneral.qml
cp -R -p "$REPO_ROOT/package" "$TMP_DIR/pkg_cfg"
printf 'import QtQuick\nItem { property string cfg_usageCache: "" }\n' > "$TMP_DIR/pkg_cfg/contents/ui/configGeneral.qml"
if python3 "$REPO_ROOT/ci/check-package.py" "$TMP_DIR/pkg_cfg" >/dev/null 2>&1; then
    fail "check-package.py failed to reject cfg_usageCache in configGeneral.qml"
fi

# 5c. Dynamic connectSource command rejection
cp -R -p "$REPO_ROOT/package" "$TMP_DIR/pkg_dyn"
printf '\nItem { function run(ts) { ds.connectSource("sh fetch.sh " + ts) } }\n' >> "$TMP_DIR/pkg_dyn/contents/ui/main.qml"
if python3 "$REPO_ROOT/ci/check-package.py" "$TMP_DIR/pkg_dyn" >/dev/null 2>&1; then
    fail "check-package.py failed to reject dynamic connectSource command"
fi

# 5d. Forbidden serpentsoftware.de URL rejection (D-002)
cp -R -p "$REPO_ROOT/package" "$TMP_DIR/pkg_url"
python3 - "$TMP_DIR/pkg_url/metadata.json" <<'PY'
import json, pathlib, sys
p = pathlib.Path(sys.argv[1])
d = json.loads(p.read_text(encoding="utf-8"))
d["KPlugin"]["Website"] = "https://serpentsoftware.de/antigravity"
p.write_text(json.dumps(d, indent=4) + "\n", encoding="utf-8")
PY
if python3 "$REPO_ROOT/ci/check-package.py" "$TMP_DIR/pkg_url" >/dev/null 2>&1; then
    fail "check-package.py failed to reject serpentsoftware.de Website URL"
fi

# 5e. Guardrail #3: bare import QtQuick.LocalStorage outside CacheStore.qml must be rejected
cp -R -p "$REPO_ROOT/package" "$TMP_DIR/pkg_ls_bad"
printf 'import QtQuick\nimport QtQuick.LocalStorage\nItem {}\n' > "$TMP_DIR/pkg_ls_bad/contents/ui/main.qml"
if python3 "$REPO_ROOT/ci/check-package.py" "$TMP_DIR/pkg_ls_bad" >/dev/null 2>&1; then
    fail "check-package.py failed to reject bare import QtQuick.LocalStorage in main.qml"
fi

# 5f. Guardrail #3: import QtQuick.LocalStorage inside CacheStore.qml must be accepted
cp -R -p "$REPO_ROOT/package" "$TMP_DIR/pkg_ls_ok"
printf 'import QtQuick\nimport QtQuick.LocalStorage\nQtObject {}\n' > "$TMP_DIR/pkg_ls_ok/contents/ui/CacheStore.qml"
if ! python3 "$REPO_ROOT/ci/check-package.py" "$TMP_DIR/pkg_ls_ok" >/dev/null 2>&1; then
    fail "check-package.py rejected allowed import QtQuick.LocalStorage inside CacheStore.qml"
fi

# 5g. Guardrail #3: direct CacheStore instantiation in QML must be rejected
cp -R -p "$REPO_ROOT/package" "$TMP_DIR/pkg_cs_direct"
printf '\nItem { CacheStore { id: store } }\n' >> "$TMP_DIR/pkg_cs_direct/contents/ui/main.qml"
if python3 "$REPO_ROOT/ci/check-package.py" "$TMP_DIR/pkg_cs_direct" >/dev/null 2>&1; then
    fail "check-package.py failed to reject direct CacheStore instantiation in main.qml"
fi

# 5h. Guardrail #6 / D-012: --csrf_token local-RPC scraping in fetch_usage.sh must be rejected
cp -R -p "$REPO_ROOT/package" "$TMP_DIR/pkg_csrf"
printf '\nprintf "%%s\\n" "--csrf_token"\n' >> "$TMP_DIR/pkg_csrf/contents/scripts/fetch_usage.sh"
if python3 "$REPO_ROOT/ci/check-package.py" "$TMP_DIR/pkg_csrf" >/dev/null 2>&1; then
    fail "check-package.py failed to reject --csrf_token in fetch_usage.sh"
fi

# 5i. Guardrail #6 / D-012: undocumented internal Google endpoint in package/ must be rejected
cp -R -p "$REPO_ROOT/package" "$TMP_DIR/pkg_oauth_url"
printf '\nItem { property string u: "https://cloudcode-pa.googleapis.com/v1internal:retrieveUserQuotaSummary" }\n' >> "$TMP_DIR/pkg_oauth_url/contents/ui/main.qml"
if python3 "$REPO_ROOT/ci/check-package.py" "$TMP_DIR/pkg_oauth_url" >/dev/null 2>&1; then
    fail "check-package.py failed to reject cloudcode-pa.googleapis.com in package/"
fi

# 5j. Guardrail #6 / D-012: external Antigravity Desktop config/token path in package/ must be rejected
cp -R -p "$REPO_ROOT/package" "$TMP_DIR/pkg_oauth_cfg"
printf '\nTOKEN_FILE="/home/example/.config/Antigravity/token.json"\n' >> "$TMP_DIR/pkg_oauth_cfg/contents/scripts/fetch_usage.sh"
if python3 "$REPO_ROOT/ci/check-package.py" "$TMP_DIR/pkg_oauth_cfg" >/dev/null 2>&1; then
    fail "check-package.py failed to reject .config/Antigravity in package/"
fi
echo "  OK: static Plasma 6 guardrails catch forbidden patterns (and permit CacheStore.qml LocalStorage)"

echo "[6/6] Testing ci/build-plasmoid.sh version stamping and archive integrity..."
BUILD_OUT="$TMP_DIR/dist"
sh "$REPO_ROOT/ci/build-plasmoid.sh" "$BUILD_OUT"
ARCHIVE="$BUILD_OUT/antigravity-usage-${VERSION}.plasmoid"
if [ ! -f "$ARCHIVE" ]; then
    fail "expected .plasmoid archive at $ARCHIVE"
fi

python3 - "$ARCHIVE" "$VERSION" "$REPO_ROOT/package/metadata.json" <<'PY'
import json, pathlib, stat, sys, zipfile

archive_path = pathlib.Path(sys.argv[1])
expected_version = sys.argv[2]
tracked_meta_path = pathlib.Path(sys.argv[3])

tracked = json.loads(tracked_meta_path.read_text(encoding="utf-8"))
assert tracked["KPlugin"]["Version"] == "0.0.0-dev", (
    f"tracked package/metadata.json changed to {tracked['KPlugin']['Version']!r}"
)

with zipfile.ZipFile(archive_path, "r") as zf:
    names = set(zf.namelist())
    for required in ("metadata.json", "contents/ui/main.qml", "contents/scripts/fetch_usage.sh"):
        assert required in names, f"archive missing {required}"

    packaged_meta = json.loads(zf.read("metadata.json").decode("utf-8"))
    assert packaged_meta["KPlugin"]["Version"] == expected_version, (
        f"packaged metadata.json Version={packaged_meta['KPlugin']['Version']!r}, expected {expected_version!r}"
    )
    assert packaged_meta["KPlugin"]["Id"] == "io.github.vondor.antigravityusage"

    fetch_info = zf.getinfo("contents/scripts/fetch_usage.sh")
    mode = fetch_info.external_attr >> 16
    assert mode & stat.S_IXUSR, f"packaged fetch_usage.sh is not executable (mode={oct(mode)})"
PY
echo "  OK: .plasmoid archive verified with stamped version $VERSION and untouched tracked metadata.json"
echo "ALL TESTS PASSED"
