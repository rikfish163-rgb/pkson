class_name SceneStage25D
extends Node2D

## 2.5D Painterly-Realist Chinese Scene Stage for 《给明天留一份》.
## - Loads scene art gracefully from res://assets/scenes/ (or res://assets/cinema/):
##   supports BOTH 4-layer parallax plates (00_far..03_foreground + optional scene_layers.json)
##   AND single high-res 16:9 key plates (<stage_id>.png).
## - Owns ParallaxCamera25D (4-group sway, camera cues, gesture freeze, 5% overscan),
##   LightingDirector (Rain Slate-Blue -> Amber Desk Lamp -> Honey Dusk -> Golden Morning),
##   and live SceneAtmospherePresets per-scene motion (rain-window reflection pulse,
##   amber desk-lamp cone, hallway sensor light, honey sunset shafts, morning curtain/dust drift).
## - Wires all 6 CanvasItem shaders in res://shaders/ within strict compatibility budgets:
##   * rain_window_25d.gdshader    (local rect, 0 screen reads)
##   * condensation_wipe.gdshader  (sole screen reader, behind 1 RECT BackBufferCopy)
##   * warm_steam_rise.gdshader    (<= 2 local sprites, <= 160x256 px)
##   * sunbeam_dust_25d.gdshader   (<= 1 authored diagonal beam)
##   * diegetic_warm_rim.gdshader  (single focused prop rim helper)
##   * cinema_warm_grade.gdshader  (CanvasLayer 10, mouse_filter=IGNORE, below UI layer 30)
## - Seamless crossfade transitions via one static outgoing frame snapshot (zero hard cuts,
##   zero dual live SubViewports).

signal prop_ready(prop_id: StringName, hit_area: Area2D, visual: CanvasItem)
signal transition_finished()
signal stage_loaded(stage_id: StringName)
signal atmosphere_preset_applied(stage_id: StringName, mood: NarrativeTypes.LightingMood)

const DESIGN_SIZE: Vector2 = Vector2(1280.0, 720.0)
const DESIGN_CENTER: Vector2 = Vector2(640.0, 360.0)
const OVERSCAN_SCALE: float = ParallaxCamera25D.OVERSCAN_SCALE
const MAX_PROP_HALO_ALPHA: float = 0.28

const SCENE_ASSETS_ROOT: String = "res://assets/scenes"
const CINEMA_ASSETS_ROOT: String = "res://assets/cinema"
const PROPS_ASSETS_ROOT: String = "res://assets/props"

const SHADER_RAIN_WINDOW: String = "res://shaders/rain_window_25d.gdshader"
const SHADER_CONDENSATION: String = "res://shaders/condensation_wipe.gdshader"
const SHADER_WARM_STEAM: String = "res://shaders/warm_steam_rise.gdshader"
const SHADER_SUNBEAM_DUST: String = "res://shaders/sunbeam_dust_25d.gdshader"
const SHADER_DIEGETIC_RIM: String = "res://shaders/diegetic_warm_rim.gdshader"
const SHADER_CINEMA_GRADE: String = "res://shaders/cinema_warm_grade.gdshader"

const STAGE_TITLE: StringName = SceneAtmospherePresets.STAGE_TITLE
const STAGE_COMMUTE_STORE: StringName = SceneAtmospherePresets.STAGE_COMMUTE_STORE
const STAGE_NIGHT_DESK: StringName = SceneAtmospherePresets.STAGE_NIGHT_DESK
const STAGE_HALLWAY_AWNING: StringName = SceneAtmospherePresets.STAGE_HALLWAY_AWNING
const STAGE_DUSK_KITCHEN: StringName = SceneAtmospherePresets.STAGE_DUSK_KITCHEN
const STAGE_MORNING_WINDOW: StringName = SceneAtmospherePresets.STAGE_MORNING_WINDOW
const STAGE_RAINY_BALCONY: StringName = SceneAtmospherePresets.STAGE_RAINY_BALCONY
const STAGE_ALLEY_PARCEL: StringName = SceneAtmospherePresets.STAGE_ALLEY_PARCEL
const STAGE_MIDNIGHT_KITCHEN: StringName = SceneAtmospherePresets.STAGE_MIDNIGHT_KITCHEN
const STAGE_KEEPSAKE_WORKBENCH: StringName = SceneAtmospherePresets.STAGE_KEEPSAKE_WORKBENCH

const DESK_LIGHT_CUES: Dictionary[String, LightingDirector.DeskLight] = {
	"lights_die": LightingDirector.DeskLight.OUTAGE,
	"emerg_amber": LightingDirector.DeskLight.EMERGENCY,
	"power_back": LightingDirector.DeskLight.MAINS,
}

const CANONICAL_STAGE_IDS: Array[StringName] = [
	STAGE_TITLE,
	STAGE_COMMUTE_STORE,
	STAGE_NIGHT_DESK,
	STAGE_HALLWAY_AWNING,
	STAGE_DUSK_KITCHEN,
	STAGE_MORNING_WINDOW,
]

const V10_EXTRA_STAGE_IDS: Array[StringName] = [
	STAGE_RAINY_BALCONY,
	STAGE_ALLEY_PARCEL,
	STAGE_MIDNIGHT_KITCHEN,
	STAGE_KEEPSAKE_WORKBENCH,
]

const ALL_STAGE_IDS: Array[StringName] = [
	STAGE_TITLE,
	STAGE_COMMUTE_STORE,
	STAGE_NIGHT_DESK,
	STAGE_HALLWAY_AWNING,
	STAGE_DUSK_KITCHEN,
	STAGE_MORNING_WINDOW,
	STAGE_RAINY_BALCONY,
	STAGE_ALLEY_PARCEL,
	STAGE_MIDNIGHT_KITCHEN,
	STAGE_KEEPSAKE_WORKBENCH,
]

@export_range(0.15, 2.0, 0.05) var default_transition_sec: float = 0.85
@export_range(0.05, 0.6, 0.05) var reduced_motion_transition_sec: float = 0.25

var _camera_rig: ParallaxCamera25D = null
var _lighting_director: LightingDirector = null
var _art_root: Node2D = null

var _far_plate: Sprite2D = null
var _mid_plate: Sprite2D = null
var _hero_plate: Sprite2D = null
var _hero_root: Node2D = null
var _local_atmosphere: Node2D = null
var _foreground_plate: Sprite2D = null

var _glass_weather_root: Node2D = null
var _rain_overlay: TextureRect = null
var _back_buffer_copy: BackBufferCopy = null
var _condensation_glass: TextureRect = null
var _sunbeam_rect: TextureRect = null
var _secondary_glow_sprite: Sprite2D = null

var _transition_layer: CanvasLayer = null
var _transition_snapshot_rect: TextureRect = null
var _cinema_grade_layer: CanvasLayer = null
var _grade_rect: ColorRect = null

var _steam_emitters: Array[Sprite2D] = []
var _steam_materials: Array[ShaderMaterial] = []
var _rain_material: ShaderMaterial = null
var _condensation_material: ShaderMaterial = null
var _sunbeam_material: ShaderMaterial = null
var _grade_material: ShaderMaterial = null
var _rim_shader: Shader = null

var _white_tex: ImageTexture = null
var _steam_noise_tex: ImageTexture = null
var _default_beam_mask_tex: ImageTexture = null
var _default_glass_mask_tex: ImageTexture = null
var _default_wipe_mask_tex: ImageTexture = null
var _default_rim_mask_tex: ImageTexture = null
var _soft_glow_tex: ImageTexture = null

var _current_stage_id: StringName = &""
var _active_preset: Dictionary[String, Variant] = {}
var _active_secondary_base_pos: Vector2 = Vector2(640.0, 360.0)
var _active_secondary_base_color: Color = Color(1.0, 1.0, 1.0, 0.0)
var _active_steam_base_amount: float = 0.45
var _atmosphere_elapsed_sec: float = 0.0

var _is_four_layer_mode: bool = false
var _reduced_motion: bool = false
var _interaction_enabled: bool = true
var _focused_rim_prop_id: StringName = &""

var _prop_areas: Dictionary[StringName, Area2D] = {}
var _prop_visuals: Dictionary[StringName, Sprite2D] = {}
var _prop_halos: Dictionary[StringName, Sprite2D] = {}
var _prop_halo_tints: Dictionary[StringName, Color] = {}
var _prop_states: Dictionary[StringName, StringName] = {}
var _prop_base_positions: Dictionary[StringName, Vector2] = {}
var _prop_hit_sizes: Dictionary[StringName, Vector2] = {}
var _prop_rim_materials: Dictionary[StringName, ShaderMaterial] = {}

var _transition_tween: Tween = null
var _is_transitioning: bool = false

@onready var _story_runtime: Node = get_node_or_null("/root/StoryRuntime")


func _ready() -> void:
	_ensure_procedural_textures()
	_ensure_stage_tree()
	_setup_shaders()
	_bind_parallax_layers()
	if _current_stage_id == &"":
		load_stage(STAGE_TITLE, {})
	if _story_runtime != null:
		_story_runtime.connect(&"ledger_updated", _on_story_ledger_updated)


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	step_atmosphere(delta)


func _exit_tree() -> void:
	prepare_shutdown()


## Deterministic atmosphere step exposed for both _process() and headless verification.
func step_atmosphere(delta: float) -> void:
	if delta <= 0.0 or _active_preset.is_empty():
		return
	if not _reduced_motion:
		_atmosphere_elapsed_sec = fmod(_atmosphere_elapsed_sec + delta, 3600.0)
	_apply_live_atmosphere_pulse()
	_update_prop_focus_halos()


## Load a stage synchronously by canonical stage ID (or legacy/audio alias).
func load_stage(
	stage_id: StringName,
	saved_states: Dictionary[StringName, StringName] = {},
	mood_override: int = -1,
	desk_light: LightingDirector.DeskLight = LightingDirector.DeskLight.MAINS
) -> void:
	_ensure_procedural_textures()
	_ensure_stage_tree()
	_setup_shaders()

	var canonical_id: StringName = canonical_stage_id(stage_id)
	_current_stage_id = canonical_id

	var spec: Dictionary[String, Variant] = SceneAtmospherePresets.get_preset(canonical_id)
	var manifest_override: Dictionary = _load_optional_layer_manifest(canonical_id)

	_load_stage_plates(canonical_id, spec, manifest_override)
	var desk_plate: Sprite2D = _mid_plate if canonical_id == STAGE_NIGHT_DESK and not _is_four_layer_mode else null
	_lighting_director.bind_desk_plate(desk_plate, desk_light)
	_rebuild_stage_props(canonical_id, spec, manifest_override, saved_states)
	apply_scene_preset(canonical_id, mood_override, 0.0 if _is_transitioning else 0.65)
	_camera_rig.set_camera_cue(&"cam_wide", true)

	stage_loaded.emit(_current_stage_id)


## Applies the calibrated per-scene atmospheric motion, weather, shader, and lighting preset.
## Clean Stage 3 hook for MainSceneController, SceneTransitionBridge, and dynamic mood cues.
func apply_scene_preset(
	stage_id: StringName,
	light_mood: int = -1,
	duration_sec: float = 0.65
) -> void:
	_ensure_procedural_textures()
	_ensure_stage_tree()
	_setup_shaders()

	var canonical_id: StringName = canonical_stage_id(stage_id)
	var spec: Dictionary[String, Variant] = SceneAtmospherePresets.get_preset(canonical_id)
	_active_preset = spec
	_atmosphere_elapsed_sec = 0.0

	_configure_stage_weather_and_atmosphere(canonical_id, spec)
	_configure_secondary_atmosphere_glow(spec)

	var mood_int: int = light_mood if light_mood >= 0 else _dict_int(spec, "default_mood", int(NarrativeTypes.LightingMood.WARM_LAMP))
	var mood: NarrativeTypes.LightingMood = clampi(mood_int, 0, 4) as NarrativeTypes.LightingMood
	var lamp_pos: Vector2 = _dict_vec2(spec, "lamp_pos", Vector2(880.0, 340.0))
	var lamp_radius: float = _dict_float(spec, "lamp_radius", 340.0)
	_lighting_director.configure_lamp_glow(lamp_pos, lamp_radius)

	var mood_params: Dictionary[String, Variant] = _mood_overrides_for_stage(spec)
	if light_mood >= 0 and light_mood != _dict_int(spec, "default_mood", light_mood):
		# When caller explicitly overrides mood (e.g., transitioning lighting within the same room),
		# let LightingDirector's mood palette drive canvas_modulate / exposure / beam_tint cleanly.
		mood_params.erase("canvas_modulate")
		mood_params.erase("lamp_glow_color")
		mood_params.erase("exposure")
		mood_params.erase("warm_lift")
		mood_params.erase("beam_tint")
		mood_params.erase("light_phase")

	_active_steam_base_amount = clampf(_dict_float(spec, "steam_amount", 0.45), 0.0, 1.0)
	_lighting_director.apply_look(mood, mood_params, duration_sec)

	var parallax_budget: PackedFloat32Array = _dict_float_array(spec, "parallax_px", ParallaxCamera25D.DEFAULT_GROUP_MAX_PX)
	_camera_rig.set_group_max_pixels(parallax_budget)
	_apply_live_atmosphere_pulse()

	atmosphere_preset_applied.emit(canonical_id, mood)


## Applies normalized (0..1) or 1280x720 pixel prop anchor positions from prop_anchor_layout.gd
## or MainSceneController. Supports both canonical prop IDs and Stage 2/3 prop aliases.
func set_prop_anchor_positions(anchors: Dictionary) -> void:
	_ensure_procedural_textures()
	_ensure_stage_tree()
	_setup_shaders()

	for raw_key: Variant in anchors.keys():
		var raw_id: StringName = StringName(String(raw_key))
		if raw_id == &"":
			continue
		var prop_id: StringName = SceneAtmospherePresets.canonical_prop_id(raw_id)
		var entry: Variant = anchors[raw_key]
		var target_pos: Vector2 = Vector2(-1.0, -1.0)
		var custom_hit_size: Vector2 = Vector2.ZERO
		var custom_pd: Dictionary = {}
		var has_visibility: bool = false
		var target_visible: bool = true

		var custom_z_order: int = -1
		if entry is Vector2:
			target_pos = _resolve_anchor_to_design_px(entry as Vector2)
		elif entry is Array and (entry as Array).size() >= 2:
			var arr: Array = entry as Array
			target_pos = _resolve_anchor_to_design_px(Vector2(float(arr[0]), float(arr[1])))
		elif entry is Dictionary:
			var ed: Dictionary = entry as Dictionary
			custom_pd = ed
			if ed.has("anchor_norm"):
				target_pos = _resolve_anchor_to_design_px(_untyped_dict_vec2(ed, "anchor_norm", Vector2(0.5, 0.5)))
			elif ed.has("anchor"):
				target_pos = _resolve_anchor_to_design_px(_untyped_dict_vec2(ed, "anchor", Vector2(0.5, 0.5)))
			elif ed.has("position"):
				target_pos = _resolve_anchor_to_design_px(_untyped_dict_vec2(ed, "position", Vector2(0.5, 0.5)))
			elif ed.has("pivot"):
				target_pos = _resolve_anchor_to_design_px(_untyped_dict_vec2(ed, "pivot", DESIGN_CENTER))
			elif ed.has("rect_norm") and ed["rect_norm"] is Rect2:
				var rn: Rect2 = ed["rect_norm"] as Rect2
				target_pos = _resolve_anchor_to_design_px(rn.get_center())
			elif ed.has("rect") and ed["rect"] is Rect2:
				var rp: Rect2 = ed["rect"] as Rect2
				target_pos = _resolve_anchor_to_design_px(rp.get_center())
			elif ed.has("x") and ed.has("y"):
				target_pos = _resolve_anchor_to_design_px(Vector2(float(ed["x"]), float(ed["y"])))

			if ed.has("hitbox_norm"):
				var hb_norm: Vector2 = _untyped_dict_vec2(ed, "hitbox_norm", Vector2.ZERO)
				custom_hit_size = Vector2(hb_norm.x * DESIGN_SIZE.x, hb_norm.y * DESIGN_SIZE.y)
			elif ed.has("hit_size"):
				custom_hit_size = _untyped_dict_vec2(ed, "hit_size", Vector2.ZERO)
			elif ed.has("size"):
				custom_hit_size = _untyped_dict_vec2(ed, "size", Vector2.ZERO)
			elif ed.has("rect_norm") and ed["rect_norm"] is Rect2:
				var rn2: Rect2 = ed["rect_norm"] as Rect2
				custom_hit_size = Vector2(rn2.size.x * DESIGN_SIZE.x, rn2.size.y * DESIGN_SIZE.y)
			elif ed.has("rect") and ed["rect"] is Rect2:
				var rp2: Rect2 = ed["rect"] as Rect2
				custom_hit_size = rp2.size

			if ed.has("z_order"):
				custom_z_order = int(ed["z_order"])
			if ed.has("visible"):
				has_visibility = true
				target_visible = bool(ed["visible"])

		if target_pos.x < 0.0 or target_pos.y < 0.0:
			continue

		var existing_area: Area2D = _prop_areas.get(prop_id, null)
		if existing_area != null and is_instance_valid(existing_area):
			existing_area.position = target_pos
			_prop_base_positions[prop_id] = target_pos
			if custom_z_order >= 0:
				existing_area.z_index = custom_z_order
			if custom_hit_size.x > 1.0 and custom_hit_size.y > 1.0:
				_prop_hit_sizes[prop_id] = custom_hit_size
				var poly_node: Node = existing_area.get_node_or_null("HitPolygon")
				if poly_node is CollisionPolygon2D:
					(poly_node as CollisionPolygon2D).polygon = _build_prop_hit_polygon(custom_pd, custom_hit_size)
				var vis_node: Sprite2D = _prop_visuals.get(prop_id, null)
				if vis_node != null and is_instance_valid(vis_node) and vis_node.texture != null:
					_fit_prop_visual_scale(vis_node, vis_node.texture, custom_hit_size)
				var halo_node: Sprite2D = _prop_halos.get(prop_id, null)
				if halo_node != null and is_instance_valid(halo_node):
					_fit_prop_halo_scale(halo_node, custom_hit_size)
			if has_visibility:
				existing_area.visible = target_visible
		else:
			var fallback_size: Vector2 = custom_hit_size if (custom_hit_size.x > 1.0 and custom_hit_size.y > 1.0) else Vector2(120.0, 120.0)
			var default_state: StringName = StringName(String(custom_pd.get("default_state", "default")))
			_create_and_register_prop(prop_id, target_pos, fallback_size, custom_pd, default_state)
			if custom_z_order >= 0:
				var created_area: Area2D = _prop_areas.get(prop_id, null)
				if created_area != null and is_instance_valid(created_area):
					created_area.z_index = custom_z_order


func get_prop_anchor_positions(normalized: bool = true) -> Dictionary[StringName, Vector2]:
	var out: Dictionary[StringName, Vector2] = {}
	for prop_id: StringName in _prop_base_positions.keys():
		var px_pos: Vector2 = _prop_base_positions[prop_id]
		if normalized:
			out[prop_id] = Vector2(px_pos.x / DESIGN_SIZE.x, px_pos.y / DESIGN_SIZE.y)
		else:
			out[prop_id] = px_pos
	return out


func get_active_preset() -> Dictionary[String, Variant]:
	return _active_preset.duplicate(true)


## Convenience loader accepting a domain SceneEventDef directly.
func load_event_stage(
	event: SceneEventDef,
	saved_states: Dictionary[StringName, StringName] = {}
) -> void:
	if event == null:
		return
	load_stage(
		event.stage_id, saved_states, int(event.lighting_mood),
		_entry_desk_light(event.event_id, saved_states)
	)
	if event.entry_camera_cue_id != &"":
		set_camera_cue(event.entry_camera_cue_id, true)


## Seamless crossfade transition using one static outgoing snapshot (zero hard cuts).
func transition_to(
	next_stage_id: StringName,
	next_states: Dictionary[StringName, StringName] = {},
	reduced_motion: bool = false,
	next_mood: int = -1,
	desk_light: LightingDirector.DeskLight = LightingDirector.DeskLight.MAINS
) -> void:
	_ensure_procedural_textures()
	_ensure_stage_tree()
	_setup_shaders()
	_kill_transition_tween()

	var use_reduced: bool = reduced_motion or _reduced_motion
	var restore_interaction: bool = _interaction_enabled
	set_interaction_enabled(false)
	_camera_rig.freeze_for_gesture(true)
	_is_transitioning = true

	var snapshot_tex: Texture2D = _capture_outgoing_snapshot()
	if snapshot_tex != null and _transition_snapshot_rect != null:
		_transition_snapshot_rect.texture = snapshot_tex
		_transition_snapshot_rect.modulate = Color(1.0, 1.0, 1.0, 1.0)
		_transition_snapshot_rect.visible = true

	load_stage(next_stage_id, next_states, next_mood, desk_light)

	var fade_sec: float = reduced_motion_transition_sec if use_reduced else default_transition_sec
	if snapshot_tex == null or not is_inside_tree() or fade_sec <= 0.01:
		_finish_transition(restore_interaction)
		return

	_transition_tween = create_tween()
	_transition_tween.set_trans(Tween.TRANS_SINE)
	_transition_tween.set_ease(Tween.EASE_IN_OUT)
	_transition_tween.tween_property(_transition_snapshot_rect, "modulate:a", 0.0, fade_sec)
	_transition_tween.finished.connect(
		func() -> void:
			_finish_transition(restore_interaction)
	)


func transition_to_event(
	event: SceneEventDef,
	next_states: Dictionary[StringName, StringName] = {},
	reduced_motion: bool = false
) -> void:
	if event == null:
		return
	transition_to(
		event.stage_id, next_states, reduced_motion, int(event.lighting_mood),
		_entry_desk_light(event.event_id, next_states)
	)
	if event.entry_camera_cue_id != &"":
		set_camera_cue(event.entry_camera_cue_id, false)


func cancel_transition() -> void:
	if not _is_transitioning:
		return
	_kill_transition_tween()
	_finish_transition(_interaction_enabled)


func set_camera_cue(cue_id: StringName, immediate: bool = false) -> void:
	_ensure_stage_tree()
	_camera_rig.set_camera_cue(cue_id, immediate)


func apply_stage_cue(cue_id: StringName) -> void:
	_ensure_stage_tree()
	var key: String = String(cue_id).to_lower().strip_edges()
	if _current_stage_id == STAGE_NIGHT_DESK and DESK_LIGHT_CUES.has(key):
		_lighting_director.set_desk_light(DESK_LIGHT_CUES[key])
		return
	match key:
		"choose_light":
			if _current_stage_id == STAGE_NIGHT_DESK:
				var source: StringName = &""
				if _story_runtime != null:
					var state: WarmthLedgerState = _story_runtime.call("snapshot")
					source = state.get_prop_state(STAGE_NIGHT_DESK, &"blackout_light")
				_lighting_director.set_desk_light(_outage_light_for(source))
		"cue_lamp_low", "lamp_low":
			_lighting_director.set_lamp_warmth_step(0)
		"cue_lamp_mid", "lamp_mid":
			_lighting_director.set_lamp_warmth_step(1)
		"cue_lamp_high", "lamp_high":
			_lighting_director.set_lamp_warmth_step(2)
		"cue_lamp_cycle", "lamp_toggle":
			_lighting_director.cycle_lamp_warmth_step()
		"cue_steam_boost", "steam_boost":
			_active_steam_base_amount = 0.68
			_lighting_director.set_steam_override(0.68)
		"cue_steam_calm", "steam_calm":
			_active_steam_base_amount = 0.32
			_lighting_director.set_steam_override(0.32)
		"cue_steam_off", "steam_off":
			_active_steam_base_amount = 0.0
			_lighting_director.set_steam_override(0.0)
		"cue_rain_soft", "rain_soft":
			_lighting_director.set_rain_override(0.35, 0.25)
		"cue_rain_heavy", "rain_heavy":
			_lighting_director.set_rain_override(0.85, 0.55)
		"cue_window_ajar", "window_ajar":
			_lighting_director.set_rain_override(0.55, 0.20)
			_camera_rig.set_camera_cue(&"cam_window", false)
		"cue_sunbeam_open", "sunbeam_open":
			_lighting_director.apply_look(NarrativeTypes.LightingMood.MORNING_SUN, {"beam_strength": 0.22}, 0.8)
		"cue_seat_settle", "seat_settle":
			_camera_rig.set_camera_cue(&"cam_seat_settle", false)
		"cue_mood_rain":
			_lighting_director.apply_look(NarrativeTypes.LightingMood.RAIN_NIGHT, {}, 0.9)
		"cue_mood_store":
			_lighting_director.apply_look(NarrativeTypes.LightingMood.CONVENIENCE_NEON, {}, 0.9)
		"cue_mood_lamp":
			_lighting_director.apply_look(NarrativeTypes.LightingMood.WARM_LAMP, {}, 0.9)
		"cue_mood_dusk":
			_lighting_director.apply_look(NarrativeTypes.LightingMood.STEAM_DUSK, {}, 0.9)
		"cue_mood_morning":
			_lighting_director.apply_look(NarrativeTypes.LightingMood.MORNING_SUN, {}, 0.9)
		_:
			if key.begins_with("cam_"):
				set_camera_cue(cue_id, false)


func _on_story_ledger_updated(state: WarmthLedgerState) -> void:
	if _current_stage_id != STAGE_NIGHT_DESK or state.current_event_id != &"A2_BLACKOUT":
		return
	var beat: DialogueBeat = _story_runtime.call("current_beat") as DialogueBeat
	if beat != null and beat.stage_cue_id == &"choose_light":
		var source: StringName = state.get_prop_state(STAGE_NIGHT_DESK, &"blackout_light")
		_lighting_director.set_desk_light(_outage_light_for(source))


static func _entry_desk_light(
	event_id: StringName,
	prop_states: Dictionary[StringName, StringName]
) -> LightingDirector.DeskLight:
	if event_id != &"A2_RETURN":
		return LightingDirector.DeskLight.MAINS
	# Power has yet to return during the opening window shot, including after loading a save.
	var full_key: StringName = WarmthLedgerState.make_prop_key(STAGE_NIGHT_DESK, &"blackout_light")
	var source: StringName = prop_states.get(full_key, prop_states.get(&"blackout_light", &""))
	return _outage_light_for(source)


static func _outage_light_for(source: StringName) -> LightingDirector.DeskLight:
	match source:
		&"flashlight":
			return LightingDirector.DeskLight.FLASHLIGHT
		&"candle":
			return LightingDirector.DeskLight.CANDLE
		&"phone":
			return LightingDirector.DeskLight.PHONE
		_:
			return LightingDirector.DeskLight.EMERGENCY


func set_prop_state(prop_id: StringName, state_name: StringName) -> void:
	if prop_id == &"":
		return
	var canonical_id: StringName = SceneAtmospherePresets.canonical_prop_id(prop_id)
	var normalized_state: StringName = state_name if state_name != &"" else &"default"
	_prop_states[canonical_id] = normalized_state

	var visual: Sprite2D = _prop_visuals.get(canonical_id, null)
	if visual != null and is_instance_valid(visual):
		var variant_tex: Texture2D = _resolve_prop_texture(canonical_id, normalized_state)
		if variant_tex != null:
			visual.texture = variant_tex
			var hit_sz: Vector2 = _prop_hit_sizes.get(canonical_id, Vector2(128.0, 128.0))
			_fit_prop_visual_scale(visual, variant_tex, hit_sz)
		# Keep cutout sprite hidden over painted room plates so zero duplicate stickers appear.
		visual.modulate = Color(1.0, 1.0, 1.0, 0.0)
		visual.visible = false

	# Grounded sensory reactions tied to prop state changes (never mutates story state).
	match canonical_id:
		&"prop_desk_lamp":
			if normalized_state == &"low":
				_lighting_director.set_lamp_warmth_step(0)
			elif normalized_state == &"high":
				_lighting_director.set_lamp_warmth_step(2)
			else:
				_lighting_director.set_lamp_warmth_step(1)
		&"prop_noodle_bowl", &"prop_hot_cup", &"prop_warm_bag", &"prop_riceball", &"prop_thermos":
			if normalized_state == &"hot" or normalized_state == &"held" or normalized_state == &"opened" or normalized_state == &"pouring":
				_active_steam_base_amount = 0.62
				_lighting_director.set_steam_override(0.62)
			elif normalized_state == &"cold" or normalized_state == &"cooled" or normalized_state == &"empty":
				_active_steam_base_amount = 0.08
				_lighting_director.set_steam_override(0.08)
		&"prop_rain_window":
			if normalized_state == &"ajar":
				_lighting_director.set_rain_override(0.55, 0.18)
		&"prop_fog_glass":
			if normalized_state == &"cleared":
				_lighting_director.set_rain_override(0.25, 0.16)
			elif normalized_state == &"refog":
				_lighting_director.set_rain_override(0.35, 0.72)


func set_interaction_enabled(enabled: bool) -> void:
	_interaction_enabled = enabled
	for prop_id: StringName in _prop_areas.keys():
		var area: Area2D = _prop_areas[prop_id]
		if area != null and is_instance_valid(area):
			area.input_pickable = enabled
			area.monitoring = enabled


func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled
	if _camera_rig != null:
		_camera_rig.set_reduced_motion(enabled)
	if _lighting_director != null:
		_lighting_director.set_reduced_motion(enabled)
	for prop_id: StringName in _prop_rim_materials.keys():
		var mat: ShaderMaterial = _prop_rim_materials[prop_id]
		if mat != null:
			mat.set_shader_parameter(&"reduced_motion", enabled)
	_apply_live_atmosphere_pulse()


func freeze_parallax_for_gesture(frozen: bool) -> void:
	if _camera_rig != null:
		_camera_rig.freeze_for_gesture(frozen)


func apply_settings(snapshot: Dictionary) -> void:
	if snapshot.has("reduced_motion"):
		set_reduced_motion(bool(snapshot["reduced_motion"]))
	if snapshot.has("render_tier_override") and _lighting_director != null:
		var tier: int = int(snapshot["render_tier_override"])
		_lighting_director.set_grade_enabled(tier != 0)


## Connect live R8 wipe mask produced by CondensationPainter (M07).
func set_condensation_wipe_mask(mask_texture: Texture2D) -> void:
	if _condensation_material == null or mask_texture == null:
		return
	_condensation_material.set_shader_parameter(&"wipe_mask", mask_texture)


func get_condensation_glass_rect() -> Rect2:
	if _condensation_glass == null or not is_instance_valid(_condensation_glass):
		return Rect2()
	return Rect2(_condensation_glass.position, _condensation_glass.size)


## Creates a wired ShaderMaterial using diegetic_warm_rim.gdshader for a tactile prop.
func create_prop_rim_material(
	tint: Color = Color(0.95, 0.71, 0.43, 1.0),
	mask_tex: Texture2D = null
) -> ShaderMaterial:
	_ensure_procedural_textures()
	if _rim_shader == null and ResourceLoader.exists(SHADER_DIEGETIC_RIM):
		_rim_shader = load(SHADER_DIEGETIC_RIM) as Shader
	var mat := ShaderMaterial.new()
	if _rim_shader != null:
		mat.shader = _rim_shader
	mat.set_shader_parameter(&"response_mask", mask_tex if mask_tex != null else _default_rim_mask_tex)
	mat.set_shader_parameter(&"response_amount", 0.0)
	mat.set_shader_parameter(&"response_tint", tint)
	mat.set_shader_parameter(&"rim_power", 1.4)
	mat.set_shader_parameter(&"warm_fill", 0.08)
	mat.set_shader_parameter(&"breath", 0.0)
	mat.set_shader_parameter(&"reduced_motion", _reduced_motion)
	return mat


## Enforce single-prop focus discipline: illuminates at most ONE prop via diegetic_warm_rim.
func set_focused_prop_rim(prop_id: StringName, amount: float = 0.45, breath_val: float = 0.0) -> void:
	var canonical_id: StringName = SceneAtmospherePresets.canonical_prop_id(prop_id) if prop_id != &"" else &""
	if _focused_rim_prop_id != &"" and _focused_rim_prop_id != canonical_id:
		var prev_mat: ShaderMaterial = _prop_rim_materials.get(_focused_rim_prop_id, null)
		if prev_mat != null:
			prev_mat.set_shader_parameter(&"response_amount", 0.0)
			prev_mat.set_shader_parameter(&"breath", 0.0)

	_focused_rim_prop_id = canonical_id
	if canonical_id == &"":
		_update_prop_focus_halos()
		return
	var mat: ShaderMaterial = _prop_rim_materials.get(canonical_id, null)
	if mat != null:
		mat.set_shader_parameter(&"response_amount", clampf(amount, 0.0, 1.0))
		mat.set_shader_parameter(&"breath", clampf(breath_val, 0.0, 1.0))
		mat.set_shader_parameter(&"reduced_motion", _reduced_motion)
	_update_prop_focus_halos()


func get_prop_halo(prop_id: StringName) -> Sprite2D:
	return _prop_halos.get(SceneAtmospherePresets.canonical_prop_id(prop_id), null)


func get_art_root() -> Node2D:
	_ensure_stage_tree()
	return _art_root


func get_parallax_camera() -> ParallaxCamera25D:
	_ensure_stage_tree()
	return _camera_rig


func get_lighting_director() -> LightingDirector:
	_ensure_stage_tree()
	return _lighting_director


func get_current_stage_id() -> StringName:
	return _current_stage_id


func is_using_four_layer_plates() -> bool:
	return _is_four_layer_mode


func get_prop_node(prop_id: StringName) -> Area2D:
	return _prop_areas.get(SceneAtmospherePresets.canonical_prop_id(prop_id), null)


func get_prop_visual(prop_id: StringName) -> CanvasItem:
	return _prop_visuals.get(SceneAtmospherePresets.canonical_prop_id(prop_id), null)


func get_prop_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for k: StringName in _prop_areas.keys():
		out.append(k)
	return out


func get_prop_state(prop_id: StringName) -> StringName:
	return _prop_states.get(SceneAtmospherePresets.canonical_prop_id(prop_id), &"default")


func prepare_shutdown() -> void:
	_kill_transition_tween()
	_is_transitioning = false
	if _transition_snapshot_rect != null and is_instance_valid(_transition_snapshot_rect):
		_transition_snapshot_rect.visible = false
		_transition_snapshot_rect.texture = null
	if _lighting_director != null and is_instance_valid(_lighting_director):
		_lighting_director.prepare_shutdown()
	if _camera_rig != null and is_instance_valid(_camera_rig):
		_camera_rig.prepare_shutdown()


## Resolves canonical 6 scene IDs plus audio/narrative/short aliases into one unified stage ID.
static func canonical_stage_id(raw_id: StringName) -> StringName:
	return SceneAtmospherePresets.canonical_stage_id(raw_id)


func _apply_live_atmosphere_pulse() -> void:
	if _active_preset.is_empty():
		return
	var pulse: Dictionary[String, float] = SceneAtmospherePresets.evaluate_live_pulse(
		_active_preset,
		_atmosphere_elapsed_sec,
		_reduced_motion
	)
	var lamp_mult: float = float(pulse.get("lamp_alpha_mult", 1.0))
	var sec_mult: float = float(pulse.get("secondary_alpha_mult", 1.0))
	var sec_dx: float = float(pulse.get("secondary_offset_x", 0.0))
	var sec_dy: float = float(pulse.get("secondary_offset_y", 0.0))
	var beam_mult: float = float(pulse.get("beam_strength_mult", 1.0))
	var steam_mult: float = float(pulse.get("steam_mult", 1.0))

	if _lighting_director != null and is_instance_valid(_lighting_director):
		_lighting_director.set_live_atmosphere_pulse(lamp_mult, beam_mult)

	if _secondary_glow_sprite != null and is_instance_valid(_secondary_glow_sprite):
		var col: Color = _active_secondary_base_color
		col.a = clampf(_active_secondary_base_color.a * sec_mult, 0.0, 0.32)
		_secondary_glow_sprite.modulate = col
		_secondary_glow_sprite.position = _active_secondary_base_pos + Vector2(sec_dx, sec_dy)
		_secondary_glow_sprite.visible = col.a > 0.005

	var pulsed_steam: float = clampf(_active_steam_base_amount * steam_mult, 0.0, 1.0)
	for smat: ShaderMaterial in _steam_materials:
		if smat != null:
			smat.set_shader_parameter(&"steam_amount", pulsed_steam)


func _configure_secondary_atmosphere_glow(spec: Dictionary[String, Variant]) -> void:
	if _secondary_glow_sprite == null or not is_instance_valid(_secondary_glow_sprite):
		return
	_active_secondary_base_pos = _dict_vec2(spec, "secondary_glow_pos", DESIGN_CENTER)
	_active_secondary_base_color = _dict_color(spec, "secondary_glow_color", Color(1.0, 1.0, 1.0, 0.0))
	var radius_px: float = _dict_float(spec, "secondary_glow_radius", 300.0)
	var scale_factor: float = clampf((radius_px * 2.0) / 128.0, 0.5, 8.0)
	_secondary_glow_sprite.position = _active_secondary_base_pos
	_secondary_glow_sprite.scale = Vector2(scale_factor, scale_factor)
	_secondary_glow_sprite.modulate = _active_secondary_base_color
	_secondary_glow_sprite.visible = _active_secondary_base_color.a > 0.005


func _finish_transition(restore_interaction: bool) -> void:
	_is_transitioning = false
	if _transition_snapshot_rect != null and is_instance_valid(_transition_snapshot_rect):
		_transition_snapshot_rect.visible = false
		_transition_snapshot_rect.texture = null
		_transition_snapshot_rect.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_camera_rig.freeze_for_gesture(false)
	set_interaction_enabled(restore_interaction)
	transition_finished.emit()


func _kill_transition_tween() -> void:
	if _transition_tween != null and _transition_tween.is_valid():
		_transition_tween.kill()
	_transition_tween = null


func _capture_outgoing_snapshot() -> Texture2D:
	if _current_stage_id == &"":
		return null
	var vp: Viewport = get_viewport()
	if vp != null and DisplayServer.get_name() != "headless":
		var vp_tex: ViewportTexture = vp.get_texture()
		if vp_tex != null:
			var img: Image = vp_tex.get_image()
			if img != null and not img.is_empty():
				return ImageTexture.create_from_image(img)
	# Headless-safe fallback: snapshot the active mid/far plate texture directly.
	if _mid_plate != null and _mid_plate.texture != null:
		return _mid_plate.texture
	if _far_plate != null and _far_plate.texture != null:
		return _far_plate.texture
	return null


func _ensure_stage_tree() -> void:
	# 1. ParallaxCamera25D + ArtRoot + 4 depth layers
	if _camera_rig == null or not is_instance_valid(_camera_rig):
		var existing_cam: Node = get_node_or_null("ParallaxCamera25D")
		if existing_cam == null:
			existing_cam = get_node_or_null("DioramaRig")
		if existing_cam is ParallaxCamera25D:
			_camera_rig = existing_cam
		else:
			_camera_rig = ParallaxCamera25D.new()
			_camera_rig.name = "ParallaxCamera25D"
			add_child(_camera_rig)

	_art_root = _camera_rig.art_root()
	_far_plate = _ensure_plate_sprite("FarPlate", 0)
	_mid_plate = _ensure_plate_sprite("MidPlate", 10)
	_hero_plate = _ensure_plate_sprite("HeroPlate", 20)

	if _hero_root == null or not is_instance_valid(_hero_root):
		var existing_hero: Node = _art_root.get_node_or_null("HeroRoot")
		if existing_hero is Node2D:
			_hero_root = existing_hero
		else:
			_hero_root = Node2D.new()
			_hero_root.name = "HeroRoot"
			_hero_root.z_index = 25
			_art_root.add_child(_hero_root)

	if _local_atmosphere == null or not is_instance_valid(_local_atmosphere):
		var existing_atmo: Node = _art_root.get_node_or_null("LocalAtmosphere")
		if existing_atmo is Node2D:
			_local_atmosphere = existing_atmo
		else:
			_local_atmosphere = Node2D.new()
			_local_atmosphere.name = "LocalAtmosphere"
			_local_atmosphere.z_index = 28
			_art_root.add_child(_local_atmosphere)

	_ensure_steam_emitters()
	_foreground_plate = _ensure_plate_sprite("ForegroundPlate", 35)

	# 2. LightRig (LightingDirector) + SecondaryAtmosphereGlow + Sunbeam
	if _lighting_director == null or not is_instance_valid(_lighting_director):
		var existing_light: Node = get_node_or_null("LightRig")
		if existing_light is LightingDirector:
			_lighting_director = existing_light
		else:
			_lighting_director = LightingDirector.new()
			_lighting_director.name = "LightRig"
			_lighting_director.z_index = 40
			add_child(_lighting_director)

	if _secondary_glow_sprite == null or not is_instance_valid(_secondary_glow_sprite):
		var existing_sec: Node = _lighting_director.get_node_or_null("SecondaryAtmosphereGlow")
		if existing_sec is Sprite2D:
			_secondary_glow_sprite = existing_sec
		else:
			_secondary_glow_sprite = Sprite2D.new()
			_secondary_glow_sprite.name = "SecondaryAtmosphereGlow"
			_secondary_glow_sprite.centered = true
			_secondary_glow_sprite.texture = _soft_glow_tex
			_secondary_glow_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			var add_mat := CanvasItemMaterial.new()
			add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			add_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
			_secondary_glow_sprite.material = add_mat
			_secondary_glow_sprite.visible = false
			_lighting_director.add_child(_secondary_glow_sprite)

	if _sunbeam_rect == null or not is_instance_valid(_sunbeam_rect):
		var existing_beam: Node = _lighting_director.get_node_or_null("Sunbeam")
		if existing_beam is TextureRect:
			_sunbeam_rect = existing_beam
		else:
			_sunbeam_rect = TextureRect.new()
			_sunbeam_rect.name = "Sunbeam"
			_sunbeam_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_sunbeam_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_sunbeam_rect.stretch_mode = TextureRect.STRETCH_SCALE
			_sunbeam_rect.texture = _white_tex
			_sunbeam_rect.visible = false
			_lighting_director.add_child(_sunbeam_rect)

	# 3. GlassAndWeather: non-screen-reading RainOverlay -> single RECT BackBufferCopy -> CondensationGlass
	if _glass_weather_root == null or not is_instance_valid(_glass_weather_root):
		var existing_gw: Node = get_node_or_null("GlassAndWeather")
		if existing_gw is Node2D:
			_glass_weather_root = existing_gw
		else:
			_glass_weather_root = Node2D.new()
			_glass_weather_root.name = "GlassAndWeather"
			_glass_weather_root.z_index = 45
			add_child(_glass_weather_root)

	if _rain_overlay == null or not is_instance_valid(_rain_overlay):
		var existing_rain: Node = _glass_weather_root.get_node_or_null("RainOverlay")
		if existing_rain is TextureRect:
			_rain_overlay = existing_rain
		else:
			_rain_overlay = TextureRect.new()
			_rain_overlay.name = "RainOverlay"
			_rain_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_rain_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_rain_overlay.stretch_mode = TextureRect.STRETCH_SCALE
			_rain_overlay.texture = _white_tex
			_rain_overlay.visible = false
			_glass_weather_root.add_child(_rain_overlay)

	if _back_buffer_copy == null or not is_instance_valid(_back_buffer_copy):
		var existing_bbc: Node = _glass_weather_root.get_node_or_null("BackBufferCopy")
		if existing_bbc is BackBufferCopy:
			_back_buffer_copy = existing_bbc
		else:
			_back_buffer_copy = BackBufferCopy.new()
			_back_buffer_copy.name = "BackBufferCopy"
			_back_buffer_copy.copy_mode = BackBufferCopy.COPY_MODE_RECT
			_back_buffer_copy.rect = Rect2(0.0, 0.0, 480.0, 320.0)
			_glass_weather_root.add_child(_back_buffer_copy)

	if _condensation_glass == null or not is_instance_valid(_condensation_glass):
		var existing_cond: Node = _glass_weather_root.get_node_or_null("CondensationGlass")
		if existing_cond is TextureRect:
			_condensation_glass = existing_cond
		else:
			_condensation_glass = TextureRect.new()
			_condensation_glass.name = "CondensationGlass"
			_condensation_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_condensation_glass.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_condensation_glass.stretch_mode = TextureRect.STRETCH_SCALE
			_condensation_glass.texture = _white_tex
			_condensation_glass.visible = false
			_glass_weather_root.add_child(_condensation_glass)

	# 4. TransitionLayer (CanvasLayer 9) for zero-hard-cut crossfade snapshots
	if _transition_layer == null or not is_instance_valid(_transition_layer):
		var existing_tl: Node = get_node_or_null("TransitionLayer")
		if existing_tl is CanvasLayer:
			_transition_layer = existing_tl
		else:
			_transition_layer = CanvasLayer.new()
			_transition_layer.name = "TransitionLayer"
			_transition_layer.layer = 9
			add_child(_transition_layer)

	if _transition_snapshot_rect == null or not is_instance_valid(_transition_snapshot_rect):
		var existing_snap: Node = _transition_layer.get_node_or_null("SnapshotRect")
		if existing_snap is TextureRect:
			_transition_snapshot_rect = existing_snap
		else:
			_transition_snapshot_rect = TextureRect.new()
			_transition_snapshot_rect.name = "SnapshotRect"
			_transition_snapshot_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_transition_snapshot_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			_transition_snapshot_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_transition_snapshot_rect.stretch_mode = TextureRect.STRETCH_SCALE
			_transition_snapshot_rect.visible = false
			_transition_layer.add_child(_transition_snapshot_rect)

	# 5. CinemaGrade (CanvasLayer 10, strictly below CinemaHUD layer 30)
	if _cinema_grade_layer == null or not is_instance_valid(_cinema_grade_layer):
		var existing_cg: Node = get_node_or_null("CinemaGrade")
		if existing_cg is CanvasLayer:
			_cinema_grade_layer = existing_cg
		else:
			_cinema_grade_layer = CanvasLayer.new()
			_cinema_grade_layer.name = "CinemaGrade"
			_cinema_grade_layer.layer = 10
			add_child(_cinema_grade_layer)

	if _grade_rect == null or not is_instance_valid(_grade_rect):
		var existing_gr: Node = _cinema_grade_layer.get_node_or_null("GradeRect")
		if existing_gr is ColorRect:
			_grade_rect = existing_gr
		else:
			_grade_rect = ColorRect.new()
			_grade_rect.name = "GradeRect"
			_grade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_grade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			_grade_rect.color = Color(1.0, 1.0, 1.0, 1.0)
			_cinema_grade_layer.add_child(_grade_rect)


func _ensure_plate_sprite(sprite_name: String, z_ord: int) -> Sprite2D:
	var existing: Node = _art_root.get_node_or_null(sprite_name)
	if existing is Sprite2D:
		return existing
	var sprite := Sprite2D.new()
	sprite.name = sprite_name
	sprite.centered = true
	sprite.position = DESIGN_CENTER
	sprite.z_index = z_ord
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	sprite.material = unshaded
	_art_root.add_child(sprite)
	return sprite


func _ensure_steam_emitters() -> void:
	if _steam_emitters.size() == 2:
		return
	_steam_emitters.clear()
	for i: int in range(2):
		var node_name: String = "SteamEmitter%d" % i
		var existing: Node = _local_atmosphere.get_node_or_null(node_name)
		var sprite: Sprite2D = null
		if existing is Sprite2D:
			sprite = existing
		else:
			sprite = Sprite2D.new()
			sprite.name = node_name
			sprite.centered = true
			sprite.texture = _white_tex
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			sprite.visible = false
			_local_atmosphere.add_child(sprite)
		_steam_emitters.append(sprite)


func _setup_shaders() -> void:
	var is_mobile: bool = OS.has_feature("mobile") or OS.has_feature("android")

	if _rain_material == null:
		_rain_material = _make_shader_material(SHADER_RAIN_WINDOW)
		_rain_material.set_shader_parameter(&"glass_mask", _default_glass_mask_tex)
		_rain_material.set_shader_parameter(&"rain_amount", 0.72)
		_rain_material.set_shader_parameter(&"fog_amount", 0.18)
		_rain_material.set_shader_parameter(&"time_scale", 0.55)
		_rain_material.set_shader_parameter(&"wind_tilt", 0.08)
		_rain_material.set_shader_parameter(&"drop_scale", 1.0)
		_rain_material.set_shader_parameter(&"highlight_gain", 0.35)
		_rain_material.set_shader_parameter(&"tint_color", Color(0.62, 0.74, 0.88, 0.16))
		_rain_material.set_shader_parameter(&"reduced_motion", _reduced_motion)
		if _rain_overlay != null:
			_rain_overlay.material = _rain_material

	if _condensation_material == null:
		_condensation_material = _make_shader_material(SHADER_CONDENSATION)
		_condensation_material.set_shader_parameter(&"wipe_mask", _default_wipe_mask_tex)
		_condensation_material.set_shader_parameter(&"glass_mask", _default_glass_mask_tex)
		_condensation_material.set_shader_parameter(&"fog_amount", 0.78)
		_condensation_material.set_shader_parameter(&"fog_color", Color(0.86, 0.84, 0.80, 1.0))
		_condensation_material.set_shader_parameter(&"clear_lod", 1.0)
		_condensation_material.set_shader_parameter(&"refraction_px", 2.0)
		_condensation_material.set_shader_parameter(&"rain_amount", 0.25)
		_condensation_material.set_shader_parameter(&"edge_gain", 0.28)
		_condensation_material.set_shader_parameter(&"breath", 0.03)
		_condensation_material.set_shader_parameter(&"reduced_motion", _reduced_motion)
		if _condensation_glass != null:
			_condensation_glass.material = _condensation_material

	if _steam_materials.is_empty():
		var steam_octaves: int = 2 if is_mobile else 3
		for i: int in range(_steam_emitters.size()):
			var smat: ShaderMaterial = _make_shader_material(SHADER_WARM_STEAM)
			smat.set_shader_parameter(&"steam_amount", 0.45)
			smat.set_shader_parameter(&"rise_speed", 0.30 + float(i) * 0.04)
			smat.set_shader_parameter(&"curl_amp", 0.10)
			smat.set_shader_parameter(&"steam_tint", Color(0.96, 0.91, 0.84, 1.0))
			smat.set_shader_parameter(&"noise_tex", _steam_noise_tex)
			smat.set_shader_parameter(&"octaves", steam_octaves)
			smat.set_shader_parameter(&"soft_edge", 0.22)
			smat.set_shader_parameter(&"reduced_motion", _reduced_motion)
			_steam_emitters[i].material = smat
			_steam_materials.append(smat)

	if _sunbeam_material == null:
		_sunbeam_material = _make_shader_material(SHADER_SUNBEAM_DUST)
		_sunbeam_material.set_shader_parameter(&"beam_mask", _default_beam_mask_tex)
		_sunbeam_material.set_shader_parameter(&"beam_tint", Color(1.0, 0.89, 0.72, 1.0))
		_sunbeam_material.set_shader_parameter(&"beam_strength", 0.16)
		_sunbeam_material.set_shader_parameter(&"dust_amount", 0.35)
		_sunbeam_material.set_shader_parameter(&"dust_speed", 0.08)
		_sunbeam_material.set_shader_parameter(&"modulate_amp", 0.04)
		_sunbeam_material.set_shader_parameter(&"night_cap", 0.18)
		_sunbeam_material.set_shader_parameter(&"light_phase", 4)
		_sunbeam_material.set_shader_parameter(&"reduced_motion", _reduced_motion)
		if _sunbeam_rect != null:
			_sunbeam_rect.material = _sunbeam_material

	if _grade_material == null:
		_grade_material = _make_shader_material(SHADER_CINEMA_GRADE)
		_grade_material.set_shader_parameter(&"vignette_strength", 0.08)
		_grade_material.set_shader_parameter(&"grain_amount", 0.008)
		_grade_material.set_shader_parameter(&"warm_lift", 0.03)
		_grade_material.set_shader_parameter(&"warm_tint", Color(0.42, 0.34, 0.28, 1.0))
		_grade_material.set_shader_parameter(&"center_safe_radius", 0.55)
		_grade_material.set_shader_parameter(&"exposure", 1.0)
		_grade_material.set_shader_parameter(&"reduced_motion", _reduced_motion)
		_grade_material.set_shader_parameter(&"grade_enabled", true)
		if _grade_rect != null:
			_grade_rect.material = _grade_material

	if _rim_shader == null and ResourceLoader.exists(SHADER_DIEGETIC_RIM):
		_rim_shader = load(SHADER_DIEGETIC_RIM) as Shader

	_lighting_director.bind_shader_targets(
		_grade_material,
		_sunbeam_material,
		_rain_material,
		_condensation_material,
		_steam_materials,
		_sunbeam_rect
	)


func _bind_parallax_layers() -> void:
	_camera_rig.clear_parallax_layers()
	_camera_rig.register_parallax_layer(_far_plate, ParallaxCamera25D.GROUP_FAR, DESIGN_CENTER)
	_camera_rig.register_parallax_layer(_mid_plate, ParallaxCamera25D.GROUP_MID, DESIGN_CENTER)
	_camera_rig.register_parallax_layer(_hero_plate, ParallaxCamera25D.GROUP_HERO, DESIGN_CENTER)
	_camera_rig.register_parallax_layer(_hero_root, ParallaxCamera25D.GROUP_HERO, Vector2.ZERO)
	_camera_rig.register_parallax_layer(_local_atmosphere, ParallaxCamera25D.GROUP_HERO, Vector2.ZERO)
	_camera_rig.register_parallax_layer(_foreground_plate, ParallaxCamera25D.GROUP_FOREGROUND, DESIGN_CENTER)


func _load_stage_plates(
	stage_id: StringName,
	spec: Dictionary[String, Variant],
	manifest_override: Dictionary
) -> void:
	var id_str: String = String(stage_id)
	var layered_dir: String = _find_layered_stage_dir(id_str)

	if layered_dir != "":
		# 4-layer parallax mode: 00_far.png, 01_mid.png, 02_hero.png, 03_foreground.png
		_is_four_layer_mode = true
		var far_tex: Texture2D = _load_texture_safe(layered_dir.path_join("00_far.png"))
		var mid_tex: Texture2D = _load_texture_safe(layered_dir.path_join("01_mid.png"))
		var hero_tex: Texture2D = _load_texture_safe(layered_dir.path_join("02_hero.png"))
		var fg_tex: Texture2D = _load_texture_safe(layered_dir.path_join("03_foreground.png"))

		_apply_plate_texture(_far_plate, far_tex)
		_apply_plate_texture(_mid_plate, mid_tex)
		_apply_plate_texture(_hero_plate, hero_tex)
		_apply_plate_texture(_foreground_plate, fg_tex)
		_apply_optional_light_mask(layered_dir, manifest_override)
		return

	# Single high-res key plate mode: res://assets/scenes/<stage_id>.png (or assets/cinema/)
	_is_four_layer_mode = false
	var single_tex: Texture2D = _find_single_key_plate(id_str)
	if single_tex == null:
		single_tex = _create_warm_fallback_plate(spec)

	_apply_plate_texture(_far_plate, null)
	_apply_plate_texture(_mid_plate, single_tex)
	_apply_plate_texture(_hero_plate, null)
	_apply_plate_texture(_foreground_plate, null)
	_sunbeam_material.set_shader_parameter(&"beam_mask", _default_beam_mask_tex)


func _apply_plate_texture(sprite: Sprite2D, tex: Texture2D) -> void:
	if sprite == null:
		return
	if tex == null:
		sprite.texture = null
		sprite.visible = false
		return
	sprite.texture = tex
	sprite.visible = true
	var tex_size: Vector2 = tex.get_size()
	if tex_size.x > 0.0 and tex_size.y > 0.0:
		var scale_x: float = (DESIGN_SIZE.x * OVERSCAN_SCALE) / tex_size.x
		var scale_y: float = (DESIGN_SIZE.y * OVERSCAN_SCALE) / tex_size.y
		var cover_scale: float = maxf(scale_x, scale_y)
		sprite.scale = Vector2(cover_scale, cover_scale)


func _configure_stage_weather_and_atmosphere(
	_stage_id: StringName,
	spec: Dictionary[String, Variant]
) -> void:
	# Rain overlay (zero screen reads)
	var rain_rect: Rect2 = _dict_rect2(spec, "rain_rect", Rect2())
	var has_rain_overlay: bool = rain_rect.size.x > 1.0 and rain_rect.size.y > 1.0
	_rain_overlay.visible = has_rain_overlay
	if has_rain_overlay:
		_rain_overlay.position = rain_rect.position
		_rain_overlay.size = rain_rect.size
		if _rain_material != null:
			_rain_material.set_shader_parameter(&"time_scale", _dict_float(spec, "rain_time_scale", 0.55))
			_rain_material.set_shader_parameter(&"wind_tilt", _dict_float(spec, "rain_wind_tilt", 0.08))
			_rain_material.set_shader_parameter(&"drop_scale", _dict_float(spec, "rain_drop_scale", 1.0))
			_rain_material.set_shader_parameter(&"highlight_gain", _dict_float(spec, "rain_highlight_gain", 0.35))
			_rain_material.set_shader_parameter(&"tint_color", _dict_color(spec, "rain_tint_color", Color(0.62, 0.74, 0.88, 0.16)))

	# Condensation glass + single tightly bounded BackBufferCopy BEFORE glass
	var cond_rect: Rect2 = _dict_rect2(spec, "condensation_rect", Rect2())
	var has_condensation: bool = cond_rect.size.x > 1.0 and cond_rect.size.y > 1.0
	_condensation_glass.visible = has_condensation
	_back_buffer_copy.visible = has_condensation
	if has_condensation:
		_back_buffer_copy.copy_mode = BackBufferCopy.COPY_MODE_RECT
		_back_buffer_copy.rect = cond_rect
		_condensation_glass.position = cond_rect.position
		_condensation_glass.size = cond_rect.size
		if _condensation_material != null:
			_condensation_material.set_shader_parameter(&"fog_color", _dict_color(spec, "fog_color", Color(0.86, 0.84, 0.80, 1.0)))
			_condensation_material.set_shader_parameter(&"refraction_px", clampf(_dict_float(spec, "refraction_px", 2.0), 0.0, 4.0))

	# Sunbeam (<= 1 per scene, authored mask shape)
	var beam_rect: Rect2 = _dict_rect2(spec, "sunbeam_rect", Rect2())
	var has_beam: bool = beam_rect.size.x > 1.0 and beam_rect.size.y > 1.0
	_sunbeam_rect.visible = has_beam
	if has_beam:
		_sunbeam_rect.position = beam_rect.position
		_sunbeam_rect.size = beam_rect.size
		if _sunbeam_material != null:
			_sunbeam_material.set_shader_parameter(&"dust_speed", clampf(_dict_float(spec, "dust_speed", 0.08), 0.0, 0.4))

	# Warm steam emitters (<= 2 per scene, each <= 160x256 logical px)
	var steam_raw: Variant = spec.get("steam_sockets", [])
	var steam_sockets: Array = steam_raw if steam_raw is Array else []
	var rise_speed: float = clampf(_dict_float(spec, "steam_rise_speed", 0.32), 0.05, 1.2)
	var curl_amp: float = clampf(_dict_float(spec, "steam_curl_amp", 0.10), 0.0, 0.25)

	for i: int in range(_steam_emitters.size()):
		var emitter: Sprite2D = _steam_emitters[i]
		if i < steam_sockets.size() and steam_sockets[i] is Dictionary:
			var sock: Dictionary = steam_sockets[i]
			var norm_pos: Vector2 = _untyped_dict_vec2(sock, "anchor", Vector2(0.5, 0.6))
			var size_px: Vector2 = _untyped_dict_vec2(sock, "size", Vector2(128.0, 200.0))
			size_px = Vector2(clampf(size_px.x, 48.0, 160.0), clampf(size_px.y, 64.0, 256.0))
			var base_pos: Vector2 = Vector2(norm_pos.x * DESIGN_SIZE.x, norm_pos.y * DESIGN_SIZE.y)
			# Place emitter centered horizontally above rim so bottom edge rests near the bowl/cup.
			emitter.position = Vector2(base_pos.x, base_pos.y - size_px.y * 0.42)
			var w_size: Vector2 = _white_tex.get_size()
			emitter.scale = Vector2(size_px.x / maxf(w_size.x, 1.0), size_px.y / maxf(w_size.y, 1.0))
			emitter.visible = true
			if i < _steam_materials.size() and _steam_materials[i] != null:
				_steam_materials[i].set_shader_parameter(&"rise_speed", rise_speed + float(i) * 0.03)
				_steam_materials[i].set_shader_parameter(&"curl_amp", curl_amp)
		else:
			emitter.visible = false


func _rebuild_stage_props(
	stage_id: StringName,
	spec: Dictionary[String, Variant],
	manifest_override: Dictionary,
	saved_states: Dictionary[StringName, StringName]
) -> void:
	for child: Node in _hero_root.get_children():
		_hero_root.remove_child(child)
		child.queue_free()

	_prop_areas.clear()
	_prop_visuals.clear()
	_prop_halos.clear()
	_prop_halo_tints.clear()
	_prop_states.clear()
	_prop_base_positions.clear()
	_prop_hit_sizes.clear()
	_prop_rim_materials.clear()
	_focused_rim_prop_id = &""

	var props_list: Array = []
	var override_props: Variant = manifest_override.get("props", null)
	if override_props is Array and not (override_props as Array).is_empty():
		props_list = override_props as Array
	else:
		var spec_props: Variant = spec.get("props", [])
		if spec_props is Array:
			props_list = spec_props as Array

	for item: Variant in props_list:
		if not (item is Dictionary):
			continue
		var pd: Dictionary = item
		var raw_prop_id: StringName = StringName(String(pd.get("prop_id", "")))
		if raw_prop_id == &"":
			continue
		var prop_id: StringName = SceneAtmospherePresets.canonical_prop_id(raw_prop_id)

		var anchor_norm: Vector2 = _untyped_dict_vec2(pd, "anchor", Vector2(0.5, 0.5))
		var hit_size: Vector2 = _untyped_dict_vec2(pd, "hit_size", Vector2(128.0, 128.0))
		var design_pos: Vector2 = _resolve_anchor_to_design_px(anchor_norm)

		var saved_key_full: StringName = StringName("%s:%s" % [String(stage_id), String(prop_id)])
		var initial_state: StringName = &"default"
		if saved_states.has(saved_key_full):
			initial_state = saved_states[saved_key_full]
		elif saved_states.has(prop_id):
			initial_state = saved_states[prop_id]
		elif saved_states.has(raw_prop_id):
			initial_state = saved_states[raw_prop_id]
		else:
			initial_state = StringName(String(pd.get("default_state", "default")))

		_create_and_register_prop(prop_id, design_pos, hit_size, pd, initial_state)


func _create_and_register_prop(
	prop_id: StringName,
	design_pos: Vector2,
	hit_size: Vector2,
	pd: Dictionary,
	initial_state: StringName
) -> void:
	var area := Area2D.new()
	area.name = String(prop_id)
	area.position = design_pos
	area.input_pickable = _interaction_enabled
	area.monitoring = _interaction_enabled
	area.monitorable = true
	area.set_meta(&"prop_id", prop_id)

	var poly := CollisionPolygon2D.new()
	poly.name = "HitPolygon"
	poly.polygon = _build_prop_hit_polygon(pd, hit_size)
	area.add_child(poly)

	var visual := Sprite2D.new()
	visual.name = "Visual"
	visual.centered = true
	visual.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	var rim_tint: Color = Color(0.56, 0.65, 0.74, 1.0) if prop_id == &"prop_phone" else Color(0.95, 0.71, 0.43, 1.0)
	var rim_mat: ShaderMaterial = create_prop_rim_material(rim_tint)
	visual.material = rim_mat
	_prop_rim_materials[prop_id] = rim_mat

	var prop_tex: Texture2D = _resolve_prop_texture(prop_id, initial_state)
	if prop_tex != null:
		visual.texture = prop_tex
		_fit_prop_visual_scale(visual, prop_tex, hit_size)

	# Keep resting prop cutout sprites hidden on the painted 2.5D room plates (zero floating stickers).
	# Both modulate.a = 0.0 and visible = false are set because diegetic_warm_rim writes base.a directly.
	visual.modulate = Color(1.0, 1.0, 1.0, 0.0)
	visual.visible = false

	# Restrained diegetic 2700K golden radial halo shown ONLY when this hotspot is hovered/focused/active.
	var halo := Sprite2D.new()
	halo.name = "HaloGlow"
	halo.centered = true
	halo.z_index = 2
	halo.texture = _soft_glow_tex
	halo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var halo_mat := CanvasItemMaterial.new()
	halo_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	halo_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	halo.material = halo_mat
	var halo_tint: Color = Color(0.72, 0.82, 0.92, 1.0) if prop_id == &"prop_phone" else Color(0.97, 0.78, 0.48, 1.0)
	halo.modulate = Color(halo_tint.r, halo_tint.g, halo_tint.b, 0.0)
	halo.visible = false
	_fit_prop_halo_scale(halo, hit_size)

	area.add_child(visual)
	area.add_child(halo)
	_hero_root.add_child(area)

	_prop_areas[prop_id] = area
	_prop_visuals[prop_id] = visual
	_prop_halos[prop_id] = halo
	_prop_halo_tints[prop_id] = halo_tint
	_prop_states[prop_id] = initial_state
	_prop_base_positions[prop_id] = design_pos
	_prop_hit_sizes[prop_id] = hit_size

	# Contract invariant (01_stage2_godot_module_map.md §5.2):
	# Saved prop states are applied BEFORE prop_ready is emitted.
	prop_ready.emit(prop_id, area, visual)


func _fit_prop_halo_scale(halo: Sprite2D, hit_size: Vector2) -> void:
	var halo_diam: float = clampf(maxf(hit_size.x, hit_size.y) * 1.15, 96.0, 260.0)
	var scale_f: float = halo_diam / 128.0
	halo.scale = Vector2(scale_f, scale_f)


func _update_prop_focus_halos() -> void:
	var breath_wave: float = 1.0 if _reduced_motion else (0.84 + 0.16 * sin(_atmosphere_elapsed_sec * 2.2))
	for prop_id: StringName in _prop_halos.keys():
		var halo: Sprite2D = _prop_halos[prop_id]
		if halo == null or not is_instance_valid(halo):
			continue
		var amount: float = 0.0
		var mat: ShaderMaterial = _prop_rim_materials.get(prop_id, null)
		if mat != null:
			var raw_amt: Variant = mat.get_shader_parameter(&"response_amount")
			if raw_amt is float or raw_amt is int:
				amount = clampf(float(raw_amt), 0.0, 1.0)
		var visual: Sprite2D = _prop_visuals.get(prop_id, null)
		if visual != null and is_instance_valid(visual):
			visual.modulate = Color(1.0, 1.0, 1.0, 0.0)
			visual.visible = false
		if amount > 0.01:
			var tint: Color = _prop_halo_tints.get(prop_id, Color(0.97, 0.78, 0.48, 1.0))
			var alpha: float = clampf(amount * 0.36 * breath_wave, 0.0, MAX_PROP_HALO_ALPHA)
			halo.modulate = Color(tint.r, tint.g, tint.b, alpha)
			halo.visible = alpha > 0.005
		else:
			var tint_off: Color = _prop_halo_tints.get(prop_id, Color(0.97, 0.78, 0.48, 1.0))
			halo.modulate = Color(tint_off.r, tint_off.g, tint_off.b, 0.0)
			halo.visible = false


func _fit_prop_visual_scale(visual: Sprite2D, tex: Texture2D, hit_size: Vector2) -> void:
	var t_size: Vector2 = tex.get_size()
	if t_size.x > 0.0 and t_size.y > 0.0:
		var target_long: float = maxf(hit_size.x, hit_size.y)
		var fit: float = minf(target_long / maxf(t_size.x, t_size.y), 1.0)
		visual.scale = Vector2(fit, fit)


func _resolve_anchor_to_design_px(coord: Vector2) -> Vector2:
	if coord.x >= 0.0 and coord.x <= 1.0 and coord.y >= 0.0 and coord.y <= 1.0:
		return Vector2(coord.x * DESIGN_SIZE.x, coord.y * DESIGN_SIZE.y)
	return Vector2(clampf(coord.x, 0.0, DESIGN_SIZE.x), clampf(coord.y, 0.0, DESIGN_SIZE.y))


func _build_prop_hit_polygon(pd: Dictionary, hit_size: Vector2) -> PackedVector2Array:
	var custom_raw: Variant = pd.get("hit_polygon", null)
	if custom_raw is Array and (custom_raw as Array).size() >= 3:
		var pts := PackedVector2Array()
		for pt_var: Variant in (custom_raw as Array):
			if pt_var is Array and (pt_var as Array).size() >= 2:
				var pair: Array = pt_var
				pts.append(Vector2(float(pair[0]), float(pair[1])))
		if pts.size() >= 3:
			return pts

	# Soft octagon silhouette polygon (+16 px touch padding baked into generous half-extents).
	var hx: float = hit_size.x * 0.5 + 16.0
	var hy: float = hit_size.y * 0.5 + 16.0
	var cx: float = hx * 0.65
	var cy: float = hy * 0.65
	return PackedVector2Array([
		Vector2(-cx, -hy),
		Vector2(cx, -hy),
		Vector2(hx, -cy),
		Vector2(hx, cy),
		Vector2(cx, hy),
		Vector2(-cx, hy),
		Vector2(-hx, cy),
		Vector2(-hx, -cy),
	])


func _find_layered_stage_dir(id_str: String) -> String:
	var candidates: PackedStringArray = PackedStringArray([
		SCENE_ASSETS_ROOT.path_join(id_str),
		SCENE_ASSETS_ROOT.path_join("v10").path_join(id_str),
		CINEMA_ASSETS_ROOT.path_join(id_str),
	])
	for dir_path: String in candidates:
		if _texture_path_exists(dir_path.path_join("00_far.png")) \
				or _texture_path_exists(dir_path.path_join("01_mid.png")) \
				or _texture_path_exists(dir_path.path_join("02_hero.png")):
			return dir_path
	return ""


func _find_single_key_plate(id_str: String) -> Texture2D:
	var candidates: PackedStringArray = PackedStringArray([
		SCENE_ASSETS_ROOT.path_join(id_str + ".png"),
		SCENE_ASSETS_ROOT.path_join("v10").path_join(id_str + ".png"),
		CINEMA_ASSETS_ROOT.path_join(id_str + ".png"),
	])
	for path: String in candidates:
		var tex: Texture2D = _load_texture_safe(path)
		if tex != null:
			return tex
	return null


func _resolve_prop_texture(prop_id: StringName, state_name: StringName) -> Texture2D:
	var p: String = String(prop_id)
	var s: String = String(state_name)
	var candidates: PackedStringArray = PackedStringArray()

	if s != "" and s != "default":
		candidates.append(PROPS_ASSETS_ROOT.path_join("%s_%s.png" % [p, s]))
		candidates.append(CINEMA_ASSETS_ROOT.path_join("props/%s_%s_512.png" % [p, s]))

	candidates.append(PROPS_ASSETS_ROOT.path_join("%s.png" % p))

	# Map canonical 16 prop IDs to art-lead's sliced prop asset filenames in res://assets/props/.
	var art_aliases: PackedStringArray = _prop_asset_aliases(prop_id, state_name)
	for alias_name: String in art_aliases:
		candidates.append(PROPS_ASSETS_ROOT.path_join(alias_name))

	for path: String in candidates:
		var tex: Texture2D = _load_texture_safe(path)
		if tex != null:
			return tex
	return null


static func _prop_asset_aliases(prop_id: StringName, state_name: StringName) -> PackedStringArray:
	match prop_id:
		&"prop_noodle_bowl":
			return PackedStringArray(["prop_steaming_bowl.png", "prop_hot_bowl.png"])
		&"prop_warm_bag":
			return PackedStringArray(["prop_porridge_bag.png"])
		&"prop_tangerine":
			if state_name == &"peeled" or state_name == &"half_peel" or state_name == &"torn":
				return PackedStringArray(["prop_tangerine_peeled.png", "prop_tangerine_whole.png"])
			return PackedStringArray(["prop_tangerine_whole.png"])
		&"prop_phone":
			if state_name == &"face_down":
				return PackedStringArray(["prop_phone_flipped.png", "prop_phone_idle.png"])
			return PackedStringArray(["prop_phone_idle.png"])
		&"prop_calendar_note":
			return PackedStringArray(["prop_calendar_note.png"])
		&"prop_hot_cup":
			return PackedStringArray(["prop_hot_mug.png"])
		&"prop_riceball":
			return PackedStringArray(["prop_riceball.png"])
		&"prop_veg_bag":
			return PackedStringArray(["prop_veggie_bag.png"])
		&"prop_radio":
			return PackedStringArray(["prop_radio.png"])
		&"prop_desk_lamp":
			return PackedStringArray(["prop_desk_lamp.png"])
		&"prop_fold_seal":
			return PackedStringArray(["prop_envelope_stamp.png"])
		_:
			return PackedStringArray()


func _load_optional_layer_manifest(stage_id: StringName) -> Dictionary:
	var id_str: String = String(stage_id)
	var candidates: PackedStringArray = PackedStringArray([
		SCENE_ASSETS_ROOT.path_join(id_str).path_join("scene_layers.json"),
		CINEMA_ASSETS_ROOT.path_join(id_str).path_join("scene_layers.json"),
	])
	for path: String in candidates:
		if FileAccess.file_exists(path):
			var raw: String = FileAccess.get_file_as_string(path)
			var parser := JSON.new()
			if parser.parse(raw) == OK and parser.data is Dictionary:
				return parser.data as Dictionary
	return {}


func _apply_optional_light_mask(layered_dir: String, manifest_override: Dictionary) -> void:
	var custom_mask_path: String = String(manifest_override.get("beam_mask_path", ""))
	if custom_mask_path != "":
		var custom_tex: Texture2D = _load_texture_safe(custom_mask_path)
		if custom_tex != null:
			_sunbeam_material.set_shader_parameter(&"beam_mask", custom_tex)
			return
	var default_mask_file: String = layered_dir.path_join("06_light_mask.png")
	var file_tex: Texture2D = _load_texture_safe(default_mask_file)
	_sunbeam_material.set_shader_parameter(&"beam_mask", file_tex if file_tex != null else _default_beam_mask_tex)


func _texture_path_exists(res_path: String) -> bool:
	if ResourceLoader.exists(res_path):
		return true
	return FileAccess.file_exists(res_path)


func _load_texture_safe(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var loaded: Resource = load(res_path)
		if loaded is Texture2D:
			return loaded as Texture2D
	if FileAccess.file_exists(res_path):
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _make_shader_material(shader_path: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	if ResourceLoader.exists(shader_path):
		var sh: Resource = load(shader_path)
		if sh is Shader:
			mat.shader = sh as Shader
	return mat


func _mood_overrides_for_stage(spec: Dictionary[String, Variant]) -> Dictionary[String, Variant]:
	var out: Dictionary[String, Variant] = {}
	var keys: PackedStringArray = PackedStringArray([
		"canvas_modulate",
		"lamp_glow_color",
		"vignette_strength",
		"grain_amount",
		"warm_lift",
		"exposure",
		"rain_amount",
		"fog_amount",
		"steam_amount",
		"beam_strength",
		"beam_tint",
		"dust_amount",
		"light_phase",
	])
	for k: String in keys:
		if spec.has(k):
			out[k] = spec[k]
	return out


func _ensure_procedural_textures() -> void:
	if _white_tex == null:
		var img_w: Image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
		img_w.fill(Color.WHITE)
		_white_tex = ImageTexture.create_from_image(img_w)

	if _steam_noise_tex == null:
		_steam_noise_tex = _create_seamless_noise_texture(128)

	if _default_beam_mask_tex == null:
		_default_beam_mask_tex = _create_diagonal_beam_mask(128)

	if _default_glass_mask_tex == null:
		_default_glass_mask_tex = _create_soft_rect_mask(128)

	if _default_wipe_mask_tex == null:
		_default_wipe_mask_tex = _create_initial_wipe_mask(128, 72)

	if _default_rim_mask_tex == null:
		_default_rim_mask_tex = _create_edge_rim_mask(64)

	if _soft_glow_tex == null:
		_soft_glow_tex = _create_soft_radial_glow_texture(128)


func _create_warm_fallback_plate(spec: Dictionary[String, Variant]) -> ImageTexture:
	var top_col: Color = _dict_color(spec, "fallback_top", Color(0.24, 0.34, 0.40, 1.0))
	var bot_col: Color = _dict_color(spec, "fallback_bottom", Color(0.58, 0.48, 0.36, 1.0))
	var w: int = 160
	var h: int = 90
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y: int in range(h):
		var ty: float = float(y) / float(h - 1)
		var base_c: Color = top_col.lerp(bot_col, ty)
		for x: int in range(w):
			var tx: float = float(x) / float(w - 1)
			var warm_pool: float = exp(-((tx - 0.58) * (tx - 0.58) * 6.0 + (ty - 0.54) * (ty - 0.54) * 8.0))
			var col: Color = base_c.lerp(Color(0.95, 0.78, 0.52, 1.0), warm_pool * 0.32)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func _create_seamless_noise_texture(size_px: int) -> ImageTexture:
	var img: Image = Image.create(size_px, size_px, false, Image.FORMAT_R8)
	var inv: float = 1.0 / float(size_px)
	for y: int in range(size_px):
		var v: float = float(y) * inv * TAU
		for x: int in range(size_px):
			var u: float = float(x) * inv * TAU
			var n: float = 0.50 \
				+ 0.22 * sin(u * 2.0 + sin(v * 2.0)) \
				+ 0.16 * cos(v * 3.0 - u * 2.0) \
				+ 0.12 * sin((u + v) * 5.0)
			var val: float = clampf(n, 0.0, 1.0)
			img.set_pixel(x, y, Color(val, val, val, 1.0))
	return ImageTexture.create_from_image(img)


static func _create_diagonal_beam_mask(size_px: int) -> ImageTexture:
	var img: Image = Image.create(size_px, size_px, false, Image.FORMAT_R8)
	var inv: float = 1.0 / float(size_px - 1)
	for y: int in range(size_px):
		var v: float = float(y) * inv
		for x: int in range(size_px):
			var u: float = float(x) * inv
			# Diagonal window sunbeam sloping gently left-top toward right-bottom.
			var center_u: float = 0.24 + v * 0.48
			var half_w: float = 0.18 + v * 0.14
			var dist: float = absf(u - center_u) / maxf(half_w, 0.01)
			var band: float = clampf(1.0 - dist, 0.0, 1.0)
			band = band * band * (3.0 - 2.0 * band)
			var vertical: float = clampf(1.0 - v * 0.45, 0.0, 1.0)
			var val: float = clampf(band * vertical, 0.0, 1.0)
			img.set_pixel(x, y, Color(val, val, val, 1.0))
	return ImageTexture.create_from_image(img)


static func _create_soft_rect_mask(size_px: int) -> ImageTexture:
	var img: Image = Image.create(size_px, size_px, false, Image.FORMAT_R8)
	var inv: float = 1.0 / float(size_px - 1)
	for y: int in range(size_px):
		var v: float = float(y) * inv
		var fy: float = minf(v, 1.0 - v)
		var sy: float = clampf(fy / 0.18, 0.0, 1.0)
		sy = sy * sy * (3.0 - 2.0 * sy)
		for x: int in range(size_px):
			var u: float = float(x) * inv
			var fx: float = minf(u, 1.0 - u)
			var sx: float = clampf(fx / 0.18, 0.0, 1.0)
			sx = sx * sx * (3.0 - 2.0 * sx)
			var val: float = sx * sy
			img.set_pixel(x, y, Color(val, val, val, 1.0))
	return ImageTexture.create_from_image(img)


static func _create_initial_wipe_mask(w: int, h: int) -> ImageTexture:
	# R8 mask: 1.0 = fogged, 0.0 = wiped clear. Starts fogged with one faint organic previous streak.
	var img: Image = Image.create(w, h, false, Image.FORMAT_R8)
	img.fill(Color(1.0, 1.0, 1.0, 1.0))
	for y: int in range(h):
		var v: float = float(y) / float(h - 1)
		for x: int in range(w):
			var u: float = float(x) / float(w - 1)
			var dx: float = (u - 0.62) * 3.8
			var dy: float = (v - 0.46) * 2.2
			var d: float = sqrt(dx * dx + dy * dy)
			if d < 0.42:
				var clear_t: float = clampf(d / 0.42, 0.45, 1.0)
				img.set_pixel(x, y, Color(clear_t, clear_t, clear_t, 1.0))
	return ImageTexture.create_from_image(img)


static func _create_edge_rim_mask(size_px: int) -> ImageTexture:
	var img: Image = Image.create(size_px, size_px, false, Image.FORMAT_R8)
	var half: float = float(size_px) * 0.5
	for y: int in range(size_px):
		var dy: float = (float(y) + 0.5 - half) / half
		for x: int in range(size_px):
			var dx: float = (float(x) + 0.5 - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			var rim: float = clampf((r - 0.58) / 0.34, 0.0, 1.0) * clampf((1.05 - r) / 0.18, 0.0, 1.0)
			img.set_pixel(x, y, Color(rim, rim, rim, 1.0))
	return ImageTexture.create_from_image(img)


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


static func _dict_int(dict: Dictionary[String, Variant], key: String, fallback: int) -> int:
	var val: Variant = dict.get(key, fallback)
	if val is int or val is float:
		return int(val)
	return fallback


static func _dict_float(dict: Dictionary[String, Variant], key: String, fallback: float) -> float:
	var val: Variant = dict.get(key, fallback)
	if val is float or val is int:
		return float(val)
	return fallback


static func _dict_vec2(dict: Dictionary[String, Variant], key: String, fallback: Vector2) -> Vector2:
	var val: Variant = dict.get(key, fallback)
	if val is Vector2:
		return val
	return fallback


static func _dict_rect2(dict: Dictionary[String, Variant], key: String, fallback: Rect2) -> Rect2:
	var val: Variant = dict.get(key, fallback)
	if val is Rect2:
		return val
	return fallback


static func _dict_color(dict: Dictionary[String, Variant], key: String, fallback: Color) -> Color:
	var val: Variant = dict.get(key, fallback)
	if val is Color:
		return val
	return fallback


static func _dict_float_array(
	dict: Dictionary[String, Variant],
	key: String,
	fallback: PackedFloat32Array
) -> PackedFloat32Array:
	var val: Variant = dict.get(key, fallback)
	if val is PackedFloat32Array:
		return val
	return fallback


static func _untyped_dict_vec2(dict: Dictionary, key: String, fallback: Vector2) -> Vector2:
	var val: Variant = dict.get(key, fallback)
	if val is Vector2:
		return val
	if val is Array and (val as Array).size() >= 2:
		var arr: Array = val
		return Vector2(float(arr[0]), float(arr[1]))
	return fallback
