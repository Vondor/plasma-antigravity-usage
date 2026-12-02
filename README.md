<!-- SPDX-FileCopyrightText: 2026 Fabian Drywa -->
<!-- SPDX-License-Identifier: GPL-3.0-or-later -->

# Antigravity Usage

A native **KDE Plasma 6** panel and popup widget (`io.github.vondor.antigravityusage`) for monitoring your **Google Antigravity / Gemini** quota usage — without opening a terminal, compiling native binaries, or risking `plasmashell` memory leaks.

- **Homepage:** <https://github.com/Vondor/plasma-antigravity-usage>
- **License:** `GPL-3.0-or-later` (see [License](#license) below for the separate publisher brand mark)

## Features & Scope

- **Gemini quota pools only (D-006):** Displays your primary `Gemini Models` **5-hour** and **Weekly** usage windows in the panel and popup, plus any additional Gemini-specific pools when present (for example `Gemini 4 Argon`) and a 7-day usage trend chart. Claude and Codex/GPT pools are intentionally excluded because dedicated Plasma widgets already exist for them.
- **Two transparent data sources (D-005):**
  - **Official `agy` CLI mode:** Runs `agy usage --json` (with `agy -p "/usage"` TSV/JSON fallback) using strict timeouts (`--print-timeout 45s`), output size caps, and `BROWSER=/bin/false`.
  - **Passive local snapshot mode:** Reads `~/.cache/plasma-antigravity-usage/usage.json` without invoking `agy` or making any network request, so you can update snapshots on your own schedule.
- **Privacy and ToS-safe refresh defaults (D-005, D-012):** Refresh is **manual on-click by default** so the widget produces zero background CLI or network traffic. An optional auto-refresh interval is available in Settings with a clear consumer-ToS note. Zero telemetry, zero credential extraction, and zero scraping of closed local RPC or undocumented OAuth endpoints.
- **Pure Plasma 6 QML + POSIX `sh` (D-009):** No compiled C++ or Rust binaries, zero extra runtime packages, and built around strict Plasma 6 stability guardrails (constant `Plasma5Support.DataSource` commands only, no local `XMLHttpRequest`, lazy-loaded `QtQuick.LocalStorage` with fallback, zero layout loops).
- **Multi-language UI (D-007):** Pure-QML `Translations.qml` supporting 15 languages (English and German verified first) with no `.po`/`.mo` compile step.

## Status

**Alpha** — Milestone **M0** (governance, REUSE licensing, branding, and automated CI) is currently in progress.

- **M0:** Governance, docs, REUSE licensing, versioning (`0.YYMMDD.N`), lint/packaging CI
- **M1:** Working Widget MVP (`fetch_usage.sh`, QML data layer & cache, panel/popup views, settings, translations)
- **M2:** Optional Plasma notifications, full i18n audit, live Plasma 6 VM verification, GitHub Releases, and **KDE Store** upload (D-008)

Track current progress in [`docs/ROADMAP.md`](docs/ROADMAP.md).

## Upstream Credits

Antigravity Usage adapts proven GPL-3.0-or-later Plasma 6 widget components and layout patterns from:

- [`izll/plasma-claude-usage`](https://github.com/izll/plasma-claude-usage) (`GPL-3.0-or-later`)
- [`izll/plasma-codex-usage`](https://github.com/izll/plasma-codex-usage) (`GPL-3.0-or-later`)

All upstream copyright notices (`izll`, `Hody`, `Gabriel A. Devenyi`, and `noctuum` where adapted) are preserved verbatim. See [`docs/THIRD_PARTY.md`](docs/THIRD_PARTY.md) for the full attribution and provenance record.

## Documentation

- [`AGENTS.md`](AGENTS.md) — mission, boundaries, Plasma 6 guardrails, human gates, and working rules for AI agents
- [`docs/README.md`](docs/README.md) — map of the `docs/` folder
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — component architecture, data flow, and security/ToS boundaries
- [`docs/ROADMAP.md`](docs/ROADMAP.md) — M0, M1, and M2 milestones and step status
- [`docs/DECISIONS.md`](docs/DECISIONS.md) — decision ledger (`D-001` onwards)
- [`docs/GLOSSARY.md`](docs/GLOSSARY.md) — plain-language glossary of widget and quota terms
- [`docs/THIRD_PARTY.md`](docs/THIRD_PARTY.md) — upstream attributions, copyright holders, and runtime components

## Contributing

Every commit must carry a [Developer Certificate of Origin](https://developercertificate.org/) sign-off (`git commit -s`, D-011), and all tests, fixtures, logs, and examples must use synthetic data only (`AGENTS.md` §2 rule 8). AI agents working on this repository should start with [`AGENTS.md`](AGENTS.md).

## Publisher

Antigravity Usage is published by **SerpentSoftware**.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/branding/serpentsoftware-mark-dark.svg">
  <img src="docs/branding/serpentsoftware-mark.svg" alt="SerpentSoftware logo" width="64">
</picture>

## License

- **Code and documentation:** Licensed under `GPL-3.0-or-later`; see [`LICENSE`](LICENSE) and [`LICENSES/GPL-3.0-or-later.txt`](LICENSES/GPL-3.0-or-later.txt).
- **Publisher logo:** The SerpentSoftware mark in [`docs/branding/`](docs/branding/) is the publisher's brand mark and is outside the `GPL-3.0-or-later` license. It is covered by [`LicenseRef-SerpentSoftware-Logo`](LICENSES/LicenseRef-SerpentSoftware-Logo.txt): you may copy it unmodified with this project to identify the publisher, and must remove it and its `REUSE.toml` annotation if you publish a renamed fork.

Full per-file license and copyright metadata follows the REUSE specification and is recorded in [`REUSE.toml`](REUSE.toml) and [`LICENSES/`](LICENSES/).