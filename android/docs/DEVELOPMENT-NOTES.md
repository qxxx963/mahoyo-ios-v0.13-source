# Historical engineering notes (reference only)

These are consolidated original notes, not separate source versions. Old validation logs have been removed; historical links/path references below are retained as provenance and may not resolve. The current build and status are in ../V033-STAGE28.md.


---

## Original file: `IOS-START-HERE.md`

# Mahoyo iOS v0.32 · knife UI 集中重构

最新变更及验证范围见 [v0.32 发布说明](ios/V032-RELEASE.md)。继续使用原有 Steam 游戏目录及存档；无需重新导入。

- 直接使用 knife 的 Switch 逆向对象表（commit af4559300e35cb2502f87cc9e918edec7d2d151b），把 640×448 坐标换算为 1920×1080；20 个书籍位置、图集步长、遮挡顺序、相邻书籍点击范围、18 个空缺阴影和末端阴影按该实现移植。真实 PC HFA 用于核对尺寸及切片，尚未独立恢复 PC EXE 中的原始坐标。
- 修正书库窗口：四行文字列表、单个选中场景预览、上下层窗口位置不同、逐行滚动、拖动滑块、剧情重播返回恢复选中章节。保留 Steam 的章节目录和解锁条件。书架未解锁的书不绘制。
- 原版书籍发光合成、书库淡入淡出时序、双语章节文字以及其他菜单状态机尚未完整移植；标题和返回按钮保留 PC 版现有位置。iOS 编译和设备交互未验证。
- knife 派生布局文件采用 MPL-2.0，源码及许可随包提供。未包含用户的 EXE、HFA 或游戏字体。

# Mahoyo iOS v0.29 · PC 双层书架

- 书库由 12 项分页列表改为原版 HFA 木架、外框、20 组书脊图集与返回按钮，使用 Metal 精灵路径并保留 CPU 回退。
- 20 组按 PC 资源编号 01、03–21 关联现有 Archive group，按截图校准位置与独立书脊命中范围。右侧书籍采用反向叠放，避免遮挡书脊。四列图集切片：普通／高亮／按压／灰色；原版精确状态对应、坐标与抽书动画尚未完全恢复。
- 点击已解锁书组后，原版纸质窗口显示章节、当前预览及原版阅读／返回按钮。现有 73 章节目录及 Runtime 解锁规则、archivePlay 和 archiveBack 不变；章节面板位置及分页仍为移植设计。锁定章节不会发送播放请求。
- 原有安装资源和存档格式不变，不需重新导入。源码包不包含游戏 EXE、HFA 或贴图。
- 本地重新编译 4 个 C++ 测试程序（包括真实资源解码），42 张实际书库图片和 80 个书脊状态切片均通过；7 项 Python 测试通过。详见 `ios/v0.29-validation.txt`。
- 未进行 Xcode 编译、GPU 或触屏真机验证。离线预览使用全部书组已解锁的示例，实际由存档状态决定。布局源自截图配准，并非已恢复的 PC 坐标表。

# Mahoyo iOS v0.28 · 菜单退出、对齐、文字混合与静态背景复用

- 系统菜单退出采用原进入轨道反向加平滑时间包络；支持进入中退出时连续，不接受退出过程触摸。PC 原版完整退出轨道尚未恢复。历史记录、CG 列表、音乐鉴赏及书库的 Back 操作在退场完成后再发 Runtime 返回命令；CG 从全屏返回网格时重播进场。翻页透明度采用平滑插值，属于移植版动画。
- 设置页五标签水平居中，原始 896×34 滑轨不再被横向拉伸，GPU 与备用绘制及触摸共享几何；存档缩略图显示区域 288×162，避开真实图集的标题分隔线，保存文件仍为 320×180。屏幕坐标是根据图集和旧布局修正，不是新恢复的 PC 精确坐标。
- 文字描边、填充以不透明颜色绘制，再将同一透明度的连续文字段作为一组混合，减少旧文字半透明时的重复叠加。无 Apple CoreText 实际渲染验证，字体选择与资源路径不变。
- GPU 在菜单刷新时仅复用上次成功完成且 Runtime 快照、光标帧、资源版本均未改变的场景；转场、视频、资源更换、字体刷新或失败时重新渲染。未测量真机 FPS、功耗或内存。
- 本地重新编译 11 个常规 C++ 测试、2 个 ASan/UBSan 变体；实际 HFA 130 张图、652 个切片，7 项 Python 测试及 host CMake 配置通过。见 `ios/v0.28-validation.txt`。无 Xcode 和真机验证。
- 保留原 Bundle ID、iOS 18、存档、自定义字体、可选 JIT、Metal、原生 Ogg、直接本地导入游戏。更新时完整覆盖仓库根目录（含 `.github`），提交 Push 后新建 Run workflow；保留原应用容器和备份存档。源码包不含商业游戏贴图、字体或 EXE。

# Mahoyo iOS v0.27 · 菜单层级、暂停所有权与触屏修复

- 从 v0.26 继续。系统菜单进入设置时保留原菜单，设置退出后恢复显示，不在两个页面之间恢复剧情或音频；存读档返回及取消书签/返回标题确认时，剧情场景回到系统菜单。这些是移植版导航改进，尚未证实与 PC 原版每个返回行为完全一致。
- 新增统一 `MenuPause.h` 判定，后台、菜单、设置、回溯任一暂停原因存在时，不恢复 Runtime/音频；设置切换使用原菜单暂停所有权。触屏记录起始 UITouch，忽略无关结束事件；动画、页面替换和隐藏时清除旧触摸。
- Linux 新编译 10 个常规 C++ 测试程序、1 个 ASan/UBSan 变体，16 种暂停原因组合及父子菜单模型测试通过；重新执行实际 PC EXE 静态检查，重新编译真实 HFA 测试（130 张图、652 个区域），7 项 Python 测试及 host CMake 配置通过。详见 `ios/v0.27-validation.txt`。这不是 UIKit 实际事件或 Apple GPU 测试，未运行 Xcode/真机；未恢复新的 PC 退出动画轨道或完整布局。
- 保持 Bundle ID、iOS 18、原有资源导入格式、存档、字体、原生 Ogg、Metal、可选 JIT 不变。不含游戏素材。更新时完整覆盖仓库根目录（含 `.github`），提交 Push 后新建 Run workflow；保留应用容器可继续沿用资源和存档。

# Mahoyo iOS v0.26 · PC 菜单动画修正与退出输入保护

- 基于 v0.25。对用户上传的真实 WoH.steam.exe 作静态核对（不执行 EXE）：普通菜单按钮的 X/Y 位置轨道两个端点相同（RVA d1007..d103e），Back 的位置轨道也相同（d11dd..d1209）；普通按钮透明度轨道曲线参数为 2（d0ef0），Runtime 中该曲线为二次 Ease-in。修正之前推断的 200px 横向位移：普通按钮在固定坐标按 100ms 延迟、15ms 间隔、125ms 时长依次渐入，Back 固定坐标、300ms 渐入。Metal 与 CPU 回退共用这一公式。标题位移、遮暗、退出反向轨道仍沿用移植推断，并非完整恢复官方动画。静态验证脚本 `ios/reference/check_pc_menu.py` 已补充相关操作数检查。
- 普通关闭系统菜单、双指关闭、存读档返回时，保持剧情/音频暂停及触屏屏蔽至退出动画结束，再恢复。切换设置、标题、载入等需要执行后续命令的操作先清除旧菜单所有权，再执行命令，避免旧菜单残留。退出中不受理再次开菜单或历史滑动，状态更新删除/禁用按钮时取消旧触摸跟踪。Objective-C++ 输入与生命周期逻辑已修改，但尚未在 iPhone 上实际执行验证。
- 本轮重新编译 12 个 C++ 测试程序、1 个 ASan/UBSan 变体及实际资源测试（130 张真实图片、652 个检查区域），7 项 Python 测试和 CMake 配置通过。原始 EXE 的静态操作数检查通过。没有 Xcode/Apple SDK 或设备环境，未运行 iOS 编译、Metal 逐帧或 UIKit 输入验证。详见 `ios/v0.26-validation.txt`。
- 未恢复完整 PC 状态机；设置/存档/历史/音乐/CG/茶会布局及翻页动画仍有此前近似。保留 iOS 18、Bundle ID、资源导入格式、存档、字体、原生 Ogg、可选 JIT、无 Steam 下载。无游戏 EXE、HFA 或商业贴图随包分发。
- 更新时将 ZIP 根目录文件完整覆盖 GitHub 仓库（含 `.github`），提交 Push 后 Run workflow。保留应用容器即可沿用游戏资源和存档。

# Mahoyo iOS v0.25 · 茶会与剧情选项 Metal UI

- 基于 v0.24 完整工程。WIK 的 14 个原版图片选项按已核对的 PC 坐标及优先级提交为 Metal 精灵；28 张原始 MZP 单色/彩色图的尺寸均通过真实 HFA 验证。透明像素命中仍使用原有 Alpha 数据，手势开始与结束必须位于同一选项，避免拖动误选。未加载完全或 GPU 提交失败时保留 CPU 绘制。
- 普通文本选项提交原版 `btn_base3.cbg` 状态图集与字形纹理。保留移植版分页布局、触屏输入及 Runtime choiceSelect 协议。新选项与旧选项之间按场景、runtimeEpoch、profile 和 revision 隔离。
- 茶会的 32 张四语、黑白双主题原版按钮图集（440×457，4 个 440×112 的行）已逐张解码及切片验证。使用 Runtime 已有的 opening/ready/saving/closing 状态、按钮透明度和总体透明度（1 秒入场、500ms 退场，按钮每 200ms 开始一次 400ms 渐入）。取消旧版遮住游戏的纯黑 UIKit 背景；存档弹层打开时暂时隐藏茶会控件并归还 GPU 所有权。原版茶会精确坐标、四行状态绑定和主题实际效果仍待 PC 对照；当前采用中心竖排、基于视觉检查的行映射。存档二次确认、茶会选择槽入口仍有临时交互。普通剧情选项与此前所有菜单坐标和部分过渡仍有移植近似。
- Linux 本轮新编译并执行 12 个常规 C++ 测试程序（含 109 项茶会状态/计时检查），另有真实资源测试（130 张图片、652 个检查区域，含 28 张 WIK 整图）、2 个 ASan/UBSan 测试变体、7 项 Python 测试及 CMake 配置通过。未运行 Xcode、Apple GPU、实际 iPhone。没有进行完整 PC 菜单状态机逆向恢复或视觉逐帧比较。详细日志 `ios/v0.25-validation.txt`。
- 保持 iOS 18、Bundle ID、原有 HFA 导入格式、存档、原生 Ogg、字体、可选 JIT 及无 Steam 下载不变。更新时解压此 ZIP 到 GitHub 仓库根目录（包含 `.github`），提交并 Push，选择 Run workflow，不要重跑旧提交。保留原应用容器及资源。

# Mahoyo iOS v0.24 · 历史、CG、音乐与书库 Metal UI

- 基于 v0.23 完整工程。鉴赏入口、CG 21 页网格及全图、56 首音乐列表和播放按钮、书库列表、历史背景与返回按钮采用统一 Metal 精灵合成路径；原版资源仍在本机 HFA 中读取。文字先 CPU 栅格化为纹理，非原版程序直接执行。
- 历史保留 TextKit 排版、滚动和链接命中；仅将当前可见区域（不超过 1796×830 设计像素）栅格化并提交给 Metal，GPU 提交失败时继续使用旧可操作绘制。语音重播、回溯及 Runtime 解锁机制不变。CG 全图保留旧 UIImageView 作为加载失败/提交失败回退。
- Runtime 场景/菜单样式双重限制，防止历史、鉴赏等菜单跨场景残留。隐藏菜单清理 GPU 所有权；退出标题鉴赏入口时清理旧退出动画。茶会及剧情选项仍沿用旧路径。当前所有页面沿用既有布局和过渡，不宣称恢复新的 PC 精确坐标或动画状态机。
- Linux 本轮重新编译 10 个常规 C++ 测试程序、真实 HFA 测试（70 图/496 切片），精灵测试的 ASan/UBSan 变体通过；7 项 Python 测试及 CMake 配置通过。没有运行 Xcode 或 Apple GPU，实际滚动纹理上传性能、菜单切换及真机效果未验证。详见 `ios/v0.24-validation.txt`。
- 保持 iOS 18、Bundle ID、资源包格式、旧存档、字体、原生 Ogg、可选 JIT、无 Steam 下载不变。更新时将本 ZIP 的根目录文件（含 `.github`）完整覆盖 GitHub 仓库根目录，提交并推送，使用 Actions 的 Run workflow 重新构建。保留原应用容器。

# Mahoyo iOS v0.23 · 设置与存读档 Metal UI

- 基于 v0.22 完整源码。设置及存读档界面现在通过统一的 GPU 精灵列表绘制：原版背景、窗口、图集、滑轨、滑块、翻页、缩略图和动态字形纹理都进入场景最终 Metal display pass。保留原 PC 系统菜单的独立状态机。
- 原始图集保持整张 GPU 纹理；局部采样范围与图集单元的过滤限制分离，避免填充滑轨及按钮状态串色。共享 C++ 滑块几何与触摸反算。动态文字仍由 CPU 栅格化为小尺寸纹理，非 UIKit 控件绘制。GPU 缓存目标 48 MiB，字形位图缓存目标 8 MiB；并非设备实测内存上限。
- 已安装游戏时设置页不再以独立全屏模态遮住 Metal，而是嵌入游戏视图作为触屏容器。保留应用、取消、恢复默认和退出时的暂停/恢复；资源缺失或无法提交精灵时保留原 CoreGraphics 可操作回退。存档继续使用旧 12 槽/4 页和独立书签，缩略图从不含菜单的场景缓冲读取。
- 本轮没有恢复新的 PC 布局常量或 PC 完整设置状态机；沿用 v0.21/v0.22 界面坐标、文案及近似过渡。历史、鉴赏、书库等仍保留旧绘制方式。设置和存读档 GPU 合成亦未通过 Xcode/真机；未宣称逐像素一致。
- Linux 新编译 11 个 C++ 测试程序（含 1001 组滑块位置），新增测试 ASan/UBSan，70 张真实 HFA 图片、496 个切片和 7 项 Python 测试通过。CMake host 配置成功。详见 `ios/v0.23-validation.txt`；没有运行 iOS 编译或 Apple GPU。保留 Bundle ID、iOS 18、原始资源、字体、存档、Ogg、可选 JIT，不随包分发游戏资源。

# Mahoyo iOS v0.22 · PC 菜单状态机与 Metal UI 第一阶段

- 系统菜单的进出阶段、按压/焦点/禁用、触屏命中与精灵生成由独立 C++ 状态机负责。使用已核对的原版菜单资源、坐标和进场时间。
- 原版系统菜单在 Metal 最终显示 pass 中按同一 1920×1080 画布绘制，原始图集一次上传，使用 texel-center 限制防止相邻状态串色。UIKit 视图仅转发触屏、调度帧；资源未加载或 GPU 资源不可用时保留原可操作的 CoreGraphics 回退。存档缩略图仍从不含 UI 的场景缓冲生成。
- 保留原版入口和旧存档、字体、原始资源安装、iOS 18、原生 Ogg、可选 JIT。设置、历史、存读档、鉴赏仍沿用 v0.21 实现，未宣称完整恢复官方状态机。系统菜单退出及遮暗参数仍为移植近似，档案和结束游戏按钮未接入，书签为现有独立存档。
- 本次未运行 Xcode/Apple GPU 或 iPhone。验证记录见 `ios/v0.22-validation.txt`。

## v0.21.2 · Apple SDK 命名冲突修复

- 修复 `ios/GameOverlay.mm` 中 `Rect()` 与 Apple SDK `MacTypes.h` 的 `Rect` 类型冲突，直接使用 `CGRectMake`。保留所有 UI、动画、存档和 JIT 功能。
- 本次云端日志确认已通过 v0.21.1 CMake 配置及前置测试；修复后仍需重新执行 Xcode 构建。

## 升级安装

1. 解压 ZIP，将 ZIP 内所有文件（包括 `.github`）复制到 GitHub Desktop 仓库根目录，保留 `.git` 和 `.github`。提交并推送。
2. Actions → `iOS runtime preview` → Run workflow，第一次建议关闭实验 JIT。成功后下载 `ios-build-preview` 中的 IPA，使用原来的签名/LiveContainer 方法更新。
3. 保留原应用容器和已安装资源。不要卸载旧版或清空容器；同一 Bundle ID、同一容器下沿用资源与存档。不同签名或 LiveContainer 容器可能不能共用数据。

## 游戏操作

- 资源已安装时自动打开原版标题界面，正常运行不再出现旧版顶部开发工具栏。首次未安装时才显示导入及语言选择入口。
- 剧情中单指轻点推进。**双指同时轻点**打开 PC 右侧系统菜单（存档、读档、设置、添加书签、返回标题、关闭），再次双指轻点或点关闭返回。**双指同时长按约 0.55 秒**打开独立运行器工具，包含字体导入、诊断、历史、自动、快进和隐藏文字。标题界面的双指轻点也打开运行器工具。原版标题画面点击原版菜单进入相应功能。剧情选项、鉴赏及受限输入期间暂不开放普通系统菜单。
- 设置界面使用原版声音、语音、文本、操作设置、操作说明五个标签图集和滑轨／滑块状态，支持拖动、应用并返回、取消和恢复默认。存档菜单保留原有 12 槽，改为 4 页、每页 3 条横向窗口；可直接点页码或左右翻页，保存前需确认。CG 鉴赏用 21 页、每页 20 格，保留原版编号空位与解锁状态；进入大图后向下滑或双指轻点返回。历史界面使用自绘字形层与原版图集，保留滚动、语音重播及回溯；点击 Back 或双指轻点返回。操作设置可开关剧情上滑进入历史。
- 双指长按 → 导入字体 → 从文件 App 选择 TTF / OTF / TTC（≤128 MiB）。字体按当前游戏语言记忆，使用 CoreText 进程级注册，刷新文字纹理缓存；TTC 暂取首个字体描述符。没有内置商业字体。导入后关闭系统菜单回到游戏。
- 双指长按 → 复制诊断，可复制最近运行、渲染和导入信息。

## v0.21 新增：五项集中整合

- 设置：复用真实 `btn_base0` 五标签与 `btn_base2` ON/OFF 图集。文字立即显示、上滑历史开关及操作帮助可用；保留总音量、BGM、音效、视频、语音、文本速度与自动等待。PC 的全部专属选项、每角色音量及原始布局尚未恢复，未实现的选项不伪装成可用开关。
- 书签：新增 `bookmarkSave`/`bookmarkLoad`，采用现有 WHS 安全写入与完整状态恢复，保存在 `savedata/bookmark.whs`。不占用 1–12 槽、不改变普通 Continue 的活动槽；只能在安全剧情暂停点创建。系统菜单「添加书签」创建/替换，读档页面「书签」恢复。移植版独立检查点，不是已经逆向确认的 PC 书签数据结构或全部原版行为。
- 历史：去掉可编辑式 UITextView 和独立 UIButton，改为固定视口的自绘字形层，使用 TextKit 布局、UIScrollView 滚动、原版图集与独立链接命中检测。保留语音重播、停止、回溯与滚动。历史文本、段落框高度及 Back 位置仍为移植版安排，尚非 PC 逐像素布局。破坏性回溯确认、错误提示等保留系统弹窗。
- 音乐：移除 UITableView、UIStackView 与系统按钮；原版曲目图集及五个播放控制切片直接在统一游戏画布绘制，四页每页十四曲，播放/停止/切换/循环和解锁状态使用原 Runtime。页码、焦点位置是移植布局；不是已恢复的原版列表布局。
- 书库、茶会与普通文字选项也改为自绘菜单（书库分页、普通选项分页）。WIK、CG 全屏和原版剧情资源保持不变；启动器、文件选择、滚动容器、必要确认弹窗和隐藏诊断仍由 UIKit 提供。游戏画面 Metal，菜单 CoreGraphics/TextKit；没有宣称全 Metal UI。
- 本轮重新编译运行 10 项前端 C++ 测试、完整 Runtime API 集成测试（含书签回归）、7 项 Python 测试；真实 HFA 测试 70 张图、496 个非空且边界有效的切片。日志见 `ios/v0.21-validation.txt`。未运行 Xcode 或 iPhone；需要实机验证渲染、触控、性能和 PC 布局差异。
- 维持原 Bundle ID、存档及资源包格式、iOS 18、Metal、Ogg、可选 JIT、离线运行与无强制哈希检查。不包含用户 EXE、HFA、字体或解码图片。

## v0.20 新增：PC 菜单动画与状态

- 对用户提供的实际 PC 引擎做静态指令及浮点常量检查（不运行 EXE）：原入口调用中的 300 ms、缓动 ID 3、按钮延迟初值 100 ms、按钮持续 125 ms、每项加 15 ms 及两组相差 200/100 px 的定位常量已经复核。源码 `ios/PCMenuMotion.h` 使用这些时长和位移量，在现有已审核的最终锚点上实现独立的背景、标题、按钮时间轨。缓动 ID 3 使用原 Runtime 的二次 ease-out 公式。透明度曲线、部分轨道映射与实际最终位置仍属移植推断，并非完整 PC 动画状态机。关闭动画采用逆向时间轨（非已恢复的 PC 关闭逻辑）。
- 真实 1748×948 按钮图集的四列均裁切并缓存：按压、焦点、普通、禁用。触摸移动到其他按钮只显示焦点，移出原按钮不触发命令；进入、退出、翻页动画期间避免误触。原版未接入的添加书签显示禁用贴图（资源视觉行 330，未验证其消息 ID）；返回标题回到原版后续行 y=584 的中心位置。原版书签、档案及结束游戏的完整交互仍未恢复。
- 存档/读档、CG 页与设置标签的内容切换增加 180 ms 短位移及淡入（移植版动画），只在页码或标签改变时触发；异步缩略图回调和滑块拖动不重启动画。存档翻页沿用同一套已解码图集。适配 iOS 减少动态效果设置，动画结束停止 display link。
- 保留原 12 槽存档、资源包、Bundle ID、iOS 18、Metal、Ogg、可选 JIT 和原始目录导入（不强制哈希）。历史、音乐和书库仍有临时 UIKit/TextKit 交互，完整 PC 布局、出场/翻页动画及所有菜单状态未恢复。
- 实测 Linux：10 个重新编译的 C++ 测试程序、7 项 Python 测试、原版 EXE 静态常量检查，及 65 张真实 HFA 图片、454 个非空范围切片。见 `ios/v0.20-validation.txt`。新测试已加入 GitHub Actions。未运行 Xcode、iOS UI 或真机测试，不能保证实际画面与 PC 完全一致。无用户 EXE、HFA、字体或解码原图打包。

## v0.19 新增：按实际 HFA 图集修正

- 实际读取用户四个 7z 分卷合并得到的 `data00000.hfa`，156,887,596 字节、1,094 个条目。索引范围及档案边界均通过。原始文件有 523 个 CBG、571 个 MZP；未发现独立 TTF/OTF/TTC 文件，不代表其他游戏档案不含字体。商业资源不随源码分发。
- 真实图集解码：系统菜单 1748×948，标题 560×104，设置框 1820×936，滑轨 896×68 两状态，滑块 64×132 两状态，存档框 1560×516 两状态，存档页码 1293×264 三状态，历史框 1796×840 三状态，语音图标 200×128 两状态，CG 页码 1656×234，音乐控制图集 688×184。切片依据实际图像透明区及目视检查，不等同于恢复全部 PC 渲染命令。
- 系统菜单：修正标题高度错误导致的回退；使用原版高亮按钮列，保留已恢复的 PC 右侧锚点。
- 设置：使用实际图集切片及原版恢复初始设置按钮；声音、语音、文本三个功能标签，保留已有 7 项参数；尚未接入原版操作设置与操作说明完整页面。位置和部分文案由移植版安排，不称 PC 原始布局。
- 存读档：原版横条图集、标题、箭头、页码；改为四页三槽，槽位 ID 1–12 不变。缩略图和时间格式沿用旧方案。真实 PC 的存档容量、书签以及完整布局尚未移植。
- 历史：使用原版标题、普通/重播高亮语音图标、单格窗口背景；仍由 TextKit 完成滚动、文字和链接，不是完整 PC 历史状态机。背景条高度随段落缩放，尚未复刻原始角色头像、光标、动效。
- CG：使用实际 21 页页码和 0–419 编号空间，按推断的 5×4 网格安排，原有 401 个组及解锁逻辑不变；不存在的编号与未解锁项不可选。优先读取 `th_` 缩略图（不存在则读取已解锁原图），翻页/选择使用同一坐标。使用真实未解锁贴图、游标、翻页箭头。原版具体锚点及动效尚未验证。
- 鉴赏入口使用 `extra_menu` 的真实四项切片，音乐控制用原版上一首、播放、停止、下一首、循环贴图。音乐列表仍为 UIKit，书库布局和 PC 动画仍有差距。
- 实际重新编译并运行 9 项可移植 C++ 测试、7 项 Python 测试；另编译真实 HFA 测试通过，65 张解码图像、418 个非空且边界有效的切片（四语言）。原版 EXE 资源表/按钮定位检查通过。真实 HFA 测试可在拥有合法本地资源的电脑执行：`c++ -std=c++17 -O2 -Iios -Iruntime ios/RealUIAtlasTests.cpp ios/PackedAssets.cpp runtime/asset_codecs.cpp -o real-ui-tests`，再执行 `./real-ui-tests /path/to/folder`（目录含原始 HFA）。日志 `ios/v0.19-validation.txt`。
- 无 Xcode 或真机验证。此次的 Linux 解码/切片测试不能证明 CoreGraphics/TextKit/Metal 的最终像素和交互一致，新增 iOS 代码仍需要编译、安装测试。保留原存档、资源包、Bundle ID、iOS 18、原生 Ogg、可选 JIT、无强制哈希、离线导入及隐藏工具栏。

## v0.18 新增

- 从原始 HFA 尝试读取 `conf_sbar.cbg`、`conf_sbtn.cbg`、`save_win.cbg`、`bg_load.cbg`、`back_win.cbg`、`voice_icon.cbg`。真实 PC EXE 中四个语言设置资源表的滑块、滑轨和其他原版资源字符串已经静态复核。无真实 HFA 时不能确认完整图集切片，故仅在图片尺寸/比例满足候选单图条件时绘制整张贴图，否则使用可操作的旧控件。尺寸条件不是原版像素验证。
- 保留原有 12 个 `.whs` 槽，每页 6 槽，显示保存时间，空槽不能读取，取消确认返回原页。新保存时尝试从已合成 Metal 画面生成 320×180 JPEG，不含 iOS 菜单；仅在 Runtime 报告保存成功后更新 `savedata/slotN.ios-preview.jpg`。旧存档无预览也可读取。预览生成失败不影响存档；当前 GPU 读回为保存时一次性同步操作，尚未进行 iOS 性能或显示验证。茶会保存不生成游戏画面缩略图。
- 历史界面尝试使用原版窗口与语音图标；原版语音贴图疑似图集时仍以可点击文字回退。音乐列表以完整的原版 528×72 曲目标题切片显示，不再将原始标题挤在左侧的小图标中。
- 系统菜单新增进入 0.18 秒、退出 0.14 秒淡入淡出及普通按钮按压反馈；响应系统减少动态效果设置。这是暂定 iOS 动画，不是恢复的 PC 动画。
- 尚未恢复 PC 设置、存读档、历史及鉴赏的完整布局、图集坐标与动画状态机。12 槽分页是兼容既有 Runtime 的移植版布局，鉴赏列表仍保留 UIKit；不是 PC 像素级复刻。
- 实际运行：9 个重新编译的可移植 C++ 测试程序、7 项 Python 测试通过，见 `ios/v0.18-validation.txt`。没有 Xcode、真实 HFA 或 iPhone 运行验证。无 EXE/HFA/字体打包。现有资源、存档格式、应用 Bundle ID、无强制哈希、iOS 18、原生 Ogg、可选 JIT 均保持不变。

## v0.17 新增：PC 系统菜单

- 原版四语 `menu_window.cbg`、`menu_btn_{ja,zt,zc,en}.cbg`、`midasi_system_{ja,zt,zc,en}.cbg` 从 HFA 读取；按照 PC EXE 恢复的五个按钮行号、430 像素宽度、右侧定位常量、普通及禁用切片绘制并统一命中检测。原版返回选项和退出程序两个功能未移植，避免错误操作。缺失资源或图集尺寸不匹配时保留可操作文字回退。PC 光标悬停和动画暂未恢复。
- 设置尝试加载 `bg_backlog.cbg`、`conf_frame.cbg` 和原版语言标题；历史尝试加载 `bg_backlog.cbg`，存读档尝试加载 `bg_save.cbg`。为了可读性保留暗化覆盖；滑杆、槽位网格、确认弹窗和历史滚动仍为既有实现。未验证的原版图集不作任意切片。
- 原版菜单与运行器工具分离。字体导入、诊断等不会占据 PC 菜单位置。
- 实测：真实 PC EXE 静态资源表和定位常量验证通过；7 个新编译的 C++ 测试程序、7 个 Python 测试通过。详见 `ios/v0.17-validation.txt`。可自行执行 `python ios/reference/check_pc_menu.py WoH.steam.exe` 复核原版数据，不执行 EXE。没有打包游戏 EXE 或 HFA。
- 仍未使用真实 HFA 对照画面，未运行 Xcode 或真机；原版图集的像素方向、完整窗体锚点、颜色、字体、动作和触摸均待验证。不是完整 PC 像素级复刻。

## v0.16 PC 界面移植

- WIK 图片选项：移除手机四列／七列网格；直接使用 Runtime 已提取的 PC 14 项精确坐标、尺寸、优先级及原始单色／彩色贴图，在居中 1920×1080 画布上重叠显示。按优先级排序，并按解码后的透明像素进行触摸命中；优先级方向、命中规则及像素方向仍需对照 PC 和 iOS 真机。尚未复刻 PC 鼠标悬停动画。
- CG 全图鉴赏：隐藏工具栏和标题，保持完整图片等比居中；单指轻点或向左滑查看下一张，向右滑查看上一张，向下滑或双指轻点返回列表。
- 尝试从已安装 HFA 直接加载 `cg_title_ja.cbg`、`mu_title_ja.cbg`、`archive_title_ja.cbg`、`archive_background.cbg`、`cg_nodata_ja.cbg` 和 `conf_title_ja.cbg`；语言后缀由现有资源解析器替换，缺失则保留旧的文字标题。资源名称通过你提供的 PC EXE 静态确认，真实 HFA 解码效果尚未测试。没有附带原版贴图、字体或 EXE。
- **不把新造的布局称为 PC 原版。** 目前系统菜单、存读档、设置面板、历史、鉴赏列表和普通文字选项仍未完全恢复 PC 的布局、图集切片和状态逻辑，部分仍是 UIKit / CoreGraphics。后续继续从已购买的游戏资源提取原版图集和验证命中区域，而不是另设计主题。程序仍是重新实现的 ARM64 Runtime，不是运行 Windows EXE 的兼容层。
- 资源包、存档、Bundle ID 不变；更新时保留原 App 或 LiveContainer 容器。

## 实现与限制

- 全屏 Metal 画布在整个控制器 bounds 中以 1920×1080 等比居中，触摸与 GPU viewport 共用拟合函数；视频仍由 AVPlayerLayer 等比显示。Home 指示条请求自动隐藏，实际由系统决定。
- CoreText 改为独立描边、填充两次绘制；Metal 使用预乘 RGBA 专用文字采样路径，避免边缘重复反预乘。保留原版颜色标签、旧句减弱、Ruby 注音及逐字显示。优先读取本地 `txtwindow00.mzp` 的上下装饰，缺失时仍显示正文。
- 标题画面复用已有原始 HFA 图像资源和 Runtime 点击区域。系统、存档与设置为统一游戏坐标的 CoreGraphics 自绘面板，尚非 PC 原版菜单像素级复刻，也尚未迁移成全 Metal UI。v0.21 历史改为自绘 TextKit 字形层与滚动容器；音乐、书库、茶会及普通文字选项使用自绘游戏菜单。WIK 已使用 PC 布局自绘。旧存档没有预览图；v0.18 新存档尝试生成独立缩略图。
- 继承 v0.14.4 原始游戏目录导入：不强制 EXE/HFA/CHS 内容哈希或固定 HFA 文件大小；保留 PE/HFA 格式、边界及资源检查。iOS 18、ARM64、Metal、原生 Ogg、可选 JIT，完全离线，不集成 Steam 下载或登录。未改变资源包与存档格式。
- 本轮测试为 Linux 可移植 C++ 数学/解析及 Python 资源测试；未运行 Xcode 或 iPhone，实际字体、触屏、菜单、shader 和 LiveContainer 兼容性须通过构建及真机确认。构建日志和诊断用于后续修复。



---

## Original file: `ios/README.md`

# v0.29 更新
PC 双层书库、原始书脊图集、原版纸质章节窗口和阅读按钮；保留 73 章节及解锁条件。详见 `../IOS-START-HERE.md`、`v0.29-validation.txt`。书架布局基于截图配准，尚未恢复 PC 抽书动画。无 Xcode / 真机验证。

### 澄空汉化（Build 352）
参阅 [V033-STAGE21.md](../V033-STAGE21.md)。支持导入未重编码的 `woh_chs_fixed.txt`；不执行 Windows 补丁。



---

## Original file: `BUILD-FIX-v0.21.1.md`

# v0.21.1 构建修复

GitHub Actions 日志 `logs_129051756149.zip`，提交 `018bcf67966280b5361d23edf6ec73894ca4da78`：在 `Verify interpreter fallback and Runtime integration` 阶段 CMake 配置失败（CMP0002，35 个重复测试 target 报错）。云端的 `runtime` 目录已经定义了应在根目录注册的测试，导致重复注册；实际 workflow 也未出现 v0.21 的菜单测试步骤，提示旧新文件可能混用。无法读取该提交的真实仓库内容，因此无法确认具体文件覆盖过程。

本包以干净的 v0.21 源码为基线，根目录 CMakeLists.txt 注册 host tests，runtime/CMakeLists.txt 只定义库，runtime/vm/CMakeLists.txt 仅额外注册 VM 测试。加入早期重复目标检查和 Actions 配置/构建诊断日志，不跳过或禁用测试。游戏运行功能不变。

## 更新方法（Windows / GitHub Desktop）
1. 将本 ZIP 解压到一个临时新文件夹。本 ZIP 没有额外的项目根目录。
2. 在 GitHub Desktop 按 Ctrl+Shift+F 打开现有仓库文件夹，确认能看到 `.github`、`ios`、`runtime` 和根目录 `CMakeLists.txt`。
3. 复制解压后的所有文件及文件夹到仓库根目录，选择替换同名文件。保留 `.git`；不要把根目录 CMakeLists.txt 单独复制到 runtime/。确认 `.github/workflows/ios.yml` 也覆盖。
4. 提交并 Push origin。GitHub 网页确认 `ios/Info.plist` 显示 0.21.1，`runtime/CMakeLists.txt` 不包含 `add_executable(mahoyo_...)`。
5. Actions -> iOS runtime preview -> Run workflow -> main。不要点旧失败 run 的 Re-run jobs，因为那会使用原提交。新 run 首先出现 `Verify host CMake configuration (v0.21.1)`。
6. 若失败，下载新 run 的日志压缩包；不要仅发 workflow 文件页面。

本包只修复当前已知的构建配置问题。Linux 验证不等于 Xcode/iOS 构建成功。



---

## Original file: `BUILD-FIX-v0.21.2.md`

# v0.21.2 — Apple SDK compilation fix

Source: user supplied GitHub Actions log archive logs_129055036333.zip, build/19_Build.txt. Xcode 16.4, iPhoneOS 18.5 SDK.

The earlier duplicate CMake target issue is resolved. The build reached the iOS app compilation and failed in GameOverlay.mm at lines 13–14. The global helper Rect(CanvasRect) conflicts with Apple's MacTypes.h Rect type, causing three compiler diagnostics. Remove the helper and pass CGRectMake(r.x,r.y,r.w,r.h) directly to CGImageCreateWithImageInRect. Crop bounds, UI state and behavior are unchanged. No tests disabled.

Linux checks: four freshly built portable C++ menu/canvas tests passed; version plist and source check passed. Apple SDK/Xcode compilation is not available locally. Rerun a new workflow on the new commit to confirm full build and linking. See ios/v0.21.2-validation.txt. Existing UI assets, saves, bundle ID and resource formats remain unchanged.



---

## Original file: `ios/V032-RELEASE.md`

# v0.32 — knife UI 集中重构（测试候选版）

参考上传的 knife 源码 commit `af4559300e35cb2502f87cc9e918edec7d2d151b`，保留 PC Steam 原始资源、已有 ARM64 C++ Runtime、Metal、Ogg 及可选 JIT。无 Steam 登录或下载。应用标识与存档格式保持不变。

## 实际变更与依据
- `title.rs` / `runtime_api.cpp`: 标题读取与继续按钮按存档存在状态禁用；Steam 旧标题坐标保留，不声称恢复 Switch 的全部标题和开机状态机。
- `menu.rs`: 以源代码 12 帧/60Hz 的退场时钟适配现有 PC 入场轨道；继续使用原有暂停/输入保护和反向动画；不是 PC 精确退场轨道。
- `conf.rs`: 设置窗口与页签、音量行和角色 3×5 布局采用源码锚点换算。新增 15 组语音音量、开关、持久化，同时作用于剧情/历史语音。头像来自 PC `back_cv.cbg`；为避免剧透，按实际已播放语音记录显示，不把 Switch G011..G024 未经验证地套入 PC 解锁。其他 PC 设置选项尚未完整复刻。
- `save.rs`: 保存与读取采用不同 `save_win.cbg` 原始切片（40,16,1480,224 / 40,256,1480,224），不再将其误当普通/按下。Steam 旧 12 槽四页兼容保留；Switch 六页、每页 20 个缩略图布局不直接复制。
- `backlog.rs`: `back_win`、`voice_icon` 采用真实 atlas 内部区域，保持原音频重播、回溯。使用 20 帧/60Hz 屏幕淡变，并禁止淡变阶段链接操作；TextKit 分组滚动和面板高度仍为 iOS 实现，非完整八个固定槽状态机。
- `cg.rs`: 从 640×448 逻辑坐标转换 CG 5×4 锚点，保留 Steam 21 页 / 401 个有效组 / 420 个槽位和原解锁规则；不强行换成 Switch 目录。
- `sound.rs`: Steam EXE RVA 0x57f620 的 56 个曲目原始位置与图集映射（23/24/9）接入 Runtime JSON 和界面；三列最多八行以适配 PC 图集。保留原轨道 ID 与回调，播放中可用 PC `*_b_select_*` 图集。`reference/verify_pc_music.py` 仅静态核验用户自己的 EXE。
- `text.rs`: 参考 8-bit 槽透明度；CoreText 同段字符测宽缓存和字体导入版本键，保留既有 Android-derived Ruby、断行及自定义字体。Switch 的 nn::font / PairFont、字库、全部字体排版与着色器尚未直接移植。
- `save.rs`、`cg.rs`、`sound.rs`、`conf.rs`：0.024/帧的 60Hz 动画时钟（约 694ms）适配现有 UI；音乐卡片用源码的渐入曲线形状适配 24 槽。部分 CPU fallback、翻页、原版轨道和 blend pass 尚未同源。
- 书库保持 v0.31 的原版书脊坐标及切片、动态阴影及章节窗口。

## 验证与限制
见 `v0.32-validation.txt`。Linux C++ 主机测试、Runtime 集成及真实 HFA 解码通过，不代表 Objective-C++ / Metal / iOS 真机通过。没有 Apple SDK、不能完成像素级对照或游戏完整通关验证。未恢复的精确 PC 坐标、标题完整状态机、设置全部选项、存档/历史布局、动画与字体细节仍需实际比较。游戏资源与商业字体、EXE 未收入此源码包。

## 更新
解压到已有 GitHub 仓库根目录，包含隐藏 `.github`；提交并推送，重新 Run workflow（不要 rerun 旧提交）。保留原应用容器、游戏资源和存档。首次验证用非 JIT 构建。MPL-2.0 来源及许可证见 `THIRD_PARTY_NOTICES.md`、`licenses/knife-MPL-2.0.txt`。



---

## Original file: `V033-STAGE1.md`

# v0.33 stage 1 (development snapshot, not an iOS release)

- Based on the supplied v0.32 source; no changes to original archive.
- Runtime supports ordinary slots 1–120; bookmark uses a separate internal sentinel and retains bookmark.whs. Existing slot1.whs through slot12.whs are unchanged. No save format conversion is introduced.
- iOS save picker still shows the old 12-slot layout. New runtime slots are not all exposed by this UI. No claim of full PC save UI compatibility.
- Music display uses page*24+cell; 56 tracks across 24/24/8, grid origin 120,141 and pitch 580,96 with 528x72 cells. Atlas grouping/crops remain untouched. Music page buttons wrap. Playback controls and animations remain existing port behavior.
- Verified Linux host runtime API suite and two C++ frontend suites. No Apple SDK/iOS build or device testing here.
- PC save detail draw arguments are local sub-surface offsets, not confirmed screen coordinates. Special page state 6 needs further investigation. No change to save visual layout, settings, CG or text rendering.
- `validation-v033/verify_pc_ui.py` checks 14 byte signatures against the supplied unpacked EXE (not distributed). Usage: python3 validation-v033/verify_pc_ui.py /path/to/WoH.exe.unpacked.exe



---

## Original file: `V033-STAGE2.md`

# v0.33 stage 2 — development snapshot

Based on v0.33 stage 1, retaining its 120-slot storage namespace and music changes. The ordinary save/load picker now exposes all 120 slots: six pages, twenty cells each, with PC EXE grid anchors (210,50), pitch (305,180), and page anchors (443+195*p,986), arrow anchors (220/1640,996). Both page directions wrap. The existing bookmark.whs is separate; ordinary slot 13 is not a bookmark. Existing save filenames and format are unchanged.

Both Metal and CoreGraphics paths use thumb_frame.cbg and localized thumbnail art for grid cells; save_win.cbg is drawn once for the selected slot. The original HFA is loaded locally, not included. An explicit selection followed by a separate save/load button is a provisional touch interaction, not evidence of PC behavior. Empty slots can be selected for inspection, but the load action is disabled. Detail area position/height, thumbnail crop alignment, text metrics, status art mapping, back/bookmark button placement, and page animation are provisional. Special page state and original supplementary icons are not implemented. The bookmark load action remains the previous independent shortcut, not a recreated PC bookmark page.

Validation: two newly compiled portable C++ frontend tests; actual HFA atlas suite decoded 139 images and verified 711 nonempty bounded crops; re-executed existing runtime API test binary built from byte-identical runtime and test source (no runtime changes this stage). No Apple SDK or iOS device available, so Objective-C++/Metal integration is not compiled or run. Static previews use original user-supplied HFA resources and approximate fonts, not real device screenshots. They are provided separately, not embedded in the source zip.

See validation-v033-stage2/ for current logs. V033-STAGE1.md and validation-v033/ describe historical first-stage results.



---

## Original file: `V033-STAGE3.md`

# v0.33 stage 3 — music UI development snapshot

Based on stage 2. Changes are in PCFrontendLayout.h, ExtraPanel.mm, GameOverlay.mm and portable tests. The runtime, 120 ordinary slots, existing bookmark namespace and saved file format are unchanged.

Verified against the supplied unpacked PC EXE (SHA-256 in verify_music_ui.py): playback button X table 118,255,393,531,670; Y argument 964; atlas cell 137x60 at x=137*i and y=2/58/114. Page anchors are (1533+81*i,52) for zero-based i=0..2, left/right arrow anchor arguments (1446,38)/(1784,38). These are draw-call arguments, not a verified final framebuffer. Narrow 80x66 page hitboxes are a port choice. Shared CG number art and save arrow art are provisional (PC music page atlas identity not established); 944px bar Y, 760x88 title at (60,0), generic Back, locked neutral panel, touch and highlight behavior remain port decisions. The 24/24/8 PC track grid remains unchanged. Both renderer paths use new geometry and crops. Playback state highlights Play/Stop/Repeat; page buttons directly switch pages; arrows wrap; the current track page follows a new playing row, leaving manual browsing alone until the row changes. Full PC title/composer strips, light, animation and exact anchor correction not done. No dedicated bookmark screen or settings rewrite in this stage.

Validation: 14/14 PC signature/data checks, recompiled portable layout and sprite tests, actual HFA atlas tests (146 decode checks including repeated asset, 772 nonempty crops), existing runtime integration test re-executed after confirming runtime source unchanged. No Xcode or Apple SDK/device, so Objective-C++/Metal changes not compiled or run. Static preview uses HFA art and provisional touch return / page art, not a PC/iOS screenshot. Game EXE/assets and preview images are not bundled. Historical logs retained in prior stage directories.



---

## Original file: `V033-STAGE4.md`

# v0.33 stage 4 — configuration assets and voice controls

Based on stage 3. The settings resource tables in the supplied unpacked PC EXE are at RVA 0x2f4e80 (zt), 0x2f4f80 (zc), 0x2f5080 (en), 0x2f5180 (ja). The validation script verifies all 120 string pointers against the EXE hash. Original ON/OFF face and silhouette atlases replace history portraits, for all 15 voice categories. Other uses its normal cell, since the last silhouette cell is not guaranteed to contain art. The HFA and knife objtab establish the 238x116 crop (24+264*c,24+128*r). Face toggle and independent 307x32 rail, 64px knob, 0–100 drag mapping, and cursor are shared across Metal and CPU paths. Four existing audio controls use appropriate original label cells. Screen positions are converted Switch anchors, not confirmed PC drawing coordinates. Voice reveal still uses existing heard-voice tracking, not original PC story flags; category-to-character correspondence has not been verified against the PC runtime. Apply/cancel/reset, master volume and other existing settings remain iOS adaptations; additional PC settings, native PC coordinate verification, text/operation pages, and bookmark page remain unfinished. No changes to runtime or storage schema.

Host validation: 120 resource pointers; portable layout, sprite, settings math tests; 168 real decoded-image checks and 1038 nonempty bounded crops; prior runtime integration executable re-executed after source comparison (not a fresh runtime build). No Xcode/Apple SDK available, Objective-C++ and Metal rendering untested. Static previews are approximations using supplied HFA and demo states, not screenshots. No game assets, EXE or IDA database bundled.



---

## Original file: `V033-STAGE5-FOOTER.md`

# v0.33 stage 5 — settings footer art fix (build 336)

- Use the original language-independent PC `btn_base3.cbg` (604×252) for the iOS-only apply/cancel controls. Normal crop `(7,95,538,74)`, pressed crop `(7,7,538,74)`. These are crops of actual original art, not original PC apply/cancel button positions or captions.
- Align visible normal button dimensions with the existing `btn_default_<language>.cbg` reset button. Use a sampled cyan foreground for the two dynamically rendered captions. Preserve existing labels, hit boxes, callbacks, reset behavior, and settings values. No runtime or save changes.
- Both Metal and CoreGraphics use the shared crop and destination helpers. If art is unavailable, draw a simple cyan fallback. A black/dark fill difference remains because the two original atlas designs are not identical.
- Host C++ layout and actual HFA tests rerun, see `validation-v033-footer/`. Xcode/Objective-C++ build and iOS device rendering have not been tested. Existing stage5 validation records describe the previous build. Preview images use an approximate host font, not an iOS screenshot.
- No commercial game assets or EXE added to this source archive.



---

## Original file: `V033-STAGE5.md`

# v0.33 stage5 — functional text and audio settings

Based on the uploaded v0.33-stage4 source ZIP. Previous runtime and frontend features are retained. No HFA, EXE or extracted original assets are included. iOS build number 335, app version 0.33 (development only).

## Changes
* PC configuration asset table confirms `panel3_{zc,zt,en,ja}.cbg` and `panel1_{zc,zt,en,ja}.cbg`. Six text labels and the mute/BGM-auto labels use real original game art via the existing language resolver. Both Metal sprite and CoreGraphics drawing paths updated.
* `windowTransparency` (0–100, default 0) scales the dialogue backdrop and ornament alpha while preserving script fades and text alpha. `textEdge` (default true) controls the CoreText outline pass, including ruby. The renderer refreshes cached text textures on preference changes. Existing text speed and auto delay still use runner units (characters/s, milliseconds), not a verified PC speed curve.
* `muted` (default false) mutes the existing audio mixer, including voice replay and movie volume, without stopping track progression. `bgmAuto` (default false) updates the BGM envelope while the normal voice track plays; fades by four units per 60 Hz frame down to 128/256, recovers by two per frame to 256/256. References knife's Switch behavior, not verified PC audio curve. Applies to current and retiring BGM. History replay is not counted as normal dialogue voice for ducking. The envelope is reset on media root close.
* Language selection is now available inside the text settings page, using the existing controller language event and separate language preference. The index is temporary until Apply; cancel does not commit it. Current-page reset affects only that page's implemented options, leaving language unchanged. Retains apply/cancel UI and master volume as iOS-specific choices.
* New preference keys use the existing NSUserDefaults dictionary and normalization. Old preference values and save formats remain unchanged. Existing defaults maintain prior behavior. Read-text color is marked unavailable, not implemented as a fake toggle. System sound volume, audio source selection, exact PC setting positions, read-only skip and exact PC config persistence are not completed.

## Validation
Host C++ SettingsMath, PCFrontendLayout, PCFrontendSprites, NativeText were rebuilt and passed. Asset table script re-run against provided unpacked PC EXE (120/120). HFA check rebuilt and passed (172 decode checks, 1062 nonempty bounded crops; counts include repeated resources). Runtime directory unchanged from stage4; existing runtime integration executable re-run successfully. See validation-v033-stage5. No Apple SDK, Xcode/Objective-C++/Metal compilation, AVAudioEngine playback test or device test was performed. Static previews made separately using actual art, test values and substituted text; they are not runtime screenshots.



---

## Original file: `V033-STAGE6.md`

# v0.33 stage 6 — original-style settings exit (Build 337)

User direction: Steam 2023 remaster is the target. For future UI work, obtain original screenshots/video first, compare against PC EXE evidence and HFA resources, keep platform provenance explicit, and avoid inventing buttons or presenting Switch-only geometry as proven PC geometry. iOS-only touch adaptations should be minimal and identified.

## Changes
- Delete the settings-only Apply and Cancel items, hit targets, callbacks, shared footer art helper and settings-specific atlas loading in both Metal and CoreGraphics. Other unrelated confirmation dialogs retain their cancel operations.
- Keep the real `btn_default_<language>.cbg` reset atlas with its existing normal/pressed crops. Center the 608x88 native cell at (656,921), yielding visible normal bounds (697,931)–(1223,1009). The help tab has no reset.
- Add an unboxed localized Back touch target (1696,0,208,72), with a cyan pressed label, modeled on the original upper-right return hint; it is not a recovered PC glyph or hitbox.
- Publish normalized setting changes from sliders, toggles, language and page reset immediately; save in the existing NSUserDefaults settings key and update the media, text render preferences and changed runtime text settings. Language changes persist and reload localized setting art (and covered system menu art). Return publishes the final snapshot and closes without rollback, keeping the previous pause/resume rules. No new save format or runtime changes.
- Existing per-page reset scope, defaults, and unsupported controls remain unchanged. Actual playback remains paused while settings are shown, so gameplay effects are observed after returning.

## Reference evidence
- Famitsu, 2022-11-03, PS4/Switch remaster demo review: https://www.famitsu.com/news/202211/03280805.html ; inspected screenshot https://www.famitsu.com/images/000/280/805/y_635a9c3e44c69.jpg . Screenshot shows centered restore-defaults control, no bottom apply/cancel, top-right controller return hint. Native visible bounds estimated by mapping the 1000x563 image to a 1920x1080 canvas and comparing with actual PC reset atlas alpha bounds. It is NOT a Steam PC screenshot.
- User-provided knife commit af4559300e35cb2502f87cc9e918edec7d2d151b `knife/src/ui/witch/conf.rs`, `wc_input`: Back, guide tap, or two-finger tap close; changed configuration is written before close. iOS stores as edits occur as well as final publication on return to avoid losing changes if interrupted. This is a deliberate iOS persistence choice, not a proven PC write schedule.
- User-provided Steam HFA: `btn_default_zc.cbg` normal crop (0,205,608,88) alpha bounding box (41,10,567,88). Four language reset crops tested. Exact PC settings anchors, complete settings rows, guide glyphs, original row focus effects, and language/reset semantics not fully verified. Public PC screenshot search did not yield an inspectable Steam config screenshot.

## Validation / limits
- Host C++ layout, sprite and settings math rebuilt and passed. Real atlas rebuilt and run against local Steam HFA: 172 decode checks and 1062 nonempty crop checks. Re-executed existing runtime integration binary after comparing runtime source to its build source (no differences).
- Static settings-only source checks confirm old identifiers absent and new callback wiring exists; not a UIKit interaction test. No Apple SDK in this environment, so Objective-C++/Metal compilation and iOS runtime behavior remain unverified.
- Static previews use the previous stage's original-art composition with the footer replaced and top-right text added. Not a PC or iOS screenshot, sample values and substitute fonts. The body remains the prior approximate layout.
- No commercial HFA, executable, screenshot or generated preview is embedded in the source package.



---

## Original file: `V033-STAGE7.md`

# v0.33 stage 7 — original-style settings controls (Build 338)

## Changes
- Use native PC `btn_base2_<lang>.cbg` radio pairs (OFF and ON, separate touch targets), with selected/unselected and pressed states. Explicit radio choice sets the stored value rather than toggling. Applied to the supported audio switches, text edge and iOS history-swipe switch. The read-text-color pair is visible but disabled and labeled unsupported; no fake action or new read-state logic.
- Use `btn_base3.cbg` for the language frame and arrows, and `mode1.cbg` for the language plate. Map iOS locale indexes zc/zt/ja/en to source rows 2/3/0/1; Korean row is not offered. Four languages retain the previous existing behavior.
- Native `conf_band.cbg`, `conf_line.cbg` for touched-row highlight and row separation, with both render paths updated. Text page labels aligned to Switch-derived row coordinates. Text slider ends use localized original `conf_stxt2` and `conf_stxt01` artwork. Focused text rail is lit; other text rails are unlit. The thumb uses a 31px inset and 834px travel, with matching touch inverse. This phase implements touch-held focus, not all original keyboard/controller focus or help balloons.
- Fix text slider direction: 10–100 chars/sec, then instant at the right end (display 110, values 105+ resolve to instant); auto delay 10000–500 ms from left to right. Existing stored values and runtime protocol preserved. The thresholds and delay mapping are iOS decisions, not verified PC timing curves.
- No Apply/Cancel footer reintroduced; existing immediate persistence, centered reset and upper-right touch Back retained. Audio master and existing port-only options remain for functionality, audio anchors are provisional. No change to CG, save, music or runtime files.

## Reference evidence and limitations
- Screenshot: Famitsu PS4/Switch remaster demo review, 2022-11-03, https://www.famitsu.com/news/202211/03280805.html ; https://www.famitsu.com/images/000/280/805/y_635a9c3e44c69.jpg . Text settings visibly show paired radio controls, plate/arrow selectors, horizontal row highlight and separators. Not a Steam screenshot. PCGamingWiki page and Reddit Steam config report were located but no inspectable PC screenshot was available in this session.
- PC HFA resource table previously checked in validation-v033-stage4/pc_config_resources.txt; this phase directly decodes and tests the newly used art from the user's Steam HFA. `mode1.cbg` 552x440, `btn_base3.cbg` 604x252, `btn_base2_<lang>` 940x364, `conf_band` 1752x120, `conf_line` 1736x2, slider captions 244x84.
- User-supplied knife af4559300e35cb2502f87cc9e918edec7d2d151b, knife/src/ui/witch/conf.rs PAGES and wc_page; objtab.rs objects 112–117. These substantiate the native crops and Switch-derived position estimates. No claim of confirmed PC absolute coordinates, complete animations or exact focus/guide semantics. Full original audio options, motion settings, help balloons and read-color behavior remain incomplete.
- Preview images are static compositions from actual HFA art and the new layout, with sample settings values, substitute font for unsupported indicator/back and no device GPU. Not screenshots from either game. Preview generator not included because it relies on locally extracted commercial assets.

## Validation
- Three host C++ test programs rebuilt and passed, including radio crop bounds, language row mapping, slider direction round trips and 101 native text slider inverse points.
- Real atlas test compiled and passed 188 image decode checks and 1138 nonempty crop checks (repeated uses count). Runtime unchanged from stage6 (62 files byte-identical by SHA256); existing runtime integration binary rerun and passed. Static code wiring checked, no Objective-C++/Metal compilation or device execution due to missing Apple SDK. No commercial assets or original executable in source package.



---

## Original file: `V033-STAGE8.md`

# v0.33 Stage 8 (Build 339) — retrospective UI audit

## Changes actually made
- Title display order: Continue, Start, Load, Config, Extra, Exit. The PC English screenshot at https://i.imgur.com/2QGjs03.jpg (thread https://www.vogons.org/viewtopic.php?t=97856) shows this order with a resume record; knife title.rs independently uses Continue first when a resume record exists. Kept existing port geometry and no-save disabled-row policy pending PC verification. The runtime uses a single atlas row mapping for drawing and hit actions; title snapshot refreshes both visible opacity and enabled flags.
- Settings manual: use the native four-language `conf_manual1_*.cbg` resource, 1736×840, on both Metal and CoreGraphics. Destination (92,180) is a provisional centered placement, not reverse-engineered PC position. The PC keyboard/mouse/controller guide is original reference artwork; not all listed inputs are implemented on iOS. The former custom touch guide was removed from the original settings manual page.
- Remove custom “尚未接入” text next to read-color option. That option remains disabled. Keep Stage 6 removal of Apply/Cancel intact.

## Earlier work rechecked
| Module | Verified basis | Remaining differences |
|---|---|---|
| Save/load | EXE fixed signatures, 5×4 grid, six pages, shared C++ slot tests | detail alignment, thumbnail offsets, dedicated bookmark page and touch confirmation |
| Music | EXE grid and transport signatures; 24/24/8 displayed rows | page art selection, composer/current track, animation, glow |
| Voice config | native face/slider atlas crops | PC absolute positions, original unlock conditions |
| Audio config | native `panel1` labels list eight rows | non-original master slider remains; system SE and BGM source absent; verify PC actual layout and functionality before changing |
| Text config | native labels, radio/language/sliders; console review reference | PC absolute positions, original help, read-color state disabled |
| Operation config | PC `panel4` includes skip mode, choice skip cancel, help, display mode, zoom | still uses iOS history-swipe toggle; needs a real original control implementation |
| Title | PC screenshot order only | exact screen coordinates, logo scale, highlight animation, no-save behavior |
| System, CG, history, archive | existing source not replaced in this build | not revalidated against PC screenshots in this round |

The console review at https://www.famitsu.com/news/202211/03280805.html confirms 120 saves for PS4/Switch, not PC coordinates. Historical preview pairs are static reconstructions, not original screenshots. Do not treat asset verification as full UI parity.

## Tests run
- PCFrontendLayout, PCFrontendSprites, SettingsMath: freshly built with assertions enabled, passed.
- Runtime API integration: freshly built Release test executable, passed (includes new title action order check).
- RealUIAtlasTests compiled directly: 192 image decode checks, 1142 nonempty crop checks, passed.
- PC signatures and settings pointers: see validation-v033-stage8.
- Xcode/Metal/iOS device build and actual UI behavior not tested. No game executable or commercial assets shipped in the source ZIP.



---

## Original file: `V033-STAGE9.md`

# v0.33 Stage 9 (Build 340) — audio config and retrospective review

## Changes
- Removed port-only master control from the settings UI, normalization defaults, reset list and media gain path. Legacy master percentage is folded into BGM/voice/SE/movie values on normalization (round-to-nearest percentage point). Normalized settings do not contain `master`, so it is not applied twice. Existing actor volumes, mute and BGM ducking remain. A downgraded build may no longer show the old master value after a new save.
- PC `panel1_*.cbg` includes eight native labels. Display these in their atlas order. Four working volume rows use original small/large endpoints, native unfilled rail/focus state, the bounded knob range and consistent hit bounds; no custom percent text. Radio controls and row separators use the existing native assets. Both Metal and CoreGraphics branches changed. Rows 3 and 7 (system SE and BGM source) only display their native labels, no fake working controls. Audio resources beyond the supplied image HFA, exact PC playback mapping and an independent UI audio path are not yet verified. Do not interpret this build as complete PC audio settings.
- Eight-row screen positions are provisional port choices using the existing text-page row spacing. The PC label order is an asset fact, not proof of the exact PC screen geometry. The original restore-defaults control stays centered, and the iOS back hint stays top-right; Apply/Cancel remain removed.

## Earlier UI audit
- Title: public PC player screenshot at https://i.imgur.com/2QGjs03.jpg (https://www.vogons.org/viewtopic.php?t=97856) supports Continue/Start/Search for bookmark/Config/Extra/Exit ordering with an existing resume save. No new evidence for exact logo/menu coordinates or empty-state layout. Keep stage 8 order fix; do not infer exact placement from the port preview.
- Save/load: previous 20-cell grid and six ordinary pages retained. Re-ran shared signature tests (14 checks including music grid and save cell/detail parameters); no newly verified complete PC frame. Detail panel placement, custom confirmation and bookmark page remain provisional.
- Music: re-ran fourteen transport and pagination signature checks, plus the shared grid checks. Keep 24/24/8 display distribution. Page art, current title/artist, glow and touch return still need original comparison.
- Text: compare against Famitsu PS4/Switch screenshot https://www.famitsu.com/images/000/280/805/y_635a9c3e44c69.jpg; not a Steam screenshot. No Apply/Cancel, native sliders and language art. Read-color option disabled; PC absolute positions not confirmed.
- Voice: stage 4/6 native portraits and rail retained; original unlock policy, actor mapping and PC coordinates unresolved. Manual uses PC artwork but the physical controls displayed are not all implemented on iOS.
- Operation page, CG, history, system menu, archive, tea and fonts were not reimplemented in this stage. The available screenshots are insufficient to certify these modules. PCGamingWiki has an audio section but its screenshots were not accessible during this check.
- The comparison gallery is separate from the source archive, using the user's own extracted native game art. Prior preview pairs are static approximations, not screenshots of an executed port or PC. New audio preview shows demonstration values folded from the prior master slider example.

## Validation
- Fresh C++ builds with assertions enabled: PCFrontendLayout, PCFrontendSprites, SettingsMath passed, including all 10,201 master/channel combinations and audio slider roundtrips and hit bounds.
- Re-ran 14 shared PC signatures, 14 music control signatures, 120 config asset pointers against the uploaded unpacked EXE: passed.
- Re-ran stage 8 real-atlas executable (test source and crop parameters unchanged): 192 decoded images, 1142 nonempty bounded crops. Re-ran stage 8 runtime integration executable; passed; runtime tree unchanged. These are host tests, not Objective-C++ or GPU build verification.
- No Xcode or iOS device available. Actual audio output, Objective-C++ compilation, and touch behavior not verified. Source archive does not include original game EXE/HFA or IPA.



---

## Original file: `V033-STAGE10.md`

# v0.33 Stage 10 — Build 341

## CG gallery correction
- 21 pages, 401 valid group cells (20 per page on pages 1–20, one on page 21), not 420. Verified from the supplied unpacked PC EXE, RVA 0x20D628; count uses at 0x1FA4B/0x1FA60.
- Grid coordinates from PC initializer RVA 0x4240 and offset animation paths 0x22DCB, 0x2314B, 0x2379B: x=50+360*column, y=170+216*row. Drawing anchors treated provisionally as upper-left. 344x197 card size and locked atlas crop (8,8,344,197) based on knife, not independently confirmed PC crop.
- PC CG initialization references BG_load.cbg, rather than bg_backlog.cbg. Corrected both Metal and CPU fallback. Only valid cells draw and accept taps. Existing page controls moved above grid to avoid overlap, provisional touch layout, not PC placement evidence. Existing custom return retained pending original mapping.
- Identified kusa1/kusa2, cg_cursol and guide assets but did not guess their placement or animation. CG unlock semantics and full-screen transitions not reworked. Runtime unchanged. Earlier modifications retained. System SE and BGM source still unresolved.

## Evidence and tests
See validation-v033-stage10/verify_pc_gallery.py and pc_gallery.txt (supplied unpacked PC executable SHA256 recorded). Fresh host PCFrontendLayout, PCFrontendSprites and ExtraFrontend tests passed. RealUIAtlas: 192 decode checks (including reused assets), 1146 bounded nonempty crops. Existing Runtime API test executable rerun successfully; runtime source unchanged. No Apple SDK/Xcode or device validation.

## Visual review
Searched PC Steam community/store and web image references; no verified PC CG menu capture located this round. Static comparison previews use real HFA assets and approximate rendering. Locked demo state. Not game screenshots. Prior title/save/music/text/audio/voice comparisons carried forward unchanged from Stage 9, not newly rendered or revalidated against PC captures. Title reference: https://www.vogons.org/viewtopic.php?t=97856 ; settings reference (console remaster): https://www.famitsu.com/images/000/280/805/y_635a9c3e44c69.jpg . Prior previews do not establish full original fidelity.



---

## Original file: `V033-STAGE11.md`

# v0.33 Stage 11 — Build 342

## CG gallery focus and viewer behavior
- Preserve the Stage 10 PC-confirmed 401 groups, 21 pages, grid anchors and BG_load background. Re-ran the PC EXE checker against the supplied unpacked executable.
- Use original cg_cursol.cbg (336x189) for persistent focus, including locked tiles, on both Metal and CPU paths. Center inside the existing 344x197 card (provisional placement; not independently verified in PC drawing code). Black backing behind seen thumbnails follows the knife reference.
- Switch knife `knife/src/ui/witch/cg.rs` (wcg_grid_draw, wcg_variant, wcg_order and grid input): tap another valid tile to move focus; tap the focused unlocked tile to open. Locked tiles can receive focus but cannot open or change progress. Previous/next page wraps. Advancing beyond the final seen variant or before the first returns to the focused grid rather than wrapping within the viewer. These behavior changes are Switch-derived, not independently verified against PC input code.
- Add runtime `galleryAction focus` with generation, valid catalog ID and closed-viewer checks. Restore the focused page on re-entry if a focus is retained. On other pages select the first valid position visually. Bounds tightened from 420 to 401 in the catalog and frontend payload. Fixed async thumbnail indexing to use the actual item index rather than the potentially sparse cell index.
- Save format and unlock rules unchanged. No new buttons. Previous stages retained.

## Verification
- Fresh host C++ layout, sprite and extra frontend tests passed (assertions enabled).
- Fresh Release runtime static library built. The optimized runtime test translation unit build was interrupted by the environment (see runtime.txt). Recompiled test translation unit at -O0 against that newly built runtime; full regression suite passed, including new focus and variant-boundary checks (runtime_O0.txt).
- Re-ran Stage 10 atlas executable against local original HFA: 192 decode checks, 1146 bounded nonempty crops; unchanged asset list. Counts include repeated assets.
- No Xcode, Objective-C++ compilation, Metal/device or real PC input behavior testing. No IPA.

## Visual evidence
- New static comparison previews use existing Stage 10 composites plus the original cursor at the current code offset. They are not screenshots. Steam community screenshots (https://steamcommunity.com/app/2052410/screenshots/) and image search did not yield a verified PC CG menu capture. Exact cursor position, page control layout, return hint, crossfade, zoom/pan, decorations and guides remain unverified/not implemented. Do not infer PC fidelity from the Switch behavior.
- Earlier title/save/music/text/audio/voice comparisons are carried forward unchanged; not fresh screenshots or newly modified this stage. Original reference pages previously identified: https://www.vogons.org/viewtopic.php?t=97856 (PC title); https://www.famitsu.com/images/000/280/805/y_635a9c3e44c69.jpg (console settings, not Steam).



---

## Original file: `V033-STAGE12.md`

# Stage 12 / Build 343 — history UI resource pass

Changes to the existing iOS TextKit backlog only:
- Replace the bottom generic Back button with the localized original 04_02_help_*_2.cbg guide and a top-right touch target, on both Metal and CPU paths. Plain text fallback only if art is unavailable.
- Use actual scroll_bar.cbg rail and knob cells (0,0,44,944 and 44,8,28,152). Reserve the right 62 design pixels in the viewport, keep a viewport-pinned UIKit rail on top of either renderer, and map taps/drags to the scroll offset. Knob layout/position uses the Switch knife backlog.rs geometry as a guide, not PC-verified placement. Continuous variable-height TextKit groups retained.
- Use back_cursor.cbg for rewind and original voice_icon.cbg for replay/stop links. Remove duplicated inline action text when art loads and the extra global stop link. Group actions and revision payloads unchanged; stop remains available on the playing group. Rewind confirmation remains the existing UIKit alert. Inline icon placement is a touch adaptation, not original fixed-slot layout.
- PC unpacked EXE contains 17 verified resource-name strings (check_history_names.py); not proof of exact rendering calls or coordinates. Four localized quick-jump frame images decoded and tested but not integrated. The guide contains controller hints; not all controller input is implemented.

Validation: fresh host layout, sprite, HistoryFrontend tests passed. Fresh real UI atlas test: 206 image decode checks / 1157 nonempty bounded crops (repeated assets included). Runtime sources byte-identical to Stage 11; re-ran the existing Stage 11 test executable successfully (not a new build). No Xcode/Objective-C++ compile, Metal, or iPhone testing.

Visual evidence: searched Steam and PC screenshots, no verified PC backlog capture found. Static composites use decoded original assets and invented example sentences; text, row sizing, and icon placement are illustrative, not screenshots or an exact renderer output. Previous title/save/music/text/audio/voice/CG images carried forward unchanged for reference, not new comparisons with PC. Original PC fixed slots, selection panel, blur, exact coordinates, guide choice, CCIT font, quick-jump thumbnail and dialog remain to be verified/implemented. No commercial game data or executable included in source zip.



---

## Original file: `V033-STAGE13.md`

# v0.33 Stage 13 / Build 344

History rewind confirmation now uses an in-game UIKit overlay with the installed original dialog_win.cbg and localized dialog_btn_*.cbg instead of the platform UIAlertController. Yes / No labels and highlight cells are original atlas crops. No is visually selected initially; no action is triggered automatically. The overlay is modal, rejects duplicate answer taps, and rechecks the scene, revision and payload before invoking the existing rewind path. Missing artwork uses a readable localized fallback only. The original Quick Jump message key SYSMES_COMM_003 was verified in the supplied PC EXE TEXT/5 resource and is loaded from installed meta/language-messages.tsv (fallback is a port translation). This does not verify the PC dialog call-site. Dialog placement is adapted from knife witch/dialog.rs and objtab.rs, not PC-verified absolute coordinates. UIKit presentation is not Metal-composited. The original thumbnail tab, animations, fixed backlog panels and PC-exact coordinates are still pending; no thumbnail is fabricated. The runtime is unchanged. Host layout and history tests rebuilt and passed; real original HFA validated 211 decoded images and 1182 nonempty crops; existing runtime binary regression rerun and passed. Xcode/UIKit compilation and device testing are not available here. Historical screenshots are retained separately; no other UI has been changed in this stage.



---

## Original file: `V033-STAGE14.md`

# v0.33 Stage 14 / Build 345

Shared original-art UIKit confirmation now covers ordinary save overwrite, load, bookmark creation and loading, return to title, per-tab settings reset and history rewind. PC executable TEXT/5 independently verified 10 relevant original message keys (see validation). Four reset keys are PC setting descriptions reused as confirmation prompts, not confirmed PC dialog callsites. Empty slots save directly; occupied slots ask before overwrite; loads ask before acting. The existing slot page and selection remain under the dialog and cancellation is non-destructive. The save callback verifies epoch/scene and file attributes before acting; failed save retains the slot menu and previous thumbnail. Existing bookmark save/load storage is unchanged. Reset changes only supported values in the active tab after Yes; no apply/cancel footer returns. Original-art buttons use the existing four-language atlas resolver. All confirmations use the same 250 ms linear fade (15 frames at 60 Hz as a knife reference); input is blocked during fade and answer cannot repeat. The iOS touch remains a one-tap answer; PC precise placement, focus, hold, sound and animations are not independently verified. System dialogs for import/font/error reporting are intentionally unchanged. No fabricated actual historical thumbnail is added to the runtime.

Validation: five host tests rebuilt and passed, real HFA 211 image decode checks and 1182 nonempty crop checks, existing runtime regression binary rerun (runtime source identical). No Xcode SDK/device available, Objective-C++/UIKit changes are not compiled or device-tested. Preview compositions illustrate shared modal on earlier static background samples; not a live screenshot. The preview occupied slot is an example, not actual save data. Web search did not yield confirmed PC confirmation screenshot; source references: supplied EXE TEXT/5, supplied knife ui.rs and ui/witch/dialog.rs, https://www.vogons.org/viewtopic.php?t=97856 (title only). Earlier UI comparisons retained for reference; no new verification of those other layouts.



---

## Original file: `V033-STAGE15.md`

# v0.33 Stage 15 / Build 346

PC Steam remaster fidelity first. Search for platform-identified actual screenshots and use original assets and executable evidence; Switch knife is explicitly a secondary reference. Do not add replacement controls absent from the original. Earlier comparison images are historical, not newly captured device screenshots.

## Music
- MusicNative.h: 56 title/composer table rows at PC unpacked EXE RVA 0x57f620, stride 56. Native title/composer position constants (952,972), (832,932), title height 70, composer 500x56; see validation-v033-stage15/verify_music_native.py for exact binary checks. Anchors are not independently verified texture alignment or device measurements.
- Original state atlases replace invented track outline; display title/composer when playing, localized guide and touch return at top right replace self-drawn Back footer. Both drawing paths updated. Page counts 24/24/8 preserved. Third atlas group 536x656, first two 1072x1024. Missing assets retain fallback; locked tracks blank. Native animation and exact page atlas selection remain pending. Full-atlas caching may increase memory; profile on device.

## Tea time and archive
- Tea time uses original four-state assets and right-hand placement, from Switch knife reference rather than proven PC anchors: x1528, y526/638/750/872; right-edge clip, both themes. Save opens picker directly, no extra save/back panel; return transition still requires UIKit device testing.
- Archive scrolling now measures through last unlocked book index, not unlocked count, so gaps do not make later books unreachable. Existing Switch-derived geometry remains; no assertion of exact PC layout.

## Validation
Six portable C++ frontend tests rebuilt and passed (layout, sprites, archive shelf, extra frontend, history frontend, settings math). Tea time test: 109 checks. Real HFA: 279 actual decode operations, 2530 nonempty bounded crops across languages; repetitions included. Archive asset test: 69 images, 80 book-state crops. PC music verification: 56 rows, 4 position constants, 3 crop dimensions. Runtime directory unchanged vs Build 345; existing runtime regression executable rerun, not rebuilt. See validation-v033-stage15 logs. Xcode, Metal/UIKit runtime, memory profiling and iPhone testing not available. PC screenshots for music/archive/tea could not be independently identified; static preview compositions are not PC or device captures. Tea uses demo backgrounds; music sample unlock/play state. Old music comparison is Stage 3 historical preview. Historical title/save/settings/gallery/history/dialogs are unchanged this round.

No commercial HFA or EXE bundled. Prior source remains untouched.



---

## Original file: `V033-STAGE16.md`

# v0.33 Stage 16 / Build 347

Base: Stage 15 Build 346. All edits in a separate copy. No original commercial game data distributed with source. This stage changes title, Extra and save/load presentation and slot touch routing.

- Runtime title shares centered geometry with frontend, uses 480x84 cells with 88px pitch, blue default selection, and copyright art if available from prepared images or native image dimensions. PC EXE resource tables and instruction constants checked in `validation-v033-stage16/pc_title.txt`. Absolute positions, source insets and focus defaults are visual reconstruction / secondary reference, not recovered PC position constants.
- Extra draws its own original backdrop, logo and copyright, preventing old title menu showing under Extra once art is loaded. Both Metal and CoreGraphics paths changed; transition during resource loading not verified.
- Save/load removes the separate action button; a different slot selects, selected slot activates. Empty save proceeds as before; occupied save/load retain confirmation and file state checks. Empty load ignored. Original return hint crop and bookmark plate replace previous custom rectangles; direct single-bookmark behavior and placement are iOS adaptations, not full native bookmark page.
- 8 standalone C++ frontend groups rebuilt and passed; fresh Debug/O0 runtime rebuilt and tests passed, plus real HFA check 293 decodes / 2595 nonempty bounded cuts. Counts include repeated resources. No Apple SDK in this environment: Objective-C++/Metal/UIKit compile and device interactions remain unverified. No new system menu/CG transition implementation this stage.
- Comparison previews are static composites of actual assets and geometry, not device screenshots; old and new use synthetic empty-slot state and substitute dynamic font. Title comparison based on previously located player image https://i.imgur.com/2QGjs03.jpg and secondary knife title reference. Original image's exact pixel positions not measured.
- Continue matching PC reference, not adding unsupported controls, retaining settings immediate save and no bottom Apply/Cancel. Next: exact title animation, system menu omitted entries, bookmark page, CG transitions, audio channels and text rendering. Do not claim 1:1 until verified.



---

## Original file: `V033-STAGE17.md`

# Stage 17 / Build 348

- CG viewer: native-pixel fit capped at 1, zoom capped at 2, focal pinch, one-finger pan, double-tap reset, swipe at fit; bounded source crop and destination. Initial fade (~794 ms) and variant cross-fade (~476 ms) follow the Switch knife cg.rs reference, not verified PC timing. Back to grid remains immediate; native white backdrop and special composition cases are not implemented. GPU with UIKit fallback, request counter protects against stale image decodes. Image decode bound 4096 and 16M pixels; actual resolution/memory needs device validation. Reuse active frontend textures by identity across submissions to avoid repeated uploads when NSCache evicts them.
- CG grid: PC resource references to kusa1/kusa2 verified by stage 10 script; decoration positions from knife top-left coordinates converted to 1920x1080; unchanged PC grid positions, page counts and touch paging.
- iOS navigation: title-origin Extra submenus return to Extra on leaving gallery/music/archive, guarded by runtime epoch; story entry clears the return flag. No additional controls. Not device-tested.
- Bookmarks: preserve independent bookmark.whs; check size/modification time and file number (when available) before confirmed load; keep menu if save/load reports failure. Existing runtime format unchanged. No full PC bookmark page reconstructed.
- PC system menu: corrected localized table addresses and message pointer table; four tables, seven source rows and seven message IDs verify. Legacy full probe still fails anchor constant assertion; positions/animations not changed or re-certified. No new unsupported buttons.
- Tests: nine portable C++ groups compiled and executed, CGViewer covers 1125 geometry cases including letterbox area, 295 decoded HFA images, 2597 nonempty bounded crops. PC gallery probe passed; runtime source identical to Stage 16 and existing runtime test binary re-run passed. Objective-C++/Metal integration uncompiled (no Xcode/iOS SDK), no device test.
- Images: static composites of supplied UI art, viewer demonstrations use real title backgrounds (not story CG). Public Steam/SteamDB screenshots searched; no independently confirmed PC gallery menu screenshot located. Preserve older comparisons as historical, not new renderings. No proprietary executable/HFA included in source ZIP.



---

## Original file: `V033-STAGE18.md`

# v0.33 Stage 18 / Build 349

## Changes
- `ios/reference/check_pc_menu.py` now checks the supplied Steam 1.1 unpacked executable's four language resource tables, seven source rows and message IDs, nine RIP-relative float operands, and 25 machine instructions. Previous failing script archived under validation. This is a scoped menu probe, not proof of all native menu behaviour or a replacement for previous unrelated config evidence.
- System title motion now uses a provisional 1460 -> 1360 track (resting anchor 1360), inferred from verified endpoints. Existing dimming, conditional menu rows, and exit behaviour are port approximations; the independent bookmark menu row remains a port extension using native art. Archive/Exit are not wired. No exact PC capture was obtained.
- Save picker opens at the latest nonempty file by modification date (filesystem time, not original saved timestamp), Switch reference. Empty installations use slot 1. Uses a POSIX Gregorian timestamp, No.###, actual preview via CRC-checked read-only WOHSAVE2 reader. Serial NSOperationQueue with current overlay/items and filesystem identity checks; stale result is discarded. The original game text is loaded from installed metadata using SYSMES_SAVE_034 (no data) and SYSMES_SAVE_030 (corrupt file), with localized fallback. Does not infer chapter names. The detail layout uses Switch reference; exact PC text positions and typography remain unverified. Existing thumbnail format remains unchanged.
- Save/load identity rechecked after confirmation; failed loads preserve the slot overlay. Bookmark and ordinary save formats remain unchanged. Runtime core unchanged byte-for-byte.
- Settings instantaneous application retained; no Apply/Cancel footer reintroduced. No new fake audio or history controls. System audio channel, BGM source selection, historical thumbnails and native bookmark page remain incomplete.

## Tests
Ten frontend test binaries recompiled with g++ -std=c++17 -O2. SavePreviewTests linked with runtime/save_store.cpp and passed six checks. RealUIAtlasTests: 295 decode checks and 2597 nonempty bounded crops. Runtime source unchanged vs Build 348; reran existing runtime integration binary through ctest, passed. New SavePreview test registered in root CMake; new root CMake registration itself not built here. UIKit/Metal and Xcode iOS SDK not available; no iPhone build or device test.

## Previews
Real local HFA assets composited offline. All dates and text in the demo are synthetic fixture data, not actual game dialogue; test preview generated by reading a newly written test .whs via the same portable reader. Menu background is a title-screen stand-in, not gameplay. No game archives, executable, original screenshots, game fonts or decoded art are in the source archive. Previous comparison archive included in separate visual archive, clearly labeled historical. Preview generator under validation accepts local decoded assets and sample text. The screenshots illustrate layouts, not real device output.



---

## Original file: `V033-STAGE19.md`

# Stage 19 / Build 350 — language consistency

- First launch already defaulted to Simplified Chinese (zh-Hans) in Build 349. Keep it explicit and preserve valid stored indices. Invalid, fractional or nonnumeric preferences fall back to Simplified Chinese rather than indexing outside the array or implicitly choosing English. Existing four-language index order is unchanged.
- Central locale mapping checks against runtime suffix mapping. A language request persists only when the runtime confirms that locale. A deferred request is cancelled by re-requesting the active locale; the settings arrow and art stay on the active language. The user can retry at an idle scene. No new visible controls. Failure is logged and announced to accessibility, not shown in a new in-game modal.
- Runtime missing/mismatched/unavailable locale failures become nonfatal notices instead of a sticky runtime error; pending failed requests are cleared. Existing unrelated runtime errors are not reset. Locale switch uses the existing paragraph/history remapping and resource migration path. Original save schema and instant settings behavior retained.
- Overlay refresh preserves its actual style; settings exit rebuilds localized system-menu items only if language changed. Four-language fallback labels improved in settings, save picker and Extra. Existing original localized art and geometric anchors retained. Some launcher/debug strings, generic fallback captions and original English logo subtitle remain unchanged. No claim of exhaustive localization.
- The title comparison is a fresh offline composition from four real PC atlas variants; previous text-settings image is explicitly historical reference. Neither is a device screenshot. No new title layout modification. No commercial resource files bundled in source archive.

## Validation
- Recompiled the changed runtime translation unit with g++ C++17 -O0; other runtime files verified identical to the existing Build 349/Stage 15 build before linking the unchanged objects. Linked and ran existing full integration test object against new runtime. New synthetic language test covers zh-Hans startup, four locale switches, localized asset names, missing and wrong-row-count tables, unsupported locale, retry, and English-to-Chinese live dialogue/history. Initial fixture omitted required image dimensions and failed; fixed fixture then passed. Test inputs are synthetic.
- Eleven portable frontend test programs recompiled with g++ -O2; all passed. Real HFA recompiled validation: 295 image decodes and 2597 nonempty bounded crops. UIKit/Metal, actual NSUserDefaults persistence, iOS input/animation, and Xcode build not tested here. No iPhone IPA produced.
- PC store confirms language support; no independently verified Simplified Chinese Steam title/settings screenshot found this round. A search result was a 2012 PC UI, excluded rather than treated as remaster evidence.
- Other planned work (system audio/BGM source, history thumbnails, fonts, exact UI positions) remains outstanding.



---

## Original file: `V033-STAGE20.md`

# Stage 20 / Build 351 — font pipeline and locale consistency

## Production changes
- A shared language-aware CoreText/UIKit fallback is used for save details, textual menu labels, confirmation windows and history/ruby. Original menu artwork is unchanged. Locale and font revision are included in raster-label cache keys; overlay language follows the settings/game locale. A locale change invalidates history text. Imported-font refresh requests scene/menu redraw. Invalid or absent language defaults to zh-Hans within the four supported iOS locales.
- Reject a font registration failure if CoreText is resolving a different font with the same PostScript name. A repeated registration is accepted only when the registered font URL matches the requested local file. A TTC still uses its first descriptor. No new in-game UI.
- Nonfinite audio gain envelopes now return zero instead of forwarding NaN/infinity to audio gain. No system-sound or alternate-BGM controls have been falsely enabled.
- Build number 351. Runtime core sources byte-identical to Build 350; save format unchanged. Simplified Chinese remains the first-launch default. Previously removed Apply and Cancel settings buttons remain absent.

## Original bitmap font research (host-side foundation, not live renderer)
- `NativeFontIndex.h` parses the decoded CCIT index with UTF-8 scalar validation, glyph-index uniqueness, bounded record counts, optional 20-byte page/x/y/w/h rectangles, and bounds checks. `cell` and `outline` support the reference normal grid (14x7 cells of 73px per 1024px page, second layer at y+512). These are validated on the available Simplified Chinese reference assets, not a claim about all engine font modes.
- `NativeFontAtlas.h` implements an isolated palette normalization for the observed PC reference font pages (MZP kind 1/depth 1, 1024x1024 single tile). Existing generic MZP decoder does not swizzle depth 1, resulting in incorrect opaque backgrounds in these font samples. Reorder 8-entry groups within each 32-entry palette block in a private copy before using the existing decoder. Other game artwork and the runtime codec remain untouched.
- Reference source is the locally supplied WoH_CHS reverse-engineering tree, `unpack/data00100`; its CCIT files and font pages were inspected, but the user's complete Steam data00100.hfa is not available here for independent provenance verification. The standalone game data00000.hfa contains 1094 image assets (571 MZP, 523 CBG), no audio files or font tables. No font files, game archives or executable included in source package.
- Original live font size, baseline, letter advances, punctuation/line breaks, style selection, and CoreText/Metal composition still need engine verification. Current gameplay continues using the existing CoreText path, with the locale/fallback fixes above. No claim that the original bitmap font is active in Build 351.

## Reproduce host checks
From source root, with the locally owned unpacked reference data directory supplied separately:

```
g++ -std=c++17 -O2 -Iruntime ios/NativeFontIndexTests.cpp runtime/asset_codecs.cpp -o /tmp/font-index-test
/tmp/font-index-test /path/to/unpacked/data00100
g++ -std=c++17 -O2 -Iios -Iruntime ios/reference/font_sample.cpp runtime/asset_codecs.cpp -o /tmp/font-sample
/tmp/font-sample /path/to/unpacked/data00100 /private/sample-output
```

- 16 decoded CCIT files, 14,203 character mappings, 4,793 explicit rectangles across four language sets. Synthetic truncated/invalid records rejected.
- 53 Chinese pages decoded with the new targeted palette correction; 4,976 Chinese glyph fill/outline bounds, 1,625 explicit Chinese rects and 5 title glyphs checked. Sample alpha pixels in the corrected fill/outline crops exactly match 53,290 alpha pixels in the local reference PNGs. First nonempty-only probe exposed the opaque-mask bug, so tests now require both transparent and nonzero alpha and outline coverage no smaller than the fill.
- 12 portable frontend test programs rebuilt and run, including native text parser/reveal reference (12 cases, 78 tokens, 540 ruby samples), audio settings math, and prior frontend modules. Existing Build 350 real-atlas binary rerun: 295 actual decoded images, 2597 nonempty bounded crops. Existing Build 350 runtime regression and language tests rerun (95 runtime files verified byte-identical). Logs in validation-v033-stage20.
- UIKit/CoreText/Metal code not compiled in this Linux environment: no Xcode/iOS SDK or real iPhone. The font sample is host-generated visual evidence, not a gameplay screenshot. The previously generated title and UI comparisons are historical and unchanged.
- Reference visual search: Steam simplified-Chinese store page confirms game release/language, but no independently confirmed Simplified Chinese PC text screenshot suitable for exact metrics was obtained. PS4 official review text screenshot is only a cross-platform style reference: https://blog.ja.playstation.com/2022/11/03/20221103-mahoyo/ . System audio, alternate BGM, actual historical thumbnails, exact original baseline/advance/rendering, and iOS integration remain open.



---

## Original file: `V033-STAGE21.md`

# Stage 21 / Build 352 — Chengkong text compatibility

## Usage
- Use a locally obtained **unremapped** `patches/data/woh_chs_fixed.txt` from the WoH_CHS project. Do not use `remapped.txt`, Windows DLL/EXE, or the remapped font replacement blobs. This implementation neither executes them nor includes translated game data.
- On first installation, optionally place that exact filename in the selected original Steam folder (or prepared folder) beside the main resources; the installer verifies it and preserves the pre-import simplified Chinese table. To import into an existing installation, on the title screen use the existing runner tools (two-finger long press), choose 澄空汉化, then 导入澄空文本. Select simplified Chinese for reading. The runner closes/reopens after successful replacement. Restore via 恢复导入前中文. This is a runner utility, not part of the original game's settings UI.
- This changes only `PreparedGame/text/script_text_zc.ctd`, uses an atomic write, and preserves `script_text_zc.official.bak` (the text present before the first import; not necessarily official if previously modified). Original HFA files, other locales, save format, and custom font preferences are unchanged. Existing user data is not copied into the distributed source. The restore action keeps its backup. File name and row counts cannot prove a patch version is correct or prove content is unremapped: obtain the actual pre-remapping Unicode text. The native app has not been tested on iOS yet.

## Evidence
Local user-provided WoH_CHS source: `patches/data/woh_chs_fixed.txt`; official reference `unpack/data00200/script_text_zc.ctd` decoded with the existing codec. Both have 24,134 physical records, valid UTF-8, no NUL; all 24,134 translated rows parse through the existing portable NativeText parser after caret normalization, without exceptions. Row count alone does not verify semantic line alignment. The original normal Simplified Chinese reference CCIT lacks 200 distinct BMP unified ideographs present 368 times in the translated table (U+4E00..U+9FFF only; official reference uses 3299 distinct ideographs, none absent). Therefore do not force original bitmap text rendering for translated text; retain CoreText and user-imported font priority. No new live bitmap font path added in this build. Custom fonts are not included.

## Validation
New portable C++ validation compiled and tested with synthetic malformed UTF-8, NUL, invalid CR, BOM, row length/row count and the real reference texts. Host parser/coverage checks are not visual, semantic or full-game tests. 95 Runtime files byte-identical to Build 351; existing Runtime and language tests rerun, as were twelve unchanged front-end binaries and real HFA atlas test. UIKit file picker, atomic import/restore, actual glyph fallback and gameplay need Xcode/iPhone verification. Only the local repository's text version has been inspected; newer binary-only Chengkong patches may differ. The original PC-specific UI changes, translated image patches, and custom remapped glyph atlases are not imported by this text-only feature. No original UI redesign this round. Historic screenshots remain unchanged. Source: https://github.com/kurikomoe/WoH_CHS .



---

## Original file: `V033-STAGE22.md`

# Build 353 / Stage 22 — optional bitmap rendering and Chengkong compatibility

## Production changes
- Simplified Chinese stays the default. Existing language, save and custom-font preferences remain unchanged. No original game settings or menus were redesigned. The previously removed Apply/Cancel controls remain absent.
- Build 352 added a text-only Chengkong import: use the locally obtained, **unremapped** `WoH_CHS/patches/data/woh_chs_fixed.txt`. At the title screen open the runner utilities (two-finger long press), choose 澄空汉化 and 导入澄空文本; alternatively place the exact file beside the resources at first install. Select Simplified Chinese to read. Restore through 恢复导入前中文. No Windows patch code is executed. The first original/pre-import table backup is retained; it is not necessarily official if the installation was modified before import. Import changes only `PreparedGame/text/script_text_zc.ctd` through an atomic write. Existing saves, archives, other locales and fonts are not overwritten.
- New import preflight runs the NativeText parser on each UTF-8 row after the same CR removal and caret normalization used for loading; invalid ruby/unsupported newline in ruby base fails before writing. Original Unicode bytes are preserved. The tool reports whether the current CTD differs from the saved pre-import backup (or the backup could not be read). Row count and parse success do not prove semantic alignment, version identity or that the file was never remapped.
- New optional native bitmap path is available under the existing title-screen runner utilities, 位图字体试验. **Off by default.** It applies only to Simplified Chinese, single ordinary BMP Han characters, no italic/ruby, no imported custom font, and no known differing/unreadable pre-import backup. All other cases remain on the existing CoreText path. A backup-less externally modified installation cannot be automatically recognized. On Chengkong use, leave the experiment disabled. This is a runner utility, not an extra original-game settings control.
- Reuses installed PackedAssets (no separate archive or font bundle). Reads normal `Font020001.ccit` and `FONT_zc_%03u.mzp` on demand; validates both fill and outline, converts alpha to inverse CG image masks. Missing or malformed resources and missing glyphs return to CoreText. Existing CoreText measured advances and line placement are retained, with an explicitly approximate square cell and baseline for the experimental path. Ruby, italic, Latin, punctuation and all other languages remain CoreText. No character mapping or text replacement in the renderer. 8 cached 1-MiB alpha pages, glyph mask NSCache cost target 12 MiB, cleared with renderer memory warning and resource changes. No actual iOS runtime timing or memory measurement.

## Validation performed
- Rebuilt portable bitmap test: 16 enable-policy combinations, single-glyph selection, inverse alpha and malformed bounds, missing index/page, eight-page bound, cache clear; 3313 ordinary Han masks accepted across 35 actual local reference pages. Five sample glyphs and their outline match 53,290 previously verified alpha values. Data source is user-supplied WoH_CHS reference data00100, not an independently authenticated Steam 1.1 font archive.
- Rebuilt Chengkong tests: synthetic malformed UTF-8, CR, NUL, excessive row, invalid ruby and multi-line ruby base; actual local official and Chengkong reference each 24,134 physical rows, all parse; original backup text also parses. Normal reference CCIT lacks 200 unique BMP Han characters in Chengkong (368 occurrences). No semantic alignment/full-game proof.
- 12 prior portable front-end test programs rebuilt and passed. Runtime files unchanged from Build 352; existing Runtime regression and four-locale test binaries rerun. Existing real-HFA UI atlas test rerun: 295 decodes, 2597 valid nonempty crops. Added bitmap CMake test registration. Results in validation-v033-stage22.
- Searched public Steam PC screenshot references and PlayStation remaster review; no independently verified Simplified Chinese PC text metrics were obtained. Preview is rendered from reference glyph masks and a Linux system font example, not a gameplay screenshot or a CoreText output. Prior UI images are historical and unchanged.
- No Xcode/iOS SDK here: Objective-C++/CoreGraphics integration, mask orientation, actual baseline/size, performance, real file picker and on-device rendering/import/restore are not compiled or tested. System audio, alternate BGM, historical thumbnails and full-game pass still pending. No game data, executable, translated text, raw font files or samples bundled in source. No IPA delivered.



---

## Original file: `V033-STAGE23.md`

# Build 354 / Stage 23 — text layout, reveal and Chengkong regression

Changes from Build 353:
- Portable layout now uses the Witch Switch reverse-engineered no-line-start/no-line-end character lists, with a conservative single closing-glyph overhang and opening-mark lookahead (only if the pair fits a fresh line). Explicit @o no-wrap still wins. This is not the original PC full line breaker, and not full English word wrapping.
- Skip empty ruby bases so zero-character layout entries cannot stop subsequent glyph rendering. Preserve measured token advances, scalar reveal order, original ruby offsets, current font and line-height settings. No new game settings controls.
- Track horizontal extents of ruby and overhanging/no-wrap tokens. Clip extents to the 1920-wide canvas rather than clipping all ruby to the nominal column. Extremely large ruby coordinates cannot enlarge the horizontal/top clip beyond the canvas. Does not implement collision resolution or vertical bottom overhang.
- Scene text texture cache key includes font revision and experimental bitmap preference. All existing custom font, CoreText fallback and Chengkong policy unchanged. Original bitmap experiment remains off by default. No changes to CTD bytes, backups, saved data or language policy.

Evidence: local knife `knife-core/src/kinsoku.rs` WITCH rules and `knife/src/text.rs` wrapping comments; PC English Steam screenshot (https://steamdb.info/app/2052410/screenshots/) and Japanese PS4 demo review (https://blog.ja.playstation.com/2022/11/03/20221103-mahoyo/) demonstrate NVL text and prior text opacity, not PC Chinese exact metrics. No independently verified PC Chinese metrics found; no change to font size, baseline, line spacing or runtime coordinates.

Validation: native text tests with prior Java fixture, new punctuation/ruby clip/empty-base tests; TextCorpusLayoutTests using local unbundled official and Chengkong CTD references, 24134 physical records each, normalizing via runtime functions. Synthetic uniform advance (not CoreText), runtime visibleLength parity on each row, positive nonoverlapping glyph intervals, all ruby reveal states, finite bounded clip. Rebuilt 11 other portable front-end suites, UI atlas, Chengkong validation; reran unchanged runtime and language binaries after diff. See validation-v033-stage23. Layout diagram is generated from actual old/new C++ positions with synthetic texts and Linux font; not a gameplay screenshot. Earlier UI comparisons retained. No Xcode SDK; Objective-C++ integration, actual text appearance, texture caching, on-device import and end-to-end gameplay unverified. No runtime effects, audio, or history thumbnails changed this stage. No commercial archives, executable, font files, or translation included.



---

## Original file: `V033-STAGE24.md`

# Build 355 / Stage 24 — fractional glyph fade, ruby and compatibility

## Changes
- Runtime Reveal retains the existing completed Unicode scalar count and publishes the next scalar's fractional opacity as `nextGlyphAlpha8` (0..254 during ordinary progression, zero when complete). Timing, scheduler, skip, advance, pause, language remap, storage format and automatic delay contracts are unchanged. No new game settings controls.
- iOS NativeTextRenderer draws the complete prefix as before, then draws at most one extra scalar and the newly eligible ruby scalars with fractional opacity. Base/edge composite fades once through a transparency layer; optional bitmap and custom font paths remain governed by the existing policy. Missing snapshot field defaults to zero for older Runtime snapshots. Scroll includes a partially visible glyph, cursor still waits until completed input. Multi-scalar shaped runs are measured by prefix rather than a verified PC font position; exact shaping/baseline and 8-bit alpha conversion are not verified against PC.
- Android shared Runtime compatibility predicate treats `nextGlyphAlpha8` as a transient reveal field, not a different page. Android drawing itself unchanged; JUnit test fixture extended, Android build/test not executed here.
- No changes to Chengkong import, reference CTD, backups, font priority, saves or game menus. Default Simplified Chinese retained. Experimental bitmap mode remains off by default.

## Evidence and limits
Switch Witch reference: local knife `knife/src/game.rs` lines 1515–1521 (continuous reveal rate) and 5857–5866 (`clamp(revealed - order, 0, 1)` multiplied by slot opacity). Existing proportional ruby reveal retained; this is an adaptation, not a claim of native PC timing or per-ruby fade. PC store/screenshot reference https://steamdb.info/app/2052410/screenshots/ shows old/new text brightness on a page, not individual fade timings. Static screenshots cannot confirm this animation. No independent PC Chinese video frame measurements or on-device UIKit/Metal run. New fade causes more text texture updates at slow speeds; performance unverified. No new scene transitions, shake, audio, history thumbnail or read-message fade-out implementation. Existing 0.45 old text opacity retained; Switch reference read fade differs and needs separate verification.

## Validation
- Changed runtime_api.cpp and text.cpp rebuilt with g++ C++17 O0. 63 Runtime source files compared with Stage 16; only runtime_api.cpp/text.cpp/text.h differ. Linked unchanged prebuilt library and VM objects. Recompiled full synthetic runtime integration test with new fractional snapshot, pause/resume, manual finish, skip assertions; PASS. Initial test compile omitted -Iruntime; retry passed. Full suite includes existing transitions, motion, scale and effects; this is regression coverage, not new effect implementation.
- Rebuilt portable text and NativeText test suites: 17,100 fractional base/ruby combinations and existing 12 Java parser cases, 78 tokens, 540 ruby states passed. Rebuilt corpus test against private official and unremapped Chengkong references: 24,134 rows each, 512,533 and 535,235 fractional glyph states; 2,158 and 4,761 prior ruby states. Uniform synthetic layout advances, not iOS CoreText. No full gameplay test.
- Rebuilt four-language runtime synthetic fixture: PASS. Ran 11 unchanged frontend test binaries and unchanged real HFA test after comparing iOS source files. 295 decode calls, 2,597 nonempty bounded crops passed. No Xcode SDK, no IPA and no iPhone validation. Android test fixture modified but not executed.
- Preview code uses synthetic text and exact C++ fractional progress, uniform layout and Linux fonts. It is an explanatory diagram, not game screenshot. Previously generated UI images retained. No commercial resources, font files, executable or translations distributed in source archive.



---

## Original file: `V033-STAGE25.md`

# Build 356 / Stage 25 — read-message fade and manual cursor visibility

## Actual changes
- Runtime `ReadFade` is a transient, per-contiguous-range animation. When existing `activeTextStart()` advances, the previously current range begins at alpha 255 and converges to 100 in 500 logical ms. Multiple pending ranges can fade independently; completed ranges are removed. Inline runs sharing the existing active boundary do not trigger an extra fade. Snapshot adds `readFadeBase8` and `readFades`; iOS uses them for old text, outline and ruby composition, while older snapshots keep their legacy 0.45 old-text alpha. Android presentation receives these fields too (Java source only, not built here).
- Fade ticks only during visible gameplay (not history, hidden text or movie); pause and asset-prepare barriers use the existing scheduler. A read fade can keep 16 ms scheduling alive after typewriter reveal ends. Fast skip and instant text speed settle old text immediately. Title, clear, load, language remap and rewind discard transient spans. No save schema changes; restored old text is stable at the new target opacity. Existing current-message grouping remains unchanged, not a new reconstruction of all native message-slot semantics.
- Manual input cursor no longer appears during auto or skip, and returns when manual reading is active and reveal is complete. Existing atlas animation and layout are unchanged. No new game menu items or toggles. No changes to Chengkong import, backup, font priority, text parsing, data packs or default Chinese locale.

## Original evidence and decisions
- Local Switch knife `knife/src/game.rs`: `READ_ALPHA` at line 378, `step_read_fades` at 1405–1425, `read_fade_frames` at 5982–5990, `witch_icon_quads` at 5992 onwards. Witch uses 30 frames and 100/255 read opacity; cursor not drawn in auto. Screenshot source: SteamDB https://steamdb.info/app/2052410/screenshots/ (Steam store image `ss_b2092cf73bb185ce94d08ac375a6bb97521421b3.jpg`). Confirms contrast between old/new messages, not duration. No independent PC timing verification.
- Adaptation: continuous 500 ms at 60 Hz equivalent instead of exact frame/slot state; rounding to nearest byte, no separate fade toggle added. Instant text speed now settles fade immediately to preserve previous idle behavior. Initial full regression with animation at speed zero failed a raster-idle assertion because new visual work legitimately kept ticking; retry with instant speed settling and independent normal-speed fade tests passed. Switch has a separate fade-out setting; this design is not exact native equivalence. No second-bubble exception, content dim holding, @k slot grouping reconstruction, PC cursor position or cursor fade-in reimplementation. No new scene/motion/audio/history thumbnail code.
- Preview uses actual C++ alpha samples with fictional Chinese lines, Linux fonts and a plain backdrop. It holds the new line visible to isolate read fade, not a real gameplay frame. Prior UI comparison images remain historical, not re-rendered. No commercial game assets, executable, fonts or translation text added to the source package.

## Verification
- Newly compiled `tests/read_text_fade_tests.cpp`: 501 monotonic alpha samples and 25,551 partition cases, independent overlapping spans, reset and skip. Final recompiled full synthetic runtime integration test passed, including scheduling after reveal, pause, history, load, skip, instant mode, manual cursor/auto mode. Runtime API translation unit and integration test object rebuilt at O0; unchanged text and other library objects reused. Four-language fixture rebuilt and relinked with final runtime object; passed.
- Unchanged corpus test re-run on private official and Chengkong reference files: 24,134 rows each, 1,047,768 fractional glyph states. Existing 12 frontend tests rerun (11 portable module tests + NativeText), real HFA atlas test rerun (295 decode calls, 2,597 nonempty crops). Unchanged test binaries reused for these tests after comparing source. No claim of full script execution or new audio/scene implementation.
- iOS Objective-C++ and Android Java source changes were not compiled on target platforms. No Xcode SDK, IPA, device timing, performance profiling or complete gameplay run. Per-frame alpha can increase text texture churn; needs device testing. See `validation-v033-stage25/` for logs and preview reproduction.



---

## Original file: `V033-STAGE26.md`

# Build 357 / Stage 26 — original reading indicators

## Actual changes
- Use the PC HFA `lineBreak_a.cbg` (900×124) and `pageBreak_a.cbg` (1200×120) independently. Each has 40 cells, 20 per row. The line cells are 45×45 in row 0 and 45×44 in row 1 (y=56); the page cells are 60×45 (y=0/50). The old line-only path sampled 45×56 including unused padding. Preserve font-relative placement, correct display aspect, isolate UV bounds, and reserve extra page-icon width for clipping. Missing images retain the existing static fallback.
- Add `cursorPage` to the runtime text snapshot based on the latest known history row's existing native page flag. No save format change. This is an approximation of the original page-mode/window-type rules, not a PC-proven reconstruction. The current line/page icon's exact position/size is also not confirmed. Android ignores the additional JSON field; its renderer is unchanged.
- iOS presentation-only `ReadingCursor::Clock` uses 40 frames / 3 reference ticks per image, max 2 ticks per display update, and opacity increases by 0.006 per ms (about 167 ms). Reset on eligibility/paragraph/language/epoch change; pause freezes the clock without a wall-clock jump. Include frame and alpha in render reuse signature. No extra runtime timer or new game controls. Old transition capture still uses its existing stationary-cursor approximation (frame 0, full icon opacity). No modification of existing motion/scale/shake/transition calculation.
- Default simplified Chinese, Chengkong import, custom font priority, experimental bitmap font, text reveal and read fade, ordinary saves and bookmarks remain unchanged.

## Original evidence
- Local Switch knife `knife/src/game.rs` lines 1397–1402 and 5992–6025: source for the two kinds, frame geometry and timing. PC local HFA independently decodes both named resources; 80 individual frames checked for nonempty alpha and bounds. Exact strings not found in the unpacked EXE using case-sensitive byte search; this round does not claim PC reverse-engineered timing or cursor type selection.
- Steam screenshot reference https://steamdb.info/app/2052410/screenshots/ (`ss_b2092cf73bb185ce94d08ac375a6bb97521421b3.jpg`) shows a blue book cursor, but does not establish timing or Chinese absolute coordinates. Search also found official PS4 screenshot with old/new text contrast. No newly confirmed PC simplified Chinese timing reference.
- `preview-cursor.py` builds a static comparison from the actual HFA cells with fictional Chinese lines and Linux system fonts; not a device screenshot, text positioning is illustrative. No game resources, fonts, executable or translation are bundled in the source archive.

## Tests
- New cursor C++ test: 8,000 bounded cell lookups (repeated frames), fade, suspend/resume, reset, capped frame progression, rollback. Recompiled native text test including extra page-icon clip width.
- Runtime source and synthetic API integration tests recompiled and relinked with unchanged library objects; full test passed, including new line/page snapshot case and existing motion/scale/transition/shake cases. First test compile missed `-Iruntime`; corrected and passed. Four-language test rebuilt and passed.
- Real HFA: 297 actual decode calls, 2677 nonempty crops. The line/page atlas contributes 80 new crops. Re-ran eleven unchanged previous frontend binaries; native text newly compiled. Two reference text variants were tested: official reference dump trailing 4 NUL padding bytes stripped, and Chengkong `patches/data/woh_chs_fixed.txt` (24,134 each, 1,047,768 glyph fade states). Tools variant also passed with two fewer glyph states. Initial untrimmed reference produced an extra NUL row, not a renderer failure.
- iOS ObjC++ / Metal not built or run, no IPA or full script playthrough. No new history screenshot, system audio or special effect implementation; isolated history replay is still the existing path. Device performance and UI comparison remain unverified.



---

## Original file: `V033-STAGE27.md`

# Build 358 / Stage 27 — original reading-mode indicators and save thumbnail integrity

## Actual changes
- Use actual PC HFA `mode_disp.cbg` (432×80) and `mode_ring_0.cbg` (176×176) for auto and skip. No newly drawn game UI. Confirm all five 78×78 cells and both 176×176 rings are nonempty; ring 1 (rewind) not yet wired. Rendering anchor and scale are mapped from local Switch knife `ui/witch/modepnl.rs` / `objs.rs` (640×448 to 1920×1080); these are not PC-verified absolute coordinates. Rotation, grow-in, 20 reference frames fade-in/out, auto 120+60 reference frames, 60% skip arrow alpha follow that reference. Runtime exposes auto/skip booleans only; use speed 2 as visual approximation for the skip ring, do not modify Runtime timing or treat skip as identical to PC read-only fast forward. Both flags can coexist as before.
- Independent presentation clock freezes on menus/settings/app pause; elapsed frames capped at 2 after stalls. Clear on scene exit, choice, movie, active input region, errors and epoch change. Render in final display pass before menu overlays, excluding it from save thumbnails. Reuse quiet completed input surfaces only when same snapshot/cursor and no transition/movie/wave/noise/particle dictionary, otherwise redraw as before. Nonfatal missing art. No new game menu buttons. Current mode-panel entry remains runner tools; the native top panel, next/previous scene, rewind ring and quick save/load behavior are not implemented this round.
- Save thumbnail guard: require completed nonbusy surface, play/teatime, exact identity and visual field match (15 fields), no transition/movie. Nonvisual pause/notice/version changes are ignored. If unavailable, normal save still succeeds; old preview is removed only on successful save by existing logic, so no false historical image. This conservative guard can omit otherwise usable thumbnails if a GPU frame is still in flight. Historical rewind thumbnails still not implemented; no fake previews.
- Runtime, save format, Android, Chinese translation import, text renderer and custom font priority unchanged. Default zh-Hans retained. No game art, fonts, executable or translation shipped in source.

## Evidence and limitations
- Local PC HFA independently decodes all 3 state images. Local knife `modepnl.rs` WSpin and wmode_draw provide timing/coordinates; `objs.rs` provides anchor conversion. Steam community user https://steamcommunity.com/app/2052410/discussions/0/603024176009251564/ reports auto mode is accessed through a tab at the top. Public Steam screenshots https://steamdb.info/app/2052410/screenshots/ do not verify the mode ring exact layout or animation. No independent PC active auto/skip screenshot or PC disassembly timing located in this round. No changes to existing motion/scale/shake or special effects.
- `validation-v033-stage27/preview-mode.cpp` exports actual state geometry; `preview-mode.py` renders original cells over illustrative background. All images are static illustrations, not device captures. No Xcode/Metal device build, IPA or full playthrough.

## Tests
- New ReadingModeTests: 8640 sprite states, timing, restart, skip, combined states, suspend/resume, rollback, invalid clocks and stall cap; 32 reuse combinations. CaptureFrameTests: 32 eligibility combinations and 15 identity fields. Objective-C++ integration is source-only and untested on Apple SDK.
- Rebuilt real HFA test: 300 decoded images, 2684 nonempty crops. Rebuilt eleven previous frontend tests plus ReadingCursor; unchanged NativeText binary rerun. Runtime sources identical to Build 357, reran its existing complete regression and language binary. Official and Chengkong reference text corpus rerun: 24134 each, 1047768 fractional glyph states. No full script playthrough.

