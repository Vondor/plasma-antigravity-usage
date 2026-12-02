<!-- SPDX-FileCopyrightText: 2026 Fabian Drywa -->
<!-- SPDX-License-Identifier: GPL-3.0-or-later -->

# Roadmap

Status values: `todo` · `doing` · `done`. Step lists below leave a blank line between items so parallel status updates never merge-conflict on adjacent lines.

## Milestones (D-014)

| Milestone | Scope | Stage | Status |
|---|---|---|---|
| **M0 — Governance, Docs & CI** | Product `AGENTS.md`, `GEMINI.md`, core docs & decision ledger (`D-001`..`D-040`), GPL-3.0-or-later + REUSE + SerpentSoftware branding, GitHub PR/issue templates, `0.YYMMDD.N` versioning, package validator, `.plasmoid` packager, synthetic parser test harness, stub plasmoid, and GitHub Actions CI. | Alpha | `doing` |
| **M1 — Working Widget MVP** | Full `fetch_usage.sh` (`agy` CLI + passive snapshot + Gemini-only filter), QML data layer & `CacheStore.qml`, `CompactView.qml` + `UsageRing`/`ModelRow`, `FullView.qml` + 7-day `TrendChart`, settings pages, and `Translations.qml` (15 languages, EN & DE verified). | Alpha -> Beta candidate | `todo` |
| **M2 — Polish, Notifications, i18n & KDE Store Prep** | Optional Plasma desktop notifications, full EN/DE and 15-language key audit, live Plasma 6 VM verification (`kubuntu-test` with synthetic fixtures and RSS stability check), KDE Store packaging/screenshots/submission checklist, and Beta/RC readiness review. | Beta -> RC | `todo` |

---

## M0 Steps — Governance, Docs & CI

- **M0.1 — Governance, Docs & Decision Ledger Seed** | Scope: `AGENTS.md` (mission, principles, boundaries, 6 Plasma 6 guardrails, human gates, D-011 DCO/self-merge policy), `GEMINI.md`, `docs/README.md`, `docs/ARCHITECTURE.md`, `docs/ROADMAP.md`, `docs/DECISIONS.md` (`D-001`..`D-015` seeded, `D-016`..`D-040` `Reserved`), `docs/GLOSSARY.md` | Needs: Phase 0 Go | Tier, effort: Standard, medium | Human gate: Yes | Status: `done (#1)`

- **M0.2 — Licensing, REUSE, SerpentSoftware Branding & GitHub Templates** | Scope: `LICENSES/GPL-3.0-or-later.txt`, `LICENSES/LicenseRef-SerpentSoftware-Logo.txt`, `REUSE.toml`, `docs/branding/*`, `docs/THIRD_PARTY.md`, `.github/PULL_REQUEST_TEMPLATE.md`, `.github/ISSUE_TEMPLATE/*`, `README.md` | Needs: `M0.1` merged | Tier, effort: Standard, medium | Human gate: Yes | Status: `done (#2)`

- **M0.3 — Versioning (`0.YYMMDD.N`), Lint/Package/Parser-Test Harness, CI Workflows & Stub Plasmoid** | Scope: `ci/build-version.sh`, `ci/check-package.py`, `ci/build-plasmoid.sh`, `tests/test_parser.sh` + synthetic fixture, stub `package/metadata.json` (`io.github.vondor.antigravityusage`), stub `package/contents/ui/main.qml`, stub `package/contents/scripts/fetch_usage.sh`, `.github/workflows/ci.yml` | Needs: `M0.1` merged (runs alongside `M0.2`) | Tier, effort: Standard, high | Human gate: No | Status: `done (#3, CI fix #5)`

---

## M1 Steps — Working Widget MVP

- **M1.1 — Quota Fetcher (`package/contents/scripts/fetch_usage.sh`) & Synthetic Parser Tests** | Scope: `agy usage --json` primary fetch, `agy -p "/usage"` TSV/JSON fallback, passive snapshot file mode (`~/.cache/plasma-antigravity-usage/usage.json`), `--print-timeout 45s`, output size cap, `BROWSER=/bin/false`, strict Gemini-only pool filtering (D-006), normalized JSON output, and synthetic/hostile-input test suite | Needs: M0 done | Tier, effort: Standard, high | Status: `todo`

- **M1.2 — Core QML Data Layer & Cache Store** | Scope: `main.qml`, `usageparser.js`, and `CacheStore.qml` (adapted from `Gabriel A. Devenyi`, D-004) behind lazy `Loader` for `QtQuick.LocalStorage` with hidden-config fallback; constant `Plasma5Support.DataSource` commands only (D-009); manual refresh default + opt-in auto-refresh timer | Needs: `M1.1` | Tier, effort: Standard, high | Status: `todo`

- **M1.3 — Compact Panel View & Reusable Ring/Row Components** | Scope: Adapt `UsageRing.qml`, `ModelRow.qml`, and `CompactView.qml` (from `izll` / `Hody`, preserving SPDX headers, D-004) showing `Gemini Models` 5-hour + Weekly status with responsive panel sizing and zero layout loops | Needs: `M1.2` | Tier, effort: Standard, medium | Status: `todo`

- **M1.4 — Popup Full View & 7-Day Trend Chart** | Scope: Adapt `FullView.qml` and `TrendChart.qml` (from `izll` / `Hody`, preserving SPDX headers, D-004) showing `Gemini Models` dual rings, dynamic rows for any additional Gemini-specific pools (for example `Gemini 4 Argon`), 7-day trend chart, manual refresh control, last-updated/source indicator, and plain-language setup/error hints | Needs: `M1.3` | Tier, effort: Standard, medium | Status: `todo`

- **M1.5 — Settings Pages & `Translations.qml`** | Scope: `configGeneral.qml`, `configAppearance.qml`, and `config.xml` (no `cfg_` bindings on internal cache keys, data-source mode selector `agy` CLI vs. passive snapshot, opt-in auto-refresh interval with consumer-ToS note); adapt `izll`'s `Translations.qml` (15 languages, EN and DE complete and verified for Gemini-only scope, D-007) | Needs: `M1.2` | Tier, effort: Standard, medium | Status: `todo`

---

## M2 Scope — Polish, Notifications, i18n Verification & KDE Store Prep

Detailed step breakdown is planned at M2 Phase 0. Planned deliverables:

- **M2.1 — Optional Plasma Desktop Notifications** | Scope: Conservative, opt-in Plasma notifications for Gemini quota thresholds and reset events in plain language | Needs: M1 done | Status: `todo`

- **M2.2 — i18n Audit & String Verification** | Scope: Full review of English and German UI strings plus placeholder/key completeness audit across all 15 languages in `Translations.qml` (D-007) | Needs: M1 done | Status: `todo`

- **M2.3 — Live Plasma 6 VM Verification** | Scope: End-to-end verification of the built `.plasmoid` in a Plasma 6 test VM using synthetic fixtures — panel view, popup view, manual refresh, passive snapshot mode, settings persistence, and `plasmashell` RSS memory-stability smoke check | Needs: `M2.1`, `M2.2` | Status: `todo`

- **M2.4 — KDE Store Packaging & Submission Prep (D-008)** | Scope: Release workflow producing versioned `.plasmoid` archive (`0.YYMMDD.N`), synthetic-data screenshots, KDE Store metadata/description/changelog, maintainer submission checklist, and Beta/RC readiness review | Needs: `M2.3` | Status: `todo`
