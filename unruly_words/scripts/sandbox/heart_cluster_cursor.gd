extends Node3D

const HEART_COUNT: int = 42
const TRAIL_CAPACITY: int = 96
const RED: Color = Color("#D9382E")

enum MorphState { CYLINDER = 0, PEN = 1, WEDGE = 2 }

var _heart_mesh: ArrayMesh
var _heart_material: StandardMaterial3D
var _cursor_multi: MultiMeshInstance3D
var _trail_multi: MultiMeshInstance3D
var _cursor_mm: MultiMesh
var _trail_mm: MultiMesh
var _positions: Array[Vector3] = []
var _velocities: Array[Vector3] = []
var _rotations: Array[Vector3] = []
var _scales: Array[Vector3] = []
var _phases: Array[float] = []
var _stamp_positions: Array[Vector3] = []
var _stamp_rotations: Array[Vector3] = []
var _stamp_scales: Array[Vector3] = []
var _stamp_tags: Array[int] = []
var _stamp_active: Array[bool] = []
var _stamp_modes: Array[int] = []
var _stamp_age: Array[float] = []
var _morph_state: int = MorphState.CYLINDER
var _reduced_motion: bool = false
var _visual_time: float = 0.0

func _ready() -> void:
	_build_visuals()

func _process(delta: float) -> void:
	step_visuals(delta)

func _build_visuals() -> void:
	if _heart_mesh != null:
		return
	_heart_mesh = _make_heart_mesh()
	_heart_material = StandardMaterial3D.new()
	_heart_material.albedo_color = Color("#E33B30")
	_heart_material.roughness = 0.28
	_heart_material.metallic = 0.0
	_heart_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_heart_material.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	_heart_material.emission_enabled = true
	_heart_material.emission = Color("#B8251C")
	_heart_material.emission_energy_multiplier = 0.22
	_cursor_mm = MultiMesh.new()
	_cursor_mm.transform_format = MultiMesh.TRANSFORM_3D
	_cursor_mm.mesh = _heart_mesh
	_cursor_mm.instance_count = HEART_COUNT
	_cursor_multi = MultiMeshInstance3D.new()
	_cursor_multi.name = "HeartCursor42"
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
	_trail_multi.material_override = _heart_material
	_trail_multi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail_multi)
	for i: int in range(HEART_COUNT):
		_positions.append(Vector3.ZERO)
		_velocities.append(Vector3.ZERO)
		_rotations.append(Vector3.ZERO)
		_scales.append(Vector3.ONE * 0.48)
		_phases.append(float(i) * 0.37)
	for i: int in range(TRAIL_CAPACITY):
		_stamp_positions.append(Vector3.ZERO)
		_stamp_rotations.append(Vector3.ZERO)
		_stamp_scales.append(Vector3.ZERO)
		_stamp_tags.append(-1)
		_stamp_active.append(false)
		_stamp_modes.append(0)
		_stamp_age.append(0.0)
	set_morph_state(MorphState.CYLINDER)
	for i: int in range(TRAIL_CAPACITY):
		_update_stamp_instance(i)

func _make_heart_mesh() -> ArrayMesh:
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var segments: int = 64
	var layers: int = 7
	var rings: Array[PackedVector3Array] = []
	for layer: int in range(layers):
		var z: float = lerpf(-0.13, 0.13, float(layer) / float(layers - 1))
		var edge_factor: float = 0.84 + 0.16 * cos(z / 0.13 * PI * 0.5)
		var ring: PackedVector3Array = PackedVector3Array()
		for i: int in range(segments):
			var t: float = TAU * float(i) / float(segments)
			var sx: float = 16.0 * pow(sin(t), 3.0)
			var sy: float = 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
			ring.append(Vector3(sx / 16.0 * 0.34 * edge_factor, sy / 17.0 * 0.36 * edge_factor, z))
		rings.append(ring)
	for layer: int in range(layers - 1):
		for i: int in range(segments):
			var j: int = (i + 1) % segments
			var a: Vector3 = rings[layer][i]
			var b: Vector3 = rings[layer][j]
			var c: Vector3 = rings[layer + 1][j]
			var d: Vector3 = rings[layer + 1][i]
			_append_triangle(vertices, normals, a, b, c)
			_append_triangle(vertices, normals, a, c, d)
	var front_center: Vector3 = Vector3(0.0, 0.0, 0.13)
	var back_center: Vector3 = Vector3(0.0, 0.0, -0.13)
	for i: int in range(segments):
		var j: int = (i + 1) % segments
		_append_triangle(vertices, normals, front_center, rings[layers - 1][j], rings[layers - 1][i])
		_append_triangle(vertices, normals, back_center, rings[0][i], rings[0][j])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _append_triangle(vertices: PackedVector3Array, normals: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n: Vector3 = (b - a).cross(c - a).normalized()
	vertices.append(a)
	vertices.append(b)
	vertices.append(c)
	normals.append(n)
	normals.append(n)
	normals.append(n)

func set_morph_state(state: int) -> void:
	_morph_state = clampi(state, MorphState.CYLINDER, MorphState.WEDGE)

func get_morph_state() -> int:
	return _morph_state

func get_heart_count() -> int:
	return HEART_COUNT

func get_active_stamp_count() -> int:
	var total: int = 0
	for active: bool in _stamp_active:
		if active:
			total += 1
	return total

func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled

func stamp_heart_at(world_pos: Vector3, tag: int) -> void:
	_build_visuals()
	var slot: int = -1
	for i: int in range(TRAIL_CAPACITY):
		if not _stamp_active[i]:
			slot = i
			break
	if slot < 0:
		return
	_stamp_positions[slot] = to_local(world_pos)
	_stamp_rotations[slot] = Vector3(deg_to_rad(-90.0), 0.0, float((slot % 5) - 2) * 0.16)
	_stamp_scales[slot] = Vector3.ONE * (0.44 + float(slot % 4) * 0.05)
	_stamp_tags[slot] = tag
	_stamp_active[slot] = true
	_stamp_modes[slot] = 0
	_stamp_age[slot] = 0.0
	_update_stamp_instance(slot)

func dissolve_tag(tag: int) -> void:
	for i: int in range(TRAIL_CAPACITY):
		if _stamp_active[i] and _stamp_tags[i] == tag:
			_stamp_modes[i] = 1
			_stamp_age[i] = 0.0

func retreat_tag(tag: int) -> void:
	for i: int in range(TRAIL_CAPACITY):
		if _stamp_active[i] and _stamp_tags[i] == tag:
			_stamp_modes[i] = 2
			_stamp_age[i] = 0.0

func step_visuals(delta: float) -> void:
	_build_visuals()
	var dt: float = maxf(delta, 0.0)
	_visual_time += dt
	for i: int in range(HEART_COUNT):
		var target: Vector3 = _target_position(i)
		var target_rot: Vector3 = _target_rotation(i)
		var target_scale: Vector3 = _target_scale(i)
		var stiffness: float = 18.0
		var damping: float = 8.0
		var force: Vector3 = (target - _positions[i]) * stiffness - _velocities[i] * damping
		_velocities[i] += force * dt
		_positions[i] += _velocities[i] * dt
		_rotations[i] = _rotations[i].lerp(target_rot, clampf(dt * 12.0, 0.0, 1.0))
		_scales[i] = _scales[i].lerp(target_scale, clampf(dt * 12.0, 0.0, 1.0))
		if _morph_state == MorphState.CYLINDER and not _reduced_motion:
			_positions[i].y += sin(_visual_time * 2.1 + _phases[i]) * 0.006
			_rotations[i].y += sin(_visual_time * 1.4 + _phases[i]) * 0.08
		_cursor_mm.set_instance_transform(i, Transform3D(Basis.from_euler(_rotations[i]).scaled(_scales[i]), _positions[i]))
	for i: int in range(TRAIL_CAPACITY):
		if not _stamp_active[i]:
			continue
		_stamp_age[i] += dt
		if _stamp_modes[i] == 1:
			_stamp_positions[i].y += dt * 0.18
			_stamp_scales[i] = _stamp_scales[i].lerp(Vector3.ZERO, clampf(dt * 4.5, 0.0, 1.0))
			_stamp_rotations[i].z += dt * 1.6
		elif _stamp_modes[i] == 2:
			_stamp_positions[i].y += dt * 0.05
			_stamp_scales[i] = _stamp_scales[i].lerp(Vector3.ZERO, clampf(dt * 6.5, 0.0, 1.0))
			_stamp_rotations[i].z -= dt * 1.0
		if _stamp_age[i] > 0.48 or _stamp_scales[i].x < 0.015:
			_stamp_active[i] = false
			_stamp_scales[i] = Vector3.ZERO
		_update_stamp_instance(i)

func _target_position(index: int) -> Vector3:
	var u: float = float(index) / float(HEART_COUNT - 1)
	if _morph_state == MorphState.PEN:
		var layer: int = int(index / 3)
		var ring_idx: int = index % 3
		var t: float = float(layer) / 13.0
		var radius: float = lerpf(0.035, 0.11, smoothstep(0.0, 0.35, t))
		var ang: float = TAU * float(ring_idx) / 3.0 + float(layer) * 0.85
		var local_x: float = cos(ang) * radius if index > 0 else 0.0
		var local_z: float = sin(ang) * radius if index > 0 else 0.0
		var along: float = lerpf(0.0, 1.38, t)
		var tilt: float = deg_to_rad(32.0)
		return Vector3(sin(tilt) * along + local_x, cos(tilt) * along - 0.18, local_z)
	if _morph_state == MorphState.WEDGE:
		var row: int = index % 21
		var side: float = -1.0 if index < 21 else 1.0
		var spread: float = lerpf(0.07, 0.24, float(row) / 20.0)
		var wy: float = lerpf(-0.18, 0.86, float(row) / 20.0)
		var wz: float = float((row % 3) - 1) * 0.11
		return Vector3(side * spread, wy, wz)
	var ring: int = int(index / 6)
	var slot: int = index % 6
	var angle: float = TAU * float(slot) / 6.0 + float(ring) * 0.52
	var cyl_r: float = 0.23
	return Vector3(cos(angle) * cyl_r, lerpf(-0.16, 0.92, float(ring) / 6.0), sin(angle) * cyl_r)

func _target_rotation(index: int) -> Vector3:
	if _morph_state == MorphState.PEN:
		return Vector3(0.0, float(index % 3) * 0.35, deg_to_rad(-32.0))
	if _morph_state == MorphState.WEDGE:
		var side: float = -1.0 if index < 21 else 1.0
		return Vector3(0.0, side * 0.25, side * deg_to_rad(-10.0))
	return Vector3(0.0, TAU * float(index % 6) / 6.0, 0.0)

func _target_scale(index: int) -> Vector3:
	if _morph_state == MorphState.PEN and index == 0:
		return Vector3.ONE * 0.58
	if _morph_state == MorphState.WEDGE:
		return Vector3.ONE * 0.36
	if _morph_state == MorphState.PEN:
		return Vector3.ONE * 0.34
	return Vector3.ONE * 0.38

func _update_stamp_instance(index: int) -> void:
	if _trail_mm == null:
		return
	_trail_mm.set_instance_transform(index, Transform3D(Basis.from_euler(_stamp_rotations[index]).scaled(_stamp_scales[index]), _stamp_positions[index]))

func cleanup() -> void:
	if is_instance_valid(_cursor_multi):
		_cursor_multi.queue_free()
	if is_instance_valid(_trail_multi):
		_trail_multi.queue_free()
	_cursor_multi = null
	_trail_multi = null
	_cursor_mm = null
	_trail_mm = null
	_heart_mesh = null
	_positions.clear()
	_velocities.clear()
	_rotations.clear()
	_scales.clear()
	_phases.clear()
	_stamp_positions.clear()
	_stamp_rotations.clear()
	_stamp_scales.clear()
	_stamp_tags.clear()
	_stamp_active.clear()
	_stamp_modes.clear()
	_stamp_age.clear()
