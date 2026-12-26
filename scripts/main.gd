extends Node3D

var _player: ActionPlayer
var _dummy: TrainingDummy
var _hud: TouchHud
var _camera: Camera3D

var _camera_yaw: float = 0.0
var _camera_close: bool = false
var _shake_strength: float = 0.0
var _hitstop_timer: float = 0.0
var _joystick_vec: Vector2 = Vector2.ZERO
var _ko_count: int = 0


func _ready() -> void:
	ArenaBuilder.build_arena(self)

	_dummy = TrainingDummy.new()
	_dummy.name = "TrainingDummy"
	add_child(_dummy)

	_player = ActionPlayer.new()
	_player.name = "Player"
	_player.position = Vector3(0.0, 0.0, 1.8)
	_player.target_enemy = _dummy
	add_child(_player)

	_dummy.player_ref = _player

	_camera = Camera3D.new()
	_camera.name = "MainCamera"
	_camera.fov = 58.0
	_camera.near = 0.1
	_camera.far = 120.0
	_camera.position = Vector3(0.0, 6.6, 13.4)
	add_child(_camera)

	_hud = TouchHud.new()
	_hud.name = "TouchHud"
	add_child(_hud)

	# Wire signals
	_hud.joystick_changed.connect(func(v: Vector2): _joystick_vec = v)
	_hud.attack_pressed.connect(func(): _player.request_attack())
	_hud.dash_pressed.connect(func(): _player.request_dash())
	_hud.reset_pressed.connect(_on_reset)
	_hud.camera_toggle_pressed.connect(_on_toggle_camera)
	_hud.camera_dragged.connect(func(dx: float): _camera_yaw -= dx * 0.008)

	_player.hp_changed.connect(_hud.update_player_hp)
	_player.state_changed.connect(_hud.update_state)
	_player.hit_enemy.connect(_on_hit_enemy)
	_player.perfect_dodge.connect(_on_perfect_dodge)

	_dummy.hp_changed.connect(_hud.update_enemy_hp)
	_dummy.defeated.connect(_on_dummy_defeated)
	_dummy.telegraph_started.connect(_on_dummy_telegraph)
	_dummy.slam_released.connect(_on_dummy_slam)

	_hud.update_player_hp(_player.hp, _player.max_hp)
	_hud.update_enemy_hp(_dummy.hp, _dummy.max_hp)


func _process(delta: float) -> void:
	if _hitstop_timer > 0.0:
		var real_delta := delta / maxf(Engine.time_scale, 0.05)
		_hitstop_timer -= real_delta
		Engine.time_scale = 0.18 if _hitstop_timer > 0.0 else 1.0

	# Keyboard fallback for desktop testing
	var kb := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		kb.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		kb.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		kb.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		kb.y += 1.0
	if Input.is_key_pressed(KEY_Q):
		_camera_yaw += 1.8 * delta
	if Input.is_key_pressed(KEY_E):
		_camera_yaw -= 1.8 * delta

	_player.move_input = kb.normalized() if kb.length() > 0.05 else _joystick_vec
	_player.camera_yaw = _camera_yaw

	_update_camera(delta)
	_hud.update_stats(_ko_count, Engine.get_frames_per_second(), _player.get_dash_cooldown_ratio())


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_J or event.keycode == KEY_SPACE:
			_player.request_attack()
		elif event.keycode == KEY_K or event.keycode == KEY_SHIFT:
			_player.request_dash()
		elif event.keycode == KEY_R:
			_on_reset()
		elif event.keycode == KEY_C:
			_on_toggle_camera()


func _update_camera(delta: float) -> void:
	var dist := 6.6 if _camera_close else 9.2
	var height := 4.4 if _camera_close else 6.6
	var offset := Vector3(sin(_camera_yaw) * dist, height, cos(_camera_yaw) * dist)
	var desired_pos := _player.global_position + offset

	if _shake_strength > 0.01:
		desired_pos += Vector3(
			randf_range(-_shake_strength, _shake_strength),
			randf_range(-_shake_strength, _shake_strength),
			0.0
		)
		_shake_strength = lerpf(_shake_strength, 0.0, minf(1.0, delta * 14.0))

	_camera.global_position = _camera.global_position.lerp(desired_pos, minf(1.0, delta * 9.0))
	var look_target := _player.global_position + Vector3(0.0, 1.15, 0.0)
	if _dummy.is_alive():
		look_target = look_target.lerp(_dummy.global_position + Vector3(0.0, 1.0, 0.0), 0.25)
	_camera.look_at(look_target, Vector3.UP)


func _on_hit_enemy(damage: int, combo_step: int, hit_pos: Vector3) -> void:
	_shake_strength = 0.26 if combo_step == 3 else 0.13
	_hitstop_timer = 0.045 if combo_step == 3 else 0.025
	var col := Color(1.0, 0.35, 0.55) if combo_step == 3 else Color(1.0, 0.85, 0.30)
	_hud.show_banner("COMBO x%d  -%d" % [combo_step, damage], col, 1.0)
	_spawn_hit_spark(hit_pos, col)


func _on_perfect_dodge() -> void:
	_shake_strength = 0.12
	_hud.show_banner("PERFECT DODGE!", Color(0.30, 0.95, 1.0), 1.3)


func _on_dummy_defeated(total: int) -> void:
	_ko_count = total
	_shake_strength = 0.36
	_hud.show_banner("TARGET KO! (#%d)" % total, Color(0.45, 1.0, 0.55), 1.8)


func _on_dummy_telegraph() -> void:
	_hud.show_banner("WARNING! TAP DASH", Color(1.0, 0.45, 0.25), 1.1)


func _on_dummy_slam(origin: Vector3, radius: float) -> void:
	_shake_strength = 0.28
	var dist := _player.global_position.distance_to(origin)
	if dist <= radius:
		_player.take_damage(20, origin)


func _on_reset() -> void:
	Engine.time_scale = 1.0
	_hitstop_timer = 0.0
	_camera_yaw = 0.0
	_player.reset_player()
	_dummy.reset_dummy()
	_hud.show_banner("ARENA RESET", Color(0.70, 0.88, 1.0), 1.2)


func _on_toggle_camera() -> void:
	_camera_close = not _camera_close
	_hud.show_banner("CLOSE CAM" if _camera_close else "WIDE CAM", Color(0.70, 0.88, 1.0), 1.0)


func _spawn_hit_spark(pos: Vector3, color: Color) -> void:
	var spark := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.32
	sphere.height = 0.64
	spark.mesh = sphere
	spark.global_position = pos
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color.r, color.g, color.b, 0.85)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 3.0
	spark.material_override = mat
	add_child(spark)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(spark, "scale", Vector3(2.4, 2.4, 2.4), 0.18)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.18)
	tw.chain().tween_callback(spark.queue_free)
