<!-- SPDX-FileCopyrightText: 2026 Fabian Drywa -->
<!-- SPDX-License-Identifier: GPL-3.0-or-later -->

# Architecture

Antigravity Usage (`io.github.vondor.antigravityusage`) is a pure KDE Plasma 6 widget (`X-Plasma-API-Minimum-Version: 6.0`) backed by a POSIX `sh` fetcher script. It contains no compiled C++ or Rust binaries and displays **Gemini quota pools only** (D-006).

## Component & Data-Flow Overview

```text
  Data Sources (user-selected in Settings, D-005)
  ┌─────────────────────────────────────────────────────────────────────┐
  │ 1. Primary CLI:   agy usage --json                                  │
  │ 2. Fallback CLI:  agy -p "/usage" (TSV / JSON output)               │
  │ 3. Passive file:  ~/.cache/plasma-antigravity-usage/usage.json      │
  └───────────────────────────────┬─────────────────────────────────────┘
                                  │
                                  ▼
  ┌─────────────────────────────────────────────────────────────────────┐
  │ package/contents/scripts/fetch_usage.sh  (POSIX sh)                 │
  │  • --print-timeout 45s, output byte cap, BROWSER=/bin/false         │
  │  • Strict Gemini-only pool filter (excludes Claude & GPT/Codex)     │
  │  • Emits normalized, bounded JSON on stdout                         │
  └───────────────────────────────┬─────────────────────────────────────┘
                                  │ constant command string only (D-009)
                                  ▼
  ┌─────────────────────────────────────────────────────────────────────┐
  │ Plasma5Support.DataSource (executable engine)                       │
  │  • Fixed command paths; no timestamps/flags interpolated into cmd   │
  └───────────────────────────────┬─────────────────────────────────────┘
                                  │
                                  ▼
  ┌─────────────────────────────────────────────────────────────────────┐
  │ package/contents/ui/main.qml + usageparser.js + CacheStore.qml      │
  │  • Parses & validates normalized JSON                               │
  │  • CacheStore loads QtQuick.LocalStorage behind a lazy Loader       │
  │    with fallback to hidden config keys                              │
  │  • Manual on-click refresh by default; opt-in auto-refresh timer    │
  └──────────────┬───────────────────────────────────────┬──────────────┘
                 │                                       │
                 ▼                                       ▼
  ┌──────────────────────────────┐     ┌────────────────────────────────┐
  │ CompactView.qml (Panel)      │     │ FullView.qml (Popup)           │
  │  • Gemini Models 5h + Weekly │     │  • UsageRing (5h & Weekly)     │
  │  • Responsive panel sizing   │     │  • ModelRow (extra Gemini      │
  │    with zero layout loops    │     │    pools, e.g. Gemini 4 Argon) │
  │                              │     │  • TrendChart (7-day history)  │
  │                              │     │  • Manual refresh & timestamp  │
  │                              │     │  • Translations.qml (15 langs) │
  └──────────────────────────────┘     └────────────────────────────────┘
```

## Layer Breakdown

### 1. Data Sources & Refresh Modes (D-005, D-045)

- **Official `agy` CLI mode (`--mode agy`):** Cascades `agy usage --json` -> `agy -p "/usage" --output-format json` -> plain `agy -p "/usage"` (TSV/table), short-circuiting on terminal errors (`cli_missing`, `not_signed_in`, `timeout`, `payload_too_large`, `no_gemini_pools`).
- **Passive snapshot file mode (`--mode snapshot`):** Reads `~/.cache/plasma-antigravity-usage/usage.json` (or a custom path supplied via the `SNAPSHOT_FILE` environment variable or `--snapshot <path>`) without invoking `agy` or initiating any network request. Users or external scripts may refresh this file on their own schedule.
- **Real `agy` report layout:** `agy usage --json` returns `command.data.groups[]`, each group (pool) holding `buckets[]` with `window` (`5h` or `weekly`), `remaining_fraction` (0 to 1) and `reset_time`. Unknown windows and buckets without a value are skipped, never guessed. Synthetic example: `tests/fixtures/agy-usage-groups.json`.
- **Finding `agy`:** the fetcher uses `PATH` first, then `~/.local/bin/agy`, where the official Linux installer puts it. That folder is often added only in the shell's rc file, so a Plasma session may not have it.
- **Refresh policy:** Defaults to **manual on-click refresh** so the widget never generates background CLI or network traffic on its own. An optional auto-refresh interval (`5..120` minutes, default `15`) is available in Settings with an always-visible consumer-ToS notice citing Google AI Developers Forum `#203369` (D-057).

### 2. Fetcher Script (`package/contents/scripts/fetch_usage.sh`)

- Pure POSIX `sh` (validated by `shellcheck` via `ci/lint.sh`) with an embedded stdlib `python3` normalizer (D-046).
- Applies strict subprocess hygiene: `BROWSER=/bin/false`, `NO_COLOR=1`, a 45s wall-clock timeout, `--print-timeout 45s` on `-p "/usage"` fallbacks, and a `65536`-byte stdout cap so background invocation can never spawn an interactive OAuth browser window or unbounded output (D-045).
- Filters quota pools strictly to Gemini pools (D-006, D-047): canonicalizes `Gemini Models` (`id: "gemini-models"`, 5-hour and Weekly windows) first, preserves any additional Gemini-specific pools in order (for example `Gemini 4 Argon`), and drops Claude and GPT/Codex pools.
- Emits a compact, normalized D-024 JSON payload (with structured `"error"` codes per D-048) so QML never parses raw CLI formatting directly.

### 3. QML Data Layer, Cache & Plasma 6 Guardrails (D-009)

- **`Plasma5Support.DataSource` (`executable` engine) in `main.qml`:** Command strings passed to `connectSource` are strictly **constant** (`--mode agy` for CLI mode; `--mode snapshot` or `env SNAPSHOT_FILE=<quoted-path> ... --mode snapshot` for passive mode, disconnected before reconnecting on refresh, D-049, D-060). Plasma 6 retains every distinct executable source string in memory for the lifetime of `plasmashell`; dynamic per-call arguments or timestamps cause ~5.6 MB/min leaks.
- **`usageparser.js`:** Pure-JS `.pragma library` defense-in-depth parser validating `schema_version === 1`, re-enforcing Gemini-only filtering, clamping percentages to `[0, 100]`, and managing 7-day trend history deduplicated within 15 minutes and capped at 168 points (D-052).
- **No `XMLHttpRequest` for local files:** All local file reads happen inside `fetch_usage.sh` or `CacheStore.qml`, never via QML `XMLHttpRequest` (disabled by default in Qt 6 `plasmashell`).
- **`CacheStore.qml`:** Adapted from upstream GPL-3.0-or-later code (D-004). Wraps `QtQuick.LocalStorage` (SQLite KV table `AntigravityUsageWidget`) exclusively inside a lazy `Loader` in `main.qml`; if the distribution does not ship the optional SQLite QML plugin, it falls back cleanly to hidden KConfigXT keys (`usageCache`, `historyCache` in `<group name="Cache">`) without crashing (D-050).
- **Config schema & pages (`package/contents/config/main.xml`, `config.qml`, `configGeneral.qml`, `configPanel.qml`, `configPopup.qml`, `configSource.qml`):** Define all 19 M1 KConfigXT keys upfront (17 user-facing keys bound 1:1 across four tabs plus 2 hidden `Cache` keys; D-051, D-056). Internal cache keys are never bound to `cfg_` properties on config pages (D-009 #5).

### 4. Views, Components & Translations

- **`UsageRing.qml` & `ModelRow.qml`:** Pure `QtQuick` `Canvas` ring component (remaining-vs-used polarity, pacing markers, `"percent"`/`"logo"`/`"both"` center modes, corner badges, popup hero subtitles; D-053) and `Item`-rooted `ModelRow` with `Column`-driven `implicitHeight` (D-054).
- **`CompactView.qml`:** Panel representation showing `Gemini Models` 5-hour and Weekly usage in Ring, Text, or Bar styles, decoupled via `rootItem` + `tr` callback and sized strictly from the panel-fixed axis (`height` horizontal, `width` vertical) with zero layout loops (D-009 #4, D-054).
- **`FullView.qml` & `TrendChart.qml`:** Pure `QtQuick` popup representation (`Item`/`Column`/`Row`/anchors with top-down width and bottom-up `Column` heights, zero layout loops; D-059) combining `UsageRing.qml` dual rings, dynamic `ModelRow.qml` entries for extra Gemini pools, `TrendChart.qml` (`Canvas` dual `5h`/`7d` 7-day trend chart), source/age indicator, manual refresh button, and plain-language setup/error hints.
- **`Translations.qml` (D-007, D-058):** Instantiable `QtObject` covering 15 `izll` locales with `"auto"` system-locale resolution, 100% EN/DE parity (109 Gemini-only keys), `{key}` placeholder substitution, and centralized `errorTitle(code)`/`errorDetail(code)` helpers with no `.po`/`.mo` compile step required at package time.
- **Widget Icon:** Original GPL-3.0-or-later SVG icon `package/contents/icons/antigravity-usage-widget.svg`, referenced by `KPlugin.Icon` (`"antigravity-usage-widget"`) in `package/metadata.json` (D-055).

### 5. Build, Validation, Packaging & Local Install (`ci/`, `install.sh`)

- `ci/lint.sh`: Shared local-and-CI lint runner executing ShellCheck (`ci/*.sh`, `tests/*.sh`, `package/contents/scripts/*.sh`, `install.sh`), `python3 -m py_compile ci/check-package.py`, and Qt 6.4/6.6+ runtime-detecting `qmllint` over `package/contents/ui` and `package/contents/config` (D-041).
- `ci/build-version.sh`: Computes `0.YYMMDD.N` from git first-parent history on `main` (marking non-`main` PR builds, D-010, D-021).
- `ci/check-package.py`: Validates `package/metadata.json`, file layout, and static Plasma 6 guardrails (rejecting `serpentsoftware.de` URLs, `XMLHttpRequest`, `cfg_` bindings for internal cache/history/snapshot keys while allowing `cfg_snapshotPath`, dynamic `DataSource` commands, direct `QtQuick.LocalStorage` / `CacheStore` usage outside lazy `Loader`, and `--csrf_token` or OAuth credential-store scraping; D-023, D-042, D-056).
- `ci/build-plasmoid.sh`: Stamps the computed version into a temporary copy of `package/metadata.json` inside the built `.plasmoid` archive without modifying tracked files in git (D-022).
- `install.sh` & `docs/TESTING.md`: POSIX `sh` installer wrapping `kpackagetool6 --type Plasma/Applet` (`install`, `upgrade`, `uninstall`) alongside synthetic-only local test and verification guidance (D-060).

## Security, Privacy & ToS Safety

- **Zero credential handling:** The widget never reads, decrypts, stores, or reuses OAuth tokens or private client secrets from Antigravity Desktop or any other application (D-009, D-012).
- **No local RPC scraping:** Antigravity Desktop closed its local `--csrf_token` RPC surface in 2.34.0; this widget never probes local ports, process arguments, or undocumented internal Google endpoints.
- **ToS-aware defaults:** Manual refresh is the default. Opt-in automatic refresh displays a plain-language notice referencing Google's consumer-ToS guidance (Google AI Developers Forum `#203369`) so users choose polling intervals knowingly.
- **Untrusted input hardening:** Both `agy` stdout/stderr and the passive `usage.json` file are treated as untrusted input. `fetch_usage.sh` enforces timeouts and output caps without `eval` or unquoted shell expansion; `usageparser.js` validates field types, clamps percentages to `0..100`, and renders text strictly as plain text (never rich/HTML markup).
- **Synthetic test fixtures only:** Automated parser tests and visual verification use synthetic data exclusively; no real account identifiers, emails, or usage histories enter the repository.
