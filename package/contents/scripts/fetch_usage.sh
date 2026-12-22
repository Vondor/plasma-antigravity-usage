#!/bin/sh
# SPDX-FileCopyrightText: 2026 Fabian Drywa
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Quota fetcher and normalizer for Antigravity Usage (D-005, D-006, D-009, D-012, D-024).
#
# Supports strictly constant CLI flags for Plasma5Support.DataSource:
#   fetch_usage.sh                    Default: --mode agy
#   fetch_usage.sh --mode agy         Invoke official `agy` CLI (`agy usage --json`,
#                                     fallback `agy -p "/usage"`), filter Gemini pools
#   fetch_usage.sh --mode snapshot    Read passive snapshot file
#                                     (${XDG_CACHE_HOME:-~/.cache}/plasma-antigravity-usage/usage.json)
#   fetch_usage.sh --snapshot <path>  Read passive snapshot file at explicit <path>
#   fetch_usage.sh --fixture <path>   Normalize a synthetic fixture (JSON or TSV)
#
# Environment overrides (primarily for automated tests):
#   AGY_BIN            Override `agy` binary path (default: agy)
#   SNAPSHOT_FILE      Override default passive snapshot file path
#   FETCH_TIMEOUT_SECS Override CLI timeout in seconds, 1..120 (default: 45)
#
# Exit code contract:
#   --mode agy / --mode snapshot: Always emit valid D-024 JSON on stdout and exit 0,
#     reporting operational errors in the JSON "error" object so Plasma DataSource
#     handles missing CLI, sign-in, timeout, or missing snapshot cleanly.
#   --fixture <path>: Emit the same D-024 JSON on stdout; exit 0 when error is null,
#     exit 1 when error is non-null.
#   Invalid CLI arguments: Print usage to stderr and exit 2.

set -eu

# Prevent any CLI invocation from launching an interactive browser window or prompts.
BROWSER=/bin/false
NO_COLOR=1
TERM=dumb
export BROWSER NO_COLOR TERM

MAX_BYTES=65536
MAX_READ_BYTES=65537
MAX_ERR_READ_BYTES=16385

TIMEOUT_SECS="${FETCH_TIMEOUT_SECS:-45}"
case "$TIMEOUT_SECS" in
    ''|*[!0-9]*)
        TIMEOUT_SECS=45
        ;;
    *)
        if [ "$TIMEOUT_SECS" -lt 1 ] || [ "$TIMEOUT_SECS" -gt 120 ]; then
            TIMEOUT_SECS=45
        fi
        ;;
esac

AGY_BIN="${AGY_BIN:-agy}"

if [ -n "${XDG_CACHE_HOME:-}" ]; then
    DEFAULT_SNAPSHOT="$XDG_CACHE_HOME/plasma-antigravity-usage/usage.json"
else
    DEFAULT_SNAPSHOT="${HOME:-/tmp}/.cache/plasma-antigravity-usage/usage.json"
fi
SNAPSHOT_PATH="${SNAPSHOT_FILE:-$DEFAULT_SNAPSHOT}"

TMP_DIR=""
trap 'if [ -n "$TMP_DIR" ] && [ -d "$TMP_DIR" ]; then rm -rf "$TMP_DIR"; fi' EXIT INT TERM

ensure_tmp_dir() {
    if [ -z "$TMP_DIR" ]; then
        TMP_DIR=$(mktemp -d)
    fi
}

utc_now() {
    date -u '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null || printf '%s' '1970-01-01T00:00:00Z'
}

# Emit a structured D-024 error payload using pure POSIX sh (safe even without python3).
# Inputs are internal constant codes/messages; quotes/backslashes are escaped defensively.
emit_error_json() {
    err_source="$1"
    err_code="$2"
    err_msg="$3"
    ts=$(utc_now)
    safe_msg=$(printf '%s' "$err_msg" | sed 's/\\/\\\\/g; s/"/\\"/g' | tr '\n\r\t' '   ')
    printf '{"schema_version": 1, "source": "%s", "fetched_at": "%s", "error": {"code": "%s", "message": "%s"}, "pools": []}\n' \
        "$err_source" "$ts" "$err_code" "$safe_msg"
}

file_size_bytes() {
    wc -c < "$1" | tr -d '[:space:]'
}

# Run a command with hard wall-clock timeout and strict stdout/stderr byte caps.
# Writes stdout to $1 (capped at MAX_READ_BYTES), stderr to $2 (capped at MAX_ERR_READ_BYTES),
# and command exit code to $3.
run_bounded_cmd() {
    out_file="$1"
    err_file="$2"
    rc_file="$3"
    shift 3

    : > "$out_file"
    : > "$err_file"
    printf '0\n' > "$rc_file"

    err_fifo="$TMP_DIR/err.fifo"
    rm -f "$err_fifo"
    mkfifo "$err_fifo"

    head -c "$MAX_ERR_READ_BYTES" < "$err_fifo" > "$err_file" &
    err_pid=$!

    (
        rc=0
        if command -v timeout >/dev/null 2>&1; then
            if timeout -k 1 1 true >/dev/null 2>&1; then
                timeout -k 5 "$TIMEOUT_SECS" "$@" 2>"$err_fifo" || rc=$?
            else
                timeout "$TIMEOUT_SECS" "$@" 2>"$err_fifo" || rc=$?
            fi
        else
            "$@" 2>"$err_fifo" || rc=$?
        fi
        printf '%s\n' "$rc" > "$rc_file"
    ) | head -c "$MAX_READ_BYTES" > "$out_file"

    wait "$err_pid" 2>/dev/null || true
}

# Normalize raw JSON or TSV/text payload into strict Gemini-only D-024 JSON.
# Always prints valid D-024 JSON to stdout.
# Returns:
#   0  -> success (error is null, >= 1 Gemini pool)
#   10 -> not_signed_in
#   11 -> payload_too_large
#   12 -> no_gemini_pools
#   13 -> parse_error
normalize_payload() {
    norm_source="$1"
    raw_file="$2"
    err_file="$3"
    cli_rc="$4"
    origin_path="$5"

    if ! command -v python3 >/dev/null 2>&1; then
        emit_error_json "$norm_source" "python_missing" \
            "python3 is required to parse quota output but was not found on PATH."
        return 13
    fi

    python3 - "$norm_source" "$raw_file" "$err_file" "$cli_rc" "$origin_path" "$MAX_BYTES" <<'PY'
import datetime
import json
import math
import os
import re
import sys

source = sys.argv[1]
raw_file = sys.argv[2]
err_file = sys.argv[3]
cli_rc = int(sys.argv[4]) if sys.argv[4].isdigit() else 1
origin_path = sys.argv[5]
max_bytes = int(sys.argv[6])

ANSI_RE = re.compile(r"\x1b(?:\[[0-9;?]*[ -/]*[@-~]|\][^\x07\x1b]*(?:\x07|\x1b\\)|[@-Z\\-_])")
CTRL_RE = re.compile(r"[\x00-\x1f\x7f]")
ISO_TS_RE = re.compile(
    r"\b(\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}(?::\d{2})?(?:\.\d+)?(?:Z|[+-]\d{2}:?\d{2})?)\b"
)
AUTH_RE = re.compile(
    r"(?i)("
    r"not\s+(?:signed|logged)\s+in|"
    r"(?:sign[- ]?in|log[- ]?in|auth(?:entication)?)\s+required|"
    r"please\s+(?:sign|log)\s+in|"
    r"run\s+['`\"]?agy(?:\s+login)?['`\"]?\s+to\s+(?:sign|log)\s+in|"
    r"\bunauthenticated\b|"
    r"\bunauthorized\b|"
    r"\b401\b.*(?:unauth|token|login|sign)|"
    r"session\s+(?:expired|missing|invalid)|"
    r"no\s+active\s+(?:login|session|account)|"
    r"auth_required|"
    r"not_signed_in"
    r")"
)

DENY_SUBSTRINGS = ("claude", "gpt", "codex", "openai", "anthropic")
PRIMARY_SLUGS = {"gemini", "gemini-models", "gemini-default", "gemini-primary", "gemini-all"}


def utc_now_iso() -> str:
    return datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def file_mtime_iso(path: str) -> str:
    if path:
        try:
            mtime = os.path.getmtime(path)
            dt = datetime.datetime.fromtimestamp(mtime, tz=datetime.timezone.utc)
            return dt.strftime("%Y-%m-%dT%H:%M:%SZ")
        except OSError:
            pass
    return utc_now_iso()


def clean_text(value: object, max_len: int = 120) -> str:
    if not isinstance(value, str):
        return ""
    text = ANSI_RE.sub("", value)
    text = CTRL_RE.sub(" ", text)
    text = re.sub(r"\s+", " ", text).strip()
    if len(text) > max_len:
        text = text[:max_len].rstrip()
    return text


def slugify(text: str) -> str:
    slug = re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")
    return slug[:64]


def is_gemini_only(raw_id: str, raw_label: str) -> bool:
    combined = f"{raw_id} {raw_label}".lower()
    if "gemini" not in combined:
        return False
    return not any(bad in combined for bad in DENY_SUBSTRINGS)


def canonical_pool_identity(raw_id: str, raw_label: str) -> tuple[str, str]:
    c_id = clean_text(raw_id, 80)
    c_label = clean_text(raw_label, 120)
    slug = slugify(c_id or c_label)
    if slug in PRIMARY_SLUGS:
        label = c_label if (c_label and c_label.lower() != "gemini" and "-" not in c_label) else "Gemini Models"
        if label.lower() == "gemini models":
            label = "Gemini Models"
        return "gemini-models", label
    if not slug:
        slug = "gemini-models"
    if not c_label:
        c_label = " ".join(part.capitalize() for part in slug.split("-"))
    return slug, c_label


def parse_pct(value: object, is_used: bool = False, is_fraction: bool = False):
    if value is None or isinstance(value, bool):
        return None
    num = None
    if isinstance(value, (int, float)):
        num = float(value)
    elif isinstance(value, str):
        s = clean_text(value, 40).rstrip("%").strip()
        if not s:
            return None
        try:
            num = float(s)
        except ValueError:
            return None
    else:
        return None

    if not math.isfinite(num):
        return None
    if is_fraction:
        num *= 100.0
    if is_used:
        num = 100.0 - num
    if num < 0.0:
        num = 0.0
    elif num > 100.0:
        num = 100.0
    rounded = round(num, 1)
    if rounded == int(rounded):
        return int(rounded)
    return rounded


def parse_timestamp(value: object):
    if value is None or isinstance(value, bool):
        return None
    if isinstance(value, (int, float)):
        if not math.isfinite(float(value)):
            return None
        ts = float(value)
        if 1_000_000_000_000 <= ts <= 9_999_999_999_999:
            ts = ts / 1000.0
        if 946_684_800 <= ts <= 4_102_444_800:
            dt = datetime.datetime.fromtimestamp(ts, tz=datetime.timezone.utc)
            return dt.strftime("%Y-%m-%dT%H:%M:%SZ")
        return None
    if isinstance(value, str):
        s = clean_text(value, 64)
        if not s or s.lower() in ("null", "none", "n/a", "-", "unknown"):
            return None
        m = ISO_TS_RE.fullmatch(s)
        if m:
            return m.group(1).replace(" ", "T")
    return None


def pick_first(d: dict, keys: tuple[str, ...]):
    for k in keys:
        if k in d and d[k] is not None:
            return d[k]
    return None


def extract_window_obj(win: object):
    if isinstance(win, (int, float, str)):
        return parse_pct(win, is_used=False), None
    if not isinstance(win, dict):
        return None, None

    pct = None
    rem_val = pick_first(
        win,
        (
            "remaining_pct",
            "remainingPct",
            "remaining_percent",
            "remainingPercent",
            "pct_remaining",
            "percent_remaining",
            "remaining",
            "left_pct",
            "leftPct",
            "available_pct",
            "availablePct",
        ),
    )
    if rem_val is not None:
        pct = parse_pct(rem_val, is_used=False)
    else:
        rem_frac = pick_first(win, ("remaining_fraction", "remainingFraction", "remaining_ratio", "remainingRatio"))
        if rem_frac is not None:
            pct = parse_pct(rem_frac, is_used=False, is_fraction=True)

    if pct is None:
        used_val = pick_first(
            win,
            (
                "used_pct",
                "usedPct",
                "used_percent",
                "usedPercent",
                "utilization_pct",
                "utilizationPct",
                "utilization",
                "consumed_pct",
                "consumedPct",
                "used",
            ),
        )
        if used_val is not None:
            pct = parse_pct(used_val, is_used=True)
        else:
            used_frac = pick_first(win, ("used_fraction", "usedFraction", "used_ratio", "usedRatio"))
            if used_frac is not None:
                pct = parse_pct(used_frac, is_used=True, is_fraction=True)

    reset_val = pick_first(
        win,
        (
            "reset_at",
            "resetAt",
            "resets_at",
            "resetsAt",
            "reset_time",
            "resetTime",
            "next_reset",
            "nextReset",
            "expires_at",
            "expiresAt",
            "reset",
        ),
    )
    return pct, parse_timestamp(reset_val)


def classify_window_name(name: object):
    if not isinstance(name, str):
        return None
    low = clean_text(name, 40).lower()
    if any(tok in low for tok in ("5h", "5-h", "5 h", "five_hour", "five-hour", "five hour", "fivehour", "short", "session")):
        return "five_hour"
    if any(tok in low for tok in ("weekly", "week", "7d", "7-d", "7 d", "seven_day", "seven-day", "seven day", "sevenday", "long")):
        return "weekly"
    return None


def merge_pool(pools_by_id: dict, order: list, raw_id: str, raw_label: str,
               five_pct, five_reset, week_pct, week_reset) -> bool:
    if five_pct is None and week_pct is None:
        return False
    cid, clabel = canonical_pool_identity(raw_id, raw_label)
    if cid not in pools_by_id:
        pools_by_id[cid] = {
            "id": cid,
            "label": clabel,
            "five_hour_remaining_pct": five_pct,
            "five_hour_reset_at": five_reset,
            "weekly_remaining_pct": week_pct,
            "weekly_reset_at": week_reset,
        }
        order.append(cid)
    else:
        entry = pools_by_id[cid]
        if five_pct is not None:
            entry["five_hour_remaining_pct"] = five_pct
        if five_reset is not None:
            entry["five_hour_reset_at"] = five_reset
        if week_pct is not None:
            entry["weekly_remaining_pct"] = week_pct
        if week_reset is not None:
            entry["weekly_reset_at"] = week_reset
    return True


def ingest_pool_item(item: object, fallback_name: str, pools_by_id: dict, order: list, state: dict) -> None:
    if not isinstance(item, dict):
        return

    raw_id = clean_text(pick_first(item, ("id", "pool_id", "poolId", "slug", "key")) or "", 80)
    raw_label = clean_text(
        pick_first(
            item,
            (
                "label",
                "name",
                "pool",
                "pool_name",
                "poolName",
                "model",
                "model_name",
                "modelName",
                "title",
                "display_name",
                "displayName",
            ),
        )
        or fallback_name
        or "",
        120,
    )
    if not raw_id and not raw_label:
        return

    five_pct = None
    five_reset = None
    week_pct = None
    week_reset = None

    # 1. Nested window objects
    five_obj = pick_first(item, ("five_hour", "fiveHour", "5h", "short_window", "shortWindow", "session"))
    if five_obj is not None:
        five_pct, five_reset = extract_window_obj(five_obj)

    week_obj = pick_first(item, ("weekly", "seven_day", "sevenDay", "7d", "week", "long_window", "longWindow"))
    if week_obj is not None:
        week_pct, week_reset = extract_window_obj(week_obj)

    # 2. Flat keys (override or fill missing)
    if five_pct is None:
        v = pick_first(
            item,
            (
                "five_hour_remaining_pct",
                "fiveHourRemainingPct",
                "five_hour_remaining",
                "fiveHourRemaining",
                "5h_remaining_pct",
                "short_window_remaining_pct",
            ),
        )
        if v is not None:
            five_pct = parse_pct(v, is_used=False)
        else:
            u = pick_first(
                item,
                (
                    "five_hour_used_pct",
                    "fiveHourUsedPct",
                    "five_hour_used",
                    "fiveHourUsed",
                    "5h_used_pct",
                    "five_hour_utilization",
                ),
            )
            if u is not None:
                five_pct = parse_pct(u, is_used=True)

    if five_reset is None:
        five_reset = parse_timestamp(
            pick_first(
                item,
                (
                    "five_hour_reset_at",
                    "fiveHourResetAt",
                    "five_hour_resets_at",
                    "fiveHourResetsAt",
                    "5h_reset_at",
                    "short_window_reset_at",
                ),
            )
        )

    if week_pct is None:
        v = pick_first(
            item,
            (
                "weekly_remaining_pct",
                "weeklyRemainingPct",
                "weekly_remaining",
                "weeklyRemaining",
                "seven_day_remaining_pct",
                "sevenDayRemainingPct",
                "7d_remaining_pct",
                "long_window_remaining_pct",
            ),
        )
        if v is not None:
            week_pct = parse_pct(v, is_used=False)
        else:
            u = pick_first(
                item,
                (
                    "weekly_used_pct",
                    "weeklyUsedPct",
                    "weekly_used",
                    "weeklyUsed",
                    "seven_day_used_pct",
                    "sevenDayUsedPct",
                    "7d_used_pct",
                    "weekly_utilization",
                ),
            )
            if u is not None:
                week_pct = parse_pct(u, is_used=True)

    if week_reset is None:
        week_reset = parse_timestamp(
            pick_first(
                item,
                (
                    "weekly_reset_at",
                    "weeklyResetAt",
                    "weekly_resets_at",
                    "weeklyResetsAt",
                    "seven_day_reset_at",
                    "sevenDayResetAt",
                    "7d_reset_at",
                    "long_window_reset_at",
                ),
            )
        )

    # 3. Single-window row object (window/period + remaining_pct/used_pct)
    if five_pct is None and week_pct is None:
        win_kind = classify_window_name(
            pick_first(item, ("window", "period", "interval", "bucket", "window_type", "windowType"))
        )
        single_pct, single_reset = extract_window_obj(item)
        if single_pct is not None:
            if win_kind == "weekly":
                week_pct, week_reset = single_pct, single_reset
            elif win_kind == "five_hour":
                five_pct, five_reset = single_pct, single_reset
            else:
                # Infer from label if possible, else default to five_hour
                inferred = classify_window_name(raw_label) or classify_window_name(raw_id)
                if inferred == "weekly":
                    week_pct, week_reset = single_pct, single_reset
                else:
                    five_pct, five_reset = single_pct, single_reset

    if five_pct is None and week_pct is None:
        return

    state["saw_quota_entry"] = True
    if not is_gemini_only(raw_id, raw_label):
        state["saw_non_gemini"] = True
        return

    merge_pool(pools_by_id, order, raw_id, raw_label, five_pct, five_reset, week_pct, week_reset)


def ingest_group(group: object, pools_by_id: dict, order: list, state: dict) -> None:
    """Merge one agy quota group (named pool with one bucket per window)."""
    if not isinstance(group, dict):
        return
    label = clean_text(group.get("name") or "", 120)
    buckets = group.get("buckets")
    if not label or not isinstance(buckets, list):
        return
    for bucket in buckets:
        if not isinstance(bucket, dict):
            continue
        # Unknown windows are skipped: never show them as a 5h or weekly value.
        kind = None
        for key in ("window", "id", "name"):
            if bucket.get(key):
                kind = classify_window_name(bucket[key])
                break
        pct, reset = extract_window_obj(bucket)
        if kind is None or pct is None:
            continue
        state["saw_quota_entry"] = True
        if not is_gemini_only("", label):
            state["saw_non_gemini"] = True
            continue
        if kind == "five_hour":
            merge_pool(pools_by_id, order, "", label, pct, reset, None, None)
        else:
            merge_pool(pools_by_id, order, "", label, None, None, pct, reset)


def parse_json_obj(obj: object, pools_by_id: dict, order: list, state: dict, depth: int = 0) -> None:
    if depth > 4:
        return

    if isinstance(obj, list):
        if len(obj) == 0:
            return
        for item in obj:
            ingest_pool_item(item, "", pools_by_id, order, state)
        return

    if not isinstance(obj, dict):
        return

    # Capture timestamp if provided at top level
    if not state.get("fetched_at"):
        ts = parse_timestamp(pick_first(obj, ("fetched_at", "fetchedAt", "timestamp", "updated_at", "updatedAt", "generated_at")))
        if ts:
            state["fetched_at"] = ts

    # Check explicit structured error object
    err_obj = obj.get("error")
    if isinstance(err_obj, dict):
        code = clean_text(err_obj.get("code") or "", 64).lower()
        msg = clean_text(err_obj.get("message") or "", 240)
        if code in ("not_signed_in", "unauthenticated", "unauthorized", "auth_required"):
            state["auth_error"] = msg or "Not signed in to Antigravity CLI. Run 'agy' in a terminal to sign in, then refresh."
            return
        if code and not obj.get("pools"):
            state["explicit_error"] = (code, msg or "Quota source reported an error.")

    # Real `agy` report shape: groups[].buckets[] (wrapped in command.data by both
    # `agy usage --json` and `agy -p "/usage" --output-format json`).
    groups = obj.get("groups")
    if isinstance(groups, list):
        state["saw_valid_container"] = True
        for group in groups:
            ingest_group(group, pools_by_id, order, state)
        return

    # Look for pool collections
    container_found = False
    for key in ("pools", "quotas", "models", "buckets", "entries", "limits", "windows", "items"):
        if key in obj:
            val = obj[key]
            if isinstance(val, list):
                container_found = True
                state["saw_valid_container"] = True
                for item in val:
                    ingest_pool_item(item, "", pools_by_id, order, state)
            elif isinstance(val, dict):
                container_found = True
                state["saw_valid_container"] = True
                for k_name, v_item in val.items():
                    if isinstance(v_item, dict):
                        ingest_pool_item(v_item, str(k_name), pools_by_id, order, state)

    if container_found:
        return

    # Unwrap nested data/usage/quota envelopes
    for key in ("command", "data", "usage", "quota", "summary", "payload"):
        nested = obj.get(key)
        if isinstance(nested, (dict, list)):
            parse_json_obj(nested, pools_by_id, order, state, depth + 1)
            if pools_by_id or state["saw_valid_container"] or state["saw_quota_entry"]:
                return

    # Single-pool dict?
    ingest_pool_item(obj, "", pools_by_id, order, state)
    if pools_by_id or state["saw_quota_entry"]:
        return

    # CLI JSON wrapper carrying text output (e.g. `agy -p "/usage" --output-format json`)
    for key in ("response", "result", "output", "text", "content", "stdout", "message"):
        val = obj.get(key)
        if isinstance(val, str) and val.strip():
            parse_text_payload(val, pools_by_id, order, state, depth + 1)
            if pools_by_id or state["saw_quota_entry"] or state["saw_valid_container"]:
                return


def parse_pct_phrase(text: str, default_is_used: bool = False):
    m = re.search(r"([+-]?\d+(?:\.\d+)?)\s*%", text)
    if not m:
        return None
    low = text.lower()
    if any(w in low for w in ("used", "consumed", "utilized", "spent")):
        is_used = True
    elif any(w in low for w in ("remaining", "left", "available", "free")):
        is_used = False
    else:
        is_used = default_is_used
    return parse_pct(m.group(1), is_used=is_used)


def parse_text_payload(text: str, pools_by_id: dict, order: list, state: dict, depth: int = 0) -> None:
    if depth > 4:
        return
    cleaned = ANSI_RE.sub("", text).strip()
    if not cleaned:
        return

    # Strip markdown code fences if present
    fence = re.search(r"```(?:json)?\s*\n(.*?)\n```", cleaned, re.DOTALL | re.IGNORECASE)
    if fence:
        candidate = fence.group(1).strip()
        try:
            parsed = json.loads(candidate)
            parse_json_obj(parsed, pools_by_id, order, state, depth + 1)
            if pools_by_id or state["saw_valid_container"] or state["saw_quota_entry"]:
                return
        except json.JSONDecodeError:
            cleaned = candidate

    # Try direct JSON parse (handles wrapped JSON text)
    if cleaned.startswith("{") or cleaned.startswith("["):
        try:
            parsed = json.loads(cleaned)
            parse_json_obj(parsed, pools_by_id, order, state, depth + 1)
            return
        except json.JSONDecodeError:
            pass

    # Parse TSV / pipe / spaced table lines or colon summary lines
    default_is_used = False
    for raw_line in cleaned.splitlines():
        line = raw_line.strip()
        if not line:
            continue
        if re.fullmatch(r"[-=+|:\s]+", line):
            continue

        # Detect header lines and column semantics
        if re.search(r"(?i)\b(pool|model)\b", line) and re.search(r"(?i)\b(window|period|remaining|used|quota|usage|reset)\b", line) and "%" not in line:
            low_hdr = line.lower()
            if "used" in low_hdr and "remaining" not in low_hdr:
                default_is_used = True
            elif "remaining" in low_hdr:
                default_is_used = False
            continue

        # Split columns: prefer tab, then pipe, then 2+ spaces
        if "\t" in line:
            cols = [c.strip() for c in line.split("\t") if c.strip()]
        elif "|" in line:
            cols = [c.strip() for c in line.strip("|").split("|") if c.strip()]
        else:
            cols = [c.strip() for c in re.split(r"\s{2,}", line) if c.strip()]

        # Case 1: Table/TSV row with >= 3 columns (pool, window, pct, [reset])
        if len(cols) >= 3:
            pool_name = clean_text(cols[0], 120)
            win_kind = None
            pct_val = None
            reset_val = None

            for col in cols[1:]:
                if win_kind is None:
                    wk = classify_window_name(col)
                    if wk is not None and "%" not in col:
                        win_kind = wk
                        continue
                if reset_val is None:
                    ts_m = ISO_TS_RE.search(col)
                    if ts_m:
                        reset_val = ts_m.group(1).replace(" ", "T")
                if pct_val is None and "%" in col:
                    pct_val = parse_pct_phrase(col, default_is_used=default_is_used)
                elif pct_val is None and re.fullmatch(r"[+-]?\d+(?:\.\d+)?", col):
                    pct_val = parse_pct(col, is_used=default_is_used)

            if pool_name and win_kind and pct_val is not None:
                state["saw_quota_entry"] = True
                if not is_gemini_only("", pool_name):
                    state["saw_non_gemini"] = True
                    continue
                if win_kind == "five_hour":
                    merge_pool(pools_by_id, order, "", pool_name, pct_val, reset_val, None, None)
                else:
                    merge_pool(pools_by_id, order, "", pool_name, None, None, pct_val, reset_val)
                continue

        # Case 2: Inline summary line e.g. "Gemini Models: 5h 82% remaining (...), weekly 64% remaining (...)"
        if ":" in line and "%" in line:
            pool_part, rest = line.split(":", 1)
            pool_name = clean_text(pool_part, 120)
            if pool_name:
                five_pct = None
                five_reset = None
                week_pct = None
                week_reset = None
                for seg in re.split(r"[,;]", rest):
                    wk = classify_window_name(seg)
                    p = parse_pct_phrase(seg, default_is_used=default_is_used)
                    ts_m = ISO_TS_RE.search(seg)
                    ts = ts_m.group(1).replace(" ", "T") if ts_m else None
                    if wk == "five_hour" and p is not None:
                        five_pct, five_reset = p, ts
                    elif wk == "weekly" and p is not None:
                        week_pct, week_reset = p, ts
                if five_pct is not None or week_pct is not None:
                    state["saw_quota_entry"] = True
                    if not is_gemini_only("", pool_name):
                        state["saw_non_gemini"] = True
                        continue
                    merge_pool(pools_by_id, order, "", pool_name, five_pct, five_reset, week_pct, week_reset)


def emit(payload: dict, rc: int) -> None:
    sys.stdout.write(json.dumps(payload, indent=2) + "\n")
    raise SystemExit(rc)


try:
    with open(raw_file, "rb") as f:
        raw_bytes = f.read(max_bytes + 1)
except OSError:
    emit(
        {
            "schema_version": 1,
            "source": source,
            "fetched_at": utc_now_iso(),
            "error": {"code": "parse_error", "message": "Unable to read captured quota output."},
            "pools": [],
        },
        13,
    )

if len(raw_bytes) > max_bytes:
    emit(
        {
            "schema_version": 1,
            "source": source,
            "fetched_at": utc_now_iso(),
            "error": {
                "code": "payload_too_large",
                "message": f"Quota payload exceeded the {max_bytes}-byte safety limit and was rejected.",
            },
            "pools": [],
        },
        11,
    )

err_text = ""
if err_file and os.path.isfile(err_file):
    try:
        with open(err_file, "rb") as ef:
            err_text = ANSI_RE.sub("", ef.read(16384).decode("utf-8", errors="replace"))
    except OSError:
        err_text = ""

raw_text = raw_bytes.decode("utf-8", errors="replace")

pools_by_id: dict = {}
order: list = []
state: dict = {
    "fetched_at": None,
    "saw_valid_container": False,
    "saw_quota_entry": False,
    "saw_non_gemini": False,
    "auth_error": None,
    "explicit_error": None,
}

stripped = raw_text.strip()
if stripped:
    if stripped.startswith("{") or stripped.startswith("["):
        try:
            parsed_json = json.loads(stripped)
            parse_json_obj(parsed_json, pools_by_id, order, state)
        except json.JSONDecodeError:
            # Not valid JSON; check if text/TSV parser can extract anything only if non-JSON
            pass
    else:
        parse_text_payload(raw_text, pools_by_id, order, state)

fetched_at = state["fetched_at"] or (file_mtime_iso(origin_path) if source in ("snapshot", "fixture") else utc_now_iso())

if state["auth_error"]:
    emit(
        {
            "schema_version": 1,
            "source": source,
            "fetched_at": fetched_at,
            "error": {"code": "not_signed_in", "message": state["auth_error"]},
            "pools": [],
        },
        10,
    )

if pools_by_id:
    ordered_ids = []
    if "gemini-models" in pools_by_id:
        ordered_ids.append("gemini-models")
    for pid in order:
        if pid != "gemini-models":
            ordered_ids.append(pid)
    emit(
        {
            "schema_version": 1,
            "source": source,
            "fetched_at": fetched_at,
            "error": None,
            "pools": [pools_by_id[pid] for pid in ordered_ids],
        },
        0,
    )

# No Gemini pools parsed: classify error cleanly.
combined_diag = f"{raw_text}\n{err_text}"
if AUTH_RE.search(combined_diag):
    emit(
        {
            "schema_version": 1,
            "source": source,
            "fetched_at": fetched_at,
            "error": {
                "code": "not_signed_in",
                "message": "Not signed in to Antigravity CLI. Run 'agy' in a terminal to sign in, then refresh.",
            },
            "pools": [],
        },
        10,
    )

if state["explicit_error"] and not state["saw_non_gemini"]:
    code, msg = state["explicit_error"]
    emit(
        {
            "schema_version": 1,
            "source": source,
            "fetched_at": fetched_at,
            "error": {"code": code, "message": msg},
            "pools": [],
        },
        13,
    )

if state["saw_non_gemini"] or state["saw_valid_container"]:
    emit(
        {
            "schema_version": 1,
            "source": source,
            "fetched_at": fetched_at,
            "error": {
                "code": "no_gemini_pools",
                "message": "No Gemini quota pools were found in the quota data.",
            },
            "pools": [],
        },
        12,
    )

if not stripped and cli_rc != 0:
    msg = "Antigravity CLI exited with an error and returned no quota data."
elif not stripped:
    msg = "Quota source returned empty output."
else:
    msg = "Unable to parse quota output as supported JSON or TSV format."

emit(
    {
        "schema_version": 1,
        "source": source,
        "fetched_at": fetched_at,
        "error": {"code": "parse_error", "message": msg},
        "pools": [],
    },
    13,
)
PY
}

is_timeout_rc() {
    case "$1" in
        124|137|143) return 0 ;;
        *) return 1 ;;
    esac
}

run_agy_mode() {
    case "$AGY_BIN" in
        */*)
            if [ ! -f "$AGY_BIN" ] || [ ! -x "$AGY_BIN" ]; then
                emit_error_json "agy" "cli_missing" \
                    "Official 'agy' CLI not found on PATH. Install the Antigravity CLI or switch to passive snapshot mode."
                exit 0
            fi
            ;;
        *)
            # The official Linux installer uses ~/.local/bin, which is often added to PATH
            # only in the shell's rc file and is then missing in the Plasma session.
            if ! command -v "$AGY_BIN" >/dev/null 2>&1 \
                && [ -n "${HOME:-}" ] \
                && [ -f "$HOME/.local/bin/$AGY_BIN" ] \
                && [ -x "$HOME/.local/bin/$AGY_BIN" ]; then
                AGY_BIN="$HOME/.local/bin/$AGY_BIN"
            fi
            if ! command -v "$AGY_BIN" >/dev/null 2>&1; then
                emit_error_json "agy" "cli_missing" \
                    "Official 'agy' CLI not found on PATH. Install the Antigravity CLI or switch to passive snapshot mode."
                exit 0
            fi
            ;;
    esac

    ensure_tmp_dir

    # Attempt 1: Primary CLI subcommand `agy usage --json`
    out1="$TMP_DIR/out1.raw"
    err1="$TMP_DIR/err1.raw"
    rc1_file="$TMP_DIR/rc1.txt"
    norm1="$TMP_DIR/norm1.json"

    run_bounded_cmd "$out1" "$err1" "$rc1_file" "$AGY_BIN" usage --json
    sz1=$(file_size_bytes "$out1")
    if [ "$sz1" -gt "$MAX_BYTES" ]; then
        emit_error_json "agy" "payload_too_large" \
            "Quota payload exceeded the ${MAX_BYTES}-byte safety limit and was rejected."
        exit 0
    fi
    rc1=$(cat "$rc1_file" 2>/dev/null || printf '0')
    if is_timeout_rc "$rc1"; then
        emit_error_json "agy" "timeout" \
            "Antigravity CLI timed out after ${TIMEOUT_SECS}s. Check your connection or try refreshing again."
        exit 0
    fi

    norm1_rc=0
    normalize_payload "agy" "$out1" "$err1" "$rc1" "" > "$norm1" || norm1_rc=$?
    if [ "$norm1_rc" -eq 0 ] || [ "$norm1_rc" -eq 10 ] || [ "$norm1_rc" -eq 11 ]; then
        cat "$norm1"
        exit 0
    fi
    if [ "$norm1_rc" -eq 12 ] && [ "$rc1" -eq 0 ]; then
        cat "$norm1"
        exit 0
    fi

    # Attempt 2: Fallback CLI `agy -p "/usage" --output-format json --print-timeout <N>s`
    out2="$TMP_DIR/out2.raw"
    err2="$TMP_DIR/err2.raw"
    rc2_file="$TMP_DIR/rc2.txt"
    norm2="$TMP_DIR/norm2.json"

    run_bounded_cmd "$out2" "$err2" "$rc2_file" \
        "$AGY_BIN" -p "/usage" --output-format json --print-timeout "${TIMEOUT_SECS}s"
    sz2=$(file_size_bytes "$out2")
    if [ "$sz2" -gt "$MAX_BYTES" ]; then
        emit_error_json "agy" "payload_too_large" \
            "Quota payload exceeded the ${MAX_BYTES}-byte safety limit and was rejected."
        exit 0
    fi
    rc2=$(cat "$rc2_file" 2>/dev/null || printf '0')
    if is_timeout_rc "$rc2"; then
        emit_error_json "agy" "timeout" \
            "Antigravity CLI timed out after ${TIMEOUT_SECS}s. Check your connection or try refreshing again."
        exit 0
    fi

    norm2_rc=0
    normalize_payload "agy" "$out2" "$err2" "$rc2" "" > "$norm2" || norm2_rc=$?
    if [ "$norm2_rc" -eq 0 ] || [ "$norm2_rc" -eq 10 ] || [ "$norm2_rc" -eq 11 ]; then
        cat "$norm2"
        exit 0
    fi
    if [ "$norm2_rc" -eq 12 ] && [ "$rc2" -eq 0 ]; then
        cat "$norm2"
        exit 0
    fi

    # Attempt 3: Plain print fallback if `--output-format` is unsupported by this `agy` version
    if [ "$rc2" -ne 0 ] && grep -Eiq 'output-format|unknown (flag|option)|unrecognized' "$err2" "$out2" 2>/dev/null; then
        out3="$TMP_DIR/out3.raw"
        err3="$TMP_DIR/err3.raw"
        rc3_file="$TMP_DIR/rc3.txt"
        norm3="$TMP_DIR/norm3.json"

        run_bounded_cmd "$out3" "$err3" "$rc3_file" \
            "$AGY_BIN" -p "/usage" --print-timeout "${TIMEOUT_SECS}s"
        sz3=$(file_size_bytes "$out3")
        if [ "$sz3" -gt "$MAX_BYTES" ]; then
            emit_error_json "agy" "payload_too_large" \
                "Quota payload exceeded the ${MAX_BYTES}-byte safety limit and was rejected."
            exit 0
        fi
        rc3=$(cat "$rc3_file" 2>/dev/null || printf '0')
        if is_timeout_rc "$rc3"; then
            emit_error_json "agy" "timeout" \
                "Antigravity CLI timed out after ${TIMEOUT_SECS}s. Check your connection or try refreshing again."
            exit 0
        fi

        normalize_payload "agy" "$out3" "$err3" "$rc3" "" > "$norm3" || true
        cat "$norm3"
        exit 0
    fi

    cat "$norm2"
    exit 0
}

run_file_mode() {
    file_source="$1"
    file_path="$2"
    exit_nonzero_on_error="$3"

    if [ ! -f "$file_path" ] || [ ! -r "$file_path" ]; then
        emit_error_json "$file_source" "snapshot_missing" \
            "Snapshot file not found or unreadable. Save a usage snapshot or switch to CLI mode."
        if [ "$exit_nonzero_on_error" = "1" ]; then
            exit 1
        fi
        exit 0
    fi

    ensure_tmp_dir
    out_file="$TMP_DIR/file.raw"
    head -c "$MAX_READ_BYTES" "$file_path" > "$out_file"

    byte_count=$(file_size_bytes "$out_file")
    if [ "$byte_count" -gt "$MAX_BYTES" ]; then
        emit_error_json "$file_source" "payload_too_large" \
            "Quota payload exceeded the ${MAX_BYTES}-byte safety limit and was rejected."
        if [ "$exit_nonzero_on_error" = "1" ]; then
            exit 1
        fi
        exit 0
    fi

    norm_out="$TMP_DIR/norm.json"
    norm_rc=0
    normalize_payload "$file_source" "$out_file" "" "0" "$file_path" > "$norm_out" || norm_rc=$?
    cat "$norm_out"

    if [ "$exit_nonzero_on_error" = "1" ] && [ "$norm_rc" -ne 0 ]; then
        exit 1
    fi
    exit 0
}

usage() {
    cat <<'EOF'
Usage: fetch_usage.sh [--mode agy|snapshot] [--snapshot <path>] [--fixture <path>]
EOF
}

MODE="agy"
FIXTURE_PATH=""
MODE_SET=0

while [ "$#" -gt 0 ]; do
    case "$1" in
        --mode)
            if [ "$#" -lt 2 ] || [ -z "$2" ]; then
                usage >&2
                exit 2
            fi
            MODE="$2"
            MODE_SET=1
            shift 2
            ;;
        --mode=*)
            MODE="${1#--mode=}"
            MODE_SET=1
            shift
            ;;
        --snapshot)
            if [ "$#" -lt 2 ] || [ -z "$2" ]; then
                usage >&2
                exit 2
            fi
            SNAPSHOT_PATH="$2"
            if [ "$MODE_SET" -eq 0 ]; then
                MODE="snapshot"
            fi
            shift 2
            ;;
        --fixture)
            if [ "$#" -lt 2 ] || [ -z "$2" ]; then
                usage >&2
                exit 2
            fi
            FIXTURE_PATH="$2"
            MODE="fixture"
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Error: unknown argument '$1'" >&2
            usage >&2
            exit 2
            ;;
    esac
done

case "$MODE" in
    agy)
        run_agy_mode
        ;;
    snapshot)
        run_file_mode "snapshot" "$SNAPSHOT_PATH" "0"
        ;;
    fixture)
        run_file_mode "fixture" "$FIXTURE_PATH" "1"
        ;;
    *)
        echo "Error: unknown mode '$MODE' (expected 'agy' or 'snapshot')" >&2
        usage >&2
        exit 2
        ;;
esac
