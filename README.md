# 魔法使いの夜 — Unofficial iOS Port

**v0.33 · Build 445** | iOS / iPadOS 18+ | ARM64 | Metal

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

## 最新版本：v0.33 Build 445（Objective-C++ 编译修复）

- 根据 Build 444 的 Xcode 16.4 真机目标云构建日志，修复 `ios/SceneView.mm` 第 205 行 Objective-C++ 实例变量非法 `=0` 初始化，解决随后三个统计变量未声明的连锁错误（共 11 条报错）。
- 实例变量依靠 Objective-C 对象零初始化，保留原有统计重置逻辑；不关闭粒子实例化，不修改渲染、音频、资源预读及游戏运行逻辑。
- 已使用 Clang 对原错误与修正声明进行语法回归验证。完整 Xcode/Metal 编译、IPA 打包和真机性能仍需验证。

### 保留 Build 444 构建兼容性增强

- 保留 Build 443 的运行逻辑及优化。Metal 首先构建实例化粒子着色器；如果失败，尝试只禁用该着色器并重新编译，原逐粒子路径仍可绘制完整特效。若仍失败，构建退出并保留错误日志。
- GitHub Actions 新增 `legacy_particles` 选项（默认关闭）；本地可设置 `WOH_DISABLE_PARTICLE_SHADER=ON`。失败时 Actions Summary 列出首批工具链、配置及编译错误，完整日志（含打包和 Metal 原始编译日志）仍由 artifact 上传。
- Build 444 的兼容回退与诊断仍保留；该次云构建失败的 Objective-C++ 声明问题已在 Build 445 修复。

### 保留 Build 443 性能改动

- 已完整显示的多字注音词组可使用 GPU 图集；部分显示的词组保留 CoreText 路径，避免改变逐字渐显。增加有界失败布局缓存，减少过渡页面交替时重复构建。
- 图片预读扫描上限由 768 条指令 / 8 个候选扩大至 1152 条 / 12 个候选，仍受总候选数、内存预算及安全等待条件约束。预读线程使用 user-initiated QoS。
- 异步 BGM / 语音续填的 AVAudioPCMBuffer 分配和 PCM 复制移至后台；主线程保留播放器生命周期和缓冲调度。新增音频引擎启动、首批调度、播放器启动独立计时。未改变采样率及音频格式。
- 尚未在 iPhone 上验证实际收益；音频引擎启动和同步图片冷加载仍可能阻塞主线程。

### 保留 Build 442 性能改动

- 普通直通 RGBA 图层使用硬件双线性采样，保持纹理边界、色彩和透明度计算；硬件舍入可能与手动采样有细微差别。特殊混合、颜色处理、预乘纹理仍使用原算法。
- 性能优化：相邻同纹理粒子实例化绘制（保留顺序、原始透明度和采样计算）；可回退原渲染路径。
- 扩展安全的 mode 1 过渡和无文字静态动画双帧提交，保留复杂波动及资源 ACK 的原有保护。
- 持久文字图集避免重复预打包，修正共享纹理的缓存计费，图集换代时清理旧页面。
- BGM / 语音首批 PCM 的平台缓冲分配与复制移动到后台，音频图连接、启动和调度仍在主线程。
- 新增粒子绘制数量、批次、CPU 编码以及过渡场景 CPU 计时，便于真机对比；未承诺 60 FPS。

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
