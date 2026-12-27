# AI 辅助制作与内容合规披露（AI Disclosure）

- **作品名称**：《给明天留一份》（*Save Some for Tomorrow*）
- **工程目录**：`game/`（Godot 4.8 Clean-Slate 独立工程，与历史原型完全隔离）
- **运行模式**：**100% 纯离线本地运行**（零运行时 AI 推理、零云端调用、零遥测上报、Android `INTERNET=false`）
- **合规对齐**：遵循 48 小时赛前合规交付清单与开源许可透明披露要求

---

## 1. AI 辅助与非 AI 内容分工总表

| 模块类别 | 是否使用 AI | 具体工具 / 管线 | 人工主导与审核机制 | 打包内路径 |
| :--- | :---: | :--- | :--- | :--- |
| **游戏引擎与核心架构** | 辅助编程 | Godot 4.8.stable（MIT）+ Claude / Codex / Gemini 协作编写 GDScript 4.8 | 人工架构审定、静态强类型检查与自动化编译/总线门禁 | `game/scripts/`、`game/scenes/` |
| **66 条真人原声实录资产（锚点 / 环境床 / 暖心直出）** | **否（纯真人实录）** | 开源商用合规 532 条真人语料（AISHELL-3 `Apache-2.0` / Mozilla Common Voice `CC0 1.0`）+ Python/FFmpeg 响度归一化与 OGG 转码 | 人工选角与声学质检（0 断链、0 静音、0 削波、0 跨角色复用），逐条标注 `source_type: "direct_verified"` | `game/assets/audio/voices/{anchors,beds,direct}/`、`game/data/audio/voice_manifest.json` |
| **26 条离线零样本语音合成台词（Hero Lines）** | **是（离线 F5-TTS 零样本克隆，零运行时 AI）** | 本地离线 `SWivid/F5-TTS`（`F5TTS_v1_Base/model_1250000.safetensors`）+ 声码器 `charactr/vocos-mel-24khz`（`offline_mode=true`，RTX 3070 本地离线生成），严格从 14 条已核验开源真人参考音色克隆 | 100% 离线预烘焙为 OGG（共 `99.467 s`、`0.932 MiB`），零运行时推理；逐条标注 `source_type: "f5_tts_zero_shot_clone"`、源数据集、许可协议与 SHA-256；经人工文本对齐与 `-18/-24 LUFS` / `<= -1.8 dBTP` 解码质检 | `game/assets/audio/voices/lines/`、`game/data/audio/hero_lines_manifest.json`、`game/data/audio/story_voice_bindings.json` |
| **环境声、原声配乐与触感拟音（18 条 OGG）** | **否（程序化 DSP / 物理建模）** | Python（SciPy / NumPy）+ FFmpeg 离线程序化合成与物理建模（3 条环境循环 + 4 条原声配乐 + 11 条触感拟音），无生成式 AI 音乐 | 人工听感校验、`-24/-18 LUFS` 响度分级与无缝循环检测（`foley_bgm_manifest.json` 双哈希核验） | `game/assets/audio/ambient/`、`game/assets/audio/music/`、`game/assets/audio/sfx/` |
| **2.5D 场景底板与交互物件美术** | **是（AI 辅助生成 + 人工精修）** | Gemini / Nano Banana（`gflow` 风格锁定管线）生成原画底稿，辅以 Pillow / NumPy 色彩和谐化与分层处理 | 人工制定写实暖调色盘与光影纪律、修正透视与生活尺度、手动分层与去背，并经 RTX 3070 实机视觉门禁校验 | `game/assets/scenes/`、`game/assets/props/` |
| **6 支实时 2.5D 画面着色器** | 辅助编程 | 手写 Godot 4.8 `canvas_item` `.gdshader` 着色器 | 人工调光与实时渲染验证（暖色调分级、雨窗雾气擦拭、热气、晨光微尘等） | `game/shaders/*.gdshader` |
| **叙事剧本与多路径对话文本** | **是（AI 辅助起草 + 人工定调）** | Claude / Codex / Gemini 协同起草与结构化 JSON 校验 | 人工确立四大情感支柱、反说教/反鸡汤准则与原生家庭边界安全阀，并由静态门禁自动拦截违禁词与字数超限 | `game/data/story/*.json` |
| **字体资产** | **否（开源字体）** | 霞鹜文楷（LXGW WenKai，SIL OFL 1.1） | 完整保留上游 `OFL.txt` 与保留字体名称声明 | `game/assets/fonts/lxgw_wenkai.ttf` |
| **自动化 QA 与跨平台发布脚本** | 辅助编程 | Python 3 + Bash（`tools/reboot_v9/qa/*`、`tools/reboot_v9/build_release.sh`） | 自动化红绿单测、导出预设洁净度审计、APK 签名/权限/清单校验与 SHA-256 校验和 | 仓库 `tools/reboot_v9/`（导出包已排除） |

---

## 2. 真人语音与离线零样本合成边界声明

本项目包内共包含 **92 条语音 OGG**（外加 18 条程序化环境声/原声配乐/触感拟音，合计 **110 条 OGG**），严格区分为两类来源并在机器可读清单中完全隔离标注：

1. **66 条纯真人实录 OGG（`game/data/audio/voice_manifest.json`，`source_type: "direct_verified"`）**：
   - 全部为开源 532 条真人录音库（AISHELL-3 `Apache-2.0` 与 Mozilla Common Voice `CC0 1.0`）的离线转码与响度归一化原声，包含 **14 条**角色参考锚点（`anchors/`）、**35 条**多龄空间滤波环境人声床（`beds/`，覆盖 `01_child`–`07_cantonese` 全 7 组）与 **17 条**暖心直出实录片段（`direct/`）；许可构成为 **58 条 `CC0 1.0` + 8 条 `Apache-2.0`**。
2. **26 条离线 F5-TTS 零样本合成剧情台词（`game/data/audio/hero_lines_manifest.json`，`source_type: "f5_tts_zero_shot_clone"`）**：
   - **完全透明披露，无欺骗性冒充**：全部 26 条剧情台词（总长 `99.467 s`，`0.932 MiB`，覆盖 14 个角色分支与全部 7 个年龄/粤语分组）均在本地开发机上通过离线开源模型 **`SWivid/F5-TTS`（`F5TTS_v1_Base/model_1250000.safetensors`）+ `charactr/vocos-mel-24khz`** 预合成，仅用于演绎本作虚构角色台词，绝不暗示任何上游开源数据集贡献者本人曾说过这些台词。
   - **100% 合规来源溯源**：26 条台词所使用的 14 条参考人声全部源自本项目已核验的开源商用合规语料（无任何未经授权的第三方声音），许可构成为 **18 条 `CC0 1.0`**（来自 12 条 Common Voice zh-CN / zh-TW / yue 参考声）+ **8 条 `Apache-2.0`**（来自 2 条 AISHELL-3 参考声：`young_male_008` 便利店员、`adult_male_027` 同学小顾）。每条记录在 `hero_lines_manifest.json` 均完整写明 `source_type`、`source_dataset`、`source_license`、`source_wav`、`source_sha256` 与输出 OGG 的 `sha256`。
   - **零运行时 AI 依赖**：游戏客户端不包含任何 TTS 权重，运行时仅播放预烘焙 OGG，零云端请求。
3. **可选低语麦克风（隐私与零麦平权）**：
   - Android 安装包声明 `android.permission.RECORD_AUDIO` 仅用于玩家**主动开启**的本地低语音量包络互动；默认关闭（`mic_enabled=false`），未获用户显式授权前绝不实例化 `AudioStreamMicrophone`，捕获总线 `MicCapture` 永久静音，内存帧仅做能量分析并立即丢弃，永不落盘、永不上传。不具备或拒绝麦克风权限的玩家可通过按键/触控完成 100% 完整剧情与情感体验（Zero-Mic Parity）。

---

## 3. 离线运行与无联网保证

- 运行时零网络请求、零外链资源加载、零第三方分析 SDK、零云端 AI API 调用。
- Android 导出预设显式关闭全部网络权限：`permissions/internet=false`、`permissions/access_network_state=false`、`permissions/access_wifi_state=false`、`permissions/change_network_state=false`、`permissions/change_wifi_state=false`、`permissions/change_wifi_multicast_state=false`，并由发布管线通过 `aapt2 dump badging` 强制验证。

---

## 4. 版权与第三方素材说明

- AI 生成或 AI 辅助生成内容的著作权归属因司法辖区而异；本项目不对纯 AI 生成内容主张超出适用法律允许范围的额外权利。
- 本项目原创代码遵循同目录 [`LICENSE`](LICENSE)（MIT License，版权归属 `《给明天留一份》 (Save Some for Tomorrow) contributors`）；全部第三方开源引擎、字体、离线语音模型与真人语音语料均保留其原始许可协议与署名信息，详见同目录 [`ASSETS_LICENSES.md`](ASSETS_LICENSES.md)。

<!-- V10_PROVENANCE_START -->

---

## 5. v10 活态世界扩展增量披露（Living-World Expansion）

| v10 新增模块 | 是否使用 AI | 工具 / 来源管线 | 人工审核与离线边界 | 打包内路径 |
| :--- | :---: | :--- | :--- | :--- |
| **v10 深夜电台与扩展多龄真人原声（167 条 OGG / 新增 128 条）** | **否（纯真人实录）** | 532 条开源真人源库（AISHELL-3 `Apache-2.0` / Common Voice `CC0 1.0`）+ FFmpeg `-24 LUFS` 滤波归一化 | 覆盖全部 7 个年龄/粤语分组，零运行时推理 | `game/data/audio/v10_radio_voice_manifest.json` |
| **v10 微信与支线定制台词（36 条 OGG）** | **是（离线 F5-TTS 零样本克隆）** | 本地离线 `SWivid/F5-TTS` + `Vocos`，严格从开源真人参考声预烘焙 | 零运行时 AI；逐条标注 `source_type`、源数据集、许可协议与 SHA-256 | `game/data/audio/v10_hero_lines_manifest.json` |
| **v10 扩展环境声与微交互拟音（12 条 OGG）** | **否（程序化 DSP）** | Python SciPy/NumPy + FFmpeg 离线程序化合成 | 无生成式 AI 音乐，全量解码校验 | `game/data/audio/v10_foley_manifest.json` |
| **v10 手工 3D 纪念物工作台模型（53 件 `.glb`，17.48 MiB）** | **否（手工程序化建模）** | Blender 4.5.18 LTS Python 脚本化建模与 PBR 材质烘焙（`tools/v10/blender/`） | 全量人工审阅 512×512 预览图与面数/尺度校验 | `game/assets/models/v10/*.glb` |
| **v10 扩展 2.5D 场景 / 物件 / 口袋图标** | **是（AI 辅助生成 + 人工精修）** | Gemini / Nano Banana + Python 色彩与 Alpha 去背校验（场景 0 张、物件 24 张、图标 9 张） | 全量通过 `asset_report.py` 尺寸/透明通道校验 | `game/assets/{scenes,props,ui}/v10/` |

<!-- V10_PROVENANCE_END -->
