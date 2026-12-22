<!-- SPDX-FileCopyrightText: 2026 Fabian Drywa -->
<!-- SPDX-License-Identifier: GPL-3.0-or-later -->

# Testing Guide — Antigravity Usage

All automated and manual verification in this repository uses **synthetic data only** (`AGENTS.md` §2 rule 8, D-012). Never commit, paste, or log real Google account details, OAuth tokens, or live personal quota outputs.

---

## 1. Automated Verification Suite (Local & CI Parity)

Run these commands from the repository root before opening or updating any pull request:

```sh
# 1. ShellCheck (ci/, tests/, package/contents/scripts/, install.sh), py_compile, and Qt 6 qmllint
sh ci/lint.sh

# 2. Metadata identity, package layout, and D-009 static Plasma 6 guardrails
python3 ci/check-package.py

# 3. Synthetic fetcher, Gemini-only filtering, and usageparser.js unit tests
sh tests/test_parser.sh

# 4. Build version-stamped .plasmoid archive without mutating tracked package/metadata.json
TMP_DIST=$(mktemp -d)
sh ci/build-plasmoid.sh "$TMP_DIST"
unzip -l "$TMP_DIST"/*.plasmoid
rm -rf "$TMP_DIST"

# 5. REUSE SPDX header and license verification
reuse lint
```

Expected result: every command exits `0`, `git status` remains clean after step 4, and `package/metadata.json` keeps `"Version": "0.0.0-dev"` in git while the built `.plasmoid` archive contains a stamped `0.YYMMDD.N` version (D-010).

---

## 2. Local Passive-Snapshot Smoke Test (Zero Credentials)

You can test the complete fetcher -> parser -> widget pipeline locally using the synthetic fixture at [`tests/fixtures/sample-usage.json`](../tests/fixtures/sample-usage.json):

```sh
# 1. Copy the synthetic fixture to the default passive snapshot path
mkdir -p "$HOME/.cache/plasma-antigravity-usage"
cp tests/fixtures/sample-usage.json "$HOME/.cache/plasma-antigravity-usage/usage.json"

# 2. Verify the POSIX fetcher against the default passive snapshot path
sh package/contents/scripts/fetch_usage.sh --mode snapshot

# 3. Verify custom snapshot path override (matches main.qml's SNAPSHOT_FILE wiring)
SNAPSHOT_FILE="$PWD/tests/fixtures/sample-usage.json" \
    sh package/contents/scripts/fetch_usage.sh --mode snapshot
```

To preview the installed widget in a KDE Plasma 6 session (or the shared `kubuntu-test` VM):

```sh
# Install or upgrade for the current user via kpackagetool6
./install.sh

# Launch an isolated Plasma 6 preview window
plasmoidviewer -a io.github.vondor.antigravityusage
```

Inside the widget's **Source** settings page, select **Passive local snapshot file** (leaving the path empty to read `~/.cache/plasma-antigravity-usage/usage.json`, or pointing it to a synthetic fixture file), then click **Refresh** in the popup.

When finished, clean up temporary test artifacts:

```sh
rm -f "$HOME/.cache/plasma-antigravity-usage/usage.json"
./install.sh --remove
```

---

## 3. Real-Click Plasma 6 UI Checklist (`kubuntu-test` VM / M1 Phase 2 & M2)

Items below require a real KDE Plasma 6 desktop session and real clicks (cannot be proven by headless linting alone):

### Panel (CompactView)
- [ ] **Horizontal panel — Ring style:** 5-hour and 7-day rings render crisply with `Percent`, `Logo`, and `Logo + %` center modes, optional `5h`/`7d` corner labels, and pacing markers without clipping at 50%–200% scale.
- [ ] **Horizontal panel — Text & Bar styles:** Colored dots, percentages, separator (`|`), and vertical fill bars scale cleanly when resizing the panel thickness.
- [ ] **Vertical panel:** Metrics stack cleanly in a single column (`columns: 1`) across Ring, Text, and Bar styles with zero `plasmashell` layout-loop hangs (`D-009` #4).
- [ ] **Tooltip & click target:** Hovering shows localized `toolTipMainText` / `toolTipSubText`; clicking toggles the popup cleanly.

### Popup (FullView)
- [ ] **Card vs Classic layout:** Switching `Popup style` between **Card** (dual hero `UsageRing` cards) and **Classic** (horizontal `ModelRow` bars) updates cleanly without scrollbar oscillation or excessive width.
- [ ] **Extra Gemini pools:** Synthetic `Gemini 4 Argon` appears under **Other Gemini Pools** when enabled, hides cleanly when disabled, and skips any `null` window without blank rows; non-Gemini pools never appear.
- [ ] **7-Day Trend chart:** Displays `"No trend data yet"` with fewer than 2 samples and plots both `5h` and `7d` lines (respecting `Show remaining instead of used`) once 2+ samples are recorded.
- [ ] **Manual-default refresh:** Fresh widget starts in empty state (`No quota data yet`) with zero background polling; clicking **Refresh** transitions through `Refreshing...` to loaded data and updates the footer timestamp.
- [ ] **Values survive a restart:** After a successful **Refresh**, restart Plasma; the last values and the 7-day trend are still there, and the next refresh adds a trend point instead of starting over.
- [ ] **Error states (zero dead ends):** Missing `agy` binary (`cli_missing`) or missing snapshot file (`snapshot_missing`) displays plain-language title, actionable guidance, and a working **Refresh** button while keeping any previously cached values visible.

### Settings, i18n, and Themes
- [ ] **Source switching & custom `SNAPSHOT_FILE`:** Switching between **Official agy CLI** and **Passive local snapshot file** (both default and custom path) takes effect immediately on the next **Refresh**.
- [ ] **Opt-in auto-refresh & Consumer ToS notice:** `Auto-refresh (opt-in)` defaults to unchecked (`false`); enabling it unlocks the interval spinner (`5–120` min) and displays the Consumer ToS notice (`D-005`).
- [ ] **EN / DE live language switching:** Changing `Language` between `English` and `Deutsch` updates panel labels, popup headers/buttons/countdowns, error messages, and all 4 config pages without reloading `plasmashell`.
- [ ] **Breeze Light & Breeze Dark themes:** Verify ring tracks, bar fills, trend lines, pacing colors, and the `Stale` badge maintain clear contrast in both light and dark Plasma themes.
- [ ] **Memory stability check (`D-009` #1):** Trigger repeated refreshes (manual and/or short opt-in interval in the VM) and confirm `plasmashell` RSS does not steadily climb.
