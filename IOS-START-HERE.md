# Mahoyo iOS v0.14.3 引擎兼容测试版

## 安装步骤

1. 将 ZIP 解压覆盖到 GitHub Desktop 仓库根目录，保留 `.git`，提交并推送。
2. GitHub Actions → `iOS runtime preview` → Run workflow（首次关闭 JIT），成功后下载 `ios-build-preview` 内的未签名 IPA，按之前方式安装。
3. 在 iPhone 选择现有完整游戏目录（同一层 `WoH.steam.exe`、`WoH.exe` 和 52 个 HFA）。不必重命名文件，不必重新下载或进行电脑预处理。
4. 安装器优先检查 `WoH.steam.exe`，识别已验证的引擎格式，检查菜单与代码区域后再复制 HFA。原版 Steam 1.1 EXE 仍可走旧路径。
5. 如有新错误，点击复制诊断并发送。构建失败则发送 configure.log、build.log 或 raw-install-build 的 LastTest.log。

## 兼容范围及限制

- 已用用户上传的真实引擎验证 375 项菜单、10,821 条图像布局、8,372 条特效分发表及 28,141 帧边界。此文件已具备目标代码区域，因此不重复处理该区域。
- 支持上游固定哈希与本次验证的第二种完整文件哈希。不是任意版本通用支持；未知 EXE 仍拒绝。HFA 名称、大小、哈希校验未更改，因为尚未取得真实 HFA 来验证其他组合。
- 仍可能需要约 17.70 GB 额外沙盒存储，加视频和元数据。不删除源文件，不覆盖已安装资源及存档。
- 不包含用户上传的任何 EXE 或 HFA，不执行 Windows 程序。不登录或下载 Steam，不转码音频，不依赖 JIT。iOS 18+。
- 未在本轮执行 Xcode/真机编译与完整安装；Capstone 访问器与实际 HFA 联合生成仍待验证。可选本地回归测试见 ios/raw-install-tests/CMakeLists.txt，实际记录见 ios/v0.14.3-validation.txt。
