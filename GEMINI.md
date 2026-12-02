<!-- SPDX-FileCopyrightText: 2026 Fabian Drywa -->
<!-- SPDX-License-Identifier: GPL-3.0-or-later -->

@AGENTS.md

# Gemini / Antigravity notes

- `AGENTS.md` is the single source of truth. Do not duplicate its rules here.
- Before starting work, read `docs/README.md` (the map of the docs folder), then only what your task needs; look up decisions in `docs/DECISIONS.md` by their `D-nnn` number.
- Prefer small, reviewable changes. Run the relevant local checks (`shellcheck`, `qmllint`, `ci/check-package.py`, `tests/test_parser.sh`, `reuse lint`) before committing.
- End every commit with the Gemini co-author trailer (`Co-authored-by: Gemini <200291788+gemini-code-assist@users.noreply.github.com>`) and the DCO sign-off (`Signed-off-by: Fabian Drywa <dev@serpentsoftware.de>`, D-011), with no duplicate `Signed-off-by` lines.
- Never quote the maintainer verbatim in commits, pull requests, issues, or docs, and never read or commit real personal or account data (synthetic data only).
- Respect all six Plasma 6 guardrails (`AGENTS.md` §2) and all human gates (`AGENTS.md` §3); never self-merge a human-gated pull request.
