# AGENTS.md — 《给明天留一份》（`game/` v9）Swarm 工程宪章

## 已锁定制作人决策（1A 2A 3A 4A 5B 6A 7A）

- **1A（核心手感）**：保持纯日常物件交互；收紧关键交互节点推进（存在未完成 `required_action_ids` 或选项面板展开时，禁止左键空白处直跳 `advance_beat()`）；对齐 68 条触觉动作与场景道具并清理缺失物件。
- **2A（开局 90 秒节奏）**：压缩开场死寂（`P0_BUS` 开场静默从 7.8s 压至 <= 2.0s），补足定调独白/极短意图提示，消除空白选择胶囊，缩短一幕闲置提示延迟（12.0s -> 4.0s）。
- **3A（视觉母题与 UI）**：暖纸手账风贯穿全程；去标题重黑描边、替换深炭胶囊、统一暖纸暂停菜单并修复「未开启」却显示「已开启」错绑、修微信语音条 104px 空洞、定制暖色滚动条、重构结局页不遮挡晨光窗景、修复雾面矩形硬块遮罩。
- **4A（21 张手绘道具展示策略·实机验真修订）**：Stage 1 真机 GPU 截图确认 6 张水彩底图本身已绘制了台灯/面碗/手机/暖壶/橘子/保温袋/窗户；直接开启剪贴 `Sprite2D` 会导致严重重影与空中浮窗（尤其 `prop_fog_glass.png` 浮在晴空上）。因此 Stage 1 保持舞台剪贴 `Sprite2D` 隐藏 + 启用柔和 2700K `HaloGlow` 呼吸微光热点标记，同时 21 张真实手绘 PNG 在手账（`08`）与结局回响卡（`10`）中完整展示；是否需 Stage 2 定制补绘/Blender 3D 物件交由制作人审阅对比板后拍板。
- **5B（音频与零麦克风）**：保留 3 环境音 + 4 音乐 + 11 音效 + 35 氛围人声床（`beds/`），主台词改为纯字幕（停用 26 条 F5-TTS 与主台词直出配音）；彻底取消真实麦克风采集（保留 1.2s 长按回退，`driver/enable_input=false`，移除 `export_presets.cfg` 所有 `record_audio=true`）。
- **6A（主线聚焦与家庭边界）**：保持 6 路线数据图合法不断裂的前提下，重点打磨 1 条高质感主线与 3.5–4.5 分钟精选切片；修复 `implicit_tracker.record_signal` 写进 `snapshot()` 深拷贝的 bug，并在序章 `P0_VOICE` 提供真正触发 `locks_family_boundary: true` 的有分量选择。
- **7A（交付目标）**：Windows PC 优先，交付可运行、通过 G0–G5 全闸门与真机 GPU 12 图验真的 3.5–4.5 分钟高质感可玩切片。

## 4 条 Stage 1 Lane 严格文件锁边界

| Lane | Worktree / 分支 | 独占文件锁（严禁越界） |
| --- | --- | --- |
| Lane 1 | `wt1-stage-props` (`v9-s1/wt1-stage-props`) | `game/scripts/stage/*`, `game/scripts/interaction/*`, `game/shaders/*`, `game/tests/unit/test_prop_stage_rendering.gd` |
| Lane 2 | `wt2-warm-paper-ui` (`v9-s1/wt2-warm-paper-ui`) | `game/scripts/ui/*`, `game/tests/unit/test_ui_accessibility_matrix.gd`（严禁改 `strings_zh.json`） |
| Lane 3 | `wt3-story-pacing-slice` (`v9-s1/wt3-story-pacing-slice`) | `game/data/story/*`, `game/scripts/core/story_runtime.gd`, `game/scripts/core/branch_router.gd`, `game/scripts/core/main_scene_controller.gd`, `game/scripts/core/scene_transition_bridge.gd`, `game/tests/test_domain_and_routing.gd`, `game/tests/test_full_playthrough_e2e.gd`, `game/tests/unit/scene_transition_bridge_test.gd` |
| Lane 4 | `wt4-audio-ambient-zero-mic` (`v9-s1/wt4-audio-ambient-zero-mic`) | `game/project.godot`, `game/export_presets.cfg`, `game/data/audio/story_voice_bindings.json`, `game/scripts/core/app_settings.gd`, `game/scripts/audio/*`, `game/tests/test_audio_and_zero_mic.gd`, `game/tests/unit/test_save_and_export_integrity.gd` |

## 三态硬闸门规则（`PASS` / `REJECT` / `NOT_RUN`）

- 仅允许三态结论：`PASS` / `REJECT` / `NOT_RUN`（禁止 `PASS_WITH_FIXES`）。
- 若 `git status` 非空或报告 SHA 与当前 `HEAD` 不一致，Mission Control 自动将状态视为 `NOT_RUN`（stale）。
- Windows 原生入口：`powershell -ExecutionPolicy Bypass -File tools/run_v9_gates_win.ps1 -StrictPolicy`。
- 6 项硬闸门：
  - `G0_GIT_HYGIENE`：仓库分支与 `game/{scripts,tests,tools}` 零 `/home/dianrobot` 硬编码。
  - `G1_STORY_CONTRACTS`：`check_subtitles_and_scripts.py` + `simulate_all_6_routes.py`。
  - `G2_GODOT_COMPILE`：`--headless --import` + `check_scripts_compile.gd` + `check_audio_buses.gd`（零错误、零泄漏）。
  - `G3_HEADLESS_TESTS`：8/8 Godot headless 测试全绿、零泄漏。
  - `G4_GPU_GALLERY`：真机 GPU 非 headless 抓取 12 张 1280x720 PNG + SHA-256 `gallery_manifest.json`。
  - `G5_POLICY_GUARD`：禁止项静态硬检查。

## 绝对禁止项

1. 禁止 `game/data/story/*.json` 出现 `??` UTF-8 乱码占位符。
2. 禁止在 `tactile_prop_controller.gd` 使用不存在的 `DioramaRig` 节点名。
3. 禁止在 `story_voice_bindings.json` 活跃绑定 `voices/lines/`（F5-TTS）主台词语音。
4. 禁止 `game/project.godot` 设置 `driver/enable_input=true` 或 `game/export_presets.cfg` 设置 `permissions/record_audio=true`。
5. 禁止在 `game/{scripts,tests,tools}` 中写入 `/home/dianrobot` 硬编码路径。
6. 禁止任何 `SCRIPT ERROR:`、`Parse Error:`、`Compile Error:`、`ObjectDB instances were leaked` 或 `RID allocations` 泄漏。
7. 禁止删除磁盘上已有 OGG 文件或破坏 `default_bus_layout.tres` 的 9 条 AUD-4 总线。
