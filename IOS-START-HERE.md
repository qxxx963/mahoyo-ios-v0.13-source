# Mahoyo iOS v0.14.1 原始目录导入测试版

## 你现在怎么操作

1. 将本 ZIP 解压到你之前的 GitHub Desktop 仓库根目录，覆盖旧工程文件，保留 `.git`。提交并推送到 GitHub。
2. GitHub 网页 → Actions → `iOS runtime preview` → Run workflow。首次保持 JIT 关闭。下载成功构建中的 `ios-build-preview` → `MahoyoIOS-preview-unsigned.ipa`，按之前的方法签名并安装。
3. 打开 App，点击「导入」。直接选择手机中**已经存在的完整 Steam 1.1 游戏目录**，同一层必须含 `WoH.exe` 和 52 个 HFA 档案，例如 `data00000.hfa`。
4. 保持前台、不要删除原文件。应用将自动校验、生成引擎资源数据和提取原 MP4；成功后自动打开游戏。无需 Windows、Python、Java、FFmpeg、Steam 登录或下载。
5. 若出现导入错误，复制诊断并发送；若 Actions 构建失败，发送 artifact 中的 `configure.log`、`build.log`、`raw-install-build/Testing/Temporary/LastTest.log`（如有），不必重新传输游戏资源。

## 存储及兼容性

- 本轮仍复制 HFA 到应用沙盒（17.70 GB 左右，加视频、元数据及运行空间），不保证 APFS 零额外占用；不会删除源文件或覆盖旧安装。原 Ogg 音频在 HFA 内直接流式解码。
- 仅支持原项目明确固定的 Steam 1.1（build 13060638，EXE/HFA SHA-256 必须匹配）。完整文件不代表一定是此版本。
- 保留之前的 `MahoyoPrepared` 以及 `MahoyoMetadata` 分体导入兼容路径，电脑准备工具仅作可选后备。
- iOS 18、ARM64、Metal、原生 Ogg 和可选 JIT 不变。安装器不需要 JIT。

## 实际验证

用户确认 v0.13 已编译安装并启动，没有闪退。本次 v0.14.1 原始导入流程是新实现，尚未进行 Xcode/设备验证。Linux 合成 PE、CSV、HFA 测试通过，C++ 表生成器单独编译通过。Capstone 源码在当前环境无法联网获取，x86 访问器测试及完整链接尚未执行，已加入云端构建。缺少原版 EXE/HFA，无法验证实际表生成结果和完整安装。详见 `ios/v0.14.1-validation.txt`、`ios/README.md`。

不包含商业游戏资源，不执行 Windows 游戏程序。构建时需要联网获取固定提交的 Capstone 和固定版本的 Ogg/Vorbis 库；安装和游玩不依赖网络。
