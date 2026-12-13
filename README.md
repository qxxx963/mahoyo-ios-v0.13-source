# 魔法使いの夜 — Unofficial iOS Port

**v0.33 · Build 458** | iOS / iPadOS 18+ | ARM64 | Metal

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

## 最新版本：v0.33 Build 458（局部文字合成与背景重复准入）

- Build 457 真机日志：动态37.8 FPS，文字渐显36.8 FPS，2169次提交无错误；普通动画 GPU 14.39ms，文字渐显整帧23.96ms，完整背景619/1888命中。保留双帧调度和灰度转换。
- 1080p、非转场的半透明重叠字形组使用整数像素包围矩形（带透明过滤保护边缘），在局部纹理中保持原设计像素坐标和 UV，再以原位置合成。缓存键保留原始几何与裁剪区域；分配失败、低分辨率、转场和大区域保留原全屏路径。原混合 Shader 不变，GPU 像素舍入仍需真机对照。`woh.disableCroppedTextGroups` 可关闭，GPU 错误后关闭该路径。16 MiB NSCache 成本目标不变，项数2→8（软限制）。
- 背景缓存增加8项轻量精确快照候选，允许非连续重复的完整背景进入原有32 MiB缓存，不为每个变化帧分配新纹理。`woh.disableRecurrentBackgroundAdmission` 可关闭。保留原缓存排除条件和内存保护。
- 新增 `Scene composition 458`、`cropped text group frame GPU` 统计；节省像素为中间纹理逻辑分配面积差，不等同实际显存或GPU耗时。尚未重构全部文字与背景独立合成、图片异步冷加载、特殊混合13或三帧并行。

### 保留 Build 457（安全帧调度与精确画面复用）

- Build 456 长测：2493帧、GPU平均17.58ms、动态34.2 FPS、文字渐显33.2 FPS；完整背景命中785/2164，硬件特殊混合1345/1353。累计数据包含不同剧情，不能直接推导稳定60 FPS。
- 在原双帧批次和同一 Metal 命令队列上，允许未命中背景缓存的普通根层揭示/动画帧重叠；要求同一运行时、语言和动态阶段、无输入握手、无窗口/子层、无粒子/波动/噪声/遮罩、无分辨率调整、无前端与历史捕获，且内存余量至少512 MiB。保留两个提交上限、独立当前目标、在途 glyph 写入保护及 GPU 错误回退。已有缓存转场路径不变。
- 精确完成画面复用扩展到相同视觉状态的 frame/input 空闲切换及同阶段的揭示/动画；完整背景键、文字内容、窗口透明度和 cursor signature 必须一致，仍正常 present 和 onFrame，转场/动态效果/自动快进不走新增路径。
- 新增 `Frame scheduling 457`、`uncached overlap frame GPU`、`stable phase reuse frame GPU` 诊断。运行时 `woh.disableUncachedFrameOverlap`、`woh.disableStablePhaseReuse` 可分别关闭新增路径。没有改动 Metal Shader、灰度材质或渲染分辨率。尚未实现完全独立文字合成、后台材质转换或异步冷加载，需实际 Xcode/真机验证。

### 保留 Build 456（灰度材质缓存准入修复）

- Build 455 真机日志：525次灰度手动绘制、525次首次观察、523次候选淘汰、0次转换；动态30.9 FPS，GPU平均29.32ms，灰度手动整帧42.55ms。旧候选保留源纹理并计入64 MiB预算，存在候选循环淘汰。
- 候选改为128项轻量身份/参数记录，不强持有源图或调色板。弱对象身份表使用递增编号防止地址复用导致错误命中。转换缓存仍为96 MiB、8项，计入转换纹理实际 Metal 分配大小与逻辑大小的较大值；源纹理由原图片缓存管理。
- 灰度材质在有空余容量、输出不超过32 MiB且满足内存余量时首次即可转换；其余仍需重复观察。每命令缓冲最多一次转换，淘汰/分配失败后90个命令缓冲的冷却记录（最多128项）。低于512 MiB可用内存清理，新分配须保留该余量。首次使用不驱逐旧转换纹理。GPU在途资源与分配瞬时峰值仍可能超出缓存预算。
- 新增 gray hits、eager stores、cooldown entries、largest gray source 等诊断；`woh.disableEagerGrayMaterial` 可关闭首次转换，保留轻量候选。原 RG8 灰度与混合 Shader 不变，仍有手动路径及兼容云构建选项。
- 保留1080P设置、原视觉效果和功能；本版未实施后台预转换、独立文字合成或冷加载重构。主机政策验证不能替代 Xcode/Metal 编译及真机像素和性能验证。

### 保留 Build 455（混合版本源码检查）

- GitHub Actions 在 CMake 配置前核对版本及关键源码 SHA-256；旧文件混入时列出不匹配的路径。
- 请将 ZIP 内 `mahoyo-ios/` 的内容（含隐藏的 `.github/`）作为仓库根目录完整替换，不要只上传工作流或脚本。若主动修改源码，应自行审查并更新发布清单。
- 本版未更改 Build 454 的渲染算法；实际 Xcode / IPA 构建及真机性能待验证。

### 保留的 Build 454 打包修复

- Build 453 云构建日志已确认 Xcode `BUILD SUCCEEDED`，Metal `primary` 着色器成功；IPA 打包因 Bundle 版本校验失败而中止。旧日志未显示实际 Bundle 版本，无法确定版本差异的确切来源。
- 显式设置 CMake Bundle 版本与 Xcode 版本属性；本地和云构建均选择 Release-iphoneos 的明确产物路径。打包前打印源 plist 和实际产物版本，检查二进制中的 `Renderer source: 455 / Gray material:` 编译标记；仅在源码版本和二进制标记均匹配时才允许修正未签名 Bundle 的版本元数据，并重新严格校验。若标记不匹配则拒绝打包。
- 保留 Build 453 的全部渲染、灰度材质、缓存与兼容路径。除了诊断版本字符串，运行逻辑及 Metal shader 无改动。Build 455 尚需实际 Xcode 打包验证。

### 保留 Build 453（灰度材质与缓存准入优化）

- 最近一次诊断的 bundle 标识仍是451，但包含452的材质统计：805次特殊混合中313次模式21硬件采样，剩余492次模式19/22均为 color mode 2；材质缓存写入/命中均为0。不能仅凭日志确认零命中的具体原因。
- Color Mode 2 使用原整数灰度和亮度/对比度公式，保留逐 texel 去预乘、量化、插值的顺序。模式19/22新增灰度专用手动采样和 RG8（灰度/独立 alpha）预转换硬件采样管线，不改混合公式。若无新管线或缓存未命中，仍可使用原路径。
- 材质缓存上限96 MiB（最多8项，计入源纹理、转换纹理和调色板），候选64 MiB/12项，低于512 MiB可用内存时清理；每个命令缓冲最多转换一次。RG8输出每像素2字节，RGBA8源仍计4字节。灰度键忽略无效的 RGB 参数，保留原纹理身份、亮度、对比度及预乘标记。预算为逻辑估算，在途命令可能短暂超限。首次转换仍有 compute/pass 切换成本。
- 新诊断 `Renderer source: 453`、`Gray material` 记录实际管线、绘制、转换次数和准入拒绝原因；`gray linear/manual/conversion frame GPU` 是含相应操作的整帧统计，可能重叠，不是独立 GPU pass 计时。
- Info.plist、Xcode工程版本及本地/云构建打包版本检查同步为453。`legacy_materials` 保留原有Build451材质兼容路径；`woh.disableGrayTileMaterial` 可单独关闭灰度专用路径（其他材质优化及新预算仍保留）。
- 不降低分辨率，不修改剧情、存档、图录或音乐。未完成独立文字合成、完全异步冷加载或逐pass计时。主机数学验证不能替代实际Metal编译、像素对照和真机帧率测试。

### 保留 Build 452（材质转换与硬件混合）

- Build 451 真机诊断：569 次特殊混合均走手动采样，模式21占359次；完整背景缓存命中帧 GPU 5.27ms，含手动片上混合帧 GPU 36.49ms（整帧而非单个 shader 耗时）。
- 颜色模式1的 RGB 是恒定值，新专用着色器保留整数设色、亮度、对比度公式，只对 Alpha 使用硬件插值。
- 其他字节颜色转换在重复使用时由 GPU compute 转换为同尺寸 straight RGBA8，再执行硬件采样。缓存键包含源纹理和调色板身份、颜色模式、RGB、亮度、对比度和预乘标记，不含最终绘制的坐标、裁剪、整体透明度或 tint。仅普通根层19/21/22使用；窗口、遮罩、波动、噪声及无其他转换的预乘纹理仍保留旧路径。
- 材质缓存最多4项，按源纹理、输出纹理和调色板逻辑成本合计32 MiB限制；候选键最多8项/16 MiB。重复候选才转换，每个命令缓冲区最多一次。低内存、资源重载、内存警告和 GPU 错误清理。首次转换会额外结束并恢复 render pass，可能增加耗时；在途命令可能短暂超过缓存逻辑预算。
- 模式21在不透明普通场景的手动及硬件采样路径均可使用固定功能乘法混合 D*(1-a+a*S)，保留旧路径。硬件插值、混合舍入可能有细微差异，需要真机像素对比。
- `Tile material optimization` 记录可用管线、恒定色和乘法绘制、缓存命中/写入/淘汰及手动输入原因；不是独立 shader 计时。
- 云构建 `legacy_materials` 默认 false；打开后保留 Build 451 专用采样。本地 `WOH_DISABLE_MATERIAL_SHADER=ON` 等效；运行时 `woh.disableTileMaterialOptimization` 可回退。新 shader 构建失败优先尝试 Build 451 路径。
- 参考用户提供的 MetalPetal `BlendingShaders.metal`、`MTITexturePool.mm`，Impeller `framebuffer_blend.frag`，Rive `advanced_blend.glsl` 的透明度、纹理生命周期与片上混合设计；以原有 Mahoyo 公式为基准独立实现，不并入第三方代码或引擎。不直接采用先过滤后去预乘的不同透明边缘语义。
- 原画质设置、功能和存档保留。本版未完成完全异步冷加载、文字独立渲染重构或逐 pass GPU 计时，需 Xcode/Metal 云构建及真机性能、画面验证。

### 保留 Build 451（特殊混合着色器专项优化）

- Build 450 早期诊断：动态 25.6 FPS，GPU 34.43ms，含片上混合帧 41.00ms；分层前缀命中 239 次、窗口命中 51 次。整体 GPU 仍是主要瓶颈。
- Mode 19/21/22 各有手动与硬件双线性专用 PSO。未预乘且无颜色模式、亮度或对比度转换的普通根层使用硬件双线性采样，按旧算法的整数 texel 范围夹紧 UV。其他材质保持先逐 texel 转换再手动插值。混合公式保持不变；硬件插值舍入可能存在细微差异。
- 专用着色器共享源覆盖率与目标 alpha 计算，透明覆盖直接返回原目标；不透明目标避免除法。PSO 创建失败回退到 Build 450 通用片上着色器；旧纹理复制路径继续保留。Metal 可选着色器编译失败优先尝试通用片上版本。
- 静止 frame wait 中，只有背景、文字、光标、运行时及透明度等视觉状态一致且无特殊效果、转场、电影、粒子、弹窗或待确认输入时，复用已完成场景；仍进行最终显示和 VM 确认，不跳过剧情推进。
- `Specialized tile shaders` 记录可用 PSO 和实际硬件/手动/通用绘制数，新增三类整帧 GPU 计时与 `Exact frame-wait reuse`。计时可重叠，非独立 shader 测量。
- 云构建 `legacy_shaders` 默认 false，打开则使用 Build 450 通用混合着色器；本地 `WOH_DISABLE_SPECIALIZED_TILE_SHADER=ON` 等效。现有 `legacy_blends`、`legacy_cache`、粒子和 JIT 选项保留。原分辨率、动画、粒子、游戏逻辑不变。未进行真机 Metal 编译、像素和性能验证。

### 保留 Build 450（分层背景与窗口预合成缓存）

- Build 449 早期日志：动态 22.8 FPS，GPU 37.37ms，整背景命中 80/701；命中帧 GPU 7.77ms。片上混合执行 848 次，旧 19/21/22 为零，仍需减少重复合成。
- 在整背景缓存未命中时，按原始根图层顺序及完整窗口子组寻找相同前缀，连续两个候选一致后才允许写入；从不可变 RGBA8 纹理精确恢复底层，再按原顺序绘制剩余图层。组内任何字段变化都会使对应前缀失效，仅忽略预读标记。交错粒子、全局波动、未审核材质等仍由原有路径处理。
- 独立缓存静态窗口预合成纹理：只忽略最终合成时才使用的根层透明度及预读标记，保留子层透明度、位置、遮罩、材质等字段，动态波动/噪声/规则材质不缓存。最终混合公式不改。
- 两个新缓存分别最多 2 张 / 16 MiB，整背景原有 32 MiB 预算不变；低内存不新建，内存警告、资源重载及 GPU 错误清空。缓存键包含运行时、语言、渲染尺寸；底层缓存还包含采样和混合开关。
- `Layered background`、`prefix cache frame GPU`、`window cache frame GPU` 分别统计实际命中、写入、跳过根层、淘汰及命中整帧 GPU 时间。计时组可重叠，不是独立 pass 耗时。
- 云构建 `legacy_cache` 默认 false；本地 `WOH_DISABLE_LAYERED_CACHE=ON` 或运行时 `woh.disableLayeredBackground` 可关闭新增缓存。原版 1080p、动画、粒子、混合公式和游戏逻辑不变；暂不扩大在途帧或更改特殊混合着色器。须真机验证像素一致性、命中率与性能。

### 保留 Build 449（19/21/22 片上混合优化）

- 针对 Build 447 诊断中 19/21/22 共 875 次旧路径绘制，新增 Metal framebuffer fetch：在场景 Render Pass 内直接读取目标像素，保留原始手动双线性采样、色彩、透明度和混合公式，避免对应的目标纹理复制和 pass 重启。
- 仅 Apple4 及以上 GPU、可创建相应管线且为普通根图层时启用；窗口、遮罩、波动、噪声等复杂材质保持旧路径。GPU 错误时禁用新管线并清空背景缓存。保留 Build 448 的固定功能混合。
- 新诊断 `Tile scene blends`（状态、各模式次数、剩余旧路径次数、估算省略的逻辑复制像素）；`tile blend frame GPU` 与 `legacy 19/21/22 frame GPU` 为包含相应绘制的整帧 GPU 统计，两组可重叠，不是独立混合耗时。
- GitHub Actions 新增 `legacy_blends`（默认 false），本地 `WOH_DISABLE_TILE_BLEND=ON`，或运行时 NSUserDefaults `woh.disableTileSceneBlend` 可回退。可选 Metal 着色器构建失败时自动尝试不含该着色器的版本，保留日志。
- 不改分辨率、粒子、动画、存档和全解锁；静态/动态图层分离缓存未在本版实现。CPU 数学测试不能代替 Metal 编译和真机像素及帧率对照，实际性能待验证。

### 保留 Build 448 特殊混合与静态帧优化

- 针对 Build 447 真机日志（缓存命中 GPU 13.41ms，其他帧 43.50ms）：在不透明场景目标上，混合模式 1/2/7/9/10 使用 Metal 固定功能混合，避免结束场景 pass 并复制目标纹理。仅普通根图层启用；窗口、遮罩、波动、噪声以及其他混合模式继续使用旧路径。可用 `woh.disableFixedSceneBlend` 回退。GPU 硬件过滤及混合的舍入可能有细微差异，需真机对照。
- 背景缓存键排除实际不会绘制的简单透明图层，保留窗口组完整状态；增加缓存键变化字段统计。不改缓存大小或资源预算。
- 完成的静止阅读画面在背景、文字和光标签名一致时复用离屏结果，仍执行最终显示与运行时确认；`woh.disableQuietSceneReuse` 可关闭。
- 新诊断 `Fixed scene blends`、`Quiet scene reuse`、`Background key changes` 用于确认实际命中与剩余特殊混合模式。保留音频引擎预启动和现有云构建。未进行 Xcode/Metal 实际编译或真机性能验证。

### 保留 Build 447 合并渲染优化

- 静态图层纹理缓存扩大至最多 4 张 / 32 MiB（逻辑 RGBA 成本），包含尺寸、语言、运行时及完整视觉图层字段，忽略仅用于预读的 `preload` 标记；重复背景或 transitionReady 时才写入，内存警告、资源重载和 GPU 错误清空。保留波动、噪声、遮罩等不安全场景的原路径。
- 缓存命中时在同一场景 pass 精确读取背景纹理，随后按原顺序绘制文字、粒子及旧画面过渡；可回退独立 blit 和旧过渡 pass。透明文字组只限制最终合成的 scissor，保留完整 1080p 中间纹理、UV 和采样。小图层特殊混合只复制带保护边界的目标区域，复杂全屏效果仍全幅复制。
- 利用已有两个独立 current 目标，允许首次已写入缓存的合规帧及带文字的安全静态动画参与双帧提交。仍使用同一有序命令队列，最多两帧，所有资源确认、输入、分辨率切换和复杂效果限制继续保留。
- 在既有 transitionReady 握手阶段优先后台预热已知可见图层、旧画面和遮罩；仅等待正在准备的相关资源，最多 120 ms 的非阻塞准备窗口，超时/内存不足/失败仍使用同步兜底。并非全场景完全异步；可能把部分首帧等待移至过渡前。
- 增加缓存/非缓存整帧 GPU 耗时、静态帧 GPU 耗时、同步冷加载计时、背景缓存和区域复制统计、合并过渡/文字组计数及预热等待次数。GPU 数据为整条命令缓冲区时间，不是独立 pass 的 GPU 耗时。
- 保留 Build 446 音频引擎预启动及粒子优化；不改原版分辨率、动画、音乐、存档和解锁功能。需通过完整 Xcode / Metal 云构建与真机画面对比验证。

调试 A/B 开关（NSUserDefaults，默认均为关闭）：`woh.disableInlineBackground`、`woh.disableMergedTransition`、`woh.disableTextGroupScissor`、`woh.disableRegionBlendCopy`、`woh.disableTransitionWarmGate`；原 `woh.disableStaticBackground`、`woh.disableFramePipeline` 仍可关闭对应路径。

### 保留 Build 446 资源、粒子背景及音频预热

- 图片预热支持预算内的 loose PNG（ImageIO 后台解码及 Metal 上传），保留 HFA 后台预热；把明确粒子资源与过渡遮罩加入候选。未完成预热的可见资源仍使用原同步路径，不是完全异步加载。
- 只在粒子全部位于根图层之后且没有待确认资源时缓存纯图层画面，每帧仍按原顺序绘制粒子和文字。交错粒子、波动、噪声和未审核材质仍走原路径。
- 将上述安全粒子场景纳入现有符合条件的双帧提交检查，不扩大在途帧数，不解除资源确认、前端、输入、分辨率切换、缓存命中等保护。
- 资源打开时预启动 AVAudioEngine；不播放静音音轨、不改变音轨调度，失败时由旧播放路径重试。启动开销可能转移到加载页，音轨挂载开销尚未消除。
- 新增粒子背景命中和音频引擎预热诊断；未验证 iPhone 实际收益。
- 完整 Xcode / Metal 构建仍需 GitHub Actions 验证。保留 Build 445 编译修复、原有游戏功能、构建脚本和分辨率设置。

### 保留 Build 445 Objective-C++ 编译修复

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
