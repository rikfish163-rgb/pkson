class_name LightingDirector
extends Node2D

## Single Lighting & Atmosphere Mood Authority for 《给明天留一份》.
## Drives the warm Chinese-realism color progression:
##   Rain Slate-Blue -> Convenience Warm Glow -> Amber Desk Lamp -> Honey Dusk -> Golden Morning.
## Hard invariant: CanvasModulate NEVER drops below RGB 0.80 (zero dark black voids).
## Writes calibrated uniforms into cinema_warm_grade, sunbeam_dust_25d, rain_window_25d,
## condensation_wipe, and warm_steam_rise.

signal mood_changed(mood: NarrativeTypes.LightingMood)

enum DeskLight { MAINS, OUTAGE, EMERGENCY, FLASHLIGHT, CANDLE, PHONE }

const MIN_MODULATE_CHANNEL: float = 0.80
const MAX_VIGNETTE_STRENGTH: float = 0.16
const MAX_GRAIN_AMOUNT: float = 0.012
const MAX_WARM_LIFT: float = 0.08
const MAX_BEAM_STRENGTH: float = 0.35

# The apartment plate already contains the bright shade, wall spill and desk reflection.
# Work in plate UVs so the light stays on the painting through camera moves.
const DESK_OUTAGE_SHADER: String = """
shader_type canvas_item;

uniform vec2 local_light_origin = vec2(0.0);
uniform vec2 local_light_extent = vec2(1.0);
uniform vec3 local_light_gain = vec3(0.0);

void fragment() {
	vec2 lamp_offset = (UV - vec2(0.635, 0.38)) / vec2(0.33, 0.66);
	float spill = 1.0 - smoothstep(0.02, 1.0, dot(lamp_offset, lamp_offset));
	spill *= smoothstep(0.425, 0.54, UV.x);
	float luminance = dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 unlit = mix(COLOR.rgb, luminance * vec3(0.85, 0.91, 1.0), 0.45);
	float dimming = min(0.90, 0.32 + 0.26 / max(luminance, 0.01));
	vec2 light_offset = (UV - local_light_origin) / local_light_extent;
	float local_light = 1.0 - smoothstep(0.0, 1.0, dot(light_offset, light_offset));
	COLOR.rgb = mix(COLOR.rgb, unlit * dimming, spill);
	COLOR.rgb += local_light_gain * local_light * (0.35 + luminance * 0.65);
}
"""

var _current_mood: NarrativeTypes.LightingMood = NarrativeTypes.LightingMood.RAIN_NIGHT
var _reduced_motion: bool = false
var _grade_enabled: bool = true
var _lamp_warmth_step: int = 1 # 0=low, 1=mid, 2=high (never blacks out)
var _desk_light: DeskLight = DeskLight.MAINS

var _ambient_modulate: CanvasModulate = null
var _lamp_glow_sprite: Sprite2D = null
var _sunbeam_node: CanvasItem = null
var _desk_plate: Sprite2D = null
var _desk_outage_material: ShaderMaterial = null

var _grade_material: ShaderMaterial = null
var _sunbeam_material: ShaderMaterial = null
var _rain_material: ShaderMaterial = null
var _condensation_material: ShaderMaterial = null
var _steam_materials: Array[ShaderMaterial] = []

var _active_tween: Tween = null
var _live_lamp_pulse_mult: float = 1.0
var _live_beam_pulse_mult: float = 1.0

# Current interpolated scalar/color look state for seamless mood crossfades.
var _cur_modulate: Color = Color(0.88, 0.92, 0.97, 1.0)
var _cur_lamp_color: Color = Color(0.95, 0.75, 0.45, 0.22)
var _cur_grade_tint: Color = Color(0.36, 0.41, 0.48, 1.0)
var _cur_vignette: float = 0.09
var _cur_grain: float = 0.008
var _cur_warm_lift: float = 0.025
var _cur_exposure: float = 1.0
var _cur_rain: float = 0.72
var _cur_fog: float = 0.45
var _cur_steam: float = 0.42
var _cur_beam_strength: float = 0.0
var _cur_beam_tint: Color = Color(1.0, 0.89, 0.72, 1.0)
var _cur_dust_amount: float = 0.10
var _cur_light_phase: int = 0


func _ready() -> void:
	_ensure_rig_nodes()
	apply_look(_current_mood, {}, 0.0)


func bind_shader_targets(
	grade_mat: ShaderMaterial,
	sunbeam_mat: ShaderMaterial,
	rain_mat: ShaderMaterial,
	condensation_mat: ShaderMaterial,
	steam_mats: Array[ShaderMaterial],
	sunbeam_item: CanvasItem = null
) -> void:
	_grade_material = grade_mat
	_sunbeam_material = sunbeam_mat
	_rain_material = rain_mat
	_condensation_material = condensation_mat
	_steam_materials = steam_mats.duplicate()
	if sunbeam_item != null:
		_sunbeam_node = sunbeam_item
	_push_all_uniforms()


func configure_lamp_glow(screen_pos: Vector2, radius_px: float = 340.0) -> void:
	_ensure_rig_nodes()
	if _lamp_glow_sprite == null:
		return
	_lamp_glow_sprite.position = screen_pos
	var tex_size: float = 256.0
	var scale_factor: float = clampf((radius_px * 2.0) / tex_size, 0.5, 4.5)
	_lamp_glow_sprite.scale = Vector2(scale_factor, scale_factor)


func bind_desk_plate(plate: Sprite2D, light: DeskLight) -> void:
	if _desk_plate != null:
		_desk_plate.material = null
	_desk_plate = plate
	set_desk_light(light)


func set_desk_light(light: DeskLight) -> void:
	_desk_light = light
	if _desk_plate != null:
		if is_desk_powered():
			_desk_plate.material = null
		else:
			_apply_desk_outage_material()
	_push_light_sources()


func is_desk_powered() -> bool:
	return _desk_light == DeskLight.MAINS


func apply_look(
	mood: NarrativeTypes.LightingMood,
	parameters: Dictionary = {},
	duration_sec: float = 0.75
) -> void:
	_ensure_rig_nodes()
	_current_mood = mood
	var target: Dictionary[String, Variant] = _preset_for_mood(mood)

	# Allow scene/beat overrides while keeping every value inside hard visual-gate bounds.
	for raw_key: Variant in parameters.keys():
		var key: String = String(raw_key)
		target[key] = parameters[raw_key]

	var target_modulate: Color = _clamp_safe_modulate(_dict_color(target, "canvas_modulate", _cur_modulate))
	var target_lamp: Color = _dict_color(target, "lamp_glow_color", _cur_lamp_color)
	target_lamp.a = clampf(target_lamp.a * _lamp_step_multiplier(), 0.0, 0.40)

	var target_grade_tint: Color = _dict_color(target, "grade_warm_tint", _cur_grade_tint)
	var target_vignette: float = clampf(_dict_float(target, "vignette_strength", _cur_vignette), 0.0, MAX_VIGNETTE_STRENGTH)
	var target_grain: float = clampf(_dict_float(target, "grain_amount", _cur_grain), 0.0, MAX_GRAIN_AMOUNT)
	var target_warm_lift: float = clampf(_dict_float(target, "warm_lift", _cur_warm_lift), 0.0, MAX_WARM_LIFT)
	var target_exposure: float = clampf(_dict_float(target, "exposure", _cur_exposure), 0.92, 1.08)
	var target_rain: float = clampf(_dict_float(target, "rain_amount", _cur_rain), 0.0, 1.0)
	var target_fog: float = clampf(_dict_float(target, "fog_amount", _cur_fog), 0.0, 1.0)
	var target_steam: float = clampf(_dict_float(target, "steam_amount", _cur_steam), 0.0, 1.0)
	var target_beam: float = clampf(_dict_float(target, "beam_strength", _cur_beam_strength), 0.0, MAX_BEAM_STRENGTH)
	var target_beam_tint: Color = _dict_color(target, "beam_tint", _cur_beam_tint)
	var target_dust: float = clampf(_dict_float(target, "dust_amount", _cur_dust_amount), 0.0, 1.0)
	var target_phase: int = clampi(_dict_int(target, "light_phase", int(mood)), 0, 4)

	_kill_tween()
	_cur_light_phase = target_phase

	var effective_duration: float = 0.0 if (_reduced_motion or not is_inside_tree()) else maxf(duration_sec, 0.0)
	if effective_duration <= 0.01:
		_cur_modulate = target_modulate
		_cur_lamp_color = target_lamp
		_cur_grade_tint = target_grade_tint
		_cur_vignette = target_vignette
		_cur_grain = target_grain
		_cur_warm_lift = target_warm_lift
		_cur_exposure = target_exposure
		_cur_rain = target_rain
		_cur_fog = target_fog
		_cur_steam = target_steam
		_cur_beam_strength = target_beam
		_cur_beam_tint = target_beam_tint
		_cur_dust_amount = target_dust
		_push_all_uniforms()
		mood_changed.emit(_current_mood)
		return

	var start_modulate: Color = _cur_modulate
	var start_lamp: Color = _cur_lamp_color
	var start_grade_tint: Color = _cur_grade_tint
	var start_vignette: float = _cur_vignette
	var start_grain: float = _cur_grain
	var start_warm_lift: float = _cur_warm_lift
	var start_exposure: float = _cur_exposure
	var start_rain: float = _cur_rain
	var start_fog: float = _cur_fog
	var start_steam: float = _cur_steam
	var start_beam: float = _cur_beam_strength
	var start_beam_tint: Color = _cur_beam_tint
	var start_dust: float = _cur_dust_amount

	_active_tween = create_tween()
	_active_tween.set_trans(Tween.TRANS_SINE)
	_active_tween.set_ease(Tween.EASE_IN_OUT)
	_active_tween.tween_method(
		func(weight: float) -> void:
			_cur_modulate = start_modulate.lerp(target_modulate, weight)
			_cur_lamp_color = start_lamp.lerp(target_lamp, weight)
			_cur_grade_tint = start_grade_tint.lerp(target_grade_tint, weight)
			_cur_vignette = lerpf(start_vignette, target_vignette, weight)
			_cur_grain = lerpf(start_grain, target_grain, weight)
			_cur_warm_lift = lerpf(start_warm_lift, target_warm_lift, weight)
			_cur_exposure = lerpf(start_exposure, target_exposure, weight)
			_cur_rain = lerpf(start_rain, target_rain, weight)
			_cur_fog = lerpf(start_fog, target_fog, weight)
			_cur_steam = lerpf(start_steam, target_steam, weight)
			_cur_beam_strength = lerpf(start_beam, target_beam, weight)
			_cur_beam_tint = start_beam_tint.lerp(target_beam_tint, weight)
			_cur_dust_amount = lerpf(start_dust, target_dust, weight)
			_push_all_uniforms(),
		0.0,
		1.0,
		effective_duration
	)
	mood_changed.emit(_current_mood)


func apply_mood_by_name(
	mood_name: StringName,
	parameters: Dictionary = {},
	duration_sec: float = 0.75
) -> void:
	apply_look(resolve_mood_name(mood_name), parameters, duration_sec)


func set_lamp_warmth_step(step: int, duration_sec: float = 0.35) -> void:
	# Three gentle desk-lamp levels (0=low, 1=mid, 2=high); never turns the scene into a black void.
	_lamp_warmth_step = clampi(step, 0, 2)
	var warmth_lift: float = 0.032 + float(_lamp_warmth_step) * 0.014
	var exposure_val: float = 0.99 + float(_lamp_warmth_step) * 0.025
	apply_look(
		_current_mood,
		{
			"warm_lift": warmth_lift,
			"exposure": exposure_val,
		},
		duration_sec
	)


func cycle_lamp_warmth_step(duration_sec: float = 0.35) -> int:
	var next_step: int = (_lamp_warmth_step + 1) % 3
	set_lamp_warmth_step(next_step, duration_sec)
	return next_step


func set_steam_override(amount: float) -> void:
	_cur_steam = clampf(amount, 0.0, 1.0)
	for mat: ShaderMaterial in _steam_materials:
		if mat != null:
			mat.set_shader_parameter(&"steam_amount", _cur_steam)


func set_rain_override(rain_amount: float, fog_amount: float = -1.0) -> void:
	_cur_rain = clampf(rain_amount, 0.0, 1.0)
	if fog_amount >= 0.0:
		_cur_fog = clampf(fog_amount, 0.0, 1.0)
	_push_weather_uniforms()


func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled
	if _reduced_motion:
		_live_lamp_pulse_mult = 1.0
		_live_beam_pulse_mult = 1.0
	_push_all_uniforms()


## Non-destructive live atmosphere multiplier (e.g. gentle lamp breath or dusk cloud drift).
## Strictly bounded so mood luminance never drops into a dark void or oversaturates.
func set_live_atmosphere_pulse(lamp_mult: float, beam_mult: float = 1.0) -> void:
	_live_lamp_pulse_mult = 1.0 if _reduced_motion else clampf(lamp_mult, 0.85, 1.15)
	_live_beam_pulse_mult = 1.0 if _reduced_motion else clampf(beam_mult, 0.88, 1.12)
	_push_light_sources()


func set_grade_enabled(enabled: bool) -> void:
	_grade_enabled = enabled
	if _grade_material != null:
		_grade_material.set_shader_parameter(&"grade_enabled", _grade_enabled)


func get_current_mood() -> NarrativeTypes.LightingMood:
	return _current_mood


func get_current_modulate() -> Color:
	return _cur_modulate


func get_mood_preset(mood: NarrativeTypes.LightingMood) -> Dictionary[String, Variant]:
	return _preset_for_mood(mood)


func prepare_shutdown() -> void:
	_kill_tween()
	_steam_materials.clear()


static func resolve_mood_name(mood_name: StringName) -> NarrativeTypes.LightingMood:
	var key: String = String(mood_name).to_lower().strip_edges()
	match key:
		"rain_night", "rain_slate_blue", "rain", "night", "outage":
			return NarrativeTypes.LightingMood.RAIN_NIGHT
		"convenience_neon", "store", "commute_store":
			return NarrativeTypes.LightingMood.CONVENIENCE_NEON
		"warm_lamp", "amber_desk_lamp", "amber_lamp", "desk_lamp", "lamp":
			return NarrativeTypes.LightingMood.WARM_LAMP
		"steam_dusk", "honey_dusk", "dusk", "tangerine_dusk", "kitchen_dusk":
			return NarrativeTypes.LightingMood.STEAM_DUSK
		"morning_sun", "golden_morning", "morning", "dawn", "finale":
			return NarrativeTypes.LightingMood.MORNING_SUN
		_:
			return NarrativeTypes.LightingMood.WARM_LAMP


func _preset_for_mood(mood: NarrativeTypes.LightingMood) -> Dictionary[String, Variant]:
	match mood:
		NarrativeTypes.LightingMood.RAIN_NIGHT:
			# Mood 1: Rain Slate-Blue (cool breathable rain + distant warm amber window pools)
			return {
				"canvas_modulate": Color(0.88, 0.92, 0.97, 1.0),
				"lamp_glow_color": Color(0.95, 0.75, 0.45, 0.22),
				"grade_warm_tint": Color(0.36, 0.41, 0.48, 1.0),
				"vignette_strength": 0.09,
				"grain_amount": 0.008,
				"warm_lift": 0.025,
				"exposure": 1.00,
				"rain_amount": 0.72,
				"fog_amount": 0.45,
				"steam_amount": 0.42,
				"beam_strength": 0.0,
				"beam_tint": Color(0.84, 0.90, 0.96, 1.0),
				"dust_amount": 0.10,
				"light_phase": 0,
			}
		NarrativeTypes.LightingMood.CONVENIENCE_NEON:
			# Mood 1b: Late-night rain glass + 2900K food-warmer glow & 3500K store warmth
			return {
				"canvas_modulate": Color(0.93, 0.94, 0.96, 1.0),
				"lamp_glow_color": Color(1.0, 0.82, 0.54, 0.26),
				"grade_warm_tint": Color(0.39, 0.40, 0.43, 1.0),
				"vignette_strength": 0.08,
				"grain_amount": 0.008,
				"warm_lift": 0.032,
				"exposure": 1.02,
				"rain_amount": 0.68,
				"fog_amount": 0.78,
				"steam_amount": 0.48,
				"beam_strength": 0.0,
				"beam_tint": Color(0.97, 0.83, 0.59, 1.0),
				"dust_amount": 0.12,
				"light_phase": 1,
			}
		NarrativeTypes.LightingMood.WARM_LAMP:
			# Mood 2: Amber Desk Lamp (2700K desk cone balanced by cool aluminum rain window)
			return {
				"canvas_modulate": Color(0.98, 0.94, 0.89, 1.0),
				"lamp_glow_color": Color(0.95, 0.75, 0.45, 0.30),
				"grade_warm_tint": Color(0.45, 0.36, 0.28, 1.0),
				"vignette_strength": 0.08,
				"grain_amount": 0.008,
				"warm_lift": 0.045,
				"exposure": 1.02,
				"rain_amount": 0.48,
				"fog_amount": 0.36,
				"steam_amount": 0.50,
				"beam_strength": 0.06,
				"beam_tint": Color(0.95, 0.75, 0.45, 1.0),
				"dust_amount": 0.28,
				"light_phase": 2,
			}
		NarrativeTypes.LightingMood.STEAM_DUSK:
			# Mood 3: Honey Dusk (tangerine sunset doorway + warm range-hood kitchen corner)
			return {
				"canvas_modulate": Color(1.0, 0.95, 0.88, 1.0),
				"lamp_glow_color": Color(1.0, 0.82, 0.54, 0.28),
				"grade_warm_tint": Color(0.50, 0.38, 0.27, 1.0),
				"vignette_strength": 0.07,
				"grain_amount": 0.007,
				"warm_lift": 0.055,
				"exposure": 1.03,
				"rain_amount": 0.0,
				"fog_amount": 0.0,
				"steam_amount": 0.52,
				"beam_strength": 0.14,
				"beam_tint": Color(0.96, 0.78, 0.49, 1.0),
				"dust_amount": 0.34,
				"light_phase": 3,
			}
		NarrativeTypes.LightingMood.MORNING_SUN:
			# Mood 4: Golden Morning (clear open window, cotton sheet glow, hopeful sunlit wood)
			return {
				"canvas_modulate": Color(1.0, 0.99, 0.96, 1.0),
				"lamp_glow_color": Color(0.97, 0.85, 0.63, 0.18),
				"grade_warm_tint": Color(0.46, 0.41, 0.34, 1.0),
				"vignette_strength": 0.05,
				"grain_amount": 0.006,
				"warm_lift": 0.040,
				"exposure": 1.04,
				"rain_amount": 0.0,
				"fog_amount": 0.0,
				"steam_amount": 0.38,
				"beam_strength": 0.18,
				"beam_tint": Color(1.0, 0.94, 0.79, 1.0),
				"dust_amount": 0.40,
				"light_phase": 4,
			}
		_:
			return _preset_for_mood(NarrativeTypes.LightingMood.WARM_LAMP)


func _ensure_rig_nodes() -> void:
	if _ambient_modulate == null or not is_instance_valid(_ambient_modulate):
		var existing_mod: Node = get_node_or_null("AmbientTint")
		if existing_mod is CanvasModulate:
			_ambient_modulate = existing_mod
		else:
			_ambient_modulate = CanvasModulate.new()
			_ambient_modulate.name = "AmbientTint"
			add_child(_ambient_modulate)

	if _lamp_glow_sprite == null or not is_instance_valid(_lamp_glow_sprite):
		var existing_lamp: Node = get_node_or_null("LampGlow")
		if existing_lamp is Sprite2D:
			_lamp_glow_sprite = existing_lamp
		else:
			_lamp_glow_sprite = Sprite2D.new()
			_lamp_glow_sprite.name = "LampGlow"
			_lamp_glow_sprite.centered = true
			_lamp_glow_sprite.position = Vector2(880.0, 340.0)
			_lamp_glow_sprite.texture = _create_soft_radial_glow_texture(256)
			_lamp_glow_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			var add_mat := CanvasItemMaterial.new()
			add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			add_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
			_lamp_glow_sprite.material = add_mat
			add_child(_lamp_glow_sprite)


func _apply_desk_outage_material() -> void:
	if _desk_outage_material == null:
		var shader := Shader.new()
		shader.code = DESK_OUTAGE_SHADER
		_desk_outage_material = ShaderMaterial.new()
		_desk_outage_material.shader = shader

	var origin: Vector2 = Vector2.ZERO
	var extent: Vector2 = Vector2.ONE
	var gain: Vector3 = Vector3.ZERO
	match _desk_light:
		DeskLight.EMERGENCY:
			origin = Vector2(0.99, 0.73)
			extent = Vector2(0.15, 0.18)
			gain = Vector3(0.10, 0.065, 0.028)
		DeskLight.FLASHLIGHT:
			origin = Vector2(0.61, 0.72)
			extent = Vector2(0.26, 0.10)
			gain = Vector3(0.27, 0.25, 0.20)
		DeskLight.CANDLE:
			origin = Vector2(0.77, 0.69)
			extent = Vector2(0.12, 0.18)
			gain = Vector3(0.28, 0.15, 0.048)
		DeskLight.PHONE:
			origin = Vector2(0.52, 0.71)
			extent = Vector2(0.085, 0.11)
			gain = Vector3(0.11, 0.20, 0.28)
	_desk_outage_material.set_shader_parameter(&"local_light_origin", origin)
	_desk_outage_material.set_shader_parameter(&"local_light_extent", extent)
	_desk_outage_material.set_shader_parameter(&"local_light_gain", gain)
	_desk_plate.material = _desk_outage_material


func _push_light_sources() -> void:
	var powered: bool = is_desk_powered()
	if _lamp_glow_sprite != null and is_instance_valid(_lamp_glow_sprite):
		var pulsed_lamp: Color = _cur_lamp_color
		pulsed_lamp.a = clampf(_cur_lamp_color.a * _live_lamp_pulse_mult, 0.0, 0.40)
		_lamp_glow_sprite.modulate = pulsed_lamp
		_lamp_glow_sprite.visible = powered and pulsed_lamp.a > 0.005
	if _sunbeam_material != null:
		var pulsed_beam: float = clampf(_cur_beam_strength * _live_beam_pulse_mult, 0.0, MAX_BEAM_STRENGTH)
		_sunbeam_material.set_shader_parameter(&"beam_strength", pulsed_beam)
	if _sunbeam_node != null and is_instance_valid(_sunbeam_node):
		_sunbeam_node.visible = powered and _cur_beam_strength > 0.005


func _push_all_uniforms() -> void:
	if _ambient_modulate != null and is_instance_valid(_ambient_modulate):
		_ambient_modulate.color = _clamp_safe_modulate(_cur_modulate)
	_push_light_sources()

	if _grade_material != null:
		_grade_material.set_shader_parameter(&"vignette_strength", _cur_vignette)
		_grade_material.set_shader_parameter(&"grain_amount", _cur_grain)
		_grade_material.set_shader_parameter(&"warm_lift", _cur_warm_lift)
		_grade_material.set_shader_parameter(&"warm_tint", _cur_grade_tint)
		_grade_material.set_shader_parameter(&"exposure", _cur_exposure)
		_grade_material.set_shader_parameter(&"reduced_motion", _reduced_motion)
		_grade_material.set_shader_parameter(&"grade_enabled", _grade_enabled)

	if _sunbeam_material != null:
		_sunbeam_material.set_shader_parameter(&"beam_tint", _cur_beam_tint)
		_sunbeam_material.set_shader_parameter(&"dust_amount", _cur_dust_amount)
		_sunbeam_material.set_shader_parameter(&"light_phase", _cur_light_phase)
		_sunbeam_material.set_shader_parameter(&"reduced_motion", _reduced_motion)

	_push_weather_uniforms()

	for mat: ShaderMaterial in _steam_materials:
		if mat != null:
			mat.set_shader_parameter(&"steam_amount", _cur_steam)
			mat.set_shader_parameter(&"reduced_motion", _reduced_motion)


func _push_weather_uniforms() -> void:
	if _rain_material != null:
		_rain_material.set_shader_parameter(&"rain_amount", _cur_rain)
		_rain_material.set_shader_parameter(&"fog_amount", clampf(_cur_fog * 0.4, 0.0, 0.35))
		_rain_material.set_shader_parameter(&"reduced_motion", _reduced_motion)

	if _condensation_material != null:
		_condensation_material.set_shader_parameter(&"fog_amount", _cur_fog)
		_condensation_material.set_shader_parameter(&"rain_amount", _cur_rain)
		_condensation_material.set_shader_parameter(&"reduced_motion", _reduced_motion)


func _lamp_step_multiplier() -> float:
	match _lamp_warmth_step:
		0:
			return 0.78
		2:
			return 1.20
		_:
			return 1.0


func _clamp_safe_modulate(col: Color) -> Color:
	return Color(
		clampf(col.r, MIN_MODULATE_CHANNEL, 1.05),
		clampf(col.g, MIN_MODULATE_CHANNEL, 1.05),
		clampf(col.b, MIN_MODULATE_CHANNEL, 1.05),
		1.0
	)


func _kill_tween() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null


static func _dict_color(dict: Dictionary[String, Variant], key: String, fallback: Color) -> Color:
	var val: Variant = dict.get(key, fallback)
	if val is Color:
		return val
	return fallback


static func _dict_float(dict: Dictionary[String, Variant], key: String, fallback: float) -> float:
	var val: Variant = dict.get(key, fallback)
	if val is float or val is int:
		return float(val)
	return fallback


static func _dict_int(dict: Dictionary[String, Variant], key: String, fallback: int) -> int:
	var val: Variant = dict.get(key, fallback)
	if val is int or val is float:
		return int(val)
	return fallback


static func _create_soft_radial_glow_texture(size_px: int) -> ImageTexture:
	var img: Image = Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var half: float = float(size_px) * 0.5
	for y: int in range(size_px):
		var dy: float = (float(y) + 0.5 - half) / half
		for x: int in range(size_px):
			var dx: float = (float(x) + 0.5 - half) / half
			var dist: float = sqrt(dx * dx + dy * dy)
			var falloff: float = clampf(1.0 - dist, 0.0, 1.0)
			falloff = falloff * falloff * (3.0 - 2.0 * falloff)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, falloff))
	return ImageTexture.create_from_image(img)
