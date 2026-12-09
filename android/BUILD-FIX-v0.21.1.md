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
