# Mahoyo iOS preview 0.14.3 / 魔法使之夜 iOS 移植预览

基于用户上传的上游提交 `7d7ec7c0f11e0f2f6a7c6244778379d753c7c2a9`。这是源码开发预览，不是可完整游玩的 IPA。iOS target 不链接 Android、JavaSteam 或网络下载模块。上游 Android 源码保留供对照，桌面工具只复用其数据读取代码。

## 构建 IPA（无需本地 Mac）

将本 ZIP 内的整个仓库解压到新的 GitHub 仓库根目录（包含 `.github`），推送后在 Actions → iOS runtime preview → Run workflow 启动。成功后下载 `ios-build-preview` artifact 中的 `MahoyoIOS-preview-unsigned.ipa`，自行签名侧载。若失败，请下载 `ios-build-preview` 中的 `toolchain.log`、`configure.log`、`build.log` 和（如存在）`ios-build.xcresult`。工作流不再额外拉取上游 main，构建当前源码。用户报告 v0.13 已构建、安装并启动；v0.14.1 的改动尚未通过真实 macOS runner 或设备验证。需要 Xcode 的 Metal 编译工具链（若缺失需通过 Xcode 安装 Metal Toolchain）。工作流会检查 IPA 中存在预编译 `.metallib`。构建需要联网获取固定版本的 Xiph 编解码库和 Capstone；应用使用 iOS 18.0+。

本机 Mac 可运行：

```sh
cmake -S ios -B build/ios -G Xcode -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_SYSROOT=iphoneos -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=18.0 -DCMAKE_XCODE_ATTRIBUTE_CODE_SIGNING_ALLOWED=NO
cmake --build build/ios --config Release --target MahoyoIOS
```

## v0.14.1：原始 Steam 目录直接导入（实验）

用户已经在 iPhone 上拥有完整游戏目录。新版加入 C++ 原生资源安装路径，不再强制 Windows 或 MahoyoMetadata。原有准备包仍可导入。

```text
WITCH ON THE HOLY NIGHT/
  WoH.exe
  data00000.hfa
  data00010.hfa
  ...（共 52 个 Steam 1.1 HFA）
```

在 iPhone「文件」选择上述整个目录。安装器不强制匹配 EXE 或 HFA 的 SHA-256，也不强制匹配固定文件大小；它检查 PE 结构、HFA 索引、成员范围、脚本签名、表记录边界和资源完整性；从 EXE 中提取原版数据，从 HFA 解码 CHS/CTD/CCIT、读取图像尺寸、生成布局/特效/章节/菜单表与音视频索引。原始 Ogg 不转码、不重复提取，MP4 由本地 HFA 提取。安装过程中不联网、不运行 EXE、不需要 JIT。Capstone 仅在 IPA 构建时获取并静态链接，用于原版受限 x86 数据解释器。

重要：为保证重启后资源稳定可读，当前仍把 HFA 复制到应用沙盒（原档案总计约 17.70 GB 十进制），还需为视频、元数据和运行预留空间。不会删除源文件或覆盖已有安装，失败清理本轮暂存目录。APFS 克隆及 LiveContainer 文件访问行为尚未验证，不能保证不增加存储占用。

当前 Linux 合成 PE、375 行 CSV、HFA 图像/音频头及路径边界测试通过；原生表生成器 C++ 已单独编译。但环境无法下载 Capstone 源码，也没有实际游戏 EXE/HFA 或 Xcode。Capstone 访问器测试已加入 GitHub Actions，尚未运行；CommonCrypto、ImageIO、完整原始游戏安装和 iOS 真机尚未验证。v0.13 已经由用户安装启动，无闪退。v0.14.1 是下一次真机测试候选，不能保证一次导入成功。

桌面准备工具仍可作为可选后备路径。若原始目录安装失败，请在中文错误弹窗点击复制诊断并发送，不需要先重传整个游戏目录。

## 本地游戏文件准备（桌面工具，未进行真实游戏验证）

电脑准备流程现在仅为可选后备路径。准备工具只读取用户提供的本地游戏文件，验证上游固定版本的 SHA-256，保留原始 HFA 文件，生成脚本、文字、字体映射和必要引擎元数据；只建立 HW 音频索引（Ogg 保留在 HFA 内，不转码或复制），并复制原 MP4 文件。准备过程完全本地执行。无需登录 Steam，不执行 Windows 游戏程序，不下载游戏。不含游戏资源。

需要 Python 3.12+、Pillow、NumPy、JDK 21 和上游使用的 `io.github.icedland.iced:iced-x86:1.21.0` JAR（从 Maven Central 获取）。先安装 `requirements.txt` 中的 Python 依赖。下载的 JAR 是工具依赖，并非游戏数据。

```sh
python -m pip install -r requirements.txt
python ios/desktop/prepare.py "/path/to/Steam/steamapps/common/WITCH ON THE HOLY NIGHT" "/path/to/MahoyoPrepared" --iced-jar "/path/to/iced-x86-1.21.0.jar"
```

输入目录必须包含 `WoH.exe` 和 `data*.hfa`，输出必须是不存在的新文件夹。准备过程不再生成 ALAC 音频副本，仍会复制 MP4 和生成引擎元数据（真实资源尚未验证，无法准确估计空间），不要使用源游戏目录作为输出。将整个 `MahoyoPrepared` 文件夹传到 iPhone「文件」App，启动预览版后选择导入，再打开 Runtime。手机会复制资源到自己的沙盒，需额外可用空间。现有安装不覆盖，以保护存档。导入检查文件结构，完整哈希检查在电脑端执行。v0.9 继续使用 schema 3 资源包，并尝试兼容 schema 2（原有 ALAC 不再使用，也不自动删除）。旧 schema 1 资源不能直接使用。已有安装请备份存档；此诊断版不提供自动迁移、覆盖或删除功能。

## v0.13：本地设置、窗口水波与首次构建准备

- 新增 `SettingsPanel` 全屏 UIKit 设置面板，由工具栏及标题 `settings` 入口打开，包含文字速度（0 或 10–100 字/秒）、自动等待（500–10000 ms）、总音量、BGM、角色/历史语音、音效、视频音量。应用时保存至 NSUserDefaults，取消不保存，恢复默认需点击应用。打开设置时暂停 Runtime/音频，关闭后按应用前后台状态恢复。为避免打断关键 GPU 确认或视频，transitionReady 与视频场景暂不开放设置。原版标题 load 入口改为槽位选择。UI 未经 Xcode 编译/真机验证，非原版菜单复刻，不含逐角色音量等全部 Android 选项。
- `MediaSession` 将用户总音量/分类音量作为独立乘数，保留脚本原始增益、历史角色音量和原 BGM 淡出；重新打开 Runtime 重新应用文字速度/自动等待。设置不修改游戏存档和资源。未在 AVAudioEngine/AVPlayer 测试。
- `WindowWave.h` 审核范围与 Android `validateWaveSource` 一致的主要上下文：子图层 6（blend19）、20（blend11/红色且父为完整无边窗口）、35（blend0/color0 且父为完整无边窗口），独立自身窗口 43/44（blend0、无子图层）。依赖现有直通 RGBA 波形网格和父子遮罩合成，复用 `_effect`/`_group`/`_destination`，不新增永久 1080p 纹理。仍明确拒绝未审核窗口组合、嵌套窗口、带裁剪的水波及混合 Noise/AlphaRule。CPU 上下文和几何测试通过；未验证实际 GPU 像素。
- `WarmImages` 可展开总数不超过 8 的非负小范围 preload hint；候选总数仍为 8，较大范围跳过。仅后台预读，不改变可见纹理未命中时的同步解码及原有确认条件。性能未实测。
- GitHub Actions 加入新测试、iPhone SDK/Metal 工具路径日志、Xcode result bundle 与完整构建日志。仍需真正的 macOS runner。首次构建请选择默认解释器（`experimental_jit=false`）；成功后自行签名 IPA。新编译 12 项 Debug CTest（含断言）与 5 项 Python 测试通过；复跑 1 项源码哈希一致的旧 Runtime 集成测试通过。参见 `v0.13-validation.txt`。不包含 IPA，也不声称 iOS 18 上能完整运行。资源 schema 2/3 不变，无 Steam 登录下载，无音频转码。

## v0.12：鉴赏、章节书库及茶会

- 新增 `ExtraPanel` UIKit 界面，标题的鉴赏入口转为 Archive / Gallery / Music Room 选择。直接消费 Runtime 的 `archive`、`gallery`、`musicRoom` DTO，并使用 generation ID 发送原有命令；不直接改写解锁、已读或共通存档。CG 组使用滚动缩略图列表（原 Runtime 有 401 组），可逐张浏览已解锁的变体；音乐使用列表（56 条），按原 atlas crop 裁切曲名，提供上一首、下一首、停止、循环及返回；章节列表显示已解锁标题和预览，点击走原 Runtime 的脚本重建。不是原版像素级菜单，CG 暂无网格分页/变体直接选择，章节暂无分组标题图，音乐曲名图片解码失败时以 Track 编号回退。真实资源未验证。
- 茶会 modal 接入 `modalAction` 的 generation/revision 及 enabled 状态，提供书库、存档、标题、下一章。存档 phase 提供选择槽位及显式返回茶会按钮（保存或取消后手动返回），避免在原版 intermission 中直接使用无效的 advance 指令。暂不复刻原版渐变和按钮视觉动画。
- 图片使用已有 HFA 后台加载器，扩展安全资源名检查、原像素裁剪后再缩放；列表缓存 20 MiB 软目标，校验资源 generation、epoch、语言及 cell token；全图最长边 1920。串行缩略图队列仍可能积压，未进行滚动性能或内存实测。
- 新编译 Extra 安全边界测试及文字对照测试 2 项通过；源码一致的 v0.10 既有构建复跑 9 项通过（含原版 Runtime CG、音乐、Archive、茶会合成集成测试）；Python 5 项通过。工作流增加 Extra 测试及 configure/host 日志上传。资源 schema 2/3、iOS 18、JIT 默认关闭、免转码 Ogg、无 Steam 登录下载不变。未生成 IPA，未验证 Xcode/Metal/UIKit/AVAudioEngine 真机行为。剩余关键工作是首次 Apple SDK 构建、真实 Steam 1.1 资源导入、实际剧情推进和渲染阻塞排查。窗口组水波、完整设置/原版菜单、全局异步解码仍待完成。

## v0.11：CoreText 文字系统与有限后台预读

- `NativeText.h` 移植 Android `TextOverlay.NativeTextToken`、`RubyReading`、`Paragraph` 及 `rubyVisibleCharacters` 的主要规则。UTF-16 输入按 Unicode 码点推进，识别 `@o/@i/@r/@z/@a1/@a2/@c0…9`、斜体 tag、`<BASE|READING>`、`@p` 带符号/全角数字偏移、`@_` 固定锚点。全段测量后再按 `visibleCharacters` 绘制，保留行尾标点悬挂、尾部空格计数但不绘制、1.65 倍行距、0.45 倍注音字体与比例 reveal、`activeFrom` 淡化及可见尾部自动滚动。
- `NativeTextRenderer.mm` 使用 CoreText 字形测量与描边绘制，按 ja/zh-Hans/zh-Hant/en 尝试系统衬线字体并回退；不打包原版商业字体。段落布局缓存最多 6 项，文字纹理仍为 1920×1080、16 MiB 目标缓存。文字背景恢复近似原版 0.6 倍黑色调暗，原始边框纹样尚未移植。等待光标优先尝试原版 900×124 HFA 图集，独立 GPU sprite 每 50ms 更新，转场旧帧固定首帧；缺失或尺寸不符时显示静态简化箭头。光标不再要求重建文字纹理，但仍会触发场景重绘。历史文本使用同一解析器，颜色/斜体及括号内注音，不是垂直 Ruby 版式。
- `WarmImages.h` 与 `SceneView.mm` 新增仅供预读的独立串行工作队列，解析最近的精确 image hints、不可见且 preload 的图层；最多 8 个候选，限制已解码结果为 16 MiB（解码过程仍受原解码器预算约束），GPU 上传留在主线程，独立 NSCache 24 MiB 软目标。命中后移入现有 96 MiB 主纹理缓存；资源 generation/epoch 或提示变化时丢弃过时结果；有 loose PNG 时保留旧优先级。不展开 range hints、不阻塞画面等待预读、不改 Runtime 回调时序；未命中时保持同步解码。仍可能发生重复解码、缓存抖动及主线程上传卡顿，尚未测量性能/内存峰值。
- `ios/reference/generate_text.py` 提取并执行原 Java 解析器及 reveal 纯函数，生成 `TextReference.tsv`，12 组文本、78 个 token、540 个比例显示样本。新增 C++ 测试还覆盖固定布局、行尾、滚动、UTF-16 边界、非法 Ruby 及预读名称规则；注册 CTest 并加入 GitHub Actions。Linux 不能验证真实 CoreText 字体度量、图像方向、Metal 合成或后台线程设备行为。
- 本轮新编译的文字测试、单独编译的 HFA 测试（链接上一轮源码一致的 Runtime 库）各 1 项通过；另复跑 v0.10 9 项既有构建、Python 5 项通过。完整记录见 `v0.11-validation.txt`。最低 iOS 18、资源 schema 2/3、可选 JIT 默认关闭、无 Steam 下载均不变。未生成 IPA。窗口组水波、原版菜单、图库、音乐鉴赏、完整异步解码仍待实现。

## v0.10：WIK 图片选项、历史语音与实验回溯

- WIK `wik164` 根据 Runtime 的 14 项原生选项 DTO 显示 UIKit 图片网格（iPhone 4 列、iPad 7 列，纵向滚动），按下时使用原始彩色资源，平时使用原始单色资源。图片由 HFA 原生解码器读取，使用独立串行后台队列生成最长边 600 像素的 UI 缩略图；原始图片不落盘。使用固定资源名白名单、Runtime revision 与 SceneView generation 防止过期回调影响新选项。缺失单色图时禁用该选项并显示错误；彩色图缺失时保持单色。不是 PC 坐标布局或原版像素级复刻。其他游戏纹理仍在主线程解码。
- 历史界面按原版 `metadataKnown`、`startsGroup`、`endsGroup` 分组。完整组可以提交带 revision 的重播命令；仅对 Runtime 宣告可用的语音启用。按 `generation id` 隔离回调，按原顺序使用 HFA/Vorbis 流式解码播放，不转码、不生成额外音频文件。音量采用行音量与角色增益，声像仍为近似实现；关闭历史、停止、替换请求时释放回放节点，后台或系统音频中断时暂停。未进行实际 AVAudioEngine 测试。
- 修复 Runtime 历史语音可用性判断：同时存在 `ios-prepared.json`、`meta/ios-media.json` 和 `archives/` 的本地 iOS 资源布局也使用已有 HW 音频元数据。不冒充 Android `.steam-ready` 标记，不更改资源格式。实际文件可读性仍由播放器检查。增加完整 iOS 布局与仅有标记的反例测试。
- 历史回溯接入上游 `historyRewind`（实验）：用户确认后暂时暂停音频及 UI，工作线程独占 Runtime 句柄执行有限时的剧情重建；主线程不执行重建。Runtime 成功才替换状态，失败时保留原状态并显示诊断；成功后重置媒体会话，失败时转发仍有效的正常音频结束事件。上游有执行预算与已知限制（如未记录的分支选择、需要 GPU capture 的效果或缺少音频元数据），不是任意时刻的全量快照回退，也不能保证每一段可回溯。未在 iOS 测试 UI、线程、实际资源与长期剧情回退。
- 新编译 Runtime 集成测试及 8 个便携 iOS 测试共 9/9 通过，Python 5/5 通过；Actions 增加 WIK/History 便携测试并编译运行 Runtime 集成测试。验证记录见 `v0.10-validation.txt`。尚无 Xcode/Metal/Vorbis/iPhone 真机结果。
- 窗口组局部水波、嵌套窗口、原版字体/注音、完整菜单、普通场景异步纹理和实际 iOS 构建仍待完成；本轮未修改 Metal shader。最低 iOS 18.0、schema 3（兼容 schema 2）、JIT 可选默认关闭、无 Steam 登录/下载均不变。

## v0.9：Window、Noise85 与特定 Blend28

- `WindowGeometry.h` 复用 Android `WindowMask.Spec` 的中心矩形、signed patch、原始 alpha gradation atlas 尺寸选择及边缘映射。`WindowRenderMath.h` 共享 CPU/Metal 的子图层权重、固定点透明度、混合与 Noise85/Blend28 公式。`SceneView.mm` 新增直通 RGBA8 父图层画布、按原顺序的子图层合成、普通/反向 atlas 遮罩和有色边缘多通道；不支持嵌套组、带局部水波的父子组、窗口与 alpha-rule/noise 同时使用。部分未审核材质组合会显式拒绝。父子组只新增一张按需分配的 1920×1080 RGBA8 纹理（约 7.91 MiB），复用已有 `_effect` 和 `_destination`。全部五张固定/按需离屏缓冲约 39.55 MiB，不含其他 GPU/CPU 缓存、drawable、指令和音频内存。
- Noise85 仅在 Runtime 已审核的 A0 位图几何与材质上下文接入；先画原图 alpha 的白色遮罩，再计算全屏 n0/n2 噪声及 11 条灰阶矩形，最后按 family 85 合成。Blend28 family 120 只支持 Runtime 已审核的 C9 window `img2376.mzp`、无子图层情形；不是任意 28 号混合模式或所有上下文的泛化。边缘 RGBA8 舍入、纹理采样、画面方向、GPU 命令和实际设备表现仍待验证。
- 新增 `WindowRenderTests.cpp` 与 `WindowReference.csv`；原始 Android `WindowMask.java` 中的几何及 opacity 函数（不执行 GL）和 `NoiseSpecial.java` 通过 JDK 生成 6,425 行数值参考：72 窗口配置、768 边缘 patch、513 opacity、2,048 Blend28、3,024 Noise85；C++ 在容差内对照通过。使用 `python ios/reference/generate_window.py` 重新生成，GitHub Actions 自动执行对照。另有独立子图层权重及非法输入测试。不能替代 Apple GPU 的像素对照。
- v0.9 本地新编译 7 个便携 C++ 测试目标和 5 个 Python 测试全部通过；另在验证 `runtime/`、`tests/` 及旧测试依赖一致后复跑 v0.6 的既有 27 项测试，全部通过（非本次全量重新编译）。未验证 Xcode、Metal、真实 Vorbis 解码、真机或实际游戏资源。详见 `v0.9-validation.txt`。
- WIK 图像选项、历史语音重播/回退、原版字体排版、父子水波（包括 6/20/35 及 43/44 own-window）和异步解码尚未完成。JIT 继续为默认关闭的可选实验原型。资源 schema、最低 iOS 18、无 Steam 登录/下载不变。

## v0.8：局部水波、Noise 与历史文字

- `LocalWave.h` 移植 Android WaveMesh 的全部 46 个局部预设数学（2–48，除 9），保留原网格尺寸、末端网格延伸、旋转仿射、UV 和原生 8 位根图层 alpha。运行时仅支持审核过的独立根图层材质；20、35 需父窗口，43、44 带窗口的情形及所有父子图层仍不支持。先以 Metal 透明 RGBA8 离屏画布绘制网格，再用原图层混合模式合成。新增一张可复用 1920×1080 离屏纹理，约 7.91 MiB。使用 MTLBuffer 而非 setVertexBytes 传递大网格。
- `NoiseTimeline.h` 移植 50/100/150ms 的实际绘制翻转时钟（不补播缺失帧），源图层及几何在同一 serial 内冻结。`SceneShaders.metal` 增加普通 Noise 0 和特殊 78/82 预通道，保留原始 noise0/noise1 HFA 纹理及四种翻转方向；转场旧帧保存独立冻结状态。85 / final28、窗口组、噪声与其他效果嵌套仍不支持。不可见图层的预处理、GPU 失败后的时钟回滚、设备恢复与像素一致性仍待验证。
- UIKit 新增历史按钮，进入原 Runtime history 状态后显示可滚动文字，关闭时传递 historyRevision。暂不支持语音重播、回溯、原版分组排版及注音；使用通用 UIKit 界面。修复渲染错误消息被隐藏的问题。
- 新增 `LocalEffectTests.cpp` 和从原始 Java 实际执行生成的 `LocalEffectReference.csv`，比较全部预设 736 个偏移样本、2232 个网格顶点、57 个时钟状态。可运行 `python ios/reference/generate.py`（需 JDK）重建 fixture；GitHub Actions 执行 C++ 对照。仅验证数学与逻辑，不代表 Metal 实际输出一致。
- 资源包 schema、iOS 18、原生 Vorbis、JIT 默认关闭及无 Steam 登录/下载策略不变。四张 1920×1080 RGBA8 固定离屏缓冲合计约 31.64 MiB，不含其他纹理和缓存。未验证 iOS SDK 构建或设备运行。

## v0.7：基础剧情 UI 与粒子叠加层

- 主画面改为全屏 Metal 画布，顶部悬浮简化控制栏；状态/错误信息仅在需要时显示。控制栏提供导入、打开、开始、下一句、保存、读档、自动、快进、隐藏文字和返回标题。存档/读档槽位为 1–12；保存按钮仅在 Runtime 的 `canSave` 为 true 时启用。
- 新增 UIKit 剧情选项面板，读取 Runtime `choice` DTO 的 revision、ordinal、label、enabled；点击发送 `choiceSelect`，不接触 VM 地址或分支目标。`text161` 和 `wik164` 都可交互，但 `wik164` 暂时以文字列表显示，不是 Android 原版 14 张图的网格/悬停彩色态，也未复刻其坐标布局。
- 新增全局粒子 quad 渲染，按 Runtime priority 22576/22577 插入场景层序；从 HFA 按需读取 FallNote/FocusLine 图集，按原生 sourceRect 与已解析 TL/BL/TR/BR quad 生成 Metal 顶点。仅在资源可读且 Metal command buffer 完成后发送 `particlesReady` revision 确认；资源缺失或渲染失败时不确认，以免 Runtime 提前继续。
- 粒子坐标/UV 映射有独立 C++ 测试；没有 Apple GPU 图像对照，尚不能声称像素级等价。没有实现 History UI、Gallery/Music Room/Archive 前端、设置面板、原版 WIK 图像选项网格或所有菜单。

## v0.6：实验 JIT 与高级渲染

- JIT 是可选实验后端，并非完整 CHS 动态编译器。构建参数 `-DWOH_EXPERIMENTAL_JIT=ON`（Actions 输入 `experimental_jit`）编译 ARM64 叶函数生成器；默认关闭。即使编译开启，普通启动仍使用解释器。仅在已获系统动态代码执行许可的开发调试环境中，通过 Xcode Scheme 的 Arguments Passed On Launch 加入 `--woh-jit` 才尝试启用。运行状态显示在诊断 JSON 的 `jit` 字段。此实现只发出固定白名单的 8 个算术/位运算指令与 RET，不读取任何游戏数据作为机器码；除法、取模、调用、跳转、内存及其余操作保持原解释器。保持原指令计数、trace、异常与存档布局。
- 实验后端采用独立 RW 页面写入后切换 RX（不申请 RWX，不绕过系统权限）。内存申请或保护切换返回错误时回退；iOS 若在实际执行时强制终止进程则无法在进程内回退，故不要在未获许可的环境尝试启动参数。未添加 entitlement、系统权限修改、JIT 启用工具或签名绕过。普通签名侧载不自动赋予 JIT 权限。Apple `MAP_JIT` 授权及相关 API 有平台限制；本原型不宣称适配 Apple 特许的生产 JIT 模式。
- ARM64 指令编码已用交叉汇编比对；Linux x86_64 只能验证禁用路径，不能运行生成的 ARM64 代码。支持 ARM64 POSIX 主机的手工实验：构建 `mahoyo_jit_tests` 后，在已授权环境执行 `mahoyo_jit_tests --execute-authorized-arm64`。未进行设备执行或基准测试。单指令函数调用可能反而慢于解释器；下一步应先 profile，再考虑真正的基本块编译。
- Metal 新增全屏 Screen Raster 1/9，按原版 2 像素网格插值、z=22559/22560 的捕获边界进行 GPU 采样，保留边缘下方未变形底图；上方图层及文字继续正常绘制。不增加永久离屏缓冲。mask7 支持审核过的独立源图层与 blend 0/16、color 0/1，屏幕空间红通道逆 smoothstep 改变源 alpha。当前为单 shader 合成，和原 Android RGBA8 中间画布的舍入、裁剪或滤波可能有差异。只在 GPU 完成且画面无错误时向 Runtime 返回 `alphaRulePrepareAck`；尚无 iOS 画面对照测试。
- 局部图层水波、噪声、窗口组、混合 28、原版文字排版和多项前端菜单仍未移植。全局粒子已在 v0.7 接入，但未在 iOS 真机验证。没有宣称完整可玩或无缝音频实测。

## 当前状态

- v0.9 验证记录见 `v0.9-validation.txt`。
- v0.8 验证记录见 `v0.8-validation.txt`，包括新编译 6 项 C++ 测试、5 项桌面 Python 测试及旧构建复跑 27 项测试。
- v0.5 用 `MTKView` + Metal 取代 CoreGraphics 图层合成；`PackedAssets` 解码后的 RGBA 数据直接上传 GPU。按 1920×1080 原始逻辑分辨率绘制，最终等比显示。纹理缓存目标 96 MiB，文字缓存目标 16 MiB，v0.5 时三个 RGBA8 离屏缓冲合计约 23.7 MiB（不含 drawable、解码器、临时数据等）；NSCache 限制非硬上限。最多一个 command buffer 在途，收到新状态后合并重绘。
- `SceneShaders.metal` 移植原版 0–25 根图层混合公式、0–82 色彩模式及原始调色 LUT、亮度/对比度、双线性取样、红通道遮罩转场；`MetalGeometry.h` 复用原版矩阵 0/1 几何。特殊混合需要 GPU 复制目标纹理，转场按 runtime epoch + id 缓存旧帧，GPU 完成后才报告渲染结果。着色器构建时预编译成 `SceneShaders.metallib`。Linux 只验证共享数学和坐标公式，未验证 Metal 着色器编译、图像方向、色彩准确性、实际 GPU 性能或画面一致性。v0.5 时不支持窗口组、水波、噪声、图层 alpha rule、混合 28、全局粒子、视频帧转场、原版字体和精确文本排版；遇到未实现效果会报告诊断并可能阻塞剧情。系统文字仍以 UIKit 生成纹理，不是完整 GPU 字体渲染。
- v0.4 将音频改为 libogg 1.3.6 + libvorbis 1.3.7 的可寻址 HFA 子流、AVAudioEngine/AVAudioPlayerNode 队列播放。解码按采样帧计算循环点，不再通过画面刷新检查播放秒数；PCM 输出由四个 8192 帧缓冲调度，每个立体声通道组的缓冲数据约 256 KiB（不含解码器等开销）。主线程执行填充，尚未验证复杂渲染时是否会断音，后续可能需独立串行解码队列。BGM 淡出、语音、音效、多通道、结束事件与视频 AVPlayer 仍保留。声像近似、系统音频中断及路由切换后的恢复未验证。无缝播放是设计目标，不是已验证的设备表现。
- 构建时从 Xiph 下载两份带 SHA-256 校验的源代码归档并静态链接（也可用 CMake 的 `FETCHCONTENT_SOURCE_DIR_WOH_OGG` 和 `FETCHCONTENT_SOURCE_DIR_WOH_VORBIS` 指定已验证的本地源码目录）。运行时不下载任何文件。许可证随 App 资源打包。当前环境 DNS 不可用，未获取库源码或编译 `VorbisStream`，也未执行 `ios/codec-tests`；GitHub Actions 会先用合成 Ogg 测试实际解码、循环及 PCM 一致性，再构建 iOS。
- 已提供基础选项、存档/读档、WIK 图片网格、历史文本及实验性语音/回溯，但未实现完整原版菜单、Gallery、Music Room、Archive 和原版 PC 坐标布局。WIK 缩略图以外的场景图像解码及 PCM 填充仍可能竞争主线程；没有性能或功耗实测。
- 桌面工具已做 Python 语法与合成描述符验证；没有 iced-x86 JAR 和正版资源，Java 集成及完整准备流程尚未运行验证。
- iOS 工程、Xcode 配置与打包 workflow 已编写，但没有在 Xcode 编译，不能保证一次构建成功。没有生成实际 IPA。截至 v0.10，UIKit/Metal Objective-C++ 代码仍未通过 Apple SDK 编译验证。

## v0.7 本轮验证记录

- `ParticleGeometryTests.cpp`：使用 clang++ 编译并通过（sourceRect 边界、TL/BL/TR/BR 顶点与 UV、非法输入拒绝）。
- `ios/desktop` Python 测试：5/5 通过；`prepare.py`、`media.py` 语法检查通过；Info.plist 解析及 iOS 18.0 / 0.7.0 版本字段检查通过。
- 复核现有 Runtime CTest：26 项通过；`mahoyo_runtime_api_tests` 可执行文件未生成，本机定向构建超时，因此该项未运行。此记录不是全量 27/27。
- 没有 Xcode / Metal 编译工具链，未编译 iOS target、Metal shader、libvorbis iOS target，也未生成 IPA 或进行真机测试。

## 本地测试

```sh
cmake -S . -B build/host -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_COMPILER=clang++
cmake --build build/host
ctest --test-dir build/host --output-on-failure
cd ios/desktop && python -m unittest -v test_prepare test_media
```

合成 Ogg 测试（首次构建需要网络下载库源码）：

```sh
cmake -S ios/codec-tests -B build/codec -DCMAKE_BUILD_TYPE=Release
cmake --build build/codec
ctest --test-dir build/codec --output-on-failure
```

源代码许可证见根目录 LICENSE 和 THIRD_PARTY_NOTICES.md。游戏内容不随源码分发。

## v0.14.2
原始目录导入接受同目录中的 `WoH.exe` 或 `WoH.steam.exe`。不强制匹配 EXE/HFA SHA-256；使用 PE/HFA 结构、脚本签名、表记录范围及资源解码结果判断兼容性。不同游戏版本仍可能因内部数据布局变化而无法导入。

## v0.14.4
移除 EXE、HFA 和脚本内容的强制 SHA-256 匹配及固定 HFA 文件大小限制。改用 PE 头/节区边界、引擎元数据结构、HFA 索引与成员范围、CHS 签名、图片/音频描述符及生成表记录检查。保留 HFA 文件名清单和资源数量约束。不同发行版的内部地址或脚本格式若发生变化，仍可能无法导入；失败应由结构解析明确报告，而不是由哈希阻止。已在合成 HFA 与用户提供的 WoH.steam.exe 上运行可移植测试；完整 iOS 安装尚未验证。

## v0.15.0 UI 与画布更新

正常游戏和标题不显示开发工具栏。两指轻点呼出系统菜单；游戏内系统/存读档/设置面板使用 1920×1080 自绘游戏空间。原版标题继续使用原始 HFA 美术；历史文字交互仍由 TextKit 实现。全屏视图及触摸共用居中计算。支持导入用户自己的 TTF/OTF/TTC 并按游戏语言持久化；文字改用独立描边与填充，Metal 直接采样预乘文字图层，并尝试读取原版 txtwindow00.mzp 上下边饰。未对原始目录导入及存档结构作修改。见根目录 IOS-START-HERE.md 与 ios/v0.15-validation.txt。系统菜单尚非原版像素级复刻，未经 Xcode/真机验证。

### v0.17 — PC system menu assets
The in-play menu now loads original localized PC sprites and uses recovered source rows and right-panel anchor constants. Two-finger tap opens the PC-style menu; two-finger hold opens launcher tools. Save/config/history load original backgrounds where available, retaining provisional controls. No HFA/EXE is distributed. See IOS-START-HERE.md and v0.17-validation.txt. Actual iOS rendering/build not verified.

### v0.18 — Original art candidates and save previews
Settings, save/load and history try more original HFA art with conservative size/shape fallbacks; these checks do not establish exact atlas slicing. The existing twelve `.whs` slots have two six-slot pages, timestamps, and optional 320x180 JPEG sidecars generated from the composed Metal frame after a successful save. Music title artwork gets its own full row. Menu fades are port-specific. No save schema or bundle identifier change. Exact PC layouts/animations and iOS compilation remain unverified. See IOS-START-HERE.md and v0.18-validation.txt.

### v0.19 — Atlas slices verified against the actual HFA
The port now uses the confirmed menu highlight, slider states, three implemented config tabs, original save strip/title/page graphics (4 pages × 3 existing slots), per-history-group original frame, two voice icon states, original Extra menu artwork, and 21-page CG grid indexed by the native ID space. Music controls use original slices. Screen coordinates except recovered anchors remain port choices; history, music and archive are not complete PC UI replicas. Host verification: 65 actual decoded HFA images, 418 nonempty in-bounds crops in four locales, 9 rebuilt portable tests and 7 Python tests. See `IOS-START-HERE.md` and `v0.19-validation.txt`. Optional `RealUIAtlasTests.cpp` requires a local HFA directory, not included. Xcode/iOS and actual UI behavior are unverified. No original art, EXE, fonts or HFA distributed.

### v0.20 — PC menu timing and atlas states
Static verification against the supplied PC EXE confirms entry call-site values (300 ms, easing ID 3, 100 ms delay, 125 ms button duration, +15 ms stagger) and two anchor differences. Implemented as separate presentation tracks; exact track mapping, opacity, reverse/exit and 180 ms page transition remain port approximations. Four sprite states decoded and cached, missing bookmark is displayed disabled, title row corrected. Input locked during finite animations, with Reduce Motion respected. Existing save format and installed assets unchanged. 10 rebuilt C++ tests, 7 Python tests, 65 actual decoded HFA images / 454 nonempty crops passed on Linux; no iOS build or device validation. See `v0.20-validation.txt`.

### v0.21 — unified frontend and independent bookmark
Five verified configuration tabs, instant text and optional history swipe. Independent atomic bookmark checkpoint (`savedata/bookmark.whs`), not the original PC bookmark format; normal slots remain 1–12. Custom-drawn music, archive, teatime, text choice and history surfaces replace temporary native tables and buttons. TextKit remains for history glyph layout and UIScrollView for scrolling. Placement, remaining PC settings and menu animations are not pixel-exact. Host Runtime/10 frontend tests, 7 Python tests and 70 actual HFA images/496 crops passed. Xcode/device untested. See v0.21-validation.txt.
