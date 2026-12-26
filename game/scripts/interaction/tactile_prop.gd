class_name TactileProp
extends Area2D

## Physical daily-life tactile prop for 《给明天留一份》 (ZERO word-tiles, ZERO tutorial banners).
## Animates ONLY its visual child (never scaling the Area2D collision body), drives
## `res://shaders/diegetic_warm_rim.gdshader` for 1-second self-teaching and focus warmth,
## wires all 16 canonical Chinese prop visual states via `PropVisualStates`, and drives
## gesture-specific sensory life cues (tangerine peeling 0->3, warm_steam_rise intensity,
## foggy-glass interior glow, phone face-down muffled buzz, radio static clearing, wax stamp settle).

signal visual_state_changed(prop_id: StringName, state_name: StringName)
signal self_teach_played(prop_id: StringName)
signal life_cue_changed(prop_id: StringName, cue_metrics: Dictionary)
signal peel_stage_changed(prop_id: StringName, stage_index: int)
signal radio_clarity_changed(prop_id: StringName, clarity: float)

const DIEGETIC_RIM_SHADER_PATH: String = "res://shaders/diegetic_warm_rim.gdshader"
const WARM_STEAM_SHADER_PATH: String = "res://shaders/warm_steam_rise.gdshader"
const RIM_AMOUNT_REST: float = 0.0
const RIM_AMOUNT_HOVER: float = 0.45
const RIM_AMOUNT_PRESSED: float = 0.70
const RIM_AMOUNT_SELF_TEACH: float = 0.55
const DEFAULT_WARM_TINT: Color = Color(0.95, 0.71, 0.43, 1.0)
const PHONE_COOL_TINT: Color = Color(0.56, 0.65, 0.74, 1.0)

@export var prop_node_id: StringName = &""
@export var default_verb: NarrativeTypes.GestureVerb = NarrativeTypes.GestureVerb.HOLD
@export var visual_root_path: NodePath = NodePath()
@export var shadow_node_path: NodePath = NodePath()
@export var rim_target_path: NodePath = NodePath()
@export var condensation_painter_path: NodePath = NodePath()
@export var steam_sprite_path: NodePath = NodePath()
@export var rim_mask_texture: Texture2D = null
@export var rim_tint: Color = DEFAULT_WARM_TINT
@export var slide_axis: Vector2 = Vector2(0.0, -1.0)
@export_range(4.0, 160.0, 2.0) var max_drag_offset_px: float = 36.0
@export_range(0.0, 48.0, 2.0) var hitbox_padding_px: float = 16.0
@export var fallback_hitbox_size: Vector2 = Vector2(144.0, 144.0)
@export_range(0.4, 2.0, 0.05) var prop_weight: float = 1.0
@export var preserve_partial_progress: bool = false
@export var is_rotary_dial: bool = false
@export var is_stamp_prop: bool = false
@export var auto_apply_prop_defaults: bool = true
@export var state_textures: Dictionary[StringName, Texture2D] = {}

var _visual_item: CanvasItem = null
var _shadow_item: CanvasItem = null
var _rim_item: CanvasItem = null
var _rim_material: ShaderMaterial = null
var _condensation_painter: CondensationPainter = null
var _steam_sprite: Sprite2D = null
var _steam_material: ShaderMaterial = null
var _glow_sprite: Sprite2D = null

var _rest_captured: bool = false
var _rest_scale: Vector2 = Vector2.ONE
var _rest_position: Vector2 = Vector2.ZERO
var _rest_rotation: float = 0.0
var _rest_modulate: Color = Color.WHITE
var _shadow_rest_position: Vector2 = Vector2.ZERO
var _shadow_rest_modulate: Color = Color.WHITE

var _motion_tween: Tween = null
var _rim_tween: Tween = null
var _self_teach_tween: Tween = null
var _lamp_delay_tween: Tween = null
var _reduced_motion: bool = false
var _current_rim_amount: float = 0.0
var _current_state: StringName = &"default"
var _current_texture_path: String = ""
var _current_progress: float = 0.0
var _current_peel_stage: int = 0
var _current_radio_clarity: float = 0.0
var _current_steam_amount: float = 0.0
var _current_warm_glow: float = 0.0
var _current_vibration_amp: float = 0.0
var _vibration_clock_sec: float = 0.0
var _cached_fallback_mask: ImageTexture = null
static var _shared_soft_glow_tex: ImageTexture = null
static var _shared_steam_canvas_tex: ImageTexture = null


func _ready() -> void:
	set_process(false)
	_resolve_nodes()
	if auto_apply_prop_defaults and prop_node_id != &"":
		apply_canonical_defaults(prop_node_id)
	_capture_rest_pose()
	ensure_rim_material()
	_ensure_life_cue_nodes()
	_connect_condensation_painter()
	if _current_state == &"default" and prop_node_id != &"":
		apply_visual_state(PropVisualStates.get_default_state(prop_node_id))
	else:
		_refresh_life_cues(_current_progress)


func _process(delta: float) -> void:
	if _reduced_motion or _current_vibration_amp <= 0.001:
		return
	if not (_visual_item is Node2D):
		return
	# Authentic subtle phone vibration burst: 90 ms micro-buzz every 2.2 s (softened when face-down).
	_vibration_clock_sec = fmod(_vibration_clock_sec + delta, 2.2)
	var v2d: Node2D = _visual_item as Node2D
	if _motion_tween != null and _motion_tween.is_valid():
		return
	if _vibration_clock_sec < 0.09:
		var jitter_x: float = sin(_vibration_clock_sec * 180.0) * _current_vibration_amp
		v2d.position = _rest_position + Vector2(jitter_x, 0.0)
	elif v2d.position != _rest_position and not preserve_partial_progress:
		v2d.position = _rest_position


func _exit_tree() -> void:
	prepare_shutdown()


## Configures physical weight, slide axis, rotary/stamp traits, and default texture from
## `PropVisualStates` for any of the 16 canonical Chinese props (including Stage 3 aliases).
func apply_canonical_defaults(target_prop_id: StringName) -> void:
	prop_node_id = target_prop_id
	var traits: Dictionary[StringName, Variant] = PropVisualStates.get_prop_traits(target_prop_id)
	prop_weight = float(traits.get(&"weight", 1.0))
	preserve_partial_progress = bool(traits.get(&"preserve_partial", false))
	is_rotary_dial = bool(traits.get(&"is_rotary_dial", false))
	is_stamp_prop = bool(traits.get(&"is_stamp_prop", false))
	var axis_val: Variant = traits.get(&"slide_axis", Vector2(0.0, -1.0))
	if axis_val is Vector2:
		slide_axis = axis_val as Vector2
	max_drag_offset_px = float(traits.get(&"max_drag_offset_px", 36.0))
	var tint_val: Variant = traits.get(&"rim_tint", DEFAULT_WARM_TINT)
	if tint_val is Color:
		rim_tint = tint_val as Color
	var verb_val: Variant = traits.get(&"default_verb", NarrativeTypes.GestureVerb.HOLD)
	default_verb = int(verb_val) as NarrativeTypes.GestureVerb
	_ensure_life_cue_nodes()


## Programmatic binding hook for SceneStage25D / build_scenes.gd / headless tests.
func setup_bindings(
	visual: CanvasItem,
	shadow: CanvasItem = null,
	painter: CondensationPainter = null
) -> void:
	if visual != null:
		_visual_item = visual
		if _rim_item == null:
			_rim_item = visual
	if shadow != null:
		_shadow_item = shadow
	if painter != null:
		_condensation_painter = painter
		if _visual_item != null:
			_condensation_painter.bind_canvas_item(_visual_item)
		_connect_condensation_painter()
	_rest_captured = false
	_capture_rest_pose()
	ensure_rim_material()
	_ensure_life_cue_nodes()
	_refresh_life_cues(_current_progress)


func get_visual_item() -> CanvasItem:
	_resolve_nodes()
	return _visual_item


func get_condensation_painter() -> CondensationPainter:
	_resolve_nodes()
	return _condensation_painter


func get_steam_material() -> ShaderMaterial:
	_ensure_life_cue_nodes()
	return _steam_material


func get_current_rim_amount() -> float:
	return _current_rim_amount


func get_current_state() -> StringName:
	return _current_state


func get_current_texture_path() -> String:
	return _current_texture_path


func get_current_peel_stage() -> int:
	return _current_peel_stage


func get_current_steam_amount() -> float:
	return _current_steam_amount


func get_current_warm_glow() -> float:
	return _current_warm_glow


func get_current_radio_clarity() -> float:
	return _current_radio_clarity


func get_current_vibration_amp() -> float:
	return _current_vibration_amp


func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled
	if _rim_material != null:
		_rim_material.set_shader_parameter(&"reduced_motion", enabled)
	if _steam_material != null:
		_steam_material.set_shader_parameter(&"reduced_motion", enabled)
	if _condensation_painter != null:
		_condensation_painter.set_reduced_motion(enabled)
	_refresh_life_cues(_current_progress)


func ensure_rim_material() -> ShaderMaterial:
	_resolve_nodes()
	if _rim_item == null:
		return null
	# Glass wipe props keep condensation_wipe.gdshader on the glass surface; do not overwrite it.
	if _condensation_painter != null and _rim_item == _visual_item:
		if _rim_item.material is ShaderMaterial:
			var existing_mat: ShaderMaterial = _rim_item.material as ShaderMaterial
			if existing_mat.shader != null and existing_mat.shader.resource_path.ends_with("condensation_wipe.gdshader"):
				return null
	if _rim_material != null and _rim_item.material == _rim_material:
		return _rim_material
	if _rim_item.material is ShaderMaterial:
		var mat: ShaderMaterial = _rim_item.material as ShaderMaterial
		if mat.shader != null and mat.shader.resource_path.ends_with("diegetic_warm_rim.gdshader"):
			_rim_material = mat
			_configure_rim_uniforms(_rim_material)
			return _rim_material
	var shader: Shader = load(DIEGETIC_RIM_SHADER_PATH) as Shader
	if shader == null:
		return null
	var new_mat := ShaderMaterial.new()
	new_mat.shader = shader
	_configure_rim_uniforms(new_mat)
	_rim_item.material = new_mat
	_rim_material = new_mat
	return _rim_material


## Generous +hitbox_padding_px silhouette hit test in this prop's local coordinates.
func contains_local_point(local_pt: Vector2, extra_padding_px: float = 0.0) -> bool:
	_resolve_nodes()
	return area_contains_local_point(
		self,
		local_pt,
		_visual_item,
		hitbox_padding_px + extra_padding_px,
		fallback_hitbox_size
	)


## Hit test from a point in `art_root` coordinates (or global/canvas coordinates if art_root is null).
func contains_art_point(art_pt: Vector2, art_root: Node2D, extra_padding_px: float = 0.0) -> bool:
	var local_pt: Vector2 = art_point_to_local(art_pt, art_root)
	return contains_local_point(local_pt, extra_padding_px)


func art_point_to_local(art_pt: Vector2, art_root: Node2D) -> Vector2:
	if is_inside_tree():
		var world_pt: Vector2 = art_root.to_global(art_pt) if (art_root != null and art_root.is_inside_tree()) else art_pt
		return to_local(world_pt)
	return art_pt - position


## Returns the local bounding rect for surface painting (foggy glass) or focus framing.
func get_interaction_rect_local() -> Rect2:
	_resolve_nodes()
	return compute_area_rect_local(self, _visual_item, fallback_hitbox_size)


## Smoothly sets `diegetic_warm_rim.gdshader` `response_amount` (`0.0` rest, `0.45` hover, `0.70` pressed).
func set_rim_focus(amount: float, duration_sec: float = 0.14) -> void:
	var target: float = clampf(amount, 0.0, 1.0)
	_kill_self_teach_tween()
	var mat: ShaderMaterial = ensure_rim_material()
	if mat == null:
		_current_rim_amount = target
		return
	mat.set_shader_parameter(&"breath", 0.0)
	_kill_rim_tween()
	if _reduced_motion or duration_sec <= 0.0 or not is_inside_tree():
		_set_rim_amount_immediate(target)
		return
	if target > 0.0 and _current_rim_amount <= 0.001:
		_set_rim_amount_immediate(target * 0.35)
	_rim_tween = create_tween()
	_rim_tween.tween_method(_set_rim_amount_immediate, _current_rim_amount, target, duration_sec) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func clear_rim_focus(duration_sec: float = 0.18) -> void:
	set_rim_focus(RIM_AMOUNT_REST, duration_sec)


## 1-second zero-text self-teaching cue (art/05 §0.4 & §3.6):
## single 0.9 s warm rim breath (0 -> 1 -> 0, peak 0.55) + gentle physical material micro-cue.
func play_self_teach_cue() -> void:
	_resolve_nodes()
	_capture_rest_pose()
	var mat: ShaderMaterial = ensure_rim_material()
	_kill_self_teach_tween()
	_kill_rim_tween()

	if _condensation_painter != null:
		_condensation_painter.play_self_teach_slit()

	if mat != null:
		if _reduced_motion or not is_inside_tree():
			_set_rim_amount_immediate(RIM_AMOUNT_HOVER)
			mat.set_shader_parameter(&"breath", 0.0)
			if is_inside_tree():
				_self_teach_tween = create_tween()
				_self_teach_tween.tween_interval(0.9)
				_self_teach_tween.tween_callback(_set_rim_amount_immediate.bind(RIM_AMOUNT_REST))
		else:
			_self_teach_tween = create_tween()
			_self_teach_tween.tween_method(_set_self_teach_phase, 0.0, 1.0, 0.45) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			_self_teach_tween.tween_method(_set_self_teach_phase, 1.0, 0.0, 0.45) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			_self_teach_tween.tween_callback(_finish_self_teach_rim)

	if not _reduced_motion and is_inside_tree() and _visual_item is Node2D and _condensation_painter == null:
		var v2d: Node2D = _visual_item as Node2D
		if _motion_tween == null or not _motion_tween.is_valid():
			var nudge_dir: Vector2 = slide_axis.normalized() if slide_axis.length_squared() > 0.001 else Vector2(0.0, -1.0)
			var nudge_px: Vector2 = nudge_dir * 2.5
			_motion_tween = create_tween()
			_motion_tween.tween_property(v2d, "position", _rest_position + nudge_px, 0.22) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			_motion_tween.tween_property(v2d, "position", _rest_position, 0.28) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	self_teach_played.emit(prop_node_id)


## Small-tier press sink on visual child ONLY (collision polygon stays immovable).
func play_press_sink() -> void:
	_resolve_nodes()
	_capture_rest_pose()
	set_rim_focus(RIM_AMOUNT_PRESSED, 0.08)
	if _reduced_motion or not is_inside_tree():
		return
	if _visual_item is Node2D:
		var v2d: Node2D = _visual_item as Node2D
		_kill_motion_tween()
		var sink_scale: Vector2 = Vector2(_rest_scale.x * 1.03, _rest_scale.y * 0.97)
		var duration: float = clampf(0.08 * prop_weight, 0.05, 0.14)
		_motion_tween = create_tween()
		_motion_tween.tween_property(v2d, "scale", sink_scale, duration) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Smooth TRANS_BACK overshoot rebound snapping cleanly back to rest scale.
func play_release_rebound() -> void:
	_resolve_nodes()
	_capture_rest_pose()
	if _reduced_motion or not is_inside_tree():
		_snap_visual_scale_to_rest()
		return
	if _visual_item is Node2D:
		var v2d: Node2D = _visual_item as Node2D
		_kill_motion_tween()
		_motion_tween = create_tween()
		_motion_tween.tween_property(v2d, "scale", _rest_scale, 0.18) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_motion_tween.tween_callback(_snap_visual_scale_to_rest)


## Drives continuous real-life tactile weight, intermediate visual states, and shader life cues.
func apply_gesture_progress(
	progress: float,
	drag_vector_local: Vector2,
	verb: NarrativeTypes.GestureVerb
) -> void:
	_resolve_nodes()
	_capture_rest_pose()
	var p: float = clampf(progress, 0.0, 1.0)
	_current_progress = p

	# Rim warmth rises gently with physical commitment.
	var mat: ShaderMaterial = ensure_rim_material()
	if mat != null:
		_set_rim_amount_immediate(lerpf(RIM_AMOUNT_HOVER, 0.82, p))

	# Live progressive state transitions (tangerine 0->3, fog glass wiping, radio static, folding).
	if prop_node_id != &"":
		var progressive_state: StringName = PropVisualStates.state_for_progress(prop_node_id, p, verb)
		if progressive_state != &"" and progressive_state != _current_state and p > 0.02:
			apply_visual_state(progressive_state)
		else:
			_refresh_life_cues(p)

	if _reduced_motion or not (_visual_item is Node2D):
		return
	var v2d: Node2D = _visual_item as Node2D

	match verb:
		NarrativeTypes.GestureVerb.HOLD:
			# Warm cup / noodle bowl / thermos bag: gentle 2 px settled weight & shadow lift.
			v2d.position = _rest_position + Vector2(0.0, 2.0 * p * clampf(prop_weight, 0.6, 1.4))
			if _shadow_item is Node2D:
				var s2d: Node2D = _shadow_item as Node2D
				s2d.position = _shadow_rest_position + Vector2(0.0, 1.5 * p)
				s2d.modulate = Color(
					_shadow_rest_modulate.r,
					_shadow_rest_modulate.g,
					_shadow_rest_modulate.b,
					_shadow_rest_modulate.a * lerpf(1.0, 0.78, p)
				)
		NarrativeTypes.GestureVerb.POUR:
			# Floral thermos / kettle pouring: smooth weight-damped tilt (up to ~24 deg).
			var pour_dir: float = -1.0 if drag_vector_local.x < 0.0 else 1.0
			v2d.rotation = _rest_rotation + deg_to_rad(24.0) * p * pour_dir
			v2d.position = _rest_position + Vector2(8.0 * p * pour_dir, -4.0 * p)
		NarrativeTypes.GestureVerb.PEEL:
			if is_rotary_dial:
				# Old desk radio knob: smooth rotary angle following gesture progress.
				v2d.rotation = _rest_rotation + deg_to_rad(54.0) * p
			else:
				# Tangerine peel / calendar note / bag flap / folding paper.
				var axis: Vector2 = slide_axis.normalized() if slide_axis.length_squared() > 0.001 else Vector2(1.0, 0.0)
				var offset_len: float = minf(max_drag_offset_px, maxf(drag_vector_local.length() * 0.45, max_drag_offset_px * p))
				v2d.position = _rest_position + axis * offset_len
		NarrativeTypes.GestureVerb.WIPE:
			# CondensationPainter updates fog live; keep glass frame rock-steady.
			pass
		NarrativeTypes.GestureVerb.FLIP:
			v2d.scale = Vector2(_rest_scale.x * lerpf(1.0, 0.88, p), _rest_scale.y)
		NarrativeTypes.GestureVerb.PLACE:
			var clamped_drag: Vector2 = drag_vector_local.limit_length(max_drag_offset_px)
			v2d.position = _rest_position + clamped_drag * 0.35


## Celebrates gesture completion quietly (small tier default; zero screen shake, zero hit-stop).
func play_complete_feedback(verb: NarrativeTypes.GestureVerb) -> void:
	_resolve_nodes()
	_capture_rest_pose()
	_current_progress = 1.0
	clear_rim_focus(0.28)

	var cid: StringName = PropVisualStates.canonicalize_prop_id(prop_node_id)
	var target_state: StringName = _resolve_completion_state(cid, verb)

	# Authentic 0.35 s delayed stairwell sensor lamp warm-up (art/05 §2.7, zero strobe).
	if cid == &"prop_voice_lamp" and not _reduced_motion and is_inside_tree():
		apply_visual_state(&"waking")
		_kill_lamp_delay_tween()
		_lamp_delay_tween = create_tween()
		_lamp_delay_tween.tween_interval(0.35)
		_lamp_delay_tween.tween_callback(apply_visual_state.bind(target_state))
	elif cid == &"prop_phone" and verb == NarrativeTypes.GestureVerb.FLIP and not _reduced_motion and is_inside_tree() and _visual_item is Node2D:
		# Flip swaps to face_down texture right at the 0.09 s edge-on midpoint!
		var v2d_flip: Node2D = _visual_item as Node2D
		_kill_motion_tween()
		_motion_tween = create_tween()
		_motion_tween.tween_property(v2d_flip, "scale:x", _rest_scale.x * 0.08, 0.09) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_motion_tween.tween_callback(apply_visual_state.bind(&"face_down"))
		_motion_tween.tween_property(v2d_flip, "scale:x", _rest_scale.x, 0.09) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_motion_tween.parallel().tween_property(v2d_flip, "position", _rest_position, 0.12)
		_motion_tween.tween_callback(_snap_visual_to_rest_unless_preserved)
		return
	elif target_state != &"":
		apply_visual_state(target_state)

	if _reduced_motion or not is_inside_tree() or not (_visual_item is Node2D):
		_snap_visual_to_rest_unless_preserved()
		return

	var v2d: Node2D = _visual_item as Node2D
	_kill_motion_tween()

	if is_stamp_prop:
		# Finale paper & warm wax/ink stamp: tactile downward press + spring settle + +-2.5 deg organic mark.
		var slight_tilt: float = deg_to_rad(2.5)
		_motion_tween = create_tween()
		_motion_tween.tween_property(v2d, "scale", Vector2(_rest_scale.x * 1.05, _rest_scale.y * 0.94), 0.07) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_motion_tween.parallel().tween_property(v2d, "position", _rest_position + Vector2(0.0, 3.0), 0.07)
		_motion_tween.parallel().tween_property(v2d, "rotation", _rest_rotation + slight_tilt, 0.07)
		_motion_tween.tween_property(v2d, "position", _rest_position, 0.19) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_motion_tween.parallel().tween_property(v2d, "scale", _rest_scale, 0.20) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return

	if is_rotary_dial:
		# Old radio dial: subtle <= 2 deg damped detent settle as static clears cleanly.
		var detent_rot: float = v2d.rotation
		_motion_tween = create_tween()
		_motion_tween.tween_property(v2d, "rotation", detent_rot - deg_to_rad(1.6), 0.12) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_motion_tween.parallel().tween_property(v2d, "scale", _rest_scale, 0.16) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return

	# Subtle warm glow tint (<= 8% brightness change per art/05 §0.3) + smooth rebound settle.
	var settle_duration: float = clampf(0.18 * prop_weight, 0.14, 0.24)
	_motion_tween = create_tween()
	_motion_tween.tween_property(v2d, "scale", _rest_scale, settle_duration) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if not preserve_partial_progress:
		_motion_tween.parallel().tween_property(v2d, "position", _rest_position, settle_duration) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_motion_tween.parallel().tween_property(v2d, "rotation", _rest_rotation, settle_duration) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_motion_tween.parallel().tween_property(v2d, "modulate", _rest_modulate * Color(1.06, 1.04, 1.0, 1.0), 0.10)
	_motion_tween.tween_property(v2d, "modulate", _rest_modulate, 0.18)
	_motion_tween.tween_callback(_restore_shadow_to_rest)


## Smooth inertia settle when a gesture is released early or cancelled (no penalty).
func play_cancel_settle() -> void:
	_resolve_nodes()
	_capture_rest_pose()
	clear_rim_focus(0.18)
	if not preserve_partial_progress:
		_current_progress = 0.0
		_refresh_life_cues(0.0)
	if _reduced_motion or not is_inside_tree() or not (_visual_item is Node2D):
		_snap_visual_to_rest_unless_preserved()
		return
	var v2d: Node2D = _visual_item as Node2D
	_kill_motion_tween()
	var settle_sec: float = clampf(0.16 * prop_weight, 0.12, 0.22)
	_motion_tween = create_tween()
	_motion_tween.tween_property(v2d, "scale", _rest_scale, settle_sec) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if not preserve_partial_progress:
		_motion_tween.parallel().tween_property(v2d, "position", _rest_position, settle_sec) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if not is_rotary_dial:
			_motion_tween.parallel().tween_property(v2d, "rotation", _rest_rotation, settle_sec) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_motion_tween.tween_callback(_restore_shadow_to_rest)


## Swaps same-anchor state texture (explicit `state_textures` override -> `res://assets/props/` PNG
## -> cached painterly fallback) and refreshes all shader/life-cue intensities.
func apply_visual_state(state_name: StringName) -> void:
	_resolve_nodes()
	_current_state = state_name
	var tex: Texture2D = null
	_current_texture_path = ""
	if state_textures.has(state_name):
		tex = state_textures[state_name]
		if tex != null:
			_current_texture_path = tex.resource_path
	if tex == null and prop_node_id != &"":
		_current_texture_path = PropVisualStates.resolve_state_texture_path(prop_node_id, state_name)
		tex = PropVisualStates.resolve_state_texture(prop_node_id, state_name)

	if _visual_item is Sprite2D and tex != null:
		var sprite: Sprite2D = _visual_item as Sprite2D
		if sprite.texture != tex:
			sprite.texture = tex
			# Refresh silhouette rim mask whenever the sprite's shape changes across states.
			if rim_mask_texture == null:
				_cached_fallback_mask = null
				if _rim_material != null:
					_rim_material.set_shader_parameter(&"response_mask", _get_or_build_fallback_rim_mask())
	elif _visual_item is TextureRect and tex != null:
		(_visual_item as TextureRect).texture = tex

	_refresh_life_cues(_current_progress)
	visual_state_changed.emit(prop_node_id, state_name)


func prepare_shutdown() -> void:
	set_process(false)
	_kill_motion_tween()
	_kill_rim_tween()
	_kill_self_teach_tween()
	_kill_lamp_delay_tween()
	_current_vibration_amp = 0.0
	_set_rim_amount_immediate(RIM_AMOUNT_REST)
	_snap_visual_fully_to_rest()
	if _steam_material != null:
		_steam_material.set_shader_parameter(&"steam_amount", 0.0)
	if _condensation_painter != null:
		var cb := Callable(self, "_on_condensation_wipe_progress")
		if _condensation_painter.wipe_progress_changed.is_connected(cb):
			_condensation_painter.wipe_progress_changed.disconnect(cb)
		_condensation_painter.prepare_shutdown()


static func clear_shared_caches() -> void:
	_shared_soft_glow_tex = null
	_shared_steam_canvas_tex = null


## Shared generous +padding hit test reusable for both TactileProp and plain Stage Area2D nodes.
static func area_contains_local_point(
	area: Area2D,
	local_pt: Vector2,
	visual: CanvasItem,
	padding_px: float,
	fallback_size: Vector2
) -> bool:
	if area == null:
		return false
	var pad: float = maxf(0.0, padding_px)
	var found_collider: bool = false

	for child: Node in area.get_children():
		if child is CollisionPolygon2D:
			var cp: CollisionPolygon2D = child as CollisionPolygon2D
			if cp.disabled or cp.polygon.size() < 3:
				continue
			found_collider = true
			var poly_pt: Vector2 = cp.transform.affine_inverse() * local_pt
			if Geometry2D.is_point_in_polygon(poly_pt, cp.polygon):
				return true
			if pad > 0.0 and _distance_to_polygon_edges(poly_pt, cp.polygon) <= pad:
				return true
		elif child is CollisionShape2D:
			var cs: CollisionShape2D = child as CollisionShape2D
			if cs.disabled or cs.shape == null:
				continue
			found_collider = true
			var shape_pt: Vector2 = cs.transform.affine_inverse() * local_pt
			if _shape_contains_point(cs.shape, shape_pt, pad):
				return true

	if found_collider:
		return false
	var rect: Rect2 = compute_area_rect_local(area, visual, fallback_size)
	return rect.grow(pad).has_point(local_pt)


static func compute_area_rect_local(
	area: Area2D,
	visual: CanvasItem,
	fallback_size: Vector2
) -> Rect2:
	if area != null:
		for child: Node in area.get_children():
			if child is CollisionPolygon2D:
				var cp: CollisionPolygon2D = child as CollisionPolygon2D
				if not cp.disabled and cp.polygon.size() >= 3:
					var first_pt: Vector2 = cp.transform * cp.polygon[0]
					var bounds := Rect2(first_pt, Vector2.ZERO)
					for i: int in range(1, cp.polygon.size()):
						bounds = bounds.expand(cp.transform * cp.polygon[i])
					return bounds
			elif child is CollisionShape2D:
				var cs: CollisionShape2D = child as CollisionShape2D
				if not cs.disabled and cs.shape != null:
					var shape_rect: Rect2 = cs.shape.get_rect()
					return Rect2(cs.position + shape_rect.position, shape_rect.size)

	if visual is Sprite2D:
		var sp: Sprite2D = visual as Sprite2D
		if sp.texture != null:
			var r: Rect2 = sp.get_rect()
			return Rect2(sp.position + r.position * sp.scale, r.size * sp.scale)
	elif visual is Control:
		var ctrl: Control = visual as Control
		if ctrl.size.x > 1.0 and ctrl.size.y > 1.0:
			return Rect2(ctrl.position, ctrl.size)

	var safe_size: Vector2 = Vector2(maxf(fallback_size.x, 32.0), maxf(fallback_size.y, 32.0))
	return Rect2(-safe_size * 0.5, safe_size)


static func _shape_contains_point(shape: Shape2D, pt: Vector2, pad: float) -> bool:
	if shape is RectangleShape2D:
		var rect_shape: RectangleShape2D = shape as RectangleShape2D
		var half: Vector2 = rect_shape.size * 0.5 + Vector2(pad, pad)
		return absf(pt.x) <= half.x and absf(pt.y) <= half.y
	if shape is CircleShape2D:
		var circle_shape: CircleShape2D = shape as CircleShape2D
		var r: float = circle_shape.radius + pad
		return pt.length_squared() <= r * r
	if shape is CapsuleShape2D:
		var cap_shape: CapsuleShape2D = shape as CapsuleShape2D
		var half_seg: float = maxf(0.0, cap_shape.height * 0.5 - cap_shape.radius)
		var clamped_y: float = clampf(pt.y, -half_seg, half_seg)
		var r: float = cap_shape.radius + pad
		return pt.distance_squared_to(Vector2(0.0, clamped_y)) <= r * r
	var bounds: Rect2 = shape.get_rect().grow(pad)
	return bounds.has_point(pt)


static func _distance_to_polygon_edges(pt: Vector2, poly: PackedVector2Array) -> float:
	var best_sq: float = INF
	var count: int = poly.size()
	for i: int in range(count):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % count]
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(pt, a, b)
		var d_sq: float = pt.distance_squared_to(closest)
		if d_sq < best_sq:
			best_sq = d_sq
	return sqrt(best_sq)


func _resolve_completion_state(cid: StringName, verb: NarrativeTypes.GestureVerb) -> StringName:
	if cid == &"prop_desk_lamp":
		return PropVisualStates.get_next_cycle_state(cid, _current_state)
	if prop_node_id != &"":
		return PropVisualStates.get_completed_state(cid, verb)
	return &""


func _refresh_life_cues(progress: float) -> void:
	if prop_node_id == &"":
		return
	var cue: Dictionary[StringName, float] = PropVisualStates.compute_life_cue(
		prop_node_id,
		_current_state,
		progress,
		_reduced_motion
	)
	_current_steam_amount = float(cue.get(&"steam_amount", 0.0))
	_current_warm_glow = float(cue.get(&"warm_glow", 0.0))
	_current_vibration_amp = float(cue.get(&"vibration_amp", 0.0))
	set_process(not _reduced_motion and _current_vibration_amp > 0.001)

	var new_peel: int = int(roundf(float(cue.get(&"peel_stage", 0.0))))
	if new_peel != _current_peel_stage:
		_current_peel_stage = new_peel
		peel_stage_changed.emit(prop_node_id, _current_peel_stage)

	var new_clarity: float = float(cue.get(&"radio_clarity", 0.0))
	if not is_equal_approx(new_clarity, _current_radio_clarity):
		_current_radio_clarity = new_clarity
		radio_clarity_changed.emit(prop_node_id, _current_radio_clarity)

	# Drive `warm_steam_rise.gdshader` uniforms cleanly on heated props.
	if _steam_material != null and _steam_sprite != null:
		_steam_material.set_shader_parameter(&"steam_amount", _current_steam_amount)
		_steam_material.set_shader_parameter(&"rise_speed", float(cue.get(&"steam_rise_speed", 0.30)))
		_steam_material.set_shader_parameter(&"curl_amp", float(cue.get(&"steam_curl_amp", 0.09)))
		_steam_material.set_shader_parameter(&"reduced_motion", _reduced_motion)
		_steam_sprite.visible = _current_steam_amount > 0.01

	# Drive soft warm amber glow behind cleared glass / lit lamp / tuned radio / face-down phone.
	if _glow_sprite != null:
		_glow_sprite.visible = _current_warm_glow > 0.01
		_glow_sprite.modulate = Color(1.0, 0.84, 0.56, clampf(_current_warm_glow * 0.55, 0.0, 0.38))

	life_cue_changed.emit(prop_node_id, cue)


func _ensure_life_cue_nodes() -> void:
	_resolve_nodes()
	if prop_node_id == &"":
		return
	var cid: StringName = PropVisualStates.canonicalize_prop_id(prop_node_id)

	if PropVisualStates.supports_warm_steam(cid):
		if _steam_sprite == null:
			if steam_sprite_path != NodePath():
				_steam_sprite = get_node_or_null(steam_sprite_path) as Sprite2D
			if _steam_sprite == null:
				_steam_sprite = get_node_or_null("WarmSteamWisp") as Sprite2D
			if _steam_sprite == null:
				var traits: Dictionary[StringName, Variant] = PropVisualStates.get_prop_traits(cid)
				var s_offset: Vector2 = Vector2(0.0, -56.0)
				var off_v: Variant = traits.get(&"steam_offset", s_offset)
				if off_v is Vector2:
					s_offset = off_v as Vector2
				var s_size: Vector2 = Vector2(96.0, 144.0)
				var size_v: Variant = traits.get(&"steam_size", s_size)
				if size_v is Vector2:
					s_size = size_v as Vector2
				var sp := Sprite2D.new()
				sp.name = "WarmSteamWisp"
				sp.texture = _get_shared_steam_canvas_texture()
				sp.position = s_offset
				sp.scale = Vector2(s_size.x / 64.0, s_size.y / 64.0)
				sp.z_index = 2
				sp.visible = false
				add_child(sp)
				_steam_sprite = sp

		if _steam_sprite != null and _steam_material == null:
			if _steam_sprite.material is ShaderMaterial:
				_steam_material = _steam_sprite.material as ShaderMaterial
			else:
				var steam_shader: Shader = load(WARM_STEAM_SHADER_PATH) as Shader
				if steam_shader != null:
					var sm := ShaderMaterial.new()
					sm.shader = steam_shader
					sm.set_shader_parameter(&"steam_amount", 0.0)
					sm.set_shader_parameter(&"reduced_motion", _reduced_motion)
					_steam_sprite.material = sm
					_steam_material = sm

	if _glow_sprite == null:
		var needs_glow: bool = cid == &"prop_fog_glass" \
			or cid == &"prop_rain_window" \
			or cid == &"prop_desk_lamp" \
			or cid == &"prop_voice_lamp" \
			or cid == &"prop_radio" \
			or cid == &"prop_phone" \
			or cid == &"prop_noodle_bowl" \
			or cid == &"prop_hot_cup"
		if needs_glow:
			_glow_sprite = get_node_or_null("WarmDiegeticGlow") as Sprite2D
			if _glow_sprite == null:
				var gs := Sprite2D.new()
				gs.name = "WarmDiegeticGlow"
				gs.texture = _get_shared_soft_glow_texture()
				gs.z_index = -1
				gs.scale = Vector2(2.4, 2.4)
				gs.visible = false
				add_child(gs)
				_glow_sprite = gs


func _connect_condensation_painter() -> void:
	if _condensation_painter == null:
		return
	var cb := Callable(self, "_on_condensation_wipe_progress")
	if not _condensation_painter.wipe_progress_changed.is_connected(cb):
		_condensation_painter.wipe_progress_changed.connect(cb)


func _on_condensation_wipe_progress(_cleared_ratio: float, normalized_progress: float) -> void:
	_current_progress = clampf(normalized_progress, 0.0, 1.0)
	if prop_node_id != &"":
		var next_state: StringName = PropVisualStates.state_for_progress(
			prop_node_id,
			_current_progress,
			NarrativeTypes.GestureVerb.WIPE
		)
		if next_state != _current_state:
			apply_visual_state(next_state)
		else:
			_refresh_life_cues(_current_progress)


func _resolve_nodes() -> void:
	if _visual_item == null:
		if visual_root_path != NodePath():
			_visual_item = get_node_or_null(visual_root_path) as CanvasItem
		if _visual_item == null:
			for child: Node in get_children():
				if child.name == "WarmSteamWisp" or child.name == "WarmDiegeticGlow":
					continue
				if child is Sprite2D or child is TextureRect:
					_visual_item = child as CanvasItem
					break
	if _shadow_item == null and shadow_node_path != NodePath():
		_shadow_item = get_node_or_null(shadow_node_path) as CanvasItem
	if _rim_item == null:
		if rim_target_path != NodePath():
			_rim_item = get_node_or_null(rim_target_path) as CanvasItem
		if _rim_item == null:
			_rim_item = _visual_item
	if _condensation_painter == null:
		if condensation_painter_path != NodePath():
			_condensation_painter = get_node_or_null(condensation_painter_path) as CondensationPainter
		if _condensation_painter == null:
			for child: Node in get_children():
				if child is CondensationPainter:
					_condensation_painter = child as CondensationPainter
					break


func _capture_rest_pose() -> void:
	if _rest_captured:
		return
	if _visual_item is Node2D:
		var v2d: Node2D = _visual_item as Node2D
		_rest_scale = v2d.scale
		_rest_position = v2d.position
		_rest_rotation = v2d.rotation
		_rest_modulate = v2d.modulate
		_rest_captured = true
	if _shadow_item is Node2D:
		var s2d: Node2D = _shadow_item as Node2D
		_shadow_rest_position = s2d.position
		_shadow_rest_modulate = s2d.modulate


func _configure_rim_uniforms(mat: ShaderMaterial) -> void:
	var effective_tint: Color = rim_tint
	if PropVisualStates.canonicalize_prop_id(prop_node_id) == &"prop_phone" and rim_tint == DEFAULT_WARM_TINT:
		effective_tint = PHONE_COOL_TINT
	mat.set_shader_parameter(&"response_tint", effective_tint)
	mat.set_shader_parameter(&"response_amount", _current_rim_amount)
	mat.set_shader_parameter(&"breath", 0.0)
	mat.set_shader_parameter(&"reduced_motion", _reduced_motion)
	var mask_tex: Texture2D = rim_mask_texture if rim_mask_texture != null else _get_or_build_fallback_rim_mask()
	if mask_tex != null:
		mat.set_shader_parameter(&"response_mask", mask_tex)


func _get_or_build_fallback_rim_mask() -> ImageTexture:
	if _cached_fallback_mask != null:
		return _cached_fallback_mask
	const MASK_DIM: int = 64
	var bytes := PackedByteArray()
	bytes.resize(MASK_DIM * MASK_DIM)

	var source_img: Image = null
	if _rim_item is Sprite2D:
		var sp: Sprite2D = _rim_item as Sprite2D
		if sp.texture != null:
			source_img = sp.texture.get_image()

	if source_img != null and not source_img.is_empty():
		var resized: Image = source_img.duplicate() as Image
		if resized.is_compressed():
			resized.decompress()
		resized.resize(MASK_DIM, MASK_DIM, Image.INTERPOLATE_BILINEAR)
		var alpha_grid := PackedFloat32Array()
		alpha_grid.resize(MASK_DIM * MASK_DIM)
		var has_transparency: bool = false
		for y: int in range(MASK_DIM):
			for x: int in range(MASK_DIM):
				var a: float = resized.get_pixel(x, y).a
				alpha_grid[y * MASK_DIM + x] = a
				if a < 0.9:
					has_transparency = true
		if has_transparency:
			for y: int in range(MASK_DIM):
				for x: int in range(MASK_DIM):
					var center_a: float = alpha_grid[y * MASK_DIM + x]
					var min_neighbor: float = center_a
					for oy: int in range(-2, 3):
						var ny: int = clampi(y + oy, 0, MASK_DIM - 1)
						for ox: int in range(-2, 3):
							var nx: int = clampi(x + ox, 0, MASK_DIM - 1)
							min_neighbor = minf(min_neighbor, alpha_grid[ny * MASK_DIM + nx])
					var edge: float = clampf((center_a - min_neighbor) * 1.4, 0.0, 1.0)
					bytes[y * MASK_DIM + x] = clampi(int(roundf(edge * 255.0)), 0, 255)
			var edge_img: Image = Image.create_from_data(MASK_DIM, MASK_DIM, false, Image.FORMAT_R8, bytes)
			_cached_fallback_mask = ImageTexture.create_from_image(edge_img)
			return _cached_fallback_mask

	# Soft elliptical contour ring fallback when prop texture is opaque or unassigned.
	for y: int in range(MASK_DIM):
		var fy: float = (float(y) + 0.5) / float(MASK_DIM) * 2.0 - 1.0
		for x: int in range(MASK_DIM):
			var fx: float = (float(x) + 0.5) / float(MASK_DIM) * 2.0 - 1.0
			var r: float = sqrt(fx * fx + fy * fy)
			var ring: float = smoothstep(0.55, 0.88, r) * (1.0 - smoothstep(0.92, 1.05, r))
			bytes[y * MASK_DIM + x] = clampi(int(roundf(ring * 255.0)), 0, 255)
	var fallback_img: Image = Image.create_from_data(MASK_DIM, MASK_DIM, false, Image.FORMAT_R8, bytes)
	_cached_fallback_mask = ImageTexture.create_from_image(fallback_img)
	return _cached_fallback_mask


static func _get_shared_soft_glow_texture() -> ImageTexture:
	if _shared_soft_glow_tex != null:
		return _shared_soft_glow_tex
	const DIM: int = 64
	var img: Image = Image.create(DIM, DIM, false, Image.FORMAT_RGBA8)
	for y: int in range(DIM):
		var fy: float = (float(y) + 0.5) / float(DIM) * 2.0 - 1.0
		for x: int in range(DIM):
			var fx: float = (float(x) + 0.5) / float(DIM) * 2.0 - 1.0
			var d: float = clampf(sqrt(fx * fx + fy * fy), 0.0, 1.0)
			var a: float = pow(1.0 - d, 2.2)
			img.set_pixel(x, y, Color(1.0, 0.86, 0.62, a))
	_shared_soft_glow_tex = ImageTexture.create_from_image(img)
	return _shared_soft_glow_tex


static func _get_shared_steam_canvas_texture() -> ImageTexture:
	if _shared_steam_canvas_tex != null:
		return _shared_steam_canvas_tex
	var img: Image = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(1.0, 1.0, 1.0, 1.0))
	_shared_steam_canvas_tex = ImageTexture.create_from_image(img)
	return _shared_steam_canvas_tex


func _set_rim_amount_immediate(value: float) -> void:
	_current_rim_amount = clampf(value, 0.0, 1.0)
	if _rim_material != null:
		_rim_material.set_shader_parameter(&"response_amount", _current_rim_amount)


func _set_self_teach_phase(phase: float) -> void:
	var p: float = clampf(phase, 0.0, 1.0)
	_current_rim_amount = RIM_AMOUNT_SELF_TEACH * p
	if _rim_material != null:
		_rim_material.set_shader_parameter(&"response_amount", _current_rim_amount)
		_rim_material.set_shader_parameter(&"breath", p)


func _finish_self_teach_rim() -> void:
	_set_rim_amount_immediate(RIM_AMOUNT_REST)
	if _rim_material != null:
		_rim_material.set_shader_parameter(&"breath", 0.0)


func _snap_visual_scale_to_rest() -> void:
	if _rest_captured and _visual_item is Node2D:
		(_visual_item as Node2D).scale = _rest_scale


func _snap_visual_to_rest_unless_preserved() -> void:
	if not _rest_captured:
		return
	if _visual_item is Node2D:
		var v2d: Node2D = _visual_item as Node2D
		v2d.scale = _rest_scale
		v2d.modulate = _rest_modulate
		if not preserve_partial_progress:
			v2d.position = _rest_position
			if not is_rotary_dial:
				v2d.rotation = _rest_rotation
	_restore_shadow_to_rest()


func _snap_visual_fully_to_rest() -> void:
	if not _rest_captured:
		return
	if _visual_item is Node2D:
		var v2d: Node2D = _visual_item as Node2D
		v2d.scale = _rest_scale
		v2d.position = _rest_position
		v2d.rotation = _rest_rotation
		v2d.modulate = _rest_modulate
	_restore_shadow_to_rest()


func _restore_shadow_to_rest() -> void:
	if _rest_captured and _shadow_item is Node2D:
		var s2d: Node2D = _shadow_item as Node2D
		s2d.position = _shadow_rest_position
		s2d.modulate = _shadow_rest_modulate


func _kill_motion_tween() -> void:
	if _motion_tween != null and _motion_tween.is_valid():
		_motion_tween.kill()
	_motion_tween = null


func _kill_rim_tween() -> void:
	if _rim_tween != null and _rim_tween.is_valid():
		_rim_tween.kill()
	_rim_tween = null


func _kill_self_teach_tween() -> void:
	if _self_teach_tween != null and _self_teach_tween.is_valid():
		_self_teach_tween.kill()
	_self_teach_tween = null


func _kill_lamp_delay_tween() -> void:
	if _lamp_delay_tween != null and _lamp_delay_tween.is_valid():
		_lamp_delay_tween.kill()
	_lamp_delay_tween = null
