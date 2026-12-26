# 《给明天留一份》（Save Some for Tomorrow）Feishu 48h 交付总账与全链路溯源报告

- **作品名称**：《给明天留一份》（*Save Some for Tomorrow*，Reboot v9.0）
- **引擎与独立工程目录**：Godot `4.8.stable.official.6b1d9928d` · `game/`（与历史归档 `unruly_words/` 完全物理隔离，零运行时依赖）
- **溯源快照基线**：`docs/reboot_v9/feishu_upper_half_snapshot/` 共 **27 条**飞书上半区全量记录（`delivery_checklist.ndjson` 5 条、`experience_intent.ndjson` 8 条、`content_alignment.ndjson` 9 条、`ideas_topics.ndjson` 5 条）+ `docs/research/datasets/feishu_70rows_dataset.jsonl` **70 条**一手真实语料
- **状态口径声明**：本文所有本地工程、音频、视觉画廊、演示视频、三端离线包、QA 总门禁与三仓技能审计均已实测落盘为 **`VERIFIED_ON_DISK`**；仅“公开代码仓库推送（及可选飞书线上同步）”标记为 **`READY_FOR_PUSH`**，随时可执行提交推送
- **飞书远端写入状态**：本文件仅落盘于本地仓库 `docs/reboot_v9/FEISHU_48H_DELIVERY_DOSSIER.md`，**零改动冻结的 `game/` 工程与飞书线上文档**

---

## 1. 48h 赛前硬交付总表（Executive Status Table）

映射 `docs/reboot_v9/feishu_upper_half_snapshot/delivery_checklist.ndjson` 全部 **5/5** 记录及 Reboot v9.0 赛前关键合规交付项（`build/save_some_for_tomorrow/SHA256SUMS.txt` 8/8 实测校验通过）：

| 交付项 | 飞书来源 `record_id` | 当前本地验证路径 | 实测指标 / 证据摘要 | 状态 |
| :--- | :--- | :--- | :--- | :---: |
| **Linux 纯离线可执行包** | `reczz28po2zV9mA4` | `build/save_some_for_tomorrow/SaveSomeForTomorrow.x86_64`<br>`build/save_some_for_tomorrow/SHA256SUMS.txt`<br>`game/export_presets.cfg`<br>`tools/reboot_v9/build_release.sh` | **Stage 4 终版已落盘校验**：`108,899,048 B`（`103.85 MiB <= 160 MiB`），SHA-256 `c7691737...275330c2`，合法 `ELF`，无头独立启动 30 帧 `exit 0`（0 泄漏），内嵌 `GDPC v4` PCK `413` 项含 `scenes=6/6 | props=21/21 | keepsakes=4/4 | oggs=110/110 | manifests=4/4 | hotfix_scripts=5/5 | forbidden=0`，`sha256sum -c` `8/8 OK` | **`VERIFIED_ON_DISK`** |
| **Windows 纯离线可执行包** | `reczz28po2zV9mA4` | `build/save_some_for_tomorrow/SaveSomeForTomorrow.exe`<br>`build/save_some_for_tomorrow/SHA256SUMS.txt`<br>`game/export_presets.cfg`<br>`tools/reboot_v9/build_release.sh` | **Stage 4 终版已落盘校验**：`137,615,848 B`（`131.24 MiB <= 180 MiB`），SHA-256 `df034d64...6f477f5`，合法 x86_64 `PE (MZ)`，内嵌 `GDPC v4` PCK `413` 项（`6/6` 场景、`21/21` 物件、`4/4` 手账卡、`110/110` OGG、`5/5` 视觉热修、`0` 违禁），`sha256sum -c` `8/8 OK` | **`VERIFIED_ON_DISK`** |
| **Android 纯离线 APK（`INTERNET=false`）** | `reczz28po2zV9mA4` | `build/save_some_for_tomorrow/SaveSomeForTomorrow.apk`<br>`build/save_some_for_tomorrow/SaveSomeForTomorrow.apk.idsig`<br>`build/save_some_for_tomorrow/SHA256SUMS.txt`<br>`game/export_presets.cfg` | **Stage 4 终版已落盘校验**：`58,998,337 B`（`56.27 MiB <= 120 MiB`），APK SHA-256 `2ea89f1c...ba258cc`（`.idsig` `468,403 B` SHA-256 `3d485dad...1fdb384`），`arm64-v8a`、`targetSdkVersion=36`，`apksigner verify` `v2/v3` PASS，`aapt2` 证实 `INTERNET` 权限彻底缺席，APK 内 `504` 项含 `scenes=6/6 | props=21/21 | keepsakes=4/4 | oggs=110/110 | hotfix_scripts=5/5 | forbidden=0`，`sha256sum -c` `8/8 OK` | **`VERIFIED_ON_DISK`** |
| **1–3 分钟 RTX 3070 实机演示视频** | `reczz28po2zV6VoE` | `build/save_some_for_tomorrow/SaveSomeForTomorrow_Demo.mp4`<br>`build/reboot_v9/showcase_capture/showcase_manifest.json`<br>`build/reboot_v9/showcase_capture/demo_frames_contact_sheet.png`<br>`game/tools/record_showcase_demo.gd`<br>`tools/reboot_v9/capture_showcase_video.sh` | **Stage 4 终版已实录校验**：`26,473,504 B`（`25.25 MiB` / `26 MB`），SHA-256 `e552edfd...108d45d8`，`69.734 s`（`2,092 frames @ 30fps`，`1280×720` H.264 + AAC 48kHz 立体声），RTX 3070 X11 实录全部 `11/11` 幕段，`verdict=PASS`、`errors=[]`、0 泄漏，`sha256sum -c` `8/8 OK` | **`VERIFIED_ON_DISK`** |
| **RTX 3070 12 帧实机视觉画廊与性能画像** | `reczz28po2zV6VoE` | `build/reboot_v9/qa/perf_profile_report.json`<br>`build/reboot_v9/gallery/contact_sheet.png`<br>`build/reboot_v9/gallery/gallery_manifest.json`<br>`build/reboot_v9/gallery/gpu_capture_manifest.json`<br>`build/reboot_v9/gallery/ui_layout_dump.json`<br>`game/tools/capture_live_gallery.gd`<br>`game/tools/profile_stage_performance.gd` | **Stage 4 终版双绿校验**：① 12 帧画廊（RTX 3070 Vulkan `1.4.312`）：**`12/12 PASS`**、`57/57` 断言、`G4_HUD_OVERLAP` **0 帧重叠**（`0 px²`）、0 悬浮重复贴纸、`dark=0.0%`、`oversat=0.00%`、`93.6%–97.4%` 纯画面；② 性能画像：CPU p95 `0.220 ms`、GPU p95 `0.149 ms`、VRAM `35.34 MiB`、Draw Calls `33`、`0` 泄漏 | **`VERIFIED_ON_DISK`** |
| **项目说明文档（README）** | `reczz28po2zV8FKE` | `README.md`<br>`docs/reboot_v9/narrative/04_PLAYTEST_EMOTIONAL_GUIDE.md` | 已完整更新为 Reboot v9.0《给明天留一份》：涵盖四幕旅程、零问卷侧写、2.5D 舞台、110 条 OGG 音频、无障碍/隐私与三仓技能致谢；26/26 引用路径 0 断链 | **`VERIFIED_ON_DISK`** |
| **AI 披露文档（AI Disclosure）** | `reczz28po2zV8FKE` | `game/AI_DISCLOSURE.md`<br>`build/save_some_for_tomorrow/AI_DISCLOSURE.md` | `7,824 B`（SHA-256 `b18ef67b...f11eacb2`），逐类透明披露 66 条纯真人实录、26 条离线 F5-TTS 预烘焙台词（零运行时 AI 推理）、18 条程序化 DSP、AI 辅助美术/文本与可选低语麦克风隐私边界；已随终版同步发布目录并通过 `SHA256SUMS.txt` `8/8 OK` 校验 | **`VERIFIED_ON_DISK`** |
| **资产来源与第三方许可（Assets Licenses）** | `reczz28po2zV8FKE` | `game/ASSETS_LICENSES.md`<br>`build/save_some_for_tomorrow/ASSETS_LICENSES.md`<br>`game/assets/fonts/OFL.txt` | `10,968 B`（SHA-256 `55b1c1b5...3a09017`），完整登记 Godot 4.8 MIT、霞鹜文楷 `SIL OFL 1.1`、532 源库 → 66 实录 OGG + 26 离线 F5-TTS（`CC0 1.0` + `Apache-2.0` §4 声明）、18 条 DSP 与 32 张 PNG 资产溯源；已同步发布目录并通过 `SHA256SUMS.txt` `8/8 OK` 校验 | **`VERIFIED_ON_DISK`** |
| **纯净 MIT 开源协议（`game/LICENSE` + 根 `LICENSE`）** | `reczz28po2zV8FKE` | `game/LICENSE`<br>`LICENSE`<br>`build/save_some_for_tomorrow/LICENSE` | 工程内 `game/LICENSE`（`1,404 B`，SHA-256 `aa855370...71325a0`）、仓库根 `LICENSE` 与发布目录 `LICENSE` 均已统一为独立 MIT License（归属 `《给明天留一份》 (Save Some for Tomorrow) contributors`），`grep` 历史词 `0` 命中 | **`VERIFIED_ON_DISK`** |
| **全链路自动化 QA 报告与单测套件** | `reczz28po2zVA7Vi` | `build/reboot_v9/qa/all_gates_report.json`<br>`tools/reboot_v9/qa/run_all_gates.sh`<br>`build/reboot_v9/qa/full_story_graph_report.json`<br>`build/reboot_v9/qa/e2e_playthrough_report.json`<br>`build/reboot_v9/qa/g2_audio_all_110.json`<br>`build/reboot_v9/qa/g4_visual_captures.json` | **聚合总表与全量单项 `18/18 PASS`**（`overall_verdict="PASS", failures=0`）：`G0–G5` 全绿、`check_localization_and_props.py` **5/5 PASS (0/0)**、`validate_full_story_graph.py` `0/0`、`simulate_all_6_routes.py` `14/14`、8 个 Godot 无头单测合计 **`2,709 / 2,709 PASS`**（含 `ui_accessibility 1,830/1,830`、`0` 错误、`0` 泄漏） | **`VERIFIED_ON_DISK`** |
| **零麦克风 100% 平权（Zero-Mic Parity）** | `reczz28po2zV61uy` | `game/scripts/audio/mic_presence_sensor.gd`<br>`game/scripts/ui/voice_whisper_prompt.gd`<br>`game/tests/test_audio_and_zero_mic.gd`<br>`game/tests/unit/test_ui_accessibility_matrix.gd` | 默认 `mic_enabled=false`、`MicCapture` 总线永久静音零落盘；按键/单击模式 100% 平权完成全部互动；`test_audio_and_zero_mic.gd`（`133/133 PASS`）与 `test_ui_accessibility_matrix.gd`（`1,830/1,830 PASS`）实测通过 | **`VERIFIED_ON_DISK`** |
| **532 条真人源库 & 110 条打包 OGG** | `reczz28po2zV61uy` | `assets/audio/voices/manifest.json`<br>`game/data/audio/voice_manifest.json`<br>`game/data/audio/hero_lines_manifest.json`<br>`game/data/audio/story_voice_bindings.json`<br>`game/data/audio/foley_bgm_manifest.json`<br>`docs/reboot_v9/audio/05_STAGE4_AUDIO_FINAL_REPORT.md` | 532/532 真人 WAV 源库（7 年龄/粤语组）校验通过；`game/assets/audio/` 共 **110/110 OGG**（`4.757 MiB` / `468.81 s`，`SHA_OK=110/110`，0 静音/0 削波/0 原始 WAV），**64/64** 剧情有声节拍全绑定 | **`VERIFIED_ON_DISK`** |
| **三套游戏开发技能仓合规审计（100/100）** | `reczz28po2zV61uy` | `docs/reboot_v9/skills/05_STAGE4_FINAL_SKILLS_COMPLIANCE.md`<br>`docs/reboot_v9/skills/00_INSTALLED_SKILLS_INDEX.md` | **最终实测得分 `100 / 100`（`15 / 15` Clean `PASS`，`0` Hard `FAIL`）**，较 Stage 3（`66/100`）提升 `+34 pts`，全部 41 项物理技能与 19 位工作室角色代理落地验证通过 | **`VERIFIED_ON_DISK`** |
| **完整设计总纲与统一真相源（v8 → v9 架构演进）** | `reczz28po2zV61uy` | `docs/reboot_v9/00_MASTER_REBOOT_CHARTER.md`<br>`docs/reboot_v9/01_CANONICAL_RECONCILIATION_LOCK.md`<br>`docs/reboot_v9/tech/00_GODOT_DATA_SCHEMAS_AND_ARCH.md`<br>`docs/reboot_v9/tech/01_stage2_godot_module_map.md` | 完整承接并重构 v8.0 26 模块设计意图为 v9.0 统一锁定规范（6 场景、16 规范物件/21 PNG、9 音频总线、4 幕 19 事件 259 节拍、6 路线 × 不可逆家庭锁），零跨文档矛盾 | **`VERIFIED_ON_DISK`** |
| **公开代码仓库推送与可选飞书同步（Git `main`）** | `reczz28po2zVA7Vi` | `game/project.godot`<br>`game/scenes/main.tscn`<br>`README.md` | 本地工作区（基于 `3e2a449`）全部 Reboot v9.0 源码、资产、文档、`18/18` QA 报告、`100/100` 技能审计与 `8/8` 校验和发布包均已冻结完备，**即刻可执行 `git commit && git push`（及按需同步飞书线上文档）** | **`READY_FOR_PUSH`** |

---

## 2. Experience Intent → Godot 4.8 具体实现溯源矩阵（8 / 8）

映射 `docs/reboot_v9/feishu_upper_half_snapshot/experience_intent.ndjson` 全部 **8 条**记录。**v8.0 → v9.0 架构升维说明**：为彻底消除“文字块小游戏（`WordBoard` / 红光标改字）”的玩具感，`docs/reboot_v9/00_MASTER_REBOOT_CHARTER.md` 将 v8.0 每一项情感核心意图升级为当代中国写实 2.5D 电影舞台与生活物件触感交互，同时 100% 保留零说教、零惩罚、白盒手账与平权现实出口。

| # | 飞书 `record_id` | 体验意图模块 | v9.0 架构升维与核心落地策略 | Godot 4.8 实装与数据文件（全部 `VERIFIED_ON_DISK`） | 实测验证门禁 |
| :-: | :--- | :--- | :--- | :--- | :--- |
| 1 | `reczz28pqpkQYrIX` | **核心主题（三层→四柱爱意递进）** | 由三层递进升维为四支柱完整弧光：**爱自己（Act I《先吃一口热的》）→ 理解爱（Act II《停电二十分钟》）→ 被人爱（Act III《门把上的余温》）→ 爱别人（Act IV《给明天留一份》）**，全程以热食、热碗、门把余温与清晨开窗串起生活实感 | `docs/reboot_v9/narrative/00_EMOTIONAL_ARCHITECTURE.md`<br>`game/data/story/chapters.json`<br>`game/data/story/beats_prologue.json`<br>`game/data/story/beats_act1.json`<br>`game/data/story/beats_act2.json`<br>`game/data/story/beats_act3.json`<br>`game/data/story/beats_act4.json` | `validate_full_story_graph.py --strict-upstream`（`19/19` 事件、`259` 节拍、`0/0`） |
| 2 | `reczz28pqpkQXRQR` | **情绪基调与克制观察视角** | 保留“清醒克制的轻微刺痛 + 温柔真实的回甘”，彻底移除无名红光标与旁白说教；用 **47.5% 纯静默呼吸节拍（123/259）**、单行高对比电影字幕（`max=12` 字 ≤ 22）和 85% 纯画面占比营造陪伴感 | `docs/reboot_v9/narrative/03_anti_cringe_writing_guide.md`<br>`game/scripts/ui/minimal_subtitle_bar.gd`<br>`game/scripts/ui/cinema_hud_coordinator.gd`<br>`game/shaders/cinema_warm_grade.gdshader` | `check_subtitles_and_scripts.py --strict`（`subs=136 max=12`、`0/0`）；`test_ui_accessibility_matrix.gd`（`1,830/1,830 PASS`） |
| 3 | `reczz28pqpkQWNOc` | **零填表人物感知与多群体生长** | 开局零问卷、零称谓/年龄下拉框；序幕《回到灯下》4 个日常动作（公车、便利店擦雾、0:03 语音条、门口蔬菜袋）静默感知玩家姿态，隐式路由 **6 条独立生活线**（`chen / zhen / zhou / qiao / gu / self`），全程不贴性格诊断标签 | `docs/reboot_v9/product/02_implicit_profiling_prd.md`<br>`game/scripts/domain/implicit_profile.gd`<br>`game/scripts/core/implicit_signal_tracker.gd`<br>`game/scripts/core/branch_router.gd`<br>`game/data/story/beats_prologue.json` | `simulate_all_6_routes.py`（15/15 路线对差异度 ≥ 0.35，`text_min=0.4035`）；`test_domain_and_routing.gd`（`145/145 PASS`） |
| 4 | `reczz28pqpkQZUiV` | **核心触感交互（从划字升维为生活物件触感）** | 废弃 `WordBoard` 划字，转为 **16 件规范生活物件（21/21 透明水彩 RGBA PNG，0 占位）× 10 种规范物理手势（擦雾、反扣手机、热碗触碰、剥橘、盖印等）× 68 处剧情触感动作**，配 11 条程序化触感拟音与 `tap_replace_drag` 单击平权 | `game/scripts/interaction/tactile_prop.gd`<br>`game/scripts/interaction/tactile_prop_controller.gd`<br>`game/scripts/interaction/prop_visual_states.gd`<br>`game/scripts/interaction/condensation_painter.gd`<br>`game/shaders/condensation_wipe.gdshader`<br>`game/shaders/diegetic_warm_rim.gdshader`<br>`game/scripts/audio/foley_and_ambience_director.gd` | `test_prop_stage_rendering.gd`（`260/260 PASS`，21/21 真 PNG）；`check_localization_and_props.py`（`5/5 PASS 0/0`） |
| 5 | `reczz28pqpkQWnRZ` | **双正向轻推与零惩罚真实退缩余波** | 接纳简短回应、沉默与暂缓（`pure_silence` 完整通关可达终幕）；反扣手机、留灯、先不回复均不扣分、不判负、不持久化犹豫时长；支持 `secondary_refuse` / 沉默分支产生真实而温和的后续差异 | `game/scripts/core/story_runtime.gd`<br>`game/scripts/domain/narrative_types.gd`<br>`game/scripts/ui/choice_pills.gd`<br>`game/scripts/ui/wechat_voice_bar.gd` | `test_full_playthrough_e2e.gd`（`test_pure_silence_playthrough_e2e` `9/9 PASS` + `test_zero_forbidden_telemetry_keys_on_disk` `23/23 PASS`） |
| 6 | `reczz28pqr92sE1M` | **可见的温暖手账（Warmth Ledger）与零残留硬删** | 以纯 JSON `WarmthLedger` 为单一真相源，三栏记录真实发生过的时刻（自己爱自己 / 有人留位置 / 想递出去的话），配实时物件缩略图与 Act I–IV 水彩卡片；支持原子 `.tmp`/`.bak` 防崩溃存档及单条硬删（清 `.bak`/`.tmp` 并同步回滚房间物件状态），0 时刻呈现 `morning_cup_fallback` | `game/scripts/domain/warmth_ledger.gd`<br>`game/scripts/domain/warmth_ledger_state.gd`<br>`game/scripts/domain/ledger_moment.gd`<br>`game/scripts/ui/warm_keepsake_journal.gd` | `test_save_and_export_integrity.gd`（`96/96 PASS`）；`test_full_playthrough_e2e.gd`（`40/40 PASS` 原子落盘与硬删回滚） |
| 7 | `reczz28pqr92tmqk` | **紧凑单局节奏、跨日空间光影与真实人声池** | 单局 12–18 分钟（兼顾 `SHOWCASE_SLICE` 210–270s 29 焦点节拍同源）；6 个 2.5D 四层视差场景随雨夜→灯下→停电→黄昏→晨光自然流转；依托 532 条真人多龄/粤语源库落地 110 条 OGG（14 锁定声线锚点、7/7 年龄与粤语组） | `game/scripts/stage/scene_stage_25d.gd`<br>`game/scripts/stage/scene_atmosphere_presets.gd`<br>`game/scripts/stage/lighting_director.gd`<br>`game/scripts/stage/parallax_camera_25d.gd`<br>`game/scripts/stage/window_weather_rig.gd`<br>`game/scripts/audio/audio_stage.gd`<br>`game/data/audio/story_voice_bindings.json` | `check_audio_assets.py`（`110/110` OGG，7 组全覆盖）；`profile_stage_performance.gd`（6/6 场景 `PASS`） |
| 8 | `reczz28pqr92tWkj` | **终幕高潮、无水印现实延续与自由回望** | Act IV 终幕蒙太奇自动匹配玩家真实经历的物件与四幕水彩卡片，提供 **3 个完全平权出口**（`留给明早的自己` / `复制短句给某人` / `把灯关了睡`），并导出 `1080×1350` 棉麻水彩无水印便签（仅含玩家自选短句，零标题/Logo/链接/分数，绝不自动发送） | `game/scripts/ui/finale_montage_view.gd`<br>`game/scripts/ui/keepsake_card_exporter.gd`<br>`build/reboot_v9/sample_keepsake_card.png`<br>`game/data/story/beats_act4.json` | `KeepsakeCardExporter` 实测导出 `1080×1350` PNG（`1.3 MiB`，底栏 0 水印像素）；`UI_KEEPSAKE_VERIFY` `1,268/1,268 PASS` |

---

## 3. Content Alignment、Ideas/Topics 与伦理护栏溯源

### 3.1 Content Alignment 9 项核心对齐表（9 / 9）

映射 `docs/reboot_v9/feishu_upper_half_snapshot/content_alignment.ndjson` 全部 **9 条**记录：

| # | 飞书 `record_id` | 对齐模块 | 飞书定案约束 | v9.0 落盘证据（全部 `VERIFIED_ON_DISK`） |
| :-: | :--- | :--- | :--- | :--- |
| 1 | `reczz28ppOFwqyHn` | **核心主题（爱意递进）** | 不可退让；废除资格考核，主线与路演切片 100% 同源 | `game/data/story/chapters.json`（5 幕 + `showcase_slice` 29/29 实有节拍 ID 同源）；`docs/reboot_v9/narrative/00_EMOTIONAL_ARCHITECTURE.md` |
| 2 | `reczz28ppOFwqxO8` | **情绪基调与反鸡汤红线** | 禁用鸡汤/咨询室腔/数值条；高对比度可读 | `docs/reboot_v9/narrative/03_anti_cringe_writing_guide.md`、`game/scripts/ui/minimal_subtitle_bar.gd`（`WCAG >= 7.0:1`、0 数值条）、`tools/reboot_v9/qa/check_subtitles_and_scripts.py`（0 违禁词） |
| 3 | `reczz28ppOFwpBzS` | **开局人物与零填表分流** | 全版本废除开局简历问卷，共同雨夜起点静默分流 | `game/data/story/beats_prologue.json`（4 静默动作）、`game/scripts/core/implicit_signal_tracker.gd`、`game/scripts/core/branch_router.gd` |
| 4 | `reczz28ppOFwom2D` | **白盒手账三栏与零残留硬删** | 单一真相源 JSON、三栏对照、删条同步清 `.bak`/`.tmp` 并回滚物件 | `game/scripts/domain/warmth_ledger.gd`、`game/scripts/ui/warm_keepsake_journal.gd`、`game/tests/unit/test_save_and_export_integrity.gd`（`96/96 PASS`） |
| 5 | `reczz28ppOFwoCIJ` | **交互分寸与不催促和解硬锁** | 接纳简短/沉默、零惩罚、不落盘犹豫时长、`family_boundary_locked` 硬锁 | `game/scripts/domain/warmth_ledger_state.gd`、`game/scripts/audio/audio_stage.gd`、`game/tests/test_full_playthrough_e2e.gd`（`175/175 PASS`） |
| 6 | `reczz28ppPa44tKZ` | **跨日节奏与双轨同源** | 主线紧凑体验与路演切片共享同一套引擎与数据，静音也能读完 | `game/data/story/chapters.json`、`game/scripts/core/story_runtime.gd`、`game/scripts/ui/minimal_subtitle_bar.gd`（默认字幕开启、整数 `visible_characters` 逐字呈现） |
| 7 | `reczz28ppPa455l0` | **生活空间光影演进** | 冷灰雨夜 → 暖黄台灯 → 停电暖光 → 黄昏余晖 → 晴朗晨光；解耦光照与评分 | `game/assets/scenes/`（6 张 `1280×720` 实景底板）、`game/scripts/stage/scene_atmosphere_presets.gd`、`game/scripts/stage/lighting_director.gd`、`game/shaders/`（6 支 `canvas_item` 着色器） |
| 8 | `reczz28ppPa43TPu` | **终幕平权出口与无水印外带** | 3 入口并列平权、不自动发送、复制/导图零游戏宣传水印 | `game/scripts/ui/finale_montage_view.gd`、`game/scripts/ui/keepsake_card_exporter.gd`、`build/reboot_v9/sample_keepsake_card.png` |
| 9 | `reczz28ppPa444ol` | **8 项触感微仪式融入主循环** | 拒绝拼盘小游戏，将擦雾、台灯、温杯、手机反扣、剥橘、折印等融入主线 | `game/data/story/beats_prologue.json`..`beats_act4.json`（68 处触感动作全部映射至 16 规范物件）、`game/scripts/interaction/condensation_painter.gd`、`game/assets/props/`（21/21 RGBA PNG） |

### 3.2 Ideas & Topics 5 项演进落地表（5 / 5）

映射 `docs/reboot_v9/feishu_upper_half_snapshot/ideas_topics.ndjson` 全部 **5 条**记录：

| # | 飞书 `record_id` | 原始议题 | v9.0 最终落地证据（全部 `VERIFIED_ON_DISK`） |
| :-: | :--- | :--- | :--- |
| 1 | `reczz28pn5JRDlw1` | 社会各类人群缺爱与 AI 压力调研，摒弃被动 Bot 聊天 | `docs/research/datasets/feishu_70rows_dataset.jsonl`（70 条核验语料）、`docs/research/datasets/real_world_forum_dossier_2024_2026.md`（40 篇一手论坛档案）、`docs/research/love_deficit_and_ai_pressure_report.md`；游戏全程 0 被动聊天机器人 |
| 2 | `reczz28pnnIJxqSZ` | 离线优先多端构建工作流与自动化 QA 门禁 | `tools/reboot_v9/build_release.sh`、`tools/reboot_v9/qa/run_all_gates.sh`、`tools/reboot_v9/qa/check_localization_and_props.py`、`tools/reboot_v9/validate_full_story_graph.py` |
| 3 | `reczz28pnoltJI64` | 配齐 Godot 4.8 + 导出模板 + Android SDK/JDK | `game/export_presets.cfg`（Linux / Windows / Android / Android Emulator 4 预设，零网络权限）、Godot `4.8.stable` 实测导出通过 |
| 4 | `reczz28poi5LESMZ` | 多专家协同商业级工程升级 | 本轮 Reboot v9.0 由多部门蜂群完成独立洁净工程 `game/`（45 个生产 GDScript + 8 个测试脚本 + 4 个构建/录屏工具 + 6 着色器 + 32 PNG + 110 OGG），旧原型保留于隔离目录 `unruly_words/` |
| 5 | `reczz28poi6OQBgX` | 全局架构硬裁决（1280×720、原子硬删、音频总线、纯离线伦理） | 全部升维落地并由 `docs/reboot_v9/01_CANONICAL_RECONCILIATION_LOCK.md` 锁定：`1280×720` 横屏、9 条 AUD-4 总线、原子 `.tmp`/`.bak` 存档与硬删、`INTERNET=false` 纯离线、不可逆家庭边界锁 |

### 3.3 70 条真实语料人群覆盖与不可逆 `family_boundary_locked` 伦理护栏

1. **70 条核验语料（`docs/research/datasets/feishu_70rows_dataset.jsonl`）全覆盖映射**（来源构成：线下访谈 **51**、小红书 **7**、豆瓣 **5**、微博 **4**、B站 **3**）：
   - **亲密关系（17 条）** → 路线 `qiao`（旧友/亲密疏离里的轻声确认，不强求复合）与 `self`（给明早自己的无条件留灯），详见 `docs/reboot_v9/narrative/02_cohort_family_intimate_beats.md`。
   - **大学生（14 条）** → 路线 `gu`（宿舍/学业/毕业独行里的同伴余温）与 `self`（深夜回房先照顾自己），详见 `docs/reboot_v9/narrative/01_cohort_young_urban_beats.md`。
   - **家庭（14 条）** → 路线 `chen`（楼下陈阿婆的克制照拂）与 `zhou`（长辈式不越界帮忙），**并直接催生不可逆 `family_boundary_locked` 安全阀**，绝不强迫原生家庭创伤者和解。
   - **职场青年（13 条）** → 路线 `zhen`（深夜加班与便利店/同事微弱默契）与 `gu`（周日晚空的重启感），详见 `docs/reboot_v9/narrative/01_cohort_young_urban_beats.md`。
   - **独居（12 条）** → 贯穿全 6 路线与独居专属高光 `self`（门把温水、热面、清晨开窗与 `morning_cup_fallback`）。
2. **不可逆 `family_boundary_locked` 五层硬隔离验证**：
   - **数据契约层**：`game/data/story/chapters.json` 明确声明 `family_boundary_locked_policy`，`beats_prologue.json`..`beats_act4.json` 与 `docs/reboot_v9/scripts/03_act3_being_loved.md` / `04_act4_love_others_finale.md` 彻底清除锁下“回家/体谅父母”提示（`simulate_all_6_routes.py` 实测 `lock_violations=0`）。
   - **状态持久层**：`game/scripts/domain/warmth_ledger_state.gd` 与 `game/scripts/domain/warmth_ledger.gd` 强制 `family_boundary_locked` 一旦为 `true` 不可由任何路径写回 `false`（`test_save_and_export_integrity.gd` 实测通过）。
   - **音频静默拒绝层**：`game/scripts/audio/audio_stage.gd` 对 `home_voice_f`、`home_voice_m`、`VO_P0_VOICE_HOME` 及 `story_voice_bindings.json` 中 `family_boundary_excluded` 项在锁下直接返回空路径并静默拒绝播放（**零跨角色替代播放、零闪避、零 `voice_started` 信号**，`test_audio_and_zero_mic.gd` 16 项专项断言 `133/133 PASS`）。
   - **端到端全线验证**：`game/tests/test_full_playthrough_e2e.gd`（`test_family_boundary_locked_e2e` `20/20 PASS`，`playthrough_count=9`，全套 `175/175 PASS`）与 `tools/reboot_v9/validate_full_story_graph.py --strict-upstream`（12/12 轨迹 `6 routes × locked` 全达终幕）。

---

## 4. 三套开源游戏开发技能仓部署与验证总览（Three-Repo Skill Deployment）

依据 `docs/reboot_v9/skills/00_INSTALLED_SKILLS_INDEX.md` 与 `docs/reboot_v9/skills/05_STAGE4_FINAL_SKILLS_COMPLIANCE.md`，三套参考仓已全部物理部署并实测生效：

| 来源仓库（`.skills_ref/`） | 部署至 `.agents/skills/` 数量 | 部署至 `.claude/agents/` 数量 | 核心落盘资产与实测门禁 |
| :--- | :---: | :---: | :--- |
| **`godogen`** | **2**（`engine-guide`, `asset-gen`） | — | `game/tools/build_scenes.gd`（`expected=19 actual=19`、`scr.can_instantiate()` 护栏）、`grid_slice.py` 切图管线、6 张场景底板 + 21 张透明 RGBA 物件 PNG + 4 张水彩手账卡片 + 1 张图标（**32/32 PNG `asset_report.py` 0 问题**） |
| **`awesome-gamedev-agent-skills`** | **24**（11 项 Godot 4.8 + 11 项工艺 + `visual-novel` + `game-loop`） | — | `check_godot_project.py`（`267` 文件 `0/0`）、`check_scripts_compile.gd`（`57/57` `broken=0`）、`check_audio_buses.gd`（9 总线 `0` 未知）、6 着色器全编通过、`game/project.godot` 8 规范输入动作（0 裸键）、RTX 3070 Vulkan 性能达标 |
| **`Claude-Code-Game-Studios`** | **15**（叙事、美术、音频、UX、QA、门禁、切片；主动跳过 3 项防全局冲突） | **19**（全工作室角色代理，物理副本） | `docs/reboot_v9/narrative/` 叙事与反尴尬规范、`docs/reboot_v9/audio/` 声学与选角总表、`docs/reboot_v9/ux/01_minimal_cinema_ui_spec.md`、`tools/reboot_v9/qa/check_localization_and_props.py`（**`5/5 PASS, blockers=0, warnings=0`**） |
| **合计** | **41**（物理目录，0 符号链接；`.claude/skills/` 同步 41 软链，0 全局冲突） | **19** | Stage 3 → Stage 4 终版实测合规分 **`66 / 100` → `100 / 100`**（**`+34 pts`**，硬失败 `4 → 0`，**`15 / 15` 项核心技能门禁全部 Clean `PASS`**，`2,709 / 2,709` 无头断言 0 失败 0 泄漏，`18 / 18` 总门禁绿灯） |

---

## 5. 发布就绪态说明（`READY_FOR_PUSH`）

全部本地构建、实机视觉验证与合规门禁已达 **100% 绿灯（`VERIFIED_ON_DISK`）**：
- **三端纯离线终版包 + 实机演示视频 + 合规许可（`8/8 SHA256SUMS.txt OK`）**：`SaveSomeForTomorrow.x86_64`（`103.85 MiB`）、`SaveSomeForTomorrow.exe`（`131.24 MiB`）、`SaveSomeForTomorrow.apk`（`56.27 MiB`，`INTERNET` 缺席，`apksigner v2/v3` PASS）+ `.apk.idsig`、`SaveSomeForTomorrow_Demo.mp4`（`26,473,504 B`，`69.734 s`，RTX 3070 `0` 错误）、`AI_DISCLOSURE.md`、`ASSETS_LICENSES.md`、`LICENSE`。
- **全量 QA 与技能门禁**：`build/reboot_v9/qa/all_gates_report.json` **`18/18 PASS`**（`G4_VISUAL_CAPTURES` `12/12 PASS`、`G4_HUD_OVERLAP` `0` 帧重叠、`2,709/2,709` 断言 0 泄漏）；`docs/reboot_v9/skills/05_STAGE4_FINAL_SKILLS_COMPLIANCE.md` **`100/100`（`15/15` Clean `PASS`）**。
- **唯一待执行项**：按用户指令执行最终 `git add` / `git commit` / `git push` 至 GitHub `main` 分支（及按需执行飞书线上文档回写）。
