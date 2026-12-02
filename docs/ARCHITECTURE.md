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

### 1. Data Sources & Refresh Modes (D-005)

- **Official `agy` CLI mode:** Runs `agy usage --json` first; if unavailable or unrecognized, falls back to `agy -p "/usage"` (TSV/JSON).
- **Passive snapshot file mode:** Reads `~/.cache/plasma-antigravity-usage/usage.json` without invoking `agy` or initiating any network request. Users or external scripts may refresh this file on their own schedule.
- **Refresh policy:** Defaults to **manual on-click refresh** so the widget never generates background CLI or network traffic on its own. An optional auto-refresh interval is available in Settings with a clear consumer-ToS notice.

### 2. Fetcher Script (`package/contents/scripts/fetch_usage.sh`)

- Pure POSIX `sh` (validated by `shellcheck` in CI).
- Applies strict subprocess hygiene: `--print-timeout 45s`, an explicit output size cap, and `BROWSER=/bin/false` so background invocation can never spawn an interactive OAuth browser window.
- Filters quota pools strictly to Gemini pools (D-006): retains `Gemini Models` (5-hour and Weekly windows) plus any additional Gemini-specific pools when present (for example `Gemini 4 Argon`), and drops Claude and GPT/Codex pools.
- Outputs a compact, normalized JSON payload (or structured error code/reason) so QML never parses raw CLI formatting directly.

### 3. QML Data Layer, Cache & Plasma 6 Guardrails (D-009)

- **`Plasma5Support.DataSource` (`executable` engine):** Command strings passed to `connectSource` are strictly **constant** (for example, distinct fixed wrapper invocations for CLI mode vs. passive mode, never per-call dynamic arguments or timestamps). Plasma 6 retains every distinct executable source string in memory for the lifetime of `plasmashell`; dynamic strings cause ~5.6 MB/min leaks.
- **No `XMLHttpRequest` for local files:** All local file reads happen inside `fetch_usage.sh` or `CacheStore.qml`, never via QML `XMLHttpRequest` (disabled by default in Qt 6 `plasmashell`).
- **`CacheStore.qml`:** Adapted from upstream GPL-3.0-or-later code (D-004). Wraps `QtQuick.LocalStorage` inside a lazy `Loader`; if the distribution does not ship the optional SQLite QML plugin, it falls back cleanly to hidden plasmoid config keys without crashing.
- **Config pages (`configGeneral.qml`, `configAppearance.qml`, `config.xml`):** Expose user-facing settings only; internal cache keys (`usageCache`, history blobs, timestamps) are never bound to `cfg_` properties on config pages.

### 4. Views, Components & Translations

- **`CompactView.qml`:** Panel representation showing `Gemini Models` 5-hour and Weekly usage with responsive layout and no cyclic bindings (`parent.height` inside vertical layouts is forbidden).
- **`FullView.qml`:** Popup representation combining `UsageRing.qml` (5-hour and Weekly dual rings), `ModelRow.qml` (additional Gemini pools when present), `TrendChart.qml` (7-day usage trend), last-updated/source indicator, manual refresh button, and plain-language setup/error guidance.
- **`Translations.qml` (D-007):** Self-contained 15-language lookup table adapted from `izll`, with English and German verified first and no `.po`/`.mo` compile step required at package time.

### 5. Build, Validation & Packaging (`ci/`)

- `ci/build-version.sh`: Computes `0.YYMMDD.N` from git first-parent history on `main` (marking non-`main` PR builds, D-010).
- `ci/check-package.py`: Validates `package/metadata.json`, file layout, and static rules (guarding against forbidden `XMLHttpRequest` or dynamic `DataSource` patterns).
- `ci/build-plasmoid.sh`: Stamps the computed version into `metadata.json` inside the built `.plasmoid` archive without modifying tracked files in git.

## Security, Privacy & ToS Safety

- **Zero credential handling:** The widget never reads, decrypts, stores, or reuses OAuth tokens or private client secrets from Antigravity Desktop or any other application (D-009, D-012).
- **No local RPC scraping:** Antigravity Desktop closed its local `--csrf_token` RPC surface in 2.34.0; this widget never probes local ports, process arguments, or undocumented internal Google endpoints.
- **ToS-aware defaults:** Manual refresh is the default. Opt-in automatic refresh displays a plain-language notice referencing Google's consumer-ToS guidance (Google AI Developers Forum `#203369`) so users choose polling intervals knowingly.
- **Untrusted input hardening:** Both `agy` stdout/stderr and the passive `usage.json` file are treated as untrusted input. `fetch_usage.sh` enforces timeouts and output caps without `eval` or unquoted shell expansion; `usageparser.js` validates field types, clamps percentages to `0..100`, and renders text strictly as plain text (never rich/HTML markup).
- **Synthetic test fixtures only:** Automated parser tests and visual verification use synthetic data exclusively; no real account identifiers, emails, or usage histories enter the repository.
