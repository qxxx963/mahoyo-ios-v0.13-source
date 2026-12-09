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
