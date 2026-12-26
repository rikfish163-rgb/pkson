class_name CameraRig
extends Node3D
## 8-preset exponential-damped 3D camera rail (1.0 - exp(-9.5 * delta)) for v8.0 miniature study.

signal preset_changed(preset_id: String, quadrant_id: String, instant: bool)
signal drag_ray_lock_changed(locked: bool)

const DAMPING_LAMBDA: float = 9.5
const BASE_ASPECT: float = 16.0 / 9.0
const MIN_VFOV_DEG: float = 22.0
const MAX_VFOV_DEG: float = 56.0
const MAX_HFOV_DEG: float = 78.0
const ULTRAWIDE_DAMP: float = 0.35
const ULTRAWIDE_MIN_SCALE: float = 0.92
const PARALLAX_X_M: float = 0.022
const PARALLAX_Y_M: float = 0.015
const PARALLAX_LOOK_M: float = 0.006
const MAX_SHAKE_M: float = 0.032
const MAX_SHAKE_ROLL_RAD: float = deg_to_rad(0.45)
const SHAKE_DECAY_PER_SEC: float = 3.4

const PRESET_ORDER: Array[String] = [
	"TITLE", "LETTER", "QUAD_DESK", "QUAD_WINDOW",
	"QUAD_KITCHEN_CORNER", "QUAD_SHELF", "JOURNAL_FOCUS", "END",
]

const PRESETS: Dictionary = {
	"TITLE": {"pos": Vector3(0.15, 0.95, 1.93), "target": Vector3(0.0, 0.21, 0.0), "fov": 40.0, "parallax_mult": 1.0, "quadrant": "QUAD_DESK"},
	"LETTER": {"pos": Vector3(0.0, 1.55, 1.43), "target": Vector3(0.0, 0.035, -0.015), "fov": 40.0, "parallax_mult": 0.40, "quadrant": "QUAD_DESK"},
	"QUAD_DESK": {"pos": Vector3(0.0, 1.78, 1.48), "target": Vector3(0.0, 0.02, 0.04), "fov": 40.0, "parallax_mult": 0.65, "quadrant": "QUAD_DESK"},
	"QUAD_WINDOW": {"pos": Vector3(0.36, 0.76, 0.92), "target": Vector3(0.62, 0.44, -0.88), "fov": 42.0, "parallax_mult": 1.10, "quadrant": "QUAD_WINDOW"},
	"QUAD_KITCHEN_CORNER": {"pos": Vector3(-0.62, 0.96, 1.38), "target": Vector3(-1.68, 0.26, -0.36), "fov": 40.0, "parallax_mult": 0.75, "quadrant": "QUAD_KITCHEN_CORNER"},
	"QUAD_SHELF": {"pos": Vector3(0.58, 0.98, 1.36), "target": Vector3(1.66, 0.32, -0.34), "fov": 40.0, "parallax_mult": 0.80, "quadrant": "QUAD_SHELF"},
	"JOURNAL_FOCUS": {"pos": Vector3(0.04, 1.08, 0.84), "target": Vector3(0.0, 0.03, 0.02), "fov": 34.0, "parallax_mult": 0.25, "quadrant": "QUAD_DESK"},
	"END": {"pos": Vector3(0.0, 0.72, 1.54), "target": Vector3(0.02, 0.25, -0.02), "fov": 38.0, "parallax_mult": 0.35, "quadrant": "QUAD_DESK"},
}

const PRESET_ALIASES: Dictionary = {
	"EDITOR": "QUAD_DESK", "DESK": "QUAD_DESK", "WINDOW": "QUAD_WINDOW",
	"QUAD_KITCHEN": "QUAD_KITCHEN_CORNER", "KITCHEN": "QUAD_KITCHEN_CORNER",
	"SHELF": "QUAD_SHELF", "JOURNAL": "JOURNAL_FOCUS", "FINALE": "END",
	"CAM_TITLE_WIDE": "TITLE", "CAM_NOTE_FOLD_CLOSEUP": "LETTER",
	"CAM_DESK_EDIT": "QUAD_DESK", "CAM_WINDOW_GAZE": "QUAD_WINDOW",
	"CAM_KITCHEN_CORNER": "QUAD_KITCHEN_CORNER", "CAM_SHELF_DISPLAY": "QUAD_SHELF",
	"CAM_JOURNAL_SPREAD": "JOURNAL_FOCUS", "CAM_FINALE_PULLBACK": "END",
}

var _camera: Camera3D = null
var _owned_camera: Camera3D = null
var _owns_camera: bool = false
var _bound_viewport: Viewport = null
var _current_preset: String = "TITLE"
var _current_quadrant: String = "QUAD_DESK"
var _base_target_pos: Vector3 = Vector3(0.15, 0.95, 1.93)
var _base_target_look: Vector3 = Vector3(0.0, 0.21, 0.0)
var _base_target_fov: float = 40.0
var _parallax_mult: float = 1.0
var _cur_base_pos: Vector3 = Vector3(0.15, 0.95, 1.93)
var _cur_look: Vector3 = Vector3(0.0, 0.21, 0.0)
var _cur_base_fov: float = 40.0
var _cur_effective_fov: float = 40.0
var _parallax_target: Vector2 = Vector2.ZERO
var _parallax_cur: Vector2 = Vector2.ZERO
var _parallax_scale: float = 1.0
var _shake_trauma: float = 0.0
var _shake_phase: float = 0.0
var _shake_scale: float = 1.0
var _drag_ray_locked: bool = false
var _reduced_motion: bool = false

func _ready() -> void:
	if _camera == null or not is_instance_valid(_camera):
		_ensure_owned_camera()
	_sync_initial_settings()
	_connect_event_bus()
	_bind_viewport_resize()
	_apply_camera_transform()

func _exit_tree() -> void:
	_disconnect_event_bus()
	_unbind_viewport_resize()
	if _owned_camera != null and is_instance_valid(_owned_camera) and _owned_camera.get_parent() == null:
		_owned_camera.free()
	_owned_camera = null
	if _owns_camera:
		_camera = null
		_owns_camera = false

func _process(delta: float) -> void:
	if _camera == null or not is_instance_valid(_camera):
		return
	var dt: float = maxf(delta, 0.0)
	var alpha: float = clampf(1.0 - exp(-DAMPING_LAMBDA * dt), 0.0, 1.0)
	if _drag_ray_locked:
		_shake_trauma = 0.0
		return
	if _reduced_motion:
		_cur_base_pos = _base_target_pos
		_cur_look = _base_target_look
		_cur_base_fov = _base_target_fov
		_parallax_cur = Vector2.ZERO
		_shake_trauma = 0.0
	else:
		_cur_base_pos = _cur_base_pos.lerp(_base_target_pos, alpha)
		_cur_look = _cur_look.lerp(_base_target_look, alpha)
		_cur_base_fov = lerpf(_cur_base_fov, _base_target_fov, alpha)
		_parallax_cur = _parallax_cur.lerp(_parallax_target, alpha)
		if _shake_trauma > 0.0001:
			_shake_phase += dt
			_shake_trauma = maxf(0.0, _shake_trauma - SHAKE_DECAY_PER_SEC * dt)
		else:
			_shake_trauma = 0.0
	_apply_camera_transform()

static func resolve_preset_id(preset_id: String) -> String:
	var key: String = preset_id.strip_edges().to_upper()
	if PRESETS.has(key):
		return key
	if PRESET_ALIASES.has(key):
		return String(PRESET_ALIASES.get(key, "QUAD_DESK"))
	return ""

func has_preset(preset_id: String) -> bool:
	return resolve_preset_id(preset_id) != ""

func get_preset_data(preset_id: String) -> Dictionary:
	var resolved: String = resolve_preset_id(preset_id)
	return {} if resolved == "" else (PRESETS.get(resolved, {}) as Dictionary).duplicate(true)

func attach_camera(camera: Camera3D) -> void:
	if camera == null or not is_instance_valid(camera):
		_ensure_owned_camera()
		_bind_viewport_resize()
		_apply_camera_transform()
		return
	if camera != _owned_camera:
		_dispose_owned_camera()
		_owns_camera = false
	_camera = camera
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_bind_viewport_resize()
	_apply_camera_transform()

func get_camera() -> Camera3D:
	if _camera == null or not is_instance_valid(_camera):
		_ensure_owned_camera()
		_apply_camera_transform()
	return _camera

func set_preset(preset_id: String, instant: bool = false) -> void:
	var resolved: String = resolve_preset_id(preset_id)
	if resolved == "":
		push_warning("CameraRig: unknown preset_id '%s', falling back to QUAD_DESK." % preset_id)
		resolved = "QUAD_DESK"
	var p: Dictionary = PRESETS.get(resolved, PRESETS["QUAD_DESK"]) as Dictionary
	_current_preset = resolved
	_current_quadrant = String(p.get("quadrant", "QUAD_DESK"))
	_base_target_pos = p.get("pos", Vector3(0.0, 1.78, 1.48)) as Vector3
	_base_target_look = p.get("target", Vector3(0.0, 0.02, 0.04)) as Vector3
	_base_target_fov = float(p.get("fov", 40.0))
	_parallax_mult = float(p.get("parallax_mult", 0.65))
	var do_instant: bool = instant or _reduced_motion
	if do_instant:
		_snap_to_targets()
	preset_changed.emit(_current_preset, _current_quadrant, do_instant)

func set_camera_preset(preset_id: String, instant: bool = false) -> void:
	set_preset(preset_id, instant)

func get_current_preset() -> String:
	return _current_preset

func set_custom_pose(pos: Vector3, target: Vector3, fov: float, instant: bool = false) -> void:
	_current_preset = "CUSTOM"
	_base_target_pos = pos
	_base_target_look = target
	_base_target_fov = clampf(fov, MIN_VFOV_DEG, MAX_VFOV_DEG)
	if instant or _reduced_motion:
		_snap_to_targets()

func set_parallax(norm: Vector2) -> void:
	_parallax_target = norm.clamp(Vector2(-1.0, -1.0), Vector2(1.0, 1.0))
	if _reduced_motion:
		_parallax_cur = Vector2.ZERO

func add_shake(power: float = 0.012) -> void:
	if _reduced_motion or _drag_ray_locked or power <= 0.0 or _shake_scale <= 0.0:
		return
	var scaled_power: float = power * _shake_scale
	if scaled_power <= 0.06:
		var amp_m: float = clampf(scaled_power, 0.0, MAX_SHAKE_M)
		_shake_trauma = clampf(maxf(_shake_trauma, sqrt(amp_m / MAX_SHAKE_M)), 0.0, 1.0)
	else:
		_shake_trauma = clampf(_shake_trauma + scaled_power, 0.0, 1.0)

func shake(power: float = 0.012) -> void:
	add_shake(power)

func set_drag_ray_locked(locked: bool) -> void:
	if _drag_ray_locked == locked:
		return
	_drag_ray_locked = locked
	if _drag_ray_locked:
		_shake_trauma = 0.0
		_apply_camera_transform()
	drag_ray_lock_changed.emit(_drag_ray_locked)

func is_drag_ray_locked() -> bool:
	return _drag_ray_locked

func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled
	if _reduced_motion:
		_parallax_cur = Vector2.ZERO
		_shake_trauma = 0.0
		_snap_to_targets()

func is_reduced_motion() -> bool:
	return _reduced_motion

func get_effective_fov() -> float:
	return _cur_effective_fov

func compute_effective_fov(base_fov_deg: float, aspect: float) -> float:
	var safe_fov: float = clampf(base_fov_deg, MIN_VFOV_DEG, MAX_VFOV_DEG)
	var safe_aspect: float = clampf(aspect, 0.4, 5.0) if aspect > 0.01 else BASE_ASPECT
	var half_tan_base: float = tan(deg_to_rad(safe_fov) * 0.5)
	var half_tan_eff: float = half_tan_base
	if safe_aspect < BASE_ASPECT:
		half_tan_eff = minf(half_tan_base * (BASE_ASPECT / safe_aspect), tan(deg_to_rad(MAX_VFOV_DEG) * 0.5))
	elif safe_aspect > BASE_ASPECT:
		var uw_scale: float = clampf(lerpf(1.0, BASE_ASPECT / safe_aspect, ULTRAWIDE_DAMP), ULTRAWIDE_MIN_SCALE, 1.0)
		half_tan_eff = minf(half_tan_base * uw_scale, tan(deg_to_rad(MAX_HFOV_DEG) * 0.5) / safe_aspect)
	return clampf(rad_to_deg(2.0 * atan(half_tan_eff)), MIN_VFOV_DEG, MAX_VFOV_DEG)

func _snap_to_targets() -> void:
	_cur_base_pos = _base_target_pos
	_cur_look = _base_target_look
	_cur_base_fov = _base_target_fov
	if _reduced_motion:
		_parallax_cur = Vector2.ZERO
		_shake_trauma = 0.0
	_apply_camera_transform()

func _apply_camera_transform() -> void:
	if _camera == null or not is_instance_valid(_camera):
		return
	_cur_effective_fov = compute_effective_fov(_cur_base_fov, _get_viewport_aspect())
	var view_vec: Vector3 = _cur_look - _cur_base_pos
	var dist: float = view_vec.length()
	var base_basis: Basis = Basis.IDENTITY
	if dist > 0.00001:
		var dir: Vector3 = view_vec / dist
		var ref_up: Vector3 = Vector3.FORWARD if absf(dir.dot(Vector3.UP)) > 0.999 else Vector3.UP
		base_basis = Basis.looking_at(dir, ref_up)
	var p_vec: Vector2 = Vector2.ZERO if _reduced_motion else (_parallax_cur * _parallax_mult * _parallax_scale)
	var p_pos_off: Vector3 = base_basis.x * (p_vec.x * PARALLAX_X_M) + base_basis.y * (-p_vec.y * PARALLAX_Y_M)
	var p_look_off: Vector3 = base_basis.x * (p_vec.x * PARALLAX_LOOK_M) + base_basis.y * (-p_vec.y * PARALLAX_LOOK_M)
	var sh_off: Vector3 = Vector3.ZERO
	var roll_rad: float = 0.0
	if not _reduced_motion and not _drag_ray_locked and _shake_trauma > 0.0001:
		var amp: float = _shake_trauma * _shake_trauma * MAX_SHAKE_M
		var sx: float = sin(_shake_phase * 37.0) * 0.65 + cos(_shake_phase * 61.0) * 0.35
		var sy: float = cos(_shake_phase * 43.0) * 0.70 + sin(_shake_phase * 71.0) * 0.30
		sh_off = base_basis.x * (sx * amp) + base_basis.y * (sy * amp)
		roll_rad = sin(_shake_phase * 29.0) * (_shake_trauma * _shake_trauma * MAX_SHAKE_ROLL_RAD)
	var final_pos: Vector3 = _cur_base_pos + p_pos_off + sh_off
	var final_forward: Vector3 = (_cur_look + p_look_off) - final_pos
	var final_basis: Basis = base_basis
	if final_forward.length_squared() > 0.0000001:
		var f_dir: Vector3 = final_forward.normalized()
		var f_up: Vector3 = Vector3.FORWARD if absf(f_dir.dot(Vector3.UP)) > 0.999 else Vector3.UP
		final_basis = Basis.looking_at(f_dir, f_up)
	if absf(roll_rad) > 0.000001:
		final_basis = final_basis.rotated(final_basis.z, roll_rad)
	var xform := Transform3D(final_basis, final_pos)
	if _camera.is_inside_tree():
		_camera.global_transform = xform
	else:
		_camera.transform = xform
	_camera.fov = _cur_effective_fov

func _get_viewport_aspect() -> float:
	var vp: Viewport = null
	if _camera != null and is_instance_valid(_camera) and _camera.is_inside_tree():
		vp = _camera.get_viewport()
	elif is_inside_tree():
		vp = get_viewport()
	if vp != null:
		if vp is SubViewport:
			var sv_size: Vector2i = (vp as SubViewport).size
			if sv_size.x > 1 and sv_size.y > 1:
				return float(sv_size.x) / float(sv_size.y)
		var sz: Vector2 = vp.get_visible_rect().size
		if DisplayServer.get_name() == "headless" and vp is Window and is_equal_approx(sz.x, sz.y):
			return BASE_ASPECT
		if sz.x > 16.0 and sz.y > 16.0:
			return sz.x / sz.y
	return BASE_ASPECT

func _ensure_owned_camera() -> void:
	if _owned_camera != null and is_instance_valid(_owned_camera):
		_camera = _owned_camera
		_owns_camera = true
		return
	_owned_camera = Camera3D.new()
	_owned_camera.name = "RigCamera3D"
	_owned_camera.near = 0.05
	_owned_camera.far = 30.0
	_owned_camera.fov = _cur_base_fov
	_owned_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_owned_camera.current = true
	add_child(_owned_camera)
	_camera = _owned_camera
	_owns_camera = true

func _dispose_owned_camera() -> void:
	if _owned_camera != null and is_instance_valid(_owned_camera):
		if _owned_camera.get_parent() != null:
			_owned_camera.get_parent().remove_child(_owned_camera)
		_owned_camera.free()
	_owned_camera = null

func _bind_viewport_resize() -> void:
	_unbind_viewport_resize()
	if not is_inside_tree():
		return
	var vp: Viewport = _camera.get_viewport() if (_camera != null and is_instance_valid(_camera) and _camera.is_inside_tree()) else get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_size_changed):
		vp.size_changed.connect(_on_viewport_size_changed)
		_bound_viewport = vp

func _unbind_viewport_resize() -> void:
	if _bound_viewport != null and is_instance_valid(_bound_viewport):
		if _bound_viewport.size_changed.is_connected(_on_viewport_size_changed):
			_bound_viewport.size_changed.disconnect(_on_viewport_size_changed)
	_bound_viewport = null

func _on_viewport_size_changed() -> void:
	if not _drag_ray_locked:
		_apply_camera_transform()

func _sync_initial_settings() -> void:
	var ledger: Node = get_node_or_null("/root/SoulLedger")
	if ledger == null:
		return
	var settings_obj: Variant = ledger.get("settings")
	if settings_obj is Object and (settings_obj as Object).has_method("get_setting"):
		var rm: Variant = (settings_obj as Object).call("get_setting", "reduced_motion", false)
		if rm != null:
			set_reduced_motion(bool(rm))

func _connect_event_bus() -> void:
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus == null:
		return
	if bus.has_signal("quadrant_changed") and not bus.is_connected("quadrant_changed", _on_bus_quadrant_changed):
		bus.connect("quadrant_changed", _on_bus_quadrant_changed)
	if bus.has_signal("settings_changed") and not bus.is_connected("settings_changed", _on_bus_settings_changed):
		bus.connect("settings_changed", _on_bus_settings_changed)
	var room_bridge: Variant = bus.get("room")
	if room_bridge is Object:
		var rb: Object = room_bridge as Object
		if rb.has_signal("camera_focus_requested") and not rb.is_connected("camera_focus_requested", _on_room_camera_focus_requested):
			rb.connect("camera_focus_requested", _on_room_camera_focus_requested)

func _disconnect_event_bus() -> void:
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus == null:
		return
	if bus.has_signal("quadrant_changed") and bus.is_connected("quadrant_changed", _on_bus_quadrant_changed):
		bus.disconnect("quadrant_changed", _on_bus_quadrant_changed)
	if bus.has_signal("settings_changed") and bus.is_connected("settings_changed", _on_bus_settings_changed):
		bus.disconnect("settings_changed", _on_bus_settings_changed)
	var room_bridge: Variant = bus.get("room")
	if room_bridge is Object:
		var rb: Object = room_bridge as Object
		if rb.has_signal("camera_focus_requested") and rb.is_connected("camera_focus_requested", _on_room_camera_focus_requested):
			rb.disconnect("camera_focus_requested", _on_room_camera_focus_requested)

func _on_bus_quadrant_changed(quad_id: String, instant: bool = false) -> void:
	if not _drag_ray_locked or instant:
		if has_preset(quad_id):
			set_preset(quad_id, instant)

func _on_room_camera_focus_requested(cam_id: String, quad_id: String, instant: bool = false) -> void:
	if _drag_ray_locked and not instant:
		return
	if has_preset(cam_id):
		set_preset(cam_id, instant)
	elif has_preset(quad_id):
		set_preset(quad_id, instant)

func _on_bus_settings_changed(a: Variant = null, b: Variant = null) -> void:
	if a is Dictionary:
		var d: Dictionary = a as Dictionary
		for k: Variant in d.keys():
			_apply_setting_entry(String(k), d[k])
	elif a != null:
		_apply_setting_entry(String(a), b)

func _apply_setting_entry(key: String, value: Variant) -> void:
	match key:
		"reduced_motion", "camera_reduce_motion":
			set_reduced_motion(bool(value))
		"camera_parallax_scale":
			_parallax_scale = clampf(float(value), 0.0, 2.0)
			if not _drag_ray_locked:
				_apply_camera_transform()
		"camera_shake_scale":
			_shake_scale = clampf(float(value), 0.0, 2.0)
			if _shake_scale <= 0.0:
				_shake_trauma = 0.0
