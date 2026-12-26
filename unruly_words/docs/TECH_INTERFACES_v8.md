# tech-dir 冻结接口（v8.0.6 · Phase 1）

Owner: `tech-dir`. 专员只读本文件；如需改动接口，在 Board 上 `@tech-dir` 提出。
上位契约：`docs/V8_IMPLEMENTATION_CONTRACT.md`、`docs/game_design_v8/modules/19_*.md`、`20_*.md`、`docs/game_design_v8/02_CANONICAL_CONTRACTS_v8.json`。

## 0. 通用规则（Godot 4.8 · GL Compatibility）
- 本阶段**不改** `project.godot`、`scripts/main.gd` 及任何旧脚本。新脚本不被旧场景引用，`--smoke-test` 必须保持全绿。
- 缩进用 Tab；所有变量与返回值显式类型或 `:=`，不得出现会被 4.8 当作错误的写法（如对 Variant 用 `:=` 推断）。
- 领域类 `extends RefCounted` + `class_name`（`StateLedgerDomain` / `MetaCodexDomain` / `SettingsDomain`）。零 `Node` / `RenderingServer` / `EventBus` 依赖，不发信号到总线。
- Autoload 脚本（`event_bus.gd` / `soul_ledger.gd`）**不写** `class_name`（避免与 Autoload 名冲突）。
- 跨文件引用用 `const _XScript := preload("res://...")`（常量名不得与 `class_name` 同名）。设计部门产出的 `res://scripts/domain/config_registry.gd` 一律 `ResourceLoader.exists()` + `load()` 动态加载并兜底。
- 禁止 `ProjectSettings.globalize_path("res://...")`；`user://` 路径用 `ProjectSettings.globalize_path("user://...")` 后再 `DirAccess.rename_absolute` 是允许的。
- 每个文件 `<= 350` 行（`lifecycle_guard.gd` 等同）。

## 1. `EventBus`（Autoload #1，`res://scripts/core/event_bus.gd`，tech-1）
顶层扁平信号（契约 §3，签名一字不改）：
```
light_phase_changed(phase: String, duration: float)
quadrant_changed(quad_id: String, instant: bool)
node_loaded(node_id: String, day: int)
node_committed(payload: Dictionary)
entry_recorded(entry: Dictionary)
entry_hard_deleted(entry_id: String, state_epoch: int, affected_props: Array)
prop_state_changed(prop_id: String, state_name: String, bound_entry_id: String)
visual_audio_cue(cue_id: String, caption_text: String, quad_id: String, world_pos: Vector3)
crisis_gate_triggered(source_node: String)
settings_changed(settings: Dictionary)
cursor_stage_changed(stage: int)
ritual_completed(ritual_id: String, payload: Dictionary)
hint_requested(tier: int)
board_hitstop_requested(duration_sec: float)
```
三桥：`var room: RoomBridge`、`var ledger: LedgerBridge`、`var audio: AudioBridge`（内部类 `extends RefCounted`，信号见 M19 §3.1，另加 `ledger.ledger_committed(slot_id: String, state_epoch: int, entry_id: String)`）。
发信辅助方法（同时发扁平信号与对应桥信号，保证两种订阅方式等价）：
```
publish_entry_recorded(slot_id: String, state_epoch: int, entry: Dictionary) -> void
publish_entry_hard_deleted(entry_id: String, state_epoch: int, affected_props: Array) -> void
publish_prop_state(prop_id: String, quadrant: String, state_name: String, bound_entry_id: String) -> void
publish_cursor_stage(stage: int, unlocked_verb: String = "") -> void
publish_light_phase(phase: String, duration: float, act_idx: int = -1) -> void
publish_visual_audio_cue(cue_id: String, caption_text: String, quad_id: String = "QUAD_DESK", world_pos: Vector3 = Vector3.ZERO) -> void
publish_settings(settings: Dictionary) -> void
request_board_hitstop(duration_sec: float = 0.035) -> void
prepare_shutdown() -> void        # = disconnect_all_bridges()
disconnect_all_bridges() -> void  # 断开顶层与三桥全部连接
```
载荷字典发出前 `duplicate(true)`，从不缓存 Node 引用。

## 2. `StateLedgerDomain`（`res://scripts/domain/state_ledger_domain.gd`，tech-2）
```
func _init(base_dir: String = "user://", memory_only: bool = false) -> void
const SCHEMA_VERSION := 3
const SLOT_IDS := ["slot_1", "slot_2", "slot_3", "p0_showcase"]
const FORBIDDEN_KEYS := ["nudge_tier", "model_inference", "hesitation_ms", "drag_back_count"]
func load_or_recover() -> Dictionary      # {ok, status: "fresh"|"loaded"|"recovered_tmp"|"quarantined"|"migrated_v0"|"future_readonly", notice: String}
func is_read_only() -> bool               # schema_version > 3 时 true
func get_state() -> Dictionary            # 深拷贝
func get_active_slot_id() -> String
func set_active_slot(slot_id: String) -> Error
func get_slot(slot_id: String) -> Dictionary   # 深拷贝，不存在返回 {}
func reset_slot(slot_id: String, run_mode: String) -> Dictionary   # 结果字典同下
func commit_entry(slot_id: String, entry: Dictionary) -> Dictionary # 同 entry_id 覆盖；{ok, error: int, state_epoch: int, entry_id: String}
func set_prop_state(slot_id: String, prop_id: String, state_name: String, bound_entry_id: String) -> Dictionary
func delete_memory(slot_id: String, entry_id: String) -> Dictionary # 5 步；{ok, error, state_epoch, affected_props: Array}
func has_active_cause(slot_id: String, prop_id: String) -> bool
func compile_soul_md(slot_id: String) -> String
func clone_readonly_snapshot(slot_id: String) -> Dictionary
```
所有写操作走同一 `_commit(next_state) -> Error`：`_assert_privacy_clean` → `.tmp` → flush/close → 读回解析且 `schema_version==3` → `rename_absolute` → 才替换内存 → 派生 `soul.md`（失败仅 `push_warning`）。`memory_only=true` 时跳过磁盘、仍执行校验与内存替换。

## 3. `MetaCodexDomain` / `SettingsDomain`（tech-3）
```
MetaCodexDomain._init(base_dir: String = "user://", memory_only: bool = false)
  load() -> Error ; save() -> Error ; get_data() -> Dictionary
  record_witnessed(life_pack: String, variant_id: String, prop_ids: Array) -> Error
  record_run_completed(slot_id: String, finale_variant: String) -> Error
SettingsDomain._init(base_dir: String = "user://", memory_only: bool = false)
  const FONT_SCALES := [1.0, 1.2, 1.35]
  load() -> Error ; save() -> Error ; get_all() -> Dictionary
  get_setting(key: String, default_value: Variant = null) -> Variant
  set_setting(key: String, value: Variant) -> Error   # 校验未知键/非法值返回 ERR_INVALID_PARAMETER
  get_font_scale() -> float
  is_reconcile_blocked() -> bool
```

## 4. `SoulLedger`（Autoload #2，`res://scripts/core/soul_ledger.gd`，tech-4）
```
var state: StateLedgerDomain ; var codex: MetaCodexDomain ; var settings: SettingsDomain ; var config  # ConfigRegistry 或 null
# 兼容旧 SoulJournal（tests/rehearse.gd 与 main.gd 依赖，逐项保留）：
const MD_PATH := "user://soul.md"
var entries: Array[Dictionary]   # 每项 {act:int, tag, struck, kept}
var preview: bool
reset_run() ; record_act(act_index: int, struck_text: String, kept_text: String, tag: String) ; remove_act(act_index: int) -> Error
# v8 API：
commit_entry(entry: Dictionary) -> Dictionary
delete_memory(entry_id: String) -> Dictionary        # domain ok 后才调 EventBus.publish_entry_hard_deleted
set_prop_state(prop_id: String, quadrant: String, state_name: String, bound_entry_id: String) -> Dictionary
enter_chapter_replay(slot_id: String) -> void ; exit_chapter_replay() -> void ; is_replay_mode() -> bool
set_setting(key: String, value: Variant) -> Error    # 成功后 EventBus.publish_settings
flush_and_clear() -> void ; prepare_shutdown() -> void
```
测试隔离：命令行含 `--smoke-test` / `--capture-shots` / `--rehearse` 且无 `--allow-disk-save` 时 `memory_only=true`（与旧 `preview` 一致）。
`EventBus` 通过 `get_node_or_null("/root/EventBus")` 取得，缺失时静默跳过发布。
