---
name: verify-docklike
description: Check the soppy-windows DockLike theme, build output and installer lifecycle after changes, or compare the preset with a configured Windows desktop.
---

# Verify DockLike

Run the isolated suite from the repository root in both 64-bit shells.

```powershell
powershell.exe -NoProfile -File .\tests\run.ps1
pwsh.exe -NoProfile -File .\tests\run.ps1
```

Check the exit code of each run. The suite covers style indices, layout, hover states, JSON export, first-run setup, local edits, legacy backup migration, upgrades, uninstall and rollback. See the [test isolation rules](../../rules/powershell.md#test-isolation) when changing the suite.

For a refactor, compare the output of `.\scripts\build.ps1 -PassThru` with the previous build. Check alignment, Styler version and every indexed setting. Compare parsed values across shells since JSON formatting can differ.

## Desktop checks

Run `.\scripts\install.ps1 -Check` to compare the live settings with `~/.soppy/windows/` or, before initialization, the repository defaults. This check must leave files and registry values untouched. To distinguish a local customization from a change in the defaults, compare `.\scripts\build.ps1 -PassThru` with the same command using `-ConfigRoot "$HOME\.soppy\windows"`.

After an authorized layout change, check available displays at 100% and 150% scaling. Open and close an app to check group centering. Right-click apps near both ends and in the middle. Check that each jump list opens above its own icon, allowing for screen-edge clamping. Inspect icon sharpness and tray clipping, hover and leave both panels, then open Start on each display. Report the Windows build, screens and scaling actually tested. Keep visual observations separate from registry checks.
