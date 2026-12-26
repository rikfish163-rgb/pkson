class_name TrainingDummy
extends CharacterBody3D

signal hp_changed(current_hp: int, max_hp: int)
signal defeated(total_defeats: int)
signal telegraph_started()
signal slam_released(origin: Vector3, radius: float)

enum EnemyState { IDLE, TELEGRAPH, SLAM, STUNNED, DEFEATED }

@export var max_hp: int = 120
@export var slam_radius: float = 3.6
@export var attack_interval: float = 3.8

var hp: int = 120
var total_defeats: int = 0
var state: EnemyState = EnemyState.IDLE
var player_ref: Node3D = null

var _state_timer: float = 0.0
var _attack_cd: float = 2.6
var _flash_timer: float = 0.0
var _knockback: Vector3 = Vector3.ZERO
var _home_pos: Vector3 = Vector3(0.0, 0.0, -1.6)

var _visual_root: Node3D
var _body_mat: StandardMaterial3D
var _core_mat: StandardMaterial3D
var _warning_ring: MeshInstance3D
var _warning_mat: StandardMaterial3D


func _ready() -> void:
	global_position = _home_pos
	hp = max_hp
	_build_collision()
	_build_visuals()
	hp_changed.emit(hp, max_hp)


func _build_collision() -> void:
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.62
	cyl.height = 1.95
	col.shape = cyl
	col.position = Vector3(0.0, 0.98, 0.0)
	add_child(col)


func _build_visuals() -> void:
	_visual_root = Node3D.new()
	add_child(_visual_root)

	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = Color(0.86, 0.22, 0.22)
	_body_mat.roughness = 0.42
	_body_mat.metallic = 0.30

	_core_mat = StandardMaterial3D.new()
	_core_mat.albedo_color = Color(1.0, 0.78, 0.20)
	_core_mat.emission_enabled = true
	_core_mat.emission = Color(1.0, 0.55, 0.10)
	_core_mat.emission_energy_multiplier = 1.6

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.16, 0.18, 0.22)
	dark_mat.roughness = 0.60

	# Lightweight ground contact blob shadow
	var shadow := MeshInstance3D.new()
	var smesh := CylinderMesh.new()
	smesh.top_radius = 0.82
	smesh.bottom_radius = 0.82
	smesh.height = 0.02
	shadow.mesh = smesh
	shadow.position = Vector3(0.0, 0.02, 0.0)
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(0.02, 0.04, 0.08, 0.55)
	shadow.material_override = smat
	_visual_root.add_child(shadow)

	# Base pedestal
	var base := MeshInstance3D.new()
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.52
	base_mesh.bottom_radius = 0.68
	base_mesh.height = 0.45
	base.mesh = base_mesh
	base.position = Vector3(0.0, 0.22, 0.0)
	base.material_override = dark_mat
	_visual_root.add_child(base)

	# Armored torso
	var torso := MeshInstance3D.new()
	var torso_mesh := BoxMesh.new()
	torso_mesh.size = Vector3(1.05, 1.15, 0.82)
	torso.mesh = torso_mesh
	torso.position = Vector3(0.0, 1.05, 0.0)
	torso.material_override = _body_mat
	_visual_root.add_child(torso)

	# Glowing chest core
	var core := MeshInstance3D.new()
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.24
	core_mesh.height = 0.48
	core.mesh = core_mesh
	core.position = Vector3(0.0, 1.10, -0.38)
	core.material_override = _core_mat
	_visual_root.add_child(core)

	# Head turret
	var head := MeshInstance3D.new()
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.62, 0.42, 0.58)
	head.mesh = head_mesh
	head.position = Vector3(0.0, 1.85, 0.0)
	head.material_override = dark_mat
	_visual_root.add_child(head)

	# Ground AOE warning circle
	_warning_ring = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = slam_radius
	disc.bottom_radius = slam_radius
	disc.height = 0.05
	_warning_ring.mesh = disc
	_warning_ring.position = Vector3(0.0, 0.05, 0.0)
	_warning_mat = StandardMaterial3D.new()
	_warning_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_warning_mat.albedo_color = Color(1.0, 0.18, 0.14, 0.35)
	_warning_mat.emission_enabled = true
	_warning_mat.emission = Color(1.0, 0.15, 0.10)
	_warning_mat.emission_energy_multiplier = 1.6
	_warning_ring.material_override = _warning_mat
	_warning_ring.visible = false
	add_child(_warning_ring)


func is_alive() -> bool:
	return state != EnemyState.DEFEATED


func reset_dummy() -> void:
	global_position = _home_pos
	velocity = Vector3.ZERO
	_knockback = Vector3.ZERO
	hp = max_hp
	state = EnemyState.IDLE
	_attack_cd = 2.6
	_visual_root.rotation = Vector3.ZERO
	_visual_root.scale = Vector3.ONE
	_warning_ring.visible = false
	hp_changed.emit(hp, max_hp)


func receive_hit(damage: int, attacker_pos: Vector3, heavy: bool) -> void:
	if state == EnemyState.DEFEATED:
		return

	hp = maxi(hp - damage, 0)
	hp_changed.emit(hp, max_hp)
	_flash_timer = 0.14

	var away := global_position - attacker_pos
	away.y = 0.0
	if away.length() < 0.01:
		away = Vector3.FORWARD
	_knockback = away.normalized() * (8.5 if heavy else 4.2)
	_visual_root.scale = Vector3(1.18, 0.84, 1.18)

	if hp == 0:
		state = EnemyState.DEFEATED
		_state_timer = 2.2
		_warning_ring.visible = false
		total_defeats += 1
		defeated.emit(total_defeats)
	elif heavy and state != EnemyState.TELEGRAPH:
		state = EnemyState.STUNNED
		_state_timer = 0.35


func _physics_process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer -= delta
		_body_mat.albedo_color = Color(1.0, 1.0, 1.0)
	elif state == EnemyState.DEFEATED:
		_body_mat.albedo_color = Color(0.28, 0.28, 0.32)
	elif state == EnemyState.TELEGRAPH:
		_body_mat.albedo_color = Color(1.0, 0.42, 0.12)
	else:
		_body_mat.albedo_color = Color(0.86, 0.22, 0.22)

	match state:
		EnemyState.IDLE:
			_process_idle(delta)
		EnemyState.TELEGRAPH:
			_process_telegraph(delta)
		EnemyState.SLAM:
			_process_slam(delta)
		EnemyState.STUNNED:
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = EnemyState.IDLE
		EnemyState.DEFEATED:
			_visual_root.rotation_degrees.x = lerpf(_visual_root.rotation_degrees.x, -78.0, minf(1.0, delta * 9.0))
			_state_timer -= delta
			if _state_timer <= 0.0:
				reset_dummy()

	# Apply knockback decay & gentle return toward center if pushed far
	velocity.x = _knockback.x
	velocity.z = _knockback.z
	_knockback = _knockback.lerp(Vector3.ZERO, minf(1.0, delta * 10.0))

	if state == EnemyState.IDLE and _knockback.length() < 0.2:
		var to_home := _home_pos - global_position
		to_home.y = 0.0
		if to_home.length() > 3.5:
			velocity.x = to_home.normalized().x * 2.2
			velocity.z = to_home.normalized().z * 2.2

	if not is_on_floor():
		velocity.y -= 24.0 * delta
	else:
		velocity.y = 0.0

	move_and_slide()
	_visual_root.scale = _visual_root.scale.lerp(Vector3.ONE, minf(1.0, delta * 12.0))


func _process_idle(delta: float) -> void:
	_warning_ring.visible = false
	_visual_root.rotation_degrees.x = lerpf(_visual_root.rotation_degrees.x, 0.0, minf(1.0, delta * 10.0))
	if player_ref != null:
		var to_p := player_ref.global_position - global_position
		to_p.y = 0.0
		if to_p.length() > 0.1:
			_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, atan2(-to_p.x, -to_p.z), minf(1.0, delta * 6.0))
		if to_p.length() < 5.2:
			_attack_cd -= delta
			if _attack_cd <= 0.0:
				state = EnemyState.TELEGRAPH
				_state_timer = 1.15
				_warning_ring.visible = true
				_warning_ring.scale = Vector3(0.2, 1.0, 0.2)
				telegraph_started.emit()


func _process_telegraph(delta: float) -> void:
	_state_timer -= delta
	var p := 1.0 - clampf(_state_timer / 1.15, 0.0, 1.0)
	var s := lerpf(0.25, 1.0, p)
	_warning_ring.scale = Vector3(s, 1.0, s)
	_warning_mat.albedo_color = Color(1.0, 0.18, 0.12, lerpf(0.25, 0.65, p))
	if _state_timer <= 0.0:
		state = EnemyState.SLAM
		_state_timer = 0.28
		_visual_root.scale = Vector3(1.30, 0.78, 1.30)
		slam_released.emit(global_position, slam_radius)


func _process_slam(delta: float) -> void:
	_state_timer -= delta
	_warning_mat.albedo_color = Color(1.0, 0.85, 0.25, 0.75)
	if _state_timer <= 0.0:
		_warning_ring.visible = false
		_attack_cd = attack_interval
		state = EnemyState.IDLE
