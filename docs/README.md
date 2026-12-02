<!-- SPDX-FileCopyrightText: 2026 Fabian Drywa -->
<!-- SPDX-License-Identifier: GPL-3.0-or-later -->

# The docs folder: a map

Start here after [`../AGENTS.md`](../AGENTS.md) so you read only the files your task needs.

## How to read this folder

- **The code is the truth.** If a document and the code disagree, the document is the bug — update it in your pull request.
- **Decisions: search by number.** [`DECISIONS.md`](DECISIONS.md) is the decision ledger (`D-nnn`). Look up the numbers your task names (for example `grep -n '^| D-005 ' docs/DECISIONS.md`) and check later rows in case a decision was revised.
- **Roadmap: check the active milestone.** [`ROADMAP.md`](ROADMAP.md) tracks milestones M0, M1, and M2 and the status of each step.

## Files in `docs/`

| File | What it is |
|---|---|
| [`ARCHITECTURE.md`](ARCHITECTURE.md) | Component diagram, data flow (`agy` CLI / passive snapshot -> POSIX `sh` -> Plasma 6 QML), Plasma 6 guardrails, and security/ToS safety boundaries. |
| [`DECISIONS.md`](DECISIONS.md) | Decision ledger (`D-001` onwards) recording who decided each choice, with `Reserved` rows for parallel steps. |
| [`ROADMAP.md`](ROADMAP.md) | Milestone overview and step lists for M0, M1, and M2 with status and dependencies. |
| [`GLOSSARY.md`](GLOSSARY.md) | Plain-language definitions for quota windows, Gemini pools, refresh modes, and Plasma widget packaging terms. |
| [`TESTING.md`](TESTING.md) | Synthetic-only local/CI test commands, passive-snapshot smoke test steps, and the real-click Plasma 6 UI checklist. |

## Planned additions (later M0 steps)

- `docs/THIRD_PARTY.md` *(added in M0.2)*: Upstream license and copyright attribution for adapted GPL-3.0-or-later components (`izll/plasma-claude-usage`, `izll/plasma-codex-usage`, and their contributors, D-004).
- `docs/branding/` *(added in M0.2)*: SerpentSoftware publisher logo SVGs (covered by `REUSE.toml` and `LICENSES/LicenseRef-SerpentSoftware-Logo.txt`, separate from the widget's GPL-3.0-or-later code).
