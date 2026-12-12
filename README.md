# 魔法使いの夜 — Unofficial iOS Port

**v0.33 · Build 441** | iOS / iPadOS 18+ | ARM64 | Metal

《魔法使いの夜》（WITCH ON THE HOLY NIGHT / 魔法使之夜）的非官方 iOS 原生运行器。基于上游 [mahoyo-steam-android-port](https://github.com/david419kr/mahoyo-steam-android-port) 的共享 C++ Runtime，使用 Objective-C++、UIKit 与 Metal 实现 iPhone / iPad 前端，目标是在移动设备上尽可能还原 PC 版的视觉小说体验。

> 本项目为独立的非官方移植项目，非 TYPE-MOON、Aniplex 或 Valve 官方产品。需要自行提供合法购买的游戏数据，不包含商业游戏本体、剧情、音乐、视频或汉化文本。应用图标来自 Aniplex 的 Google Play 页面，不属于本项目 MIT 许可范围；公开分发前须确认授权，未获授权应替换为自有图标。

## 功能

- iOS / iPadOS 18+，ARM64 原生运行，Metal 图形渲染。
- PC 风格标题、系统菜单、存读档、历史、书库、图录及音乐界面。
- 标题页运行器工具内的「全剧情、图录及乐曲解锁」开关：开放书库、全部 401 组 CG（1314 个差分）和 56 首乐曲；关闭恢复正常收集解锁条件，不写入虚假的通关、已读或收集进度。
- 触控操作、虚拟鼠标、阅读工具栏、自动阅读、已读快进及语音重播。
- HFA 原始资源导入、Steam 1.1 资源识别、本地离线运行；不包含 Steam 登录或下载功能。
- GPU 文字图集、图像预加载与缓存、异步 BGM / 语音、动画分辨率锁定及性能诊断导出。
- 支持导入自备澄空汉化文本和 TTF / OTF / TTC 字体，部分原版效果及文字度量仍待完善。
- iOS 18 Game Mode 声明（`GCSupportsGameMode` 与 `LSSupportsGameMode`），启用由系统决定。

## 最新版本：v0.33 Build 441

- 修复图录正常收集：已记录的 CG 不再受额外剧情标记阻挡；统一图片名称并兼容旧版重复后缀记录。稳定剧情画面中的目录 CG 可补充收集，不通过预加载或鉴赏界面批量解锁。旧存档无需转换；没有记录的历史 CG 需重看对应剧情。
- 桌面名称：`魔法使いの夜`，内部名称：`Mahoyo`。
- 使用 Google Play 应用图标，现有 240×240 来源图放大至 1024×1024；不是高清母版。
- 保留 Build 433 的动画分辨率锁定及 AVPlayer 诊断、Build 434 的 Game Mode 配置。
- 保留 Bundle ID `org.mahoyo.port.ios.experimental`，不更改存档格式。
- 独立 iOS 源码整理：仅保留当前 iOS 构建源码、共享运行时、资源准备工具、云构建、本地构建和许可文件；不包含历史版本、开发测试和参考验证数据。

## 构建 IPA

### GitHub Actions

1. 将本仓库文件提交至 GitHub（包含隐藏目录 `.github/`）。
2. 打开 **Actions → iOS runtime preview → Run workflow**，首次构建建议保持 experimental_jit 关闭。
3. 构建成功后下载 Artifacts 中的 `ios-build-preview`，解压获得 `MahoyoIOS-preview-unsigned.ipa`。
4. IPA 未签名，需要使用自己适用的签名及安装方式。

### macOS 本地

需要完整 Xcode、iPhoneOS SDK、Metal 编译工具、CMake 3.22+ 和网络连接。

```bash
bash scripts/build-ios-local.sh
```

输出：`dist-ios/MahoyoIOS-preview-unsigned.ipa`。

## 游戏资源

使用合法取得的 Steam 1.1 游戏目录（`WoH.exe` 与完整 HFA），或通过桌面准备工具生成的数据。请参阅 [iOS 使用说明](IOS-START-HERE.md)。不提供商业游戏资源下载。升级或重签名前先备份存档与游戏数据；同一 Bundle ID 不保证不同签名方式下容器一定保留。

## 项目结构

| 目录 | 用途 |
| --- | --- |
| `ios/` | 原生前端、Metal shader、图标、导入与音视频 |
| `runtime/` | C++ 运行时、脚本 VM、存档及效果 |
| `ios/upstream-java/` | 桌面资源准备所需的上游 Java 文件，非 Android 应用 |
| `tools/`, `data/` | 资源准备与配置 |
| `scripts/`, `.github/` | 本地构建与 CI |
| `licenses/` | 第三方许可 |

## 状态与限制

开发预览版本。轻量源码版不包含开发测试套件，云构建直接编译并验证 IPA 资源和配置。本版本尚未进行 Xcode 构建、签名、真机运行或完整通关验证。实验 JIT 默认关闭；不承诺特定帧率、所有设备兼容或 Game Mode 必定自动开启。欢迎提交附设备型号、系统版本及诊断 TXT 的问题报告。

## License / Credits

原始项目 MIT 许可，Copyright (c) 2026 david419kr。保留 [LICENSE](LICENSE)、[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)（含上游历史 Android 依赖说明）及第三方许可文本。游戏名称、美术、商标、剧情、音视频及翻译归各自权利人所有。本项目不授予这些内容的再分发权利。
