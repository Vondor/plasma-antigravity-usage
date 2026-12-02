<!-- SPDX-FileCopyrightText: 2026 Fabian Drywa -->
<!-- SPDX-License-Identifier: GPL-3.0-or-later -->

# Third-Party Code, Attribution & Runtime Components

This file records every approved third-party code reuse, preserved upstream copyright holder, and external runtime component for **Antigravity Usage** (`io.github.vondor.antigravityusage`), in accordance with [`AGENTS.md`](../AGENTS.md) §2 rule 9 and §3.

No code from another project is copied or adapted without:
1. License compatibility with `GPL-3.0-or-later`,
2. Explicit maintainer approval (`AGENTS.md` §3),
3. Verbatim preservation of all upstream `SPDX-FileCopyrightText` and `SPDX-License-Identifier` headers in every adapted file, and
4. An attribution entry in this document (and upstream credit in [`README.md`](../README.md)).

---

## Approved Upstream Code Adaptation (D-004)

Maintainer approval recorded in [`docs/DECISIONS.md`](DECISIONS.md) (D-004, Q-5).

| Upstream Project | Repository | License | Reference / Notes |
|---|---|---|---|
| `izll/plasma-claude-usage` | <https://github.com/izll/plasma-claude-usage> | `GPL-3.0-or-later` | Plasma 6 QML layout, components, cache store, and 15-language `Translations.qml` architecture; see upstream issue `#42`. |
| `izll/plasma-codex-usage` | <https://github.com/izll/plasma-codex-usage> | `GPL-3.0-or-later` | Companion Plasma 6 quota widget layout and Plasma 6 guardrail patterns (`DataSource` constant commands, lazy `LocalStorage`). |

### Preserved Upstream Copyright Holders

Every file adapted from the upstream repositories above retains its original `SPDX-FileCopyrightText` notices alongside `Fabian Drywa` for Antigravity Usage modifications:

| Copyright Holder | Years | Components |
|---|---|---|
| `izll` | 2025, 2026 | Core plasmoid QML structure, `CompactView.qml`, `Translations.qml`, settings layout, and script/parser conventions |
| `Hody` | 2026 | `UsageRing.qml`, `TrendChart.qml`, `ModelRow.qml`, `FullView.qml` |
| `Gabriel A. Devenyi` | 2026 | `CacheStore.qml` (lazy `QtQuick.LocalStorage` wrapper with fallback) |
| `noctuum` | 2026 | `ServiceStatusCard.qml` *(preserved if this component is adapted)* |

### Per-File Provenance Ledger (populated in M1)

No upstream QML files have been imported yet during M0 (governance and CI setup). As each adapted file lands in Milestone M1 (`M1.2`–`M1.5`), its local path, upstream repository, exact upstream commit SHA, and preserved copyright holders will be recorded in the table below.

| Local File | Upstream Repository | Upstream Commit SHA | Preserved Copyright Holders | License |
|---|---|---|---|---|
| *(populated as adapted files land in M1)* | — | — | — | `GPL-3.0-or-later` |

---

## Runtime Environment & External Tools (Not Bundled)

Antigravity Usage is pure KDE Plasma 6 QML plus a POSIX `sh` fetcher with zero compiled binaries and zero bundled third-party libraries.

| Component | Role | License | Bundled? |
|---|---|---|---|
| KDE Plasma 6 (`X-Plasma-API-Minimum-Version: 6.0`), Kirigami, `Plasma5Support`, Qt 6 QML | Desktop widget host and standard Plasma UI modules provided by the user's system | `GPL-2.0-or-later` / `LGPL-2.0-or-later` / `LGPL-3.0-or-later` | No (system runtime) |
| POSIX `sh` & standard core utilities | Executes `package/contents/scripts/fetch_usage.sh` | System-provided | No (system runtime) |
| Official `agy` CLI *(optional)* | User-installed CLI invoked in CLI mode (`agy usage --json` / `agy -p "/usage"`); not required in passive snapshot mode (D-005) | Separate third-party tool | No (external CLI) |

---

## Publisher Brand Mark (Not Third-Party Code)

The SerpentSoftware logo SVGs in [`docs/branding/`](branding/) (`serpentsoftware-mark.svg` and `serpentsoftware-mark-dark.svg`) are the publisher's brand mark, not part of the `GPL-3.0-or-later` code or documentation license. They are licensed separately under [`LicenseRef-SerpentSoftware-Logo`](../LICENSES/LicenseRef-SerpentSoftware-Logo.txt) and annotated in [`REUSE.toml`](../REUSE.toml).
