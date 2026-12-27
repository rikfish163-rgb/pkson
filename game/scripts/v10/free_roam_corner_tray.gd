class_name FreeRoamCornerTray
extends Control

## Minimalist Unobtrusive Pocket Dock for 《给明天留一份》 v10 Free-Roam.
## Anchored top-right directly below the corner pause icon (or bottom-right clear of subtitles),
## strictly <= 4% viewport area across 1.0x / 1.2x / 1.35x elder font scales.
## Displays compact warm pill buttons ONLY during FREE_ROAM:
##   手机 [1] (with subtle warm amber unread dot, no cluttered numbers),
##   收音机 [2], 桌面3D [3], 手账 [4], 地图 [5], 继续 (gently highlighted once ready).
## Binds the 5 real transparent icons under res://assets/ui/v10/icon_{phone,radio,3d_desk,journal,map}.png
## and handles keyboard hotkeys 1-5 exclusively while visible in FREE_ROAM.
## Auto-hides cleanly during cinema story beats, silence holds, and modal views.
## Idle-gated _process(false) when hidden or under reduced_motion; zero ObjectDB/audio leaks.

signal action_requested(action_id: StringName)
signal phone_requested()
signal radio_requested()
signal workbench_3d_requested()
signal journal_requested()
signal map_requested()
signal continue_requested()
signal tray_visibility_changed(is_visible: bool)
signal occlusion_updated(area_ratio: float, within_budget: bool)

enum DockAnchor {
	TOP_RIGHT_BELOW_PAUSE = 0,
	BOTTOM_RIGHT_CLEAR = 1,
}

const ACTION_PHONE: StringName = &"phone"
const ACTION_RADIO: StringName = &"radio"
const ACTION_WORKBENCH_3D: StringName = &"workbench_3d"
const ACTION_JOURNAL: StringName = &"journal"
const ACTION_MAP: StringName = &"map"
const ACTION_CONTINUE: StringName = &"continue"

const ACTION_ORDER: Array[StringName] = [
	ACTION_PHONE,
	ACTION_RADIO,
	ACTION_WORKBENCH_3D,
	ACTION_JOURNAL,
	ACTION_MAP,
	ACTION_CONTINUE,
]

const DEFAULT_LABELS: Dictionary[StringName, String] = {
	ACTION_PHONE: "手机",
	ACTION_RADIO: "收音机",
	ACTION_WORKBENCH_3D: "桌面3D",
	ACTION_JOURNAL: "手账",
	ACTION_MAP: "地图",
	ACTION_CONTINUE: "继续",
}

const ICON_PATHS: Dictionary[StringName, String] = {
	ACTION_PHONE: "res://assets/ui/v10/icon_phone.png",
	ACTION_RADIO: "res://assets/ui/v10/icon_radio.png",
	ACTION_WORKBENCH_3D: "res://assets/ui/v10/icon_3d_desk.png",
	ACTION_JOURNAL: "res://assets/ui/v10/icon_journal.png",
	ACTION_MAP: "res://assets/ui/v10/icon_map.png",
}

const HOTKEY_ACTIONS: Dictionary[Key, StringName] = {
	KEY_1: ACTION_PHONE,
	KEY_2: ACTION_RADIO,
	KEY_3: ACTION_WORKBENCH_3D,
	KEY_4: ACTION_JOURNAL,
	KEY_5: ACTION_MAP,
}

const KEYPAD_HOTKEY_ACTIONS: Dictionary[Key, StringName] = {
	KEY_KP_1: ACTION_PHONE,
	KEY_KP_2: ACTION_RADIO,
	KEY_KP_3: ACTION_WORKBENCH_3D,
	KEY_KP_4: ACTION_JOURNAL,
	KEY_KP_5: ACTION_MAP,
}

const ACTION_HOTKEY_NUMBERS: Dictionary[StringName, int] = {
	ACTION_PHONE: 1,
	ACTION_RADIO: 2,
	ACTION_WORKBENCH_3D: 3,
	ACTION_JOURNAL: 4,
	ACTION_MAP: 5,
}

const BASE_ICON_PX: float = 16.0

const FONT_PATH: String = "res://assets/fonts/lxgw_wenkai.ttf"
const BASE_FONT_SIZE: int = 14
const MIN_FONT_SCALE: float = 1.0
const MAX_FONT_SCALE: float = 1.35
const MAX_VIEWPORT_AREA_RATIO: float = 0.04
const PAUSE_ICON_CLEARANCE_TOP_PX: float = 78.0
const RIGHT_MARGIN_PX: float = 20.0
const DEFAULT_BOTTOM_CLEARANCE_PX: float = 124.0
const SUBTITLE_SAFE_Y_RATIO: float = 0.84
const FADE_IN_SEC: float = 0.20
const FADE_OUT_SEC: float = 0.16
const PULSE_SPEED_RAD: float = 2.6

## Warm smoked-slate, parchment, and candlelit brass palette matching CinemaHUD.
const COLOR_TRAY_BG: Color = Color(0.106, 0.129, 0.161, 0.58)
const COLOR_TRAY_BORDER: Color = Color(0.847, 0.780, 0.682, 0.22)
const COLOR_PILL_IDLE: Color = Color(0.145, 0.173, 0.212, 0.86)
const COLOR_PILL_BORDER: Color = Color(0.847, 0.780, 0.682, 0.30)
const COLOR_PILL_DISABLED: Color = Color(0.130, 0.150, 0.180, 0.48)
const COLOR_PAPER_ACTIVE: Color = Color(0.957, 0.922, 0.871, 0.96)
const COLOR_INK_LIGHT: Color = Color(0.965, 0.941, 0.898, 1.0)
const COLOR_INK_MUTED: Color = Color(0.700, 0.675, 0.635, 0.72)
const COLOR_INK_DARK: Color = Color(0.141, 0.129, 0.118, 1.0)
const COLOR_BRASS_ACCENT: Color = Color(0.898, 0.604, 0.294, 1.0)
const COLOR_AMBER_UNREAD: Color = Color(0.953, 0.690, 0.298, 1.0)
const COLOR_AMBER_RING: Color = Color(0.106, 0.129, 0.161, 0.92)
const COLOR_READY_BG: Color = Color(0.294, 0.231, 0.153, 0.92)
const COLOR_READY_BORDER: Color = Color(0.929, 0.682, 0.349, 0.94)
const COLOR_READY_TEXT: Color = Color(0.992, 0.965, 0.910, 1.0)
const COLOR_RADIO_ON: Color = Color(0.608, 0.788, 0.627, 0.95)

@export var dock_anchor: DockAnchor = DockAnchor.TOP_RIGHT_BELOW_PAUSE
@export var enable_ui_sfx: bool = false
@export var enable_hotkeys: bool = true

var _built: bool = false
var _font: Font = null
var _action_icons: Dictionary[StringName, Texture2D] = {}
var _font_scale: float = 1.0
var _reduced_motion: bool = false
var _tap_replace_drag: bool = false
var _family_boundary_locked: bool = false
var _bottom_clearance_px: float = DEFAULT_BOTTOM_CLEARANCE_PX

## Visibility gating state machine (strictly visible ONLY in FREE_ROAM with zero blockers).
var _free_roam_active: bool = false
var _story_beat_active: bool = false
var _silence_hold_active: bool = false
var _modal_active: bool = false
var _effectively_visible: bool = false

## Action states
var _phone_unread_count: int = 0
var _radio_playing: bool = false
var _advance_ready: bool = false
var _action_labels: Dictionary[StringName, String] = {}
var _action_enabled: Dictionary[StringName, bool] = {}
var _action_visible: Dictionary[StringName, bool] = {}

## UI nodes & cached StyleBoxes
var _dock_panel: PanelContainer = null
var _dock_box: BoxContainer = null
var _buttons: Dictionary[StringName, Button] = {}
var _focus_accents: Dictionary[StringName, ColorRect] = {}
var _phone_unread_dot: Panel = null
var _radio_active_dot: Panel = null
var _continue_ready_dot: Panel = null
var _style_pill_idle: StyleBoxFlat = null
var _style_pill_hover: StyleBoxFlat = null
var _style_pill_focus: StyleBoxFlat = null
var _style_pill_disabled: StyleBoxFlat = null
var _style_continue_ready: StyleBoxFlat = null

var _fade_tween: Tween = null
var _pulse_phase: float = 0.0
var _bound_settings: Node = null


func _ready() -> void:
	ensure_layout()
	add_to_group(&"qa_hud")
	bind_app_settings()
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_resized):
		vp.size_changed.connect(_on_viewport_resized)
	_apply_safe_area.call_deferred()


func _exit_tree() -> void:
	prepare_shutdown()


func _process(delta: float) -> void:
	if not _effectively_visible or _reduced_motion or not _needs_pulse_animation():
		set_process(false)
		return
	_pulse_phase = fmod(_pulse_phase + delta * PULSE_SPEED_RAD, TAU)
	var wave: float = 0.5 + 0.5 * sin(_pulse_phase)
	if _phone_unread_dot != null and _phone_unread_dot.visible:
		_phone_unread_dot.modulate.a = lerpf(0.68, 1.0, wave)
	if _continue_ready_dot != null and _continue_ready_dot.visible:
		_continue_ready_dot.modulate.a = lerpf(0.62, 1.0, wave)
	if _advance_ready and _style_continue_ready != null:
		_style_continue_ready.border_color = Color(
			COLOR_READY_BORDER.r,
			COLOR_READY_BORDER.g,
			COLOR_READY_BORDER.b,
			lerpf(0.68, 0.98, wave)
		)


func ensure_layout() -> void:
	if _built:
		return
	_built = true
	name = "FreeRoamCornerTray"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)
	_init_default_action_state()
	_load_font()
	_load_icons()
	_build_tree()
	_apply_anchor_layout()
	_apply_visual_scale()
	_refresh_all_indicators()
	_hide_immediately()


func _unhandled_input(event: InputEvent) -> void:
	if handle_hotkey_event(event) and is_inside_tree():
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.set_input_as_handled()


## Handles keyboard hotkeys 1-5 exclusively while the pocket tray is visible in FREE_ROAM.
func handle_hotkey_event(event: InputEvent) -> bool:
	if not enable_hotkeys or not _effectively_visible or not visible:
		return false
	if not (event is InputEventKey):
		return false
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return false
	if key_event.ctrl_pressed or key_event.alt_pressed or key_event.meta_pressed:
		return false
	var action_id: StringName = _resolve_hotkey_action(key_event)
	if action_id == &"":
		return false
	return trigger_action(action_id)


func set_hotkeys_enabled(enabled: bool) -> void:
	enable_hotkeys = enabled


func is_hotkeys_enabled() -> bool:
	return enable_hotkeys


func get_hotkey_for_action(action_id: StringName) -> int:
	if ACTION_HOTKEY_NUMBERS.has(action_id):
		return ACTION_HOTKEY_NUMBERS[action_id]
	return 0


func get_action_icon(action_id: StringName) -> Texture2D:
	ensure_layout()
	if _action_icons.has(action_id):
		return _action_icons[action_id]
	return null


func has_all_icons_loaded() -> bool:
	ensure_layout()
	for action_id: StringName in ICON_PATHS.keys():
		if not _action_icons.has(action_id) or _action_icons[action_id] == null:
			return false
	return true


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
		var snap_raw: Variant = target.call(&"snapshot")
		if snap_raw is Dictionary:
			apply_settings(snap_raw as Dictionary)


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
		_tap_replace_drag = bool(snapshot.get("tap_replace_drag", false))
	if snapshot.has("family_boundary_locked") and bool(snapshot.get("family_boundary_locked", false)):
		set_family_boundary_locked(true)


func set_font_scale(scale: float) -> void:
	ensure_layout()
	var clamped: float = clampf(scale, MIN_FONT_SCALE, MAX_FONT_SCALE)
	if is_equal_approx(_font_scale, clamped) and _style_pill_idle != null:
		return
	_font_scale = clamped
	_apply_visual_scale()
	_emit_occlusion_update()


func get_font_scale() -> float:
	return _font_scale


func set_reduced_motion(enabled: bool) -> void:
	ensure_layout()
	_reduced_motion = enabled
	_refresh_all_indicators()
	_sync_process_gate()


func is_reduced_motion() -> bool:
	return _reduced_motion


func set_tap_replace_drag(enabled: bool) -> void:
	_tap_replace_drag = enabled


func is_tap_replace_drag() -> bool:
	return _tap_replace_drag


## Irreversible within a run: once locked, never reverts to false.
func set_family_boundary_locked(locked: bool) -> void:
	if locked:
		_family_boundary_locked = true


func is_family_boundary_locked() -> bool:
	return _family_boundary_locked


func set_dock_anchor(anchor: DockAnchor) -> void:
	ensure_layout()
	if dock_anchor == anchor:
		return
	dock_anchor = anchor
	_rebuild_dock_container()
	_apply_anchor_layout()
	_apply_visual_scale()
	_refresh_all_indicators()
	_emit_occlusion_update()


func set_bottom_clearance_px(clearance_px: float) -> void:
	ensure_layout()
	_bottom_clearance_px = clampf(clearance_px, 96.0, 260.0)
	if dock_anchor == DockAnchor.BOTTOM_RIGHT_CLEAR:
		_apply_anchor_layout()
		_emit_occlusion_update()


## High-level state bridge matching FreeRoamDirector modes.
func set_director_mode(mode_name: String, immediate: bool = false) -> void:
	ensure_layout()
	var normalized: String = mode_name.strip_edges().to_upper()
	match normalized:
		"FREE_ROAM":
			_free_roam_active = true
			_story_beat_active = false
			_silence_hold_active = false
			_modal_active = false
		"STORY_BEAT", "IN_SCENE", "CHOICE", "VOICE_NOTE", "TITLE":
			_free_roam_active = false
			_story_beat_active = true
			_modal_active = false
		"SILENCE_HOLD":
			_silence_hold_active = true
		"PHONE_OPEN", "RADIO_OPEN", "WORKBENCH_3D", "JOURNAL_OPEN", "MAP_OPEN", "EPILOGUE_OPEN", "MODAL_OVERLAY":
			_modal_active = true
		_:
			_free_roam_active = false
	_update_effective_visibility(immediate)


func set_free_roam_active(active: bool, immediate: bool = false) -> void:
	ensure_layout()
	_free_roam_active = active
	if active:
		_story_beat_active = false
	_update_effective_visibility(immediate)


func set_story_beat_active(active: bool, immediate: bool = false) -> void:
	ensure_layout()
	_story_beat_active = active
	_update_effective_visibility(immediate)


func set_silence_hold_active(active: bool, immediate: bool = false) -> void:
	ensure_layout()
	_silence_hold_active = active
	_update_effective_visibility(immediate)


func set_modal_active(active: bool, immediate: bool = false) -> void:
	ensure_layout()
	_modal_active = active
	_update_effective_visibility(immediate)


func show_tray(reduced_motion: bool = false) -> void:
	ensure_layout()
	_free_roam_active = true
	_story_beat_active = false
	_silence_hold_active = false
	_modal_active = false
	_update_effective_visibility(reduced_motion or _reduced_motion)


func hide_tray(reduced_motion: bool = false) -> void:
	ensure_layout()
	_free_roam_active = false
	_update_effective_visibility(reduced_motion or _reduced_motion)


func should_be_visible() -> bool:
	return _free_roam_active and not _story_beat_active and not _silence_hold_active and not _modal_active


func is_tray_visible() -> bool:
	return _effectively_visible and visible


## Updates the subtle warm amber unread indicator on the 手机 pill.
func set_phone_unread_count(count: int) -> void:
	ensure_layout()
	_phone_unread_count = maxi(0, count)
	_refresh_phone_indicator()
	_sync_process_gate()


func set_phone_unread(has_unread: bool) -> void:
	set_phone_unread_count(1 if has_unread else 0)


func get_phone_unread_count() -> int:
	return _phone_unread_count


func has_phone_unread() -> bool:
	return _phone_unread_count > 0


func is_phone_unread_dot_visible() -> bool:
	return _phone_unread_dot != null and _phone_unread_dot.visible


## Boundary-aware helper: ignores non-safe family notifications once family_boundary_locked is true.
func notify_phone_message(is_family_boundary_safe: bool = true) -> void:
	if _family_boundary_locked and not is_family_boundary_safe:
		return
	set_phone_unread_count(_phone_unread_count + 1)


func clear_phone_unread() -> void:
	set_phone_unread_count(0)


func set_radio_playing(playing: bool) -> void:
	ensure_layout()
	_radio_playing = playing
	_refresh_radio_indicator()


func is_radio_playing() -> bool:
	return _radio_playing


## Gently highlights the 继续 pill once the scene's free-roam threshold is reached.
func set_advance_ready(ready: bool) -> void:
	ensure_layout()
	_advance_ready = ready
	_refresh_continue_highlight()
	_sync_process_gate()


func is_advance_ready() -> bool:
	return _advance_ready


func set_action_label(action_id: StringName, label_text: String) -> void:
	ensure_layout()
	if not _buttons.has(action_id):
		return
	var cleaned: String = label_text.replace("\r\n", " ").replace("\n", " ").strip_edges()
	if cleaned.is_empty():
		return
	_action_labels[action_id] = cleaned
	var btn: Button = _buttons[action_id]
	btn.text = cleaned
	_refresh_dock_bounds()
	_emit_occlusion_update()


func set_action_enabled(action_id: StringName, enabled: bool) -> void:
	ensure_layout()
	if not _buttons.has(action_id):
		return
	_action_enabled[action_id] = enabled
	var btn: Button = _buttons[action_id]
	btn.disabled = not enabled
	btn.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
	_wire_focus_neighbors()
	_refresh_focus_accents()


func set_action_visible(action_id: StringName, is_visible: bool) -> void:
	ensure_layout()
	if not _buttons.has(action_id):
		return
	_action_visible[action_id] = is_visible
	var btn: Button = _buttons[action_id]
	btn.visible = is_visible
	_wire_focus_neighbors()
	_refresh_dock_bounds()
	_emit_occlusion_update()


func focus_first_action() -> bool:
	ensure_layout()
	if not _effectively_visible or not visible or not is_inside_tree():
		return false
	for action_id: StringName in ACTION_ORDER:
		if focus_action(action_id):
			return true
	return false


func focus_action(action_id: StringName) -> bool:
	ensure_layout()
	if not _effectively_visible or not visible or not is_inside_tree():
		return false
	if not _buttons.has(action_id):
		return false
	var btn: Button = _buttons[action_id]
	if not btn.visible or btn.disabled or btn.focus_mode == Control.FOCUS_NONE:
		return false
	btn.grab_focus()
	_refresh_focus_accents()
	return btn.has_focus()


func trigger_action(action_id: StringName) -> bool:
	ensure_layout()
	if not _effectively_visible or not visible:
		return false
	if not _buttons.has(action_id):
		return false
	var btn: Button = _buttons[action_id]
	if not btn.visible or btn.disabled:
		return false
	_emit_action(action_id)
	return true


func get_action_button(action_id: StringName) -> Button:
	ensure_layout()
	if _buttons.has(action_id):
		return _buttons[action_id]
	return null


func get_action_buttons() -> Array[Button]:
	ensure_layout()
	var list: Array[Button] = []
	for action_id: StringName in ACTION_ORDER:
		if _buttons.has(action_id):
			list.append(_buttons[action_id])
	return list


func get_action_ids() -> Array[StringName]:
	return ACTION_ORDER.duplicate()


func get_tray_rect() -> Rect2:
	if not _built or not visible or _dock_panel == null or not _dock_panel.visible:
		return Rect2()
	if modulate.a <= 0.01:
		return Rect2()
	return _dock_panel.get_global_rect()


func measure_viewport_area_ratio() -> float:
	var rect: Rect2 = get_tray_rect()
	if not rect.has_area():
		return 0.0
	var vp_size: Vector2 = _get_effective_viewport_size()
	var vp_area: float = maxf(1.0, vp_size.x * vp_size.y)
	return clampf((rect.size.x * rect.size.y) / vp_area, 0.0, 1.0)


func is_within_area_budget() -> bool:
	return measure_viewport_area_ratio() <= MAX_VIEWPORT_AREA_RATIO


func audit_layout() -> Dictionary:
	var vp_size: Vector2 = _get_effective_viewport_size()
	var screen: Rect2 = Rect2(Vector2(-1.0, -1.0), vp_size + Vector2(2.0, 2.0))
	var tray_rect: Rect2 = get_tray_rect()
	var ratio: float = measure_viewport_area_ratio()
	var pause_rect: Rect2 = Rect2(vp_size.x - 68.0, 20.0, 48.0, 48.0)
	var subtitle_top_y: float = vp_size.y * SUBTITLE_SAFE_Y_RATIO
	var clear_of_pause: bool = (not tray_rect.has_area()) or (not tray_rect.intersects(pause_rect))
	var clear_of_subtitles: bool = (not tray_rect.has_area()) or (tray_rect.end.y <= subtitle_top_y)
	var enclosed: bool = (not tray_rect.has_area()) or screen.encloses(tray_rect)
	var vis_count: int = 0
	for action_id: StringName in ACTION_ORDER:
		if _buttons.has(action_id) and _buttons[action_id].visible:
			vis_count += 1
	return {
		"visible": is_tray_visible(),
		"dock_anchor": int(dock_anchor),
		"tray_rect": tray_rect,
		"viewport_size": vp_size,
		"area_ratio": ratio,
		"within_4pct_budget": ratio <= MAX_VIEWPORT_AREA_RATIO,
		"clear_of_pause_icon": clear_of_pause,
		"clear_of_subtitle_band": clear_of_subtitles,
		"enclosed_in_viewport": enclosed,
		"font_scale": _font_scale,
		"reduced_motion": _reduced_motion,
		"family_boundary_locked": _family_boundary_locked,
		"is_processing": is_processing(),
		"visible_button_count": vis_count,
		"phone_unread_count": _phone_unread_count,
		"phone_unread_dot_visible": is_phone_unread_dot_visible(),
		"icons_loaded_count": _action_icons.size(),
		"all_icons_loaded": has_all_icons_loaded(),
		"hotkeys_enabled": enable_hotkeys,
		"radio_playing": _radio_playing,
		"advance_ready": _advance_ready,
	}


func prepare_shutdown() -> void:
	_kill_fade_tween()
	set_process(false)
	unbind_app_settings()
	var vp: Viewport = get_viewport()
	if vp != null and vp.size_changed.is_connected(_on_viewport_resized):
		vp.size_changed.disconnect(_on_viewport_resized)


func _init_default_action_state() -> void:
	for action_id: StringName in ACTION_ORDER:
		_action_labels[action_id] = DEFAULT_LABELS[action_id]
		_action_enabled[action_id] = true
		_action_visible[action_id] = true


func _load_font() -> void:
	if ResourceLoader.exists(FONT_PATH):
		var res: Resource = load(FONT_PATH)
		if res is Font:
			_font = res as Font


func _load_icons() -> void:
	_action_icons.clear()
	for action_id: StringName in ICON_PATHS.keys():
		var path: String = ICON_PATHS[action_id]
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res is Texture2D:
				_action_icons[action_id] = res as Texture2D


func _resolve_hotkey_action(key_event: InputEventKey) -> StringName:
	if HOTKEY_ACTIONS.has(key_event.keycode):
		return HOTKEY_ACTIONS[key_event.keycode]
	if KEYPAD_HOTKEY_ACTIONS.has(key_event.keycode):
		return KEYPAD_HOTKEY_ACTIONS[key_event.keycode]
	if HOTKEY_ACTIONS.has(key_event.physical_keycode):
		return HOTKEY_ACTIONS[key_event.physical_keycode]
	if KEYPAD_HOTKEY_ACTIONS.has(key_event.physical_keycode):
		return KEYPAD_HOTKEY_ACTIONS[key_event.physical_keycode]
	return &""


func _build_tree() -> void:
	_dock_panel = PanelContainer.new()
	_dock_panel.name = "PocketDockPanel"
	_dock_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	_dock_panel.add_theme_stylebox_override("panel", _create_tray_panel_style())
	add_child(_dock_panel)

	_rebuild_dock_container()


func _rebuild_dock_container() -> void:
	if _dock_panel == null:
		return
	var focused_action: StringName = _get_focused_action_id()
	if _dock_box != null:
		_dock_panel.remove_child(_dock_box)
		_dock_box.queue_free()
		_dock_box = null
	_buttons.clear()
	_focus_accents.clear()
	_phone_unread_dot = null
	_radio_active_dot = null
	_continue_ready_dot = null

	var is_vertical: bool = dock_anchor == DockAnchor.TOP_RIGHT_BELOW_PAUSE
	_dock_box = VBoxContainer.new() if is_vertical else HBoxContainer.new()
	_dock_box.name = "PocketDockButtons"
	_dock_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dock_box.add_theme_constant_override("separation", 4 if is_vertical else 5)
	_dock_panel.add_child(_dock_box)

	for action_id: StringName in ACTION_ORDER:
		var btn: Button = _create_action_button(action_id)
		_dock_box.add_child(btn)
		_buttons[action_id] = btn

	_wire_focus_neighbors()
	if focused_action != &"" and _effectively_visible and is_inside_tree():
		focus_action(focused_action)


func _create_action_button(action_id: StringName) -> Button:
	var btn: Button = Button.new()
	btn.name = "TrayButton_%s" % String(action_id)
	btn.text = _action_labels.get(action_id, DEFAULT_LABELS[action_id])
	btn.focus_mode = Control.FOCUS_ALL if _action_enabled.get(action_id, true) else Control.FOCUS_NONE
	btn.disabled = not _action_enabled.get(action_id, true)
	btn.visible = _action_visible.get(action_id, true)
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if dock_anchor == DockAnchor.TOP_RIGHT_BELOW_PAUSE else Control.SIZE_SHRINK_CENTER
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT if _action_icons.has(action_id) else HORIZONTAL_ALIGNMENT_CENTER
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.expand_icon = false
	if _action_icons.has(action_id):
		btn.icon = _action_icons[action_id]
	if ACTION_HOTKEY_NUMBERS.has(action_id):
		btn.tooltip_text = "%s [%d]" % [btn.text, ACTION_HOTKEY_NUMBERS[action_id]]
	btn.add_to_group(&"qa_hud")

	var accent: ColorRect = ColorRect.new()
	accent.name = "FocusAccent"
	accent.anchor_left = 0.0
	accent.anchor_top = 0.5
	accent.anchor_right = 0.0
	accent.anchor_bottom = 0.5
	accent.offset_left = 6.0
	accent.offset_top = -3.0
	accent.offset_right = 10.0
	accent.offset_bottom = 3.0
	accent.color = COLOR_BRASS_ACCENT
	accent.visible = false
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(accent)
	_focus_accents[action_id] = accent

	if action_id == ACTION_PHONE:
		_phone_unread_dot = _create_badge_dot("UnreadDot", COLOR_AMBER_UNREAD, 8.0)
		btn.add_child(_phone_unread_dot)
	elif action_id == ACTION_RADIO:
		_radio_active_dot = _create_badge_dot("RadioPlayingDot", COLOR_RADIO_ON, 6.0)
		btn.add_child(_radio_active_dot)
	elif action_id == ACTION_CONTINUE:
		_continue_ready_dot = _create_badge_dot("ContinueReadyDot", COLOR_AMBER_UNREAD, 7.0)
		btn.add_child(_continue_ready_dot)

	btn.pressed.connect(_on_action_button_pressed.bind(action_id))
	btn.focus_entered.connect(_refresh_focus_accents)
	btn.focus_exited.connect(_refresh_focus_accents)
	btn.mouse_entered.connect(_refresh_focus_accents)
	btn.mouse_exited.connect(_refresh_focus_accents)
	return btn


func _create_badge_dot(dot_name: String, fill_color: Color, diameter_px: float) -> Panel:
	var dot: Panel = Panel.new()
	dot.name = dot_name
	dot.anchor_left = 1.0
	dot.anchor_top = 0.0
	dot.anchor_right = 1.0
	dot.anchor_bottom = 0.0
	dot.offset_left = -(diameter_px + 4.0)
	dot.offset_right = -4.0
	dot.offset_top = 4.0
	dot.offset_bottom = 4.0 + diameter_px
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.visible = false

	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = fill_color
	sb.border_color = COLOR_AMBER_RING
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(ceili(diameter_px * 0.5))
	dot.add_theme_stylebox_override("panel", sb)
	return dot


func _create_tray_panel_style() -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = COLOR_TRAY_BG
	sb.border_color = COLOR_TRAY_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 5.0
	sb.content_margin_right = 5.0
	sb.content_margin_top = 5.0
	sb.content_margin_bottom = 5.0
	sb.shadow_color = Color(0.04, 0.06, 0.09, 0.22)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0.0, 2.0)
	return sb


func _create_pill_style(
	bg_color: Color,
	border_color: Color,
	border_width: int,
	pad_h: float,
	pad_v: float
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(11)
	sb.content_margin_left = pad_h + 2.0
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


func _apply_visual_scale() -> void:
	if not _built:
		return
	var font_size: int = roundi(float(BASE_FONT_SIZE) * _font_scale)
	var icon_px: int = roundi(BASE_ICON_PX * _font_scale)
	var pad_h: float = roundf(8.0 + (_font_scale - 1.0) * 5.0)
	var pad_v: float = roundf(3.0 + (_font_scale - 1.0) * 2.5)
	var min_w: float = roundf(64.0 + (_font_scale - 1.0) * 40.0)
	var min_h: float = roundf(25.0 + (_font_scale - 1.0) * 18.0)

	_style_pill_idle = _create_pill_style(COLOR_PILL_IDLE, COLOR_PILL_BORDER, 1, pad_h, pad_v)
	_style_pill_hover = _create_pill_style(
		COLOR_PAPER_ACTIVE,
		Color(COLOR_BRASS_ACCENT.r, COLOR_BRASS_ACCENT.g, COLOR_BRASS_ACCENT.b, 0.78),
		2,
		pad_h,
		pad_v
	)
	_style_pill_focus = _create_pill_style(COLOR_PAPER_ACTIVE, COLOR_BRASS_ACCENT, 2, pad_h, pad_v)
	_style_pill_disabled = _create_pill_style(COLOR_PILL_DISABLED, Color(COLOR_PILL_BORDER.r, COLOR_PILL_BORDER.g, COLOR_PILL_BORDER.b, 0.16), 1, pad_h, pad_v)
	_style_continue_ready = _create_pill_style(COLOR_READY_BG, COLOR_READY_BORDER, 2, pad_h, pad_v)

	for action_id: StringName in ACTION_ORDER:
		if not _buttons.has(action_id):
			continue
		var btn: Button = _buttons[action_id]
		btn.custom_minimum_size = Vector2(min_w, min_h)
		btn.add_theme_font_size_override("font_size", font_size)
		btn.add_theme_constant_override("icon_max_width", icon_px)
		btn.add_theme_constant_override("h_separation", 5)
		btn.add_theme_color_override("icon_normal_color", Color.WHITE)
		btn.add_theme_color_override("icon_hover_color", Color.WHITE)
		btn.add_theme_color_override("icon_focus_color", Color.WHITE)
		btn.add_theme_color_override("icon_pressed_color", Color.WHITE)
		btn.add_theme_color_override("icon_disabled_color", Color(1.0, 1.0, 1.0, 0.45))
		if _font != null:
			btn.add_theme_font_override("font", _font)
		btn.add_theme_stylebox_override("hover", _style_pill_hover)
		btn.add_theme_stylebox_override("pressed", _style_pill_focus)
		btn.add_theme_stylebox_override("focus", _style_pill_focus)
		btn.add_theme_stylebox_override("disabled", _style_pill_disabled)
		btn.add_theme_color_override("font_hover_color", COLOR_INK_DARK)
		btn.add_theme_color_override("font_focus_color", COLOR_INK_DARK)
		btn.add_theme_color_override("font_pressed_color", COLOR_INK_DARK)
		btn.add_theme_color_override("font_disabled_color", COLOR_INK_MUTED)
		if action_id != ACTION_CONTINUE:
			btn.add_theme_stylebox_override("normal", _style_pill_idle)
			btn.add_theme_color_override("font_color", COLOR_INK_LIGHT)

	_refresh_continue_highlight()
	_refresh_dock_bounds()


func _apply_anchor_layout() -> void:
	if not _built or _dock_panel == null:
		return
	var vp_size: Vector2 = _get_effective_viewport_size()
	var right_margin: float = RIGHT_MARGIN_PX
	var top_clearance: float = PAUSE_ICON_CLEARANCE_TOP_PX
	var min_subtitle_clearance: float = ceilf(vp_size.y * (1.0 - SUBTITLE_SAFE_Y_RATIO)) + 8.0
	var bottom_clearance: float = maxf(_bottom_clearance_px, min_subtitle_clearance)

	if is_inside_tree() and OS.has_feature("mobile"):
		var win: Rect2 = Rect2(DisplayServer.window_get_position(), DisplayServer.window_get_size())
		var safe: Rect2 = Rect2(DisplayServer.get_display_safe_area())
		var inner: Rect2 = safe.intersection(win)
		if win.has_area() and inner.has_area() and vp_size.x > 0.0 and vp_size.y > 0.0:
			var units: Vector2 = vp_size / win.size
			right_margin += (win.end.x - inner.end.x) * units.x
			top_clearance += (inner.position.y - win.position.y) * units.y
			bottom_clearance += (win.end.y - inner.end.y) * units.y

	if dock_anchor == DockAnchor.TOP_RIGHT_BELOW_PAUSE:
		_dock_panel.anchor_left = 1.0
		_dock_panel.anchor_right = 1.0
		_dock_panel.anchor_top = 0.0
		_dock_panel.anchor_bottom = 0.0
		_dock_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_dock_panel.grow_vertical = Control.GROW_DIRECTION_END
		_dock_panel.offset_right = -right_margin
		_dock_panel.offset_left = -right_margin
		_dock_panel.offset_top = top_clearance
		_dock_panel.offset_bottom = top_clearance
	else:
		_dock_panel.anchor_left = 1.0
		_dock_panel.anchor_right = 1.0
		_dock_panel.anchor_top = 1.0
		_dock_panel.anchor_bottom = 1.0
		_dock_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_dock_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_dock_panel.offset_right = -right_margin
		_dock_panel.offset_left = -right_margin
		_dock_panel.offset_bottom = -bottom_clearance
		_dock_panel.offset_top = -bottom_clearance

	_refresh_dock_bounds()


func _refresh_dock_bounds() -> void:
	if _dock_panel == null:
		return
	_dock_panel.reset_size()


func _update_effective_visibility(immediate: bool) -> void:
	var want_visible: bool = should_be_visible()
	var use_instant: bool = immediate or _reduced_motion or not is_inside_tree()

	if want_visible == _effectively_visible and visible == want_visible and (not want_visible or is_equal_approx(modulate.a, 1.0)):
		_sync_process_gate()
		return

	_effectively_visible = want_visible
	_kill_fade_tween()

	if want_visible:
		visible = true
		mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
		focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
		_refresh_dock_bounds()
		if use_instant:
			modulate.a = 1.0
		else:
			modulate.a = 0.0
			_fade_tween = create_tween()
			_fade_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
			_fade_tween.tween_property(self, "modulate:a", 1.0, FADE_IN_SEC)
		_sync_process_gate()
		tray_visibility_changed.emit(true)
		_emit_occlusion_update()
		return

	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	set_process(false)
	if not visible or use_instant:
		_hide_immediately()
		tray_visibility_changed.emit(false)
		_emit_occlusion_update()
		return

	_fade_tween = create_tween()
	_fade_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	_fade_tween.tween_property(self, "modulate:a", 0.0, FADE_OUT_SEC)
	_fade_tween.tween_callback(_finish_hide_transition)


func _finish_hide_transition() -> void:
	_fade_tween = null
	_hide_immediately()
	tray_visibility_changed.emit(false)
	_emit_occlusion_update()


func _hide_immediately() -> void:
	if not _built:
		return
	_effectively_visible = false
	visible = false
	modulate.a = 0.0
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	set_process(false)


func _refresh_all_indicators() -> void:
	_refresh_phone_indicator()
	_refresh_radio_indicator()
	_refresh_continue_highlight()
	_refresh_focus_accents()


func _refresh_phone_indicator() -> void:
	if _phone_unread_dot == null:
		return
	var show_dot: bool = _phone_unread_count > 0
	_phone_unread_dot.visible = show_dot
	_phone_unread_dot.modulate.a = 1.0


func _refresh_radio_indicator() -> void:
	if _radio_active_dot == null:
		return
	_radio_active_dot.visible = _radio_playing
	_radio_active_dot.modulate.a = 1.0


func _refresh_continue_highlight() -> void:
	if not _buttons.has(ACTION_CONTINUE):
		return
	var btn: Button = _buttons[ACTION_CONTINUE]
	if _advance_ready:
		if _style_continue_ready != null:
			_style_continue_ready.border_color = COLOR_READY_BORDER
			btn.add_theme_stylebox_override("normal", _style_continue_ready)
		btn.add_theme_color_override("font_color", COLOR_READY_TEXT)
		if _continue_ready_dot != null:
			_continue_ready_dot.visible = true
			_continue_ready_dot.modulate.a = 1.0
	else:
		if _style_pill_idle != null:
			btn.add_theme_stylebox_override("normal", _style_pill_idle)
		btn.add_theme_color_override("font_color", COLOR_INK_LIGHT)
		if _continue_ready_dot != null:
			_continue_ready_dot.visible = false
			_continue_ready_dot.modulate.a = 1.0


func _refresh_focus_accents() -> void:
	for action_id: StringName in ACTION_ORDER:
		if not _buttons.has(action_id) or not _focus_accents.has(action_id):
			continue
		var btn: Button = _buttons[action_id]
		var accent: ColorRect = _focus_accents[action_id]
		accent.visible = btn.visible and (not btn.disabled) and (btn.has_focus() or btn.is_hovered())


func _wire_focus_neighbors() -> void:
	var focusable: Array[Button] = []
	for action_id: StringName in ACTION_ORDER:
		if not _buttons.has(action_id):
			continue
		var btn: Button = _buttons[action_id]
		if btn.visible and not btn.disabled and btn.focus_mode != Control.FOCUS_NONE:
			focusable.append(btn)

	var count: int = focusable.size()
	for i: int in range(count):
		var btn: Button = focusable[i]
		var prev_path: NodePath = focusable[(i - 1 + count) % count].get_path()
		var next_path: NodePath = focusable[(i + 1) % count].get_path()
		btn.focus_neighbor_top = prev_path
		btn.focus_neighbor_bottom = next_path
		btn.focus_neighbor_left = prev_path
		btn.focus_neighbor_right = next_path


func _get_focused_action_id() -> StringName:
	for action_id: StringName in ACTION_ORDER:
		if _buttons.has(action_id) and _buttons[action_id].has_focus():
			return action_id
	return &""


func _needs_pulse_animation() -> bool:
	return _phone_unread_count > 0 or _advance_ready


func _sync_process_gate() -> void:
	var want_process: bool = _effectively_visible and (not _reduced_motion) and _needs_pulse_animation()
	set_process(want_process)
	if not want_process:
		_pulse_phase = 0.0
		if _phone_unread_dot != null:
			_phone_unread_dot.modulate.a = 1.0
		if _continue_ready_dot != null:
			_continue_ready_dot.modulate.a = 1.0
		if _advance_ready and _style_continue_ready != null:
			_style_continue_ready.border_color = COLOR_READY_BORDER


func _emit_action(action_id: StringName) -> void:
	_play_optional_ui_click()
	action_requested.emit(action_id)
	match action_id:
		ACTION_PHONE:
			phone_requested.emit()
		ACTION_RADIO:
			radio_requested.emit()
		ACTION_WORKBENCH_3D:
			workbench_3d_requested.emit()
		ACTION_JOURNAL:
			journal_requested.emit()
		ACTION_MAP:
			map_requested.emit()
		ACTION_CONTINUE:
			continue_requested.emit()


func _can_emit_hardware_audio() -> bool:
	return AudioServer.get_driver_name() != "Dummy" or not Engine.get_write_movie_path().is_empty()


func _play_optional_ui_click() -> void:
	if not enable_ui_sfx or not _can_emit_hardware_audio() or not is_inside_tree():
		return
	var audio_stage: Node = get_node_or_null("/root/AudioStage")
	if audio_stage != null and audio_stage.has_method(&"play_sfx"):
		audio_stage.call(&"play_sfx", "ui_click")


func _get_effective_viewport_size() -> Vector2:
	if is_inside_tree():
		var rect_size: Vector2 = get_viewport_rect().size
		if rect_size.x > 0.0 and rect_size.y > 0.0:
			return rect_size
	return Vector2(1280.0, 720.0)


func _emit_occlusion_update() -> void:
	var ratio: float = measure_viewport_area_ratio()
	occlusion_updated.emit(ratio, ratio <= MAX_VIEWPORT_AREA_RATIO)


func _kill_fade_tween() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null


func _on_action_button_pressed(action_id: StringName) -> void:
	if not _effectively_visible or not visible:
		return
	_emit_action(action_id)


func _on_app_settings_updated(snapshot: Dictionary) -> void:
	apply_settings(snapshot)


func _on_viewport_resized() -> void:
	_apply_safe_area()
	_emit_occlusion_update()


func _apply_safe_area() -> void:
	if not _built:
		return
	_apply_anchor_layout()
