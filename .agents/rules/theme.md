# Theme and layout

`theme.json` defines the base theme, Windows alignment, tested Styler version and module order. The order determines Windhawk's numbered registry keys. Keep it stable during refactors.

- Edit reusable values in `tokens.json`. The builder substitutes `${Name}` from `values`. Windhawk resolves `$Name` from `constants` and evaluates `{{...}}` at runtime.
- Use two spaces in JSON. Keep all states of a property in one rule. A module's `common` styles apply to each of its rules. Windhawk stops reading at the first missing index.
- Keep `taskbarAl` at `1` for centered Start. `modules/layout.json` positions the dock and tray as a group. `modules/frame.json` reserves the live tray width when Windows places it inside the taskbar frame.
- When the tray is inside the frame, Explorer locates jump lists relative to the left edge. Keep the frame and repeater at that origin. DockLike shifts buttons and the tray by `6 + $DockOffset`, half the available space measured from the container and repeater. Apply the same shift to the background and reserve room for it in the frame. Avoid measuring the resized frame itself.
- Keep the fallback opacity and zero-duration background transition in `modules/interaction.json` to prevent a flash when the pointer leaves.

Run `.\scripts\build.ps1` to inspect repository defaults. Pass `-ConfigRoot "$HOME\.soppy\windows"` to inspect the user's copy. Use `-OutFile "$env:TEMP\settings.json"` to export flat JSON. Install uses `-PassThru` for the full in-memory profile, including alignment and Styler version. Only a full profile can be used for recovery.
