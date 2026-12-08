# 魔法使之夜 iOS v0.33 · Stage 28 / Build 370

本包为 Build 370 源码，新增侧边栏虚拟鼠标模式（[说明](BUILD370-VIRTUAL-MOUSE.md)）。继承 Build 369，新增茶会时序核验、快捷栏退场及确认框资源同步（[说明](BUILD369-PC-TEA-READING-DIALOG.md)）。继承 Build 368 的 PC 历史记录 500ms 淡变及 CG 合成、返回改进（[说明](BUILD368-PC-HISTORY-CG-MOTION.md)）。继承 Build 367 中依据 PC EXE 逆向的存读档卡片入场及翻页动画。详见 [Build 367 说明](BUILD367-PC-SAVE-MOTION.md)。继承 Build 366 的书库章节窗口分层动画和进入剧情黑场。继承 Build 365：新增独立右侧运行器工具栏，删除重复的游戏功能；继承 Build 364：依据两份 PC 录屏校准标题／阅览、书库、乐曲黑场过渡，以及图录进出场、翻页和设置交叉淡化，保留 Build 361 紧凑字号及 Build 360 双指返回。Bundle ID、游戏数据及存档格式不变；不是已签名 IPA。详见 [Build 364 说明](BUILD364-PC-MENU-CALIBRATION.md)。

## 构建

- 目标：iOS 18.0+，ARM64，Metal；Bundle ID `org.mahoyo.port.ios.experimental`。
- Mac：安装完整 Xcode（包含 iPhoneOS SDK、Metal 工具）及 CMake，项目根目录执行 `bash scripts/build-ios-local.sh`。脚本需要联网获取构建依赖，默认关闭实验 JIT。 Build 377 的上一场景预览同样默认关闭；仅供开发测试时可在 Mac 上运行 `WOH_SCENE_HISTORY_DIAGNOSTICS=ON bash scripts/build-ios-local.sh`。
- 预期输出 `dist-ios/MahoyoIOS-preview-unsigned.ipa`，未签名，安装前需自行签名或使用适当的安装方式。
- GitHub Actions：将项目根目录文件（包括隐藏的 `.github`）提交并推送，在 Actions → `iOS runtime preview` → Run workflow 运行当前提交。建议首次关闭实验 JIT。若受账户计费/用量限制，须在 GitHub 侧解决。
- 更新前备份存档和游戏数据；不要卸载旧应用或清空容器。同一应用标识与原有容器有助于保留资源及存档，但签名方式/容器变化可能影响数据访问。

## 游戏资源及操作

- iOS 不包含 Steam 登录/下载；使用自己合法取得的 Steam 游戏目录（WoH.exe 与完整 HFA），或桌面工具准备的数据。源码包不附带商业游戏资源、字体或翻译文本。
- 剧情单指轻点推进；双指轻点打开或关闭系统菜单；右侧 ‹ 或从该入口向左滑、双指长按约 0.55 秒打开运行器工具；点击 ×、外部遮罩、双指轻点或面板右滑关闭。原版菜单或动画、视频、选项界面活动时不允许打开工具。
- 顶部轻点打开阅读栏，自动、按住跳过已读、快速存档、快速读档、当前语音重播已接入；前后场景跳转及持续回溯暂未启用。
- 普通存档 120 槽，6 页，每页 20 个；快速存档 `quick.whs` 与普通槽及旧书签 `bookmark.whs` 独立。已读追踪和历史画面缩略图仅为当前运行期间的实现。
- 澄空汉化：可在标题运行器工具内选择澄空汉化并导入本地未重编码的 `woh_chs_fixed.txt`，使用简体中文阅读；可恢复导入前的中文文本。不执行 Windows 补丁。详细限制参见 [开发笔记](docs/DEVELOPMENT-NOTES.md) 中 Stage 21 原始说明。
- 自定义字体可从运行器工具导入 TTF/OTF/TTC；原版位图字体与文字度量仍未完全还原。

## 版本状态与验证

- [Build 365 修改说明](BUILD365-TOOLS-DRAWER.md)：侧栏与菜单互斥。
- [Build 364 修改说明](BUILD364-PC-MENU-CALIBRATION.md)：本次变更及测试；[Stage 28 历史说明](V033-STAGE28.md)：基础功能及限制。
- `validation-v033-stage28/`：原包最新阶段的完整验证日志，含失败重试及最终成功记录；`runtime-final3.log` 为最终成功的 Runtime 回归记录。
- 主机测试和静态资源检查不等于 iOS 已编译、真机可用或全章节通关。当前尚无 Xcode、IPA 实际生成、Apple GPU 或真机验证结果。
- [历史开发笔记](docs/DEVELOPMENT-NOTES.md) 仅供逆向和维护参考，旧测试日志已清理。历史笔记内的部分旧路径不再存在。
- `research/` 保留旧阶段独有的逆向校验与预览工具（部分需原始本地资源及开发环境，不属于正式构建）。

## 目录

`ios/` iOS 原生前端；`runtime/` 共享 C++ 引擎；`android/` 上游 Android 工程；`tests/` 测试；`tools/` 资源工具；`data/` 配置；`dependencies/` 依赖；`scripts/` 构建与检查脚本；`.github/` CI；`licenses/` 第三方许可。
