# Mahoyo iOS v0.13 开发预览

使用说明、依赖和现阶段限制见 [ios/README.md](ios/README.md)。

- GitHub Actions：将 ZIP 全部解压到新仓库根目录，包含隐藏的 `.github` 文件夹。手动启动 **iOS runtime preview**，首次保持 `experimental_jit=false`；如构建成功，在 artifact `ios-build-preview` 下载 `MahoyoIOS-preview-unsigned.ipa` 后签名安装。失败请下载 `toolchain.log`、`configure.log`、`build.log`、`ios-build.xcresult`（如存在）。
- 不包含商业游戏数据，不需要 Steam 下载或登录模块。
- v0.7 最低 iOS 18.0，保留 HFA 流式 Ogg 解码和免转码资源包；Metal 增加全局粒子图层渲染及资源就绪确认，新增基础剧情选项面板、12 槽存档/读档、自动、快进、隐藏文字和返回标题控件。选项界面目前是通用 UIKit 列表，WIK 图像网格尚未按原版复刻。
- v0.6 的可选 ARM64 算术 JIT 原型继续保留并默认关闭。JIT 仅供已授权开发调试环境实验，未验证 iOS 运行或性能，普通启动继续使用解释器。
- v0.8 增加独立根图层局部水波离屏渲染、Noise 0/78/82、滚动历史文字。窗口组、子图层、Noise85、历史语音及回退未完成。
- 新编译 6 项 C++ 测试与 5 项 Python 测试通过；另复用源码一致的 v0.6 构建复跑 27 项既有测试通过。未运行 Xcode、Metal shader 编译、完整 Vorbis 解码测试或真机测试。详见 `ios/v0.8-validation.txt`。

- v0.9 新增独立根窗口父子图层合成、软边与有色边缘、Noise85、限定 Blend28 family 85/120。嵌套组、窗口与局部水波组合尚不支持。新编译 7 项 C++ / 5 项 Python 通过，复跑旧构建 27 项通过，新增 6425 个 Java 对照记录。详见 `ios/v0.9-validation.txt`。未进行 Apple SDK 编译或真机测试；没有生成 IPA。

- v0.10 新增 WIK 14 项图片网格及后台缩略图解码、历史按组重播原始 HFA/Ogg 语音、停止回放与实验性剧情回溯，修复 iOS HFA 音频元数据识别。既有 schema 2/3 资源格式不变，不需要重新生成音频资源。历史回溯并不保证每个位置成功，建议先保存。
- 本轮新编译 Runtime 集成测试与 8 项便携 iOS 测试，共 9/9 通过；Python 5/5 通过。参见 `ios/v0.10-validation.txt`。WIK、历史播放器、回溯工作线程等 Objective-C++ 代码仍未经 Apple SDK 编译或真机验证。窗口组水波、原版注音和完整菜单未移植完成。

- v0.11 新增基于原 Android 文字解析规则的 CoreText 文字绘制、Ruby 注音和比例逐字显示、斜体/颜色/描边、行尾悬挂及固定段落排版缓存。等待点击光标尝试读取原始 HFA 的 `linebreak_a.cbg`，作为独立 Metal sprite 以 20fps 动画；资源不符时使用静态简化箭头。历史注音以括号显示。系统衬线字体替代 PC 原字体，原版边框装饰、字形像素一致性和完整文字窗口模式未实现。
- 新增有界后台 HFA 预读：最多 8 个当前候选，单个串行任务，单张完成后的 RGBA 数据上限 16 MiB，独立 NSCache 目标 24 MiB；仅处理独立 image hint 及不可见 preload 图层，不展开 range。缓存未命中仍走同步解码，尚未做到全部场景异步加载。旧资源包、JIT 和最低 iOS 18 不变。
- v0.11 新编译原版文字对照测试 1 项及单独编译 HFA 读取测试 1 项通过；复跑源码一致的 v0.10 既有构建 9 项通过，Python 5 项通过。详见 `ios/v0.11-validation.txt`。尚未进行 Xcode/Metal/CoreText/AVAudioEngine 真机验证；无 IPA。

- v0.12 新增鉴赏入口、Gallery CG 浏览、Music Room 音乐鉴赏、Archive 章节书库，以及茶会的下一章、存档、返回流程。使用原 Runtime 解锁规则，不提供全解锁。界面为基础 UIKit 实现而非原版菜单复刻。资源包格式不变。新编译 2 项 C++ 测试、复跑 9 项源码一致的既有测试、5 项 Python 测试均通过。仍无 Xcode 或真机测试、无 IPA；首次 macOS 构建是当前最重要的验证关卡。见 `ios/v0.12-validation.txt`。

- v0.13 新增本地设置、分类音量、文字速度/自动等待、限定的窗口水波（子图层 6/20/35、自身窗口 43/44）和小范围后台预读。12 项新编译 C++ Debug 测试、5 项 Python 测试、1 项源码一致的旧 Runtime 集成测试通过。未验证 Xcode、GPU、音频、JIT 或设备。仍不支持嵌套窗口及任意特效组合；设置不是原版全功能复刻。**下一关为实际 macOS 构建，而不是继续盲目增加版本号。** 资源 schema 2/3 和最低 iOS 18 保持不变。详见 `ios/v0.13-validation.txt`。
