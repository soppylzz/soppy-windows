<h1 align="center"><img width="60%" src="./assets/wordmark.svg" alt="soppy-windows"/></h1>

<p align="center">
  <img src="https://img.shields.io/badge/Windows_11-0078D4" alt="Windows 11" />
  <a href="https://windhawk.net/mods/windows-11-taskbar-styler"><img src="https://img.shields.io/badge/Windhawk-Taskbar_Styler-1759a8" alt="Windhawk Taskbar Styler" /></a>
</p>

<div align="center">

[English](README.md) | [简体中文](README.zh-cn.md)

</div>

A floating Windows 11 taskbar built on [DockLike](https://github.com/ramensoftware/windows-11-taskbar-styling-guide/tree/main/Themes/DockLike). The app dock and system tray stay centered together as you open and close apps. Start opens in the middle of the screen.

## Preview

![The dock and system tray over a blue desktop at sunset](assets/desktop.png)

## Install

Extract the ZIP and open 64-bit PowerShell in the project root (the folder containing `scripts` and `tokens.json`). Run this from your usual Windows account and accept the administrator prompt.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\install.ps1
```

On a new PC, the script uses WinGet to install [Windhawk](https://windhawk.net/). In **Windhawk → Explore**, install and enable [Windows 11 Taskbar Styler](https://windhawk.net/mods/windows-11-taskbar-styler), then run the same command again.

Tested on Windows 11 26H2 with Taskbar Styler 1.11.2 at 100% and 150% scaling.

## Uninstall

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\uninstall.ps1
```

This restores your previous Taskbar Styler settings and Windows alignment from `%LOCALAPPDATA%\soppy-windows\before-install.json`. Windhawk and the mod stay installed.

## Customize

Edit [tokens.json](tokens.json) for icon size, spacing, corners and hover opacity. Run the install command again to apply your changes. Updates keep the first backup.

[MIT](LICENSE) covers the project code. The wallpaper and app icons in the preview belong to their respective creators.
