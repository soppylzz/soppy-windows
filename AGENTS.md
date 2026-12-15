# soppy-windows

This repository contains a DockLike configuration for Windows 11 and the standard, registry-backed installation of Windhawk. The repository supplies defaults for the first install. Subsequent installs read the user's copy in `~/.soppy/windows/`.

Write code, comments, diagnostics and agent instructions in English. Use short comments to explain layout workarounds and recovery safeguards. Change a user's desktop only when explicitly requested.

## Rules

Read the rules for the files you change. Follow the [Git commit rules](.agents/rules/git.md) whenever you create, amend or rewrite commits.

- [Theme and layout](.agents/rules/theme.md) covers `theme.json`, `tokens.json`, `modules/` and generated settings.
- [PowerShell and recovery](.agents/rules/powershell.md) covers `scripts/`, `tests/`, registry access and backups.
- [Documentation and assets](.agents/rules/documentation.md) covers the bilingual READMEs, wordmark and desktop preview.

## Skills

- [Verify DockLike](.agents/skills/verify-docklike/SKILL.md) after changes to the theme, build or installer.
