class_name DiegeticGuidanceOverlay
extends Control

## Zero-clutter Diegetic Guidance & Object Whisper Layer for 《给明天留一份》 v10.0.
## Root is strictly MOUSE_FILTER_IGNORE so 2.5D stage props and gestures are never blocked.
## Renders:
## 1) Subtle warm golden breathing dots over unexplored free-roam hotspots
##    (softening to calm warm rings as inspection tier progresses 0 -> 1 -> 2 -> 3; static under reduced_motion).
## 2) Crisp LXGW WenKai hover/focus whisper pill (<= 14 chars, strictly clear of bottom subtitle zone y > 0.84).
## 3) Subtle top-left atmospheric location whisper (e.g. "雨夜 · 便利店", auto-fades out during silence holds).
## 4) Subtle bottom-right ready-to-continue doorway pill when advance_ready == true (strictly clear of subtitles).

signal advance_requested()
signal whisper_changed(hotspot_id: StringName, whisper_text: String)
signal advance_ready_changed(ready: bool)
signal occlusion_updated(occlusion_ratio: float, within_budget: bool)
signal ambient_whisper_rotated(whisper_id: StringName, whisper_text: String)
signal ritual_indicator_changed(current_step: int, total_steps: int, indicator_visible: bool)

const FONT_PATH: String = "res://assets/fonts/lxgw_wenkai.ttf"
const GUIDANCE_BANK_PATH: String = "res://data/v10/explore/guidance_whispers_and_tips.json"
const MAX_WHISPER_CHARS: int = 14
const MAX_AMBIENT_TIP_CHARS: int = 18
const MAX_LOCATION_CHARS: int = 16
const MAX_DOORWAY_CHARS: int = 10
const MAX_RITUAL_STEPS: int = 8
const DEFAULT_ROTATION_INTERVAL_SEC: float = 14.0

const SUBTITLE_SAFE_Y_MAX: float = 0.84
const HOTSPOT_SAFE_X_MIN: float = 0.06
const HOTSPOT_SAFE_X_MAX: float = 0.94
const HOTSPOT_SAFE_Y_MIN: float = 0.14
const HOTSPOT_SAFE_Y_MAX: float = 0.80
const UTILITY_CORNER_X_MIN: float = 0.90
const UTILITY_CORNER_Y_MAX: float = 0.12

const MAX_HUD_OCCLUSION_BUDGET: float = 0.16
const MIN_FONT_SCALE: float = 1.0
const MAX_FONT_SCALE: float = 1.35

const BASE_WHISPER_FONT_SIZE: int = 19
const BASE_AMBIENT_TIP_FONT_SIZE: int = 16
const BASE_LOCATION_FONT_SIZE: int = 18
const BASE_DOORWAY_FONT_SIZE: int = 19
const BASE_RITUAL_FONT_SIZE: int = 16

const FADE_IN_SEC: float = 0.20
const FADE_OUT_SEC: float = 0.18
const WHISPER_FADE_IN_SEC: float = 0.15
const WHISPER_FADE_OUT_SEC: float = 0.13
const BREATH_SPEED_RAD: float = 1.85

const DEFAULT_DOORWAY_LABEL: String = "继续前行"
const DEFAULT_DESIGN_SIZE: Vector2 = Vector2(1280.0, 720.0)

const COLOR_GLASS_BG: Color = Color(0.098, 0.122, 0.157, 0.84)
const COLOR_LOCATION_BG: Color = Color(0.094, 0.118, 0.149, 0.68)
const COLOR_DOORWAY_BG: Color = Color(0.118, 0.145, 0.184, 0.86)
const COLOR_DOORWAY_HOVER_BG: Color = Color(0.961, 0.925, 0.878, 0.94)
const COLOR_BORDER_WARM: Color = Color(0.949, 0.714, 0.427, 0.34)
const COLOR_BORDER_SOFT: Color = Color(0.847, 0.780, 0.682, 0.24)
const COLOR_BORDER_FOCUS: Color = Color(0.898, 0.604, 0.294, 0.96)
const COLOR_INK_LIGHT: Color = Color(0.973, 0.953, 0.910, 1.0)
const COLOR_INK_SUBTLE: Color = Color(0.949, 0.918, 0.863, 0.92)
const COLOR_INK_DARK: Color = Color(0.141, 0.129, 0.118, 1.0)
const COLOR_SHADOW: Color = Color(0.055, 0.070, 0.095, 0.78)
const COLOR_GOLD_ACCENT: Color = Color(0.957, 0.761, 0.455, 0.92)

const SCENE_LOCATION_WHISPERS: Dictionary[StringName, String] = {
	&"scene_00_title_warm_window": "窗边 · 暖灯",
	&"scene_01_rain_commute_store": "雨夜 · 便利店",
	&"scene_02_apt_night_desk": "深夜 · 暖黄书桌",
	&"scene_03_hallway_outage_awning": "雨夜 · 停电楼道",
	&"scene_04_dusk_doorway_kitchen": "黄昏 · 门把与灶台",
	&"scene_05_morning_open_window": "周一 · 清晨推窗",
	&"scene_06_rainy_balcony_pothos": "雨后 · 老阳台",
	&"scene_07_alley_parcel_bench": "傍晚 · 巷口长椅",
	&"scene_08_midnight_kitchen_corner": "深夜 · 小厨房",
	&"scene_09_keepsake_desk_workbench": "清晨 · 纪念桌面",
}

var _built: bool = false
var _font: Font = null
var _font_scale: float = 1.0
var _reduced_motion: bool = false
var _tap_replace_drag: bool = false
var _family_boundary_locked: bool = false

var _free_roam_active: bool = false
var _silence_hold_active: bool = false
var _modal_active: bool = false
var _advance_ready: bool = false
var _bottom_clearance_px: float = 0.0

var _location_showing: bool = false
var _whisper_showing: bool = false
var _doorway_showing: bool = false
var _ambient_tip_showing: bool = false
var _ritual_showing: bool = false

var _current_scene_id: StringName = &""
var _location_text: String = ""
var _doorway_label: String = DEFAULT_DOORWAY_LABEL
var _doorway_ready_whisper: String = ""

var _guidance_bank_loaded: bool = false
var _guidance_bank: Array[Dictionary] = []
var _ambient_rotation_enabled: bool = false
var _ambient_rotation_interval_sec: float = DEFAULT_ROTATION_INTERVAL_SEC
var _ambient_rotation_elapsed_sec: float = 0.0
var _ambient_rotation_cursor: int = -1
var _scene_guidance: Array[Dictionary] = []
var _ambient_tip_id: StringName = &""
var _ambient_tip_text: String = ""

var _ritual_active: bool = false
var _ritual_total_steps: int = 0
var _ritual_current_step: int = 0
var _ritual_title: String = ""
var _ritual_step_prompt: String = ""

var _hotspots: Array[_HotspotEntry] = []
var _hovered_hotspot_id: StringName = &""
var _focused_hotspot_id: StringName = &""
var _active_whisper_id: StringName = &""
var _active_whisper_text: String = ""
var _active_whisper_anchor: Vector2 = Vector2(0.5, 0.45)
var _custom_whisper_active: bool = false

var _breath_phase: float = 0.0
var _safe_insets: Vector4 = Vector4.ZERO

var _bound_settings: Node = null
var _location_tween: Tween = null
var _whisper_tween: Tween = null
var _doorway_tween: Tween = null
var _beacon_tween: Tween = null
var _ambient_tip_tween: Tween = null
var _ritual_tween: Tween = null

var _beacon_canvas: _HotspotBeaconCanvas = null
var _location_margin: MarginContainer = null
var _location_stack: VBoxContainer = null
var _location_pill: PanelContainer = null
var _location_style: StyleBoxFlat = null
var _location_dot: _StaticAccentDot = null
var _location_label: Label = null

var _ambient_tip_pill: PanelContainer = null
var _ambient_tip_style: StyleBoxFlat = null
var _ambient_tip_label: Label = null

var _ritual_margin: MarginContainer = null
var _ritual_pill: PanelContainer = null
var _ritual_style: StyleBoxFlat = null
var _ritual_dots: _RitualStepDotsCanvas = null
var _ritual_label: Label = null

var _whisper_pill: PanelContainer = null
var _whisper_style: StyleBoxFlat = null
var _whisper_label: Label = null

var _doorway_margin: MarginContainer = null
var _doorway_button: Button = null
var _doorway_style_normal: StyleBoxFlat = null
var _doorway_style_hover: StyleBoxFlat = null
var _doorway_style_focus: StyleBoxFlat = null


func _ready() -> void:
	ensure_layout()
	add_to_group(&"qa_diegetic_guidance")
	bind_app_settings()
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_resized):
		vp.size_changed.connect(_on_viewport_resized)
	_apply_safe_area.call_deferred()
	_update_processing_state()


func _exit_tree() -> void:
	prepare_shutdown()


func _process(delta: float) -> void:
	if not _built or not visible or not _free_roam_active or _silence_hold_active or _modal_active or _reduced_motion:
		set_process(false)
		return
	var need_pulse: bool = _has_unexplored_hotspots()
	var need_rotate: bool = _ambient_rotation_enabled and _get_matching_guidance_entries(_current_scene_id, "", "").size() > 0
	if not need_pulse and not need_rotate:
		set_process(false)
		return
	if need_pulse:
		_breath_phase = fposmod(_breath_phase + delta * BREATH_SPEED_RAD, TAU)
		_beacon_canvas.set_phase(_breath_phase)
	if need_rotate:
		_ambient_rotation_elapsed_sec += delta
		if _ambient_rotation_elapsed_sec >= _ambient_rotation_interval_sec:
			_ambient_rotation_elapsed_sec = 0.0
			rotate_ambient_whisper(false)


func ensure_layout() -> void:
	if _built:
		return
	_built = true
	name = "DiegeticGuidanceOverlay"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_load_font()
	_build_tree()
	_apply_typography()
	_hide_all_immediately()
	set_process(false)


func prepare_shutdown() -> void:
	_kill_all_tweens()
	set_process(false)
	unbind_app_settings()
	var vp: Viewport = get_viewport()
	if vp != null and vp.size_changed.is_connected(_on_viewport_resized):
		vp.size_changed.disconnect(_on_viewport_resized)
	_hotspots.clear()
	_guidance_bank.clear()
	_guidance_bank_loaded = false
	_ambient_rotation_enabled = false
	_ambient_rotation_elapsed_sec = 0.0
	_ambient_rotation_cursor = -1
	_ambient_tip_id = &""
	_ambient_tip_text = ""
	_ritual_active = false
	_ritual_total_steps = 0
	_ritual_current_step = 0
	_ritual_title = ""
	_ritual_step_prompt = ""
	_hovered_hotspot_id = &""
	_focused_hotspot_id = &""
	_active_whisper_id = &""
	_active_whisper_text = ""
	_custom_whisper_active = false
	if _beacon_canvas != null and is_instance_valid(_beacon_canvas):
		_beacon_canvas.clear_items()


func bind_app_settings(settings_node: Node = null) -> void:
	unbind_app_settings()
	var target: Node = settings_node
	if target == null and is_inside_tree():
		target = get_node_or_null("/root/AppSettings")
	if target == null:
		return
	_bound_settings = target
	if target.has_signal(&"settings_updated"):
		if not target.is_connected(&"settings_updated", _on_app_settings_updated):
			target.connect(&"settings_updated", _on_app_settings_updated)
	if target.has_method(&"snapshot"):
		var raw_snap: Variant = target.call(&"snapshot")
		if raw_snap is Dictionary:
			apply_settings(raw_snap as Dictionary)


func unbind_app_settings() -> void:
	if _bound_settings != null and is_instance_valid(_bound_settings):
		if _bound_settings.has_signal(&"settings_updated") and _bound_settings.is_connected(&"settings_updated", _on_app_settings_updated):
			_bound_settings.disconnect(&"settings_updated", _on_app_settings_updated)
	_bound_settings = null


func apply_settings(snapshot: Dictionary) -> void:
	ensure_layout()
	if snapshot.has("font_scale"):
		set_font_scale(float(snapshot.get("font_scale", 1.0)))
	if snapshot.has("reduced_motion"):
		set_reduced_motion(bool(snapshot.get("reduced_motion", false)))
	if snapshot.has("tap_replace_drag"):
		set_tap_replace_drag(bool(snapshot.get("tap_replace_drag", false)))
	if snapshot.has("family_boundary_locked") and bool(snapshot.get("family_boundary_locked", false)):
		set_family_boundary_locked(true)


func set_font_scale(scale: float) -> void:
	var clamped: float = clampf(scale, MIN_FONT_SCALE, MAX_FONT_SCALE)
	if is_equal_approx(_font_scale, clamped) and _built:
		return
	_font_scale = clamped
	if not _built:
		return
	_apply_typography()
	_refresh_location_layout()
	_refresh_ambient_tip_layout()
	_refresh_ritual_layout()
	_refresh_doorway_layout()
	if is_whisper_visible():
		_position_whisper_pill()
	_emit_occlusion_telemetry()


func get_font_scale() -> float:
	return _font_scale


func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled
	if not _built:
		return
	_beacon_canvas.set_reduced_motion(_reduced_motion)
	_ritual_dots.set_reduced_motion(_reduced_motion)
	_update_processing_state()


func is_reduced_motion() -> bool:
	return _reduced_motion


func set_tap_replace_drag(enabled: bool) -> void:
	_tap_replace_drag = enabled
	if _built and not _active_whisper_id.is_empty():
		_refresh_active_whisper(true)


func is_tap_replace_drag() -> bool:
	return _tap_replace_drag


## Irreversible family boundary lock: once enabled, never unlocks within the session.
func set_family_boundary_locked(locked: bool) -> void:
	if not locked:
		return
	if _family_boundary_locked:
		return
	_family_boundary_locked = true
	if not _built:
		return
	_sync_beacons()
	if not _active_whisper_id.is_empty():
		_refresh_active_whisper(true)
	if not _ambient_tip_text.is_empty() and not _is_current_ambient_tip_boundary_safe():
		_ambient_tip_text = ""
		_hide_ambient_tip(true)
	_update_processing_state()


func is_family_boundary_locked() -> bool:
	return _family_boundary_locked


func set_free_roam_active(active: bool, instant: bool = false) -> void:
	ensure_layout()
	_free_roam_active = active
	if not _free_roam_active:
		_hovered_hotspot_id = &""
		_focused_hotspot_id = &""
		_custom_whisper_active = false
		_hide_whisper(instant or _reduced_motion)
		_hide_ambient_tip(instant or _reduced_motion)
		_ambient_tip_text = ""
		_sync_ritual_visibility(instant or _reduced_motion)
		_set_beacons_visible(false, instant or _reduced_motion)
		_sync_doorway_visibility(instant or _reduced_motion)
	else:
		if not _silence_hold_active and not _modal_active:
			_sync_beacons()
			_set_beacons_visible(not _hotspots.is_empty(), instant or _reduced_motion)
			if not _ambient_tip_text.is_empty():
				_show_ambient_tip(instant or _reduced_motion)
			_sync_ritual_visibility(instant or _reduced_motion)
			_sync_doorway_visibility(instant or _reduced_motion)
	_update_processing_state()
	_emit_occlusion_telemetry()


func is_free_roam_active() -> bool:
	return _free_roam_active


func load_free_roam_scene(scene_data: Dictionary, instant: bool = false) -> void:
	ensure_layout()
	_scene_guidance.clear()
	for item: Variant in scene_data.get("guided_whispers", []):
		if item is Dictionary:
			_scene_guidance.append(item)
	var scene_id_str: String = String(scene_data.get("scene_id", "")).strip_edges()
	if not scene_id_str.is_empty():
		_current_scene_id = StringName(scene_id_str)
		_ambient_rotation_cursor = -1
		_ambient_rotation_elapsed_sec = 0.0
	var display_title: String = String(scene_data.get("display_title", "")).strip_edges()
	if not display_title.is_empty():
		set_location_whisper(display_title, instant)
	elif not scene_id_str.is_empty():
		set_scene_location(StringName(scene_id_str), "", instant)

	var doorway_raw: Variant = scene_data.get("advance_doorway", null)
	if doorway_raw is Dictionary:
		var doorway_dict: Dictionary = doorway_raw as Dictionary
		var label_str: String = String(doorway_dict.get("label", DEFAULT_DOORWAY_LABEL)).strip_edges()
		var ready_whisper_str: String = String(doorway_dict.get("ready_whisper", "")).strip_edges()
		_doorway_label = _sanitize_doorway_label(label_str)
		_doorway_ready_whisper = sanitize_whisper_text(ready_whisper_str)
		_refresh_doorway_layout()

	var hotspots_arr: Array[Dictionary] = []
	var raw_hotspots: Variant = scene_data.get("hotspots", [])
	if raw_hotspots is Array:
		for item: Variant in raw_hotspots as Array:
			if item is Dictionary:
				hotspots_arr.append(item as Dictionary)
	set_hotspots(hotspots_arr)
	set_advance_ready(false, _doorway_label, _doorway_ready_whisper, true)


func set_hotspots(hotspots: Array[Dictionary]) -> void:
	ensure_layout()
	_hotspots.clear()
	_hovered_hotspot_id = &""
	_focused_hotspot_id = &""
	_custom_whisper_active = false
	var idx: int = 0
	for item: Dictionary in hotspots:
		var entry: _HotspotEntry = _parse_hotspot_dict(item, idx)
		if entry != null:
			_hotspots.append(entry)
			idx += 1
	_sync_beacons()
	_hide_whisper(true)
	if _free_roam_active and not _silence_hold_active and not _modal_active:
		_set_beacons_visible(not _hotspots.is_empty(), _reduced_motion)
	_update_processing_state()
	_emit_occlusion_telemetry()


func upsert_hotspot(
	hotspot_id: StringName,
	anchor_norm: Vector2,
	label: String,
	hover_whisper: String = "",
	tier: int = 0,
	boundary_safe: bool = true
) -> void:
	ensure_layout()
	if hotspot_id.is_empty():
		return
	var clamped_anchor: Vector2 = clamp_safe_anchor(anchor_norm)
	var clean_tier: int = clampi(tier, 0, 3)
	var clean_label: String = sanitize_whisper_text(label)
	var clean_whisper: String = sanitize_whisper_text(hover_whisper if not hover_whisper.is_empty() else label)

	var existing: _HotspotEntry = _find_entry(hotspot_id)
	if existing != null:
		existing.anchor_norm = clamped_anchor
		existing.label = clean_label
		existing.hover_whisper = clean_whisper
		existing.tier = clean_tier
		existing.inspected = clean_tier >= 1
		existing.boundary_safe = boundary_safe
	else:
		var entry: _HotspotEntry = _HotspotEntry.new()
		entry.hotspot_id = hotspot_id
		entry.anchor_norm = clamped_anchor
		entry.label = clean_label
		entry.hover_whisper = clean_whisper
		entry.tier = clean_tier
		entry.inspected = clean_tier >= 1
		entry.boundary_safe = boundary_safe
		entry.phase_offset = float(_hotspots.size()) * 1.15
		_hotspots.append(entry)

	_sync_beacons()
	if _free_roam_active and not _silence_hold_active and not _modal_active:
		_set_beacons_visible(true, _reduced_motion)
	if _active_whisper_id == hotspot_id:
		_refresh_active_whisper(true)
	_update_processing_state()


func set_hotspot_tier(hotspot_id: StringName, tier: int) -> void:
	ensure_layout()
	var entry: _HotspotEntry = _find_entry(hotspot_id)
	if entry == null:
		return
	var clamped_tier: int = clampi(tier, 0, 3)
	entry.tier = clamped_tier
	entry.inspected = clamped_tier >= 1
	_sync_beacons()
	_update_processing_state()


func mark_hotspot_inspected(hotspot_id: StringName, tier: int = 1) -> void:
	set_hotspot_tier(hotspot_id, maxi(1, tier))


func clear_hotspots() -> void:
	ensure_layout()
	_hotspots.clear()
	_hovered_hotspot_id = &""
	_focused_hotspot_id = &""
	_custom_whisper_active = false
	_sync_beacons()
	_set_beacons_visible(false, true)
	_hide_whisper(true)
	_update_processing_state()
	_emit_occlusion_telemetry()


func get_hotspot_count() -> int:
	var count: int = 0
	for entry: _HotspotEntry in _hotspots:
		if _is_entry_allowed(entry):
			count += 1
	return count


func get_unexplored_count() -> int:
	var count: int = 0
	for entry: _HotspotEntry in _hotspots:
		if _is_entry_allowed(entry) and entry.tier <= 0:
			count += 1
	return count


func get_hotspot_tier(hotspot_id: StringName) -> int:
	var entry: _HotspotEntry = _find_entry(hotspot_id)
	if entry == null:
		return -1
	return entry.tier


func get_hotspot_screen_pos(hotspot_id: StringName) -> Vector2:
	var entry: _HotspotEntry = _find_entry(hotspot_id)
	if entry == null or not _is_entry_allowed(entry):
		return Vector2(-1.0, -1.0)
	return _norm_to_screen(entry.anchor_norm)


func find_hotspot_at_screen_pos(screen_pos: Vector2, hit_radius_px: float = 36.0) -> StringName:
	if not _free_roam_active or _silence_hold_active or _modal_active:
		return &""
	var best_id: StringName = &""
	var best_dist_sq: float = hit_radius_px * hit_radius_px
	for entry: _HotspotEntry in _hotspots:
		if not _is_entry_allowed(entry):
			continue
		var pos: Vector2 = _norm_to_screen(entry.anchor_norm)
		var dist_sq: float = pos.distance_squared_to(screen_pos)
		if dist_sq <= best_dist_sq:
			best_dist_sq = dist_sq
			best_id = entry.hotspot_id
	return best_id


func set_hovered_hotspot(hotspot_id: StringName) -> void:
	ensure_layout()
	if _hovered_hotspot_id == hotspot_id and not _custom_whisper_active:
		return
	_hovered_hotspot_id = hotspot_id
	_custom_whisper_active = false
	_sync_beacons()
	_refresh_active_whisper(false)


func set_focused_hotspot(hotspot_id: StringName) -> void:
	ensure_layout()
	if _focused_hotspot_id == hotspot_id and not _custom_whisper_active:
		return
	_focused_hotspot_id = hotspot_id
	_custom_whisper_active = false
	_sync_beacons()
	_refresh_active_whisper(false)


func show_whisper_at(text: String, anchor_norm: Vector2, hotspot_id: StringName = &"") -> void:
	ensure_layout()
	if _silence_hold_active or _modal_active:
		return
	var clean_text: String = sanitize_whisper_text(text)
	if clean_text.is_empty():
		clear_whisper(false)
		return
	_custom_whisper_active = true
	_active_whisper_id = hotspot_id
	_active_whisper_text = clean_text
	_active_whisper_anchor = clamp_safe_anchor(anchor_norm)
	_present_whisper(_active_whisper_text, _active_whisper_anchor, _reduced_motion)
	whisper_changed.emit(_active_whisper_id, _active_whisper_text)
	_emit_occlusion_telemetry()


func clear_whisper(instant: bool = false) -> void:
	ensure_layout()
	_hovered_hotspot_id = &""
	_focused_hotspot_id = &""
	_custom_whisper_active = false
	_sync_beacons()
	_hide_whisper(instant or _reduced_motion)


func is_whisper_visible() -> bool:
	return _built and _whisper_showing and _whisper_pill.visible


func get_whisper_text() -> String:
	if not is_whisper_visible():
		return ""
	return _whisper_label.text


func get_whisper_rect() -> Rect2:
	if not is_whisper_visible():
		return Rect2()
	return _whisper_pill.get_global_rect()


func set_location_whisper(text: String, instant: bool = false) -> void:
	ensure_layout()
	var clean_text: String = _sanitize_location_text(text)
	_location_text = clean_text
	if _location_text.is_empty():
		_hide_location(instant or _reduced_motion)
		return
	_location_label.text = _location_text
	_refresh_location_layout()
	if _silence_hold_active or _modal_active:
		_hide_location(true)
		return
	_show_location(instant or _reduced_motion)
	_emit_occlusion_telemetry()


func set_scene_location(scene_id: StringName, custom_title: String = "", instant: bool = false) -> void:
	if not scene_id.is_empty():
		_current_scene_id = scene_id
	var chosen: String = custom_title.strip_edges()
	if chosen.is_empty() and SCENE_LOCATION_WHISPERS.has(scene_id):
		chosen = SCENE_LOCATION_WHISPERS[scene_id]
	set_location_whisper(chosen, instant)


func set_current_scene_id(scene_id: StringName) -> void:
	if _current_scene_id == scene_id:
		return
	_current_scene_id = scene_id
	_ambient_rotation_cursor = -1
	_ambient_rotation_elapsed_sec = 0.0


func get_current_scene_id() -> StringName:
	return _current_scene_id


func load_guidance_bank(path: String = GUIDANCE_BANK_PATH) -> int:
	ensure_layout()
	_guidance_bank.clear()
	_guidance_bank_loaded = true
	if not FileAccess.file_exists(path):
		return 0
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return 0
	var raw_text: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		return 0
	var root_dict: Dictionary = parsed as Dictionary
	var raw_list: Variant = root_dict.get("whispers", [])
	if not (raw_list is Array):
		return 0
	var typed_entries: Array[Dictionary] = []
	for item: Variant in raw_list as Array:
		if item is Dictionary:
			typed_entries.append(item as Dictionary)
	return set_guidance_bank_entries(typed_entries)


func set_guidance_bank_entries(entries: Array[Dictionary]) -> int:
	ensure_layout()
	_guidance_bank.clear()
	_guidance_bank_loaded = true
	for entry: Dictionary in entries:
		var text: String = _sanitize_ambient_tip_text(String(entry.get("whisper_text", entry.get("text", ""))))
		if text.is_empty():
			continue
		var normalized: Dictionary = {
			"whisper_id": String(entry.get("whisper_id", entry.get("id", "gw_%d" % _guidance_bank.size()))),
			"category": String(entry.get("category", "scene_state")),
			"scene_id": String(entry.get("scene_id", "any")),
			"trigger_state": String(entry.get("trigger_state", "")),
			"whisper_text": text,
			"family_boundary_safe": bool(entry.get("family_boundary_safe", entry.get("boundary_safe", true))),
		}
		_guidance_bank.append(normalized)
	_ambient_rotation_cursor = -1
	return _guidance_bank.size()


func get_guidance_bank_count() -> int:
	return _guidance_bank.size()


func start_ambient_whisper_rotation(
	scene_id: StringName = &"",
	interval_sec: float = DEFAULT_ROTATION_INTERVAL_SEC,
	show_immediately: bool = false
) -> void:
	ensure_layout()
	if not scene_id.is_empty():
		_current_scene_id = scene_id
	if not _guidance_bank_loaded:
		load_guidance_bank()
	_ambient_rotation_interval_sec = clampf(interval_sec, 3.0, 60.0)
	_ambient_rotation_elapsed_sec = 0.0
	_ambient_rotation_enabled = true
	if show_immediately:
		rotate_ambient_whisper(true)
	_update_processing_state()


func stop_ambient_whisper_rotation(clear_visible: bool = true, instant: bool = false) -> void:
	ensure_layout()
	_ambient_rotation_enabled = false
	_ambient_rotation_elapsed_sec = 0.0
	if clear_visible:
		_ambient_tip_id = &""
		_ambient_tip_text = ""
		_hide_ambient_tip(instant or _reduced_motion)
	_update_processing_state()
	_emit_occlusion_telemetry()


func show_guidance_whisper_for_state(
	trigger_state: String,
	category: String = "",
	instant: bool = false
) -> String:
	ensure_layout()
	if not _guidance_bank_loaded:
		load_guidance_bank()
	var matches: Array[Dictionary] = _get_matching_guidance_entries(_current_scene_id, trigger_state, category)
	if category.is_empty():
		for entry: Dictionary in _scene_guidance:
			if String(entry.get("trigger_state", "")) == trigger_state and (not _family_boundary_locked or bool(entry.get("family_boundary_safe", true))):
				matches.push_front(entry)
				break
	if matches.is_empty():
		return ""
	var chosen: Dictionary = matches[0]
	var wid: StringName = StringName(String(chosen.get("whisper_id", "")))
	var wtext: String = _sanitize_ambient_tip_text(String(chosen.get("whisper_text", chosen.get("text", ""))))
	if wtext.is_empty():
		return ""
	_present_ambient_tip(wid, wtext, instant or _reduced_motion)
	return wtext


func rotate_ambient_whisper(instant: bool = false) -> String:
	ensure_layout()
	if not _guidance_bank_loaded:
		load_guidance_bank()
	var pool: Array[Dictionary] = _get_matching_guidance_entries(_current_scene_id, "", "")
	if pool.is_empty():
		return ""
	_ambient_rotation_cursor = (_ambient_rotation_cursor + 1) % pool.size()
	var chosen: Dictionary = pool[_ambient_rotation_cursor]
	var wid: StringName = StringName(String(chosen.get("whisper_id", "")))
	var wtext: String = _sanitize_ambient_tip_text(String(chosen.get("whisper_text", "")))
	if wtext.is_empty():
		return ""
	_present_ambient_tip(wid, wtext, instant or _reduced_motion)
	return wtext


func is_ambient_whisper_visible() -> bool:
	return _built and _ambient_tip_showing and _ambient_tip_pill.visible


func get_ambient_whisper_text() -> String:
	if not is_ambient_whisper_visible():
		return ""
	return _ambient_tip_label.text


func get_ambient_whisper_rect() -> Rect2:
	if not is_ambient_whisper_visible():
		return Rect2()
	return _ambient_tip_pill.get_global_rect()


func set_ritual_progress(
	total_steps: int,
	current_step: int,
	ritual_title: String = "",
	step_prompt: String = "",
	instant: bool = false
) -> void:
	ensure_layout()
	if total_steps <= 0:
		clear_ritual_progress(instant)
		return
	_ritual_active = true
	_ritual_total_steps = clampi(total_steps, 1, MAX_RITUAL_STEPS)
	_ritual_current_step = clampi(current_step, 0, _ritual_total_steps)
	_ritual_title = sanitize_whisper_text(ritual_title)
	_ritual_step_prompt = sanitize_whisper_text(step_prompt)
	_refresh_ritual_layout()
	_sync_ritual_visibility(instant or _reduced_motion)
	ritual_indicator_changed.emit(_ritual_current_step, _ritual_total_steps, is_ritual_indicator_visible())
	_emit_occlusion_telemetry()


func set_ritual_from_dict(ritual_data: Dictionary, current_step: int = 0, instant: bool = false) -> void:
	ensure_layout()
	if _family_boundary_locked and not bool(ritual_data.get("boundary_safe", ritual_data.get("family_boundary_safe", true))):
		clear_ritual_progress(true)
		return
	var raw_steps: Variant = ritual_data.get("steps", [])
	if not (raw_steps is Array):
		clear_ritual_progress(instant)
		return
	var steps_arr: Array = raw_steps as Array
	if steps_arr.is_empty():
		clear_ritual_progress(instant)
		return
	var title_str: String = String(ritual_data.get("title", ""))
	var prompt_str: String = ""
	var clamped_idx: int = clampi(current_step, 0, steps_arr.size())
	if clamped_idx < steps_arr.size() and steps_arr[clamped_idx] is Dictionary:
		var step_dict: Dictionary = steps_arr[clamped_idx] as Dictionary
		prompt_str = String(step_dict.get("prompt", ""))
	set_ritual_progress(steps_arr.size(), clamped_idx, title_str, prompt_str, instant)


func advance_ritual_step(step_prompt: String = "") -> void:
	if not _ritual_active:
		return
	var next_step: int = mini(_ritual_total_steps, _ritual_current_step + 1)
	set_ritual_progress(_ritual_total_steps, next_step, _ritual_title, step_prompt, false)


func clear_ritual_progress(instant: bool = false) -> void:
	ensure_layout()
	var was_active: bool = _ritual_active or _ritual_showing
	_ritual_active = false
	_ritual_total_steps = 0
	_ritual_current_step = 0
	_ritual_title = ""
	_ritual_step_prompt = ""
	_sync_ritual_visibility(instant or _reduced_motion)
	if was_active:
		ritual_indicator_changed.emit(0, 0, false)
	_emit_occlusion_telemetry()


func is_ritual_indicator_visible() -> bool:
	return _built and _ritual_showing and _ritual_pill.visible


func get_ritual_progress() -> Dictionary:
	return {
		"active": _ritual_active,
		"total_steps": _ritual_total_steps,
		"current_step": _ritual_current_step,
		"completed_steps": clampi(_ritual_current_step, 0, _ritual_total_steps),
		"title": _ritual_title,
		"step_prompt": _ritual_step_prompt,
		"visible": is_ritual_indicator_visible(),
	}


func get_ritual_indicator_rect() -> Rect2:
	if not is_ritual_indicator_visible():
		return Rect2()
	return _ritual_pill.get_global_rect()


func clear_location_whisper(instant: bool = false) -> void:
	ensure_layout()
	_location_text = ""
	_hide_location(instant or _reduced_motion)
	_emit_occlusion_telemetry()


func is_location_visible() -> bool:
	return _built and _location_showing and _location_pill.visible


func get_location_text() -> String:
	if not is_location_visible():
		return ""
	return _location_label.text


func get_location_rect() -> Rect2:
	if not is_location_visible():
		return Rect2()
	return _location_pill.get_global_rect()


func set_advance_ready(
	ready: bool,
	label: String = "",
	ready_whisper: String = "",
	instant: bool = false
) -> void:
	ensure_layout()
	var changed: bool = (_advance_ready != ready)
	_advance_ready = ready
	if not label.strip_edges().is_empty():
		_doorway_label = _sanitize_doorway_label(label)
	if not ready_whisper.strip_edges().is_empty():
		_doorway_ready_whisper = sanitize_whisper_text(ready_whisper)
	_refresh_doorway_layout()
	_sync_doorway_visibility(instant or _reduced_motion)
	if changed:
		advance_ready_changed.emit(_advance_ready)
	_emit_occlusion_telemetry()


func is_advance_ready() -> bool:
	return _advance_ready


func is_doorway_visible() -> bool:
	return _built and _doorway_showing and _doorway_button.visible


func get_doorway_button() -> Button:
	ensure_layout()
	return _doorway_button


func get_doorway_rect() -> Rect2:
	if not is_doorway_visible():
		return Rect2()
	return _doorway_button.get_global_rect()


func focus_doorway_pill() -> void:
	if is_doorway_visible() and is_inside_tree():
		_doorway_button.grab_focus()


func set_silence_hold(active: bool, instant: bool = false) -> void:
	ensure_layout()
	if _silence_hold_active == active:
		return
	_silence_hold_active = active
	var use_instant: bool = instant or _reduced_motion
	if _silence_hold_active:
		_hide_location(use_instant)
		_hide_ambient_tip(use_instant)
		_hide_whisper(use_instant)
		_sync_ritual_visibility(use_instant)
		_set_beacons_visible(false, use_instant)
		_sync_doorway_visibility(use_instant)
	else:
		if not _modal_active:
			if not _location_text.is_empty():
				_show_location(use_instant)
			if _free_roam_active:
				if not _ambient_tip_text.is_empty():
					_show_ambient_tip(use_instant)
				_sync_ritual_visibility(use_instant)
				_sync_beacons()
				_set_beacons_visible(not _hotspots.is_empty(), use_instant)
				_sync_doorway_visibility(use_instant)
	_update_processing_state()
	_emit_occlusion_telemetry()


func is_silence_hold_active() -> bool:
	return _silence_hold_active


func set_modal_active(active: bool, instant: bool = false) -> void:
	ensure_layout()
	if _modal_active == active:
		return
	_modal_active = active
	var use_instant: bool = instant or _reduced_motion
	if _modal_active:
		_hide_whisper(true)
		_hide_ambient_tip(use_instant)
		_hide_location(use_instant)
		_sync_ritual_visibility(true)
		_set_beacons_visible(false, use_instant)
		_sync_doorway_visibility(true)
	else:
		if not _silence_hold_active:
			if not _location_text.is_empty():
				_show_location(use_instant)
			if _free_roam_active:
				if not _ambient_tip_text.is_empty():
					_show_ambient_tip(use_instant)
				_sync_ritual_visibility(use_instant)
				_sync_beacons()
				_set_beacons_visible(not _hotspots.is_empty(), use_instant)
				_sync_doorway_visibility(use_instant)
	_update_processing_state()
	_emit_occlusion_telemetry()


func set_bottom_clearance_px(clearance_px: float) -> void:
	ensure_layout()
	_bottom_clearance_px = clampf(clearance_px, 0.0, 260.0)
	_apply_doorway_clearance()
	if is_whisper_visible():
		_position_whisper_pill()


func measure_occlusion_ratio() -> float:
	if not _built:
		return 0.0
	var vp_size: Vector2 = _get_effective_viewport_size()
	var vp_area: float = maxf(1.0, vp_size.x * vp_size.y)
	var covered: float = 0.0

	if is_location_visible():
		var lr: Rect2 = _location_pill.get_global_rect()
		covered += lr.size.x * lr.size.y
	if is_ambient_whisper_visible():
		var ar: Rect2 = _ambient_tip_pill.get_global_rect()
		covered += ar.size.x * ar.size.y
	if is_ritual_indicator_visible():
		var rr: Rect2 = _ritual_pill.get_global_rect()
		covered += rr.size.x * rr.size.y
	if is_whisper_visible():
		var wr: Rect2 = _whisper_pill.get_global_rect()
		covered += wr.size.x * wr.size.y
	if is_doorway_visible():
		var dr: Rect2 = _doorway_button.get_global_rect()
		covered += dr.size.x * dr.size.y

	return clampf(covered / vp_area, 0.0, 1.0)


func audit_layout_invariants() -> Dictionary:
	ensure_layout()
	var vp_size: Vector2 = _get_effective_viewport_size()
	var screen: Rect2 = Rect2(Vector2(-1.0, -1.0), vp_size + Vector2(2.0, 2.0))
	var subtitle_ceiling_y: float = vp_size.y * SUBTITLE_SAFE_Y_MAX + 0.5

	var loc_visible: bool = is_location_visible()
	var amb_visible: bool = is_ambient_whisper_visible()
	var rit_visible: bool = is_ritual_indicator_visible()
	var whisp_visible: bool = is_whisper_visible()
	var door_visible: bool = is_doorway_visible()

	var loc_rect: Rect2 = get_location_rect()
	var amb_rect: Rect2 = get_ambient_whisper_rect()
	var rit_rect: Rect2 = get_ritual_indicator_rect()
	var whisp_rect: Rect2 = get_whisper_rect()
	var door_rect: Rect2 = get_doorway_rect()

	var whisper_clear: bool = (not whisp_visible) or (whisp_rect.end.y <= subtitle_ceiling_y)
	var doorway_clear: bool = (not door_visible) or (door_rect.end.y <= subtitle_ceiling_y)
	var all_enclosed: bool = true
	if loc_visible and loc_rect.has_area() and not screen.encloses(loc_rect):
		all_enclosed = false
	if amb_visible and amb_rect.has_area() and not screen.encloses(amb_rect):
		all_enclosed = false
	if rit_visible and rit_rect.has_area() and not screen.encloses(rit_rect):
		all_enclosed = false
	if whisp_visible and whisp_rect.has_area() and not screen.encloses(whisp_rect):
		all_enclosed = false
	if door_visible and door_rect.has_area() and not screen.encloses(door_rect):
		all_enclosed = false

	var occlusion: float = measure_occlusion_ratio()
	return {
		"root_mouse_filter_ignore": mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"occlusion_ratio": occlusion,
		"within_hud_budget": occlusion <= MAX_HUD_OCCLUSION_BUDGET,
		"whisper_clear_of_subtitles": whisper_clear,
		"doorway_clear_of_subtitles": doorway_clear,
		"whisper_char_count": get_whisper_text().length(),
		"whisper_within_char_limit": get_whisper_text().length() <= MAX_WHISPER_CHARS,
		"ambient_whisper_char_count": get_ambient_whisper_text().length(),
		"ambient_whisper_within_limit": get_ambient_whisper_text().length() <= MAX_AMBIENT_TIP_CHARS,
		"ritual_indicator_visible": rit_visible,
		"ritual_step": _ritual_current_step,
		"ritual_total_steps": _ritual_total_steps,
		"guidance_bank_count": _guidance_bank.size(),
		"all_enclosed": all_enclosed,
		"is_processing": is_processing(),
		"reduced_motion": _reduced_motion,
		"font_scale": _font_scale,
		"family_boundary_locked": _family_boundary_locked,
		"advance_ready": _advance_ready,
		"silence_hold_active": _silence_hold_active,
		"hotspot_count": get_hotspot_count(),
		"unexplored_count": get_unexplored_count(),
	}


static func sanitize_whisper_text(raw: String) -> String:
	var single: String = raw.replace("\r\n", " ").replace("\n", " ").replace("\r", " ").strip_edges()
	if single.length() <= MAX_WHISPER_CHARS:
		return single
	return single.substr(0, MAX_WHISPER_CHARS)


static func clamp_safe_anchor(anchor_norm: Vector2) -> Vector2:
	var x: float = clampf(anchor_norm.x, HOTSPOT_SAFE_X_MIN, HOTSPOT_SAFE_X_MAX)
	var y: float = clampf(anchor_norm.y, HOTSPOT_SAFE_Y_MIN, HOTSPOT_SAFE_Y_MAX)
	if x > UTILITY_CORNER_X_MIN and y < UTILITY_CORNER_Y_MAX:
		y = maxf(y, UTILITY_CORNER_Y_MAX + 0.04)
	return Vector2(x, y)


func _load_font() -> void:
	if ResourceLoader.exists(FONT_PATH):
		var res: Resource = load(FONT_PATH)
		if res is Font:
			_font = res as Font


func _build_tree() -> void:
	# 1. Full-rect passive beacon layer (golden breathing dots / calm inspected rings)
	_beacon_canvas = _HotspotBeaconCanvas.new()
	_beacon_canvas.name = "HotspotBeaconCanvas"
	_beacon_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_beacon_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_beacon_canvas.focus_mode = Control.FOCUS_NONE
	add_child(_beacon_canvas)

	# 2. Top-left subtle atmospheric location whisper + rotating ambient diegetic whisper stack
	_location_margin = MarginContainer.new()
	_location_margin.name = "LocationMargin"
	_location_margin.anchor_left = 0.0
	_location_margin.anchor_top = 0.0
	_location_margin.anchor_right = 0.55
	_location_margin.anchor_bottom = 0.0
	_location_margin.offset_left = 0.0
	_location_margin.offset_top = 0.0
	_location_margin.offset_right = 0.0
	_location_margin.offset_bottom = 140.0
	_location_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_location_margin.add_theme_constant_override("margin_left", 28)
	_location_margin.add_theme_constant_override("margin_top", 22)
	_location_margin.add_theme_constant_override("margin_right", 16)
	_location_margin.add_theme_constant_override("margin_bottom", 8)
	add_child(_location_margin)

	_location_stack = VBoxContainer.new()
	_location_stack.name = "LocationStack"
	_location_stack.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_location_stack.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_location_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_location_stack.add_theme_constant_override("separation", 6)
	_location_margin.add_child(_location_stack)

	_location_pill = PanelContainer.new()
	_location_pill.name = "LocationWhisperPill"
	_location_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_location_pill.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_location_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_location_style = StyleBoxFlat.new()
	_location_style.bg_color = COLOR_LOCATION_BG
	_location_style.border_color = COLOR_BORDER_SOFT
	_location_style.set_border_width_all(1)
	_location_style.set_corner_radius_all(10)
	_location_style.content_margin_left = 12.0
	_location_style.content_margin_right = 14.0
	_location_style.content_margin_top = 6.0
	_location_style.content_margin_bottom = 6.0
	_location_pill.add_theme_stylebox_override("panel", _location_style)
	_location_stack.add_child(_location_pill)

	var loc_row: HBoxContainer = HBoxContainer.new()
	loc_row.name = "LocationRow"
	loc_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	loc_row.add_theme_constant_override("separation", 8)
	_location_pill.add_child(loc_row)

	_location_dot = _StaticAccentDot.new()
	_location_dot.name = "LocationWarmDot"
	_location_dot.custom_minimum_size = Vector2(8.0, 8.0)
	_location_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_location_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	loc_row.add_child(_location_dot)

	_location_label = Label.new()
	_location_label.name = "LocationLabel"
	_location_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_location_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_location_label.add_theme_color_override("font_color", COLOR_INK_SUBTLE)
	_location_label.add_theme_color_override("font_shadow_color", COLOR_SHADOW)
	_location_label.add_theme_constant_override("shadow_offset_x", 0)
	_location_label.add_theme_constant_override("shadow_offset_y", 1)
	if _font != null:
		_location_label.add_theme_font_override("font", _font)
	loc_row.add_child(_location_label)

	# 2b. Subtle ambient diegetic whisper micro-pill (from guidance_whispers_and_tips.json, <= 18 chars)
	_ambient_tip_pill = PanelContainer.new()
	_ambient_tip_pill.name = "AmbientGuidanceWhisperPill"
	_ambient_tip_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_ambient_tip_pill.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_ambient_tip_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_ambient_tip_style = StyleBoxFlat.new()
	_ambient_tip_style.bg_color = Color(COLOR_LOCATION_BG.r, COLOR_LOCATION_BG.g, COLOR_LOCATION_BG.b, 0.58)
	_ambient_tip_style.border_color = Color(COLOR_BORDER_WARM.r, COLOR_BORDER_WARM.g, COLOR_BORDER_WARM.b, 0.22)
	_ambient_tip_style.set_border_width_all(1)
	_ambient_tip_style.set_corner_radius_all(9)
	_ambient_tip_style.content_margin_left = 11.0
	_ambient_tip_style.content_margin_right = 12.0
	_ambient_tip_style.content_margin_top = 4.0
	_ambient_tip_style.content_margin_bottom = 4.0
	_ambient_tip_pill.add_theme_stylebox_override("panel", _ambient_tip_style)
	_location_stack.add_child(_ambient_tip_pill)

	_ambient_tip_label = Label.new()
	_ambient_tip_label.name = "AmbientGuidanceLabel"
	_ambient_tip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ambient_tip_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ambient_tip_label.add_theme_color_override("font_color", COLOR_INK_SUBTLE)
	_ambient_tip_label.add_theme_color_override("font_shadow_color", COLOR_SHADOW)
	_ambient_tip_label.add_theme_constant_override("shadow_offset_x", 0)
	_ambient_tip_label.add_theme_constant_override("shadow_offset_y", 1)
	if _font != null:
		_ambient_tip_label.add_theme_font_override("font", _font)
	_ambient_tip_pill.add_child(_ambient_tip_label)

	# 2c. Subtle top-center ritual step indicator dots (for multi-step domestic rituals)
	_ritual_margin = MarginContainer.new()
	_ritual_margin.name = "RitualIndicatorMargin"
	_ritual_margin.anchor_left = 0.22
	_ritual_margin.anchor_top = 0.0
	_ritual_margin.anchor_right = 0.78
	_ritual_margin.anchor_bottom = 0.0
	_ritual_margin.offset_left = 0.0
	_ritual_margin.offset_top = 0.0
	_ritual_margin.offset_right = 0.0
	_ritual_margin.offset_bottom = 78.0
	_ritual_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ritual_margin.add_theme_constant_override("margin_top", 22)
	add_child(_ritual_margin)

	var ritual_center: HBoxContainer = HBoxContainer.new()
	ritual_center.name = "RitualCenterRow"
	ritual_center.alignment = BoxContainer.ALIGNMENT_CENTER
	ritual_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ritual_center.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	ritual_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ritual_margin.add_child(ritual_center)

	_ritual_pill = PanelContainer.new()
	_ritual_pill.name = "RitualStepPill"
	_ritual_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_ritual_pill.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_ritual_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_ritual_style = StyleBoxFlat.new()
	_ritual_style.bg_color = Color(COLOR_LOCATION_BG.r, COLOR_LOCATION_BG.g, COLOR_LOCATION_BG.b, 0.72)
	_ritual_style.border_color = COLOR_BORDER_WARM
	_ritual_style.set_border_width_all(1)
	_ritual_style.set_corner_radius_all(12)
	_ritual_style.content_margin_left = 12.0
	_ritual_style.content_margin_right = 14.0
	_ritual_style.content_margin_top = 5.0
	_ritual_style.content_margin_bottom = 5.0
	_ritual_pill.add_theme_stylebox_override("panel", _ritual_style)
	ritual_center.add_child(_ritual_pill)

	var ritual_row: HBoxContainer = HBoxContainer.new()
	ritual_row.name = "RitualRow"
	ritual_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ritual_row.add_theme_constant_override("separation", 10)
	_ritual_pill.add_child(ritual_row)

	_ritual_dots = _RitualStepDotsCanvas.new()
	_ritual_dots.name = "RitualStepDots"
	_ritual_dots.custom_minimum_size = Vector2(64.0, 16.0)
	_ritual_dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ritual_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ritual_row.add_child(_ritual_dots)

	_ritual_label = Label.new()
	_ritual_label.name = "RitualStepLabel"
	_ritual_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ritual_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ritual_label.add_theme_color_override("font_color", COLOR_INK_LIGHT)
	_ritual_label.add_theme_color_override("font_shadow_color", COLOR_SHADOW)
	_ritual_label.add_theme_constant_override("shadow_offset_x", 0)
	_ritual_label.add_theme_constant_override("shadow_offset_y", 1)
	if _font != null:
		_ritual_label.add_theme_font_override("font", _font)
	ritual_row.add_child(_ritual_label)

	# 3. Floating hover/focus object whisper pill (strictly clear of y > 0.84)
	_whisper_pill = PanelContainer.new()
	_whisper_pill.name = "ObjectWhisperPill"
	_whisper_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_whisper_pill.focus_mode = Control.FOCUS_NONE
	_whisper_pill.z_index = 4

	_whisper_style = StyleBoxFlat.new()
	_whisper_style.bg_color = COLOR_GLASS_BG
	_whisper_style.border_color = COLOR_BORDER_WARM
	_whisper_style.set_border_width_all(1)
	_whisper_style.set_corner_radius_all(12)
	_whisper_style.content_margin_left = 14.0
	_whisper_style.content_margin_right = 14.0
	_whisper_style.content_margin_top = 6.0
	_whisper_style.content_margin_bottom = 6.0
	_whisper_pill.add_theme_stylebox_override("panel", _whisper_style)
	add_child(_whisper_pill)

	_whisper_label = Label.new()
	_whisper_label.name = "ObjectWhisperLabel"
	_whisper_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_whisper_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_whisper_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_whisper_label.add_theme_color_override("font_color", COLOR_INK_LIGHT)
	_whisper_label.add_theme_color_override("font_shadow_color", COLOR_SHADOW)
	_whisper_label.add_theme_constant_override("shadow_offset_x", 0)
	_whisper_label.add_theme_constant_override("shadow_offset_y", 1)
	if _font != null:
		_whisper_label.add_theme_font_override("font", _font)
	_whisper_pill.add_child(_whisper_label)

	# 4. Bottom-right ready-to-continue doorway pill (strictly clear of bottom subtitle zone)
	_doorway_margin = MarginContainer.new()
	_doorway_margin.name = "DoorwayMargin"
	_doorway_margin.anchor_left = 0.55
	_doorway_margin.anchor_top = 1.0
	_doorway_margin.anchor_right = 1.0
	_doorway_margin.anchor_bottom = 1.0
	_doorway_margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_doorway_margin.offset_left = 0.0
	_doorway_margin.offset_right = 0.0
	_doorway_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_doorway_margin.add_theme_constant_override("margin_right", 32)
	_doorway_margin.add_theme_constant_override("margin_bottom", 0)
	add_child(_doorway_margin)

	var doorway_row: HBoxContainer = HBoxContainer.new()
	doorway_row.name = "DoorwayRow"
	doorway_row.alignment = BoxContainer.ALIGNMENT_END
	doorway_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	doorway_row.size_flags_vertical = Control.SIZE_SHRINK_END
	doorway_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_doorway_margin.add_child(doorway_row)

	_doorway_button = Button.new()
	_doorway_button.name = "AdvanceDoorwayPill"
	_doorway_button.focus_mode = Control.FOCUS_ALL
	_doorway_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_doorway_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_doorway_button.size_flags_vertical = Control.SIZE_SHRINK_END
	_doorway_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_doorway_button.text = _format_doorway_text(_doorway_label)

	_doorway_style_normal = StyleBoxFlat.new()
	_doorway_style_normal.bg_color = COLOR_DOORWAY_BG
	_doorway_style_normal.border_color = COLOR_BORDER_WARM
	_doorway_style_normal.set_border_width_all(1)
	_doorway_style_normal.set_corner_radius_all(18)
	_doorway_style_normal.content_margin_left = 18.0
	_doorway_style_normal.content_margin_right = 18.0
	_doorway_style_normal.content_margin_top = 8.0
	_doorway_style_normal.content_margin_bottom = 8.0

	_doorway_style_hover = StyleBoxFlat.new()
	_doorway_style_hover.bg_color = COLOR_DOORWAY_HOVER_BG
	_doorway_style_hover.border_color = COLOR_BORDER_FOCUS
	_doorway_style_hover.set_border_width_all(2)
	_doorway_style_hover.set_corner_radius_all(18)
	_doorway_style_hover.content_margin_left = 18.0
	_doorway_style_hover.content_margin_right = 18.0
	_doorway_style_hover.content_margin_top = 8.0
	_doorway_style_hover.content_margin_bottom = 8.0

	_doorway_style_focus = StyleBoxFlat.new()
	_doorway_style_focus.bg_color = COLOR_DOORWAY_HOVER_BG
	_doorway_style_focus.border_color = COLOR_BORDER_FOCUS
	_doorway_style_focus.set_border_width_all(2)
	_doorway_style_focus.set_corner_radius_all(18)
	_doorway_style_focus.expand_margin_left = 2.0
	_doorway_style_focus.expand_margin_right = 2.0
	_doorway_style_focus.expand_margin_top = 2.0
	_doorway_style_focus.expand_margin_bottom = 2.0
	_doorway_style_focus.content_margin_left = 18.0
	_doorway_style_focus.content_margin_right = 18.0
	_doorway_style_focus.content_margin_top = 8.0
	_doorway_style_focus.content_margin_bottom = 8.0

	_doorway_button.add_theme_stylebox_override("normal", _doorway_style_normal)
	_doorway_button.add_theme_stylebox_override("hover", _doorway_style_hover)
	_doorway_button.add_theme_stylebox_override("pressed", _doorway_style_hover)
	_doorway_button.add_theme_stylebox_override("focus", _doorway_style_focus)
	_doorway_button.add_theme_color_override("font_color", COLOR_INK_LIGHT)
	_doorway_button.add_theme_color_override("font_hover_color", COLOR_INK_DARK)
	_doorway_button.add_theme_color_override("font_pressed_color", COLOR_INK_DARK)
	_doorway_button.add_theme_color_override("font_focus_color", COLOR_INK_DARK)
	if _font != null:
		_doorway_button.add_theme_font_override("font", _font)
	_doorway_button.pressed.connect(_on_doorway_pressed)
	doorway_row.add_child(_doorway_button)

	_apply_doorway_clearance()


func _apply_typography() -> void:
	if not _built:
		return
	var whisper_sz: int = roundi(float(BASE_WHISPER_FONT_SIZE) * _font_scale)
	var amb_sz: int = roundi(float(BASE_AMBIENT_TIP_FONT_SIZE) * _font_scale)
	var loc_sz: int = roundi(float(BASE_LOCATION_FONT_SIZE) * _font_scale)
	var door_sz: int = roundi(float(BASE_DOORWAY_FONT_SIZE) * _font_scale)
	var rit_sz: int = roundi(float(BASE_RITUAL_FONT_SIZE) * _font_scale)
	_whisper_label.add_theme_font_size_override("font_size", whisper_sz)
	_ambient_tip_label.add_theme_font_size_override("font_size", amb_sz)
	_location_label.add_theme_font_size_override("font_size", loc_sz)
	_doorway_button.add_theme_font_size_override("font_size", door_sz)
	_ritual_label.add_theme_font_size_override("font_size", rit_sz)


func _refresh_location_layout() -> void:
	if not _built:
		return
	var loc_sz: int = roundi(float(BASE_LOCATION_FONT_SIZE) * _font_scale)
	var text_sz: Vector2 = _measure_text(_location_label.text, loc_sz)
	var pad_h: float = _location_style.content_margin_left + _location_style.content_margin_right + 18.0
	var pad_v: float = _location_style.content_margin_top + _location_style.content_margin_bottom + 4.0
	var vp_size: Vector2 = _get_effective_viewport_size()
	var max_w: float = maxf(120.0, vp_size.x * 0.44)
	_location_pill.custom_minimum_size = Vector2(clampf(ceilf(text_sz.x + pad_h), 72.0, max_w), ceilf(text_sz.y + pad_v))


func _refresh_ambient_tip_layout() -> void:
	if not _built:
		return
	var amb_sz: int = roundi(float(BASE_AMBIENT_TIP_FONT_SIZE) * _font_scale)
	var text_sz: Vector2 = _measure_text(_ambient_tip_label.text, amb_sz)
	var pad_h: float = _ambient_tip_style.content_margin_left + _ambient_tip_style.content_margin_right + 8.0
	var pad_v: float = _ambient_tip_style.content_margin_top + _ambient_tip_style.content_margin_bottom + 4.0
	var vp_size: Vector2 = _get_effective_viewport_size()
	var max_w: float = maxf(120.0, vp_size.x * 0.46)
	_ambient_tip_pill.custom_minimum_size = Vector2(clampf(ceilf(text_sz.x + pad_h), 80.0, max_w), ceilf(text_sz.y + pad_v))


func _refresh_ritual_layout() -> void:
	if not _built:
		return
	var dots_w: float = maxf(24.0, float(_ritual_total_steps) * 14.0 + 4.0)
	_ritual_dots.custom_minimum_size = Vector2(dots_w, 16.0)
	_ritual_dots.set_steps(_ritual_total_steps, _ritual_current_step, _reduced_motion)
	var caption: String = _ritual_step_prompt if not _ritual_step_prompt.is_empty() else _ritual_title
	_ritual_label.visible = not caption.is_empty()
	_ritual_label.text = caption
	var rit_sz: int = roundi(float(BASE_RITUAL_FONT_SIZE) * _font_scale)
	var text_w: float = _measure_text(caption, rit_sz).x + 10.0 if not caption.is_empty() else 0.0
	var text_h: float = float(rit_sz) * 1.3
	var pad_h: float = _ritual_style.content_margin_left + _ritual_style.content_margin_right + 6.0
	var pad_v: float = _ritual_style.content_margin_top + _ritual_style.content_margin_bottom + 4.0
	var vp_size: Vector2 = _get_effective_viewport_size()
	var max_w: float = maxf(120.0, vp_size.x * 0.50)
	_ritual_pill.custom_minimum_size = Vector2(clampf(ceilf(dots_w + text_w + pad_h), 64.0, max_w), ceilf(maxf(22.0, text_h) + pad_v))


func _refresh_doorway_layout() -> void:
	if not _built:
		return
	_doorway_button.text = _format_doorway_text(_doorway_label)
	var door_sz: int = roundi(float(BASE_DOORWAY_FONT_SIZE) * _font_scale)
	var text_sz: Vector2 = _measure_text(_doorway_button.text, door_sz)
	var pad_h: float = _doorway_style_normal.content_margin_left + _doorway_style_normal.content_margin_right + 8.0
	var pad_v: float = _doorway_style_normal.content_margin_top + _doorway_style_normal.content_margin_bottom + 4.0
	var min_w: float = clampf(ceilf(text_sz.x + pad_h), 108.0, 300.0)
	var min_h: float = maxf(40.0, ceilf(text_sz.y + pad_v))
	_doorway_button.custom_minimum_size = Vector2(min_w, min_h)
	_apply_doorway_clearance()


func _apply_doorway_clearance() -> void:
	if not _built or _doorway_margin == null:
		return
	var vp_size: Vector2 = _get_effective_viewport_size()
	var subtitle_ceiling_y: float = floorf(vp_size.y * SUBTITLE_SAFE_Y_MAX) - 6.0
	var min_bottom_offset: float = maxf(0.0, vp_size.y - subtitle_ceiling_y)
	var effective_bottom: float = maxf(min_bottom_offset, _bottom_clearance_px + 14.0 + _safe_insets.w)
	var band_h: float = maxf(72.0, _doorway_button.custom_minimum_size.y + 18.0)
	_doorway_margin.offset_bottom = -effective_bottom
	_doorway_margin.offset_top = -(effective_bottom + band_h)


func _refresh_active_whisper(instant: bool) -> void:
	if not _free_roam_active or _silence_hold_active or _modal_active:
		_hide_whisper(true)
		return
	var target_id: StringName = _hovered_hotspot_id if not _hovered_hotspot_id.is_empty() else _focused_hotspot_id
	if target_id.is_empty():
		if not _custom_whisper_active:
			_hide_whisper(instant or _reduced_motion)
		return
	var entry: _HotspotEntry = _find_entry(target_id)
	if entry == null or not _is_entry_allowed(entry):
		_hide_whisper(instant or _reduced_motion)
		return
	var whisper_text: String = _resolve_entry_whisper(entry)
	if whisper_text.is_empty():
		_hide_whisper(instant or _reduced_motion)
		return
	_active_whisper_id = entry.hotspot_id
	_active_whisper_text = whisper_text
	_active_whisper_anchor = entry.anchor_norm
	_present_whisper(_active_whisper_text, _active_whisper_anchor, instant or _reduced_motion)
	whisper_changed.emit(_active_whisper_id, _active_whisper_text)
	_emit_occlusion_telemetry()


func _present_whisper(text: String, anchor_norm: Vector2, instant: bool) -> void:
	_kill_whisper_tween()
	_whisper_showing = true
	_whisper_label.text = sanitize_whisper_text(text)
	_whisper_pill.visible = true
	_position_whisper_pill_for(anchor_norm)

	if instant or not is_inside_tree():
		_whisper_pill.modulate.a = 1.0
		return

	_whisper_pill.modulate.a = 0.0
	_whisper_tween = create_tween()
	_whisper_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	_whisper_tween.tween_property(_whisper_pill, "modulate:a", 1.0, WHISPER_FADE_IN_SEC)


func _hide_whisper(instant: bool) -> void:
	var had_whisper: bool = _whisper_showing or (not _active_whisper_text.is_empty()) or _whisper_pill.visible
	_whisper_showing = false
	_active_whisper_id = &""
	_active_whisper_text = ""
	_kill_whisper_tween()
	if not _whisper_pill.visible:
		if had_whisper:
			whisper_changed.emit(&"", "")
		return
	if instant or not is_inside_tree():
		_whisper_pill.visible = false
		_whisper_pill.modulate.a = 0.0
		_whisper_label.text = ""
		if had_whisper:
			whisper_changed.emit(&"", "")
		_emit_occlusion_telemetry()
		return
	_whisper_tween = create_tween()
	_whisper_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	_whisper_tween.tween_property(_whisper_pill, "modulate:a", 0.0, WHISPER_FADE_OUT_SEC)
	_whisper_tween.tween_callback(_on_whisper_hidden)
	if had_whisper:
		whisper_changed.emit(&"", "")


func _on_whisper_hidden() -> void:
	_whisper_tween = null
	_whisper_showing = false
	_whisper_pill.visible = false
	_whisper_pill.modulate.a = 0.0
	_whisper_label.text = ""
	_emit_occlusion_telemetry()


func _position_whisper_pill() -> void:
	_position_whisper_pill_for(_active_whisper_anchor)


func _position_whisper_pill_for(anchor_norm: Vector2) -> void:
	var vp_size: Vector2 = _get_effective_viewport_size()
	var font_sz: int = roundi(float(BASE_WHISPER_FONT_SIZE) * _font_scale)
	var text_sz: Vector2 = _measure_text(_whisper_label.text, font_sz)
	var pad_h: float = _whisper_style.content_margin_left + _whisper_style.content_margin_right + 6.0
	var pad_v: float = _whisper_style.content_margin_top + _whisper_style.content_margin_bottom + 4.0
	var max_pill_w: float = maxf(120.0, vp_size.x - 48.0 - _safe_insets.x - _safe_insets.z)
	var pill_w: float = clampf(ceilf(text_sz.x + pad_h), 64.0, max_pill_w)
	var pill_h: float = maxf(32.0, ceilf(text_sz.y + pad_v))

	_whisper_pill.custom_minimum_size = Vector2(pill_w, pill_h)
	_whisper_pill.size = Vector2(pill_w, pill_h)

	var dot_pos: Vector2 = _norm_to_screen(anchor_norm)
	var min_x: float = 16.0 + _safe_insets.x
	var max_x: float = maxf(min_x, vp_size.x - 16.0 - _safe_insets.z - pill_w)
	var target_x: float = clampf(dot_pos.x - pill_w * 0.5, min_x, max_x)

	var min_y: float = 14.0 + _safe_insets.y
	# Strictly clear of bottom subtitle zone (y > 0.84) AND any active subtitle clearance.
	var subtitle_ceiling_y: float = floorf(vp_size.y * SUBTITLE_SAFE_Y_MAX) - 4.0
	if _bottom_clearance_px > 0.0:
		subtitle_ceiling_y = minf(subtitle_ceiling_y, vp_size.y - _bottom_clearance_px - 10.0)
	var max_y: float = maxf(min_y, subtitle_ceiling_y - pill_h)

	# Prefer hovering gently above the hotspot dot so cursor/finger never occludes the text.
	var above_y: float = dot_pos.y - pill_h - 22.0
	var below_y: float = dot_pos.y + 22.0
	var target_y: float = above_y
	if above_y < min_y and below_y <= max_y:
		target_y = below_y
	target_y = clampf(target_y, min_y, max_y)

	_whisper_pill.position = Vector2(roundf(target_x), roundf(target_y))


func _show_location(instant: bool) -> void:
	_kill_location_tween()
	_location_showing = true
	_location_pill.visible = true
	if instant or not is_inside_tree():
		_location_pill.modulate.a = 1.0
		return
	_location_tween = create_tween()
	_location_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	_location_tween.tween_property(_location_pill, "modulate:a", 1.0, FADE_IN_SEC)


func _hide_location(instant: bool) -> void:
	_kill_location_tween()
	_location_showing = false
	if not _location_pill.visible:
		_location_pill.modulate.a = 0.0
		return
	if instant or not is_inside_tree():
		_location_pill.visible = false
		_location_pill.modulate.a = 0.0
		return
	_location_tween = create_tween()
	_location_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	_location_tween.tween_property(_location_pill, "modulate:a", 0.0, FADE_OUT_SEC)
	_location_tween.tween_callback(_on_location_hidden)


func _on_location_hidden() -> void:
	_location_tween = null
	_location_showing = false
	_location_pill.visible = false
	_location_pill.modulate.a = 0.0
	_emit_occlusion_telemetry()


func _present_ambient_tip(whisper_id: StringName, text: String, instant: bool) -> void:
	_ambient_tip_id = whisper_id
	_ambient_tip_text = _sanitize_ambient_tip_text(text)
	if _ambient_tip_text.is_empty():
		_hide_ambient_tip(instant)
		return
	_ambient_tip_label.text = _ambient_tip_text
	_refresh_ambient_tip_layout()
	if not _free_roam_active or _silence_hold_active or _modal_active:
		_hide_ambient_tip(true)
	else:
		_show_ambient_tip(instant)
	ambient_whisper_rotated.emit(_ambient_tip_id, _ambient_tip_text)
	_emit_occlusion_telemetry()


func _show_ambient_tip(instant: bool) -> void:
	_kill_ambient_tip_tween()
	_ambient_tip_showing = true
	_ambient_tip_pill.visible = true
	if instant or not is_inside_tree():
		_ambient_tip_pill.modulate.a = 1.0
		return
	_ambient_tip_pill.modulate.a = 0.0
	_ambient_tip_tween = create_tween()
	_ambient_tip_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	_ambient_tip_tween.tween_property(_ambient_tip_pill, "modulate:a", 1.0, FADE_IN_SEC)


func _hide_ambient_tip(instant: bool) -> void:
	_kill_ambient_tip_tween()
	_ambient_tip_showing = false
	if not _ambient_tip_pill.visible:
		_ambient_tip_pill.modulate.a = 0.0
		return
	if instant or not is_inside_tree():
		_ambient_tip_pill.visible = false
		_ambient_tip_pill.modulate.a = 0.0
		return
	_ambient_tip_tween = create_tween()
	_ambient_tip_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	_ambient_tip_tween.tween_property(_ambient_tip_pill, "modulate:a", 0.0, FADE_OUT_SEC)
	_ambient_tip_tween.tween_callback(_on_ambient_tip_hidden)


func _on_ambient_tip_hidden() -> void:
	_ambient_tip_tween = null
	_ambient_tip_showing = false
	_ambient_tip_pill.visible = false
	_ambient_tip_pill.modulate.a = 0.0
	_emit_occlusion_telemetry()


func _sync_ritual_visibility(instant: bool) -> void:
	var should_show: bool = _ritual_active and _ritual_total_steps > 0 and _free_roam_active and not _silence_hold_active and not _modal_active
	_kill_ritual_tween()
	if should_show:
		_ritual_showing = true
		_ritual_pill.visible = true
		if instant or not is_inside_tree():
			_ritual_pill.modulate.a = 1.0
			return
		_ritual_tween = create_tween()
		_ritual_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		_ritual_tween.tween_property(_ritual_pill, "modulate:a", 1.0, FADE_IN_SEC)
	else:
		_ritual_showing = false
		if not _ritual_pill.visible:
			_ritual_pill.modulate.a = 0.0
			return
		if instant or not is_inside_tree():
			_ritual_pill.visible = false
			_ritual_pill.modulate.a = 0.0
			return
		_ritual_tween = create_tween()
		_ritual_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
		_ritual_tween.tween_property(_ritual_pill, "modulate:a", 0.0, FADE_OUT_SEC)
		_ritual_tween.tween_callback(_on_ritual_hidden)


func _on_ritual_hidden() -> void:
	_ritual_tween = null
	_ritual_showing = false
	_ritual_pill.visible = false
	_ritual_pill.modulate.a = 0.0
	_emit_occlusion_telemetry()


func _get_matching_guidance_entries(scene_id: StringName, trigger_state: String, category: String) -> Array[Dictionary]:
	var scene_str: String = String(scene_id)
	var exact: Array[Dictionary] = []
	var generic: Array[Dictionary] = []
	for entry: Dictionary in _guidance_bank:
		if _family_boundary_locked and not bool(entry.get("family_boundary_safe", true)):
			continue
		if not trigger_state.is_empty() and String(entry.get("trigger_state", "")) != trigger_state:
			continue
		if not category.is_empty() and String(entry.get("category", "")) != category:
			continue
		var entry_scene: String = String(entry.get("scene_id", "any"))
		if not scene_str.is_empty() and entry_scene == scene_str:
			exact.append(entry)
		elif entry_scene == "any" or scene_str.is_empty():
			generic.append(entry)
	var merged: Array[Dictionary] = []
	for e: Dictionary in exact:
		merged.append(e)
	for g: Dictionary in generic:
		merged.append(g)
	return merged


func _is_current_ambient_tip_boundary_safe() -> bool:
	if _ambient_tip_id.is_empty():
		return true
	var tip_id_str: String = String(_ambient_tip_id)
	for entry: Dictionary in _scene_guidance + _guidance_bank:
		if String(entry.get("whisper_id", "")) == tip_id_str:
			return bool(entry.get("family_boundary_safe", true))
	return true


func _sanitize_ambient_tip_text(raw: String) -> String:
	var single: String = raw.replace("\r\n", " ").replace("\n", " ").replace("\r", " ").strip_edges()
	if single.length() <= MAX_AMBIENT_TIP_CHARS:
		return single
	return single.substr(0, MAX_AMBIENT_TIP_CHARS)


func _sync_doorway_visibility(instant: bool) -> void:
	var should_show: bool = _advance_ready and _free_roam_active and not _silence_hold_active and not _modal_active
	_kill_doorway_tween()
	if should_show:
		_doorway_showing = true
		_apply_doorway_clearance()
		_doorway_button.visible = true
		_doorway_button.disabled = false
		_doorway_button.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
		_doorway_button.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
		if instant or not is_inside_tree():
			_doorway_button.modulate.a = 1.0
			return
		_doorway_tween = create_tween()
		_doorway_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		_doorway_tween.tween_property(_doorway_button, "modulate:a", 1.0, FADE_IN_SEC)
	else:
		_doorway_showing = false
		_doorway_button.disabled = true
		_doorway_button.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		_doorway_button.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
		if not _doorway_button.visible:
			_doorway_button.modulate.a = 0.0
			return
		if instant or not is_inside_tree():
			_doorway_button.visible = false
			_doorway_button.modulate.a = 0.0
			return
		_doorway_tween = create_tween()
		_doorway_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
		_doorway_tween.tween_property(_doorway_button, "modulate:a", 0.0, FADE_OUT_SEC)
		_doorway_tween.tween_callback(_on_doorway_hidden)


func _on_doorway_hidden() -> void:
	_doorway_tween = null
	_doorway_showing = false
	_doorway_button.visible = false
	_doorway_button.modulate.a = 0.0
	_emit_occlusion_telemetry()


func _set_beacons_visible(show_beacons: bool, instant: bool) -> void:
	_kill_beacon_tween()
	if show_beacons:
		_beacon_canvas.visible = true
		if instant or not is_inside_tree():
			_beacon_canvas.modulate.a = 1.0
			_beacon_canvas.queue_redraw()
			return
		_beacon_tween = create_tween()
		_beacon_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		_beacon_tween.tween_property(_beacon_canvas, "modulate:a", 1.0, FADE_IN_SEC)
	else:
		if not _beacon_canvas.visible:
			_beacon_canvas.modulate.a = 0.0
			return
		if instant or not is_inside_tree():
			_beacon_canvas.visible = false
			_beacon_canvas.modulate.a = 0.0
			return
		_beacon_tween = create_tween()
		_beacon_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
		_beacon_tween.tween_property(_beacon_canvas, "modulate:a", 0.0, FADE_OUT_SEC)
		_beacon_tween.tween_callback(_on_beacons_hidden)


func _on_beacons_hidden() -> void:
	_beacon_tween = null
	_beacon_canvas.visible = false
	_beacon_canvas.modulate.a = 0.0


func _sync_beacons() -> void:
	if not _built:
		return
	var draw_items: Array[Dictionary] = []
	for entry: _HotspotEntry in _hotspots:
		if not _is_entry_allowed(entry):
			continue
		var highlighted: bool = (entry.hotspot_id == _hovered_hotspot_id) or (entry.hotspot_id == _focused_hotspot_id)
		draw_items.append({
			"anchor_norm": entry.anchor_norm,
			"tier": entry.tier,
			"highlighted": highlighted,
			"phase_offset": entry.phase_offset,
		})
	_beacon_canvas.set_items(draw_items, _reduced_motion)


func _update_processing_state() -> void:
	if not _built:
		set_process(false)
		return
	var active_base: bool = (
		visible
		and _free_roam_active
		and not _silence_hold_active
		and not _modal_active
		and not _reduced_motion
	)
	var need_pulse: bool = active_base and _has_unexplored_hotspots()
	var need_rotate: bool = active_base and _ambient_rotation_enabled and not _get_matching_guidance_entries(_current_scene_id, "", "").is_empty()
	set_process(need_pulse or need_rotate)


func _has_unexplored_hotspots() -> bool:
	for entry: _HotspotEntry in _hotspots:
		if _is_entry_allowed(entry) and entry.tier <= 0:
			return true
	return false


func _is_entry_allowed(entry: _HotspotEntry) -> bool:
	if not _family_boundary_locked:
		return true
	if entry.boundary_safe:
		return true
	if entry.boundary_skip:
		return false
	return not entry.boundary_alt_whisper.is_empty() or not entry.boundary_alt_label.is_empty()


func _resolve_entry_whisper(entry: _HotspotEntry) -> String:
	if _family_boundary_locked and not entry.boundary_safe:
		if not entry.boundary_alt_whisper.is_empty():
			return sanitize_whisper_text(entry.boundary_alt_whisper)
		if not entry.boundary_alt_label.is_empty():
			return sanitize_whisper_text(entry.boundary_alt_label)
		return ""
	var base: String = entry.hover_whisper if not entry.hover_whisper.is_empty() else entry.label
	return sanitize_whisper_text(base)


func _parse_hotspot_dict(item: Dictionary, index: int) -> _HotspotEntry:
	var raw_id: String = String(item.get("hotspot_id", item.get("id", item.get("canonical_prop_id", "")))).strip_edges()
	if raw_id.is_empty():
		return null

	var anchor: Vector2 = Vector2(0.5, 0.5)
	var raw_anchor: Variant = item.get("anchor_norm", null)
	if raw_anchor is Vector2:
		anchor = raw_anchor as Vector2
	elif raw_anchor is Array:
		var arr: Array = raw_anchor as Array
		if arr.size() >= 2:
			anchor = Vector2(float(arr[0]), float(arr[1]))
	elif item.has("x") and item.has("y"):
		anchor = Vector2(float(item.get("x", 0.5)), float(item.get("y", 0.5)))

	var label_str: String = String(item.get("label", raw_id))
	var whisper_str: String = String(item.get("hover_whisper", item.get("whisper", label_str)))
	var tier_val: int = int(item.get("tier", item.get("inspection_tier", 1 if bool(item.get("inspected", false)) else 0)))
	var b_safe: bool = bool(item.get("boundary_safe", item.get("family_boundary_safe", true)))
	var b_skip: bool = bool(item.get("boundary_skip", false))
	var alt_label: String = ""
	var alt_whisper: String = ""
	var raw_alt: Variant = item.get("boundary_alt", null)
	if raw_alt is Dictionary:
		var alt_dict: Dictionary = raw_alt as Dictionary
		alt_label = sanitize_whisper_text(String(alt_dict.get("label", "")))
		alt_whisper = sanitize_whisper_text(String(alt_dict.get("hover_whisper", alt_dict.get("whisper", alt_label))))
	elif raw_alt is String:
		alt_whisper = sanitize_whisper_text(raw_alt as String)

	var entry: _HotspotEntry = _HotspotEntry.new()
	entry.hotspot_id = StringName(raw_id)
	entry.anchor_norm = clamp_safe_anchor(anchor)
	entry.label = sanitize_whisper_text(label_str)
	entry.hover_whisper = sanitize_whisper_text(whisper_str)
	entry.tier = clampi(tier_val, 0, 3)
	entry.inspected = entry.tier >= 1
	entry.boundary_safe = b_safe
	entry.boundary_skip = b_skip
	entry.boundary_alt_label = alt_label
	entry.boundary_alt_whisper = alt_whisper
	entry.gesture = String(item.get("gesture", "TAP_TOUCH"))
	entry.phase_offset = float(index) * 1.15
	return entry


func _find_entry(hotspot_id: StringName) -> _HotspotEntry:
	for entry: _HotspotEntry in _hotspots:
		if entry.hotspot_id == hotspot_id:
			return entry
	return null


func _norm_to_screen(anchor_norm: Vector2) -> Vector2:
	var vp_size: Vector2 = _get_effective_viewport_size()
	return Vector2(anchor_norm.x * vp_size.x, anchor_norm.y * vp_size.y)


func _get_effective_viewport_size() -> Vector2:
	if is_inside_tree():
		var rect_sz: Vector2 = get_viewport_rect().size
		if rect_sz.x > 0.0 and rect_sz.y > 0.0:
			return rect_sz
	if size.x > 0.0 and size.y > 0.0:
		return size
	return DEFAULT_DESIGN_SIZE


func _measure_text(text_str: String, font_size: int) -> Vector2:
	var measure_font: Font = _font if _font != null else ThemeDB.fallback_font
	if measure_font == null:
		return Vector2(float(maxi(1, text_str.length())) * float(font_size) * 0.9, float(font_size) * 1.3)
	var sz: Vector2 = measure_font.get_string_size(text_str, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	return Vector2(maxf(sz.x, float(font_size)), maxf(sz.y, float(font_size) * 1.25))


func _sanitize_location_text(raw: String) -> String:
	var single: String = raw.replace("\r\n", " ").replace("\n", " ").replace("\r", " ").strip_edges()
	if single.length() <= MAX_LOCATION_CHARS:
		return single
	return single.substr(0, MAX_LOCATION_CHARS)


func _sanitize_doorway_label(raw: String) -> String:
	var single: String = raw.replace("\r\n", " ").replace("\n", " ").replace("\r", " ").strip_edges()
	if single.is_empty():
		return DEFAULT_DOORWAY_LABEL
	if single.length() <= MAX_DOORWAY_CHARS:
		return single
	return single.substr(0, MAX_DOORWAY_CHARS)


func _format_doorway_text(label_text: String) -> String:
	var clean: String = _sanitize_doorway_label(label_text)
	if clean.ends_with("›") or clean.ends_with("→"):
		return clean
	return "%s ›" % clean


func _hide_all_immediately() -> void:
	_kill_all_tweens()
	_location_showing = false
	_whisper_showing = false
	_doorway_showing = false
	_ambient_tip_showing = false
	_ritual_showing = false
	_beacon_canvas.visible = false
	_beacon_canvas.modulate.a = 0.0
	_location_pill.visible = false
	_location_pill.modulate.a = 0.0
	_ambient_tip_pill.visible = false
	_ambient_tip_pill.modulate.a = 0.0
	_ritual_pill.visible = false
	_ritual_pill.modulate.a = 0.0
	_whisper_pill.visible = false
	_whisper_pill.modulate.a = 0.0
	_doorway_button.visible = false
	_doorway_button.modulate.a = 0.0
	_doorway_button.disabled = true
	_doorway_button.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_doorway_button.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED


func _kill_location_tween() -> void:
	if _location_tween != null and _location_tween.is_valid():
		_location_tween.kill()
	_location_tween = null


func _kill_whisper_tween() -> void:
	if _whisper_tween != null and _whisper_tween.is_valid():
		_whisper_tween.kill()
	_whisper_tween = null


func _kill_doorway_tween() -> void:
	if _doorway_tween != null and _doorway_tween.is_valid():
		_doorway_tween.kill()
	_doorway_tween = null


func _kill_beacon_tween() -> void:
	if _beacon_tween != null and _beacon_tween.is_valid():
		_beacon_tween.kill()
	_beacon_tween = null


func _kill_ambient_tip_tween() -> void:
	if _ambient_tip_tween != null and _ambient_tip_tween.is_valid():
		_ambient_tip_tween.kill()
	_ambient_tip_tween = null


func _kill_ritual_tween() -> void:
	if _ritual_tween != null and _ritual_tween.is_valid():
		_ritual_tween.kill()
	_ritual_tween = null


func _kill_all_tweens() -> void:
	_kill_location_tween()
	_kill_whisper_tween()
	_kill_doorway_tween()
	_kill_beacon_tween()
	_kill_ambient_tip_tween()
	_kill_ritual_tween()


func _emit_occlusion_telemetry() -> void:
	if not _built:
		return
	var occ: float = measure_occlusion_ratio()
	occlusion_updated.emit(occ, occ <= MAX_HUD_OCCLUSION_BUDGET)


func _on_doorway_pressed() -> void:
	if not _advance_ready or _silence_hold_active or _modal_active:
		return
	advance_requested.emit()


func _on_app_settings_updated(snapshot: Dictionary) -> void:
	apply_settings(snapshot)


func _on_viewport_resized() -> void:
	_apply_safe_area()
	_refresh_location_layout()
	_refresh_ambient_tip_layout()
	_refresh_ritual_layout()
	_refresh_doorway_layout()
	if is_whisper_visible():
		_position_whisper_pill()
	_beacon_canvas.queue_redraw()
	_emit_occlusion_telemetry()


func _apply_safe_area() -> void:
	if not _built or not is_inside_tree():
		return
	var inset_l: float = 0.0
	var inset_t: float = 0.0
	var inset_r: float = 0.0
	var inset_b: float = 0.0
	if OS.has_feature("mobile"):
		var win: Rect2 = Rect2(DisplayServer.window_get_position(), DisplayServer.window_get_size())
		var safe: Rect2 = Rect2(DisplayServer.get_display_safe_area())
		var inner: Rect2 = safe.intersection(win)
		var vp_size: Vector2 = get_viewport_rect().size
		if win.has_area() and inner.has_area() and vp_size.x > 0.0 and vp_size.y > 0.0:
			var units: Vector2 = vp_size / win.size
			var first: Vector2 = (inner.position - win.position) * units
			var last: Vector2 = (win.end - inner.end) * units
			inset_l = maxf(0.0, first.x)
			inset_t = maxf(0.0, first.y)
			inset_r = maxf(0.0, last.x)
			inset_b = maxf(0.0, last.y)
	_safe_insets = Vector4(inset_l, inset_t, inset_r, inset_b)
	_location_margin.add_theme_constant_override("margin_left", 28 + ceili(inset_l))
	_location_margin.add_theme_constant_override("margin_top", 22 + ceili(inset_t))
	_ritual_margin.add_theme_constant_override("margin_top", 22 + ceili(inset_t))
	_doorway_margin.add_theme_constant_override("margin_right", 32 + ceili(inset_r))
	_apply_doorway_clearance()


class _HotspotEntry:
	extends RefCounted

	var hotspot_id: StringName = &""
	var label: String = ""
	var hover_whisper: String = ""
	var anchor_norm: Vector2 = Vector2(0.5, 0.5)
	var tier: int = 0
	var inspected: bool = false
	var boundary_safe: bool = true
	var boundary_skip: bool = false
	var boundary_alt_label: String = ""
	var boundary_alt_whisper: String = ""
	var gesture: String = "TAP_TOUCH"
	var phase_offset: float = 0.0


class _StaticAccentDot:
	extends Control

	const DOT_COLOR: Color = Color(0.957, 0.761, 0.455, 0.90)

	func _draw() -> void:
		var center: Vector2 = size * 0.5
		var radius: float = minf(size.x, size.y) * 0.38
		draw_circle(center, radius, DOT_COLOR)


class _RitualStepDotsCanvas:
	extends Control

	const COLOR_DONE: Color = Color(0.957, 0.761, 0.455, 0.94)
	const COLOR_CURRENT: Color = Color(0.973, 0.953, 0.910, 0.96)
	const COLOR_CURRENT_RING: Color = Color(0.949, 0.714, 0.427, 0.72)
	const COLOR_PENDING: Color = Color(0.933, 0.855, 0.725, 0.36)

	var _total_steps: int = 0
	var _current_step: int = 0
	var _reduced_motion: bool = false

	func set_steps(total_steps: int, current_step: int, reduced_motion: bool) -> void:
		_total_steps = clampi(total_steps, 0, 8)
		_current_step = clampi(current_step, 0, _total_steps)
		_reduced_motion = reduced_motion
		queue_redraw()

	func set_reduced_motion(reduced_motion: bool) -> void:
		_reduced_motion = reduced_motion
		queue_redraw()

	func _draw() -> void:
		if _total_steps <= 0 or size.x <= 4.0 or size.y <= 4.0:
			return
		var spacing: float = 14.0
		var span_w: float = float(maxi(0, _total_steps - 1)) * spacing
		var start_x: float = (size.x - span_w) * 0.5
		var cy: float = size.y * 0.5
		for idx: int in range(_total_steps):
			var center: Vector2 = Vector2(start_x + float(idx) * spacing, cy)
			if idx < _current_step:
				draw_circle(center, 3.6, COLOR_DONE)
			elif idx == _current_step and _current_step < _total_steps:
				draw_arc(center, 5.4 if not _reduced_motion else 4.8, 0.0, TAU, 20, COLOR_CURRENT_RING, 1.3, true)
				draw_circle(center, 2.8, COLOR_CURRENT)
			else:
				draw_arc(center, 3.2, 0.0, TAU, 18, COLOR_PENDING, 1.2, true)


class _HotspotBeaconCanvas:
	extends Control

	const COLOR_SCRIM: Color = Color(0.078, 0.094, 0.118, 0.28)
	const COLOR_GOLD_CORE: Color = Color(0.965, 0.808, 0.494, 1.0)
	const COLOR_GOLD_HALO: Color = Color(0.949, 0.714, 0.427, 1.0)
	const COLOR_WARM_RING: Color = Color(0.933, 0.855, 0.725, 1.0)
	const COLOR_FOCUS_RING: Color = Color(0.973, 0.953, 0.910, 0.90)

	var _items: Array[Dictionary] = []
	var _phase: float = 0.0
	var _reduced_motion: bool = false

	func set_items(items: Array[Dictionary], reduced_motion: bool) -> void:
		_items = items
		_reduced_motion = reduced_motion
		queue_redraw()

	func clear_items() -> void:
		_items.clear()
		queue_redraw()

	func set_phase(phase: float) -> void:
		_phase = phase
		queue_redraw()

	func set_reduced_motion(reduced_motion: bool) -> void:
		_reduced_motion = reduced_motion
		queue_redraw()

	func _draw() -> void:
		if _items.is_empty() or size.x <= 4.0 or size.y <= 4.0:
			return
		for item: Dictionary in _items:
			var anchor: Vector2 = item.get("anchor_norm", Vector2(0.5, 0.5)) as Vector2
			var tier: int = int(item.get("tier", 0))
			var highlighted: bool = bool(item.get("highlighted", false))
			var offset: float = float(item.get("phase_offset", 0.0))
			var center: Vector2 = Vector2(anchor.x * size.x, anchor.y * size.y)

			if tier <= 0:
				# Unexplored hotspot: subtle warm golden breathing dot (static when reduced_motion == true)
				var breath: float = 0.5 if _reduced_motion else (0.5 + 0.5 * sin(_phase + offset))
				var scrim_r: float = 11.5 if highlighted else (9.5 + 2.0 * breath)
				draw_circle(center, scrim_r, COLOR_SCRIM)

				var halo_r: float = (13.0 if highlighted else 10.5) + (0.0 if _reduced_motion else 3.5 * breath)
				var halo_alpha: float = 0.52 if highlighted else (0.20 + 0.24 * breath)
				var halo_col: Color = Color(COLOR_GOLD_HALO.r, COLOR_GOLD_HALO.g, COLOR_GOLD_HALO.b, halo_alpha)
				draw_arc(center, halo_r, 0.0, TAU, 32, halo_col, 1.5, true)

				var core_r: float = 5.4 if highlighted else (4.2 + 0.9 * breath)
				var core_alpha: float = 0.96 if highlighted else (0.72 + 0.22 * breath)
				var core_col: Color = Color(COLOR_GOLD_CORE.r, COLOR_GOLD_CORE.g, COLOR_GOLD_CORE.b, core_alpha)
				draw_circle(center, core_r, core_col)
			else:
				# Inspected hotspot: softens cleanly to a calm static warm ring across tiers 1 -> 2 -> 3
				var ring_alpha: float = 0.44
				if tier == 2:
					ring_alpha = 0.32
				elif tier >= 3:
					ring_alpha = 0.20
				if highlighted:
					ring_alpha = minf(0.86, ring_alpha + 0.34)
				var ring_r: float = 8.5 if highlighted else 7.2
				draw_circle(center, ring_r + 2.5, Color(COLOR_SCRIM.r, COLOR_SCRIM.g, COLOR_SCRIM.b, ring_alpha * 0.45))
				var ring_col: Color = Color(COLOR_WARM_RING.r, COLOR_WARM_RING.g, COLOR_WARM_RING.b, ring_alpha)
				draw_arc(center, ring_r, 0.0, TAU, 32, ring_col, 1.8 if highlighted else 1.4, true)
				if tier == 1:
					draw_circle(center, 2.0, Color(COLOR_GOLD_HALO.r, COLOR_GOLD_HALO.g, COLOR_GOLD_HALO.b, ring_alpha * 0.72))

			# Non-color hover/focus accessibility ring
			if highlighted:
				var focus_r: float = 16.5 if tier <= 0 else 13.0
				draw_arc(center, focus_r, 0.0, TAU, 36, COLOR_FOCUS_RING, 1.4, true)
