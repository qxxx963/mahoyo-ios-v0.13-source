# iOS v0.33 Build 439 使用说明

## 构建与安装

最低 iOS / iPadOS 18.0，ARM64，Metal。按 [README](README.md) 使用 GitHub Actions 或 macOS 本地脚本构建未签名 IPA。安装前自行签名。Bundle ID 为 `org.mahoyo.port.ios.experimental`，升级前备份游戏数据和存档。

## 准备游戏资源

使用自己合法获得的 Steam 1.1 完整游戏文件夹（WoH.exe 和所有 HFA）。iOS 不含 Steam 登录或下载功能。应用内导入本地目录，或使用桌面工具准备资源。桌面交互工具在项目根目录运行：

```bash
python ios/desktop/prepare_wizard.py
```

桌面工具需要 Python、JDK 21 或更新版、网络获取 Python 依赖和 iced-x86；根据提示选择原始 Steam 游戏目录及输出目录。也可使用 `python ios/desktop/prepare.py --help` 查看手动参数。工具会验证原始文件版本及完整性。准备完成后将输出目录转移至 iOS 设备，按应用内导入提示选择。不要公开分发游戏文件。

## 操作与自定义

- 单指轻点推进；双指轻点打开或关闭系统菜单。
- 右侧 ‹、向左滑动入口或双指长按打开运行器工具；原版菜单或动画等活动时可能禁止打开。
- 顶部轻点打开阅读栏，可使用自动、跳过已读、快速存读档及语音重播。
- 可通过工具导入自备、未重编码的 `woh_chs_fixed.txt` 澄空汉化文本；可导入 TTF/OTF/TTC 字体。原版文字度量尚未完全还原。
- 性能与动画选项、诊断导出可在运行器工具内查看。动画分辨率选项作用于 Metal 场景，不直接改变 AVPlayer 视频分辨率。

## 验证与版本

参阅 [Build 439](BUILD439-JAPANESE-DISPLAY-NAME.md)、[Build 438](BUILD438-GOOGLEPLAY-ICON.md)、[Build 434](BUILD434-IOS-GAME-MODE.md)、[Build 433](BUILD433-ANIMATION-LOCK-MOVIE-DIAGNOSTICS.md)。本包为源码，不是已经签名或真机验证的 IPA。
