class_name ParallaxCamera25D
extends Node2D

## 2.5D Multi-Plane Parallax Rig & Virtual Camera for 《给明天留一份》.
## Single depth authority over ArtRoot and its 4 parallax depth groups:
##   group 0 (far):        0–1 px
##   group 1 (mid):        1–2 px
##   group 2 (hero):       2–4 px (interactive props & hit polygons share this transform)
##   group 3 (foreground): 4–8 px
## Uses frame-rate-independent exponential smoothing (1 - exp(-rate * dt)),
## 5% overscan framing clamp (zero black edges), and drag-time parallax freeze.

signal camera_pose_reached(cue_id: StringName)

const DESIGN_SIZE: Vector2 = Vector2(1280.0, 720.0)
const DESIGN_CENTER: Vector2 = Vector2(640.0, 360.0)
const OVERSCAN_SCALE: float = 1.05

const GROUP_FAR: int = 0
const GROUP_MID: int = 1
const GROUP_HERO: int = 2
const GROUP_FOREGROUND: int = 3

const DEFAULT_GROUP_MAX_PX: PackedFloat32Array = [1.0, 2.0, 4.0, 8.0]
const POINTER_DEADZONE: float = 0.04
const MIN_ZOOM: float = 1.0
const MAX_ZOOM: float = 1.18

@export_range(1.0, 20.0, 0.5) var parallax_smoothing_rate: float = 8.0
@export_range(1.0, 16.0, 0.5) var pose_smoothing_rate: float = 5.0
@export_range(0.0, 2.0, 0.05) var breath_amplitude_px: float = 0.65
@export_range(2.0, 20.0, 0.5) var breath_period_sec: float = 10.0
@export var track_viewport_pointer: bool = true

## Additive small shake/nudge offset applied after smoothing (owned by game-feel triggers).
var shake_offset: Vector2 = Vector2.ZERO

var _art_root: Node2D = null
var _group_max_px: PackedFloat32Array = PackedFloat32Array([1.0, 2.0, 4.0, 8.0])

var _registered_nodes: Array[Node2D] = []
var _registered_groups: PackedInt32Array = PackedInt32Array()
var _registered_base_positions: PackedVector2Array = PackedVector2Array()

var _pointer_target: Vector2 = Vector2.ZERO
var _pointer_current: Vector2 = Vector2.ZERO
var _reduced_motion: bool = false
var _gesture_frozen: bool = false
var _elapsed_sec: float = 0.0

var _target_pan: Vector2 = Vector2.ZERO
var _current_pan: Vector2 = Vector2.ZERO
var _target_zoom: float = 1.0
var _current_zoom: float = 1.0
var _active_cue_id: StringName = &"cam_wide"
var _cue_emitted: bool = true

var _camera_cues: Dictionary[StringName, Transform2D] = {}


func _ready() -> void:
	_ensure_art_root()
	_register_default_cues()
	_apply_transforms()


func _input(event: InputEvent) -> void:
	if not track_viewport_pointer or _reduced_motion or _gesture_frozen:
		return
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		_update_pointer_from_screen(mm.position)
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event
		_update_pointer_from_screen(sd.position)
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.pressed:
			_update_pointer_from_screen(st.position)


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	step_simulation(delta)


## Deterministic frame step exposed for both _process() and headless frame-rate parity tests.
func step_simulation(delta: float) -> void:
	if delta <= 0.0:
		return
	_ensure_art_root()

	if not _reduced_motion and not _gesture_frozen:
		_elapsed_sec = fmod(_elapsed_sec + delta, 3600.0)

	var pointer_goal: Vector2 = Vector2.ZERO if _reduced_motion else _pointer_target
	if not _gesture_frozen:
		var p_alpha: float = 1.0 - exp(-parallax_smoothing_rate * delta)
		_pointer_current = _pointer_current.lerp(pointer_goal, p_alpha)
		if _pointer_current.distance_to(pointer_goal) < 0.0005:
			_pointer_current = pointer_goal

	var pose_alpha: float = 1.0 - exp(-pose_smoothing_rate * delta)
	_current_pan = _current_pan.lerp(_target_pan, pose_alpha)
	_current_zoom = lerpf(_current_zoom, _target_zoom, pose_alpha)

	if not _cue_emitted:
		var pan_settled: bool = _current_pan.distance_to(_target_pan) < 0.15
		var zoom_settled: bool = absf(_current_zoom - _target_zoom) < 0.001
		if pan_settled and zoom_settled:
			_current_pan = _target_pan
			_current_zoom = _target_zoom
			_cue_emitted = true
			camera_pose_reached.emit(_active_cue_id)

	_apply_transforms()


func art_root() -> Node2D:
	_ensure_art_root()
	return _art_root


func set_pointer_normal(normalized_position: Vector2) -> void:
	var clamped: Vector2 = Vector2(
		clampf(normalized_position.x, -1.0, 1.0),
		clampf(normalized_position.y, -1.0, 1.0)
	)
	if clamped.length() < POINTER_DEADZONE:
		_pointer_target = Vector2.ZERO
	else:
		_pointer_target = clamped


func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled
	if _reduced_motion:
		_pointer_target = Vector2.ZERO
		_pointer_current = Vector2.ZERO
		shake_offset = Vector2.ZERO
		_apply_transforms()


func is_reduced_motion() -> bool:
	return _reduced_motion


func freeze_for_gesture(frozen: bool) -> void:
	_gesture_frozen = frozen


func is_gesture_frozen() -> bool:
	return _gesture_frozen


func set_group_max_pixels(max_px_per_group: PackedFloat32Array) -> void:
	if max_px_per_group.size() < 4:
		return
	_group_max_px = PackedFloat32Array([
		clampf(max_px_per_group[0], 0.0, 1.0),
		clampf(max_px_per_group[1], 0.0, 2.0),
		clampf(max_px_per_group[2], 0.0, 4.0),
		clampf(max_px_per_group[3], 0.0, 8.0),
	])
	_apply_transforms()


func register_parallax_layer(
	layer_node: Node2D,
	parallax_group: int,
	base_position: Vector2 = Vector2.ZERO
) -> void:
	if layer_node == null:
		return
	var clamped_group: int = clampi(parallax_group, GROUP_FAR, GROUP_FOREGROUND)
	for i: int in range(_registered_nodes.size()):
		if _registered_nodes[i] == layer_node:
			_registered_groups[i] = clamped_group
			_registered_base_positions[i] = base_position
			_apply_transforms()
			return
	_registered_nodes.append(layer_node)
	_registered_groups.append(clamped_group)
	_registered_base_positions.append(base_position)
	_apply_transforms()


func clear_parallax_layers() -> void:
	_registered_nodes.clear()
	_registered_groups = PackedInt32Array()
	_registered_base_positions = PackedVector2Array()


func register_camera_cue(cue_id: StringName, pose: Transform2D) -> void:
	if cue_id == &"":
		return
	_camera_cues[cue_id] = pose


func set_camera_cues(cues: Dictionary[StringName, Transform2D]) -> void:
	_register_default_cues()
	for key: StringName in cues.keys():
		_camera_cues[key] = cues[key]


func set_camera_cue(cue_id: StringName, immediate: bool = false) -> void:
	var target_id: StringName = cue_id if _camera_cues.has(cue_id) else &"cam_wide"
	_active_cue_id = target_id
	var pose: Transform2D = _camera_cues.get(target_id, Transform2D.IDENTITY)
	set_camera_pose(pose, immediate)


func set_camera_pose(pose: Transform2D, immediate: bool = false) -> void:
	var raw_scale: Vector2 = pose.get_scale()
	var zoom_value: float = clampf(maxf(raw_scale.x, raw_scale.y), MIN_ZOOM, MAX_ZOOM)
	var pan_value: Vector2 = _clamp_pan_to_overscan(pose.origin, zoom_value)

	_target_zoom = zoom_value
	_target_pan = pan_value
	_cue_emitted = false

	if immediate or _reduced_motion:
		_current_zoom = _target_zoom
		_current_pan = _target_pan
		_cue_emitted = true
		_apply_transforms()
		camera_pose_reached.emit(_active_cue_id)


func get_parallax_offset(parallax_group: int) -> Vector2:
	if _reduced_motion:
		return Vector2.ZERO
	var idx: int = clampi(parallax_group, GROUP_FAR, GROUP_FOREGROUND)
	var max_px: float = _group_max_px[idx]
	var sway: Vector2 = -_pointer_current * max_px
	if breath_amplitude_px > 0.0 and breath_period_sec > 0.0:
		var phase: float = (_elapsed_sec / breath_period_sec) * TAU
		var weight: float = max_px / 8.0
		sway.x += sin(phase) * breath_amplitude_px * weight
		sway.y += cos(phase * 0.5) * (breath_amplitude_px * 0.6) * weight
	return Vector2(clampf(sway.x, -max_px, max_px), clampf(sway.y, -max_px, max_px))


func get_current_zoom() -> float:
	return _current_zoom


func get_current_pan() -> Vector2:
	return _current_pan


func reset_camera(immediate: bool = true) -> void:
	_pointer_target = Vector2.ZERO
	_pointer_current = Vector2.ZERO
	shake_offset = Vector2.ZERO
	_active_cue_id = &"cam_wide"
	set_camera_pose(Transform2D.IDENTITY, immediate)


func prepare_shutdown() -> void:
	_gesture_frozen = true
	shake_offset = Vector2.ZERO
	clear_parallax_layers()


func _ensure_art_root() -> void:
	if _art_root != null and is_instance_valid(_art_root):
		return
	var existing: Node = get_node_or_null("ArtRoot")
	if existing is Node2D:
		_art_root = existing
		return
	_art_root = Node2D.new()
	_art_root.name = "ArtRoot"
	add_child(_art_root)


func _register_default_cues() -> void:
	_camera_cues = {
		&"cam_wide": Transform2D.IDENTITY,
		&"cam_window": Transform2D(0.0, Vector2(1.06, 1.06), 0.0, Vector2(28.0, 12.0)),
		&"cam_desk": Transform2D(0.0, Vector2(1.07, 1.07), 0.0, Vector2(-18.0, -14.0)),
		&"cam_table": Transform2D(0.0, Vector2(1.06, 1.06), 0.0, Vector2(-10.0, -16.0)),
		&"cam_closeup": Transform2D(0.0, Vector2(1.12, 1.12), 0.0, Vector2(-8.0, -18.0)),
		&"cam_stove": Transform2D(0.0, Vector2(1.08, 1.08), 0.0, Vector2(24.0, -8.0)),
		&"cam_door": Transform2D(0.0, Vector2(1.07, 1.07), 0.0, Vector2(-24.0, -4.0)),
		&"cam_stool": Transform2D(0.0, Vector2(1.06, 1.06), 0.0, Vector2(-22.0, -14.0)),
		&"cam_seat_settle": Transform2D(0.0, Vector2(1.03, 1.03), 0.0, Vector2(0.0, -8.0)),
	}


func _update_pointer_from_screen(screen_pos: Vector2) -> void:
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var vp_size: Vector2 = vp.get_visible_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return
	var norm_x: float = (screen_pos.x / vp_size.x) * 2.0 - 1.0
	var norm_y: float = (screen_pos.y / vp_size.y) * 2.0 - 1.0
	set_pointer_normal(Vector2(norm_x, norm_y))


func _clamp_pan_to_overscan(desired_pan: Vector2, zoom_value: float) -> Vector2:
	# Keeps 1280x720 viewport safely inside the 5% overscanned artwork even at max parallax.
	var effective_scale: float = zoom_value * OVERSCAN_SCALE
	var half_margin: Vector2 = DESIGN_CENTER * maxf(effective_scale - 1.0, 0.0)
	var max_pan_x: float = maxf(half_margin.x - 8.0, 0.0)
	var max_pan_y: float = maxf(half_margin.y - 8.0, 0.0)
	return Vector2(
		clampf(desired_pan.x, -max_pan_x, max_pan_x),
		clampf(desired_pan.y, -max_pan_y, max_pan_y)
	)


func _apply_transforms() -> void:
	if _art_root == null or not is_instance_valid(_art_root):
		return
	var clamped_shake: Vector2 = Vector2(
		clampf(shake_offset.x, -6.0, 6.0),
		clampf(shake_offset.y, -6.0, 6.0)
	)
	_art_root.scale = Vector2(_current_zoom, _current_zoom)
	_art_root.position = DESIGN_CENTER * (1.0 - _current_zoom) + _current_pan + clamped_shake

	var i: int = _registered_nodes.size() - 1
	while i >= 0:
		var node: Node2D = _registered_nodes[i]
		if node == null or not is_instance_valid(node):
			_registered_nodes.remove_at(i)
			_registered_groups.remove_at(i)
			_registered_base_positions.remove_at(i)
		else:
			var group_idx: int = _registered_groups[i]
			var base_pos: Vector2 = _registered_base_positions[i]
			node.position = base_pos + get_parallax_offset(group_idx)
		i -= 1
