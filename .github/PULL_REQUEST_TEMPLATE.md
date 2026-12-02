<!-- SPDX-FileCopyrightText: 2026 Fabian Drywa -->
<!-- SPDX-License-Identifier: GPL-3.0-or-later -->

Made by: <tool> (<model>)

## Summary & Why

<!-- What does this pull request change, and why? Link the roadmap step or issue if applicable. -->

## Verification

<!-- List the local checks run and their outcomes (for example: reuse lint, shellcheck, qmllint, ci/check-package.py, tests/test_parser.sh). -->

- [ ] Local lint and validation checks passed
- [ ] Synthetic data only (no real personal, account, or quota data; AGENTS.md §2 rule 8)
- [ ] Every commit ends with the required `Co-authored-by` (if AI-authored) and DCO `Signed-off-by` trailers (AGENTS.md §6 rule 4, D-011)
- [ ] SPDX headers present on all new files (or covered by `REUSE.toml`) and `reuse lint` passes
- [ ] Relevant docs updated (`docs/ROADMAP.md`, `docs/ARCHITECTURE.md`, `docs/DECISIONS.md`, `docs/THIRD_PARTY.md`, `docs/GLOSSARY.md`)
- [ ] Labels set: milestone (`m0`/`m1`/`m2`), area (`area:*`), kind (`step`/`fix`/`ui-round`/`retro`), and `human-gate` if any gate below is ticked

## Human Gates (AGENTS.md §3)

Keep the complete checklist below and tick every gate that applies. If any gate other than **No human gate applies** is ticked, add the `human-gate` label and wait for explicit maintainer approval and merge.

- [ ] Merging human-gated pull requests into `main`, tagging releases (`v*`), or publishing to GitHub Releases or the KDE Store
- [ ] Changes to license, REUSE policy, mission, principles, or boundaries
- [ ] Changing the package ID (`io.github.vondor.antigravityusage`) or display name (`Antigravity Usage`)
- [ ] Adding or changing runtime dependencies or minimum Plasma version (`X-Plasma-API-Minimum-Version`)
- [ ] Breaking settings or cache compatibility once in Beta
- [ ] Changes to publisher/branding (`SerpentSoftware`)
- [ ] Changes touching credentials, external network calls, or ToS-sensitive fetch behavior
- [ ] Weakening CI checks or branch protection
- [ ] Third-party code reuse beyond D-004 (`izll/plasma-claude-usage` and `izll/plasma-codex-usage`)
- [ ] Pull requests from outside the maintainer's agent team
- [ ] No human gate applies
