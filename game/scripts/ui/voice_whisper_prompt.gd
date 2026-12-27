class_name VoiceWhisperPrompt
extends Control

## Ultra-minimal, non-intrusive visual breathing ring for VOICE_OR_HOLD moments (Act III & Act IV).
## - Mic enabled & available: delicate warm amber ripple reacting smoothly to MicPresenceSensor
##   breath/voice energy while holding, plus a quiet 4-char silent fallback pill beside it.
## - Mic off or unavailable (incl. force_mic_unavailable=true): renders ONLY the calm
##   hold-to-respond warm ripple with 100% identical completion signal (`presence_confirmed`).
## - ZERO robotic prompts, ZERO "say again" error popups, ZERO clutter.

signal presence_confirmed(source: StringName)
signal hold_state_changed(held: bool)
signal progress_changed(progress: float)

const FONT_PATH: String = "res://assets/fonts/lxgw_wenkai.ttf"
const DEFAULT_FALLBACK_HOLD_LABEL: String = "长按回应"
const DEFAULT_FALLBACK_TAP_LABEL: String = "轻按留在这里"
const MAX_FALLBACK_CHARS: int = 8

const BASE_FONT_SIZE: int = 22
const RING_CANVAS_SIZE: Vector2 = Vector2(92.0, 92.0)
const PROMPT_BAND_HEIGHT: float = 112.0
const DEFAULT_BOTTOM_CLEARANCE: float = 112.0
const CHOICE_GAP: float = 12.0
const FADE_IN_SEC: float = 0.22
const FADE_OUT_SEC: float = 0.18
const BLOOM_SETTLE_SEC: float = 0.28
const ENERGY_FLOOR_DB: float = -58.0
const ENERGY_CEIL_DB: float = -14.0
const ENERGY_SMOOTH_SPEED: float = 11.0
const PROGRESS_SMOOTH_SPEED: float = 14.0

const COLOR_GLASS_IDLE: Color = Color(0.125, 0.153, 0.192, 0.78)
const COLOR_GLASS_BORDER: Color = Color(0.847, 0.780, 0.682, 0.30)
const COLOR_PAPER_ACTIVE: Color = Color(0.961, 0.925, 0.878, 0.94)
const COLOR_INK_LIGHT: Color = Color(0.973, 0.953, 0.910, 1.0)
const COLOR_INK_DARK: Color = Color(0.141, 0.129, 0.118, 1.0)
const COLOR_AMBER_ACCENT: Color = Color(0.898, 0.604, 0.294, 1.0)

## QA & zero-mic parity hook: immediately hides the side pill and renders ONLY the calm warm ripple.
@export var force_mic_unavailable: bool = false:
	set(value):
		if _force_mic_unavailable == value:
			return
		_force_mic_unavailable = value
		if _bound_sensor != null and is_instance_valid(_bound_sensor):
			_bound_sensor.set_force_mic_unavailable(value)
		_sync_visual_mode()
	get:
		return _force_mic_unavailable

@export var story_choices: ChoicePills

@export var hold_duration_sec: float = MicPresenceSensor.DEFAULT_HOLD_FALLBACK_SEC:
	set(value):
		_hold_duration_sec = maxf(0.1, value)
	get:
		return _hold_duration_sec

@export var mic_threshold_db: float = MicPresenceSensor.DEFAULT_THRESHOLD_DB:
	set(value):
		_mic_threshold_db = clampf(value, -65.0, -6.0)
	get:
		return _mic_threshold_db

var _force_mic_unavailable: bool = false
var _hold_duration_sec: float = MicPresenceSensor.DEFAULT_HOLD_FALLBACK_SEC
var _mic_threshold_db: float = MicPresenceSensor.DEFAULT_THRESHOLD_DB

var _built: bool = false
var _font: Font = null
var _font_scale: float = 1.0
var _reduced_motion: bool = false
var _tap_replace_drag: bool = false
var _mic_enabled: bool = false
var _mic_hardware_available: bool = false
var _custom_fallback_label: String = ""

var _bound_sensor: MicPresenceSensor = null
var _pointer_hold_active: bool = false
var _key_hold_active: bool = false
var _hold_active: bool = false
var _confirmed: bool = false

var _raw_level_db: float = MicPresenceSensor.MIN_LEVEL_DB
var _target_energy: float = 0.0
var _smoothed_energy: float = 0.0
var _progress: float = 0.0
var _display_progress: float = 0.0
var _breath_phase: float = 0.0
var _confirm_bloom: float = 0.0

var _fade_tween: Tween = null
var _bloom_tween: Tween = null

var _anchor_margin: MarginContainer = null
var _content_row: HBoxContainer = null
var _ring_button: Button = null
var _ring_canvas: _BreathRingCanvas = null
var _fallback_pill: Button = null


func _ready() -> void:
	ensure_layout()
	add_to_group(&"qa_voice_whisper")
	var viewport: Viewport = get_viewport()
	if viewport != null and not viewport.size_changed.is_connected(_on_viewport_resized):
		viewport.size_changed.connect(_on_viewport_resized)
	_apply_safe_area.call_deferred()


func _exit_tree() -> void:
	prepare_shutdown()


func _process(delta: float) -> void:
	if not _built or not visible:
		return

	if not _reduced_motion:
		_breath_phase += delta

	var sensor_processing: bool = _bound_sensor != null and is_instance_valid(_bound_sensor) and _bound_sensor.is_processing()
	if not sensor_processing and not _confirmed:
		if _hold_active:
			step_hold(delta, true)
		elif _progress > 0.0:
			step_hold(delta, false)

	var energy_rate: float = clampf(delta * ENERGY_SMOOTH_SPEED, 0.0, 1.0)
	if _reduced_motion:
		_smoothed_energy = _target_energy
	else:
		_smoothed_energy = lerpf(_smoothed_energy, _target_energy, energy_rate)

	var progress_rate: float = clampf(delta * PROGRESS_SMOOTH_SPEED, 0.0, 1.0)
	if _reduced_motion:
		_display_progress = _progress
	else:
		_display_progress = lerpf(_display_progress, _progress, progress_rate)

	_ring_canvas.set_state(
		_breath_phase,
		_smoothed_energy,
		_display_progress,
		_hold_active,
		_is_mic_visual_active(),
		_ring_button.has_focus(),
		_confirm_bloom,
		_reduced_motion
	)


func ensure_layout() -> void:
	if _built:
		return
	_built = true
	name = "VoiceWhisperPrompt"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_font()
	_build_tree()
	_update_typography()
	_sync_visual_mode()
	_hide_immediately()


func bind_sensor(sensor: MicPresenceSensor) -> void:
	ensure_layout()
	unbind_sensor()
	if sensor == null:
		return
	_bound_sensor = sensor
	if _force_mic_unavailable and not sensor.force_mic_unavailable:
		sensor.set_force_mic_unavailable(true)

	if not sensor.presence_updated.is_connected(_on_sensor_presence_updated):
		sensor.presence_updated.connect(_on_sensor_presence_updated)
	if not sensor.progress_changed.is_connected(_on_sensor_progress_changed):
		sensor.progress_changed.connect(_on_sensor_progress_changed)
	if not sensor.presence_completed.is_connected(_on_sensor_presence_completed):
		sensor.presence_completed.connect(_on_sensor_presence_completed)
	if not sensor.availability_changed.is_connected(_on_sensor_availability_changed):
		sensor.availability_changed.connect(_on_sensor_availability_changed)

	_raw_level_db = sensor.get_level_db()
	_target_energy = _normalize_db(_raw_level_db)
	_progress = clampf(sensor.get_progress(), 0.0, 1.0)
	_display_progress = _progress
	_sync_visual_mode()


func unbind_sensor() -> void:
	if _bound_sensor != null and is_instance_valid(_bound_sensor):
		if _bound_sensor.presence_updated.is_connected(_on_sensor_presence_updated):
			_bound_sensor.presence_updated.disconnect(_on_sensor_presence_updated)
		if _bound_sensor.progress_changed.is_connected(_on_sensor_progress_changed):
			_bound_sensor.progress_changed.disconnect(_on_sensor_progress_changed)
		if _bound_sensor.presence_completed.is_connected(_on_sensor_presence_completed):
			_bound_sensor.presence_completed.disconnect(_on_sensor_presence_completed)
		if _bound_sensor.availability_changed.is_connected(_on_sensor_availability_changed):
			_bound_sensor.availability_changed.disconnect(_on_sensor_availability_changed)
	_bound_sensor = null
	if _built:
		_sync_visual_mode()


func present(reduced_motion: bool = false, fallback_label: String = "") -> void:
	ensure_layout()
	_reduced_motion = reduced_motion
	_custom_fallback_label = _sanitize_fallback_label(fallback_label)
	_kill_tweens()
	_confirmed = false
	_confirm_bloom = 0.0
	_pointer_hold_active = false
	_key_hold_active = false
	_set_hold_active(false)

	if _bound_sensor != null and is_instance_valid(_bound_sensor):
		_raw_level_db = _bound_sensor.get_level_db()
		_target_energy = _normalize_db(_raw_level_db)
		_progress = 0.0 if _bound_sensor.is_completed() else clampf(_bound_sensor.get_progress(), 0.0, 1.0)
	else:
		_raw_level_db = MicPresenceSensor.MIN_LEVEL_DB
		_target_energy = 0.0
		_progress = 0.0

	_smoothed_energy = _target_energy
	_display_progress = _progress
	_sync_visual_mode()

	visible = true
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	set_process(true)

	if _reduced_motion or not is_inside_tree():
		modulate.a = 1.0
	else:
		modulate.a = 0.0
		_fade_tween = create_tween()
		_fade_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		_fade_tween.tween_property(self, "modulate:a", 1.0, FADE_IN_SEC)

	_place_above_choices()
	_place_above_choices.call_deferred()
	if story_choices == null or story_choices.get_active_pill_count() == 0:
		focus_prompt()


func dismiss(reduced_motion: bool = false) -> void:
	ensure_layout()
	_reduced_motion = reduced_motion
	_pointer_hold_active = false
	_key_hold_active = false
	_set_hold_active(false)
	_kill_tweens()
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED

	if not visible:
		_hide_immediately()
		return

	if _reduced_motion or not is_inside_tree():
		_hide_immediately()
		return

	_fade_tween = create_tween()
	_fade_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	_fade_tween.tween_property(self, "modulate:a", 0.0, FADE_OUT_SEC)
	_fade_tween.tween_callback(_hide_immediately)


func set_mic_state(enabled: bool, available: bool, forced_unavailable: bool = false) -> void:
	ensure_layout()
	_mic_enabled = enabled
	_mic_hardware_available = available
	_force_mic_unavailable = forced_unavailable
	if _bound_sensor != null and is_instance_valid(_bound_sensor):
		_bound_sensor.set_opt_in_enabled(enabled)
		_bound_sensor.set_force_mic_unavailable(forced_unavailable)
	_sync_visual_mode()


func set_force_mic_unavailable(forced: bool) -> void:
	force_mic_unavailable = forced


func set_font_scale(scale: float) -> void:
	_font_scale = clampf(scale, 1.0, 1.35)
	if _built:
		_update_typography()
		if visible:
			_place_above_choices.call_deferred()


func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled
	if _built:
		_push_ring_draw()


func set_tap_replace_drag(enabled: bool) -> void:
	_tap_replace_drag = enabled
	if _built:
		_update_fallback_pill_label()


func apply_settings(snapshot: Dictionary) -> void:
	ensure_layout()
	if snapshot.has("font_scale"):
		set_font_scale(float(snapshot.get("font_scale", 1.0)))
	if snapshot.has("reduced_motion"):
		set_reduced_motion(bool(snapshot.get("reduced_motion", false)))
	if snapshot.has("tap_replace_drag"):
		set_tap_replace_drag(bool(snapshot.get("tap_replace_drag", false)))
	if snapshot.has("mic_enabled"):
		_mic_enabled = bool(snapshot.get("mic_enabled", false))
	if snapshot.has("mic_forced_unavailable"):
		_force_mic_unavailable = bool(snapshot.get("mic_forced_unavailable", false))
		if _bound_sensor != null and is_instance_valid(_bound_sensor):
			_bound_sensor.set_force_mic_unavailable(_force_mic_unavailable)
	_sync_visual_mode()


func submit_mic_energy(level_db: float, progress_override: float = -1.0) -> void:
	ensure_layout()
	_raw_level_db = clampf(level_db, MicPresenceSensor.MIN_LEVEL_DB, 0.0)
	_target_energy = _normalize_db(_raw_level_db)
	if progress_override >= 0.0:
		_set_progress(progress_override)
		if _progress >= 1.0 and not _confirmed:
			_confirm_presence(MicPresenceSensor.SOURCE_MIC)
	_push_ring_draw()


## Deterministic hold step (shared parity path for live interaction & headless tests).
func step_hold(delta_sec: float, held: bool) -> void:
	ensure_layout()
	if delta_sec <= 0.0 or _confirmed:
		return
	if _bound_sensor != null and is_instance_valid(_bound_sensor):
		_bound_sensor.submit_hold_fallback(delta_sec, held)
		return
	if held:
		var gain: float = delta_sec / _hold_duration_sec
		_set_progress(_progress + gain)
		_target_energy = maxf(_target_energy, 0.42 + 0.38 * _progress)
		if _progress >= 1.0:
			_confirm_presence(MicPresenceSensor.SOURCE_HOLD)
	else:
		var decay: float = delta_sec * MicPresenceSensor.DECAY_RATE_PER_SEC
		_set_progress(_progress - decay)
		if not _is_mic_visual_active():
			_target_energy = 0.0
	_push_ring_draw()


func focus_prompt() -> void:
	if not _built or not visible or not is_inside_tree():
		return
	_ring_button.grab_focus()
	_push_ring_draw()


func is_mic_mode_active() -> bool:
	return _is_mic_visual_active()


func is_fallback_pill_visible() -> bool:
	return _built and _fallback_pill != null and _fallback_pill.visible


func get_fallback_pill_text() -> String:
	if not _built or _fallback_pill == null:
		return ""
	return _fallback_pill.text


func get_progress() -> float:
	return _progress


func get_smoothed_energy() -> float:
	return _smoothed_energy


func is_hold_active() -> bool:
	return _hold_active


func is_confirmed() -> bool:
	return _confirmed


func get_ring_button() -> Button:
	return _ring_button


func get_fallback_pill_button() -> Button:
	return _fallback_pill


func prepare_shutdown() -> void:
	_kill_tweens()
	_pointer_hold_active = false
	_key_hold_active = false
	_set_hold_active(false)
	unbind_sensor()


func _unhandled_input(event: InputEvent) -> void:
	if not _built or not visible or _confirmed:
		return
	var prompt_focused: bool = _ring_button.has_focus() or (_fallback_pill.visible and _fallback_pill.has_focus())
	if not prompt_focused:
		return
	if event.is_action_pressed(&"ui_accept", false):
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.set_input_as_handled()
		if _tap_replace_drag:
			_trigger_tap_fallback()
			return
		_key_hold_active = true
		_set_hold_active(true)
	elif event.is_action_released(&"ui_accept"):
		if _key_hold_active:
			var vp_rel: Viewport = get_viewport()
			if vp_rel != null:
				vp_rel.set_input_as_handled()
			_key_hold_active = false
			_set_hold_active(_pointer_hold_active)


func _load_font() -> void:
	if ResourceLoader.exists(FONT_PATH):
		var res: Resource = load(FONT_PATH)
		if res is Font:
			_font = res as Font


func _build_tree() -> void:
	_anchor_margin = MarginContainer.new()
	_anchor_margin.name = "WhisperAnchorMargin"
	_anchor_margin.anchor_left = 0.0
	_anchor_margin.anchor_top = 1.0
	_anchor_margin.anchor_right = 1.0
	_anchor_margin.anchor_bottom = 1.0
	_anchor_margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_anchor_margin.offset_left = 0.0
	_anchor_margin.offset_top = -(DEFAULT_BOTTOM_CLEARANCE + PROMPT_BAND_HEIGHT)
	_anchor_margin.offset_right = 0.0
	_anchor_margin.offset_bottom = -DEFAULT_BOTTOM_CLEARANCE
	_anchor_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor_margin.add_theme_constant_override("margin_left", 40)
	_anchor_margin.add_theme_constant_override("margin_right", 40)
	_anchor_margin.add_theme_constant_override("margin_top", 4)
	_anchor_margin.add_theme_constant_override("margin_bottom", 4)
	add_child(_anchor_margin)

	_content_row = HBoxContainer.new()
	_content_row.name = "WhisperContentRow"
	_content_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_content_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_content_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content_row.add_theme_constant_override("separation", 16)
	_anchor_margin.add_child(_content_row)

	_ring_button = Button.new()
	_ring_button.name = "BreathRingButton"
	_ring_button.text = ""
	_ring_button.flat = true
	_ring_button.focus_mode = Control.FOCUS_ALL
	_ring_button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	_ring_button.custom_minimum_size = RING_CANVAS_SIZE
	_ring_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ring_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty_style: StyleBoxEmpty = StyleBoxEmpty.new()
	_ring_button.add_theme_stylebox_override("normal", empty_style)
	_ring_button.add_theme_stylebox_override("hover", empty_style)
	_ring_button.add_theme_stylebox_override("pressed", empty_style)
	_ring_button.add_theme_stylebox_override("focus", empty_style)
	_ring_button.add_theme_stylebox_override("disabled", empty_style)
	_ring_button.button_down.connect(_on_interactive_down)
	_ring_button.button_up.connect(_on_interactive_up)
	_ring_button.focus_entered.connect(_push_ring_draw)
	_ring_button.focus_exited.connect(_on_focus_exited)
	_content_row.add_child(_ring_button)

	_ring_canvas = _BreathRingCanvas.new()
	_ring_canvas.name = "BreathRingCanvas"
	_ring_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ring_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring_button.add_child(_ring_canvas)

	_fallback_pill = Button.new()
	_fallback_pill.name = "SilentFallbackPill"
	_fallback_pill.text = DEFAULT_FALLBACK_HOLD_LABEL
	_fallback_pill.focus_mode = Control.FOCUS_ALL
	_fallback_pill.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	_fallback_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_fallback_pill.custom_minimum_size = Vector2(118.0, 48.0)
	_fallback_pill.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_pill_styles()
	_fallback_pill.button_down.connect(_on_interactive_down)
	_fallback_pill.button_up.connect(_on_interactive_up)
	_fallback_pill.focus_exited.connect(_on_focus_exited)
	_content_row.add_child(_fallback_pill)


func _apply_pill_styles() -> void:
	var idle: StyleBoxFlat = _create_pill_style(false, false)
	var hover: StyleBoxFlat = _create_pill_style(true, false)
	var focused: StyleBoxFlat = _create_pill_style(true, true)
	_fallback_pill.add_theme_stylebox_override("normal", idle)
	_fallback_pill.add_theme_stylebox_override("hover", hover)
	_fallback_pill.add_theme_stylebox_override("pressed", focused)
	_fallback_pill.add_theme_stylebox_override("focus", focused)
	_fallback_pill.add_theme_stylebox_override("disabled", idle)
	_fallback_pill.add_theme_color_override("font_color", COLOR_INK_LIGHT)
	_fallback_pill.add_theme_color_override("font_hover_color", COLOR_INK_DARK)
	_fallback_pill.add_theme_color_override("font_focus_color", COLOR_INK_DARK)
	_fallback_pill.add_theme_color_override("font_pressed_color", COLOR_INK_DARK)
	_fallback_pill.add_theme_color_override("font_disabled_color", COLOR_INK_LIGHT)


func _create_pill_style(active: bool, focused: bool) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = COLOR_PAPER_ACTIVE if active else COLOR_GLASS_IDLE
	style.border_color = COLOR_AMBER_ACCENT if focused else COLOR_GLASS_BORDER
	var border_w: int = 2 if focused else 1
	style.border_width_left = border_w
	style.border_width_top = border_w
	style.border_width_right = border_w
	style.border_width_bottom = border_w
	style.corner_radius_top_left = 24
	style.corner_radius_top_right = 24
	style.corner_radius_bottom_right = 24
	style.corner_radius_bottom_left = 24
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.22)
	style.shadow_size = 5
	style.shadow_offset = Vector2(0.0, 2.0)
	return style


func _update_typography() -> void:
	if not _built or _fallback_pill == null:
		return
	var scaled_size: int = roundi(float(BASE_FONT_SIZE) * _font_scale)
	if _font != null:
		_fallback_pill.add_theme_font_override("font", _font)
	_fallback_pill.add_theme_font_size_override("font_size", scaled_size)
	_fallback_pill.custom_minimum_size = Vector2(
		roundf(118.0 * _font_scale),
		roundf(48.0 * _font_scale)
	)


func _is_mic_visual_active() -> bool:
	if _force_mic_unavailable:
		return false
	if _bound_sensor != null and is_instance_valid(_bound_sensor):
		if _bound_sensor.force_mic_unavailable:
			return false
		return _bound_sensor.is_mic_hardware_active()
	return _mic_enabled and _mic_hardware_available


func _sync_visual_mode() -> void:
	if not _built:
		return
	var mic_live: bool = _is_mic_visual_active()
	var pill_had_focus: bool = _fallback_pill.has_focus()
	_fallback_pill.visible = mic_live
	_fallback_pill.focus_mode = Control.FOCUS_ALL if mic_live else Control.FOCUS_NONE
	if not mic_live and pill_had_focus and visible and is_inside_tree():
		_ring_button.grab_focus()
	_update_fallback_pill_label()
	if not mic_live:
		_target_energy = maxf(0.0, 0.42 + 0.38 * _progress) if _hold_active else 0.0
	_push_ring_draw()


func _update_fallback_pill_label() -> void:
	if not _built or _fallback_pill == null:
		return
	if not _custom_fallback_label.is_empty():
		_fallback_pill.text = _custom_fallback_label
	elif _tap_replace_drag:
		_fallback_pill.text = DEFAULT_FALLBACK_TAP_LABEL
	else:
		_fallback_pill.text = DEFAULT_FALLBACK_HOLD_LABEL


func _sanitize_fallback_label(raw: String) -> String:
	var cleaned: String = raw.replace("\r\n", " ").replace("\n", " ").replace("\r", " ").strip_edges()
	if cleaned.length() > MAX_FALLBACK_CHARS:
		return cleaned.substr(0, MAX_FALLBACK_CHARS)
	return cleaned


func _on_interactive_down() -> void:
	if _confirmed or not visible:
		return
	if _tap_replace_drag:
		_trigger_tap_fallback()
		return
	_pointer_hold_active = true
	_set_hold_active(true)


func _on_interactive_up() -> void:
	if not _pointer_hold_active:
		return
	_pointer_hold_active = false
	_set_hold_active(_key_hold_active)


func _on_focus_exited() -> void:
	if _key_hold_active:
		_key_hold_active = false
		_set_hold_active(_pointer_hold_active)
	_push_ring_draw()


func _trigger_tap_fallback() -> void:
	if _confirmed:
		return
	if _bound_sensor != null and is_instance_valid(_bound_sensor):
		_bound_sensor.submit_hold_fallback(maxf(_hold_duration_sec, 1.5), true)
		if not _confirmed:
			_set_progress(1.0)
			_confirm_presence(MicPresenceSensor.SOURCE_HOLD)
		return
	_set_progress(1.0)
	_confirm_presence(MicPresenceSensor.SOURCE_HOLD)


func _set_hold_active(held: bool) -> void:
	if _hold_active == held:
		return
	_hold_active = held
	if _bound_sensor != null and is_instance_valid(_bound_sensor):
		_bound_sensor.set_hold_fallback_active(held)
	hold_state_changed.emit(_hold_active)
	_push_ring_draw()


func _set_progress(next_value: float) -> void:
	var clamped: float = clampf(next_value, 0.0, 1.0)
	if is_equal_approx(_progress, clamped):
		return
	_progress = clamped
	if _reduced_motion or not is_inside_tree():
		_display_progress = _progress
	progress_changed.emit(_progress)


func _confirm_presence(source: StringName) -> void:
	if _confirmed:
		return
	_confirmed = true
	_pointer_hold_active = false
	_key_hold_active = false
	_set_hold_active(false)
	_set_progress(1.0)
	_display_progress = 1.0
	_kill_bloom_tween()

	if _reduced_motion or not is_inside_tree():
		_confirm_bloom = 1.0
		_push_ring_draw()
	else:
		_confirm_bloom = 0.0
		_bloom_tween = create_tween()
		_bloom_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		_bloom_tween.tween_method(_set_confirm_bloom, 0.0, 1.0, BLOOM_SETTLE_SEC)

	presence_confirmed.emit(source)


func _set_confirm_bloom(value: float) -> void:
	_confirm_bloom = clampf(value, 0.0, 1.0)
	_push_ring_draw()


func _on_sensor_presence_updated(level_db: float, _active_sec: float) -> void:
	_raw_level_db = level_db
	_target_energy = _normalize_db(level_db)
	_push_ring_draw()


func _on_sensor_progress_changed(progress: float) -> void:
	_set_progress(progress)
	_push_ring_draw()


func _on_sensor_presence_completed(source: StringName) -> void:
	_confirm_presence(source)


func _on_sensor_availability_changed(_mic_active: bool, _reason: StringName) -> void:
	_sync_visual_mode()


func _normalize_db(level_db: float) -> float:
	return clampf((level_db - ENERGY_FLOOR_DB) / (ENERGY_CEIL_DB - ENERGY_FLOOR_DB), 0.0, 1.0)


func _push_ring_draw() -> void:
	if not _built or _ring_canvas == null:
		return
	_ring_canvas.set_state(
		_breath_phase,
		_smoothed_energy,
		_display_progress,
		_hold_active,
		_is_mic_visual_active(),
		_ring_button.has_focus(),
		_confirm_bloom,
		_reduced_motion
	)


func _hide_immediately() -> void:
	if not _built:
		return
	visible = false
	modulate.a = 0.0
	set_process(false)
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED


func _kill_bloom_tween() -> void:
	if _bloom_tween != null and _bloom_tween.is_valid():
		_bloom_tween.kill()
	_bloom_tween = null


func _kill_tweens() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null
	_kill_bloom_tween()


func _on_viewport_resized() -> void:
	_apply_safe_area()
	if visible:
		_place_above_choices.call_deferred()


func _place_above_choices() -> void:
	var bottom_clearance: float = DEFAULT_BOTTOM_CLEARANCE
	if story_choices != null:
		var choices: Rect2 = story_choices.get_cluster_rect()
		if choices.has_area():
			bottom_clearance = maxf(bottom_clearance, get_global_rect().end.y - choices.position.y + CHOICE_GAP)
	_anchor_margin.offset_top = -(bottom_clearance + PROMPT_BAND_HEIGHT)
	_anchor_margin.offset_bottom = -bottom_clearance


func _apply_safe_area() -> void:
	if not _built or not is_inside_tree():
		return
	var margin_l: int = 40
	var margin_r: int = 40
	if OS.has_feature("mobile"):
		var win: Rect2 = Rect2(DisplayServer.window_get_position(), DisplayServer.window_get_size())
		var safe: Rect2 = Rect2(DisplayServer.get_display_safe_area())
		var inner: Rect2 = safe.intersection(win)
		var vp_size: Vector2 = get_viewport_rect().size
		if win.has_area() and inner.has_area() and vp_size.x > 0.0 and vp_size.y > 0.0:
			var units: Vector2 = vp_size / win.size
			margin_l += ceili((inner.position.x - win.position.x) * units.x)
			margin_r += ceili((win.end.x - inner.end.x) * units.x)
	_anchor_margin.add_theme_constant_override("margin_left", margin_l)
	_anchor_margin.add_theme_constant_override("margin_right", margin_r)


class _BreathRingCanvas:
	extends Control

	const COLOR_SCRIM: Color = Color(0.118, 0.133, 0.161, 0.34)
	const COLOR_AMBER_WARM: Color = Color(0.898, 0.604, 0.294, 1.0)
	const COLOR_AMBER_SOFT: Color = Color(0.957, 0.761, 0.455, 1.0)
	const COLOR_PAPER_FOCUS: Color = Color(0.961, 0.925, 0.878, 0.88)

	var _phase: float = 0.0
	var _energy: float = 0.0
	var _progress: float = 0.0
	var _held: bool = false
	var _mic_live: bool = false
	var _focused: bool = false
	var _bloom: float = 0.0
	var _reduced_motion: bool = false

	func set_state(
		phase: float,
		energy: float,
		progress: float,
		held: bool,
		mic_live: bool,
		focused: bool,
		bloom: float,
		reduced_motion: bool
	) -> void:
		_phase = phase
		_energy = clampf(energy, 0.0, 1.0)
		_progress = clampf(progress, 0.0, 1.0)
		_held = held
		_mic_live = mic_live
		_focused = focused
		_bloom = clampf(bloom, 0.0, 1.0)
		_reduced_motion = reduced_motion
		queue_redraw()

	func _draw() -> void:
		if size.x <= 4.0 or size.y <= 4.0:
			return
		var center: Vector2 = size * 0.5
		var max_r: float = minf(size.x, size.y) * 0.5 - 4.0
		var base_r: float = max_r * 0.62

		var breath: float = 0.5 if _reduced_motion else 0.5 + 0.5 * sin(_phase * 1.55)
		var voice_lift: float = _energy * (0.28 if _mic_live else 0.12)
		var hold_lift: float = 0.10 if _held else 0.0
		var active_r: float = minf(max_r - 3.0, base_r * (0.94 + 0.08 * breath + voice_lift + hold_lift))

		# Soft local scrim behind ring for guaranteed visibility over bright or dark cinema frames
		draw_circle(center, base_r + 5.0, COLOR_SCRIM)

		# Delicate outer warm amber breath ripples (smoothly responsive to breath energy or hold)
		var ripple_intensity: float = clampf(0.18 + 0.14 * breath + _energy * 0.45 + _progress * 0.25, 0.0, 0.85)
		var outer_r_1: float = minf(max_r, active_r + 5.0 + 7.0 * (_energy if _mic_live else breath * 0.6))
		var ripple_col_1: Color = Color(COLOR_AMBER_SOFT.r, COLOR_AMBER_SOFT.g, COLOR_AMBER_SOFT.b, ripple_intensity * 0.48)
		draw_arc(center, outer_r_1, 0.0, TAU, 48, ripple_col_1, 1.8, true)

		if _mic_live or _held or _progress > 0.02:
			var wave_frac: float = 0.45 if _reduced_motion else fposmod(_phase * 0.55, 1.0)
			var outer_r_2: float = lerpf(active_r + 2.0, max_r + 1.0, wave_frac)
			var wave_alpha: float = (1.0 - wave_frac) * clampf(0.24 + _energy * 0.42 + (0.20 if _held else 0.0), 0.0, 0.62)
			var ripple_col_2: Color = Color(COLOR_AMBER_WARM.r, COLOR_AMBER_WARM.g, COLOR_AMBER_WARM.b, wave_alpha)
			draw_arc(center, outer_r_2, 0.0, TAU, 48, ripple_col_2, 1.4, true)

		# Calm base ring track
		var track_alpha: float = 0.56 if (_held or _focused) else 0.36
		var track_col: Color = Color(COLOR_AMBER_SOFT.r, COLOR_AMBER_SOFT.g, COLOR_AMBER_SOFT.b, track_alpha)
		draw_arc(center, base_r, 0.0, TAU, 48, track_col, 2.0, true)

		# Warm amber progress arc filling clockwise from 12 o'clock
		if _progress > 0.005:
			var start_ang: float = -PI * 0.5
			var end_ang: float = start_ang + TAU * _progress
			var prog_col: Color = Color(COLOR_AMBER_WARM.r, COLOR_AMBER_WARM.g, COLOR_AMBER_WARM.b, 0.96)
			draw_arc(center, base_r, start_ang, end_ang, 56, prog_col, 3.2, true)

		# Warm inner core pulse (gently swells with breath or hold)
		var core_r: float = clampf(5.5 + 2.2 * breath + (_energy * 5.0 if _mic_live else _progress * 4.5), 4.5, base_r * 0.58)
		var core_alpha: float = clampf(0.45 + 0.25 * breath + _progress * 0.30 + _energy * 0.20, 0.0, 0.95)
		var core_col: Color = Color(COLOR_AMBER_SOFT.r, COLOR_AMBER_SOFT.g, COLOR_AMBER_SOFT.b, core_alpha)
		draw_circle(center, core_r, core_col)

		# Confirmation bloom halo when presence is confirmed
		if _bloom > 0.001:
			var bloom_r: float = lerpf(base_r, max_r + 2.0, _bloom)
			var bloom_alpha: float = (1.0 - _bloom) * 0.72
			var bloom_col: Color = Color(COLOR_AMBER_SOFT.r, COLOR_AMBER_SOFT.g, COLOR_AMBER_SOFT.b, bloom_alpha)
			draw_arc(center, bloom_r, 0.0, TAU, 48, bloom_col, 2.8, true)

		# Non-color keyboard/gamepad focus cue (subtle outer hairline ring)
		if _focused:
			draw_arc(center, base_r + 6.5, 0.0, TAU, 48, COLOR_PAPER_FOCUS, 1.5, true)
