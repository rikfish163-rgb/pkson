class_name ActionPlayer
extends CharacterBody3D

signal state_changed(state_name: String, combo_step: int)
signal hp_changed(current_hp: int, max_hp: int)
signal hit_enemy(damage: int, combo_step: int, hit_pos: Vector3)
signal perfect_dodge()

enum State { IDLE, MOVE, ATTACK, DASH, HURT }

@export var max_hp: int = 100
@export var move_speed: float = 6.8
@export var dash_speed: float = 16.5
@export var dash_duration: float = 0.22
@export var dash_cooldown: float = 0.80
@export var attack_duration: float = 0.32
@export var attack_range: float = 2.75

var hp: int = 100
var state: State = State.IDLE
var move_input: Vector2 = Vector2.ZERO
var camera_yaw: float = 0.0

var combo_step: int = 0
var _combo_reset_timer: float = 0.0
var _state_timer: float = 0.0
var _dash_cd_timer: float = 0.0
var _attack_hit_applied: bool = false
var _dash_dir: Vector3 = Vector3.FORWARD
var _hurt_knockback: Vector3 = Vector3.ZERO
var _facing_angle: float = 0.0

var target_enemy: Node3D = null

var _visual_root: Node3D
var _weapon_pivot: Node3D
var _slash_arc: MeshInstance3D
var _body_mat: StandardMaterial3D
var _slash_mat: StandardMaterial3D
var _shield_ring: MeshInstance3D


func _ready() -> void:
	hp = max_hp
	_build_collision()
	_build_visuals()
	_emit_state()
	hp_changed.emit(hp, max_hp)


func _build_collision() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.65
	col.shape = cap
	col.position = Vector3(0.0, 0.85, 0.0)
	add_child(col)


func _build_visuals() -> void:
	_visual_root = Node3D.new()
	add_child(_visual_root)

	# Body material
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = Color(0.16, 0.52, 0.96)
	_body_mat.roughness = 0.38
	_body_mat.metallic = 0.22

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.10, 0.16, 0.26)
	trim_mat.roughness = 0.55

	var visor_mat := StandardMaterial3D.new()
	visor_mat.albedo_color = Color(0.45, 0.95, 1.0)
	visor_mat.emission_enabled = true
	visor_mat.emission = Color(0.32, 0.90, 1.0)
	visor_mat.emission_energy_multiplier = 1.8

	# Lightweight ground contact blob shadow
	var shadow := MeshInstance3D.new()
	var smesh := CylinderMesh.new()
	smesh.top_radius = 0.56
	smesh.bottom_radius = 0.56
	smesh.height = 0.02
	shadow.mesh = smesh
	shadow.position = Vector3(0.0, 0.02, 0.0)
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(0.02, 0.04, 0.08, 0.55)
	shadow.material_override = smat
	_visual_root.add_child(shadow)

	# Torso
	var torso := MeshInstance3D.new()
	var cap_mesh := CapsuleMesh.new()
	cap_mesh.radius = 0.38
	cap_mesh.height = 1.15
	torso.mesh = cap_mesh
	torso.position = Vector3(0.0, 0.72, 0.0)
	torso.material_override = _body_mat
	_visual_root.add_child(torso)

	# Head
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.28
	head_mesh.height = 0.56
	head.mesh = head_mesh
	head.position = Vector3(0.0, 1.48, 0.0)
	head.material_override = trim_mat
	_visual_root.add_child(head)

	# Forward-facing visor (-Z is forward)
	var visor := MeshInstance3D.new()
	var visor_mesh := BoxMesh.new()
	visor_mesh.size = Vector3(0.42, 0.14, 0.14)
	visor.mesh = visor_mesh
	visor.position = Vector3(0.0, 1.50, -0.22)
	visor.material_override = visor_mat
	_visual_root.add_child(visor)

	# Shoulder pads
	for side in [-1.0, 1.0]:
		var pad := MeshInstance3D.new()
		var pmesh := BoxMesh.new()
		pmesh.size = Vector3(0.24, 0.24, 0.34)
		pad.mesh = pmesh
		pad.position = Vector3(side * 0.44, 1.12, 0.0)
		pad.material_override = trim_mat
		_visual_root.add_child(pad)

	# Weapon pivot on right hand
	_weapon_pivot = Node3D.new()
	_weapon_pivot.position = Vector3(0.46, 0.96, -0.10)
	_visual_root.add_child(_weapon_pivot)

	var hilt := MeshInstance3D.new()
	var hilt_mesh := BoxMesh.new()
	hilt_mesh.size = Vector3(0.10, 0.10, 0.32)
	hilt.mesh = hilt_mesh
	hilt.position = Vector3(0.0, 0.0, -0.15)
	hilt.material_override = trim_mat
	_weapon_pivot.add_child(hilt)

	var blade := MeshInstance3D.new()
	var blade_mesh := BoxMesh.new()
	blade_mesh.size = Vector3(0.09, 0.16, 1.38)
	blade.mesh = blade_mesh
	blade.position = Vector3(0.0, 0.0, -0.92)
	var blade_mat := StandardMaterial3D.new()
	blade_mat.albedo_color = Color(1.0, 0.65, 0.20)
	blade_mat.emission_enabled = true
	blade_mat.emission = Color(1.0, 0.45, 0.08)
	blade_mat.emission_energy_multiplier = 1.9
	blade.material_override = blade_mat
	_weapon_pivot.add_child(blade)

	# Slash arc visual
	_slash_arc = MeshInstance3D.new()
	var arc_mesh := BoxMesh.new()
	arc_mesh.size = Vector3(1.95, 0.08, 0.95)
	_slash_arc.mesh = arc_mesh
	_slash_arc.position = Vector3(0.0, 1.0, -1.25)
	_slash_mat = StandardMaterial3D.new()
	_slash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_slash_mat.albedo_color = Color(1.0, 0.62, 0.15, 0.78)
	_slash_mat.emission_enabled = true
	_slash_mat.emission = Color(1.0, 0.50, 0.10)
	_slash_mat.emission_energy_multiplier = 2.4
	_slash_arc.material_override = _slash_mat
	_slash_arc.visible = false
	_visual_root.add_child(_slash_arc)

	# Dash invincibility ring
	_shield_ring = MeshInstance3D.new()
	var s_mesh := TorusMesh.new()
	s_mesh.inner_radius = 0.65
	s_mesh.outer_radius = 0.82
	_shield_ring.mesh = s_mesh
	_shield_ring.position = Vector3(0.0, 0.85, 0.0)
	var s_mat := StandardMaterial3D.new()
	s_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s_mat.albedo_color = Color(0.25, 0.92, 1.0, 0.75)
	s_mat.emission_enabled = true
	s_mat.emission = Color(0.25, 0.92, 1.0)
	s_mat.emission_energy_multiplier = 2.5
	_shield_ring.material_override = s_mat
	_shield_ring.visible = false
	_visual_root.add_child(_shield_ring)


func is_invincible() -> bool:
	return state == State.DASH


func get_dash_cooldown_ratio() -> float:
	if dash_cooldown <= 0.0:
		return 0.0
	return clampf(_dash_cd_timer / dash_cooldown, 0.0, 1.0)


func reset_player() -> void:
	position = Vector3(0.0, 0.0, 1.8)
	velocity = Vector3.ZERO
	hp = max_hp
	combo_step = 0
	_dash_cd_timer = 0.0
	_facing_angle = 0.0
	_visual_root.rotation.y = 0.0
	_set_state(State.IDLE)
	hp_changed.emit(hp, max_hp)


func request_attack() -> void:
	if state == State.DASH or state == State.HURT:
		return
	if state == State.ATTACK and _state_timer > 0.09:
		return

	# Soft lock-on toward enemy within 7.5m so single-thumb tap feels responsive
	if target_enemy != null and target_enemy.has_method("is_alive") and target_enemy.is_alive():
		var to_enemy := target_enemy.global_position - global_position
		to_enemy.y = 0.0
		if to_enemy.length() < 7.5 and to_enemy.length() > 0.1:
			_facing_angle = atan2(-to_enemy.x, -to_enemy.z)
			_visual_root.rotation.y = _facing_angle

	combo_step = (combo_step % 3) + 1
	_combo_reset_timer = 1.15
	_state_timer = attack_duration
	_attack_hit_applied = false
	_set_state(State.ATTACK)


func request_dash() -> void:
	if _dash_cd_timer > 0.0 or state == State.DASH:
		return

	var input_dir := _get_world_move_dir()
	if input_dir.length() > 0.1:
		_dash_dir = input_dir.normalized()
		_facing_angle = atan2(-_dash_dir.x, -_dash_dir.z)
		_visual_root.rotation.y = _facing_angle
	else:
		_dash_dir = Vector3(-sin(_facing_angle), 0.0, -cos(_facing_angle)).normalized()

	_dash_cd_timer = dash_cooldown
	_state_timer = dash_duration
	_set_state(State.DASH)


func take_damage(amount: int, from_pos: Vector3) -> void:
	if is_invincible():
		perfect_dodge.emit()
		return

	hp = maxi(hp - amount, 0)
	hp_changed.emit(hp, max_hp)
	var away := global_position - from_pos
	away.y = 0.0
	if away.length() < 0.01:
		away = Vector3.BACK
	_hurt_knockback = away.normalized() * 7.5
	_state_timer = 0.24
	_set_state(State.HURT)

	if hp == 0:
		# Auto-recover after brief knockback in training arena
		hp = max_hp
		hp_changed.emit(hp, max_hp)


func _physics_process(delta: float) -> void:
	if _dash_cd_timer > 0.0:
		_dash_cd_timer = maxf(0.0, _dash_cd_timer - delta)

	if _combo_reset_timer > 0.0 and state != State.ATTACK:
		_combo_reset_timer -= delta
		if _combo_reset_timer <= 0.0:
			combo_step = 0

	match state:
		State.IDLE, State.MOVE:
			_process_locomotion(delta)
		State.ATTACK:
			_process_attack(delta)
		State.DASH:
			_process_dash(delta)
		State.HURT:
			_process_hurt(delta)

	if not is_on_floor():
		velocity.y -= 24.0 * delta
	else:
		velocity.y = 0.0

	move_and_slide()
	_update_visual_anim(delta)


func _get_world_move_dir() -> Vector3:
	if move_input.length() < 0.05:
		return Vector3.ZERO
	var forward := Vector3(-sin(camera_yaw), 0.0, -cos(camera_yaw))
	var right := Vector3(cos(camera_yaw), 0.0, -sin(camera_yaw))
	return (right * move_input.x + forward * (-move_input.y)).normalized()


func _process_locomotion(delta: float) -> void:
	var dir := _get_world_move_dir()
	if dir.length() > 0.05:
		velocity.x = lerpf(velocity.x, dir.x * move_speed, minf(1.0, delta * 14.0))
		velocity.z = lerpf(velocity.z, dir.z * move_speed, minf(1.0, delta * 14.0))
		var target_yaw := atan2(-dir.x, -dir.z)
		_facing_angle = lerp_angle(_facing_angle, target_yaw, minf(1.0, delta * 14.0))
		_visual_root.rotation.y = _facing_angle
		if state != State.MOVE:
			_set_state(State.MOVE)
	else:
		velocity.x = lerpf(velocity.x, 0.0, minf(1.0, delta * 16.0))
		velocity.z = lerpf(velocity.z, 0.0, minf(1.0, delta * 16.0))
		if state != State.IDLE:
			_set_state(State.IDLE)


func _process_attack(delta: float) -> void:
	_state_timer -= delta
	var progress := 1.0 - clampf(_state_timer / attack_duration, 0.0, 1.0)

	# Forward step lunge during early swing (helps close short gaps cleanly)
	var forward := Vector3(-sin(_facing_angle), 0.0, -cos(_facing_angle))
	var lunge_speed := 8.5 if progress < 0.45 else 0.0
	if target_enemy != null and target_enemy.has_method("is_alive") and target_enemy.is_alive():
		var dist := global_position.distance_to(target_enemy.global_position)
		if dist < 1.55:
			lunge_speed = 0.0
	velocity.x = forward.x * lunge_speed
	velocity.z = forward.z * lunge_speed

	# Hit window between 25% and 70% of swing
	if not _attack_hit_applied and progress >= 0.24 and progress <= 0.72:
		_check_melee_hit()

	if _state_timer <= 0.0:
		_set_state(State.IDLE)


func _check_melee_hit() -> void:
	if target_enemy == null or not target_enemy.has_method("is_alive") or not target_enemy.is_alive():
		return
	var to_enemy := target_enemy.global_position - global_position
	to_enemy.y = 0.0
	var dist := to_enemy.length()
	if dist > attack_range:
		return

	var forward := Vector3(-sin(_facing_angle), 0.0, -cos(_facing_angle))
	var dot := forward.dot(to_enemy.normalized()) if dist > 0.01 else 1.0
	if dot < 0.20:
		return

	_attack_hit_applied = true
	var dmg := 18 if combo_step < 3 else 34
	var hit_pos := target_enemy.global_position + Vector3(0.0, 1.1, 0.0)
	if target_enemy.has_method("receive_hit"):
		target_enemy.receive_hit(dmg, global_position, combo_step == 3)
	hit_enemy.emit(dmg, combo_step, hit_pos)


func _process_dash(delta: float) -> void:
	_state_timer -= delta
	velocity.x = _dash_dir.x * dash_speed
	velocity.z = _dash_dir.z * dash_speed
	if _state_timer <= 0.0:
		_set_state(State.IDLE)


func _process_hurt(delta: float) -> void:
	_state_timer -= delta
	velocity.x = _hurt_knockback.x
	velocity.z = _hurt_knockback.z
	_hurt_knockback = _hurt_knockback.lerp(Vector3.ZERO, minf(1.0, delta * 10.0))
	if _state_timer <= 0.0:
		_set_state(State.IDLE)


func _update_visual_anim(delta: float) -> void:
	_shield_ring.visible = (state == State.DASH)
	if state == State.DASH:
		_body_mat.albedo_color = Color(0.35, 0.90, 1.0)
		_visual_root.scale = Vector3(0.86, 0.92, 1.24)
		_slash_arc.visible = false
		return

	if state == State.HURT:
		_body_mat.albedo_color = Color(1.0, 0.30, 0.30)
		_visual_root.scale = Vector3(1.12, 0.88, 1.12)
		_slash_arc.visible = false
		return

	_body_mat.albedo_color = Color(0.16, 0.52, 0.96)
	_visual_root.scale = _visual_root.scale.lerp(Vector3.ONE, minf(1.0, delta * 14.0))

	if state == State.ATTACK:
		var p := 1.0 - clampf(_state_timer / attack_duration, 0.0, 1.0)
		_slash_arc.visible = p >= 0.18 and p <= 0.78
		if combo_step == 1:
			_weapon_pivot.rotation_degrees = Vector3(0.0, lerpf(-75.0, 95.0, p), -20.0)
			_slash_mat.albedo_color = Color(1.0, 0.65, 0.18, 0.78)
		elif combo_step == 2:
			_weapon_pivot.rotation_degrees = Vector3(0.0, lerpf(95.0, -85.0, p), 22.0)
			_slash_mat.albedo_color = Color(1.0, 0.48, 0.12, 0.82)
		else:
			_weapon_pivot.rotation_degrees = Vector3(lerpf(65.0, -70.0, p), 12.0, 0.0)
			_slash_mat.albedo_color = Color(1.0, 0.25, 0.45, 0.90)
	else:
		_slash_arc.visible = false
		var bob := sin(Time.get_ticks_msec() * 0.012) * (6.0 if state == State.MOVE else 1.5)
		_weapon_pivot.rotation_degrees = _weapon_pivot.rotation_degrees.lerp(Vector3(bob, -18.0, 0.0), minf(1.0, delta * 12.0))


func _set_state(new_state: State) -> void:
	state = new_state
	_emit_state()


func _emit_state() -> void:
	var names := ["IDLE", "MOVE", "ATTACK", "DASH", "HURT"]
	state_changed.emit(names[int(state)], combo_step)
