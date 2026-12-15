# DockLike v1.0

Windows 11 26H2 · Windows 11 Taskbar Styler 1.11.2 · Git 标签 `DockLike/v1.0`

Windows 的 `TaskbarAl=1` 让开始菜单居中弹出。DockLike 将应用栏和右侧状态栏作为一个整体居中。背景跟随系统深浅色，图标尺寸和间距使用逻辑像素（DIP）。

v1.0 的 `snapshots/stable.json` 保存了从实机导出的原始 89 项及 Windows 对齐设置。模块构建结果为 84 项，沿用主题的容器底色和 4 个默认透明度状态。两份配置的控件顺序也有调整，所以首次应用前请用 `.\restore.ps1 -Check` 核对原版，应用精简版后用 `.\apply.ps1 -Check` 核对源码。

## 日常使用

在本目录打开 64 位 PowerShell 5.1 或 7，按需执行单条命令。

| 命令 | 用途 |
| --- | --- |
| `.\apply.ps1 -Check` | 只读对比源码与当前配置。有差异时返回错误并列出前五个键 |
| `.\build.ps1` | 生成可检查的扁平配置 `dist/settings.json` |
| `.\apply.ps1` | 直接从模块构建并应用。仅有差异时申请管理员权限、备份和刷新 |
| `.\restore.ps1 -Check` | 只读核对稳定版快照 |
| `.\restore.ps1` | 跳过工作区模块，恢复 `snapshots/stable.json` |
| `.\restore.ps1 -Path .\snapshots\local\具体文件名.json` | 恢复某次写入前的自动备份 |

应用范围是当前用户的任务栏对齐方式，以及 Windhawk 系统级 `windows-11-taskbar-styler` 的 `theme`、`styleConstants` 和 `controlStyles`。在 Windhawk 界面手动修改这三项后，下一次应用会用模块配置覆盖它们。可在 `snapshots/local/` 找到写入前的版本。写入或回读失败时，脚本会尝试自动回滚。

## 修改入口

| 文件 | 负责内容 |
| --- | --- |
| `theme.json` | 基础主题、Windows 对齐方式、模块加载顺序和已验证的插件版本 |
| `tokens.json` | 颜色、字体、圆角、间距、图标尺寸与悬停强度 |
| `modules/layout.json` | 组合居中、托盘位置。两个 4 DIP 的偏移合成 8 DIP 间距 |
| `modules/surface.json` | 两个容器的圆角与描边。底色由 DockLike 读取 `DockBackground` |
| `modules/typography.json`、`modules/icons.json` | 时间、日期、搜索、应用图标和垂直校准 |
| `modules/spacing.json`、`modules/interaction.json` | 按钮内边距、公共高亮与各自的活动、按下、选中状态 |
| `compatibility/windows-26h2.json` | 抵消 DockLike 内置的 6 DIP 偏移，按托盘实际宽度裁出 Dock 背景 |

`tokens.json` 中的 `constants` 由 Windhawk 解析，写作 `$HoverRadius`。`values` 在构建时展开，写作 `${IconSize}`。双花括号由 Windhawk 在运行时求值。调整悬停强度时，画刷的 18% 乘以 `HoverOpacity` 得到约 12%，乘以 `ActiveOpacity` 得到约 6%。

构建器按模块顺序生成连续索引，并将 `common` 展开到各自的控件规则。修改同一控件的同一属性时，将各状态放在同一条规则里。生成目录和本机自动备份由 Git 忽略。

## 发布

修改后运行 `.\apply.ps1` 和 `.\apply.ps1 -Check`。检查增减应用后的整体居中、开始菜单、时钟、悬停和多屏缩放。确认稳定后才运行 `.\build.ps1 -Freeze` 更新稳定快照，再用 `.\restore.ps1 -Check` 核对。将源码和快照一起提交，给新提交打新的版本标签。

需要取回 v1.0 的文件时，可在本目录运行 `git archive --format=zip --output=dist/DockLike-v1.0.zip DockLike/v1.0:Windhawk/DockLike`（先构建以创建 `dist`）。解压后执行其中的 `.\restore.ps1` 即可应用该版快照。
