class_name V10FreeRoamCameraRig
extends Node

## Autonomous Free-Roam Camera Rig for 《给明天留一份》 v10.0.
## Composes cleanly on top of SceneStage25D / ParallaxCamera25D without modifying v9 scripts:
##   - Gentle autonomous room-panning during FREE_ROAM (strictly bounded within ±48 px)
##   - Subtle smooth focus zoom (1.0x -> 1.10x) onto inspected domestic objects
##   - Clean return to resting frame (pan = Vector2.ZERO, zoom = 1.0x)
##   - Complete freeze under reduced_motion (zero drift, zero zoom motion, _process disabled)
##   - Frame-rate-independent exponential smoothing (1 - exp(-rate * dt)) and idle _process gating

signal roam_state_changed(state: RoamCameraState)
signal focus_started(object_id: StringName, target_pan: Vector2, target_zoom: float)
signal focus_settled(object_id: StringName)
signal returned_to_rest()
signal atmosphere_preset_loaded(scene_id: StringName, from_disk: bool)

enum RoamCameraState {
	IDLE = 0,
	FREE_ROAM = 1,
	FOCUSED_OBJECT = 2,
}

const DESIGN_SIZE: Vector2 = Vector2(1280.0, 720.0)
const DESIGN_CENTER: Vector2 = Vector2(640.0, 360.0)
const ATMOSPHERE_DATA_DIR: String = "res://data/v10/atmosphere"
const EXPLORE_DATA_DIR: String = "res://data/v10/explore"

const MAX_PAN_X_PX: float = 48.0
const MAX_PAN_Y_PX: float = 28.0
const REST_ZOOM: float = 1.0
const FOCUS_ZOOM_DEFAULT: float = 1.10
const FOCUS_ZOOM_MAX: float = 1.10
const MIN_DRIFT_PERIOD_SEC: float = 4.0

const PAN_PERIOD_PRIMARY_SEC: float = 24.0   # divides 3600s rollover cleanly
const PAN_PERIOD_SECONDARY_SEC: float = 15.0 # divides 3600s rollover cleanly
const PAN_PERIOD_VERTICAL_SEC: float = 30.0  # divides 3600s rollover cleanly

@export_range(1.0, 14.0, 0.5) var pan_smoothing_rate: float = 4.5
@export_range(1.0, 14.0, 0.5) var zoom_smoothing_rate: float = 5.0
@export_range(0.0, 48.0, 1.0) var auto_pan_amplitude_x_px: float = 36.0
@export_range(0.0, 24.0, 1.0) var auto_pan_amplitude_y_px: float = 12.0
@export_range(0.05, 0.5, 0.02) var focus_pan_weight: float = 0.28

var _bound_stage: Node2D = null
var _camera_rig: ParallaxCamera25D = null

var _state: RoamCameraState = RoamCameraState.IDLE
var _reduced_motion: bool = false
var _elapsed_sec: float = 0.0

var _current_pan: Vector2 = Vector2.ZERO
var _target_pan: Vector2 = Vector2.ZERO
var _manual_pan_offset: Vector2 = Vector2.ZERO

var _current_zoom: float = REST_ZOOM
var _target_zoom: float = REST_ZOOM

var _focused_object_id: StringName = &""
var _focus_settled_emitted: bool = true
var _rest_emitted: bool = true

var _active_scene_id: StringName = &""
var _atmosphere_preset: Dictionary = {}
var _atmosphere_loaded_from_disk: bool = false
var _active_max_pan_x_px: float = MAX_PAN_X_PX
var _active_max_pan_y_px: float = MAX_PAN_Y_PX
var _active_drift_amp_x_px: float = -1.0
var _active_drift_amp_y_px: float = -1.0
var _active_drift_period_sec: float = PAN_PERIOD_PRIMARY_SEC
var _active_default_inspect_zoom: float = FOCUS_ZOOM_DEFAULT
var _inspect_zoom_points: Dictionary = {}


func _ready() -> void:
	set_process(false)
	call_deferred(&"_auto_bind_parent")


func _auto_bind_parent() -> void:
	if _camera_rig != null or _bound_stage != null:
		return
	var parent_node: Node = get_parent()
	if parent_node is SceneStage25D:
		bind_stage(parent_node as SceneStage25D)
	elif parent_node is ParallaxCamera25D:
		bind_camera(parent_node as ParallaxCamera25D)


func _exit_tree() -> void:
	prepare_shutdown()


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	step_camera(delta)


## Binds to a SceneStage25D (resolving its ParallaxCamera25D automatically).
func bind_stage(stage: Node2D) -> void:
	_bound_stage = stage
	if stage == null:
		_camera_rig = null
		return
	if stage is SceneStage25D:
		var stage_25d: SceneStage25D = stage as SceneStage25D
		_camera_rig = stage_25d.get_parallax_camera()
	elif stage.has_method(&"get_parallax_camera"):
		var raw_cam: Variant = stage.call(&"get_parallax_camera")
		if raw_cam is ParallaxCamera25D:
			_camera_rig = raw_cam as ParallaxCamera25D
	else:
		var found: Node = stage.get_node_or_null("ParallaxCamera25D")
		if found is ParallaxCamera25D:
			_camera_rig = found as ParallaxCamera25D
	_push_pose_to_camera(true)


## Directly binds a ParallaxCamera25D instance.
func bind_camera(camera: ParallaxCamera25D) -> void:
	_camera_rig = camera
	_push_pose_to_camera(true)


## Loads per-scene camera choreography and atmosphere metadata from
## res://data/v10/atmosphere/scene_XX_atmosphere_choreography.json, with a
## graceful fallback to SceneAtmospherePresets + res://data/v10/explore/
## hotspots whenever the atmosphere JSON is not yet present on disk.
func load_atmosphere_preset(scene_id: String) -> Dictionary:
	var canonical_id: StringName = SceneAtmospherePresets.canonical_stage_id(StringName(scene_id))
	var scene_prefix: String = _extract_scene_prefix(canonical_id)
	_active_scene_id = canonical_id
	_atmosphere_loaded_from_disk = false
	_inspect_zoom_points.clear()
	_reset_choreography_overrides()

	var loaded_dict: Dictionary = _load_json_dict(_resolve_atmosphere_path(canonical_id, scene_prefix))
	if not loaded_dict.is_empty():
		_atmosphere_loaded_from_disk = true
		_atmosphere_preset = loaded_dict.duplicate(true)
		_apply_choreography_dict(loaded_dict)
	else:
		_atmosphere_preset = _build_fallback_atmosphere_dict(canonical_id)

	# Always merge free-roam explore hotspot anchors as fallback inspect-zoom targets
	# across all 10 scenes (scene_00..scene_09) without overwriting authored zoom points.
	_merge_explore_hotspot_anchors(scene_prefix)

	if _state == RoamCameraState.FREE_ROAM and not _reduced_motion:
		_compute_free_roam_target_pan()

	atmosphere_preset_loaded.emit(canonical_id, _atmosphere_loaded_from_disk)
	return _atmosphere_preset.duplicate(true)


## Smoothly pans and zooms onto a hotspot registered by load_atmosphere_preset().
## Returns true if the hotspot anchor was found across the active scene's zoom points.
func focus_on_hotspot_id(
	hotspot_id: StringName,
	custom_zoom: float = -1.0,
	immediate: bool = false
) -> bool:
	var key: String = String(hotspot_id).strip_edges()
	if key.is_empty():
		return false
	var entry: Dictionary = _find_inspect_zoom_entry(key)
	if entry.is_empty():
		return false
	var anchor: Vector2 = _parse_vec2(entry.get("anchor_norm", Vector2(0.5, 0.5)), Vector2(0.5, 0.5))
	var z_val: float = custom_zoom if custom_zoom >= REST_ZOOM else float(entry.get("zoom", _active_default_inspect_zoom))
	focus_on_object(hotspot_id, anchor, z_val, immediate)
	return true


func get_active_scene_id() -> StringName:
	return _active_scene_id


func get_atmosphere_preset() -> Dictionary:
	return _atmosphere_preset.duplicate(true)


func is_atmosphere_loaded_from_disk() -> bool:
	return _atmosphere_loaded_from_disk


func get_inspect_zoom_points() -> Dictionary:
	return _inspect_zoom_points.duplicate(true)


func has_inspect_zoom_point(hotspot_id: StringName) -> bool:
	return not _find_inspect_zoom_entry(String(hotspot_id).strip_edges()).is_empty()


## Enables or disables autonomous FREE_ROAM room-panning.
func set_free_roam_active(active: bool, immediate: bool = false) -> void:
	if active:
		_focused_object_id = &""
		_focus_settled_emitted = true
		_rest_emitted = false
		_set_state(RoamCameraState.FREE_ROAM)
		if _reduced_motion:
			_snap_to_rest()
			_sync_process_state()
			return
		_target_zoom = REST_ZOOM
		_compute_free_roam_target_pan()
		if immediate:
			_current_pan = _target_pan
			_current_zoom = _target_zoom
			_push_pose_to_camera(true)
		_sync_process_state()
	else:
		return_to_resting_frame(immediate)


## Smoothly pans and zooms (1.0x -> 1.10x) onto an inspected domestic object.
## Accepts normalized (0..1, 0..1) coordinates OR 1280x720 design pixel coordinates.
func focus_on_object(
	object_id: StringName,
	anchor_norm_or_px: Vector2,
	custom_zoom: float = FOCUS_ZOOM_DEFAULT,
	immediate: bool = false
) -> void:
	_focused_object_id = object_id
	_rest_emitted = false
	_set_state(RoamCameraState.FOCUSED_OBJECT)

	if _reduced_motion:
		_snap_to_rest()
		_focus_settled_emitted = true
		focus_started.emit(object_id, Vector2.ZERO, REST_ZOOM)
		focus_settled.emit(object_id)
		_sync_process_state()
		return

	var target_px: Vector2 = _to_design_px(anchor_norm_or_px)
	var raw_pan: Vector2 = (DESIGN_CENTER - target_px) * focus_pan_weight
	_target_pan = _clamp_pan(raw_pan)
	_target_zoom = clampf(custom_zoom, REST_ZOOM, FOCUS_ZOOM_MAX)
	_focus_settled_emitted = false

	focus_started.emit(object_id, _target_pan, _target_zoom)

	if immediate:
		_current_pan = _target_pan
		_current_zoom = _target_zoom
		_focus_settled_emitted = true
		_push_pose_to_camera(true)
		focus_settled.emit(object_id)

	_sync_process_state()


## Convenience wrapper accepting a v10 free-roam hotspot Dictionary.
func focus_on_hotspot(hotspot: Dictionary, immediate: bool = false) -> void:
	if hotspot.is_empty():
		return
	var oid: StringName = StringName(String(hotspot.get("id", hotspot.get("hotspot_id", ""))))
	var anchor: Vector2 = Vector2(0.5, 0.5)
	var raw_anchor: Variant = hotspot.get("anchor_norm", hotspot.get("anchor", null))
	if raw_anchor is Vector2:
		anchor = raw_anchor as Vector2
	elif raw_anchor is Array and (raw_anchor as Array).size() >= 2:
		var arr: Array = raw_anchor as Array
		anchor = Vector2(float(arr[0]), float(arr[1]))
	var z_val: float = _active_default_inspect_zoom
	if hotspot.has("focus_zoom"):
		z_val = float(hotspot["focus_zoom"])
	elif hotspot.has("zoom"):
		z_val = float(hotspot["zoom"])
	else:
		var indexed: Dictionary = _find_inspect_zoom_entry(String(oid))
		if not indexed.is_empty() and indexed.has("zoom"):
			z_val = float(indexed["zoom"])
	focus_on_object(oid, anchor, z_val, immediate)


## Releases object focus, either resuming gentle FREE_ROAM or returning to idle rest.
func clear_focus(resume_free_roam: bool = true, immediate: bool = false) -> void:
	if resume_free_roam:
		set_free_roam_active(true, immediate)
	else:
		return_to_resting_frame(immediate)


## Smoothly returns camera pan to Vector2.ZERO and zoom to 1.0x, then gates _process(false).
func return_to_resting_frame(immediate: bool = false) -> void:
	_focused_object_id = &""
	_focus_settled_emitted = true
	_manual_pan_offset = Vector2.ZERO
	_target_pan = Vector2.ZERO
	_target_zoom = REST_ZOOM
	_set_state(RoamCameraState.IDLE)

	if immediate or _reduced_motion:
		_snap_to_rest()
		if not _rest_emitted:
			_rest_emitted = true
			returned_to_rest.emit()
		_sync_process_state()
		return

	_rest_emitted = false
	_sync_process_state()


## Optional bounded manual nudge offset during FREE_ROAM (clamped within ±48 px).
func add_roam_pan_delta(delta_px: Vector2) -> void:
	if _reduced_motion or _state != RoamCameraState.FREE_ROAM:
		return
	_manual_pan_offset = _clamp_pan(_manual_pan_offset + delta_px)
	_compute_free_roam_target_pan()


func set_manual_pan_offset(offset_px: Vector2) -> void:
	if _reduced_motion:
		_manual_pan_offset = Vector2.ZERO
		return
	_manual_pan_offset = _clamp_pan(offset_px)
	if _state == RoamCameraState.FREE_ROAM:
		_compute_free_roam_target_pan()


## Freezes all autonomous panning and focus zoom immediately when reduced_motion is enabled.
func set_reduced_motion(enabled: bool) -> void:
	if _reduced_motion == enabled:
		return
	_reduced_motion = enabled
	if _reduced_motion:
		_manual_pan_offset = Vector2.ZERO
		_snap_to_rest()
		if _state == RoamCameraState.FOCUSED_OBJECT and not _focus_settled_emitted:
			_focus_settled_emitted = true
			focus_settled.emit(_focused_object_id)
		if _state == RoamCameraState.IDLE and not _rest_emitted:
			_rest_emitted = true
			returned_to_rest.emit()
	elif _state == RoamCameraState.FREE_ROAM:
		_compute_free_roam_target_pan()
	_sync_process_state()


func apply_settings(snapshot: Dictionary) -> void:
	if snapshot.has("reduced_motion"):
		set_reduced_motion(bool(snapshot["reduced_motion"]))


func is_reduced_motion() -> bool:
	return _reduced_motion


func get_roam_state() -> RoamCameraState:
	return _state


func get_focused_object_id() -> StringName:
	return _focused_object_id


func get_current_pan() -> Vector2:
	return _current_pan


func get_target_pan() -> Vector2:
	return _target_pan


func get_current_zoom() -> float:
	return _current_zoom


func get_target_zoom() -> float:
	return _target_zoom


func get_current_pose() -> Transform2D:
	return Transform2D(0.0, Vector2(_current_zoom, _current_zoom), 0.0, _current_pan)


## Deterministic frame step exposed for both _process() and headless frame-rate parity tests.
func step_camera(delta: float) -> void:
	if delta <= 0.0:
		return
	if _reduced_motion:
		_snap_to_rest()
		_sync_process_state()
		return

	if _state == RoamCameraState.FREE_ROAM:
		_elapsed_sec = fmod(_elapsed_sec + delta, 3600.0)
		_compute_free_roam_target_pan()

	var pan_alpha: float = 1.0 - exp(-pan_smoothing_rate * delta)
	var zoom_alpha: float = 1.0 - exp(-zoom_smoothing_rate * delta)

	_current_pan = _clamp_pan(_current_pan.lerp(_target_pan, pan_alpha))
	_current_zoom = clampf(lerpf(_current_zoom, _target_zoom, zoom_alpha), REST_ZOOM, FOCUS_ZOOM_MAX)

	var pan_settled: bool = _current_pan.distance_to(_target_pan) < 0.12
	var zoom_settled: bool = absf(_current_zoom - _target_zoom) < 0.0008

	if pan_settled and zoom_settled:
		_current_pan = _target_pan
		_current_zoom = _target_zoom
		if _state == RoamCameraState.FOCUSED_OBJECT and not _focus_settled_emitted:
			_focus_settled_emitted = true
			focus_settled.emit(_focused_object_id)
			_sync_process_state()
		elif _state == RoamCameraState.IDLE and not _rest_emitted:
			_rest_emitted = true
			returned_to_rest.emit()
			_sync_process_state()

	_push_pose_to_camera(true)


func prepare_shutdown() -> void:
	set_process(false)
	_bound_stage = null
	_camera_rig = null
	_focused_object_id = &""
	_active_scene_id = &""
	_atmosphere_preset.clear()
	_inspect_zoom_points.clear()
	_atmosphere_loaded_from_disk = false
	_reset_choreography_overrides()
	_state = RoamCameraState.IDLE
	_manual_pan_offset = Vector2.ZERO
	_current_pan = Vector2.ZERO
	_target_pan = Vector2.ZERO
	_current_zoom = REST_ZOOM
	_target_zoom = REST_ZOOM


func _set_state(next_state: RoamCameraState) -> void:
	if _state == next_state:
		return
	_state = next_state
	roam_state_changed.emit(_state)


func _compute_free_roam_target_pan() -> void:
	var base_x: float = _active_drift_amp_x_px if _active_drift_amp_x_px >= 0.0 else auto_pan_amplitude_x_px
	var base_y: float = _active_drift_amp_y_px if _active_drift_amp_y_px >= 0.0 else auto_pan_amplitude_y_px
	var amp_x: float = clampf(base_x, 0.0, _active_max_pan_x_px)
	var amp_y: float = clampf(base_y, 0.0, _active_max_pan_y_px)
	var primary_period: float = maxf(_active_drift_period_sec, MIN_DRIFT_PERIOD_SEC)
	var p1: float = (_elapsed_sec / primary_period) * TAU
	var p2: float = (_elapsed_sec / PAN_PERIOD_SECONDARY_SEC) * TAU
	var pv: float = (_elapsed_sec / PAN_PERIOD_VERTICAL_SEC) * TAU
	var auto_x: float = (0.72 * sin(p1) + 0.28 * sin(p2)) * amp_x
	var auto_y: float = cos(pv) * amp_y
	_target_pan = _clamp_pan_active(Vector2(auto_x, auto_y) + _manual_pan_offset)


func _snap_to_rest() -> void:
	_current_pan = Vector2.ZERO
	_target_pan = Vector2.ZERO
	_current_zoom = REST_ZOOM
	_target_zoom = REST_ZOOM
	_push_pose_to_camera(true)


func _push_pose_to_camera(immediate: bool) -> void:
	if _camera_rig == null or not is_instance_valid(_camera_rig):
		return
	_camera_rig.set_camera_pose(get_current_pose(), immediate)


func _sync_process_state() -> void:
	if _reduced_motion:
		set_process(false)
		return
	if _state == RoamCameraState.FREE_ROAM:
		set_process(true)
		return
	if _state == RoamCameraState.FOCUSED_OBJECT:
		set_process(not _focus_settled_emitted)
		return
	set_process(not _rest_emitted)


func _clamp_pan_active(pan: Vector2) -> Vector2:
	return Vector2(
		clampf(pan.x, -_active_max_pan_x_px, _active_max_pan_x_px),
		clampf(pan.y, -_active_max_pan_y_px, _active_max_pan_y_px)
	)


func _reset_choreography_overrides() -> void:
	_active_max_pan_x_px = MAX_PAN_X_PX
	_active_max_pan_y_px = MAX_PAN_Y_PX
	_active_drift_amp_x_px = -1.0
	_active_drift_amp_y_px = -1.0
	_active_drift_period_sec = PAN_PERIOD_PRIMARY_SEC
	_active_default_inspect_zoom = FOCUS_ZOOM_DEFAULT


func _apply_choreography_dict(data: Dictionary) -> void:
	var choreo_var: Variant = data.get("camera_choreography", {})
	if not (choreo_var is Dictionary):
		return
	var choreo: Dictionary = choreo_var as Dictionary

	if choreo.has("max_pan_offset_px"):
		_apply_max_pan_value(choreo["max_pan_offset_px"])
	elif choreo.has("max_pan_px"):
		_apply_max_pan_value(choreo["max_pan_px"])

	var idle_drift_var: Variant = choreo.get("idle_drift", null)
	if idle_drift_var is Dictionary:
		var idle_drift: Dictionary = idle_drift_var as Dictionary
		if bool(idle_drift.get("enabled", true)):
			var amp_v: Vector2 = _parse_vec2(idle_drift.get("amplitude_px", null), Vector2(auto_pan_amplitude_x_px, auto_pan_amplitude_y_px))
			_active_drift_amp_x_px = clampf(absf(amp_v.x), 0.0, _active_max_pan_x_px)
			_active_drift_amp_y_px = clampf(absf(amp_v.y), 0.0, _active_max_pan_y_px)
			if idle_drift.has("period_sec"):
				_active_drift_period_sec = maxf(_parse_float(idle_drift["period_sec"], PAN_PERIOD_PRIMARY_SEC), MIN_DRIFT_PERIOD_SEC)
		else:
			_active_drift_amp_x_px = 0.0
			_active_drift_amp_y_px = 0.0
	elif choreo.has("subtle_drift_px"):
		var drift_v: Vector2 = _parse_vec2(choreo["subtle_drift_px"], Vector2(auto_pan_amplitude_x_px, auto_pan_amplitude_y_px))
		_active_drift_amp_x_px = clampf(absf(drift_v.x), 0.0, _active_max_pan_x_px)
		_active_drift_amp_y_px = clampf(absf(drift_v.y), 0.0, _active_max_pan_y_px)

	if choreo.has("drift_period_sec"):
		_active_drift_period_sec = maxf(_parse_float(choreo["drift_period_sec"], PAN_PERIOD_PRIMARY_SEC), MIN_DRIFT_PERIOD_SEC)

	if choreo.has("inspect_zoom_scale"):
		_active_default_inspect_zoom = clampf(_parse_float(choreo["inspect_zoom_scale"], FOCUS_ZOOM_DEFAULT), REST_ZOOM, FOCUS_ZOOM_MAX)

	var default_transition_sec: float = _parse_float(choreo.get("inspect_transition_sec", 0.65), 0.65)
	var points_var: Variant = choreo.get("inspect_zoom_points", [])
	if points_var is Array:
		for raw_pt: Variant in (points_var as Array):
			if not (raw_pt is Dictionary):
				continue
			var pt: Dictionary = raw_pt as Dictionary
			var hid: String = String(pt.get("hotspot_id", pt.get("id", ""))).strip_edges()
			if hid.is_empty():
				continue
			var anchor: Vector2 = _parse_vec2(pt.get("anchor_norm", pt.get("anchor", Vector2(0.5, 0.5))), Vector2(0.5, 0.5))
			var z_val: float = clampf(_parse_float(pt.get("zoom", _active_default_inspect_zoom), _active_default_inspect_zoom), REST_ZOOM, FOCUS_ZOOM_MAX)
			var normalized_pt: Dictionary = {
				"hotspot_id": hid,
				"anchor_norm": anchor,
				"zoom": z_val,
				"transition_sec": _parse_float(pt.get("transition_sec", default_transition_sec), default_transition_sec),
			}
			_inspect_zoom_points[hid] = normalized_pt


func _apply_max_pan_value(raw: Variant) -> void:
	if raw is float or raw is int:
		_active_max_pan_x_px = clampf(float(raw), 0.0, MAX_PAN_X_PX)
	elif raw is Vector2 or raw is Array or raw is Dictionary:
		var pan_v: Vector2 = _parse_vec2(raw, Vector2(MAX_PAN_X_PX, MAX_PAN_Y_PX))
		_active_max_pan_x_px = clampf(absf(pan_v.x), 0.0, MAX_PAN_X_PX)
		_active_max_pan_y_px = clampf(absf(pan_v.y), 0.0, MAX_PAN_Y_PX)
	else:
		_active_max_pan_x_px = clampf(_parse_float(raw, MAX_PAN_X_PX), 0.0, MAX_PAN_X_PX)


func _merge_explore_hotspot_anchors(scene_prefix: String) -> void:
	if scene_prefix.is_empty():
		return
	var explore_path: String = "%s/%s_free_roam.json" % [EXPLORE_DATA_DIR, scene_prefix]
	var explore_dict: Dictionary = _load_json_dict(explore_path)
	if explore_dict.is_empty():
		return
	var hotspots_var: Variant = explore_dict.get("hotspots", [])
	if not (hotspots_var is Array):
		return
	for raw_hs: Variant in (hotspots_var as Array):
		if not (raw_hs is Dictionary):
			continue
		var hs: Dictionary = raw_hs as Dictionary
		var hid: String = String(hs.get("hotspot_id", hs.get("id", ""))).strip_edges()
		if hid.is_empty():
			continue
		var anchor: Vector2 = _parse_vec2(hs.get("anchor_norm", hs.get("anchor", Vector2(0.5, 0.5))), Vector2(0.5, 0.5))
		var entry: Dictionary = {
			"hotspot_id": hid,
			"anchor_norm": anchor,
			"zoom": clampf(_parse_float(hs.get("focus_zoom", _active_default_inspect_zoom), _active_default_inspect_zoom), REST_ZOOM, FOCUS_ZOOM_MAX),
			"transition_sec": 0.65,
		}
		if not _inspect_zoom_points.has(hid):
			_inspect_zoom_points[hid] = entry
		var prop_id: String = String(hs.get("canonical_prop_id", "")).strip_edges()
		if not prop_id.is_empty() and not _inspect_zoom_points.has(prop_id):
			_inspect_zoom_points[prop_id] = entry


func _find_inspect_zoom_entry(key: String) -> Dictionary:
	if _inspect_zoom_points.has(key):
		var found: Variant = _inspect_zoom_points[key]
		if found is Dictionary:
			return found as Dictionary
	if not key.begins_with("hs_") and _inspect_zoom_points.has("hs_" + key):
		var prefixed: Variant = _inspect_zoom_points["hs_" + key]
		if prefixed is Dictionary:
			return prefixed as Dictionary
	return {}


static func _extract_scene_prefix(canonical_id: StringName) -> String:
	var s: String = String(canonical_id)
	var parts: PackedStringArray = s.split("_")
	if parts.size() >= 2 and parts[0] == "scene":
		return "%s_%s" % [parts[0], parts[1]]
	return s


static func _resolve_atmosphere_path(canonical_id: StringName, scene_prefix: String) -> String:
	var prefix_path: String = "%s/%s_atmosphere_choreography.json" % [ATMOSPHERE_DATA_DIR, scene_prefix]
	if FileAccess.file_exists(prefix_path):
		return prefix_path
	var full_path: String = "%s/%s_atmosphere_choreography.json" % [ATMOSPHERE_DATA_DIR, String(canonical_id)]
	if FileAccess.file_exists(full_path):
		return full_path
	return prefix_path


static func _load_json_dict(res_path: String) -> Dictionary:
	if res_path.is_empty() or not FileAccess.file_exists(res_path):
		return {}
	var raw_text: String = FileAccess.get_file_as_string(res_path)
	if raw_text.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(raw_text)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


static func _build_fallback_atmosphere_dict(canonical_id: StringName) -> Dictionary:
	var preset: Dictionary[String, Variant] = SceneAtmospherePresets.get_preset(canonical_id)
	return {
		"schema": "pkson.v10.atmosphere_choreography.fallback.v1",
		"scene_id": String(canonical_id),
		"family_boundary_safe": true,
		"lighting_palette": {
			"lum_min": float(preset.get("lum_floor", 0.22)),
			"lum_max": float(preset.get("lum_ceiling", 0.62)),
		},
		"camera_choreography": {
			"resting_zoom": REST_ZOOM,
			"max_pan_px": MAX_PAN_X_PX,
			"subtle_drift_px": [36.0, 12.0],
			"drift_period_sec": PAN_PERIOD_PRIMARY_SEC,
			"inspect_zoom_scale": FOCUS_ZOOM_DEFAULT,
			"inspect_zoom_points": [],
		},
	}


static func _parse_float(raw: Variant, fallback: float) -> float:
	if raw is float:
		return raw as float
	if raw is int:
		return float(raw as int)
	if raw is String:
		var s: String = (raw as String).strip_edges()
		if s.is_valid_float():
			return s.to_float()
	if raw is Array:
		var arr: Array = raw as Array
		if arr.size() >= 1:
			return _parse_float(arr[0], fallback)
	return fallback


static func _parse_vec2(raw: Variant, fallback: Vector2) -> Vector2:
	if raw is Vector2:
		return raw as Vector2
	if raw is Array:
		var arr: Array = raw as Array
		if arr.size() >= 2:
			return Vector2(_parse_float(arr[0], fallback.x), _parse_float(arr[1], fallback.y))
	if raw is Dictionary:
		var d: Dictionary = raw as Dictionary
		if d.has("x") or d.has("y"):
			return Vector2(_parse_float(d.get("x", fallback.x), fallback.x), _parse_float(d.get("y", fallback.y), fallback.y))
	return fallback


static func _clamp_pan(pan: Vector2) -> Vector2:
	return Vector2(
		clampf(pan.x, -MAX_PAN_X_PX, MAX_PAN_X_PX),
		clampf(pan.y, -MAX_PAN_Y_PX, MAX_PAN_Y_PX)
	)


static func _to_design_px(coord: Vector2) -> Vector2:
	if coord.x >= 0.0 and coord.x <= 1.0 and coord.y >= 0.0 and coord.y <= 1.0:
		return Vector2(coord.x * DESIGN_SIZE.x, coord.y * DESIGN_SIZE.y)
	return Vector2(clampf(coord.x, 0.0, DESIGN_SIZE.x), clampf(coord.y, 0.0, DESIGN_SIZE.y))
