# 《字不听话》（Unruly Words）v8.0.6 工程实现接口冻结契约

所有开发子代理必须严格遵守本契约，确保零文件冲突、零编译错误、零架构漂移。

## 1. 硬性编码规范（Godot 4.8.stable · GL Compatibility）
- **文件所有权铁律**：每个子代理只创建/修改自己被明确指派的文件路径，绝不触碰 `project.godot` 或他人的脚本。
- **严禁运行期禁用项**：
  - 严禁在 `res://` 路径上调用 `ProjectSettings.globalize_path("res://...")`（打包进 `.pck`/APK 会失效，读资源必须用 `load()`/`FileAccess.open("res://...", FileAccess.READ)`）。
  - 严禁调用 `Engine.time_scale = 0.0` 做顿帧（统一使用 `VfxCoordinator.trigger_board_hitstop(0.035)` 局域词块顿帧）。
  - 严禁引入未存在的 `preload(...)` 路径（动态或并行产出的资产统一用 `ResourceLoader.exists(path)` + `load(path)` 安全加载并提供兜底）。
  - 严禁引入联网请求（P0 & V1.0 100% 纯离线，`permissions/internet=false`）。
- **严格 3 个 `Node` Autoload**：
  1. `EventBus` (`res://scripts/core/event_bus.gd`)
  2. `SoulLedger` (`res://scripts/core/soul_ledger.gd`, 同时保留 `SoulJournal` 兼容壳调用)
  3. `AudioDirector` (`res://scripts/audio/audio_director.gd`, 同时保留 `Sfx` 兼容壳调用)
  其余领域类 (`ConfigRegistry`, `TokenAlgebra`, `StateLedgerDomain`, `MetaCodexDomain`, `SettingsDomain`, `SafetyGuardrails`) 一律 `extends RefCounted`。

## 2. 冻结常量与数据结构
- **视口**：`1280×720` 横屏，`stretch/mode="canvas_items"`, `stretch/aspect="expand"`, `renderer/rendering_method="gl_compatibility"`。
- **书桌尺寸**：脚印 `4.10m × 2.08m`，顶面 `Y = 0.0`（P0 桌板厚 `0.07m`；V1.0 整桌含腿 `0.80m`）。
- **5 相光影键**：`"night"`, `"lamp"`, `"overcast"`, `"dusk"`, `"morning"`（字典索引必须使用 `.get(phase, default)`，严禁裸下标崩盘）。
- **4 空间象限**：`"QUAD_DESK"`, `"QUAD_WINDOW"`, `"QUAD_KITCHEN_CORNER"`, `"QUAD_SHELF"`。
- **6 动词枚举**：`"VERB_STRIKE"`, `"VERB_REORDER"`, `"VERB_WEDGE"`, `"VERB_MARQUEE"`, `"VERB_CORRAL"`, `"VERB_IMPRINT"`。
- **8 障碍枚举**：`"OBS_REGEN"`, `"OBS_BOLT"`, `"OBS_ELASTIC_SEAM"`, `"OBS_MAGNET_CLING"`, `"OBS_SHY_FLEE"`, `"OBS_OVERWRITE"`, `"OBS_PARTICLE_BARRIER"`, `"OBS_ORIGAMI_FLIP"`。
- **24 `.glb` 槽位**：`desk`, `cursor_red`, `enter_key`, `sentence_rail`, `type_block`, `printer`, `stamp`, `noodle_bowl`, `cat_figurine`, `strawberry_box`, `paper_note`, `mug_warm`, `soul_journal`, `phone_facedown`, `alarm_clock`, `takeout_bag`, `lamp`, `potted_plant`, `book_stack`, `ornate_mirror`, `cardboard_box`, `mini_fridge`, `keepsake_shelf`, `window_frame`。
- **3 用户文件**：`user://soul_state.json` (v3, 单向编译 `user://soul.md`), `user://meta_codex.json`, `user://settings.json`。

## 3. 核心跨层信号（`EventBus`）
- `light_phase_changed(phase: String, duration: float)`
- `quadrant_changed(quad_id: String, instant: bool)`
- `node_loaded(node_id: String, day: int)`
- `node_committed(payload: Dictionary)`
- `entry_recorded(entry: Dictionary)`
- `entry_hard_deleted(entry_id: String, state_epoch: int, affected_props: Array)`
- `prop_state_changed(prop_id: String, state_name: String, bound_entry_id: String)`
- `visual_audio_cue(cue_id: String, caption_text: String, quad_id: String, world_pos: Vector3)`
- `crisis_gate_triggered(source_node: String)`
- `settings_changed(settings: Dictionary)`
- `cursor_stage_changed(stage: int)`
- `ritual_completed(ritual_id: String, payload: Dictionary)`
- `hint_requested(tier: int)`
- `board_hitstop_requested(duration_sec: float)`

## 4. 成熟独立游戏级美术标杆（`Unpacking × Florence × Assemble with Care × Strange Horticulture`）
- **色温层次**：摒弃刺眼高饱和与暗紫脏影；采用胡桃木 (`#4E3828`)、暖棉纸 (`#F7F1E5`)、静雨蓝灰 (`#101E2E`)、琥珀台灯 (`#FFB978`)、蜜橘黄昏 (`#FFBA7A`)、晨光青金 (`#9FB4BA`)；高饱和红严格留给红光标 (`#DC4233`)、大回车 (`#E8614B`) 与朱砂印泥 (`#B33727`)。
- **3D 工艺红线**：Blender 4.5 制作的全部 24 个 `.glb` 必须具有真实物理倒角 (`Bevel 2–5mm, segments>=2`)、平滑着色法线 (`shade_smooth` / auto-smooth)、5 级 PBR 粗糙度分层（纸 0.90 / 木 0.50 / 瓷 0.25 / 铜 0.28 / 玻璃 0.08）、精确包围盒尺寸与 `Y=0` 落点（`desk` 顶面 `Y=0`，其余底部 `Y=0`）。
- **2D 纸面工艺红线**：`gflow-cli` 生成的水彩/胶片拍立得、便签手绘、暖棉纸纹理与邮戳纹样一律经 `harmony_pass_2d.py` 统一去饱和度钳制 (S <= 0.55) 与暖纸纹叠层，只挂载在平面纸卡/拍立得相框/UI 载体上，绝不强贴 3D 曲面。
