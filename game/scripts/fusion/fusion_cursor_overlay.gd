class_name FusionCursorOverlay
extends CanvasLayer

## Transparent 3D overlay hosting HeartResourceCursor3D cleanly over SceneStage25D.
## Strictly mouse_filter = MOUSE_FILTER_IGNORE so 2D UI & paper cards receive real inputs.
## Maps 2D viewport coordinates onto the XZ plane (y = 0) via Camera3D ray intersection.

const HEART_CURSOR_SCRIPT_PATH: String = "res://scripts/prototype_d/heart_resource_cursor.gd"

var _svc: SubViewportContainer = null
var _vp: SubViewport = null
var _world: Node3D = null
var _cam: Camera3D = null
var _env: WorldEnvironment = null
var _key_light: DirectionalLight3D = null
var _fill_light: DirectionalLight3D = null
var _cursor: Node3D = null
var _plane: Plane = Plane(Vector3.UP, 0.0)
var _last_screen_pos: Vector2 = Vector2(960.0, 220.0)
var _active_hearts_target: int = 20
var _initialized: bool = false


func _ready() -> void:
	layer = 60
	name = "FusionCursorOverlay"
	ensure_built()


func _exit_tree() -> void:
	prepare_shutdown()


func ensure_built() -> void:
	if _initialized:
		return
	_initialized = true

	_svc = SubViewportContainer.new()
	_svc.name = "HeartCursorViewportHost"
	_svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_svc.stretch = true
	_svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_svc)

	_vp = SubViewport.new()
	_vp.name = "HeartCursorSubViewport"
	_vp.size = Vector2i(1280, 720)
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.handle_input_locally = false
	_vp.gui_disable_input = true
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_svc.add_child(_vp)

	_world = Node3D.new()
	_world.name = "HeartCursorWorld"
	_vp.add_child(_world)

	var env_res: Environment = Environment.new()
	env_res.background_mode = Environment.BG_CLEAR_COLOR
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env_res.ambient_light_color = Color(1.0, 0.90, 0.80, 1.0)
	env_res.ambient_light_energy = 0.72
	env_res.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env = WorldEnvironment.new()
	_env.name = "HeartCursorEnv"
	_env.environment = env_res
	_world.add_child(_env)

	_cam = Camera3D.new()
	_cam.name = "HeartCursorCamera"
	_cam.fov = 38.0
	_cam.near = 0.1
	_cam.far = 40.0
	_cam.position = Vector3(0.0, 9.6, 4.6)
	_world.add_child(_cam)
	_cam.look_at(Vector3(0.0, 0.0, 0.25), Vector3.UP)
	_cam.make_current()

	_key_light = DirectionalLight3D.new()
	_key_light.name = "WarmKeyLight"
	_key_light.light_color = Color(1.0, 0.92, 0.80, 1.0)
	_key_light.light_energy = 1.65
	_key_light.rotation_degrees = Vector3(-52.0, 32.0, 0.0)
	_world.add_child(_key_light)

	_fill_light = DirectionalLight3D.new()
	_fill_light.name = "SoftFillLight"
	_fill_light.light_color = Color(0.95, 0.84, 0.82, 1.0)
	_fill_light.light_energy = 0.65
	_fill_light.rotation_degrees = Vector3(-28.0, -140.0, 0.0)
	_world.add_child(_fill_light)

	if ResourceLoader.exists(HEART_CURSOR_SCRIPT_PATH):
		var script_res: Script = load(HEART_CURSOR_SCRIPT_PATH) as Script
		if script_res != null:
			_cursor = Node3D.new()
			_cursor.name = "HeartResourceCursor3D"
			_cursor.set_script(script_res)
			_world.add_child(_cursor)
			if _cursor.has_method("set_love_progress"):
				_cursor.call("set_love_progress", 0, 0.72)
			if _cursor.has_method("set_active_hearts"):
				_cursor.call("set_active_hearts", _active_hearts_target)
			if _cursor.has_method("snap_to_world_pos"):
				_cursor.call("snap_to_world_pos", screen_to_world(_last_screen_pos))


func screen_to_world(screen_pos: Vector2) -> Vector3:
	if _cam == null or _vp == null:
		return Vector3.ZERO
	var vp_size: Vector2 = Vector2(_vp.size)
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		vp_size = Vector2(1280.0, 720.0)
	var win_size: Vector2 = get_viewport().get_visible_rect().size if get_viewport() != null else vp_size
	if win_size.x <= 1.0 or win_size.y <= 1.0:
		win_size = vp_size
	var mapped: Vector2 = Vector2(screen_pos.x * vp_size.x / win_size.x, screen_pos.y * vp_size.y / win_size.y)
	var origin: Vector3 = _cam.project_ray_origin(mapped)
	var normal: Vector3 = _cam.project_ray_normal(mapped)
	var hit: Variant = _plane.intersects_ray(origin, normal)
	if hit is Vector3:
		var p: Vector3 = hit as Vector3
		return Vector3(clampf(p.x, -7.0, 7.0), 0.16, clampf(p.z, -4.2, 4.2))
	return Vector3.ZERO


func set_pointer_screen(screen_pos: Vector2, snap: bool = false) -> void:
	ensure_built()
	_last_screen_pos = screen_pos
	if _cursor == null:
		return
	var wp: Vector3 = screen_to_world(screen_pos)
	if snap and _cursor.has_method("snap_to_world_pos"):
		_cursor.call("snap_to_world_pos", wp)
	elif _cursor.has_method("set_target_world_pos"):
		_cursor.call("set_target_world_pos", wp)


func set_morph_state(state: int) -> void:
	ensure_built()
	if _cursor != null and _cursor.has_method("set_morph_state"):
		_cursor.call("set_morph_state", state)


func set_love_progress(level: int, growth: float, active_hearts: int = -1) -> void:
	ensure_built()
	if _cursor != null and _cursor.has_method("set_love_progress"):
		_cursor.call("set_love_progress", level, growth)
	if active_hearts > 0:
		_active_hearts_target = clampi(active_hearts, 1, 54)
		if _cursor != null and _cursor.has_method("set_active_hearts"):
			_cursor.call("set_active_hearts", _active_hearts_target)


func set_reduced_motion(enabled: bool) -> void:
	if _cursor != null and _cursor.has_method("set_reduced_motion"):
		_cursor.call("set_reduced_motion", enabled)


func spawn_stamp_at_screen(screen_pos: Vector2, tag: int) -> void:
	if _cursor != null and _cursor.has_method("spawn_heart_stamp"):
		var wp: Vector3 = screen_to_world(screen_pos)
		_cursor.call("spawn_heart_stamp", Vector3(wp.x, 0.02, wp.z), tag)


func clear_stamps_for_tag(tag: int) -> void:
	if _cursor != null and _cursor.has_method("clear_stamps_for_tag"):
		_cursor.call("clear_stamps_for_tag", tag)


func absorb_love_from_screen(screen_pos: Vector2, count: int = 8) -> void:
	if _cursor != null and _cursor.has_method("absorb_love_from"):
		_cursor.call("absorb_love_from", screen_to_world(screen_pos), count)


func launch_hearts_between_screens(from_screen: Vector2, to_screen: Vector2, count: int = 6) -> void:
	if _cursor != null and _cursor.has_method("launch_hearts_to"):
		_cursor.call("launch_hearts_to", screen_to_world(from_screen), screen_to_world(to_screen), count)


func get_heart_count() -> int:
	if _cursor != null and _cursor.has_method("get_visible_heart_count"):
		return int(_cursor.call("get_visible_heart_count"))
	return _active_hearts_target


func get_love_growth() -> float:
	if _cursor != null and _cursor.has_method("get_love_growth"):
		return float(_cursor.call("get_love_growth"))
	return 0.72


func get_active_stamp_count() -> int:
	if _cursor != null and _cursor.has_method("get_active_stamp_count"):
		return int(_cursor.call("get_active_stamp_count"))
	return 0


func get_active_flight_count() -> int:
	if _cursor != null and _cursor.has_method("get_active_flight_count"):
		return int(_cursor.call("get_active_flight_count"))
	return 0


func get_cursor_node() -> Node3D:
	return _cursor


func prepare_shutdown() -> void:
	if _cursor != null and is_instance_valid(_cursor) and _cursor.has_method("cleanup"):
		_cursor.call("cleanup")
	_cursor = null
	_initialized = false
