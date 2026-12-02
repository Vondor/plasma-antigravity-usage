<!-- SPDX-FileCopyrightText: 2026 Fabian Drywa -->
<!-- SPDX-License-Identifier: GPL-3.0-or-later -->

# Glossary

Plain-language definitions for the terms used in Antigravity Usage's interface, settings, and documentation.

| Term | Plain-language meaning |
|---|---|
| **5-hour window** | Short-term rolling usage limit measured over a 5-hour period. Shown as one of the two main indicators in the panel and as a ring in the popup. |
| **Weekly window** | Longer-term usage limit measured across a 7-day period. Shown alongside the 5-hour window so users can spot both short bursts and weekly totals at a glance. |
| **Gemini Models pool** | The primary Google Antigravity quota bucket covering standard Gemini models. Always displayed in both the panel compact view and the popup full view (D-006). |
| **Additional Gemini pools** | Extra Gemini-specific quota buckets reported by Antigravity when active on an account (for example, `Gemini 4 Argon`). Displayed as dynamic rows in the popup whenever present. Non-Gemini pools (Claude, GPT/Codex) are intentionally excluded (D-006). |
| **Passive snapshot file** | A local JSON file at `~/.cache/plasma-antigravity-usage/usage.json` that the widget can read without running `agy` or making any network requests. Useful for offline setups or users who prefer updating the file from their own script (D-005). |
| **Manual refresh** | The default update mode: the widget checks for new quota data only when the user explicitly clicks Refresh, generating zero background CLI or network traffic (D-005). |
| **Opt-in auto-refresh** | An optional setting that refreshes quota data automatically on a user-chosen interval. Off by default and accompanied by a plain-language consumer-ToS notice so users make an informed choice (D-005). |
| **Reset countdown** | The remaining time until a quota window (5-hour or Weekly) resets back to full availability, displayed in plain relative form (such as `2h 15m` or `3d 4h`). |
| **Plasmoid** | A KDE Plasma desktop or panel widget written in QML and installed into Plasma (`io.github.vondor.antigravityusage`). |
| **`.plasmoid` package** | A standard ZIP archive containing `metadata.json` and `contents/` that users can install directly through Plasma's widget manager, `kpackagetool6`, GitHub Releases, or the KDE Store (D-008). |
