class_name FinaleMatchCutDirector
extends Node
## 22.0s 五拍《同一张桌子，三个晚上》终幕零黑屏匹配剪辑导演（M10 / M13）。
## 铁律：严禁任何全屏黑屏 fade_to_black；严格只读 SoulLedger/SoulJournal；硬删条目零回响。

signal beat_started(beat_index: int, beat_id: String, title_text: String)
signal paper_backlight_changed(intensity: float, crease_reveal: float)
signal finale_completed(summary: Dictionary)

const TOTAL_DURATION_SEC: float = 22.0
const PHASES: Array[String] = ["night", "lamp", "overcast", "dusk", "morning"]
const FORBIDDEN_PRIVACY_KEYS: Array[String] = [
	"nudge_tier",
	"model_inference",
	"hesitation_ms",
	"drag_back_count",
]

const SAFETY_GUARDRAILS_PATH: String = "res://scripts/domain/safety_guardrails.gd"
const PROPS_CATALOG_PATH: String = "res://data/props_catalog.json"

## 五拍精确时间轴（0.0s -> 22.0s，双轨平权固定总长）
const BEATS: Array[Dictionary] = [
	{
		"index": 1,
		"id": "beat_1_rain_night",
		"title": "第一个晚上 · 雨夜",
		"start": 0.0,
		"end": 4.2,
		"phase": "night",
	},
	{
		"index": 2,
		"id": "beat_2_warm_traces",
		"title": "留下的痕迹 · 暖灯",
		"start": 4.2,
		"end": 8.8,
		"phase": "lamp",
	},
	{
		"index": 3,
		"id": "beat_3_overcast_dusk",
		"title": "第二个晚上 · 阴天与黄昏交叠",
		"start": 8.8,
		"end": 13.6,
		"phase": "overcast",
	},
	{
		"index": 4,
		"id": "beat_4_paper_backlight",
		"title": "纸背折痕透光",
		"start": 13.6,
		"end": 18.2,
		"phase": "dusk",
	},
	{
		"index": 5,
		"id": "beat_5_morning_pullback",
		"title": "第三个晚上 · 晨光",
		"start": 18.2,
		"end": 22.0,
		"phase": "morning",
	},
]

const PHASE_TRANSITION_DUR: Dictionary = {
	"night": 0.65,
	"lamp": 1.15,
	"overcast": 1.35,
	"dusk": 1.75,
	"morning": 1.55,
}

## 与 DeskWorld / CameraRig 8 机位对齐的基准构图（Y=0 为桌面顶面）
const POSES: Dictionary = {
	"TITLE": {
		"pos": Vector3(0.15, 0.95, 1.93),
		"target": Vector3(0.0, 0.21, 0.0),
		"fov": 40.0,
	},
	"QUAD_DESK": {
		"pos": Vector3(0.0, 1.78, 1.48),
		"target": Vector3(0.0, 0.02, 0.04),
		"fov": 40.0,
	},
	"QUAD_KITCHEN_CORNER": {
		"pos": Vector3(-0.72, 0.78, 1.10),
		"target": Vector3(-1.28, 0.14, 0.16),
		"fov": 35.0,
	},
	"QUAD_SHELF": {
		"pos": Vector3(0.76, 0.72, 0.74),
		"target": Vector3(0.58, 0.18, -0.66),
		"fov": 36.0,
	},
	"JOURNAL_FOCUS": {
		"pos": Vector3(0.16, 1.08, 0.88),
		"target": Vector3(0.04, 0.03, 0.08),
		"fov": 33.0,
	},
	"END": {
		"pos": Vector3(0.0, 0.72, 1.54),
		"target": Vector3(0.02, 0.25, -0.02),
		"fov": 38.0,
	},
}

const DEFAULT_ACT_PROPS: Dictionary = {
	0: "prop_noodle_bowl",
	1: "prop_mug_warm",
	2: "prop_sticky_note",
	3: "prop_potted_sprout",
	4: "prop_wax_letter",
}

const ENDING_TITLES_FALLBACK: Dictionary = {
	"END_FIRM_BOUNDARY": "安全边界",
	"END_FOLDED_DRAWER": "暂存抽屉",
	"END_QUIET_PRESENCE": "静音在场",
	"END_SELF_CARE_ANCHOR": "自我照料",
	"END_CANDID_GIFT": "赤诚落笔",
	"END_UNSPOKEN_WARMTH": "含蓄留白",
}

var _camera_rig: Node = null
var _lighting_director: Node = null
var _props_manager: Node = null
var _polaroid_gallery: Node = null
var _vfx_coordinator: Node = null
var _paper_backlight_mat: ShaderMaterial = null

var _playing: bool = false
var _elapsed: float = 0.0
var _current_beat: int = 0
var _reduced_motion: bool = false
var _was_skipped: bool = false
var _beat3_dusk_triggered: bool = false
var _beat3_props_evolved: bool = false
var _beat2_highlight_cursor: int = -1
var _backlight_peak: float = 0.0
var _last_backlight_intensity: float = 0.0
var _last_crease_reveal: float = 0.0

var _snapshot: Dictionary = {}
var _surviving_entries: Array[Dictionary] = []
var _surviving_entry_ids: Dictionary = {}
var _surviving_props: Array[Dictionary] = []
var _revealed_lines: Array[String] = []
var _route_keep_lines: Array[String] = []
var _folded_draft_lines: Array[String] = []
var _prop_anchors_2d: Dictionary = {}
var _last_summary: Dictionary = {}

var _bus_connected: bool = false


func _ready() -> void:
	set_process(false)
	_load_prop_anchors_catalog()
	_sync_settings_from_ledger()
	_connect_event_bus()


func _exit_tree() -> void:
	stop_finale()
	_disconnect_event_bus()
	_camera_rig = null
	_lighting_director = null
	_props_manager = null
	_polaroid_gallery = null
	_vfx_coordinator = null
	_paper_backlight_mat = null
	_snapshot.clear()
	_surviving_entries.clear()
	_surviving_entry_ids.clear()
	_surviving_props.clear()
	_revealed_lines.clear()
	_route_keep_lines.clear()
	_folded_draft_lines.clear()
	_prop_anchors_2d.clear()


## 注入外部场景控制器引用（全部允许为空并做有效性防护）。
func setup(camera_rig: Variant, lighting_director: Variant, props_manager: Variant = null) -> void:
	_camera_rig = camera_rig as Node if (camera_rig is Node and is_instance_valid(camera_rig)) else null
	_lighting_director = lighting_director as Node if (lighting_director is Node and is_instance_valid(lighting_director)) else null
	_props_manager = props_manager as Node if (props_manager is Node and is_instance_valid(props_manager)) else null
	_discover_optional_siblings()


## 可选注入纸背透光材质与拍立得画廊引用。
func bind_paper_and_gallery(paper_mat: ShaderMaterial = null, polaroid_gallery: Variant = null, vfx_coord: Variant = null) -> void:
	_paper_backlight_mat = paper_mat
	if polaroid_gallery is Node and is_instance_valid(polaroid_gallery):
		_polaroid_gallery = polaroid_gallery as Node
	if vfx_coord is Node and is_instance_valid(vfx_coord):
		_vfx_coordinator = vfx_coord as Node


func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled


func is_reduced_motion() -> bool:
	return _reduced_motion


func is_playing() -> bool:
	return _playing


func get_elapsed() -> float:
	return _elapsed


func get_current_beat() -> int:
	return _current_beat


func get_revealed_lines() -> Array[String]:
	return _revealed_lines.duplicate()


func get_last_summary() -> Dictionary:
	return _last_summary.duplicate(true)


## 启动 22.0s 五拍终幕匹配剪辑（零黑屏、只读账本）。
func start_finale(ledger_override: Dictionary = {}) -> void:
	if _playing:
		stop_finale()
	_discover_optional_siblings()
	_sync_settings_from_ledger()
	_prepare_readonly_ledger(ledger_override)

	_playing = true
	_was_skipped = false
	_elapsed = 0.0
	_current_beat = 0
	_beat3_dusk_triggered = false
	_beat3_props_evolved = false
	_beat2_highlight_cursor = -1
	_backlight_peak = 0.0
	_set_backlight(0.0, 0.0)

	_lock_camera_parallax_for_cutscene(true)
	_enter_beat(1)
	_update_continuous_choreography(0.0)
	set_process(true)


## 兼容 M13 异步协程调用方式。
func play_finale_22s(ledger_override: Dictionary = {}) -> Dictionary:
	start_finale(ledger_override)
	if _playing:
		var summary: Dictionary = await finale_completed
		return summary
	return _last_summary.duplicate(true)


## 立即中止终幕播放并复位镜头锁（不发 finale_completed）。
func stop_finale() -> void:
	var was_active: bool = _playing
	_playing = false
	set_process(false)
	if was_active:
		_clear_hovered_polaroid()
		_lock_camera_parallax_for_cutscene(false)


## 平滑跳至终幕收尾态（晨光 + END 机位 + 真实物件终态，零黑屏），立即发出 finale_completed。
func skip_to_end() -> void:
	if not _playing and _snapshot.is_empty():
		_sync_settings_from_ledger()
		_prepare_readonly_ledger({})
	_was_skipped = true
	_elapsed = TOTAL_DURATION_SEC
	_playing = false
	set_process(false)

	_evolve_cross_week_props(false)
	_apply_light_phase("morning", 0.25 if _reduced_motion else 0.45, 4)
	_apply_camera_preset("END", _reduced_motion)
	if not _revealed_lines.is_empty() or not _folded_draft_lines.is_empty():
		_backlight_peak = maxf(_backlight_peak, 0.85)
		_set_backlight(0.28, 1.0)
	else:
		_set_backlight(0.0, 0.0)
	_clear_hovered_polaroid()
	_lock_camera_parallax_for_cutscene(false)
	_current_beat = 5
	_play_audio_beat_cue(5, TOTAL_DURATION_SEC)

	var summary: Dictionary = _build_finale_summary()
	_last_summary = summary.duplicate(true)
	finale_completed.emit(summary)


func _process(delta: float) -> void:
	if not _playing:
		set_process(false)
		return
	var safe_dt: float = clampf(delta, 0.0, 0.25)
	_elapsed = minf(_elapsed + safe_dt, TOTAL_DURATION_SEC)

	var target_beat: int = _resolve_beat_index(_elapsed)
	while _current_beat < target_beat:
		_enter_beat(_current_beat + 1)

	_update_continuous_choreography(_elapsed)

	if _elapsed >= TOTAL_DURATION_SEC - 0.0001:
		_finish_naturally()


func _resolve_beat_index(t_sec: float) -> int:
	for i: int in range(BEATS.size()):
		var b: Dictionary = BEATS[i]
		var end_t: float = float(b.get("end", TOTAL_DURATION_SEC))
		if t_sec < end_t or i == BEATS.size() - 1:
			return int(b.get("index", i + 1))
	return 5


func _enter_beat(beat_idx: int) -> void:
	_current_beat = beat_idx
	var meta: Dictionary = _get_beat_meta(beat_idx)
	var beat_id: String = String(meta.get("id", "beat_%d" % beat_idx))
	var title_text: String = String(meta.get("title", ""))
	var phase_id: String = String(meta.get("phase", "night"))

	match beat_idx:
		1:
			# Beat 1 (0.0s - 4.2s): 第一个晚上 · 雨夜 —— n0_snapshot 初始态（State_cold、冷雨声、微光台灯），TITLE -> QUAD_DESK
			_apply_light_phase(phase_id, 0.35 if _reduced_motion else float(PHASE_TRANSITION_DUR.get("night", 0.65)), 0)
			_apply_n0_initial_props()
			_pulse_lamp_gentle(0.08, 0.55)
			if _reduced_motion:
				_apply_camera_preset("TITLE", true)
			else:
				_apply_custom_pose_dict(_pose_for("TITLE"), true)
			_play_audio_ambience("night")
			_play_audio_beat_cue(1, _elapsed)
		2:
			# Beat 2 (4.2s - 8.8s): 留下的痕迹 · 暖灯 —— 仅高亮未被硬删的真实叙事纪念物
			_apply_light_phase("lamp", _scaled_phase_dur("lamp"), 1)
			_pulse_lamp_gentle(0.18, 0.65)
			if _reduced_motion:
				_apply_camera_preset("QUAD_DESK", false)
			_play_audio_ambience("lamp")
			_play_audio_beat_cue(2, _elapsed)
			_beat2_highlight_cursor = -1
		3:
			# Beat 3 (8.8s - 13.6s): 第二个晚上 · 阴天与黄昏交叠 —— overcast -> dusk + 跨周多态物件真实演变
			_apply_light_phase("overcast", _scaled_phase_dur("overcast"), 2)
			_evolve_cross_week_props(not _reduced_motion)
			_beat3_props_evolved = true
			if _reduced_motion:
				_apply_camera_preset("QUAD_SHELF", false)
			_play_audio_ambience("overcast")
			_play_audio_beat_cue(3, _elapsed)
		4:
			# Beat 4 (13.6s - 18.2s): 纸背折痕透光 —— 机位推进 JOURNAL_FOCUS，驱动 paper_backlight_changed
			_clear_hovered_polaroid()
			if _reduced_motion:
				_apply_camera_preset("JOURNAL_FOCUS", false)
			_pulse_lamp_gentle(0.16, 0.85)
			_play_audio_beat_cue(4, _elapsed)
		5:
			# Beat 5 (18.2s - 22.0s): 第三个晚上 · 晨光 —— morning 晨光洒满桌面，机位缓退至 END
			_apply_light_phase("morning", _scaled_phase_dur("morning"), 4)
			if _reduced_motion:
				_apply_camera_preset("END", false)
			_play_audio_ambience("morning")
			_play_audio_beat_cue(5, _elapsed)

	beat_started.emit(beat_idx, beat_id, title_text)


func _update_continuous_choreography(t_sec: float) -> void:
	match _current_beat:
		1:
			var u1: float = _beat_progress(1, t_sec)
			if _reduced_motion:
				if u1 >= 0.35 and _get_camera_preset_safe() != "QUAD_DESK":
					_apply_camera_preset("QUAD_DESK", false)
			else:
				var eased1: float = _smooth_quint_in_out(u1)
				_lerp_camera_poses(_pose_for("TITLE"), _pose_for("QUAD_DESK"), eased1)
		2:
			var u2: float = _beat_progress(2, t_sec)
			_step_beat2_keepsake_highlights(u2)
		3:
			var u3: float = _beat_progress(3, t_sec)
			# 11.1s 附近由阴天平滑叠入蜜橘黄昏光相（零黑屏光温交叠）
			if not _beat3_dusk_triggered and u3 >= 0.48:
				_beat3_dusk_triggered = true
				_apply_light_phase("dusk", _scaled_phase_dur("dusk"), 3)
				_pulse_lamp_gentle(0.14, 0.70)
				_play_audio_ambience("dusk")
				_highlight_polaroid_if_present()
			if not _reduced_motion:
				var kitchen_pose: Dictionary = _pose_for("QUAD_KITCHEN_CORNER")
				var shelf_pose: Dictionary = _pose_for("QUAD_SHELF")
				var desk_pose: Dictionary = _pose_for("QUAD_DESK")
				if u3 < 0.48:
					var k_a: float = _smoothstep01(u3 / 0.48)
					_lerp_camera_poses(desk_pose, kitchen_pose, k_a * 0.72)
				else:
					var from_mid: Dictionary = _blend_pose_dicts(desk_pose, kitchen_pose, 0.72)
					var k_b: float = _smoothstep01((u3 - 0.48) / 0.52)
					_lerp_camera_poses(from_mid, shelf_pose, k_b * 0.78)
		4:
			var u4: float = _beat_progress(4, t_sec)
			if not _reduced_motion:
				var from_shelf: Dictionary = _blend_pose_dicts(_pose_for("QUAD_DESK"), _pose_for("QUAD_SHELF"), 0.78)
				var focus_k: float = _smoothstep01(minf(u4 / 0.42, 1.0))
				_lerp_camera_poses(from_shelf, _pose_for("JOURNAL_FOCUS"), focus_k)
			# 驱动纸背折痕透光曲线：即使 0 条记录也温和呼吸透光，但绝不凭空编造文字
			var has_real_trace: bool = (not _revealed_lines.is_empty()) or (not _folded_draft_lines.is_empty())
			var peak_scale: float = 1.0 if has_real_trace else 0.42
			var rise: float = _smoothstep01(minf(u4 / 0.58, 1.0))
			var settle: float = 1.0 - 0.14 * _smoothstep01(maxf((u4 - 0.68) / 0.32, 0.0))
			var intensity: float = clampf(rise * settle * peak_scale, 0.0, 1.0)
			var crease: float = clampf(_smoothstep01(minf(u4 / 0.82, 1.0)) * (1.0 if has_real_trace else 0.35), 0.0, 1.0)
			_backlight_peak = maxf(_backlight_peak, intensity)
			_set_backlight(intensity, crease)
		5:
			var u5: float = _beat_progress(5, t_sec)
			if not _reduced_motion:
				# 18.2s - 20.8s 平滑缓退至 END，20.8s - 22.0s 安稳静置呼吸
				var pull_k: float = _smooth_quint_in_out(minf(u5 / 0.72, 1.0))
				var end_pose: Dictionary = _pose_for("END")
				if u5 > 0.72:
					var breath: float = sin((t_sec - 20.8) * TAU * 0.28) * 0.006
					end_pose = end_pose.duplicate(true)
					end_pose["pos"] = (end_pose.get("pos", Vector3.ZERO) as Vector3) + Vector3(0.0, breath, 0.0)
				_lerp_camera_poses(_pose_for("JOURNAL_FOCUS"), end_pose, pull_k)
			var fade_k: float = _smoothstep01(minf(u5 / 0.75, 1.0))
			var rest_intensity: float = lerpf(_last_backlight_intensity, 0.26 if _backlight_peak > 0.5 else 0.08, fade_k * 0.25)
			_set_backlight(rest_intensity, _last_crease_reveal)


func _finish_naturally() -> void:
	_playing = false
	set_process(false)
	_elapsed = TOTAL_DURATION_SEC
	_apply_camera_preset("END", _reduced_motion)
	_clear_hovered_polaroid()
	_lock_camera_parallax_for_cutscene(false)

	var summary: Dictionary = _build_finale_summary()
	_last_summary = summary.duplicate(true)
	finale_completed.emit(summary)


# ───────── Beat 2 / Beat 3 真实账本驱动的物件编排（硬删零回响） ─────────

func _apply_n0_initial_props() -> void:
	# Beat 1 回到第一晚初始状态：面碗统一展示初始冷态 State_cold（只改渲染多态，不写 SoulLedger）
	if _props_manager != null and is_instance_valid(_props_manager):
		if _props_manager.has_method("spawn_or_update_prop"):
			_props_manager.call("spawn_or_update_prop", "prop_noodle_bowl", "cold_oily", "", false)
		elif _props_manager.has_method("set_prop_state"):
			_props_manager.call("set_prop_state", "prop_noodle_bowl", "cold_oily", false)
	var n0: Dictionary = _get_sanitized_n0()
	if bool(n0.get("phone_flipped", false)) and _props_manager != null and is_instance_valid(_props_manager):
		if _props_manager.has_method("spawn_or_update_prop"):
			_props_manager.call("spawn_or_update_prop", "prop_phone", "screen_off_quiet", String(n0.get("source_entry_id", "")), false)


func _step_beat2_keepsake_highlights(beat_u: float) -> void:
	var total: int = _surviving_props.size()
	if total <= 0:
		# 玩家已硬删全部记录或未留下纪念物：保持暖灯静照空桌面，绝不捏造任何物件回响
		if not _reduced_motion:
			_apply_custom_pose_dict(_pose_for("QUAD_DESK"), false)
		return

	var slot_idx: int = clampi(int(floor(beat_u * float(total))), 0, total - 1)
	if slot_idx != _beat2_highlight_cursor:
		_beat2_highlight_cursor = slot_idx
		var item: Dictionary = _surviving_props[slot_idx]
		var prop_id: String = String(item.get("prop_id", ""))
		var state_name: String = String(item.get("state", "neutral_idle"))
		var bound_id: String = String(item.get("bound_entry_id", ""))
		# 二次硬删校验：若 bound_id 非空且不在存活列表中，严禁生成/高亮
		if not bound_id.is_empty() and not _surviving_entry_ids.has(bound_id):
			return
		if _props_manager != null and is_instance_valid(_props_manager):
			if _props_manager.has_method("spawn_or_update_prop"):
				_props_manager.call("spawn_or_update_prop", prop_id, state_name, bound_id, not _reduced_motion)
			elif _props_manager.has_method("set_prop_state"):
				_props_manager.call("set_prop_state", prop_id, state_name, not _reduced_motion)
		_pulse_lamp_gentle(0.12, 0.35)
		_play_soft_keepsake_cue(prop_id)

	if not _reduced_motion and _beat2_highlight_cursor >= 0 and _beat2_highlight_cursor < total:
		var cur_item: Dictionary = _surviving_props[_beat2_highlight_cursor]
		var pid: String = String(cur_item.get("prop_id", ""))
		var anchor_xz: Vector2 = _prop_anchors_2d.get(pid, Vector2.ZERO) as Vector2
		var base_desk: Dictionary = _pose_for("QUAD_DESK")
		var nudged: Dictionary = base_desk.duplicate(true)
		var base_target: Vector3 = base_desk.get("target", Vector3.ZERO) as Vector3
		var nudge_vec: Vector3 = Vector3(clampf(anchor_xz.x * 0.14, -0.22, 0.22), 0.0, clampf(anchor_xz.y * 0.12, -0.16, 0.16))
		nudged["target"] = base_target.lerp(base_target + nudge_vec, 0.65)
		nudged["fov"] = 38.6
		_apply_custom_pose_dict(nudged, false)


func _evolve_cross_week_props(animate: bool) -> void:
	if _props_manager == null or not is_instance_valid(_props_manager):
		return
	var clean_room_props: Dictionary = {}
	for item: Dictionary in _surviving_props:
		var pid: String = String(item.get("prop_id", ""))
		var st: String = String(item.get("state", ""))
		var bid: String = String(item.get("bound_entry_id", ""))
		if pid.is_empty() or st.is_empty():
			continue
		if not bid.is_empty() and not _surviving_entry_ids.has(bid):
			continue
		clean_room_props[pid] = {
			"state": st,
			"bound_entry_id": null if bid.is_empty() else bid,
		}

	# 若 n0_snapshot 真实热过面且对应源条目未被硬删，而 room_props 未显式覆盖面碗，则同步真实达成的热面态
	var n0: Dictionary = _get_sanitized_n0()
	if not clean_room_props.has("prop_noodle_bowl"):
		if bool(n0.get("heated_noodle", false)):
			var n0_src: String = String(n0.get("source_entry_id", ""))
			clean_room_props["prop_noodle_bowl"] = {
				"state": "warm_double_egg",
				"bound_entry_id": null if n0_src.is_empty() else n0_src,
			}

	if _props_manager.has_method("sync_from_ledger_snapshot"):
		_props_manager.call("sync_from_ledger_snapshot", clean_room_props)
	for pid_key: Variant in clean_room_props.keys():
		var prop_id: String = String(pid_key)
		var row: Dictionary = clean_room_props[prop_id] as Dictionary
		var st_name: String = String(row.get("state", "neutral_idle"))
		var bound_val: Variant = row.get("bound_entry_id", null)
		var bound_str: String = "" if bound_val == null else String(bound_val)
		if _props_manager.has_method("set_prop_state"):
			var ok: Variant = _props_manager.call("set_prop_state", prop_id, st_name, animate)
			if not bool(ok) and _props_manager.has_method("spawn_or_update_prop"):
				_props_manager.call("spawn_or_update_prop", prop_id, st_name, bound_str, animate)
		elif _props_manager.has_method("spawn_or_update_prop"):
			_props_manager.call("spawn_or_update_prop", prop_id, st_name, bound_str, animate)


func _highlight_polaroid_if_present() -> void:
	if _polaroid_gallery == null or not is_instance_valid(_polaroid_gallery):
		return
	if _surviving_entries.is_empty():
		return
	if _polaroid_gallery.has_method("set_hovered_card"):
		var n0: Dictionary = _get_sanitized_n0()
		var card_id: String = "polaroid_01_noodles" if bool(n0.get("heated_noodle", false)) else "polaroid_03_sunset_tea"
		_polaroid_gallery.call("set_hovered_card", card_id)


func _clear_hovered_polaroid() -> void:
	if _polaroid_gallery != null and is_instance_valid(_polaroid_gallery) and _polaroid_gallery.has_method("set_hovered_card"):
		_polaroid_gallery.call("set_hovered_card", "")


# ───────── 严格只读 SoulLedger / SoulJournal 解析与隐私清洗 ─────────

func _prepare_readonly_ledger(ledger_override: Dictionary) -> void:
	_snapshot.clear()
	_surviving_entries.clear()
	_surviving_entry_ids.clear()
	_surviving_props.clear()
	_revealed_lines.clear()
	_route_keep_lines.clear()
	_folded_draft_lines.clear()

	var raw_slot: Dictionary = {}
	if not ledger_override.is_empty():
		raw_slot = _unwrap_and_sanitize_slot(ledger_override)
	else:
		raw_slot = _read_slot_from_autoload()

	_snapshot = raw_slot

	var pa: Dictionary = _as_dict(_snapshot.get("player_action", {}))
	var raw_entries: Array = _as_array(pa.get("entries", []))
	for raw_e: Variant in raw_entries:
		if not (raw_e is Dictionary):
			continue
		var e: Dictionary = _scrub_privacy_keys((raw_e as Dictionary).duplicate(true)) as Dictionary
		var eid: String = String(e.get("entry_id", "")).strip_edges()
		if eid.is_empty():
			continue
		_surviving_entries.append(e)
		_surviving_entry_ids[eid] = e

		var kept_text: String = _join_segments(_as_array(e.get("kept_segments", [])))
		var struck_list: Array = _as_array(e.get("struck_segments", []))
		if not kept_text.is_empty():
			_revealed_lines.append(kept_text)
			if struck_list.is_empty() or bool(e.get("is_route_keep", false)):
				_route_keep_lines.append(kept_text)

	# 仅保留 source_entry_id 仍存活（或无外键）的折叠未发草稿，严防已硬删草稿借尸还魂
	var raw_drafts: Array = _as_array(pa.get("withdrawn_drafts", []))
	for raw_d: Variant in raw_drafts:
		if not (raw_d is Dictionary):
			continue
		var d: Dictionary = raw_d as Dictionary
		var src_id: String = _nullable_str(d.get("source_entry_id", null))
		if not src_id.is_empty() and not _surviving_entry_ids.has(src_id):
			continue
		var d_text: String = String(d.get("text", "")).strip_edges()
		if not d_text.is_empty():
			_folded_draft_lines.append(d_text)

	# 构建存活纪念物列表（综合 room_props 与存活 entries.bound_prop_id，严格剔除已删外键与中性默认态）
	var room_props: Dictionary = _as_dict(_snapshot.get("room_props", {}))
	var seen_props: Dictionary = {}

	for e_item: Dictionary in _surviving_entries:
		var eid2: String = String(e_item.get("entry_id", ""))
		var bprop: String = _nullable_str(e_item.get("bound_prop_id", null))
		if bprop.is_empty():
			continue
		var p_state: String = "warm_halo"
		if room_props.has(bprop) and room_props[bprop] is Dictionary:
			var rp: Dictionary = room_props[bprop] as Dictionary
			var rp_bound: String = _nullable_str(rp.get("bound_entry_id", null))
			if not rp_bound.is_empty() and not _surviving_entry_ids.has(rp_bound):
				continue
			p_state = String(rp.get("state", "neutral_idle"))
		if p_state == "default" or p_state.is_empty():
			continue
		seen_props[bprop] = true
		_surviving_props.append({
			"prop_id": bprop,
			"state": p_state,
			"bound_entry_id": eid2,
		})

	for pid_v: Variant in room_props.keys():
		var pid: String = String(pid_v)
		if pid.is_empty() or seen_props.has(pid):
			continue
		var p_row: Dictionary = _as_dict(room_props.get(pid, {}))
		var st_val: String = String(p_row.get("state", "default"))
		if st_val == "default" or st_val == "neutral_idle" or st_val.is_empty():
			continue
		var b_eid: String = _nullable_str(p_row.get("bound_entry_id", null))
		# 若绑定了某 entry_id 但该 entry 已被玩家硬删，严禁展示该物件！
		if not b_eid.is_empty() and not _surviving_entry_ids.has(b_eid):
			continue
		seen_props[pid] = true
		_surviving_props.append({
			"prop_id": pid,
			"state": st_val,
			"bound_entry_id": b_eid,
		})


func _read_slot_from_autoload() -> Dictionary:
	if not is_inside_tree():
		return _empty_neutral_slot()
	var ledger: Node = get_node_or_null("/root/SoulLedger")
	if ledger == null:
		ledger = get_node_or_null("/root/SoulJournal")
	if ledger == null:
		return _empty_neutral_slot()

	# 1. 只读章节回看沙箱优先
	if ledger.has_method("is_replay_mode") and bool(ledger.call("is_replay_mode")):
		if ledger.has_method("get_replay_snapshot"):
			var snap: Variant = ledger.call("get_replay_snapshot")
			if snap is Dictionary and not (snap as Dictionary).is_empty():
				return _unwrap_and_sanitize_slot(snap as Dictionary)

	# 2. v8 StateLedgerDomain 只读快照接口
	var state_dom: Variant = ledger.get("state")
	if state_dom != null and state_dom is Object:
		var dom_obj: Object = state_dom as Object
		var slot_id: String = "slot_1"
		if dom_obj.has_method("get_active_slot_id"):
			slot_id = String(dom_obj.call("get_active_slot_id"))
		if dom_obj.has_method("clone_readonly_snapshot"):
			var cloned: Variant = dom_obj.call("clone_readonly_snapshot", slot_id)
			if cloned is Dictionary and not (cloned as Dictionary).is_empty():
				var slot_dict: Dictionary = _unwrap_and_sanitize_slot(cloned as Dictionary)
				# 若新槽为空但旧兼容层 SoulLedger.entries 有记录（如 P0 短笺流），仅吸收旧层真实未删行
				if _as_array(_as_dict(slot_dict.get("player_action", {})).get("entries", [])).is_empty():
					var legacy_merged: Dictionary = _merge_legacy_entries_if_any(ledger, slot_dict)
					return legacy_merged
				return slot_dict
		elif dom_obj.has_method("get_slot"):
			var sl: Variant = dom_obj.call("get_slot", slot_id)
			if sl is Dictionary and not (sl as Dictionary).is_empty():
				return _merge_legacy_entries_if_any(ledger, _unwrap_and_sanitize_slot(sl as Dictionary))

	# 3. 旧版 SoulJournal 兼容壳（仅含 entries: [{act, tag, struck, kept}]）
	return _merge_legacy_entries_if_any(ledger, _empty_neutral_slot())


func _merge_legacy_entries_if_any(ledger: Node, base_slot: Dictionary) -> Dictionary:
	var raw_legacy: Variant = ledger.get("entries")
	if not (raw_legacy is Array) or (raw_legacy as Array).is_empty():
		return base_slot
	var out: Dictionary = base_slot.duplicate(true)
	var pa: Dictionary = _as_dict(out.get("player_action", {}))
	var entries_arr: Array = []
	var leg_arr: Array = raw_legacy as Array
	for i: int in range(leg_arr.size()):
		var row_v: Variant = leg_arr[i]
		if not (row_v is Dictionary):
			continue
		var row: Dictionary = row_v as Dictionary
		var act_idx: int = int(row.get("act", i))
		var kept_s: String = String(row.get("kept", "")).strip_edges()
		var struck_s: String = String(row.get("struck", "")).strip_edges()
		var eid: String = "legacy_act_%d" % act_idx
		var default_prop: String = String(DEFAULT_ACT_PROPS.get(act_idx, ""))
		entries_arr.append({
			"entry_id": eid,
			"node_id": String(row.get("tag", "LEGACY")),
			"act": act_idx,
			"day": clampi(act_idx * 5 + 1, 1, 25),
			"column": "self_care",
			"quadrant": "QUAD_DESK",
			"verb": "VERB_STRIKE",
			"kept_segments": [] if kept_s.is_empty() else [kept_s],
			"struck_segments": [] if struck_s.is_empty() else [struck_s],
			"bound_prop_id": null if default_prop.is_empty() else default_prop,
			"delivery_state": "acted",
			"opt_in_reality": false,
		})
	pa["entries"] = entries_arr
	out["player_action"] = pa
	return out


func _unwrap_and_sanitize_slot(src: Dictionary) -> Dictionary:
	var clean_top: Dictionary = _scrub_privacy_keys(src.duplicate(true)) as Dictionary
	if clean_top.has("slots") and clean_top["slots"] is Dictionary:
		var slots: Dictionary = clean_top["slots"] as Dictionary
		var active_id: String = String(clean_top.get("active_slot_id", "slot_1"))
		if slots.has(active_id) and slots[active_id] is Dictionary:
			var picked: Dictionary = (slots[active_id] as Dictionary).duplicate(true)
			picked["slot_id"] = active_id
			return picked
		for k: Variant in slots.keys():
			if slots[k] is Dictionary:
				var first_sl: Dictionary = (slots[k] as Dictionary).duplicate(true)
				first_sl["slot_id"] = String(k)
				return first_sl
	return clean_top


func _scrub_privacy_keys(v: Variant) -> Variant:
	if v is Dictionary:
		var d: Dictionary = v as Dictionary
		var out: Dictionary = {}
		for k: Variant in d.keys():
			var ks: String = String(k)
			if FORBIDDEN_PRIVACY_KEYS.has(ks):
				continue
			out[k] = _scrub_privacy_keys(d[k])
		return out
	elif v is Array:
		var arr: Array = v as Array
		var out_arr: Array = []
		for item: Variant in arr:
			out_arr.append(_scrub_privacy_keys(item))
		return out_arr
	return v


func _get_sanitized_n0() -> Dictionary:
	var pa: Dictionary = _as_dict(_snapshot.get("player_action", {}))
	var n0: Dictionary = _as_dict(pa.get("n0_snapshot", {}))
	var src_id: String = _nullable_str(n0.get("source_entry_id", null))
	if not src_id.is_empty() and not _surviving_entry_ids.has(src_id):
		return {
			"source_entry_id": null,
			"heated_noodle": false,
			"opened_chopsticks": false,
			"struck_tokens": [],
			"phone_flipped": false,
		}
	return {
		"source_entry_id": src_id,
		"heated_noodle": bool(n0.get("heated_noodle", false)),
		"opened_chopsticks": bool(n0.get("opened_chopsticks", false)),
		"struck_tokens": _as_array(n0.get("struck_tokens", [])).duplicate(),
		"phone_flipped": bool(n0.get("phone_flipped", false)),
	}


func _empty_neutral_slot() -> Dictionary:
	return {
		"slot_id": "slot_1",
		"run_mode": "v1_full",
		"state_epoch": 1,
		"calendar_day": 25,
		"current_node_id": "",
		"safety_boundaries": [],
		"story_fact": {
			"life_pack": null,
			"n2_option": null,
			"route_resolution": {"mode": null, "primary": null, "secondary": null},
			"confirmed_facts": [],
			"counterpart_knows": [],
			"temporary_spaces": [],
			"closed_boundaries": [],
		},
		"player_action": {
			"n0_snapshot": {
				"source_entry_id": null,
				"heated_noodle": false,
				"opened_chopsticks": false,
				"struck_tokens": [],
				"phone_flipped": false,
			},
			"coping_trace": [],
			"entries": [],
			"withdrawn_drafts": [],
			"observed_kindness": [],
		},
		"room_props": {},
		"receipt_artifacts": [],
	}


# ───────── EventBus 与硬删实时响应 ─────────

func _connect_event_bus() -> void:
	if _bus_connected or not is_inside_tree():
		return
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus == null:
		return
	if bus.has_signal("settings_changed") and not bus.is_connected("settings_changed", _on_bus_settings_changed):
		bus.connect("settings_changed", _on_bus_settings_changed)
	if bus.has_signal("entry_hard_deleted") and not bus.is_connected("entry_hard_deleted", _on_bus_entry_hard_deleted):
		bus.connect("entry_hard_deleted", _on_bus_entry_hard_deleted)
	_bus_connected = true


func _disconnect_event_bus() -> void:
	if not _bus_connected:
		return
	var bus: Node = get_node_or_null("/root/EventBus") if is_inside_tree() else null
	if bus != null:
		if bus.has_signal("settings_changed") and bus.is_connected("settings_changed", _on_bus_settings_changed):
			bus.disconnect("settings_changed", _on_bus_settings_changed)
		if bus.has_signal("entry_hard_deleted") and bus.is_connected("entry_hard_deleted", _on_bus_entry_hard_deleted):
			bus.disconnect("entry_hard_deleted", _on_bus_entry_hard_deleted)
	_bus_connected = false


func _on_bus_settings_changed(settings: Dictionary) -> void:
	if settings.has("reduced_motion"):
		set_reduced_motion(bool(settings.get("reduced_motion", false)))
	elif settings.has("camera_reduce_motion"):
		set_reduced_motion(bool(settings.get("camera_reduce_motion", false)))


func _on_bus_entry_hard_deleted(entry_id: String, _state_epoch: int, _affected_props: Array) -> void:
	if entry_id.is_empty() or not _surviving_entry_ids.has(entry_id):
		return
	# 即使在 22s 终幕播放中途触发硬删，也立即从内存快照剥离并物理回滚，绝不残留半点回响
	_surviving_entry_ids.erase(entry_id)
	var next_entries: Array[Dictionary] = []
	for e: Dictionary in _surviving_entries:
		if String(e.get("entry_id", "")) != entry_id:
			next_entries.append(e)
	_surviving_entries = next_entries

	var next_props: Array[Dictionary] = []
	for p: Dictionary in _surviving_props:
		if String(p.get("bound_entry_id", "")) != entry_id:
			next_props.append(p)
	_surviving_props = next_props

	_revealed_lines.clear()
	_route_keep_lines.clear()
	for e2: Dictionary in _surviving_entries:
		var kt: String = _join_segments(_as_array(e2.get("kept_segments", [])))
		if not kt.is_empty():
			_revealed_lines.append(kt)
			if _as_array(e2.get("struck_segments", [])).is_empty():
				_route_keep_lines.append(kt)

	if _props_manager != null and is_instance_valid(_props_manager) and _props_manager.has_method("rollback_entry"):
		_props_manager.call("rollback_entry", entry_id)


func _sync_settings_from_ledger() -> void:
	if not is_inside_tree():
		return
	var ledger: Node = get_node_or_null("/root/SoulLedger")
	if ledger == null:
		return
	var settings_dom: Variant = ledger.get("settings")
	if settings_dom != null and settings_dom is Object and (settings_dom as Object).has_method("get_setting"):
		var rm: Variant = (settings_dom as Object).call("get_setting", "reduced_motion", _reduced_motion)
		_reduced_motion = bool(rm)


# ───────── 镜头 / 光影 / 纸背透光 / 音频安全桥接 ─────────

func _discover_optional_siblings() -> void:
	var p: Node = get_parent()
	if p == null:
		return
	if _camera_rig == null:
		var cr: Variant = p.get("camera_rig")
		if cr is Node and is_instance_valid(cr):
			_camera_rig = cr as Node
	if _lighting_director == null:
		var ld: Variant = p.get("lighting_director")
		if ld is Node and is_instance_valid(ld):
			_lighting_director = ld as Node
	if _props_manager == null:
		var pr: Variant = p.get("props_relay")
		if pr is Node and is_instance_valid(pr):
			_props_manager = pr as Node
	if _polaroid_gallery == null:
		var pg: Variant = p.get("polaroid_gallery")
		if pg is Node and is_instance_valid(pg):
			_polaroid_gallery = pg as Node
	if _vfx_coordinator == null:
		var vc: Variant = p.get("vfx_coordinator")
		if vc is Node and is_instance_valid(vc):
			_vfx_coordinator = vc as Node


func _apply_light_phase(phase_id: String, duration: float, act_idx: int = -1) -> void:
	var safe_phase: String = phase_id if PHASES.has(phase_id) else "night"
	var dur: float = maxf(0.0, duration)
	if _lighting_director != null and is_instance_valid(_lighting_director):
		if _lighting_director.has_method("set_phase"):
			_lighting_director.call("set_phase", safe_phase, dur)
		elif _lighting_director.has_method("set_light_phase"):
			_lighting_director.call("set_light_phase", safe_phase, dur)
	var parent_node: Node = get_parent()
	if parent_node != null and parent_node != _lighting_director and parent_node.has_method("set_light_phase"):
		parent_node.call("set_light_phase", safe_phase, dur)
	var bus: Node = get_node_or_null("/root/EventBus") if is_inside_tree() else null
	if bus != null and bus.has_method("publish_light_phase"):
		bus.call("publish_light_phase", safe_phase, dur, act_idx)


func _pulse_lamp_gentle(amount: float, decay_sec: float) -> void:
	var scaled_amt: float = amount * (0.45 if _reduced_motion else 1.0)
	if _lighting_director != null and is_instance_valid(_lighting_director) and _lighting_director.has_method("pulse_lamp"):
		_lighting_director.call("pulse_lamp", scaled_amt, decay_sec)
		return
	var parent_node: Node = get_parent()
	if parent_node != null and parent_node.has_method("pulse_lamp"):
		parent_node.call("pulse_lamp", scaled_amt)


func _apply_camera_preset(preset_id: String, instant: bool) -> void:
	if _camera_rig != null and is_instance_valid(_camera_rig):
		if _camera_rig.has_method("set_preset"):
			_camera_rig.call("set_preset", preset_id, instant)
			return
		elif _camera_rig.has_method("set_camera_preset"):
			_camera_rig.call("set_camera_preset", preset_id, instant)
			return
	var parent_node: Node = get_parent()
	if parent_node != null and parent_node.has_method("set_camera_preset"):
		var compat_id: String = "EDITOR" if preset_id == "QUAD_DESK" else preset_id
		parent_node.call("set_camera_preset", compat_id, instant)


func _get_camera_preset_safe() -> String:
	if _camera_rig != null and is_instance_valid(_camera_rig) and _camera_rig.has_method("get_current_preset"):
		return String(_camera_rig.call("get_current_preset"))
	return ""


func _apply_custom_pose_dict(pose: Dictionary, instant: bool) -> void:
	var pos: Vector3 = pose.get("pos", Vector3(0.0, 1.78, 1.48)) as Vector3
	var target: Vector3 = pose.get("target", Vector3.ZERO) as Vector3
	var fov: float = float(pose.get("fov", 40.0))
	if _camera_rig != null and is_instance_valid(_camera_rig):
		if _camera_rig.has_method("set_custom_pose"):
			_camera_rig.call("set_custom_pose", pos, target, fov, instant)
			return


func _lerp_camera_poses(from_pose: Dictionary, to_pose: Dictionary, weight: float) -> void:
	var blended: Dictionary = _blend_pose_dicts(from_pose, to_pose, weight)
	_apply_custom_pose_dict(blended, false)


func _blend_pose_dicts(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var k: float = clampf(t, 0.0, 1.0)
	var pos_a: Vector3 = a.get("pos", Vector3.ZERO) as Vector3
	var pos_b: Vector3 = b.get("pos", Vector3.ZERO) as Vector3
	var tgt_a: Vector3 = a.get("target", Vector3.ZERO) as Vector3
	var tgt_b: Vector3 = b.get("target", Vector3.ZERO) as Vector3
	var fov_a: float = float(a.get("fov", 40.0))
	var fov_b: float = float(b.get("fov", 40.0))
	return {
		"pos": pos_a.lerp(pos_b, k),
		"target": tgt_a.lerp(tgt_b, k),
		"fov": lerpf(fov_a, fov_b, k),
	}


func _lock_camera_parallax_for_cutscene(locked: bool) -> void:
	if _camera_rig == null or not is_instance_valid(_camera_rig):
		return
	if _camera_rig.has_method("set_parallax"):
		_camera_rig.call("set_parallax", Vector2.ZERO)
	if _camera_rig.has_method("set_drag_ray_locked"):
		_camera_rig.call("set_drag_ray_locked", locked)


func _set_backlight(intensity: float, crease_reveal: float) -> void:
	var clamped_i: float = clampf(intensity, 0.0, 1.0)
	var clamped_c: float = clampf(crease_reveal, 0.0, 1.0)
	if is_equal_approx(clamped_i, _last_backlight_intensity) and is_equal_approx(clamped_c, _last_crease_reveal) and _current_beat > 0:
		return
	_last_backlight_intensity = clamped_i
	_last_crease_reveal = clamped_c
	if _vfx_coordinator != null and is_instance_valid(_vfx_coordinator) and _paper_backlight_mat != null:
		if _vfx_coordinator.has_method("set_paper_backlight"):
			_vfx_coordinator.call("set_paper_backlight", _paper_backlight_mat, clamped_i)
	elif _paper_backlight_mat != null and _paper_backlight_mat.shader != null:
		_paper_backlight_mat.set_shader_parameter("backlight_amount", clamped_i)
	paper_backlight_changed.emit(clamped_i, clamped_c)


func _play_audio_ambience(phase_id: String) -> void:
	if not is_inside_tree():
		return
	var safe_phase: String = phase_id if PHASES.has(phase_id) else "night"
	var audio: Node = get_node_or_null("/root/AudioDirector")
	if audio != null and audio.has_method("ambience"):
		audio.call("ambience", safe_phase)


func _play_audio_beat_cue(beat_idx: int, t_sec: float) -> void:
	if not is_inside_tree():
		return
	var audio: Node = get_node_or_null("/root/AudioDirector")
	if audio != null and audio.has_method("play_finale_matchcut_cue"):
		audio.call("play_finale_matchcut_cue", beat_idx, t_sec)


func _play_soft_keepsake_cue(prop_id: String) -> void:
	if not is_inside_tree():
		return
	var audio: Node = get_node_or_null("/root/AudioDirector")
	if audio == null or not audio.has_method("play_cue"):
		return
	if prop_id.find("bowl") >= 0 or prop_id.find("mug") >= 0 or prop_id.find("chopsticks") >= 0:
		audio.call("play_cue", "FOLEY_CERAMIC_BOWL_TAP", Vector3.ZERO, -6.0)
	elif prop_id.find("note") >= 0 or prop_id.find("letter") >= 0:
		audio.call("play_cue", "FOLEY_PAPER_FOLD_CREASE", Vector3.ZERO, -6.0)


# ───────── 终幕结算摘要（供 FinaleReceiptUI / N5_LINGER 只读消费） ─────────

func _build_finale_summary() -> Dictionary:
	var ending_info: Dictionary = _resolve_ending_readonly()
	var ending_id: String = String(ending_info.get("ending_id", "END_UNSPOKEN_WARMTH"))
	var ending_title: String = String(ending_info.get("title_zh", ENDING_TITLES_FALLBACK.get(ending_id, "含蓄留白")))

	var highlighted_prop_ids: Array[String] = []
	for item: Dictionary in _surviving_props:
		var pid: String = String(item.get("prop_id", ""))
		var bid: String = String(item.get("bound_entry_id", ""))
		if not bid.is_empty() and not _surviving_entry_ids.has(bid):
			continue
		if not pid.is_empty() and not highlighted_prop_ids.has(pid):
			highlighted_prop_ids.append(pid)

	var surviving_ids: Array[String] = []
	for e: Dictionary in _surviving_entries:
		surviving_ids.append(String(e.get("entry_id", "")))

	var n0: Dictionary = _get_sanitized_n0()
	var bowl_final: String = "cold_oily"
	for p_item: Dictionary in _surviving_props:
		if String(p_item.get("prop_id", "")) == "prop_noodle_bowl":
			bowl_final = String(p_item.get("state", "cold_oily"))
			break
	if bowl_final == "cold_oily" and bool(n0.get("heated_noodle", false)):
		bowl_final = "warm_double_egg"

	var replay_beats: Array[Dictionary] = []
	for b: Dictionary in BEATS:
		replay_beats.append({
			"beat_index": int(b.get("index", 0)),
			"beat_id": String(b.get("id", "")),
			"title_text": String(b.get("title", "")),
			"start_sec": float(b.get("start", 0.0)),
			"end_sec": float(b.get("end", TOTAL_DURATION_SEC)),
			"light_phase": String(b.get("phase", "morning")),
		})

	var sf: Dictionary = _as_dict(_snapshot.get("story_fact", {}))
	var lp_val: Variant = sf.get("life_pack", null)
	var life_pack_str: String = "" if lp_val == null else String(lp_val)

	return {
		"duration_sec": TOTAL_DURATION_SEC,
		"elapsed_sec": _elapsed,
		"skipped": _was_skipped,
		"reduced_motion": _reduced_motion,
		"fade_to_black_used": false,
		"slot_id": String(_snapshot.get("slot_id", "slot_1")),
		"run_mode": String(_snapshot.get("run_mode", "v1_full")),
		"calendar_day": int(_snapshot.get("calendar_day", 25)),
		"life_pack": life_pack_str,
		"ending_id": ending_id,
		"variant_id": ending_id,
		"ending_title_zh": ending_title,
		"surviving_entry_ids": surviving_ids,
		"surviving_entry_count": surviving_ids.size(),
		"kept_lines": _revealed_lines.duplicate(),
		"route_keep_lines": _route_keep_lines.duplicate(),
		"folded_drafts": _folded_draft_lines.duplicate(),
		"highlighted_props": highlighted_prop_ids,
		"n0_state": {
			"bowl_initial_variant": "State_cold",
			"bowl_final_state": bowl_final,
			"heated_noodle": bool(n0.get("heated_noodle", false)),
			"opened_chopsticks": bool(n0.get("opened_chopsticks", false)),
			"phone_flipped": bool(n0.get("phone_flipped", false)),
		},
		"paper_backlight_peak": _backlight_peak,
		"final_light_phase": "morning",
		"final_camera_preset": "END",
		"replay_beats": replay_beats,
	}


func _resolve_ending_readonly() -> Dictionary:
	if ResourceLoader.exists(SAFETY_GUARDRAILS_PATH):
		var sg_res: Variant = load(SAFETY_GUARDRAILS_PATH)
		if sg_res is GDScript and (sg_res as GDScript).has_method("resolve_ending"):
			var conflict_cfg: Dictionary = _get_conflict_cfg_readonly()
			var resolved: Variant = (sg_res as GDScript).call("resolve_ending", _snapshot, conflict_cfg)
			if resolved is Dictionary:
				return resolved as Dictionary
	var fallback_id: String = "END_FOLDED_DRAWER" if not _folded_draft_lines.is_empty() else "END_UNSPOKEN_WARMTH"
	return {
		"ending_id": fallback_id,
		"variant_id": fallback_id,
		"title_zh": String(ENDING_TITLES_FALLBACK.get(fallback_id, "含蓄留白")),
	}


func _get_conflict_cfg_readonly() -> Dictionary:
	if not is_inside_tree():
		return {}
	var ledger: Node = get_node_or_null("/root/SoulLedger")
	if ledger == null:
		return {}
	var cfg_reg: Variant = ledger.get("config")
	if cfg_reg != null and cfg_reg is Object and (cfg_reg as Object).has_method("get_table"):
		var tbl: Variant = (cfg_reg as Object).call("get_table", "conflict_arcs")
		if tbl is Dictionary:
			return tbl as Dictionary
	return {}


# ───────── 道具锚点表与纯数学工具 ─────────

func _load_prop_anchors_catalog() -> void:
	_prop_anchors_2d.clear()
	if not FileAccess.file_exists(PROPS_CATALOG_PATH):
		return
	var f: FileAccess = FileAccess.open(PROPS_CATALOG_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return
	var cat: Dictionary = parsed as Dictionary
	var glb_slots: Dictionary = _as_dict(cat.get("glb_slots", {}))
	var props_dict: Dictionary = _as_dict(cat.get("props", {}))
	for pid_v: Variant in props_dict.keys():
		var pid: String = String(pid_v)
		var p_def: Dictionary = _as_dict(props_dict.get(pid, {}))
		var slot_id: String = String(p_def.get("glb_slot", ""))
		var slot_def: Dictionary = _as_dict(glb_slots.get(slot_id, {}))
		var anchor_def: Dictionary = _as_dict(slot_def.get("anchor", {}))
		var pos_arr: Array = _as_array(anchor_def.get("pos", []))
		if pos_arr.size() >= 2:
			_prop_anchors_2d[pid] = Vector2(float(pos_arr[0]), float(pos_arr[1]))


func _get_beat_meta(beat_idx: int) -> Dictionary:
	var idx: int = clampi(beat_idx - 1, 0, BEATS.size() - 1)
	return BEATS[idx]


func _beat_progress(beat_idx: int, t_sec: float) -> float:
	var meta: Dictionary = _get_beat_meta(beat_idx)
	var s: float = float(meta.get("start", 0.0))
	var e: float = float(meta.get("end", TOTAL_DURATION_SEC))
	var span: float = maxf(0.001, e - s)
	return clampf((t_sec - s) / span, 0.0, 1.0)


func _scaled_phase_dur(phase_id: String) -> float:
	var base: float = float(PHASE_TRANSITION_DUR.get(phase_id, 1.0))
	return maxf(base, 1.25) if _reduced_motion else base


func _pose_for(pose_id: String) -> Dictionary:
	var fallback: Dictionary = POSES["QUAD_DESK"] as Dictionary
	var p: Variant = POSES.get(pose_id, fallback)
	return (p as Dictionary) if p is Dictionary else fallback


func _smoothstep01(x: float) -> float:
	var u: float = clampf(x, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)


func _smooth_quint_in_out(x: float) -> float:
	var u: float = clampf(x, 0.0, 1.0)
	return u * u * u * (u * (u * 6.0 - 15.0) + 10.0)


func _as_dict(v: Variant) -> Dictionary:
	return (v as Dictionary) if v is Dictionary else {}


func _as_array(v: Variant) -> Array:
	return (v as Array) if v is Array else []


func _nullable_str(v: Variant) -> String:
	if v == null:
		return ""
	var s: String = String(v).strip_edges()
	return "" if s == "null" else s


func _join_segments(arr: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for x: Variant in arr:
		if x != null:
			parts.append(String(x))
	return "".join(parts).strip_edges()
