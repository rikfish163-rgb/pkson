class_name WindowWeatherRig
extends Node2D

## Living Chinese-realism ambient atmosphere rig mounted atop SceneStage25D.
## Preserves lum_mean and honors reduced_motion across every scene:
##   - scene_00 / scene_01 / scene_02: soft rain streaks on glass, occasional warm
##     passing headlight reflections, and gentle hallway sensor-light flicker warmup.
##   - scene_03 (Saturday 20-min outage): soft warm handheld flashlight/candle pool
##     gently following mouse/touch pointer (alpha <= 0.14, never a black mask).
##   - scene_04 / scene_05: drifting warm dusk/morning dust motes and a gently
##     swaying sheer balcony curtain light strip.

signal stage_atmosphere_configured(stage_id: StringName)
signal headlight_pass_started()
signal sensor_light_warmed_up()

const DESIGN_SIZE: Vector2 = Vector2(1280.0, 720.0)
const DEFAULT_Z_INDEX: int = 46

const STAGE_TITLE: StringName = &"scene_00_title_warm_window"
const STAGE_COMMUTE_STORE: StringName = &"scene_01_rain_commute_store"
const STAGE_NIGHT_DESK: StringName = &"scene_02_apt_night_desk"
const STAGE_HALLWAY_AWNING: StringName = &"scene_03_hallway_outage_awning"
const STAGE_DUSK_KITCHEN: StringName = &"scene_04_dusk_doorway_kitchen"
const STAGE_MORNING_WINDOW: StringName = &"scene_05_morning_open_window"

const MAX_OUTAGE_GLOW_ALPHA: float = 0.14
const MAX_RAIN_STREAK_ALPHA: float = 0.14
const MAX_HEADLIGHT_ALPHA: float = 0.11
const MAX_SENSOR_LIGHT_ALPHA: float = 0.095
const MAX_DUST_MOTE_ALPHA: float = 0.15
const MAX_CURTAIN_STRIP_ALPHA: float = 0.105

const OUTAGE_GLOW_BASE_ALPHA: float = 0.122
const OUTAGE_GLOW_REDUCED_ALPHA: float = 0.115
const OUTAGE_GLOW_RADIUS_PX: float = 290.0
const OUTAGE_REST_ANCHOR: Vector2 = Vector2(640.0, 410.0)
const OUTAGE_CLAMP_RECT: Rect2 = Rect2(96.0, 72.0, 1088.0, 576.0)

const CURTAIN_SEGMENTS: int = 10
const RAIN_SLANT_RATIO: float = -0.21
const HEADLIGHT_INTERVALS: PackedFloat32Array = [6.2, 9.4, 7.1, 10.6, 8.2]

@export_range(0.0, 1.0, 0.05) var weather_intensity: float = 1.0
@export_range(1.5, 16.0, 0.5) var pointer_follow_rate: float = 6.5
@export var track_viewport_pointer: bool = true


class RainStreak extends RefCounted:
	var norm_u: float = 0.0
	var norm_v: float = 0.0
	var length_px: float = 34.0
	var speed_px: float = 165.0
	var width_px: float = 1.2
	var base_alpha: float = 0.08
	var warm_mix: float = 0.0
	var has_bead: bool = false


class DustMote extends RefCounted:
	var norm_u: float = 0.0
	var norm_v: float = 0.0
	var drift_u: float = 0.012
	var drift_v: float = -0.018
	var sway_amp_px: float = 10.0
	var sway_freq: float = 0.55
	var phase: float = 0.0
	var radius_px: float = 3.2
	var base_alpha: float = 0.095


var _bound_stage: Node = null
var _active_stage_id: StringName = &""
var _reduced_motion: bool = false
var _elapsed_sec: float = 0.0

var _additive_material: CanvasItemMaterial = null
var _radial_glow_tex: ImageTexture = null
var _outage_pool_tex: ImageTexture = null
var _headlight_band_tex: ImageTexture = null
var _curtain_strip_tex: ImageTexture = null

var _sensor_glow_sprite: Sprite2D = null
var _outage_glow_sprite: Sprite2D = null

var _rain_enabled: bool = false
var _rain_rect: Rect2 = Rect2()
var _rain_alpha_scale: float = 1.0
var _rain_streaks: Array[RainStreak] = []

var _headlight_enabled: bool = false
var _headlight_rect: Rect2 = Rect2()
var _headlight_peak_alpha: float = 0.10
var _headlight_active: bool = false
var _headlight_progress: float = 0.0
var _headlight_duration_sec: float = 3.1
var _headlight_direction: float = 1.0
var _headlight_cooldown_sec: float = 4.2
var _headlight_interval_index: int = 0

var _sensor_enabled: bool = false
var _sensor_pos: Vector2 = Vector2(1140.0, 185.0)
var _sensor_radius_px: float = 250.0
var _sensor_peak_alpha: float = 0.085
var _sensor_warmup_elapsed: float = 0.0
var _sensor_warmup_duration: float = 2.4
var _sensor_warmup_done: bool = false

var _outage_enabled: bool = false
var _flashlight_target: Vector2 = OUTAGE_REST_ANCHOR
var _flashlight_current: Vector2 = OUTAGE_REST_ANCHOR
var _outage_current_alpha: float = 0.0

var _dust_enabled: bool = false
var _dust_rect: Rect2 = Rect2()
var _dust_tint: Color = Color(0.96, 0.81, 0.58, 1.0)
var _dust_motes: Array[DustMote] = []

var _curtain_enabled: bool = false
var _curtain_rect: Rect2 = Rect2()
var _curtain_tint: Color = Color(0.98, 0.91, 0.76, 1.0)
var _curtain_peak_alpha: float = 0.095
var _curtain_sway_amp_px: float = 12.0
var _curtain_breeze_freq: float = 0.92


func _ready() -> void:
	if z_index == 0:
		z_index = DEFAULT_Z_INDEX
	_ensure_resources_and_nodes()
	var parent_node: Node = get_parent()
	if parent_node != null and parent_node.has_signal(&"stage_loaded"):
		bind_stage(parent_node)
	elif _active_stage_id == &"":
		configure_for_stage(STAGE_TITLE)
	_sync_processing_state()


func _exit_tree() -> void:
	_unbind_stage()


## Binds to a SceneStage25D so stage_loaded automatically updates ambient weather.
func bind_stage(stage: Node) -> void:
	if stage == null:
		return
	if _bound_stage != stage:
		_unbind_stage()
		_bound_stage = stage
		if _bound_stage.has_signal(&"stage_loaded") and not _bound_stage.is_connected(&"stage_loaded", _on_stage_loaded):
			_bound_stage.connect(&"stage_loaded", _on_stage_loaded)
	if _bound_stage.has_method(&"get_current_stage_id"):
		var stage_id_val: Variant = _bound_stage.call(&"get_current_stage_id")
		if stage_id_val is StringName:
			var current_id: StringName = stage_id_val
			if current_id != &"":
				configure_for_stage(current_id)
		elif stage_id_val is String:
			var current_str: String = stage_id_val
			if current_str != "":
				configure_for_stage(StringName(current_str))


## Resolves canonical 6 scene IDs plus short/narrative aliases without coupling to SceneStage25D.
static func canonical_stage_id(raw_id: StringName) -> StringName:
	var key: String = String(raw_id).to_lower().strip_edges()
	match key:
		"scene_00_title_warm_window", "scene_00", "title", "title_warm_window":
			return STAGE_TITLE
		"scene_01_rain_commute_store", "scene_01", "prologue", "prologue_bus", "convenience_store", "bus", "store":
			return STAGE_COMMUTE_STORE
		"scene_02_apt_night_desk", "scene_02", "act1", "desk", "night_desk", "balcony", "balcony_rain", "prologue_home":
			return STAGE_NIGHT_DESK
		"scene_03_hallway_outage_awning", "scene_03", "act2", "hallway", "awning", "outage":
			return STAGE_HALLWAY_AWNING
		"scene_04_dusk_doorway_kitchen", "scene_04", "act3", "kitchen", "doorway", "dusk", "breakfast_street":
			return STAGE_DUSK_KITCHEN
		"scene_05_morning_open_window", "scene_05", "act4", "finale", "morning", "open_window":
			return STAGE_MORNING_WINDOW
		_:
			return STAGE_TITLE


## Switches all ambient VFX layers to match a canonical stage ID or short alias.
func configure_for_stage(stage_id: StringName) -> void:
	_ensure_resources_and_nodes()
	var canonical_id: StringName = canonical_stage_id(stage_id)
	_active_stage_id = canonical_id
	_reset_layer_flags()

	match canonical_id:
		STAGE_TITLE:
			_rain_enabled = true
			_rain_rect = Rect2(140.0, 48.0, 620.0, 380.0)
			_rain_alpha_scale = 0.80
			_seed_rain_streaks(22, 1001)

			_headlight_enabled = true
			_headlight_rect = Rect2(140.0, 48.0, 620.0, 380.0)
			_headlight_peak_alpha = 0.075
			_headlight_cooldown_sec = 5.4

		STAGE_COMMUTE_STORE:
			_rain_enabled = true
			_rain_rect = Rect2(48.0, 96.0, 410.0, 320.0)
			_rain_alpha_scale = 1.0
			_seed_rain_streaks(32, 2011)

			_headlight_enabled = true
			_headlight_rect = Rect2(48.0, 96.0, 860.0, 340.0)
			_headlight_peak_alpha = 0.105
			_headlight_cooldown_sec = 3.2

			_sensor_enabled = true
			_sensor_pos = Vector2(1070.0, 152.0)
			_sensor_radius_px = 250.0
			_sensor_peak_alpha = 0.085
			_start_sensor_warmup()

		STAGE_NIGHT_DESK:
			_rain_enabled = true
			_rain_rect = Rect2(64.0, 64.0, 420.0, 390.0)
			_rain_alpha_scale = 0.95
			_seed_rain_streaks(28, 3023)

			_headlight_enabled = true
			_headlight_rect = Rect2(64.0, 64.0, 420.0, 390.0)
			_headlight_peak_alpha = 0.10
			_headlight_cooldown_sec = 3.8

			_sensor_enabled = true
			_sensor_pos = Vector2(1145.0, 190.0)
			_sensor_radius_px = 260.0
			_sensor_peak_alpha = 0.09
			_start_sensor_warmup()

		STAGE_HALLWAY_AWNING:
			_outage_enabled = true
			_flashlight_target = OUTAGE_REST_ANCHOR
			_flashlight_current = OUTAGE_REST_ANCHOR

			_rain_enabled = true
			_rain_rect = Rect2(710.0, 44.0, 510.0, 410.0)
			_rain_alpha_scale = 0.62
			_seed_rain_streaks(18, 4037)

			_sensor_pos = Vector2(420.0, 210.0)
			_sensor_radius_px = 240.0
			_sensor_peak_alpha = 0.085

		STAGE_DUSK_KITCHEN:
			_dust_enabled = true
			_dust_rect = Rect2(96.0, 24.0, 720.0, 560.0)
			_dust_tint = Color(0.96, 0.80, 0.56, 1.0)
			_seed_dust_motes(30, 5041, false)

			_curtain_enabled = true
			_curtain_rect = Rect2(96.0, 20.0, 224.0, 520.0)
			_curtain_tint = Color(0.96, 0.81, 0.57, 1.0)
			_curtain_peak_alpha = 0.082
			_curtain_sway_amp_px = 9.0
			_curtain_breeze_freq = 0.78

		STAGE_MORNING_WINDOW:
			_dust_enabled = true
			_dust_rect = Rect2(120.0, 12.0, 860.0, 620.0)
			_dust_tint = Color(0.98, 0.91, 0.74, 1.0)
			_seed_dust_motes(36, 6053, true)

			_curtain_enabled = true
			_curtain_rect = Rect2(118.0, 10.0, 272.0, 610.0)
			_curtain_tint = Color(0.99, 0.93, 0.78, 1.0)
			_curtain_peak_alpha = 0.10
			_curtain_sway_amp_px = 14.0
			_curtain_breeze_freq = 0.96

	_apply_sprite_states()
	_sync_processing_state()
	queue_redraw()
	stage_atmosphere_configured.emit(_active_stage_id)


func set_reduced_motion(enabled: bool) -> void:
	if _reduced_motion == enabled:
		return
	_reduced_motion = enabled
	if _reduced_motion:
		_headlight_active = false
		_headlight_progress = 0.0
		if _sensor_enabled:
			_sensor_warmup_elapsed = _sensor_warmup_duration
			_sensor_warmup_done = true
		if _outage_enabled:
			_flashlight_target = OUTAGE_REST_ANCHOR
			_flashlight_current = OUTAGE_REST_ANCHOR
	_apply_sprite_states()
	_sync_processing_state()
	queue_redraw()


func is_reduced_motion() -> bool:
	return _reduced_motion


func apply_settings(snapshot: Dictionary) -> void:
	if snapshot.has("reduced_motion"):
		set_reduced_motion(bool(snapshot["reduced_motion"]))


func set_weather_intensity(scale: float) -> void:
	weather_intensity = clampf(scale, 0.0, 1.0)
	_apply_sprite_states()
	queue_redraw()


## Starts an optional passing headlight sweep across the active rain window.
func trigger_headlight_pass(direction: float = 1.0) -> void:
	if not _headlight_enabled or _reduced_motion:
		return
	_headlight_active = true
	_headlight_progress = 0.0
	_headlight_direction = -1.0 if direction < 0.0 else 1.0
	_headlight_duration_sec = 3.0
	headlight_pass_started.emit()
	queue_redraw()


## Triggers a gentle Chinese residential hallway sensor-light warmup envelope.
func trigger_sensor_light_warmup() -> void:
	_sensor_enabled = true
	_start_sensor_warmup()
	_apply_sprite_states()
	_sync_processing_state()
	queue_redraw()


## Sets the outage flashlight/candle target in stage design coordinates.
func set_flashlight_target(design_pos: Vector2, immediate: bool = false) -> void:
	var clamped_pos: Vector2 = _clamp_outage_point(design_pos)
	_flashlight_target = clamped_pos
	if immediate or _reduced_motion:
		_flashlight_current = clamped_pos
		_apply_sprite_states()


func get_active_stage_id() -> StringName:
	return _active_stage_id


func get_outage_glow_alpha() -> float:
	return _outage_current_alpha


func prepare_shutdown() -> void:
	_unbind_stage()
	_headlight_active = false
	set_process(false)
	set_process_input(false)


func _input(event: InputEvent) -> void:
	if not _outage_enabled or not track_viewport_pointer or _reduced_motion:
		return
	if event is InputEventMouseMotion:
		var motion_event: InputEventMouseMotion = event
		_update_flashlight_from_screen(motion_event.position)
	elif event is InputEventScreenDrag:
		var drag_event: InputEventScreenDrag = event
		_update_flashlight_from_screen(drag_event.position)
	elif event is InputEventScreenTouch:
		var touch_event: InputEventScreenTouch = event
		if touch_event.pressed:
			_update_flashlight_from_screen(touch_event.position)


func _process(delta: float) -> void:
	if _reduced_motion:
		return
	var step_sec: float = clampf(delta, 0.0, 0.1)
	_elapsed_sec += step_sec

	var needs_redraw: bool = false

	if _rain_enabled:
		_step_rain(step_sec)
		needs_redraw = true

	if _headlight_enabled:
		_step_headlight(step_sec)
		if _headlight_active:
			needs_redraw = true

	if _sensor_enabled:
		_step_sensor_light(step_sec)

	if _outage_enabled:
		_step_outage_flashlight(step_sec)

	if _dust_enabled:
		_step_dust_motes(step_sec)
		needs_redraw = true

	if _curtain_enabled:
		needs_redraw = true

	if needs_redraw:
		queue_redraw()


func _draw() -> void:
	var intensity: float = clampf(weather_intensity, 0.0, 1.0)
	if intensity <= 0.001:
		return

	if _headlight_enabled and _headlight_active and not _reduced_motion:
		_draw_headlight_reflection(intensity)

	if _rain_enabled:
		_draw_rain_streaks(intensity)

	if _curtain_enabled:
		_draw_curtain_light_strip(intensity)

	if _dust_enabled:
		_draw_dust_motes(intensity)


func _on_stage_loaded(stage_id: StringName) -> void:
	configure_for_stage(stage_id)


func _unbind_stage() -> void:
	if _bound_stage != null and is_instance_valid(_bound_stage):
		if _bound_stage.has_signal(&"stage_loaded") and _bound_stage.is_connected(&"stage_loaded", _on_stage_loaded):
			_bound_stage.disconnect(&"stage_loaded", _on_stage_loaded)
	_bound_stage = null


func _reset_layer_flags() -> void:
	_rain_enabled = false
	_rain_rect = Rect2()
	_rain_streaks.clear()

	_headlight_enabled = false
	_headlight_rect = Rect2()
	_headlight_active = false
	_headlight_progress = 0.0
	_headlight_direction = 1.0

	_sensor_enabled = false
	_sensor_warmup_elapsed = 0.0
	_sensor_warmup_done = false

	_outage_enabled = false
	_outage_current_alpha = 0.0

	_dust_enabled = false
	_dust_rect = Rect2()
	_dust_motes.clear()

	_curtain_enabled = false
	_curtain_rect = Rect2()


func _start_sensor_warmup() -> void:
	if _reduced_motion:
		_sensor_warmup_elapsed = _sensor_warmup_duration
		_sensor_warmup_done = true
	else:
		_sensor_warmup_elapsed = 0.0
		_sensor_warmup_done = false


func _sync_processing_state() -> void:
	var has_motion: bool = (
		_rain_enabled
		or _headlight_enabled
		or _sensor_enabled
		or _outage_enabled
		or _dust_enabled
		or _curtain_enabled
	)
	set_process(has_motion and not _reduced_motion)
	set_process_input(_outage_enabled and track_viewport_pointer and not _reduced_motion)


func _step_rain(step_sec: float) -> void:
	var rect_height: float = maxf(_rain_rect.size.y, 1.0)
	var rect_width: float = maxf(_rain_rect.size.x, 1.0)
	for streak: RainStreak in _rain_streaks:
		var delta_v: float = (streak.speed_px * step_sec) / rect_height
		var delta_u: float = (streak.speed_px * RAIN_SLANT_RATIO * step_sec) / rect_width
		streak.norm_v += delta_v
		streak.norm_u += delta_u
		if streak.norm_v > 1.08:
			streak.norm_v -= 1.16
		if streak.norm_u < -0.06:
			streak.norm_u += 1.12
		elif streak.norm_u > 1.06:
			streak.norm_u -= 1.12


func _step_headlight(step_sec: float) -> void:
	if _headlight_active:
		_headlight_progress += step_sec / maxf(_headlight_duration_sec, 0.5)
		if _headlight_progress >= 1.0:
			_headlight_active = false
			_headlight_progress = 0.0
			_headlight_cooldown_sec = HEADLIGHT_INTERVALS[_headlight_interval_index % HEADLIGHT_INTERVALS.size()]
			_headlight_interval_index += 1
	else:
		_headlight_cooldown_sec -= step_sec
		if _headlight_cooldown_sec <= 0.0:
			_headlight_active = true
			_headlight_progress = 0.0
			_headlight_direction = 1.0 if (_headlight_interval_index % 3) != 1 else -1.0
			_headlight_duration_sec = 2.9 + 0.35 * float(_headlight_interval_index % 3)
			headlight_pass_started.emit()


func _step_sensor_light(step_sec: float) -> void:
	if not _sensor_warmup_done:
		_sensor_warmup_elapsed += step_sec
		if _sensor_warmup_elapsed >= _sensor_warmup_duration:
			_sensor_warmup_elapsed = _sensor_warmup_duration
			_sensor_warmup_done = true
			sensor_light_warmed_up.emit()
	_apply_sensor_sprite()


func _step_outage_flashlight(step_sec: float) -> void:
	var blend: float = 1.0 - exp(-pointer_follow_rate * step_sec)
	_flashlight_current = _flashlight_current.lerp(_flashlight_target, blend)
	_apply_outage_sprite()


func _step_dust_motes(step_sec: float) -> void:
	for mote: DustMote in _dust_motes:
		mote.norm_u = wrapf(mote.norm_u + mote.drift_u * step_sec, 0.0, 1.0)
		mote.norm_v = wrapf(mote.norm_v + mote.drift_v * step_sec, 0.0, 1.0)


func _draw_rain_streaks(intensity: float) -> void:
	if _rain_rect.size.x <= 1.0 or _rain_rect.size.y <= 1.0:
		return
	var cool_tint: Color = Color(0.76, 0.85, 0.93, 1.0)
	var warm_tint: Color = Color(0.93, 0.80, 0.60, 1.0)
	var motion_scale: float = 0.72 if _reduced_motion else 1.0
	var beam_center_x: float = _current_headlight_x()

	for streak: RainStreak in _rain_streaks:
		var edge_fade: float = _rect_edge_fade(streak.norm_u, streak.norm_v, 0.12)
		if edge_fade <= 0.005:
			continue

		var start_pos: Vector2 = Vector2(
			_rain_rect.position.x + streak.norm_u * _rain_rect.size.x,
			_rain_rect.position.y + streak.norm_v * _rain_rect.size.y
		)
		var end_pos: Vector2 = start_pos + Vector2(streak.length_px * RAIN_SLANT_RATIO, streak.length_px)

		var glisten_boost: float = 0.0
		if _headlight_enabled and _headlight_active and not _reduced_motion:
			var dist_ratio: float = absf(start_pos.x - beam_center_x) / 140.0
			if dist_ratio < 1.0:
				var sweep_env: float = sin(clampf(_headlight_progress, 0.0, 1.0) * PI)
				glisten_boost = (1.0 - dist_ratio) * (1.0 - dist_ratio) * 0.04 * sweep_env

		var streak_alpha: float = clampf(
			(streak.base_alpha * _rain_alpha_scale * motion_scale + glisten_boost) * edge_fade * intensity,
			0.0,
			MAX_RAIN_STREAK_ALPHA
		)
		var mix_weight: float = clampf(streak.warm_mix + glisten_boost * 8.0, 0.0, 1.0)
		var streak_color: Color = cool_tint.lerp(warm_tint, mix_weight)
		streak_color.a = streak_alpha

		draw_line(start_pos, end_pos, streak_color, streak.width_px, true)

		if streak.has_bead and _radial_glow_tex != null:
			var bead_size: float = streak.width_px * 3.0
			var bead_rect: Rect2 = Rect2(end_pos - Vector2(bead_size * 0.5, bead_size * 0.5), Vector2(bead_size, bead_size))
			var bead_color: Color = Color(streak_color.r, streak_color.g, streak_color.b, streak_alpha * 0.52)
			draw_texture_rect(_radial_glow_tex, bead_rect, false, bead_color)


func _draw_headlight_reflection(intensity: float) -> void:
	if _headlight_band_tex == null or _headlight_rect.size.x <= 1.0 or _headlight_rect.size.y <= 1.0:
		return
	var progress: float = clampf(_headlight_progress, 0.0, 1.0)
	var envelope: float = sin(progress * PI)
	envelope = envelope * envelope * (3.0 - 2.0 * envelope)
	if envelope <= 0.005:
		return

	var primary_x: float = _current_headlight_x()
	var band_width: float = minf(_headlight_rect.size.x * 0.42, 230.0)
	var band_height: float = _headlight_rect.size.y * 0.92
	var center_y: float = _headlight_rect.position.y + _headlight_rect.size.y * 0.50

	var primary_alpha: float = clampf(_headlight_peak_alpha * envelope * intensity, 0.0, MAX_HEADLIGHT_ALPHA)
	var primary_color: Color = Color(0.96, 0.85, 0.64, primary_alpha)
	_draw_slanted_headlight_band(Vector2(primary_x, center_y), Vector2(band_width, band_height), primary_color)

	var trail_offset: float = -78.0 * _headlight_direction
	var secondary_x: float = clampf(
		primary_x + trail_offset,
		_headlight_rect.position.x + band_width * 0.25,
		_headlight_rect.position.x + _headlight_rect.size.x - band_width * 0.25
	)
	var secondary_alpha: float = clampf(primary_alpha * 0.52, 0.0, MAX_HEADLIGHT_ALPHA * 0.55)
	var secondary_color: Color = Color(0.92, 0.74, 0.50, secondary_alpha)
	_draw_slanted_headlight_band(
		Vector2(secondary_x, center_y + 10.0),
		Vector2(band_width * 0.74, band_height * 0.86),
		secondary_color
	)


func _draw_slanted_headlight_band(center: Vector2, band_size: Vector2, tint: Color) -> void:
	var half_w: float = band_size.x * 0.5
	var half_h: float = band_size.y * 0.5
	var shear_x: float = band_size.y * 0.14
	var points: PackedVector2Array = PackedVector2Array([
		Vector2(center.x - half_w + shear_x, center.y - half_h),
		Vector2(center.x + half_w + shear_x, center.y - half_h),
		Vector2(center.x + half_w - shear_x, center.y + half_h),
		Vector2(center.x - half_w - shear_x, center.y + half_h),
	])
	var colors: PackedColorArray = PackedColorArray([tint, tint, tint, tint])
	var uvs: PackedVector2Array = PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0),
	])
	draw_polygon(points, colors, uvs, _headlight_band_tex)


func _draw_dust_motes(intensity: float) -> void:
	if _radial_glow_tex == null or _dust_rect.size.x <= 1.0 or _dust_rect.size.y <= 1.0:
		return
	var active_time: float = 0.0 if _reduced_motion else _elapsed_sec
	for mote: DustMote in _dust_motes:
		var edge_fade: float = _rect_edge_fade(mote.norm_u, mote.norm_v, 0.14)
		if edge_fade <= 0.005:
			continue
		var diagonal_bias: float = 1.0 - clampf(absf(mote.norm_u - mote.norm_v * 0.82 - 0.08) * 1.15, 0.0, 0.72)
		var sway_x: float = sin(active_time * mote.sway_freq + mote.phase) * mote.sway_amp_px
		var sway_y: float = cos(active_time * (mote.sway_freq * 0.7) + mote.phase * 1.3) * (mote.sway_amp_px * 0.35)
		var shimmer: float = 1.0 if _reduced_motion else (0.76 + 0.24 * sin(active_time * 1.25 + mote.phase * 2.1))

		var draw_pos: Vector2 = Vector2(
			_dust_rect.position.x + mote.norm_u * _dust_rect.size.x + sway_x,
			_dust_rect.position.y + mote.norm_v * _dust_rect.size.y + sway_y
		)
		var mote_alpha: float = clampf(
			mote.base_alpha * edge_fade * diagonal_bias * shimmer * intensity,
			0.0,
			MAX_DUST_MOTE_ALPHA
		)
		if mote_alpha <= 0.004:
			continue

		var diameter: float = mote.radius_px * 2.0
		var mote_rect: Rect2 = Rect2(draw_pos - Vector2(mote.radius_px, mote.radius_px), Vector2(diameter, diameter))
		var mote_color: Color = Color(_dust_tint.r, _dust_tint.g, _dust_tint.b, mote_alpha)
		draw_texture_rect(_radial_glow_tex, mote_rect, false, mote_color)


func _draw_curtain_light_strip(intensity: float) -> void:
	if _curtain_strip_tex == null or _curtain_rect.size.x <= 1.0 or _curtain_rect.size.y <= 1.0:
		return
	var active_time: float = 0.0 if _reduced_motion else _elapsed_sec
	var breath: float = 1.0 if _reduced_motion else (0.91 + 0.09 * sin(active_time * 0.62))

	_draw_curtain_ribbon(
		_curtain_rect.position.x + _curtain_rect.size.x * 0.36,
		_curtain_rect.size.x * 0.68,
		0.0,
		_curtain_sway_amp_px,
		clampf(_curtain_peak_alpha * 0.68 * breath * intensity, 0.0, MAX_CURTAIN_STRIP_ALPHA),
		active_time
	)
	_draw_curtain_ribbon(
		_curtain_rect.position.x + _curtain_rect.size.x * 0.62,
		_curtain_rect.size.x * 0.42,
		1.45,
		_curtain_sway_amp_px * 1.18,
		clampf(_curtain_peak_alpha * 0.46 * breath * intensity, 0.0, MAX_CURTAIN_STRIP_ALPHA),
		active_time
	)


func _draw_curtain_ribbon(
	base_center_x: float,
	ribbon_width: float,
	phase_offset: float,
	sway_amp_px: float,
	ribbon_alpha: float,
	active_time: float
) -> void:
	if ribbon_alpha <= 0.003:
		return
	var half_width: float = ribbon_width * 0.5
	var top_y: float = _curtain_rect.position.y
	var total_height: float = _curtain_rect.size.y
	var ribbon_color: Color = Color(_curtain_tint.r, _curtain_tint.g, _curtain_tint.b, ribbon_alpha)
	var quad_colors: PackedColorArray = PackedColorArray([ribbon_color, ribbon_color, ribbon_color, ribbon_color])

	for seg_idx: int in range(CURTAIN_SEGMENTS):
		var frac_top: float = float(seg_idx) / float(CURTAIN_SEGMENTS)
		var frac_bot: float = float(seg_idx + 1) / float(CURTAIN_SEGMENTS)

		var y_top: float = top_y + frac_top * total_height
		var y_bot: float = top_y + frac_bot * total_height

		var sway_top: float = _curtain_sway_offset(frac_top, active_time, phase_offset, sway_amp_px)
		var sway_bot: float = _curtain_sway_offset(frac_bot, active_time, phase_offset, sway_amp_px)

		var drift_top: float = frac_top * 34.0
		var drift_bot: float = frac_bot * 34.0

		var width_top: float = half_width * (0.86 + 0.24 * frac_top)
		var width_bot: float = half_width * (0.86 + 0.24 * frac_bot)

		var cx_top: float = base_center_x + drift_top + sway_top
		var cx_bot: float = base_center_x + drift_bot + sway_bot

		var points: PackedVector2Array = PackedVector2Array([
			Vector2(cx_top - width_top, y_top),
			Vector2(cx_top + width_top, y_top),
			Vector2(cx_bot + width_bot, y_bot),
			Vector2(cx_bot - width_bot, y_bot),
		])
		var uvs: PackedVector2Array = PackedVector2Array([
			Vector2(0.0, frac_top),
			Vector2(1.0, frac_top),
			Vector2(1.0, frac_bot),
			Vector2(0.0, frac_bot),
		])
		draw_polygon(points, quad_colors, uvs, _curtain_strip_tex)


func _curtain_sway_offset(
	vertical_frac: float,
	active_time: float,
	phase_offset: float,
	sway_amp_px: float
) -> float:
	var drape_weight: float = pow(clampf(vertical_frac, 0.0, 1.0), 1.35)
	if _reduced_motion:
		return sin(vertical_frac * PI * 0.85 + phase_offset) * (sway_amp_px * 0.35) * drape_weight
	var primary_wave: float = sin(active_time * _curtain_breeze_freq - vertical_frac * 2.2 + phase_offset)
	var secondary_gust: float = 0.35 * sin(active_time * (_curtain_breeze_freq * 0.43) - vertical_frac * 1.1 + phase_offset * 1.7)
	return (primary_wave + secondary_gust) * sway_amp_px * drape_weight


func _current_headlight_x() -> float:
	var progress: float = clampf(_headlight_progress, 0.0, 1.0)
	var eased: float = progress * progress * (3.0 - 2.0 * progress)
	var span_u: float = eased if _headlight_direction >= 0.0 else (1.0 - eased)
	return _headlight_rect.position.x + lerpf(0.08, 0.92, span_u) * _headlight_rect.size.x


func _apply_sprite_states() -> void:
	_apply_sensor_sprite()
	_apply_outage_sprite()


func _apply_sensor_sprite() -> void:
	if _sensor_glow_sprite == null or not is_instance_valid(_sensor_glow_sprite):
		return
	var intensity: float = clampf(weather_intensity, 0.0, 1.0)
	if not _sensor_enabled or intensity <= 0.001:
		_sensor_glow_sprite.visible = false
		return

	var envelope: float = _sensor_warmup_envelope()
	var alpha: float = clampf(_sensor_peak_alpha * envelope * intensity, 0.0, MAX_SENSOR_LIGHT_ALPHA)
	_sensor_glow_sprite.position = _sensor_pos
	var scale_factor: float = clampf((_sensor_radius_px * 2.0) / 128.0, 0.5, 6.0)
	_sensor_glow_sprite.scale = Vector2(scale_factor, scale_factor)
	_sensor_glow_sprite.modulate = Color(0.95, 0.78, 0.52, alpha)
	_sensor_glow_sprite.visible = alpha > 0.003


func _sensor_warmup_envelope() -> float:
	if _reduced_motion:
		return 0.85
	var warmup_ratio: float = clampf(_sensor_warmup_elapsed / maxf(_sensor_warmup_duration, 0.01), 0.0, 1.0)
	if warmup_ratio < 1.0:
		var base_rise: float = smoothstep(0.0, 1.0, warmup_ratio)
		var starter_dip: float = 0.24 * exp(-pow((warmup_ratio - 0.34) / 0.085, 2.0))
		var settle_dip: float = 0.08 * exp(-pow((warmup_ratio - 0.62) / 0.075, 2.0))
		return clampf(base_rise - starter_dip - settle_dip, 0.08, 1.0)
	var subtle_hum: float = 0.96 + 0.025 * sin(_elapsed_sec * 1.1) + 0.015 * sin(_elapsed_sec * 2.7)
	return clampf(subtle_hum, 0.90, 1.0)


func _apply_outage_sprite() -> void:
	if _outage_glow_sprite == null or not is_instance_valid(_outage_glow_sprite):
		return
	var intensity: float = clampf(weather_intensity, 0.0, 1.0)
	if not _outage_enabled or intensity <= 0.001:
		_outage_current_alpha = 0.0
		_outage_glow_sprite.visible = false
		return

	var sway_offset: Vector2 = Vector2.ZERO
	var target_alpha: float = OUTAGE_GLOW_REDUCED_ALPHA
	if not _reduced_motion:
		sway_offset = Vector2(
			sin(_elapsed_sec * 1.15) * 3.2,
			cos(_elapsed_sec * 0.92 + 0.6) * 2.4
		)
		var candle_breath: float = sin(_elapsed_sec * 2.1) * 0.008 + sin(_elapsed_sec * 4.7) * 0.006
		target_alpha = OUTAGE_GLOW_BASE_ALPHA + candle_breath

	_outage_current_alpha = clampf(target_alpha * intensity, 0.0, MAX_OUTAGE_GLOW_ALPHA)
	_outage_glow_sprite.position = _clamp_outage_point(_flashlight_current + sway_offset)
	var radius_scale: float = clampf((OUTAGE_GLOW_RADIUS_PX * 2.0) / 256.0, 0.5, 4.5)
	var breath_scale: float = 1.0 if _reduced_motion else (1.0 + 0.018 * sin(_elapsed_sec * 1.8))
	_outage_glow_sprite.scale = Vector2(radius_scale * breath_scale, radius_scale * breath_scale)
	_outage_glow_sprite.modulate = Color(0.97, 0.80, 0.54, _outage_current_alpha)
	_outage_glow_sprite.visible = _outage_current_alpha > 0.003


func _update_flashlight_from_screen(screen_pos: Vector2) -> void:
	var local_pos: Vector2 = get_global_transform_with_canvas().affine_inverse() * screen_pos
	_flashlight_target = _clamp_outage_point(local_pos)


func _clamp_outage_point(point: Vector2) -> Vector2:
	return Vector2(
		clampf(point.x, OUTAGE_CLAMP_RECT.position.x, OUTAGE_CLAMP_RECT.position.x + OUTAGE_CLAMP_RECT.size.x),
		clampf(point.y, OUTAGE_CLAMP_RECT.position.y, OUTAGE_CLAMP_RECT.position.y + OUTAGE_CLAMP_RECT.size.y)
	)


func _seed_rain_streaks(count: int, seed_value: int) -> void:
	_rain_streaks.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for streak_idx: int in range(count):
		var streak := RainStreak.new()
		streak.norm_u = rng.randf_range(0.03, 0.97)
		streak.norm_v = rng.randf_range(0.0, 1.0)
		streak.length_px = rng.randf_range(22.0, 52.0)
		streak.speed_px = rng.randf_range(120.0, 215.0)
		streak.width_px = rng.randf_range(1.0, 1.55)
		streak.base_alpha = rng.randf_range(0.048, 0.112)
		streak.warm_mix = rng.randf_range(0.45, 0.85) if (streak_idx % 4 == 0) else rng.randf_range(0.0, 0.18)
		streak.has_bead = (streak_idx % 3 == 0)
		_rain_streaks.append(streak)


func _seed_dust_motes(count: int, seed_value: int, morning_breeze: bool) -> void:
	_dust_motes.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for mote_idx: int in range(count):
		var mote := DustMote.new()
		mote.norm_u = rng.randf_range(0.04, 0.96)
		mote.norm_v = rng.randf_range(0.04, 0.96)
		mote.drift_u = rng.randf_range(0.008, 0.022) if morning_breeze else rng.randf_range(0.003, 0.011)
		mote.drift_v = rng.randf_range(-0.014, 0.009) if morning_breeze else rng.randf_range(-0.016, -0.004)
		mote.sway_amp_px = rng.randf_range(7.0, 16.0) if morning_breeze else rng.randf_range(5.0, 11.0)
		mote.sway_freq = rng.randf_range(0.38, 0.82)
		mote.phase = float(mote_idx) * 0.73 + rng.randf_range(0.0, TAU)
		mote.radius_px = rng.randf_range(2.2, 5.2)
		mote.base_alpha = rng.randf_range(0.055, 0.132)
		_dust_motes.append(mote)


func _ensure_resources_and_nodes() -> void:
	if _additive_material == null:
		_additive_material = CanvasItemMaterial.new()
		_additive_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_additive_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		material = _additive_material

	if _radial_glow_tex == null:
		_radial_glow_tex = _create_soft_radial_texture(128, false)

	if _outage_pool_tex == null:
		_outage_pool_tex = _create_soft_radial_texture(256, true)

	if _headlight_band_tex == null:
		_headlight_band_tex = _create_headlight_band_texture(128, 32)

	if _curtain_strip_tex == null:
		_curtain_strip_tex = _create_curtain_strip_texture(64, 64)

	if _sensor_glow_sprite == null or not is_instance_valid(_sensor_glow_sprite):
		var existing_sensor: Node = get_node_or_null("SensorLightGlow")
		if existing_sensor is Sprite2D:
			_sensor_glow_sprite = existing_sensor
		else:
			_sensor_glow_sprite = Sprite2D.new()
			_sensor_glow_sprite.name = "SensorLightGlow"
			_sensor_glow_sprite.centered = true
			add_child(_sensor_glow_sprite)
		_sensor_glow_sprite.texture = _radial_glow_tex
		_sensor_glow_sprite.material = _additive_material
		_sensor_glow_sprite.visible = false

	if _outage_glow_sprite == null or not is_instance_valid(_outage_glow_sprite):
		var existing_outage: Node = get_node_or_null("OutageFlashlightGlow")
		if existing_outage is Sprite2D:
			_outage_glow_sprite = existing_outage
		else:
			_outage_glow_sprite = Sprite2D.new()
			_outage_glow_sprite.name = "OutageFlashlightGlow"
			_outage_glow_sprite.centered = true
			add_child(_outage_glow_sprite)
		_outage_glow_sprite.texture = _outage_pool_tex
		_outage_glow_sprite.material = _additive_material
		_outage_glow_sprite.visible = false


static func _rect_edge_fade(norm_u: float, norm_v: float, margin: float) -> float:
	var fade_u: float = smoothstep(0.0, margin, norm_u) * (1.0 - smoothstep(1.0 - margin, 1.0, norm_u))
	var fade_v: float = smoothstep(0.0, margin, norm_v) * (1.0 - smoothstep(1.0 - margin, 1.0, norm_v))
	return fade_u * fade_v


static func _create_soft_radial_texture(size_px: int, with_warm_core: bool) -> ImageTexture:
	var img: Image = Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var half: float = float(size_px) * 0.5
	for pixel_y: int in range(size_px):
		var delta_y: float = (float(pixel_y) + 0.5 - half) / half
		for pixel_x: int in range(size_px):
			var delta_x: float = (float(pixel_x) + 0.5 - half) / half
			var dist: float = sqrt(delta_x * delta_x + delta_y * delta_y)
			var linear_falloff: float = clampf(1.0 - dist, 0.0, 1.0)
			var smooth_halo: float = linear_falloff * linear_falloff * (3.0 - 2.0 * linear_falloff)
			var alpha_val: float = smooth_halo
			if with_warm_core:
				var candle_core: float = pow(linear_falloff, 2.6)
				alpha_val = clampf(smooth_halo * 0.72 + candle_core * 0.28, 0.0, 1.0)
			img.set_pixel(pixel_x, pixel_y, Color(1.0, 1.0, 1.0, alpha_val))
	return ImageTexture.create_from_image(img)


static func _create_headlight_band_texture(width_px: int, height_px: int) -> ImageTexture:
	var img: Image = Image.create(width_px, height_px, false, Image.FORMAT_RGBA8)
	for pixel_y: int in range(height_px):
		var norm_v: float = (float(pixel_y) + 0.5) / float(height_px)
		var vert_fade: float = smoothstep(0.0, 0.22, norm_v) * (1.0 - smoothstep(0.78, 1.0, norm_v))
		for pixel_x: int in range(width_px):
			var norm_u: float = (float(pixel_x) + 0.5) / float(width_px)
			var centered: float = (norm_u - 0.5) * 2.0
			var gauss: float = exp(-centered * centered * 3.8)
			var edge_guard: float = smoothstep(0.0, 0.14, norm_u) * (1.0 - smoothstep(0.86, 1.0, norm_u))
			var alpha_val: float = clampf(gauss * vert_fade * edge_guard, 0.0, 1.0)
			img.set_pixel(pixel_x, pixel_y, Color(1.0, 1.0, 1.0, alpha_val))
	return ImageTexture.create_from_image(img)


static func _create_curtain_strip_texture(width_px: int, height_px: int) -> ImageTexture:
	var img: Image = Image.create(width_px, height_px, false, Image.FORMAT_RGBA8)
	for pixel_y: int in range(height_px):
		var norm_v: float = (float(pixel_y) + 0.5) / float(height_px)
		var vert_fade: float = smoothstep(0.0, 0.14, norm_v) * (1.0 - smoothstep(0.74, 1.0, norm_v))
		for pixel_x: int in range(width_px):
			var norm_u: float = (float(pixel_x) + 0.5) / float(width_px)
			var horiz_bell: float = pow(sin(norm_u * PI), 1.8)
			var linen_pleats: float = 0.72 + 0.28 * sin(norm_u * PI * 3.0)
			var alpha_val: float = clampf(horiz_bell * linen_pleats * vert_fade, 0.0, 1.0)
			img.set_pixel(pixel_x, pixel_y, Color(1.0, 1.0, 1.0, alpha_val))
	return ImageTexture.create_from_image(img)
