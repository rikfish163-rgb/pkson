class_name HeartResourceCursor3D
extends Node3D

enum MorphState { CYLINDER = 0, PEN = 1, WEDGE = 2, SEAL = 3 }

const MAX_HEARTS: int = 54
const TRAIL_CAPACITY: int = 96
const FLIGHT_CAPACITY: int = 72
const MIN_GROWTH: float = 0.65
const MAX_GROWTH: float = 1.45
const BASE_GROWTH_LOW: float = 0.72
const BASE_GROWTH_HIGH: float = 1.32

const LEVEL_HEART_COUNTS: Array[int] = [20, 28, 36, 44, 54]
const COLOR_COOL_RED: Color = Color("#B52D29")
const COLOR_WARM_RED: Color = Color("#E02B24")
const EMISSION_COOL: Color = Color("#7A1A16")
const EMISSION_WARM: Color = Color("#D63026")
const LIGHT_COOL: Color = Color("#E07468")
const LIGHT_WARM: Color = Color("#FFA06E")
const STAMP_COLOR: Color = Color("#C8362E")
const STAMP_EMISSION: Color = Color("#8A201B")
const FLIGHT_OUT_COLOR_COOL: Color = Color("#D93B32")
const FLIGHT_OUT_COLOR_WARM: Color = Color("#FF4E3D")
const FLIGHT_IN_COLOR_CORE: Color = Color("#FF6D52")
const FLIGHT_IN_COLOR_GOLD: Color = Color("#FFB882")

const STAMP_EXIT_DURATION: float = 0.44
const STAMP_Y_OFFSET: float = 0.009

var _initialized: bool = false
var _heart_mesh: ArrayMesh
var _heart_material: StandardMaterial3D
var _stamp_material: StandardMaterial3D
var _flight_material: StandardMaterial3D
var _cursor_mm: MultiMesh
var _cursor_multi: MultiMeshInstance3D
var _trail_mm: MultiMesh
var _trail_multi: MultiMeshInstance3D
var _flight_mm: MultiMesh
var _flight_multi: MultiMeshInstance3D
var _warm_light: OmniLight3D

# Heart cluster state (MAX_HEARTS slots, stable tier mapping so growth never reshuffles)
var _positions: Array[Vector3] = []
var _velocities: Array[Vector3] = []
var _rotations: Array[Vector3] = []
var _scales: Array[Vector3] = []
var _phases: Array[float] = []
var _presence: Array[float] = []

# Paper stamp pool (world-space via top_level = true)
var _stamp_positions: Array[Vector3] = []
var _stamp_rotations: Array[Vector3] = []
var _stamp_scales: Array[Vector3] = []
var _stamp_target_scales: Array[float] = []
var _stamp_tags: Array[int] = []
var _stamp_active: Array[bool] = []
var _stamp_exiting: Array[bool] = []
var _stamp_age: Array[float] = []
var _stamp_exit_age: Array[float] = []
var _stamp_next_order: int = 0
var _stamp_order: Array[int] = []

# Bidirectional Bezier flying hearts pool (world-space via top_level = true)
var _flight_active: Array[bool] = []
var _flight_is_incoming: Array[bool] = []
var _flight_from: Array[Vector3] = []
var _flight_to: Array[Vector3] = []
var _flight_ctrl: Array[Vector3] = []
var _flight_elapsed: Array[float] = []
var _flight_delay: Array[float] = []
var _flight_duration: Array[float] = []
var _flight_scale: Array[float] = []
var _flight_phase: Array[float] = []
var _flight_color: Array[Color] = []
var _flight_cursor_idx: int = 0

# Logical & smoothed visual state
var _morph_state: int = MorphState.CYLINDER
var _love_level: int = 0
var _love_growth: float = BASE_GROWTH_LOW
var _display_growth: float = BASE_GROWTH_LOW
var _visible_hearts: int = 20
var _target_world_pos: Vector3 = Vector3.ZERO
var _has_target_pos: bool = false
var _follow_velocity: Vector3 = Vector3.ZERO

var _visual_time: float = 0.0
var _pulse_offset: float = 0.0
var _pulse_velocity: float = 0.0
var _pulse_light_boost: float = 0.0
var _light_morph_weight: float = 1.0
var _reduced_motion: bool = false


func _ready() -> void:
	_build_visuals()
	if not _has_target_pos:
		_target_world_pos = global_position if is_inside_tree() else position
		_has_target_pos = true
	_sync_material_and_light(0.0)
	_apply_cursor_transforms()


func _process(delta: float) -> void:
	step_visuals(delta)


func _build_visuals() -> void:
	if _initialized:
		return
	_initialized = true

	_heart_mesh = _make_plump_heart_mesh()

	_heart_material = StandardMaterial3D.new()
	_heart_material.albedo_color = COLOR_COOL_RED
	_heart_material.roughness = 0.36
	_heart_material.metallic = 0.0
	_heart_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_heart_material.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	_heart_material.rim_enabled = true
	_heart_material.rim = 0.24
	_heart_material.rim_tint = 0.65
	_heart_material.emission_enabled = true
	_heart_material.emission = EMISSION_COOL
	_heart_material.emission_energy_multiplier = 0.14

	_stamp_material = StandardMaterial3D.new()
	_stamp_material.albedo_color = STAMP_COLOR
	_stamp_material.roughness = 0.44
	_stamp_material.metallic = 0.0
	_stamp_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_stamp_material.emission_enabled = true
	_stamp_material.emission = STAMP_EMISSION
	_stamp_material.emission_energy_multiplier = 0.08

	_flight_material = StandardMaterial3D.new()
	_flight_material.albedo_color = Color.WHITE
	_flight_material.vertex_color_use_as_albedo = true
	_flight_material.roughness = 0.22
	_flight_material.metallic = 0.0
	_flight_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_flight_material.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	_flight_material.emission_enabled = true
	_flight_material.emission = Color("#FF6A48")
	_flight_material.emission_energy_multiplier = 0.34

	_cursor_mm = MultiMesh.new()
	_cursor_mm.transform_format = MultiMesh.TRANSFORM_3D
	_cursor_mm.mesh = _heart_mesh
	_cursor_mm.instance_count = MAX_HEARTS
	_cursor_multi = MultiMeshInstance3D.new()
	_cursor_multi.name = "HeartCursor54"
	_cursor_multi.multimesh = _cursor_mm
	_cursor_multi.material_override = _heart_material
	_cursor_multi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_cursor_multi)

	_trail_mm = MultiMesh.new()
	_trail_mm.transform_format = MultiMesh.TRANSFORM_3D
	_trail_mm.mesh = _heart_mesh
	_trail_mm.instance_count = TRAIL_CAPACITY
	_trail_multi = MultiMeshInstance3D.new()
	_trail_multi.name = "HeartStampTrail96"
	_trail_multi.multimesh = _trail_mm
	_trail_multi.material_override = _stamp_material
	_trail_multi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_multi.top_level = true
	add_child(_trail_multi)
	_trail_multi.transform = Transform3D.IDENTITY

	_flight_mm = MultiMesh.new()
	_flight_mm.transform_format = MultiMesh.TRANSFORM_3D
	_flight_mm.use_colors = true
	_flight_mm.mesh = _heart_mesh
	_flight_mm.instance_count = FLIGHT_CAPACITY
	_flight_multi = MultiMeshInstance3D.new()
	_flight_multi.name = "HeartFlightStreams72"
	_flight_multi.multimesh = _flight_mm
	_flight_multi.material_override = _flight_material
	_flight_multi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flight_multi.top_level = true
	add_child(_flight_multi)
	_flight_multi.transform = Transform3D.IDENTITY

	_warm_light = OmniLight3D.new()
	_warm_light.name = "HeartWarmGlow"
	_warm_light.position = Vector3(0.0, 0.36, 0.0)
	_warm_light.light_color = LIGHT_COOL
	_warm_light.light_energy = 0.24
	_warm_light.omni_range = 1.45
	_warm_light.omni_attenuation = 1.65
	_warm_light.shadow_enabled = false
	add_child(_warm_light)

	_positions.resize(MAX_HEARTS)
	_velocities.resize(MAX_HEARTS)
	_rotations.resize(MAX_HEARTS)
	_scales.resize(MAX_HEARTS)
	_phases.resize(MAX_HEARTS)
	_presence.resize(MAX_HEARTS)

	for i: int in range(MAX_HEARTS):
		var initial_present: float = 1.0 if i < _visible_hearts else 0.0
		_presence[i] = initial_present
		_positions[i] = _target_position(i, _display_growth)
		_velocities[i] = Vector3.ZERO
		_rotations[i] = _target_rotation(i)
		_scales[i] = _target_scale(i, _display_growth) * initial_present
		_phases[i] = float(i) * 0.43

	_stamp_positions.resize(TRAIL_CAPACITY)
	_stamp_rotations.resize(TRAIL_CAPACITY)
	_stamp_scales.resize(TRAIL_CAPACITY)
	_stamp_target_scales.resize(TRAIL_CAPACITY)
	_stamp_tags.resize(TRAIL_CAPACITY)
	_stamp_active.resize(TRAIL_CAPACITY)
	_stamp_exiting.resize(TRAIL_CAPACITY)
	_stamp_age.resize(TRAIL_CAPACITY)
	_stamp_exit_age.resize(TRAIL_CAPACITY)
	_stamp_order.resize(TRAIL_CAPACITY)

	for i: int in range(TRAIL_CAPACITY):
		_stamp_positions[i] = Vector3.ZERO
		_stamp_rotations[i] = Vector3.ZERO
		_stamp_scales[i] = Vector3.ZERO
		_stamp_target_scales[i] = 0.0
		_stamp_tags[i] = -1
		_stamp_active[i] = false
		_stamp_exiting[i] = false
		_stamp_age[i] = 0.0
		_stamp_exit_age[i] = 0.0
		_stamp_order[i] = 0
		_update_stamp_instance(i)

	_flight_active.resize(FLIGHT_CAPACITY)
	_flight_is_incoming.resize(FLIGHT_CAPACITY)
	_flight_from.resize(FLIGHT_CAPACITY)
	_flight_to.resize(FLIGHT_CAPACITY)
	_flight_ctrl.resize(FLIGHT_CAPACITY)
	_flight_elapsed.resize(FLIGHT_CAPACITY)
	_flight_delay.resize(FLIGHT_CAPACITY)
	_flight_duration.resize(FLIGHT_CAPACITY)
	_flight_scale.resize(FLIGHT_CAPACITY)
	_flight_phase.resize(FLIGHT_CAPACITY)
	_flight_color.resize(FLIGHT_CAPACITY)

	for i: int in range(FLIGHT_CAPACITY):
		_flight_active[i] = false
		_flight_is_incoming[i] = false
		_flight_from[i] = Vector3.ZERO
		_flight_to[i] = Vector3.ZERO
		_flight_ctrl[i] = Vector3.ZERO
		_flight_elapsed[i] = 0.0
		_flight_delay[i] = 0.0
		_flight_duration[i] = 0.55
		_flight_scale[i] = 0.0
		_flight_phase[i] = float(i) * 0.61
		_flight_color[i] = FLIGHT_OUT_COLOR_COOL
		_update_flight_instance_hidden(i)

	_sync_material_and_light(0.0)
	_apply_cursor_transforms()


# --- Frozen Public API ---

func set_love_progress(level: int, growth: float) -> void:
	_build_visuals()
	var clamped_level: int = clampi(level, 0, LEVEL_HEART_COUNTS.size() - 1)
	var clamped_growth: float = clampf(growth, MIN_GROWTH, MAX_GROWTH)
	var grew: bool = clamped_level > _love_level or clamped_growth > _love_growth + 0.03
	_love_level = clamped_level
	_love_growth = clamped_growth
	_visible_hearts = LEVEL_HEART_COUNTS[clamped_level]
	if grew:
		_trigger_absorption_pulse(0.14)


func get_love_growth() -> float:
	return _love_growth


func get_love_level() -> int:
	return _love_level


func get_visible_heart_count() -> int:
	return _visible_hearts


func set_active_hearts(count: int) -> void:
	_build_visuals()
	_visible_hearts = clampi(count, 1, MAX_HEARTS)


func set_morph_state(state: int) -> void:
	_build_visuals()
	var clamped_state: int = clampi(state, MorphState.CYLINDER, MorphState.SEAL)
	if clamped_state != _morph_state:
		_morph_state = clamped_state
		# Gentle tactile pop when switching tools
		_pulse_velocity += 0.9


func get_morph_state() -> int:
	return _morph_state


func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled


func set_target_world_pos(pos: Vector3) -> void:
	_target_world_pos = pos
	_has_target_pos = true


func snap_to_world_pos(pos: Vector3) -> void:
	_target_world_pos = pos
	_has_target_pos = true
	_follow_velocity = Vector3.ZERO
	if is_inside_tree():
		global_position = pos
	else:
		position = pos


func spawn_heart_stamp(world_pos: Vector3, tag: int) -> void:
	_build_visuals()
	var slot: int = _acquire_stamp_slot()
	var warm_t: float = _warmth_t(_display_growth)
	var base_s: float = lerpf(0.32, 0.44, warm_t) + float(slot % 4) * 0.03
	_stamp_positions[slot] = Vector3(world_pos.x, world_pos.y + STAMP_Y_OFFSET + float(slot % 3) * 0.0012, world_pos.z)
	_stamp_rotations[slot] = Vector3(deg_to_rad(-90.0), float((slot % 7) - 3) * 0.14, 0.0)
	_stamp_scales[slot] = Vector3.ONE * (base_s * 0.25)
	_stamp_target_scales[slot] = base_s
	_stamp_tags[slot] = tag
	_stamp_active[slot] = true
	_stamp_exiting[slot] = false
	_stamp_age[slot] = 0.0
	_stamp_exit_age[slot] = 0.0
	_stamp_next_order += 1
	_stamp_order[slot] = _stamp_next_order
	_update_stamp_instance(slot)


func clear_stamps_for_tag(tag: int) -> void:
	_build_visuals()
	for i: int in range(TRAIL_CAPACITY):
		if _stamp_active[i] and _stamp_tags[i] == tag and not _stamp_exiting[i]:
			_stamp_exiting[i] = true
			_stamp_exit_age[i] = 0.0


func launch_hearts_to(from_pos: Vector3, to_pos: Vector3, count: int) -> void:
	_build_visuals()
	var n: int = clampi(count, 1, 24)
	var warm_t: float = _warmth_t(_display_growth)
	var dist: float = maxf(from_pos.distance_to(to_pos), 0.35)
	var dir_xz: Vector3 = Vector3(to_pos.x - from_pos.x, 0.0, to_pos.z - from_pos.z)
	var perp: Vector3 = Vector3(-dir_xz.z, 0.0, dir_xz.x)
	if perp.length_squared() < 0.0001:
		perp = Vector3.RIGHT
	else:
		perp = perp.normalized()

	for k: int in range(n):
		var slot: int = _acquire_flight_slot()
		var spread: float = (float(k) - float(n - 1) * 0.5) / maxf(1.0, float(n) * 0.5)
		var jitter: float = sin(float(slot) * 2.17 + float(k) * 1.41)
		var start_p: Vector3 = from_pos + Vector3(jitter * 0.06, 0.20 + float(k % 3) * 0.07, cos(float(slot) * 1.73) * 0.06)
		var end_p: Vector3 = to_pos + perp * (spread * 0.08) + Vector3(0.0, 0.06 + jitter * 0.04, 0.0)
		var mid: Vector3 = (start_p + end_p) * 0.5
		var arc_h: float = clampf(dist * 0.44 + 0.32 + absf(spread) * 0.16, 0.42, 1.55)
		var ctrl_p: Vector3 = mid + perp * (spread * 0.32 + jitter * 0.12) + Vector3(0.0, arc_h, 0.0)

		_flight_active[slot] = true
		_flight_is_incoming[slot] = false
		_flight_from[slot] = start_p
		_flight_to[slot] = end_p
		_flight_ctrl[slot] = ctrl_p
		_flight_elapsed[slot] = 0.0
		_flight_delay[slot] = float(k) * 0.036
		_flight_duration[slot] = 0.52 + float(k % 4) * 0.06 + clampf(dist * 0.08, 0.0, 0.28)
		_flight_scale[slot] = lerpf(0.28, 0.42, warm_t) + float(k % 3) * 0.03
		_flight_phase[slot] = float(slot) * 0.77
		_flight_color[slot] = FLIGHT_OUT_COLOR_COOL.lerp(FLIGHT_OUT_COLOR_WARM, clampf(warm_t + jitter * 0.12, 0.0, 1.0))


func absorb_love_from(from_pos: Vector3, count: int) -> void:
	_build_visuals()
	var n: int = clampi(count, 1, 24)
	var cursor_world: Vector3 = _get_cursor_world_pos()
	var dist: float = maxf(from_pos.distance_to(cursor_world), 0.35)
	var dir_xz: Vector3 = Vector3(cursor_world.x - from_pos.x, 0.0, cursor_world.z - from_pos.z)
	var perp: Vector3 = Vector3(-dir_xz.z, 0.0, dir_xz.x)
	if perp.length_squared() < 0.0001:
		perp = Vector3.RIGHT
	else:
		perp = perp.normalized()

	for k: int in range(n):
		var slot: int = _acquire_flight_slot()
		var spread: float = (float(k) - float(n - 1) * 0.5) / maxf(1.0, float(n) * 0.5)
		var jitter: float = sin(float(slot) * 3.13 + float(k) * 1.91)
		var start_p: Vector3 = from_pos + Vector3(jitter * 0.08, 0.14 + float(k % 3) * 0.08, cos(float(slot) * 2.11) * 0.08)
		var end_p: Vector3 = cursor_world + Vector3(0.0, 0.34, 0.0)
		var mid: Vector3 = (start_p + end_p) * 0.5
		# High generous arc so receiving love back feels celebratory and distinct
		var arc_h: float = clampf(dist * 0.56 + 0.52 + absf(spread) * 0.24, 0.65, 2.05)
		var ctrl_p: Vector3 = mid + perp * (spread * 0.48 + jitter * 0.14) + Vector3(0.0, arc_h, 0.0)

		_flight_active[slot] = true
		_flight_is_incoming[slot] = true
		_flight_from[slot] = start_p
		_flight_to[slot] = end_p
		_flight_ctrl[slot] = ctrl_p
		_flight_elapsed[slot] = 0.0
		_flight_delay[slot] = float(k) * 0.048
		_flight_duration[slot] = 0.62 + float(k % 4) * 0.07 + clampf(dist * 0.09, 0.0, 0.30)
		_flight_scale[slot] = 0.34 + float(k % 3) * 0.045
		_flight_phase[slot] = float(slot) * 0.91
		var gold_mix: float = clampf(0.28 + 0.38 * (0.5 + 0.5 * jitter), 0.0, 0.72)
		_flight_color[slot] = FLIGHT_IN_COLOR_CORE.lerp(FLIGHT_IN_COLOR_GOLD, gold_mix)


func step_visuals(delta: float) -> void:
	_build_visuals()
	var total_dt: float = clampf(delta, 0.0, 0.05)
	_visual_time += total_dt

	# Sub-step spring integration so frame drops / PNG capture stalls never blow up to NaN/Inf
	if _has_target_pos and total_dt > 0.0:
		var cur_pos: Vector3 = _get_cursor_world_pos()
		if not cur_pos.is_finite():
			cur_pos = _target_world_pos
			_follow_velocity = Vector3.ZERO
		if not _follow_velocity.is_finite():
			_follow_velocity = Vector3.ZERO
		var rem: float = total_dt
		var follow_k: float = 120.0
		var follow_d: float = 20.0
		while rem > 0.0001:
			var h: float = minf(rem, 0.016)
			var f_force: Vector3 = (_target_world_pos - cur_pos) * follow_k - _follow_velocity * follow_d
			_follow_velocity += f_force * h
			_follow_velocity = _follow_velocity.limit_length(45.0)
			cur_pos += _follow_velocity * h
			rem -= h
		if not cur_pos.is_finite():
			cur_pos = _target_world_pos
			_follow_velocity = Vector3.ZERO
		if is_inside_tree():
			global_position = cur_pos
		else:
			position = cur_pos

	var dt: float = total_dt

	# Smooth growth & absorption pulse spring
	var growth_blend: float = 1.0 if dt <= 0.0 else clampf(dt * 5.2, 0.0, 1.0)
	_display_growth = lerpf(_display_growth, _love_growth, growth_blend)

	if dt > 0.0:
		var pulse_spring: float = -_pulse_offset * 95.0 - _pulse_velocity * 11.5
		_pulse_velocity += pulse_spring * dt
		_pulse_offset = clampf(_pulse_offset + _pulse_velocity * dt, -0.06, 0.30)
		_pulse_light_boost = maxf(0.0, _pulse_light_boost - dt * 1.9)

	# Keep world-space MultiMeshes anchored at world origin
	if is_inside_tree():
		_trail_multi.global_transform = Transform3D.IDENTITY
		_flight_multi.global_transform = Transform3D.IDENTITY

	# Step heart cluster morph & spring dynamics
	var pulse_scale: float = 1.0 + _pulse_offset
	var motion_mul: float = 0.25 if _reduced_motion else 1.0
	var breath_global: float = sin(_visual_time * 2.2) * 0.016 * motion_mul
	if _morph_state == MorphState.CYLINDER or _morph_state == MorphState.SEAL:
		pulse_scale += breath_global

	var active_count: int = _visible_hearts
	var rot_blend: float = clampf(dt * 11.5, 0.0, 1.0)
	var scale_blend: float = clampf(dt * 10.5, 0.0, 1.0)
	var presence_speed: float = dt * 6.8

	for i: int in range(MAX_HEARTS):
		var want_present: float = 1.0 if i < active_count else 0.0
		if dt > 0.0:
			_presence[i] = move_toward(_presence[i], want_present, presence_speed)
		var pres_eased: float = _presence[i] * _presence[i] * (3.0 - 2.0 * _presence[i])

		var tgt_pos: Vector3 = _target_position(i, _display_growth) * pulse_scale
		var tgt_rot: Vector3 = _target_rotation(i)
		var tgt_scale: Vector3 = _target_scale(i, _display_growth) * (pulse_scale * pres_eased)

		if dt > 0.0:
			var stiffness: float = 22.0
			var damping: float = 8.4
			var accel: Vector3 = (tgt_pos - _positions[i]) * stiffness - _velocities[i] * damping
			_velocities[i] += accel * dt
			_positions[i] += _velocities[i] * dt
			_rotations[i] = _rotations[i].lerp(tgt_rot, rot_blend)
			_scales[i] = _scales[i].lerp(tgt_scale, scale_blend)
		else:
			_positions[i] = tgt_pos
			_rotations[i] = tgt_rot
			_scales[i] = tgt_scale

		# Subtle organic breathing hover in idle-friendly states
		var bob_pos: Vector3 = _positions[i]
		var bob_rot: Vector3 = _rotations[i]
		if not _reduced_motion:
			if _morph_state == MorphState.CYLINDER:
				bob_pos.y += sin(_visual_time * 2.1 + _phases[i]) * 0.012
				bob_rot.y += sin(_visual_time * 1.45 + _phases[i]) * 0.07
			elif _morph_state == MorphState.SEAL:
				bob_pos.y += sin(_visual_time * 1.7 + _phases[i]) * 0.006
			elif _morph_state == MorphState.PEN:
				bob_pos.y += sin(_visual_time * 2.6 + _phases[i] * 0.5) * 0.004

		_cursor_mm.set_instance_transform(
			i,
			Transform3D(Basis.from_euler(bob_rot).scaled(_scales[i]), bob_pos)
		)

	_step_stamps(dt)
	_step_flights(dt)
	_sync_material_and_light(dt)


func get_active_stamp_count() -> int:
	var total: int = 0
	for active: bool in _stamp_active:
		if active:
			total += 1
	return total


func get_active_flight_count() -> int:
	var total: int = 0
	for active: bool in _flight_active:
		if active:
			total += 1
	return total


func cleanup() -> void:
	if is_instance_valid(_cursor_multi):
		_cursor_multi.queue_free()
	if is_instance_valid(_trail_multi):
		_trail_multi.queue_free()
	if is_instance_valid(_flight_multi):
		_flight_multi.queue_free()
	if is_instance_valid(_warm_light):
		_warm_light.queue_free()
	_cursor_multi = null
	_trail_multi = null
	_flight_multi = null
	_warm_light = null
	_cursor_mm = null
	_trail_mm = null
	_flight_mm = null
	_heart_mesh = null
	_heart_material = null
	_stamp_material = null
	_flight_material = null
	_positions.clear()
	_velocities.clear()
	_rotations.clear()
	_scales.clear()
	_phases.clear()
	_presence.clear()
	_stamp_positions.clear()
	_stamp_rotations.clear()
	_stamp_scales.clear()
	_stamp_target_scales.clear()
	_stamp_tags.clear()
	_stamp_active.clear()
	_stamp_exiting.clear()
	_stamp_age.clear()
	_stamp_exit_age.clear()
	_stamp_order.clear()
	_flight_active.clear()
	_flight_is_incoming.clear()
	_flight_from.clear()
	_flight_to.clear()
	_flight_ctrl.clear()
	_flight_elapsed.clear()
	_flight_delay.clear()
	_flight_duration.clear()
	_flight_scale.clear()
	_flight_phase.clear()
	_flight_color.clear()
	_initialized = false


# --- Internal Helpers ---

func _get_cursor_world_pos() -> Vector3:
	return global_position if is_inside_tree() else position


func _warmth_t(growth: float) -> float:
	return clampf((growth - BASE_GROWTH_LOW) / (BASE_GROWTH_HIGH - BASE_GROWTH_LOW), 0.0, 1.0)


func _growth_radius_mul(growth: float) -> float:
	return lerpf(0.66, 1.34, clampf((growth - BASE_GROWTH_LOW) / (BASE_GROWTH_HIGH - BASE_GROWTH_LOW), -0.15, 1.25))


func _growth_height_mul(growth: float) -> float:
	return lerpf(0.76, 1.24, clampf((growth - BASE_GROWTH_LOW) / (BASE_GROWTH_HIGH - BASE_GROWTH_LOW), -0.15, 1.25))


func _growth_heart_mul(growth: float) -> float:
	return lerpf(0.76, 1.22, clampf((growth - BASE_GROWTH_LOW) / (BASE_GROWTH_HIGH - BASE_GROWTH_LOW), -0.15, 1.25))


func _trigger_absorption_pulse(impulse: float) -> void:
	_pulse_velocity = minf(_pulse_velocity + impulse * 12.0, 3.4)
	_pulse_offset = minf(_pulse_offset + impulse * 0.25, 0.22)
	_pulse_light_boost = clampf(_pulse_light_boost + impulse * 2.2, 0.0, 1.2)


func _sync_material_and_light(dt: float) -> void:
	var warm_t: float = _warmth_t(_display_growth)
	if _heart_material != null:
		_heart_material.albedo_color = COLOR_COOL_RED.lerp(COLOR_WARM_RED, warm_t)
		_heart_material.emission = EMISSION_COOL.lerp(EMISSION_WARM, warm_t)
		var base_em: float = lerpf(0.14, 0.30, warm_t)
		_heart_material.emission_energy_multiplier = base_em + _pulse_light_boost * 0.18
		_heart_material.roughness = lerpf(0.36, 0.22, warm_t)

	if _flight_material != null:
		_flight_material.emission_energy_multiplier = lerpf(0.28, 0.56, warm_t) + _pulse_light_boost * 0.20

	var target_light_w: float = 1.0 if (_morph_state == MorphState.CYLINDER or _morph_state == MorphState.SEAL) else 0.18
	if dt > 0.0:
		_light_morph_weight = lerpf(_light_morph_weight, target_light_w, clampf(dt * 6.0, 0.0, 1.0))
	else:
		_light_morph_weight = target_light_w

	if _warm_light != null:
		var breathe: float = 1.0 if _reduced_motion else (1.0 + sin(_visual_time * 2.0) * 0.12)
		var base_energy: float = lerpf(0.22, 0.72, warm_t)
		_warm_light.light_color = LIGHT_COOL.lerp(LIGHT_WARM, warm_t)
		_warm_light.light_energy = (base_energy * _light_morph_weight * breathe) + _pulse_light_boost * 0.34
		_warm_light.omni_range = lerpf(1.30, 2.40, warm_t)
		var ly: float = 0.24 if _morph_state == MorphState.SEAL else 0.40 * _growth_height_mul(_display_growth)
		_warm_light.position = Vector3(0.0, ly, 0.0)


func _apply_cursor_transforms() -> void:
	if _cursor_mm == null:
		return
	for i: int in range(MAX_HEARTS):
		_cursor_mm.set_instance_transform(
			i,
			Transform3D(Basis.from_euler(_rotations[i]).scaled(_scales[i]), _positions[i])
		)


func _step_stamps(dt: float) -> void:
	for i: int in range(TRAIL_CAPACITY):
		if not _stamp_active[i]:
			continue
		_stamp_age[i] += dt
		if _stamp_exiting[i]:
			_stamp_exit_age[i] += dt
			var t_exit: float = clampf(_stamp_exit_age[i] / STAMP_EXIT_DURATION, 0.0, 1.0)
			var ease_exit: float = 1.0 - t_exit * t_exit
			_stamp_positions[i].y += dt * 0.14
			_stamp_rotations[i].y += dt * 1.4
			_stamp_scales[i] = Vector3.ONE * (_stamp_target_scales[i] * ease_exit)
			if t_exit >= 1.0 or _stamp_scales[i].x < 0.01:
				_stamp_active[i] = false
				_stamp_exiting[i] = false
				_stamp_scales[i] = Vector3.ZERO
		else:
			var t_in: float = clampf(_stamp_age[i] / 0.14, 0.0, 1.0)
			var pop: float = 1.0 + sin(t_in * PI) * 0.14 if t_in < 1.0 else 1.0
			var target_v: Vector3 = Vector3.ONE * (_stamp_target_scales[i] * pop)
			if dt > 0.0:
				_stamp_scales[i] = _stamp_scales[i].lerp(target_v, clampf(dt * 18.0, 0.0, 1.0))
			else:
				_stamp_scales[i] = Vector3.ONE * _stamp_target_scales[i]
		_update_stamp_instance(i)


func _step_flights(dt: float) -> void:
	var cursor_target: Vector3 = _get_cursor_world_pos() + Vector3(0.0, 0.34 * _growth_height_mul(_display_growth), 0.0)
	for i: int in range(FLIGHT_CAPACITY):
		if not _flight_active[i]:
			continue
		if _flight_delay[i] > 0.0:
			_flight_delay[i] -= dt
			_update_flight_instance_hidden(i)
			continue
		_flight_elapsed[i] += dt
		var u: float = clampf(_flight_elapsed[i] / maxf(_flight_duration[i], 0.05), 0.0, 1.0)
		var eased: float = _flight_ease(u, _flight_is_incoming[i])
		var end_pos: Vector3 = cursor_target if _flight_is_incoming[i] else _flight_to[i]
		var inv: float = 1.0 - eased
		var pos: Vector3 = (inv * inv) * _flight_from[i] + (2.0 * inv * eased) * _flight_ctrl[i] + (eased * eased) * end_pos

		# Tangent direction for graceful nose-forward tumble
		var tan_v: Vector3 = 2.0 * inv * (_flight_ctrl[i] - _flight_from[i]) + 2.0 * eased * (end_pos - _flight_ctrl[i])
		var basis: Basis = Basis.IDENTITY
		var tan_len: float = tan_v.length()
		if tan_len > 0.05 and is_finite(tan_len):
			var forward: Vector3 = tan_v / tan_len
			var up_ref: Vector3 = Vector3.UP if absf(forward.y) < 0.85 else Vector3.RIGHT
			if forward.cross(up_ref).length_squared() > 0.01:
				basis = Basis.looking_at(forward, up_ref)
		var flutter: float = sin(_visual_time * 9.5 + _flight_phase[i]) * (0.28 if not _reduced_motion else 0.05)
		basis = basis.rotated(Vector3.UP, flutter)

		# Envelope scale: quick bloom out, plump mid-flight, soft tuck-in on arrival
		var env: float = sin(u * PI)
		var s_val: float = _flight_scale[i] * lerpf(0.32, 1.18, clampf(env * 1.15, 0.0, 1.0))
		if u >= 1.0:
			_flight_active[i] = false
			_update_flight_instance_hidden(i)
			if _flight_is_incoming[i]:
				_trigger_absorption_pulse(0.11)
			continue

		_flight_mm.set_instance_transform(i, Transform3D(basis.scaled(Vector3.ONE * s_val), pos))
		_flight_mm.set_instance_color(i, _flight_color[i])


func _flight_ease(u: float, is_incoming: bool) -> float:
	if is_incoming:
		# Ease-in accelerate softly into cursor for satisfying magnetic absorption
		return u * u * (2.2 - 1.2 * u)
	# Outgoing gentle arc ease-out into warm object
	return 1.0 - pow(1.0 - u, 2.15)


func _acquire_stamp_slot() -> int:
	var oldest_idx: int = 0
	var oldest_order: int = _stamp_order[0]
	for i: int in range(TRAIL_CAPACITY):
		if not _stamp_active[i]:
			return i
		if _stamp_order[i] < oldest_order:
			oldest_order = _stamp_order[i]
			oldest_idx = i
	return oldest_idx


func _acquire_flight_slot() -> int:
	for attempt: int in range(FLIGHT_CAPACITY):
		var idx: int = (_flight_cursor_idx + attempt) % FLIGHT_CAPACITY
		if not _flight_active[idx]:
			_flight_cursor_idx = (idx + 1) % FLIGHT_CAPACITY
			return idx
	var fallback: int = _flight_cursor_idx
	_flight_cursor_idx = (_flight_cursor_idx + 1) % FLIGHT_CAPACITY
	return fallback


func _update_stamp_instance(index: int) -> void:
	if _trail_mm == null:
		return
	_trail_mm.set_instance_transform(
		index,
		Transform3D(Basis.from_euler(_stamp_rotations[index]).scaled(_stamp_scales[index]), _stamp_positions[index])
	)


func _update_flight_instance_hidden(index: int) -> void:
	if _flight_mm == null:
		return
	_flight_mm.set_instance_transform(index, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3.ZERO))


# --- Four Distinct Morph Formulations (Stable Tier Slot Mapping) ---

func _target_position(index: int, growth: float) -> Vector3:
	var r_mul: float = _growth_radius_mul(growth)
	var h_mul: float = _growth_height_mul(growth)
	match _morph_state:
		MorphState.PEN:
			return _pen_position(index, r_mul, h_mul)
		MorphState.WEDGE:
			return _wedge_position(index, r_mul, h_mul)
		MorphState.SEAL:
			return _seal_position(index, r_mul, h_mul)
		_:
			return _cylinder_position(index, r_mul, h_mul)


func _cylinder_position(index: int, r_mul: float, h_mul: float) -> Vector3:
	# Tier A (0..19): slender core column (4 rings × 5)
	if index < 20:
		var ring: int = int(index / 5)
		var slot: int = index % 5
		var ang: float = TAU * float(slot) / 5.0 + float(ring) * 0.62
		var r: float = 0.145 * r_mul
		var y: float = lerpf(0.09, 0.66, float(ring) / 3.0) * h_mul
		return Vector3(cos(ang) * r, y, sin(ang) * r)
	# Tier B (20..27): inner-mid thickening collars (2 rings × 4)
	if index < 28:
		var j: int = index - 20
		var ring_b: int = int(j / 4)
		var slot_b: int = j % 4
		var ang_b: float = TAU * float(slot_b) / 4.0 + float(ring_b) * (PI * 0.25)
		var r_b: float = 0.23 * r_mul
		var y_b: float = lerpf(0.20, 0.56, float(ring_b)) * h_mul
		return Vector3(cos(ang_b) * r_b, y_b, sin(ang_b) * r_b)
	# Tier C (28..35): base & upper shoulder collars (2 rings × 4)
	if index < 36:
		var j2: int = index - 28
		var ring_c: int = int(j2 / 4)
		var slot_c: int = j2 % 4
		var ang_c: float = TAU * float(slot_c) / 4.0 + 0.39 + float(ring_c) * 0.78
		var r_c: float = 0.26 * r_mul
		var y_c: float = (0.10 if ring_c == 0 else 0.74) * h_mul
		return Vector3(cos(ang_c) * r_c, y_c, sin(ang_c) * r_c)
	# Tier D (36..43): plush outer ring (6) + axial spine caps (2)
	if index < 44:
		var j3: int = index - 36
		if j3 < 6:
			var ang_d: float = TAU * float(j3) / 6.0 + 0.26
			return Vector3(cos(ang_d) * 0.31 * r_mul, 0.41 * h_mul, sin(ang_d) * 0.31 * r_mul)
		var cap_y: float = 0.84 * h_mul if j3 == 6 else 0.08 * h_mul
		return Vector3(0.0, cap_y, 0.0)
	# Tier E (44..53): full lush outer halo (8) + twin crown hearts (2)
	var j4: int = index - 44
	if j4 < 8:
		var ang_e: float = TAU * float(j4) / 8.0 + float(j4 % 2) * 0.14
		var r_e: float = 0.34 * r_mul
		var y_e: float = lerpf(0.24, 0.62, float(j4 % 2)) * h_mul
		return Vector3(cos(ang_e) * r_e, y_e, sin(ang_e) * r_e)
	var side_e: float = -1.0 if j4 == 8 else 1.0
	return Vector3(side_e * 0.09 * r_mul, 0.90 * h_mul, 0.0)


func _pen_position(index: int, r_mul: float, h_mul: float) -> Vector3:
	var tilt: float = deg_to_rad(32.0)
	var axis_x: float = sin(tilt)
	var axis_y: float = cos(tilt)
	var base_y: float = 0.055
	# Index 0: crisp hero nib near paper
	if index == 0:
		return Vector3(0.0, base_y, 0.0)
	# Tier A (1..19): sleek core fountain-pen shaft
	if index < 20:
		var k: int = index - 1
		var layer: int = int(k / 3)
		var slot: int = k % 3
		var t: float = float(layer + 1) / 7.0
		var r: float = lerpf(0.036, 0.105, smoothstep(0.0, 0.45, t)) * r_mul
		var ang: float = TAU * float(slot) / 3.0 + float(layer) * 0.92
		var along: float = lerpf(0.16, 1.24, t) * h_mul
		var local_x: float = cos(ang) * r
		var local_z: float = sin(ang) * r
		return Vector3(axis_x * along + local_x, axis_y * along + base_y, local_z)
	# Tier B..E (20..53): fuller ergonomic grip & lush crown barrel
	var m: int = index - 20
	var layer_m: int = int(m / 4)
	var slot_m: int = m % 4
	var tm: float = clampf(float(layer_m) / 8.0, 0.0, 1.0)
	var rm: float = lerpf(0.145, 0.185, sin(tm * PI * 0.85)) * r_mul
	var ang_m: float = TAU * float(slot_m) / 4.0 + float(layer_m) * 0.72
	var along_m: float = lerpf(0.28, 1.28, tm) * h_mul
	var lx: float = cos(ang_m) * rm
	var lz: float = sin(ang_m) * rm
	return Vector3(axis_x * along_m + lx, axis_y * along_m + base_y, lz)


func _wedge_position(index: int, r_mul: float, h_mul: float) -> Vector3:
	# Tight triangular prism wedge pointing downward along Y to split false words
	if index < 20:
		var side: float = -1.0 if index < 10 else 1.0
		var row: int = index % 10
		var t: float = float(row) / 9.0
		var spread: float = lerpf(0.032, 0.22, t) * r_mul
		var wy: float = lerpf(0.07, 0.78, t) * h_mul
		var wz: float = float((row % 3) - 1) * 0.08 * r_mul
		return Vector3(side * spread, wy, wz)
	var k: int = index - 20
	var side_k: float = -1.0 if (k % 2) == 0 else 1.0
	var row_k: int = int(k / 2)
	var tk: float = clampf(float(row_k) / 16.0, 0.0, 1.0)
	var depth_tier: float = float((row_k % 3) - 1)
	var spread_k: float = lerpf(0.06, 0.30, tk) * r_mul
	var wy_k: float = lerpf(0.11, 0.86, tk) * h_mul
	var wz_k: float = depth_tier * lerpf(0.09, 0.16, tk) * r_mul
	return Vector3(side_k * spread_k, wy_k, wz_k)


func _seal_position(index: int, r_mul: float, h_mul: float) -> Vector3:
	# Broad, flat, plump wax-seal stamp with raised central grip knob
	# Tier A (0..19): compact wax disk (10 outer rim + 6 inner ring + 4 knob)
	if index < 10:
		var ang: float = TAU * float(index) / 10.0
		var r: float = 0.27 * r_mul
		return Vector3(cos(ang) * r, 0.095, sin(ang) * r)
	if index < 16:
		var j: int = index - 10
		var ang2: float = TAU * float(j) / 6.0 + 0.28
		var r2: float = 0.145 * r_mul
		return Vector3(cos(ang2) * r2, 0.125, sin(ang2) * r2)
	if index < 20:
		var j2: int = index - 16
		var ang3: float = TAU * float(j2) / 4.0 + 0.4
		return Vector3(cos(ang3) * 0.075 * r_mul, (0.28 if j2 < 2 else 0.36) * h_mul, sin(ang3) * 0.075 * r_mul)
	# Tier B (20..27): fuller wax edge skirt (8)
	if index < 28:
		var j3: int = index - 20
		var ang4: float = TAU * float(j3) / 8.0 + 0.19
		var r4: float = 0.33 * r_mul
		return Vector3(cos(ang4) * r4, 0.088, sin(ang4) * r4)
	# Tier C (28..35): scalloped upper wax collar (8)
	if index < 36:
		var j4: int = index - 28
		var ang5: float = TAU * float(j4) / 8.0 + 0.39
		var r5: float = 0.22 * r_mul
		return Vector3(cos(ang5) * r5, 0.165, sin(ang5) * r5)
	# Tier D (36..43): raised stamp neck + cap crown (8)
	if index < 44:
		var j5: int = index - 36
		var ang6: float = TAU * float(j5) / 6.0
		if j5 < 6:
			return Vector3(cos(ang6) * 0.115 * r_mul, 0.35 * h_mul, sin(ang6) * 0.115 * r_mul)
		var top_y: float = 0.47 * h_mul if j5 == 6 else 0.145
		return Vector3(0.0, top_y, 0.0)
	# Tier E (44..53): lavish wide wax seal outer halo (10)
	var j6: int = index - 44
	var ang7: float = TAU * float(j6) / 10.0 + 0.31
	var r7: float = 0.39 * r_mul
	return Vector3(cos(ang7) * r7, 0.095 + float(j6 % 2) * 0.042, sin(ang7) * r7)


func _target_rotation(index: int) -> Vector3:
	match _morph_state:
		MorphState.PEN:
			return Vector3(0.0, float(index % 4) * 0.42, deg_to_rad(-32.0))
		MorphState.WEDGE:
			var side: float = -1.0 if (index < 20 and index < 10) or (index >= 20 and (index % 2) == 0) else 1.0
			return Vector3(0.0, side * 0.22, side * deg_to_rad(-12.0))
		MorphState.SEAL:
			# Outer rim hearts lie gently upward like embossed wax petals; knob faces radially out
			var seal_ang: float = _seal_angle(index)
			if (index >= 16 and index < 20) or (index >= 36 and index < 42):
				return Vector3(0.0, PI * 0.5 - seal_ang, 0.0)
			if index == 42:
				return Vector3(deg_to_rad(-90.0), 0.0, 0.0)
			if index == 43:
				return Vector3(deg_to_rad(-90.0), 0.0, 0.0)
			return Vector3(deg_to_rad(-68.0), PI * 0.5 - seal_ang, 0.0)
		_:
			return Vector3(0.0, PI * 0.5 - _cylinder_angle(index), 0.0)


func _cylinder_angle(index: int) -> float:
	if index < 20:
		var ring: int = int(index / 5)
		var slot: int = index % 5
		return TAU * float(slot) / 5.0 + float(ring) * 0.62
	if index < 28:
		var j: int = index - 20
		var ring_b: int = int(j / 4)
		var slot_b: int = j % 4
		return TAU * float(slot_b) / 4.0 + float(ring_b) * (PI * 0.25)
	if index < 36:
		var j2: int = index - 28
		var ring_c: int = int(j2 / 4)
		var slot_c: int = j2 % 4
		return TAU * float(slot_c) / 4.0 + 0.39 + float(ring_c) * 0.78
	if index < 44:
		var j3: int = index - 36
		if j3 < 6:
			return TAU * float(j3) / 6.0 + 0.26
		return 0.0
	var j4: int = index - 44
	if j4 < 8:
		return TAU * float(j4) / 8.0 + float(j4 % 2) * 0.14
	return 0.0 if j4 == 9 else PI


func _seal_angle(index: int) -> float:
	if index < 10:
		return TAU * float(index) / 10.0
	if index < 16:
		return TAU * float(index - 10) / 6.0 + 0.28
	if index < 20:
		return TAU * float(index - 16) / 4.0 + 0.4
	if index < 28:
		return TAU * float(index - 20) / 8.0 + 0.19
	if index < 36:
		return TAU * float(index - 28) / 8.0 + 0.39
	if index < 44:
		var j5: int = index - 36
		return TAU * float(j5) / 6.0 if j5 < 6 else 0.0
	return TAU * float(index - 44) / 10.0 + 0.31


func _target_scale(index: int, growth: float) -> Vector3:
	var h_scale: float = _growth_heart_mul(growth)
	match _morph_state:
		MorphState.PEN:
			if index == 0:
				return Vector3.ONE * (0.52 * h_scale)
			return Vector3.ONE * (0.31 * h_scale)
		MorphState.WEDGE:
			return Vector3.ONE * (0.33 * h_scale)
		MorphState.SEAL:
			if index == 42:
				return Vector3.ONE * (0.48 * h_scale)
			if index < 10 or index >= 44:
				return Vector3.ONE * (0.42 * h_scale)
			return Vector3.ONE * (0.37 * h_scale)
		_:
			if index >= 52:
				return Vector3.ONE * (0.44 * h_scale)
			return Vector3.ONE * (0.37 * h_scale)


# --- Plump Double-Sided 3D Heart Geometry ---

func _make_plump_heart_mesh() -> ArrayMesh:
	var segments: int = 44
	var layers: int = 9
	var half_thick: float = 0.165
	var rings: Array[PackedVector3Array] = []
	var ring_normals: Array[PackedVector3Array] = []

	for layer: int in range(layers):
		var nz: float = lerpf(-1.0, 1.0, float(layer) / float(layers - 1))
		var z: float = nz * half_thick
		# Smooth pillowed profile for plump candy/wax silhouette
		var profile: float = 0.56 + 0.44 * cos(nz * PI * 0.46)
		var z_slope: float = nz * 0.58
		var ring: PackedVector3Array = PackedVector3Array()
		var nring: PackedVector3Array = PackedVector3Array()
		for i: int in range(segments):
			var t: float = TAU * float(i) / float(segments)
			var sx: float = 16.0 * pow(sin(t), 3.0)
			var sy: float = 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
			var px: float = sx / 16.0 * 0.34 * profile
			var py: float = (sy / 17.0 * 0.36 + 0.03) * profile
			ring.append(Vector3(px, py, z))
			var out_n: Vector3 = Vector3(px * 1.4, py * 1.35, z_slope * 0.32).normalized()
			nring.append(out_n)
		rings.append(ring)
		ring_normals.append(nring)

	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()

	for layer: int in range(layers - 1):
		for i: int in range(segments):
			var j: int = (i + 1) % segments
			var a: Vector3 = rings[layer][i]
			var b: Vector3 = rings[layer][j]
			var c: Vector3 = rings[layer + 1][j]
			var d: Vector3 = rings[layer + 1][i]
			var na: Vector3 = ring_normals[layer][i]
			var nb: Vector3 = ring_normals[layer][j]
			var nc: Vector3 = ring_normals[layer + 1][j]
			var nd: Vector3 = ring_normals[layer + 1][i]
			vertices.append(a); vertices.append(b); vertices.append(c)
			normals.append(na); normals.append(nb); normals.append(nc)
			vertices.append(a); vertices.append(c); vertices.append(d)
			normals.append(na); normals.append(nc); normals.append(nd)

	# Domed front & back caps for rounded highlights in 3/4 view
	var front_center: Vector3 = Vector3(0.0, 0.03, half_thick + 0.042)
	var back_center: Vector3 = Vector3(0.0, 0.03, -(half_thick + 0.042))
	var front_n: Vector3 = Vector3(0.0, 0.0, 1.0)
	var back_n: Vector3 = Vector3(0.0, 0.0, -1.0)

	for i: int in range(segments):
		var j: int = (i + 1) % segments
		vertices.append(front_center)
		vertices.append(rings[layers - 1][j])
		vertices.append(rings[layers - 1][i])
		normals.append(front_n)
		normals.append(ring_normals[layers - 1][j].lerp(front_n, 0.45).normalized())
		normals.append(ring_normals[layers - 1][i].lerp(front_n, 0.45).normalized())

		vertices.append(back_center)
		vertices.append(rings[0][i])
		vertices.append(rings[0][j])
		normals.append(back_n)
		normals.append(ring_normals[0][i].lerp(back_n, 0.45).normalized())
		normals.append(ring_normals[0][j].lerp(back_n, 0.45).normalized())

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
