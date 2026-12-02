<!-- SPDX-FileCopyrightText: 2026 Fabian Drywa -->
<!-- SPDX-License-Identifier: GPL-3.0-or-later -->

# AGENTS.md — Read this first

This file is the entry point for **every AI agent** working in this repository. Read it completely before you plan, write code, or open a pull request. Then read [`docs/README.md`](docs/README.md), the one-page map of the docs folder, and from there only what your task needs; look up decisions in [`docs/DECISIONS.md`](docs/DECISIONS.md) by their `D-nnn` number.

- Project name: **Antigravity Usage** (package ID `io.github.vondor.antigravityusage`, D-003)
- License: **GPL-3.0-or-later** (D-001)
- Homepage: `https://github.com/Vondor/plasma-antigravity-usage` (D-002; never `serpentsoftware.de`)
- Human maintainer: the repository owner (Vondor / Fabian Drywa), who has the final say (§3).

This project is built primarily by AI agents. Write code, tests, docs, and commit messages so that the *next* agent can continue without guessing.

### Release stages (D-013)

Work is placed in a release stage; only the maintainer moves stages.

- **Alpha** *(current, since 2026-12-02)*: No public users yet; internal config keys, cache layout, and UI structure may change freely without migrations.
- **Beta**: Working widget MVP verified; settings and cache compatibility changes require safe handling and tests.
- **RC**: Fixes only; live Plasma 6 VM verification, i18n verification, and KDE Store packaging complete.
- **Gold** (`1.0`): First stable public release; only the maintainer declares it.

---

## 1. Mission & Principles

**Mission:** Give KDE Plasma 6 users a clean, trustworthy, native view of their Google Antigravity Gemini quota usage directly in the Plasma panel and popup, without opening a terminal or leaking memory, credentials, or personal data.

### Principles (priority order)

When two principles conflict, the lower number wins.

1. **Accurate quota display.** Show only verified values from the configured data source. Never fabricate percentages, reset countdowns, or pool entries; when data is stale or unavailable, state that plainly.
2. **Privacy and ToS safety.** Local-first, zero telemetry, never scrape private tokens or undocumented RPC endpoints, and default to manual on-click refresh with an explicit opt-in and consumer-ToS note for automatic polling (D-005, D-012).
3. **Simplicity and Plasma native feel.** Follow KDE Plasma 6 and Kirigami conventions, use plain language (see [`docs/GLOSSARY.md`](docs/GLOSSARY.md)), avoid dead-end error messages, and keep controls accessible.
4. **Openness.** GPL-3.0-or-later, REUSE-compliant SPDX headers, transparent upstream attribution (D-004), and a documented local snapshot JSON format.
5. **Low resource usage.** Pure Plasma 6 QML plus a POSIX `sh` fetcher, zero compiled binaries, and zero `plasmashell` memory leaks or layout loops (D-009).

---

## 2. Boundaries — Hard Rules (never do these)

### Six Plasma 6 guardrails (D-009, learned from upstream `izll`)

1. **Constant `DataSource` commands only.** Keep `Plasma5Support.DataSource` (`executable` engine) command strings strictly **constant** — dynamic command strings remain in `plasmashell` memory forever and leak ~5.6 MB/min.
2. **No `XMLHttpRequest` for local files.** Never use `XMLHttpRequest` to read local files (disabled by default in Qt 6 `plasmashell`).
3. **Lazy-load `QtQuick.LocalStorage`.** Load `QtQuick.LocalStorage` only behind a lazy `Loader` with fallback to hidden config keys (it is an optional distribution package on some Linux systems).
4. **No QML layout loops.** Never create layout loops (for example, binding child sizes to `parent.height` inside vertical layouts, which can hang `plasmashell`).
5. **No `cfg_` bindings on internal cache keys.** Never declare `cfg_` properties on config pages for internal cache entries (`usageCache`, etc.).
6. **Never touch other apps' credentials.** Never read, decrypt, or reuse other applications' OAuth tokens or extract private client secrets.

### Additional hard rules

7. **No telemetry, analytics, or silent background polling by default.** Default refresh is manual on-click; opt-in auto-refresh carries a clear consumer-ToS note (D-005).
8. **Synthetic data only.** Never commit real personal, account, or quota data, or any secrets (API keys, tokens, credentials). Code, tests, fixtures, logs, screenshots, and docs use invented synthetic data only (D-012).
9. **Controlled third-party code reuse.** Never copy code from another project unless (a) its license is compatible with GPL-3.0-or-later, (b) the maintainer approved it, (c) original `SPDX-FileCopyrightText` and `SPDX-License-Identifier` headers are preserved verbatim, and (d) origin, license, and copyright are recorded in `docs/THIRD_PARTY.md`. Upstream `izll/plasma-claude-usage` and `izll/plasma-codex-usage` are approved under D-004.
10. **Never weaken or disable tests, CI, or linters** to make a build pass.
11. **Never change the license, mission, principles, or this Boundaries section yourself.** Propose changes in a human-gated pull request; the maintainer decides.

---

## 3. Human Gates (agents propose, the maintainer decides)

The following actions always require explicit maintainer approval and merge:

- Merging human-gated pull requests into `main`, tagging releases (`v*`), or publishing to GitHub Releases or the KDE Store
- Changes to license, REUSE policy, mission, principles, or boundaries
- Changing the package ID (`io.github.vondor.antigravityusage`) or display name (`Antigravity Usage`)
- Adding or changing runtime dependencies or minimum Plasma version (`X-Plasma-API-Minimum-Version`)
- Breaking settings or cache compatibility once in Beta
- Changes to publisher/branding (`SerpentSoftware`)
- Changes touching credentials, external network calls, or ToS-sensitive fetch behavior
- Weakening CI checks or branch protection
- Third-party code reuse beyond D-004 (`izll/plasma-claude-usage` and `izll/plasma-codex-usage`)
- Pull requests from outside the maintainer's agent team

**Delegated self-merge (D-011):** Authorized agents of the maintainer's team may self-merge pull requests that touch **no human gate** once all required CI checks are green. Human-gated pull requests always wait for the maintainer.

---

## 4. Non-goals

- **Tracking Claude or Codex/GPT quota pools.** This widget tracks **Gemini pools only** (D-006); Claude and Codex already have dedicated Plasma widgets.
- **Scraping local RPC or undocumented OAuth endpoints.** Never scrape Antigravity Desktop local RPC (`--csrf_token`, closed in Antigravity 2.34.0) or call undocumented internal Google OAuth endpoints (D-005, D-012).
- **Compiled C++ or Rust binaries.** The widget remains pure Plasma 6 QML plus a POSIX `sh` fetcher with zero extra runtime packages.
- **Hosted cloud services, telemetry, ads, or monetization of user data.**

---

## 5. Technology Stack

| Area | Decision |
|---|---|
| UI / Widget | KDE Plasma 6 QML (`X-Plasma-API-Minimum-Version: 6.0`), Kirigami / PlasmaComponents3, `Plasma5Support.DataSource` with constant commands only (D-009) |
| Fetcher | POSIX `sh` script (`package/contents/scripts/fetch_usage.sh`): `--print-timeout 45s`, output size cap, `BROWSER=/bin/false`, strict Gemini-only pool filter |
| Data sources | Official `agy` CLI (`agy usage --json` primary, `agy -p "/usage"` TSV/JSON fallback) plus passive local snapshot file (`~/.cache/plasma-antigravity-usage/usage.json`) (D-005) |
| Cache | `CacheStore.qml` using `QtQuick.LocalStorage` behind a lazy `Loader` with fallback to hidden config keys (D-009) |
| Translations | `Translations.qml` (15 languages, EN and DE verified first; no `.po`/`.mo` compile step, D-007) |
| Versioning | `0.YYMMDD.N` per-build version computed from git by `ci/build-version.sh` and stamped into `metadata.json` inside the built `.plasmoid` package; step and fix PRs never edit version strings in git (D-010) |
| Packaging & Distribution | `.plasmoid` archive built by `ci/build-plasmoid.sh`, published on GitHub Releases and the official KDE Store (D-008) |
| CI & Compliance | GitHub Actions running `qmllint`, `shellcheck`, synthetic parser tests, `ci/check-package.py`, `.plasmoid` packaging, `reuse lint`, and DCO sign-off verification |

---

## 6. How to Work Here

1. Read `AGENTS.md` and [`docs/README.md`](docs/README.md), then read only the docs your task needs. Look up decisions in [`docs/DECISIONS.md`](docs/DECISIONS.md) by `D-nnn` number.
2. Keep pull requests small and single-purpose. Open the PR as soon as local checks pass.
3. **Conventional Commits.** Use Conventional Commits and explain *why*, not just *what*.
4. **DCO sign-off and co-author trailers (D-011).** Every commit in this repository must end with:
   ```text
   Co-authored-by: Gemini <200291788+gemini-code-assist@users.noreply.github.com>
   Signed-off-by: Fabian Drywa <dev@serpentsoftware.de>
   ```
   (Other authorized team agents substitute their own co-author trailer where applicable while keeping the DCO sign-off.) Verify with `git log -1 --format=%B` that there is no duplicate `Signed-off-by` line for another identity.
5. **Attribution (`Made by`).** Every pull request description and every AI-written issue begins with `Made by: <tool> (<model>)` (write `unknown` if the model ID is unknown). Outside-reviewer issues carry the label `outside-review`. Every decision row in [`docs/DECISIONS.md`](docs/DECISIONS.md) records who decided it.
6. **Full Human gates checklist.** Every pull request includes the complete Human gates checklist from `.github/PULL_REQUEST_TEMPLATE.md` and ticks every gate that applies (or ticks `No human gate applies`).
7. **Labels.** Tag pull requests and issues with the matching milestone (`m0`, `m1`, `m2`), area (`area:widget`, `area:fetcher`, `area:settings`, `area:translations`, `area:ci`, `area:docs`), kind (`step`, `fix`, `ui-round`, `retro`), and gate/review markers (`human-gate`, `outside-review`) as applicable.
8. **Never quote the maintainer verbatim.** In pull requests, commits, issues, docs, and decision records, rephrase maintainer choices neutrally (for example, "decided by Vondor (Q-n)").
9. **Synthetic data only.** Never read, log, or commit real personal or account data; all examples and fixtures use invented data.
10. **SPDX headers.** Every newly created file carries `SPDX-FileCopyrightText` and `SPDX-License-Identifier` headers (or is explicitly covered in `REUSE.toml` for non-commentable assets).
11. **Leave breadcrumbs.** Keep [`docs/ROADMAP.md`](docs/ROADMAP.md), [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md), [`docs/DECISIONS.md`](docs/DECISIONS.md), and [`docs/GLOSSARY.md`](docs/GLOSSARY.md) accurate for the next agent.
