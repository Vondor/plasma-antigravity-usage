#!/bin/sh
# SPDX-FileCopyrightText: 2026 Fabian Drywa
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Synthetic and hostile test harness for versioning, Gemini-only quota fetcher
# (agy CLI primary/fallback, passive snapshot, hostile inputs), static Plasma 6
# package guardrails, and .plasmoid version-stamping pipeline.

set -eu

SCRIPT_DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH='' cd -- "$SCRIPT_DIR/.." && pwd)
FETCHER="$REPO_ROOT/package/contents/scripts/fetch_usage.sh"
TMP_DIR=$(mktemp -d)
cleanup() {
    rm -rf "$TMP_DIR"
}
trap cleanup EXIT INT TERM

fail() {
    echo "FAIL: $*" >&2
    exit 1
}

echo "[1/9] Testing ci/build-version.sh format and PR display flag..."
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

echo "[2/9] Testing fetch_usage.sh --fixture normalization (D-024 JSON, mixed agy JSON, TSV)..."
SAMPLE_OUT=$(sh "$FETCHER" --fixture "$REPO_ROOT/tests/fixtures/sample-usage.json")
MIXED_JSON_OUT=$(sh "$FETCHER" --fixture "$REPO_ROOT/tests/fixtures/agy-mixed-json.json")
MIXED_TSV_OUT=$(sh "$FETCHER" --fixture "$REPO_ROOT/tests/fixtures/agy-fallback-tsv.tsv")
GROUPS_JSON_OUT=$(sh "$FETCHER" --fixture "$REPO_ROOT/tests/fixtures/agy-usage-groups.json")

python3 - "$SAMPLE_OUT" "$MIXED_JSON_OUT" "$MIXED_TSV_OUT" "$GROUPS_JSON_OUT" <<'PY'
import json, sys

FORBIDDEN_TERMS = ("claude", "codex", "gpt", "openai", "anthropic")
REQUIRED_POOL_KEYS = {
    "id",
    "label",
    "five_hour_remaining_pct",
    "five_hour_reset_at",
    "weekly_remaining_pct",
    "weekly_reset_at",
}

def validate_ok_payload(raw: str, name: str, expected_source: str) -> dict:
    data = json.loads(raw)
    assert isinstance(data, dict), f"{name}: root must be object"
    assert data.get("schema_version") == 1, f"{name}: schema_version must be 1"
    assert data.get("source") == expected_source, f"{name}: source={data.get('source')!r} != {expected_source!r}"
    assert isinstance(data.get("fetched_at"), str) and data["fetched_at"], f"{name}: missing fetched_at"
    assert data.get("error") is None, f"{name}: expected error=null, got {data.get('error')!r}"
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
            assert "gemini" in low, f"{name}: non-Gemini pool slipped through: {val!r}"
            for bad in FORBIDDEN_TERMS:
                assert bad not in low, f"{name}: forbidden term {bad!r} in {val!r}"
        for pct_field in ("five_hour_remaining_pct", "weekly_remaining_pct"):
            pct = pool[pct_field]
            if pct is not None:
                assert isinstance(pct, (int, float)) and not isinstance(pct, bool), f"{name}: {pct_field} must be numeric"
                assert 0 <= pct <= 100, f"{name}: {pct_field} out of range 0..100: {pct}"
    return data

sample = validate_ok_payload(sys.argv[1], "sample-usage.json", "fixture")
assert [p["id"] for p in sample["pools"]] == ["gemini-models", "gemini-4-argon"]
assert sample["pools"][0]["five_hour_remaining_pct"] == 82
assert sample["pools"][0]["weekly_remaining_pct"] == 64

for label, raw in (
    ("agy-mixed-json.json", sys.argv[2]),
    ("agy-fallback-tsv.tsv", sys.argv[3]),
    ("agy-usage-groups.json", sys.argv[4]),
):
    parsed = validate_ok_payload(raw, label, "fixture")
    ids = [p["id"] for p in parsed["pools"]]
    assert ids == ["gemini-models", "gemini-4-argon"], f"{label}: unexpected pool order/set {ids}"
    primary, extra = parsed["pools"]
    assert primary["label"] == "Gemini Models"
    assert primary["five_hour_remaining_pct"] == 82, f"{label}: 5h={primary['five_hour_remaining_pct']}"
    assert primary["weekly_remaining_pct"] == 64, f"{label}: weekly(100-36)={primary['weekly_remaining_pct']}"
    assert primary["five_hour_reset_at"] == "2026-02-10T15:00:00Z"
    assert primary["weekly_reset_at"] == "2026-02-17T00:00:00Z"
    assert extra["label"] == "Gemini 4 Argon"
    assert extra["five_hour_remaining_pct"] is None, f"{label}: weekly-only pool must have null 5h pct"
    assert extra["weekly_remaining_pct"] == 90
PY
echo "  OK: fixture JSON and TSV inputs normalize to strict Gemini-only D-024 JSON"

echo "[3/9] Testing fetch_usage.sh --mode agy (primary JSON, BROWSER=/bin/false, TSV/JSON fallbacks)..."
FAKE_BIN_DIR="$TMP_DIR/fake-bin"
mkdir -p "$FAKE_BIN_DIR"
BROWSER_LOG="$TMP_DIR/browser-env.log"
FALLBACK_ARGS_LOG="$TMP_DIR/fallback-args.log"

# Stub 1: Primary `agy usage --json` succeeds and records BROWSER env.
cat > "$FAKE_BIN_DIR/agy-primary" <<EOF
#!/bin/sh
printf '%s\n' "\${BROWSER:-UNSET}" > "$BROWSER_LOG"
if [ "\${1:-}" = "usage" ] && [ "\${2:-}" = "--json" ]; then
    cat "$REPO_ROOT/tests/fixtures/agy-mixed-json.json"
    exit 0
fi
exit 1
EOF
chmod +x "$FAKE_BIN_DIR/agy-primary"

AGY_PRIMARY_OUT=$(AGY_BIN="$FAKE_BIN_DIR/agy-primary" sh "$FETCHER" --mode agy)
AGY_DEFAULT_OUT=$(AGY_BIN="$FAKE_BIN_DIR/agy-primary" sh "$FETCHER")
SEEN_BROWSER=$(cat "$BROWSER_LOG")
if [ "$SEEN_BROWSER" != "/bin/false" ]; then
    fail "expected BROWSER=/bin/false inside agy subprocess, got '$SEEN_BROWSER'"
fi

# Stub 2: `agy usage --json` unsupported -> falls back to `agy -p "/usage" --output-format json --print-timeout 45s` returning TSV.
cat > "$FAKE_BIN_DIR/agy-fallback-tsv" <<EOF
#!/bin/sh
if [ "\${1:-}" = "usage" ]; then
    echo "Unknown subcommand: usage" >&2
    exit 1
fi
printf '%s\n' "\$*" > "$FALLBACK_ARGS_LOG"
cat "$REPO_ROOT/tests/fixtures/agy-fallback-tsv.tsv"
exit 0
EOF
chmod +x "$FAKE_BIN_DIR/agy-fallback-tsv"

AGY_FALLBACK_TSV_OUT=$(AGY_BIN="$FAKE_BIN_DIR/agy-fallback-tsv" sh "$FETCHER" --mode agy)
FALLBACK_ARGS=$(cat "$FALLBACK_ARGS_LOG")
case "$FALLBACK_ARGS" in
    *"-p /usage"*"--print-timeout 45s"*) ;;
    *) fail "fallback invocation missing expected flags (-p /usage, --print-timeout 45s): '$FALLBACK_ARGS'" ;;
esac

# Stub 3: `--output-format` rejected -> falls back to plain `agy -p "/usage" --print-timeout 45s` returning wrapped JSON response.
cat > "$FAKE_BIN_DIR/agy-fallback-plain" <<EOF
#!/bin/sh
if [ "\${1:-}" = "usage" ]; then
    echo "Unknown subcommand: usage" >&2
    exit 1
fi
for arg in "\$@"; do
    if [ "\$arg" = "--output-format" ]; then
        echo "Error: unknown flag --output-format" >&2
        exit 2
    fi
done
python3 - "$REPO_ROOT/tests/fixtures/agy-fallback-tsv.tsv" <<'INNER'
import json, pathlib, sys
print(json.dumps({"response": pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")}))
INNER
exit 0
EOF
chmod +x "$FAKE_BIN_DIR/agy-fallback-plain"

AGY_FALLBACK_PLAIN_OUT=$(AGY_BIN="$FAKE_BIN_DIR/agy-fallback-plain" sh "$FETCHER" --mode agy)

# Stub 4: agy exists only in ~/.local/bin (official installer path) and not on PATH.
# The report must be read from the first call, so any fallback call fails the test.
FAKE_HOME="$TMP_DIR/fake-home"
mkdir -p "$FAKE_HOME/.local/bin"
cat > "$FAKE_HOME/.local/bin/agy-home-only" <<EOF
#!/bin/sh
if [ "\${1:-}" = "usage" ] && [ "\${2:-}" = "--json" ]; then
    cat "$REPO_ROOT/tests/fixtures/agy-usage-groups.json"
    exit 0
fi
exit 1
EOF
chmod +x "$FAKE_HOME/.local/bin/agy-home-only"
AGY_HOME_OUT=$(HOME="$FAKE_HOME" AGY_BIN=agy-home-only sh "$FETCHER" --mode agy)

python3 - "$AGY_PRIMARY_OUT" "$AGY_DEFAULT_OUT" "$AGY_FALLBACK_TSV_OUT" "$AGY_FALLBACK_PLAIN_OUT" "$AGY_HOME_OUT" <<'PY'
import json, sys

for name, raw in (
    ("agy-primary", sys.argv[1]),
    ("agy-default", sys.argv[2]),
    ("agy-fallback-tsv", sys.argv[3]),
    ("agy-fallback-plain", sys.argv[4]),
    ("agy-home-only", sys.argv[5]),
):
    data = json.loads(raw)
    assert data["schema_version"] == 1, name
    assert data["source"] == "agy", f"{name}: source={data['source']!r}"
    assert data["error"] is None, f"{name}: unexpected error {data['error']!r}"
    ids = [p["id"] for p in data["pools"]]
    assert ids == ["gemini-models", "gemini-4-argon"], f"{name}: unexpected pools {ids}"
    assert data["pools"][0]["five_hour_remaining_pct"] == 82, name
    assert data["pools"][0]["weekly_remaining_pct"] == 64, name
    assert data["pools"][1]["five_hour_remaining_pct"] is None, name
    assert data["pools"][1]["weekly_remaining_pct"] == 90, name
PY
echo "  OK: agy CLI primary JSON, BROWSER=/bin/false, and -p /usage TSV/wrapped fallbacks verified"

echo "[4/9] Testing fetch_usage.sh --mode agy operational errors (cli_missing, not_signed_in, timeout, payload_too_large)..."
# 4a. cli_missing
CLI_MISSING_OUT=$(AGY_BIN="$TMP_DIR/does-not-exist-agy" sh "$FETCHER" --mode agy)

# 4b. not_signed_in (must stop immediately without invoking fallback)
AUTH_CALL_COUNT="$TMP_DIR/auth-calls.log"
: > "$AUTH_CALL_COUNT"
cat > "$FAKE_BIN_DIR/agy-signed-out" <<EOF
#!/bin/sh
echo "call" >> "$AUTH_CALL_COUNT"
echo "Error: Not signed in. Please run 'agy' to authenticate." >&2
exit 1
EOF
chmod +x "$FAKE_BIN_DIR/agy-signed-out"
NOT_SIGNED_IN_OUT=$(AGY_BIN="$FAKE_BIN_DIR/agy-signed-out" sh "$FETCHER" --mode agy)
AUTH_CALLS=$(wc -l < "$AUTH_CALL_COUNT" | tr -d '[:space:]')
if [ "$AUTH_CALLS" -ne 1 ]; then
    fail "expected not_signed_in to stop after 1 CLI call, saw $AUTH_CALLS"
fi

# 4c. timeout (with FETCH_TIMEOUT_SECS=1 for fast deterministic test)
cat > "$FAKE_BIN_DIR/agy-slow" <<'EOF'
#!/bin/sh
sleep 10
EOF
chmod +x "$FAKE_BIN_DIR/agy-slow"
TIMEOUT_OUT=$(FETCH_TIMEOUT_SECS=1 AGY_BIN="$FAKE_BIN_DIR/agy-slow" sh "$FETCHER" --mode agy)

# 4d. payload_too_large (> 65536 bytes from CLI stdout)
cat > "$FAKE_BIN_DIR/agy-huge" <<'EOF'
#!/bin/sh
python3 -c 'import sys; sys.stdout.write("A" * 70000)'
EOF
chmod +x "$FAKE_BIN_DIR/agy-huge"
CLI_HUGE_OUT=$(AGY_BIN="$FAKE_BIN_DIR/agy-huge" sh "$FETCHER" --mode agy)

python3 - "$CLI_MISSING_OUT" "$NOT_SIGNED_IN_OUT" "$TIMEOUT_OUT" "$CLI_HUGE_OUT" <<'PY'
import json, sys

expected = [
    ("cli_missing", sys.argv[1]),
    ("not_signed_in", sys.argv[2]),
    ("timeout", sys.argv[3]),
    ("payload_too_large", sys.argv[4]),
]
for code, raw in expected:
    data = json.loads(raw)
    assert data["schema_version"] == 1, code
    assert data["source"] == "agy", f"{code}: source={data['source']!r}"
    assert data["pools"] == [], f"{code}: pools must be empty on error"
    assert isinstance(data["error"], dict), f"{code}: missing error dict"
    assert data["error"]["code"] == code, f"expected {code!r}, got {data['error']!r}"
    assert isinstance(data["error"]["message"], str) and data["error"]["message"], code
    if code == "not_signed_in":
        assert "agy" in data["error"]["message"].lower(), f"not_signed_in message should guide user to run agy: {data['error']['message']!r}"
PY
echo "  OK: cli_missing, not_signed_in, timeout, and CLI payload_too_large verified"

echo "[5/9] Testing fetch_usage.sh --mode snapshot (D-024 JSON, raw agy JSON, map shape, missing file)..."
SNAP_MAP="$TMP_DIR/snapshot-map.json"
cat > "$SNAP_MAP" <<'JSON'
{
  "quotas": {
    "Gemini Models": {
      "fiveHour": { "remainingPct": 77, "resetAt": "2026-02-10T15:00:00Z" },
      "weekly": { "usedPct": 25, "resetAt": "2026-02-17T00:00:00Z" }
    },
    "Claude and GPT models": {
      "fiveHour": { "remainingPct": 30 },
      "weekly": { "remainingPct": 40 }
    }
  }
}
JSON

SNAP_D024_OUT=$(SNAPSHOT_FILE="$REPO_ROOT/tests/fixtures/sample-usage.json" sh "$FETCHER" --mode snapshot)
SNAP_RAW_OUT=$(sh "$FETCHER" --snapshot "$REPO_ROOT/tests/fixtures/agy-mixed-json.json")
SNAP_MAP_OUT=$(sh "$FETCHER" --mode snapshot --snapshot "$SNAP_MAP")
SNAP_MISSING_OUT=$(SNAPSHOT_FILE="$TMP_DIR/nonexistent-snapshot.json" sh "$FETCHER" --mode snapshot)

python3 - "$SNAP_D024_OUT" "$SNAP_RAW_OUT" "$SNAP_MAP_OUT" "$SNAP_MISSING_OUT" <<'PY'
import json, sys

d024 = json.loads(sys.argv[1])
assert d024["source"] == "snapshot" and d024["error"] is None
assert [p["id"] for p in d024["pools"]] == ["gemini-models", "gemini-4-argon"]

raw = json.loads(sys.argv[2])
assert raw["source"] == "snapshot" and raw["error"] is None
assert [p["id"] for p in raw["pools"]] == ["gemini-models", "gemini-4-argon"]
assert raw["pools"][0]["weekly_remaining_pct"] == 64

mapped = json.loads(sys.argv[3])
assert mapped["source"] == "snapshot" and mapped["error"] is None
assert [p["id"] for p in mapped["pools"]] == ["gemini-models"]
assert mapped["pools"][0]["five_hour_remaining_pct"] == 77
assert mapped["pools"][0]["weekly_remaining_pct"] == 75

missing = json.loads(sys.argv[4])
assert missing["source"] == "snapshot"
assert missing["pools"] == []
assert missing["error"]["code"] == "snapshot_missing"
PY
echo "  OK: passive snapshot mode handles D-024 JSON, raw agy JSON, object map, and missing file"

echo "[6/9] Testing hostile inputs (non-Gemini-only, malformed, empty, oversized, clamping, shell metacharacters)..."
# 6a. non-Gemini-only fixture MUST exit non-zero in --fixture mode AND emit structured no_gemini_pools JSON
NON_GEM_FIXTURE_OUT=""
if NON_GEM_FIXTURE_OUT=$(sh "$FETCHER" --fixture "$REPO_ROOT/tests/fixtures/non-gemini-only.json"); then
    fail "fetch_usage.sh --fixture accepted non-gemini-only.json with exit 0"
fi
NON_GEM_SNAP_OUT=$(sh "$FETCHER" --snapshot "$REPO_ROOT/tests/fixtures/non-gemini-only.json")

# 6b. non-Gemini-only TSV
NON_GEM_TSV="$TMP_DIR/non-gemini.tsv"
printf 'Claude Models\t5h\t80%% remaining\t2026-02-10T15:00:00Z\nCodex GPT\tWeekly\t70%% remaining\t2026-02-17T00:00:00Z\n' > "$NON_GEM_TSV"
NON_GEM_TSV_OUT=""
if NON_GEM_TSV_OUT=$(sh "$FETCHER" --fixture "$NON_GEM_TSV"); then
    fail "fetch_usage.sh --fixture accepted non-Gemini-only TSV"
fi

# 6c. Malformed JSON
MALFORMED_FILE="$TMP_DIR/malformed.json"
printf '{"pools": [{"id": "gemini-models", bad json' > "$MALFORMED_FILE"
MALFORMED_OUT=""
if MALFORMED_OUT=$(sh "$FETCHER" --fixture "$MALFORMED_FILE"); then
    fail "fetch_usage.sh --fixture accepted malformed JSON"
fi

# 6d. Empty file
EMPTY_FILE="$TMP_DIR/empty.json"
: > "$EMPTY_FILE"
EMPTY_OUT=""
if EMPTY_OUT=$(sh "$FETCHER" --fixture "$EMPTY_FILE"); then
    fail "fetch_usage.sh --fixture accepted empty file"
fi

# 6e. Oversized file (> 65536 bytes)
OVERSIZED_FILE="$TMP_DIR/oversized.json"
python3 - "$OVERSIZED_FILE" <<'PY'
import pathlib, sys
pathlib.Path(sys.argv[1]).write_text('{"padding":"' + ('x' * 70000) + '"}', encoding="utf-8")
PY
OVERSIZED_FIX_OUT=""
if OVERSIZED_FIX_OUT=$(sh "$FETCHER" --fixture "$OVERSIZED_FILE"); then
    fail "fetch_usage.sh --fixture accepted oversized payload (> 65536 bytes)"
fi
OVERSIZED_SNAP_OUT=$(sh "$FETCHER" --snapshot "$OVERSIZED_FILE")

# 6f. Hostile edge cases: clamping (-5 -> 0, 140 -> 100, used 120 -> 0, 82.46 -> 82.5),
#     shell metacharacters never executed, invalid reset timestamp -> null, epoch -> ISO-8601
HOSTILE_OUT=$(sh "$FETCHER" --fixture "$REPO_ROOT/tests/fixtures/hostile-edge-cases.json")

# 6g. Invalid CLI argument -> exit 2
INVALID_RC=0
sh "$FETCHER" --unknown-flag >/dev/null 2>&1 || INVALID_RC=$?
if [ "$INVALID_RC" -ne 2 ]; then
    fail "expected exit code 2 for unknown flag, got $INVALID_RC"
fi

python3 - "$NON_GEM_FIXTURE_OUT" "$NON_GEM_SNAP_OUT" "$NON_GEM_TSV_OUT" \
    "$MALFORMED_OUT" "$EMPTY_OUT" "$OVERSIZED_FIX_OUT" "$OVERSIZED_SNAP_OUT" "$HOSTILE_OUT" <<'PY'
import json, sys

for name, raw, code in (
    ("non-gemini-fixture", sys.argv[1], "no_gemini_pools"),
    ("non-gemini-snap", sys.argv[2], "no_gemini_pools"),
    ("non-gemini-tsv", sys.argv[3], "no_gemini_pools"),
    ("malformed", sys.argv[4], "parse_error"),
    ("empty", sys.argv[5], "parse_error"),
    ("oversized-fixture", sys.argv[6], "payload_too_large"),
    ("oversized-snap", sys.argv[7], "payload_too_large"),
):
    data = json.loads(raw)
    assert data["pools"] == [], f"{name}: pools must be empty"
    assert data["error"]["code"] == code, f"{name}: expected {code!r}, got {data['error']!r}"

hostile = json.loads(sys.argv[8])
assert hostile["error"] is None, f"hostile edge cases failed: {hostile}"
assert len(hostile["pools"]) == 2, f"expected 2 Gemini pools (Anthropic stripped), got {hostile['pools']}"
primary, meta_pool = hostile["pools"]
assert primary["id"] == "gemini-models"
assert primary["five_hour_remaining_pct"] == 82.5, f"expected 82.5, got {primary['five_hour_remaining_pct']}"
assert primary["five_hour_reset_at"] == "2026-02-10T15:00:00Z", f"epoch conversion failed: {primary['five_hour_reset_at']}"
assert primary["weekly_remaining_pct"] == 0, f"used_pct=120 must clamp to 0, got {primary['weekly_remaining_pct']}"

assert meta_pool["five_hour_remaining_pct"] == 100, f"140 must clamp to 100, got {meta_pool['five_hour_remaining_pct']}"
assert meta_pool["weekly_remaining_pct"] == 0, f"-5 must clamp to 0, got {meta_pool['weekly_remaining_pct']}"
assert meta_pool["five_hour_reset_at"] is None, f"invalid reset timestamp must become null: {meta_pool['five_hour_reset_at']}"
# Verify shell metacharacters were preserved literally as JSON text, never expanded/executed
assert "$(id)" in meta_pool["label"] and "`uname`" in meta_pool["label"], f"label unexpectedly modified: {meta_pool['label']!r}"
assert "uid=" not in meta_pool["label"], "shell command substitution appears to have executed!"
PY
echo "  OK: hostile inputs (non-Gemini, malformed, empty, oversized, clamping, metacharacters) passed"

echo "[7/9] Testing ci/check-package.py on real package/..."
python3 "$REPO_ROOT/ci/check-package.py" "$REPO_ROOT/package"

echo "[8/9] Testing ci/check-package.py static Plasma 6 guardrails (negative cases)..."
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

# 5b2. cfg_usageSnapshot rejection in configSource.qml
cp -R -p "$REPO_ROOT/package" "$TMP_DIR/pkg_cfg_snap_bad"
printf 'import QtQuick\nItem { property string cfg_usageSnapshot: "" }\n' > "$TMP_DIR/pkg_cfg_snap_bad/contents/ui/configSource.qml"
if python3 "$REPO_ROOT/ci/check-package.py" "$TMP_DIR/pkg_cfg_snap_bad" >/dev/null 2>&1; then
    fail "check-package.py failed to reject cfg_usageSnapshot in configSource.qml"
fi

# 5b3. User-facing cfg_snapshotPath must be accepted in configSource.qml
cp -R -p "$REPO_ROOT/package" "$TMP_DIR/pkg_cfg_snap_ok"
printf 'import QtQuick\nItem { property string cfg_snapshotPath: "" }\n' > "$TMP_DIR/pkg_cfg_snap_ok/contents/ui/configSource.qml"
if ! python3 "$REPO_ROOT/ci/check-package.py" "$TMP_DIR/pkg_cfg_snap_ok" >/dev/null 2>&1; then
    fail "check-package.py rejected allowed cfg_snapshotPath in configSource.qml"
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

# 5k. Self-referencing QML binding (name: name) must be rejected
cp -R -p "$REPO_ROOT/package" "$TMP_DIR/pkg_self_bind"
printf '\nFullView {\n    trans: trans\n}\n' >> "$TMP_DIR/pkg_self_bind/contents/ui/main.qml"
if python3 "$REPO_ROOT/ci/check-package.py" "$TMP_DIR/pkg_self_bind" >/dev/null 2>&1; then
    fail "check-package.py failed to reject self-referencing QML binding"
fi
echo "  OK: static Plasma 6 guardrails catch forbidden patterns (and permit CacheStore.qml LocalStorage)"

echo "[9/9] Testing ci/build-plasmoid.sh version stamping and archive integrity..."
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
