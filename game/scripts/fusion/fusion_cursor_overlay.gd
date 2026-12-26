class_name FusionCursorOverlay
extends CanvasLayer

## Transparent 3D overlay hosting a harmonized watercolor-cinnabar HeartResourceCursor3D
## plus the Blender 5.3.1 beveled 3D Heart Wax Seal Medallion for Act 5's morning postcard.
## Trails subtly to the lower-right of the pointer so characters stay 100% readable!

const HEART_CURSOR_SCRIPT_PATH: String = "res://scripts/prototype_d/heart_resource_cursor.gd"
const WAX_SEAL_GLB_PATH: String = "res://assets/fusion/models/heart_wax_seal.glb"
const POINTER_TRAIL_OFFSET: Vector2 = Vector2(78.0, 56.0)

var _svc: SubViewportContainer = null
var _vp: SubViewport = null
var _world: Node3D = null
var _cam: Camera3D = null
var _env: WorldEnvironment = null
var _key_light: DirectionalLight3D = null
var _fill_light: DirectionalLight3D = null
var _cursor: Node3D = null
var _seal_medallion: Node3D = null
var _plane: Plane = Plane(Vector3.UP, 0.0)
var _last_screen_pos: Vector2 = Vector2(960.0, 520.0)
var _active_hearts_target: int = 20
var _parked_mode: bool = false
var _initialized: bool = false
var _shutting_down: bool = false


func _ready() -> void:
	layer = 60
	name = "FusionCursorOverlay"
	ensure_built()


func _exit_tree() -> void:
	prepare_shutdown()


func ensure_built() -> void:
	if _initialized or _shutting_down:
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

	var env_res := Environment.new()
	env_res.background_mode = Environment.BG_CLEAR_COLOR
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env_res.ambient_light_color = Color(0.98, 0.89, 0.80, 1.0)
	env_res.ambient_light_energy = 0.62
	env_res.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env = WorldEnvironment.new()
	_env.name = "HeartCursorEnv"
	_env.environment = env_res
	_world.add_child(_env)

	# Elevated softer camera so the 20 -> 54 heart cluster reads refined and painterly
	_cam = Camera3D.new()
	_cam.name = "HeartCursorCamera"
	_cam.fov = 36.0
	_cam.near = 0.1
	_cam.far = 45.0
	_cam.position = Vector3(0.0, 12.6, 5.4)
	_world.add_child(_cam)
	_cam.look_at(Vector3(0.0, 0.0, 0.25), Vector3.UP)
	_cam.make_current()

	_key_light = DirectionalLight3D.new()
	_key_light.name = "WarmKeyLight"
	_key_light.light_color = Color(1.0, 0.90, 0.78, 1.0)
	_key_light.light_energy = 1.25
	_key_light.rotation_degrees = Vector3(-54.0, 34.0, 0.0)
	_world.add_child(_key_light)

	_fill_light = DirectionalLight3D.new()
	_fill_light.name = "SoftFillLight"
	_fill_light.light_color = Color(0.92, 0.82, 0.78, 1.0)
	_fill_light.light_energy = 0.50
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
				_cursor.call("snap_to_world_pos", screen_to_world(_last_screen_pos + POINTER_TRAIL_OFFSET))

	# Load Blender 5.3.1 procedural 3D wax seal medallion (shown in Act 5 postcard corner)
	if ResourceLoader.exists(WAX_SEAL_GLB_PATH):
		var seal_scene: PackedScene = load(WAX_SEAL_GLB_PATH) as PackedScene
		if seal_scene != null:
			_seal_medallion = seal_scene.instantiate() as Node3D
			if _seal_medallion != null:
				_seal_medallion.name = "HeartWaxSealMedallion3D"
				_seal_medallion.scale = Vector3.ONE * 1.15
				_seal_medallion.visible = false
				_world.add_child(_seal_medallion)


func screen_to_world(screen_pos: Vector2) -> Vector3:
	if _cam == null or _vp == null:
		return Vector3.ZERO
	var vp_size: Vector2 = Vector2(_vp.size)
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		vp_size = Vector2(1280.0, 720.0)
	var host_rect: Rect2 = _svc.get_global_rect() if _svc != null else Rect2(Vector2.ZERO, vp_size)
	if host_rect.size.x <= 1.0 or host_rect.size.y <= 1.0:
		host_rect = Rect2(Vector2.ZERO, vp_size)
	var local_pos: Vector2 = screen_pos - host_rect.position
	var mapped := Vector2(local_pos.x * vp_size.x / host_rect.size.x, local_pos.y * vp_size.y / host_rect.size.y)
	var origin: Vector3 = _cam.project_ray_origin(mapped)
	var normal: Vector3 = _cam.project_ray_normal(mapped)
	var hit: Variant = _plane.intersects_ray(origin, normal)
	if hit is Vector3:
		var p: Vector3 = hit as Vector3
		return Vector3(clampf(p.x, -8.5, 8.5), 0.14, clampf(p.z, -5.0, 5.0))
	return Vector3.ZERO


func set_cursor_visible(show_cursor: bool) -> void:
	ensure_built()
	if _cursor != null:
		_cursor.visible = show_cursor and (not _parked_mode or _seal_medallion == null or not _seal_medallion.visible)
	if not show_cursor and _seal_medallion != null:
		_seal_medallion.visible = false
	if _vp != null:
		var any_vis: bool = show_cursor or (_seal_medallion != null and _seal_medallion.visible)
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if any_vis else SubViewport.UPDATE_DISABLED


func set_parked(parked: bool, park_screen_pos: Vector2 = Vector2(822.0, 468.0), show_seal_medallion: bool = false) -> void:
	ensure_built()
	_parked_mode = parked
	if parked:
		var wp: Vector3 = screen_to_world(park_screen_pos)
		if _cursor != null and _cursor.has_method("set_target_world_pos"):
			_cursor.call("set_target_world_pos", wp)
		if _cursor != null:
			_cursor.visible = not show_seal_medallion
		if _seal_medallion != null:
			_seal_medallion.visible = show_seal_medallion
			if show_seal_medallion:
				_seal_medallion.position = Vector3(wp.x, 0.14, wp.z)
				# GLB face normal lies along -Z after export_yup=True; rotate +90° around X so gold heart faces +Y toward camera
				_seal_medallion.rotation_degrees = Vector3(90.0, -10.0, 0.0)
	else:
		if _cursor != null:
			_cursor.visible = true
		if _seal_medallion != null:
			_seal_medallion.visible = false
	if _vp != null:
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func set_pointer_screen(screen_pos: Vector2, snap: bool = false) -> void:
	ensure_built()
	_last_screen_pos = screen_pos
	if _parked_mode or _cursor == null:
		return
	var offset: Vector2 = Vector2.ZERO if snap else POINTER_TRAIL_OFFSET
	var wp: Vector3 = screen_to_world(screen_pos + offset)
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
	ensure_built()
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


func get_heart_count() -> int:
	if _cursor != null and _cursor.has_method("get_visible_heart_count"):
		return int(_cursor.call("get_visible_heart_count"))
	return _active_hearts_target


func get_love_growth() -> float:
	if _cursor != null and _cursor.has_method("get_love_growth"):
		return float(_cursor.call("get_love_growth"))
	return 0.72


func has_seal_medallion() -> bool:
	return _seal_medallion != null


func get_cursor_node() -> Node3D:
	return _cursor


func prepare_shutdown() -> void:
	_shutting_down = true
	if _vp != null and is_instance_valid(_vp):
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _cursor != null and is_instance_valid(_cursor) and _cursor.has_method("cleanup"):
		_cursor.call("cleanup")
	if _svc != null and is_instance_valid(_svc):
		_svc.queue_free()
	_svc = null
	_vp = null
	_world = null
	_cam = null
	_cursor = null
	_seal_medallion = null
	_initialized = false
