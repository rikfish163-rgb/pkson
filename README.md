# 字不听话（Unruly Words · v8.0.6）

周日，23:47。第六版又被退了回来。纸上写着「先改完第七版，再吃饭。」你能替他划掉几个字吗？

《字不听话》是一款可以用鼠标、单指触控或无障碍键盘玩完的中文 3D 叙事解谜游戏。它关心的是一件很小的事：我们常常把吃饭、休息、说一句想念，排在永远也做不完的事后面。

---

## 怎么玩

在标题页可选 **「三笔短笺」**、**「六关故事」** 或 **v8.0 五幕完整旅程**。右上角可静音或开启视觉拟音字幕，设置面板支持 `1.0x / 1.2x / 1.35x` 三档字号与原生家庭免催和解保护开关。点左上角「合上」回到标题。全程**纯离线运行，无需联网或账号**。

- **三笔短笺（P0 路演切片）**：适合现场投屏。按住划过虚线上的「改完第七版，再」，等句子收拢；一周后向下拉开冰箱折起的便签，认出自己第一笔留下的弯折；等到第 25 天清晨，在「爱你」前的方格里按住约 0.8 秒落笔成「我」。结尾可留在温暖房间，也可复制「我爱你」三个字。
- **六关故事与五幕主线**：完整保留并扩展汉字物理机关——快划斩断会再生的词根（`VERB_STRIKE`）、拖「我」越过钉住的「不」（`VERB_REORDER`）、撑开紧咬的字缝楔入句号（`VERB_WEDGE`）、拉框剥离磁吸客套话（`VERB_MARQUEE`）、围捕害羞逃逸的真心话（`VERB_CORRAL`）、按住落笔成「我」并按下桌上实体红色回车键（`VERB_IMPRINT`）。划改采用两段式显式提交（反向拖回 45% 可消退墨迹），全删、半删、保留原句或安静反扣手机均为平等合法的叙事出口，无好坏结局打分。
- **需要提示时**：点「提示」查看三阶非剧透指引，点「重试」重置当前节点入口检查点。

---

## v8.0.6 客户端架构概览

主工程位于 **`unruly_words/project.godot`**，基于 **Godot 4.8.stable** 构建，视口基准 `1280×720` 横屏（`stretch/mode="canvas_items"`, `stretch/aspect="expand"`），全平台统一 **`gl_compatibility`** 渲染底座（桌面端可选增强档由 `RenderTierManager` 调度），主书桌脚印 **`4.10m × 2.08m`**（顶面 `Y = 0.0`）。

### 1. 严格 3 个 `Node` Autoload 单例
1. **`EventBus`**（`res://scripts/core/event_bus.gd`）：纯信号路由总线，提供 14 个顶层跨层信号及 `RoomBridge` / `LedgerBridge` / `AudioBridge` 三桥分发，载荷深拷贝传递，零节点强引用缓存。
2. **`SoulLedger`**（`res://scripts/core/soul_ledger.gd`）：持久化与配置唯一入口，内部持有 `StateLedgerDomain`、`MetaCodexDomain`、`SettingsDomain`、`ConfigRegistry` 四个零 `Node` 依赖的纯 `RefCounted` 领域内核，同时完整保留 `SoulJournal` 兼容接口。
3. **`AudioDirector`**（`res://scripts/audio/audio_director.gd`）：`Master / BGM / Ambience / SFX / UI / Voice` 6 条音频总线 + 16 声道对象池 + 红光标五阶声学演化 + `visual_audio_cue` 无障碍静音视觉字幕，同时完整保留 `Sfx` 兼容接口。

### 2. 7 层模块化目录架构（`unruly_words/`）
1. **`scripts/core/`（核心协调与零泄漏生命周期）**：`AppRootV8` 顶层场景管理、`EventBus`、`SoulLedger`、`LifecycleGuard`（统一托管 `Tween` / `Timer` / `SubViewport` 确定性销毁）、`RenderTierManager`、`TileTextureBaker`。
2. **`scripts/domain/`（纯 `RefCounted` 领域层）**：`ConfigRegistry`、`TokenAlgebra`（确定性词块代数）、`StateLedgerDomain`（`schema_version: 3` 账本与 5 步硬删事务）、`MetaCodexDomain`、`SettingsDomain`、`SafetyGuardrails`（危机短路与家庭边界过滤），可脱离渲染树在无头模式下毫秒级单测。
3. **`scripts/world/`（四象限 3D 空间与局域视效）**：`4.10m × 2.08m` 书桌与四象限房间锚点、8 机位阻尼运镜、24 槽位 `.glb` 多态热切换（详见 [MODEL_SLOTS.md](unruly_words/assets/models/MODEL_SLOTS.md)），以及 `VfxCoordinator` 35ms 局域词块顿帧（严禁修改 `Engine.time_scale`）。
4. **`scripts/mechanics/`（词块棋盘与动词插件）**：`6` 大物理编辑动词（`VERB_STRIKE`、`VERB_REORDER`、`VERB_WEDGE`、`VERB_MARQUEE`、`VERB_CORRAL`、`VERB_IMPRINT`）× `8` 类物理障碍（`OBS_REGEN`、`OBS_BOLT`、`OBS_ELASTIC_SEAM`、`OBS_MAGNET_CLING`、`OBS_SHY_FLEE`、`OBS_OVERWRITE`、`OBS_PARTICLE_BARRIER`、`OBS_ORIGAMI_FLIP`）。
5. **`scripts/ui/`（纸面内联界面与无障碍）**：暖棉纸色板（`ArtPaletteTokens`）、`1.0x / 1.2x / 1.35x` 长辈大字自适应、活页手账抽屉、终幕双轨无水印 PNG 回执导出与 `DESK-XXXX` 离线蜡封分享码。
6. **`scripts/audio/`（动态声景与 Foley）**：6 总线 OGG-Only 混音、四象限物理材质拟音（木 / 瓷 / 纸 / 铜 / 玻璃）与静音等价视觉信号。
7. **`data/`（8 张静态 JSON 真相源）**：`chapters.json`、`levels.json`、`phrases_algebra.json`、`life_packs.json`、`conflict_arcs.json`、`props_catalog.json`、`audio_cues.json`、`localization_zh.json`。

### 3. 5 相光影 × 4 空间象限 × 22 可玩节点
- **5 相光影（Light Phases）**：`"night"`（静雨夜蓝 `#101E2E`）、`"lamp"`（琥珀台灯 `#FFB978`）、`"overcast"`（阴晴过渡米灰）、`"dusk"`（蜜橘黄昏 `#FFBA7A`）、`"morning"`（晨光青金 `#9FB4BA`），全链路字典 `.get()` 安全索引平滑过渡。
- **4 空间象限（Spatial Quadrants）**：
  - `"QUAD_DESK"`：主编辑书桌（句轨、活字块、红光标、大回车、小票机、邮戳、手账）；
  - `"QUAD_WINDOW"`：雨夜窗台（雨痕窗框、随日历舒展的绿植新芽、静音小闹钟、雾面雕花镜）；
  - `"QUAD_KITCHEN_CORNER"`：生活餐角（小冰箱磁贴、四态粗瓷面碗、草莓纸盒、保温外卖袋、温热陶瓷杯）；
  - `"QUAD_SHELF"`：记忆陈列架（四层实木架、橘白瓷猫、精装书堆、旧草稿纸盒、拍立得与折笺）。
- **22 可玩节点（Day 1 → Day 25 严格单调日历）**：`LVL_01`–`LVL_18`（18 个五幕主线关卡）+ `INT_01`–`INT_04`（4 个空间自由互动幕间），与 P0「三笔短笺」（`LVL_01 → INT_02 → LVL_17/18`）和「六关故事」（`LVL_02 / 03 / 07 / 08 / 13 / 17`）同源共驱。

### 4. 纯离线无联网与伦理安全边界
- **100% 纯离线零联网**：运行时 0% 生成式大模型调用，无任何 HTTP/WebSocket 请求与遥测埋点，Android 导出预设锁死 `permissions/internet=false`。复制操作仅向系统剪贴板写入「我爱你」，绝不读取剪贴板、不打开通讯录、不上传手账。
- **三文件本地隔离与 5 步物理零残留硬删**：
  - 仅在本地用户目录维护 `user://soul_state.json`（`schema_version: 3`，单向派生 `user://soul.md`）、`user://meta_codex.json`（跨周目图鉴，不含单局隐私原话）、`user://settings.json`。
  - 严禁持久化 `nudge_tier`、`model_inference`、`hesitation_ms`、`drag_back_count` 等行为揣测字段；损坏存档自动隔离为 `.corrupt` 备份，绝不静默清空。
  - 手账删页严格执行 **Commit-Before-Publish 5 步原子硬删**：在副本中级联清除归属 `source_entry_id` 的因果事实、回滚关联 3D 纪念物至中性初始态、清除回执记录并经 `.tmp` 原子重命名落盘成功后，才发布内存与场景回滚。
- **伦理护栏**：内置本地同步最高优 **Stage 0 `CrisisSafetyGate`**（命中极端危机词立即短路，严禁落盘，静默展示离线心理援助热线卡）；支持 `do_not_prompt_reconcile` 原生家庭免催和解硬过滤；将平和留白（`Route_Keep`）与伤害（`Tier D`）彻底解耦。

---

## 启动与本地数据位置

- **Linux x86-64** 运行 `./Wordshop.x86_64`；**Windows x64** 运行 `Wordshop.exe`；**Android** 横屏安装运行 `Wordshop.apk`。命令行附加 `--fullscreen -- --letter` 可全屏直达第一笔。
- 默认本地用户数据目录：
  - Linux：`~/.local/share/godot/app_userdata/字不听话`
  - Windows：`%APPDATA%/Godot/app_userdata/字不听话`

### 从源码运行

以下命令均在仓库根目录执行（需安装 **Godot 4.8.stable** 与 **Python 3**）：

```sh
godot --headless --path unruly_words --import
godot --path unruly_words
godot --path unruly_words -- --letter
```

更新游戏中文文案后，可基于原版 LXGW WenKai Regular 重新生成或校验子集字体：

```sh
python3 unruly_words/tools/subset_wordshop_font.py --check
python3 unruly_words/tools/subset_wordshop_font.py /path/to/LXGWWenKai-Regular.ttf
godot --headless --path unruly_words --import
```

---

## 质量门禁（L1–L4）、GPU 画廊、WCAG 审图与多端构建

### 1. L1 静态数据契约、字库与 24 `.glb` 资产校验

校验 8 张 JSON 配置表、22 节点单调日历、54 例词块代数、64 格正交路由、反说教/隐私黑名单、字库零缺字以及 24 个 `.glb` 槽位的包围盒与 `Y = 0.0` 落点：

```sh
python3 unruly_words/tools/validate_v8_data.py
python3 unruly_words/tools/subset_wordshop_font.py --check
python3 unruly_words/tools/blender/verify_24_glbs.py
python3 docs/game_design_v8/validate_v8_design.py
```

### 2. L2 Godot Headless 领域单测、端到端断言与零泄漏烟测

无头验证 `schema_version: 3` 账本与 5 步硬删、图鉴与设置域、`LifecycleGuard` 零 `ObjectDB/RID` 泄漏、54/54 词块代数、危机短路、静音视觉信号以及新旧架构兼容套件（自动启用 `memory_only` 模式，不污染本地玩家存档）：

```sh
godot --headless --path unruly_words --script res://tests/test_state_ledger_domain.gd
godot --headless --path unruly_words --script res://tests/test_meta_settings_domain.gd
godot --headless --path unruly_words --script res://tests/test_soul_ledger.gd
godot --headless --path unruly_words --script res://tests/test_lifecycle_core.gd
godot --headless --path unruly_words --script res://tests/test_mechanics_v8.gd
godot --headless --path unruly_words --script res://tests/test_v8_e2e_suite.gd
godot --headless --path unruly_words --script res://tests/test_rehearse_compat.gd
godot --headless --path unruly_words --quit-after 5 -- --smoke-test
```

### 3. L3 确定性输入回放与隔离目录落盘回归

驱动真实鼠标与单指触控事件流回放三笔短笺与六关故事，并在隔离临时目录中验证真实落盘与删页回滚：

```sh
godot --headless --path unruly_words --fixed-fps 60 res://tests/rehearse.tscn -- --rehearse
godot --headless --path unruly_words --fixed-fps 60 res://tests/rehearse.tscn -- --rehearse --touch
godot --headless --path unruly_words --fixed-fps 60 res://tests/rehearse.tscn -- --rehearse --six
godot --headless --path unruly_words --fixed-fps 60 res://tests/rehearse.tscn -- --rehearse --six --touch

# 开启图形显示后，在独立空目录验证真实写盘与手账硬删回滚
export XDG_DATA_HOME="$(mktemp -d)"
export WORDSHOP_TEST_DIR="$XDG_DATA_HOME/godot/app_userdata/字不听话"
godot --path unruly_words res://tests/rehearse.tscn -- --storage-test --six --touch
```

### 4. L4 GPU 14 帧画廊截屏与 WCAG 2.1 自动化视觉审计

在带 GPU 显示的环境下渲染并输出全部 **14 张 `1280×720` 标准画廊截图**（涵盖主标题、`night / lamp / overcast / dusk / morning` 5 光相、`QUAD_DESK / WINDOW / KITCHEN_CORNER / SHELF` 4 象限、`1.35x` 长辈大字棋盘、手账抽屉、终幕回执、双人拆蜡封）至 `build/v8_gallery/`，随后执行自动化 WCAG 2.1 对比度（AA `4.5:1` / 大字 `3.0:1`）、防黑/白死屏、亮度分位数与 HUD 遮挡率审计，生成总览接触表 `contact_sheet.png`：

```sh
# 1) 真机 GPU 截取 v8.0 14 帧标准画廊（另兼容旧版 8 帧：godot --path unruly_words -- --capture-shots）
godot --path unruly_words --script res://tools/capture_v8_gallery.gd

# 2) 运行 L4 WCAG 2.1 视觉审计并输出接触表与 JSON 报告
python3 unruly_words/tools/audit_screenshots_wcag.py \
  --dir build/v8_gallery \
  --out build/v8_gallery/contact_sheet.png \
  --json build/v8_gallery/wcag_report.json
```

### 5. `build_all_v8.sh` 一键全量校验与多端发布构建

使用 `unruly_words/tools/build_all_v8.sh` 可一键串联 L1 数据校验、字库零缺字检查、L2 无头单测与烟测，并导出 Linux（`Wordshop.x86_64`）、Windows（`Wordshop.exe`）、Android（`Wordshop.apk`）三端发布包及 `SHA256SUMS.txt` 校验清单：

```sh
# 仅运行 L1 + 字库 + L2 自动化校验门禁（不执行导出）
bash unruly_words/tools/build_all_v8.sh --check-only

# 全量校验并导出 Linux / Windows / Android 三端产物至 build/wordshop_v8
bash unruly_words/tools/build_all_v8.sh \
  --targets linux,windows,android \
  --out-dir build/wordshop_v8
```

如需单独手动调用 Godot 导出或使用 Movie Maker 重录引擎回放视频：

```sh
mkdir -p build/wordshop_v8
godot --headless --path unruly_words --export-release "Linux" build/wordshop_v8/Wordshop.x86_64
godot --headless --path unruly_words --export-release "Windows Desktop" build/wordshop_v8/Wordshop.exe
godot --headless --path unruly_words --export-release "Android" build/wordshop_v8/Wordshop.apk

# 录制三笔短笺无损引擎回放（不改写玩家手账）
mkdir -p build/wordshop
godot --path unruly_words --fixed-fps 30 --disable-vsync \
  --write-movie "$PWD/build/wordshop/short.avi" res://tests/rehearse.tscn -- --rehearse --film
ffmpeg -i build/wordshop/short.avi -c:v libx264 -pix_fmt yuv420p -crf 17 -preset fast \
  -c:a aac -b:a 160k -movflags +faststart build/wordshop/三笔短笺.mp4
```

---

## 制作、许可与合规披露

游戏在离线确定性引擎中运行，游玩过程不调用任何生成式模型，真人语音仅使用一句有明确 CC0 来源的天气播报。代码许可证见 [LICENSE](LICENSE)，AI 辅助制作边界披露见 [AI_DISCLOSURE.md](unruly_words/AI_DISCLOSURE.md)，3D 槽位规范见 [MODEL_SLOTS.md](unruly_words/assets/models/MODEL_SLOTS.md)。

引擎为 [Godot Engine](https://godotengine.org/license/)（MIT），字体采用 [LXGW WenKai](https://github.com/lxgw/LxgwWenKai)（OFL 1.1）子集，3D 白模基座、HDRI 与 PBR 材质来自 [Poly Haven](https://polyhaven.com/) 与 [Kenney](https://kenney.nl/)（CC0），天气播报来自 [Common Voice 25 zh-TW](https://huggingface.co/datasets/OpenFormosa/common_voice_25_zh-TW)（CC0）。完整素材来源与许可凭证见 [素材清单](unruly_words/assets/external/SOURCES.md)、[字体许可](unruly_words/assets/fonts/OFL.txt) 与 [引擎声明](unruly_words/assets/external/GODOT.txt)。
