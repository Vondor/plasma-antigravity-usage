<!-- SPDX-FileCopyrightText: 2026 Fabian Drywa -->
<!-- SPDX-License-Identifier: GPL-3.0-or-later -->

# Roadmap

Status values: `todo` · `doing` · `done`. Step lists below leave a blank line between items so parallel status updates never merge-conflict on adjacent lines.

## Milestones (D-014)

| Milestone | Scope | Stage | Status |
|---|---|---|---|
| **M0 — Governance, Docs & CI** | Product `AGENTS.md`, `GEMINI.md`, core docs & decision ledger (`D-001`..`D-040`), GPL-3.0-or-later + REUSE + SerpentSoftware branding, GitHub PR/issue templates, `0.YYMMDD.N` versioning, package validator, `.plasmoid` packager, synthetic parser test harness, stub plasmoid, and GitHub Actions CI. | Alpha | `done` |
| **M1 — Working Widget MVP** | Shared `ci/lint.sh` & guardrails #3/#6, full `fetch_usage.sh` (`agy` CLI + passive snapshot + Gemini-only filter), QML data layer & `CacheStore.qml`, `CompactView.qml` + `UsageRing`/`ModelRow` + widget icon, 4 settings pages + `Translations.qml` (15 languages, EN & DE verified), `FullView.qml` + 7-day `TrendChart`, `install.sh`, and `docs/TESTING.md`. | Alpha -> Beta candidate | `doing` |
| **M2 — Polish, Notifications, i18n & KDE Store Prep** | Optional Plasma desktop notifications, full EN/DE and 15-language key audit, live Plasma 6 VM verification (`kubuntu-test` with synthetic fixtures and RSS stability check), KDE Store packaging/screenshots/submission checklist, and Beta/RC readiness review. | Beta -> RC | `todo` |

---

## M0 Steps — Governance, Docs & CI

- **M0.1 — Governance, Docs & Decision Ledger Seed** | Scope: `AGENTS.md` (mission, principles, boundaries, 6 Plasma 6 guardrails, human gates, D-011 DCO/self-merge policy), `GEMINI.md`, `docs/README.md`, `docs/ARCHITECTURE.md`, `docs/ROADMAP.md`, `docs/DECISIONS.md` (`D-001`..`D-015` seeded, `D-016`..`D-040` `Reserved`), `docs/GLOSSARY.md` | Needs: Phase 0 Go | Tier, effort: Standard, medium | Human gate: Yes | Status: `done (#1)`

- **M0.2 — Licensing, REUSE, SerpentSoftware Branding & GitHub Templates** | Scope: `LICENSES/GPL-3.0-or-later.txt`, `LICENSES/LicenseRef-SerpentSoftware-Logo.txt`, `REUSE.toml`, `docs/branding/*`, `docs/THIRD_PARTY.md`, `.github/PULL_REQUEST_TEMPLATE.md`, `.github/ISSUE_TEMPLATE/*`, `README.md` | Needs: `M0.1` merged | Tier, effort: Standard, medium | Human gate: Yes | Status: `done (#2)`

- **M0.3 — Versioning (`0.YYMMDD.N`), Lint/Package/Parser-Test Harness, CI Workflows & Stub Plasmoid** | Scope: `ci/build-version.sh`, `ci/check-package.py`, `ci/build-plasmoid.sh`, `tests/test_parser.sh` + synthetic fixture, stub `package/metadata.json` (`io.github.vondor.antigravityusage`), stub `package/contents/ui/main.qml`, stub `package/contents/scripts/fetch_usage.sh`, `.github/workflows/ci.yml` | Needs: `M0.1` merged (runs alongside `M0.2`) | Tier, effort: Standard, high | Human gate: No | Status: `done (#3, CI fix #5)`

---

## M1 Steps — Working Widget MVP

- **M1.0 — M1 Prep: Shared `ci/lint.sh`, Guardrails #3 & #6 (`Q-20`), Roadmap & Ledger Seed** | Scope: Shared `ci/lint.sh` (ShellCheck, `py_compile`, Qt 6.4/6.6+ runtime-detecting `qmllint`) wired into `.github/workflows/ci.yml`, `ci/check-package.py` static checks for guardrail #3 (lazy `QtQuick.LocalStorage` / `CacheStore`) and guardrail #6 / `D-012` (no `--csrf_token` or OAuth credential-store scraping), negative tests in `tests/test_parser.sh`, updated `docs/ROADMAP.md`, and `D-041`..`D-070` seeded in `docs/DECISIONS.md` | Needs: M1 Phase 0 Go | Tier, effort: Standard, medium | Human gate: No | Status: `done (#6)`

- **M1.1 — Quota Fetcher (`package/contents/scripts/fetch_usage.sh`) & Synthetic/Hostile Parser Suite (`Q-21`)** | Scope: Constant-flag modes for `agy usage --json` primary fetch, `agy -p "/usage"` TSV/JSON fallback, passive snapshot file mode (`~/.cache/plasma-antigravity-usage/usage.json`), and `--fixture <path>`; `--print-timeout 45s`, `65536`-byte cap, `BROWSER=/bin/false`, strict Gemini-only pool filtering (`D-006`), normalized `D-024` JSON output, and expanded synthetic/hostile-input parser tests | Needs: `M1.0` merged | Tier, effort: Strong, high | Human gate: Yes | Status: `done (#8)`

- **M1.2 — Core QML Data Layer, Config Schema & `CacheStore.qml`** | Scope: `package/contents/ui/main.qml`, `package/contents/ui/usageparser.js`, `package/contents/ui/CacheStore.qml` (adapted from `izll` / `Gabriel A. Devenyi`, `D-004`) behind lazy `Loader` for `QtQuick.LocalStorage` with hidden-config fallback, `package/contents/config/main.xml` (all M1 keys upfront), and `package/contents/config/config.qml`; strictly constant `Plasma5Support.DataSource` commands (`D-009` #1) and manual refresh default + opt-in auto-refresh timer (`D-005`) | Needs: `M1.0` merged (runs alongside `M1.1`) | Tier, effort: Standard, high | Human gate: No | Status: `done (#7)`

- **M1.3 — Compact Panel View, Reusable Ring/Row Components & Widget Icon** | Scope: Adapt `UsageRing.qml`, `ModelRow.qml`, and `CompactView.qml` (from `izll` / `Hody`, preserving SPDX headers, `D-004`) supporting Ring/Text/Bar styles across horizontal and vertical panels for `Gemini Models` 5-hour + Weekly with zero layout loops (`D-009` #4); add original GPL widget icon `package/contents/icons/antigravity-usage-widget.svg` and set `KPlugin.Icon` in `package/metadata.json` | Needs: `M1.2` merged | Tier, effort: Standard, medium | Human gate: No | Status: `done (#9)`

- **M1.5 — Settings Pages & 15-Language `Translations.qml`** | Scope: Adapt `Translations.qml` (`izll`, 15 languages with EN and DE complete and verified for Gemini-only scope, `D-007`), `configGeneral.qml`, `configPanel.qml`, `configPopup.qml`, and new `configSource.qml` (`agy` CLI vs. passive snapshot selector, opt-in auto-refresh with consumer-ToS note referencing `#203369`, zero `cfg_` cache bindings per `D-009` #5), plus `config.qml` i18n wiring | Needs: `M1.2` merged (runs alongside `M1.3`) | Tier, effort: Standard, medium | Human gate: No | Status: `done (#10)`

- **M1.4 — Popup Full View, 7-Day Trend Chart, `main.qml` Wiring, `install.sh` & `docs/TESTING.md`** | Scope: Adapt `FullView.qml` and `TrendChart.qml` (from `izll` / `Hody`, preserving SPDX headers, `D-004`) showing `Gemini Models` dual rings, dynamic `ModelRow`s for additional Gemini-specific pools (for example `Gemini 4 Argon`), 7-day trend chart, manual refresh control, source/age indicator, and plain-language setup/error hints; integrate `CompactView`/`FullView`/`Translations` in `main.qml`; add `install.sh` and `docs/TESTING.md` | Needs: `M1.1`, `M1.3`, and `M1.5` merged | Tier, effort: Standard, high | Human gate: No | Status: `done (#11)`

- **docs/m1-p1 — Phase 1 Ledger & Provenance Closeout** | Scope: Update `docs/ROADMAP.md` (`M1.0`..`M1.5` `done`), fill reserved rows `D-041`..`D-060` in `docs/DECISIONS.md` (preserving `D-061`..`D-070` spare block), record per-file upstream SHAs in `docs/THIRD_PARTY.md`, and sync `docs/ARCHITECTURE.md` | Needs: `M1.4` merged | Tier, effort: Standard, medium | Human gate: No | Status: `done (PR #12)`

- **M1 fixes — Real `agy` layout, saved values after restart, popup texts** | Scope: read `command.data.groups[].buckets[]`, find `agy` in `~/.local/bin`, load the saved cache at startup, fix the popup's self-referencing translations binding, create the snapshot folder in the setup command | Needs: M1.4 | Human gate: No | Status: `done`

---

## M2 Scope — Polish, Notifications, i18n Verification & KDE Store Prep

Detailed step breakdown is planned at M2 Phase 0. Planned deliverables:

- **M2.1 — Optional Plasma Desktop Notifications** | Scope: Conservative, opt-in Plasma notifications for Gemini quota thresholds and reset events in plain language | Needs: M1 done | Status: `todo`

- **M2.2 — i18n Audit & String Verification** | Scope: Full review of English and German UI strings plus placeholder/key completeness audit across all 15 languages in `Translations.qml` (D-007) | Needs: M1 done | Status: `todo`

- **M2.3 — Live Plasma 6 VM Verification** | Scope: End-to-end verification of the built `.plasmoid` in a Plasma 6 test VM using synthetic fixtures — panel view, popup view, manual refresh, passive snapshot mode, settings persistence, and `plasmashell` RSS memory-stability smoke check | Needs: `M2.1`, `M2.2` | Status: `todo`

- **M2.4 — KDE Store Packaging & Submission Prep (D-008)** | Scope: Release workflow producing versioned `.plasmoid` archive (`0.YYMMDD.N`), synthetic-data screenshots, KDE Store metadata/description/changelog, maintainer submission checklist, and Beta/RC readiness review | Needs: `M2.3` | Status: `todo`
