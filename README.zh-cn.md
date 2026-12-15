<h1 align="center"><img width="60%" src="./assets/wordmark.svg" alt="soppy-windows"/></h1>

<p align="center">
  <img src="https://img.shields.io/badge/Windows_11-0078D4" alt="Windows 11" />
  <a href="https://windhawk.net/mods/windows-11-taskbar-styler"><img src="https://img.shields.io/badge/Windhawk-Taskbar_Styler-1759a8" alt="Windhawk Taskbar Styler" /></a>
</p>

<div align="center">

[English](README.md) | [简体中文](README.zh-cn.md)

</div>

基于 [DockLike](https://github.com/ramensoftware/windows-11-taskbar-styling-guide/tree/main/Themes/DockLike) 的 Windows 11 悬浮任务栏。打开或关闭应用时，Dock 和状态栏一起居中，开始菜单也从屏幕中央弹出。

## 预览

![蓝色暮光桌面下方，应用栏和状态栏并排居中](assets/desktop.png)

预览中的壁纸和应用图标归各自的创作者所有。

## 安装

克隆或下载仓库后，在根目录（包含 `scripts` 和 `tokens.json` 的文件夹）打开 64 位 PowerShell。用日常登录的 Windows 账户执行以下命令，并确认管理员授权。

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\install.ps1
```

新电脑上，脚本会通过 WinGet 安装 [Windhawk](https://windhawk.net/)。在 **Windhawk → 浏览** 中安装并启用 [Windows 11 Taskbar Styler](https://windhawk.net/mods/windows-11-taskbar-styler)，再运行一次上面的命令。

已在 Windows 11 26H2、Taskbar Styler 1.11.2 和 100%、150% 缩放下测试。

## 卸载

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\uninstall.ps1
```

脚本从 `~/.soppy/windows/backups/before-install.json` 恢复首次安装前的任务栏样式和对齐方式。个人配置、Windhawk 和模组都会保留。

## 自定义

首次安装会将 `theme.json`、`tokens.json` 和 `modules/` 复制到 `~/.soppy/windows/`（即 `%USERPROFILE%\.soppy\windows`）。以后安装时直接读取这份配置，拉取仓库更新不会覆盖个人设置。

在 `~/.soppy/windows/tokens.json` 中调整图标大小、间距、圆角和悬停透明度，再运行安装命令即可应用。

## 许可证

[MIT](https://github.com/soppylzz/soppy-windows/blob/main/LICENSE)。
