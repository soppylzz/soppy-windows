# PowerShell and recovery

Support 64-bit Windows PowerShell 5.1 and PowerShell 7. Keep scripts ASCII-compatible with CRLF endings. Use four spaces, full cmdlet names, verb-noun function names and explicit UTF-8 for JSON. Resolve project files from `$PSScriptRoot` and user-supplied paths from the caller's working directory.

## Entry points

- `scripts/install.ps1` checks prerequisites and can install Windhawk with WinGet. The user enables Windows 11 Taskbar Styler in Windhawk. Keep `-Check` read-only.
- `scripts/apply.ps1` validates the profile and handles same-account elevation and locking. Never execute profile values as code.
- `scripts/restore.ps1 -Path <file>` applies an explicit full profile. Add `-Check` to compare it first.
- `scripts/uninstall.ps1` restores the first backup for this account. It leaves Windhawk and the mod installed.

## User configuration

Use `$HOME\.soppy\windows` for the current account. `scripts/lib/Configuration.ps1` seeds `tokens.json`, the JSON modules and finally `theme.json` on first install. After that, read the user's files without syncing repository changes over them. Keep restore and uninstall independent of the editable configuration.

With `-Check`, use the local configuration when present and fall back to the repository on a fresh machine. Never seed files, migrate backups or request elevation in check mode.

## Write boundaries

Keep registry and backup functions in `scripts/lib/Profiles.ps1`. Only manage Styler's `theme`, `controlStyles`, `styleConstants`, `SettingsChangeTime` and the current user's `TaskbarAl`. Preserve unrelated settings and distinguish missing values from empty strings.

Save `~/.soppy/windows/backups/before-install.json` before the first registry change. Preserve it through upgrades. Verify every write, roll back partial changes and retire the backup only after a successful uninstall. A failed first install must leave no active install marker.

For older installations, move the validated active backup from `%LOCALAPPDATA%\soppy-windows\before-install.json` before returning on a matching profile. Leave old archives alone. If both paths have active backups, stop and preserve both.

## Test isolation

Use a unique temporary HKCU key and folder for each test run. Suppress Explorer notifications and clean up in `finally`. Tests must never install software, request elevation or write to live taskbar settings.
