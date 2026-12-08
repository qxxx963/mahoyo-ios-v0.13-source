# 魔法使之夜 iOS v0.33 · Stage 28 / Build 359

本包仅包含当前源码树。整理不改变游戏实现、Bundle ID、版本号或存档格式；不是新的功能版本，也不是已签名 IPA。

## 构建

- 目标：iOS 18.0+，ARM64，Metal；Bundle ID `org.mahoyo.port.ios.experimental`。
- Mac：安装完整 Xcode（包含 iPhoneOS SDK、Metal 工具）及 CMake，项目根目录执行 `bash scripts/build-ios-local.sh`。脚本需要联网获取构建依赖，默认关闭实验 JIT。
- 预期输出 `dist-ios/MahoyoIOS-preview-unsigned.ipa`，未签名，安装前需自行签名或使用适当的安装方式。
- GitHub Actions：将项目根目录文件（包括隐藏的 `.github`）提交并推送，在 Actions → `iOS runtime preview` → Run workflow 运行当前提交。建议首次关闭实验 JIT。若受账户计费/用量限制，须在 GitHub 侧解决。
- 更新前备份存档和游戏数据；不要卸载旧应用或清空容器。同一应用标识与原有容器有助于保留资源及存档，但签名方式/容器变化可能影响数据访问。

## 游戏资源及操作

- iOS 不包含 Steam 登录/下载；使用自己合法取得的 Steam 游戏目录（WoH.exe 与完整 HFA），或桌面工具准备的数据。源码包不附带商业游戏资源、字体或翻译文本。
- 剧情单指轻点推进；双指轻点打开或关闭系统菜单；双指长按约 0.55 秒打开运行器工具。
- 顶部轻点打开阅读栏，自动、按住跳过已读、快速存档、快速读档、当前语音重播已接入；前后场景跳转及持续回溯暂未启用。
- 普通存档 120 槽，6 页，每页 20 个；快速存档 `quick.whs` 与普通槽及旧书签 `bookmark.whs` 独立。已读追踪和历史画面缩略图仅为当前运行期间的实现。
- 澄空汉化：可在标题运行器工具内选择澄空汉化并导入本地未重编码的 `woh_chs_fixed.txt`，使用简体中文阅读；可恢复导入前的中文文本。不执行 Windows 补丁。详细限制参见 [开发笔记](docs/DEVELOPMENT-NOTES.md) 中 Stage 21 原始说明。
- 自定义字体可从运行器工具导入 TTF/OTF/TTC；原版位图字体与文字度量仍未完全还原。

## 版本状态与验证

- [最新开发说明](V033-STAGE28.md)：已接入功能、尚未完成事项与验证范围。
- `validation-v033-stage28/`：原包最新阶段的完整验证日志，含失败重试及最终成功记录；`runtime-final3.log` 为最终成功的 Runtime 回归记录。
- 主机测试和静态资源检查不等于 iOS 已编译、真机可用或全章节通关。当前尚无 Xcode、IPA 实际生成、Apple GPU 或真机验证结果。
- [历史开发笔记](docs/DEVELOPMENT-NOTES.md) 仅供逆向和维护参考，旧测试日志已清理。历史笔记内的部分旧路径不再存在。
- `research/` 保留旧阶段独有的逆向校验与预览工具（部分需原始本地资源及开发环境，不属于正式构建）。

## 目录

`ios/` iOS 原生前端；`runtime/` 共享 C++ 引擎；`android/` 上游 Android 工程；`tests/` 测试；`tools/` 资源工具；`data/` 配置；`dependencies/` 依赖；`scripts/` 构建与检查脚本；`.github/` CI；`licenses/` 第三方许可。
