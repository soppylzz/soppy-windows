# soppy-windows contributor guide

## What ships

This repository contains one Windows 11 taskbar preset for the standard, registry-backed installation of Windhawk. The release must work from an extracted ZIP with no Git checkout, package manager for scripts, or build step. WinGet can install Windhawk. Users install and enable Windows 11 Taskbar Styler in Windhawk.

Keep runnable commands in `scripts/`, shared functions in `scripts/lib/` and test entry points in `tests/`. Resolve configuration, snapshots and build output from the repository root.

- `scripts/install.ps1` handles prerequisites. `scripts/uninstall.ps1` restores the first backup for this Windows account. Keep both entry points runnable from any working directory.
- `scripts/apply.ps1` owns elevation, account checks and serialization. `scripts/lib/Profiles.ps1` reads, compares, writes and verifies settings.
- `theme.json` sets the base theme, alignment and module order. `tokens.json` owns reusable values. Put selectors in `modules/` and Windows build workarounds in `compatibility/`.
- `scripts/build.ps1` generates flat keys in `dist/settings.json`. Install builds in memory. `scripts/restore.ps1` applies a preset snapshot. Uninstall uses the machine's saved configuration, which may have no theme at all.

## PowerShell and configuration

Support 64-bit Windows PowerShell 5.1 and PowerShell 7. Use full cmdlet names, verb-noun functions, four spaces, explicit UTF-8 for JSON and paths relative to `$PSScriptRoot`. Keep scripts ASCII-compatible for 5.1. Use two spaces in JSON. Do not evaluate text from a profile as code.

Write code, comments, diagnostics and agent instructions in English. Comment on the reason for a layout workaround or a recovery invariant. Keep ordinary control flow self-explanatory. Avoid embedding machine paths, account names and timestamps in shared settings.

Preserve the Windows alignment value of 1 so Start opens centrally. Keep the dock and tray centered as one unit. The 26H2 offset cancels DockLike's built-in 6 DIP displacement. Do not replace it with a monitor-specific offset. Preserve the zero-duration background transition and fallback opacity when updating hover states.

Windhawk stops at the first missing index. Generate contiguous arrays, keep all states of a property in one rule, and remove obsolete entries only within the managed key set. Native constants use `$Name`, build substitutions use `${Name}`, and double braces are Windhawk runtime expressions.

## Installation and recovery

Limit writes to Taskbar Styler's `theme`, `controlStyles`, `styleConstants`, its change notification and the current user's `TaskbarAl`. Preserve other options, empty strings and absent values. Save the original profile before the first write. Never replace it during upgrades. Verify writes, roll back on failure and only retire the active backup after a successful restore. Keep local backups out of Git and release archives.

Tests must never install software, request administrator rights or touch the real Explorer and Windhawk settings. Use a unique disposable registry key and temporary folder. Never uninstall the user's working setup as a smoke test.

## Verification

From the project root, run:

```powershell
.\scripts\build.ps1
.\tests\run.ps1
powershell.exe -NoProfile -File .\tests\run.ps1
```

The tests compare generated rules by selector and property against the original v1.0 snapshot, allowing only the documented inherited defaults. When intentionally changing the design, inspect the semantic diff and revise the expectations. Preserve historical snapshots in Git. Use `.\scripts\build.ps1 -Freeze` only for an approved new baseline.

On a configured desktop use `.\scripts\install.ps1 -Check` to compare the installed modular profile. For layout changes, check both 100% and 150% scaling, add and remove one app, check tray clipping, hover and leave, then open Start on each screen. Record which builds and displays were actually tested.

## Documentation and release

Keep `README.md` and `README.zh-cn.md` in sync. Use natural English and Simplified Chinese with matching commands, prerequisites, links and recovery behavior. Keep the centered SVG, badges and language switcher together. Prefer a short explanation over repeated captions. Use a real, clean desktop capture and inspect it for private content before committing.

Keep the title self-contained and legible on light and dark backgrounds. Include runtime files, both READMEs, the license and preview in release ZIPs. Exclude personal snapshots, registry exports, generated test data and Git metadata. Test a fresh extraction before tagging.
