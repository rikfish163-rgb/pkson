class_name GestureMemoryRibbon
extends Control

## Module 7 (v10.0): Poetic Tactile Gesture Memory Recorder & Morning Light Replay
## for 《给明天留一份》.
##
## Purely atmospheric — zero text, zero panels, zero input interception
## (`MOUSE_FILTER_IGNORE`, `FOCUS_NONE`, `0.0` HUD occlusion).
##
## Lifecycle:
## 1. During Prologue & Act I, records normalized (0..1) tactile gesture traces as
##    the player wipes frosted glass, peels tangerines, or traces warm surfaces
##    (with full `tap_replace_drag` parity via natural curved tap arcs).
## 2. Stores up to 4 traces safely with deterministic smoothing, arc-length
##    resampling, JSON-safe export/import, and irreversible `family_boundary_locked`
##    filtering.
## 3. In Act IV Monday morning (`scene_05_morning_open_window` / workbench), gently
##    replays stored traces as soft golden sunlit dust-ribbons drifting across the
##    open window (`<= 4.2 px` breeze drift). Under `reduced_motion`, displays calm
##    static golden traces with zero motion and `_process(false)`.

signal recording_started(source_kind: StringName, prop_id: StringName)
signal trace_recorded(trace_index: int, total_traces: int, source_kind: StringName)
signal replay_started(trace_count: int, reduced_motion: bool)
signal replay_stopped()
signal replay_cycle_completed(cycle_index: int)
signal family_boundary_locked_changed(locked: bool)
signal epilogue_ribbon_lines_loaded(ending_id: String, count: int)
signal ribbon_reflection_triggered(trace_index: int, reflection: Dictionary)

const MAX_STORED_TRACES: int = 4
const MAX_POINTS_PER_TRACE: int = 48
const RESAMPLE_POINTS: int = 32
const MIN_POINT_SPACING_NORM: float = 0.012
const MIN_RECORD_POINTS: int = 2
const MOTES_PER_TRACE: int = 8

const EPILOGUE_DATA_DIR: String = "res://data/v10/epilogue"
const EPILOGUE_RIBBON_ARRAY_KEYS: PackedStringArray = [
	"gesture_ribbon_reflections",
	"gesture_ribbon_lines",
	"golden_ribbon_reflections",
	"golden_ribbon_lines",
]

const SOURCE_GLASS_WIPE: StringName = &"glass_wipe"
const SOURCE_TANGERINE_PEEL: StringName = &"tangerine_peel"
const SOURCE_WARM_SURFACE: StringName = &"warm_surface"
const SOURCE_AMBIENT_BREEZE: StringName = &"ambient_breeze"

## Default sunlit open-window replay region in normalized viewport space (y <= 0.72,
## well clear of bottom subtitle safe zone).
const DEFAULT_REPLAY_WINDOW_NORM: Rect2 = Rect2(0.10, 0.06, 0.68, 0.66)

## Calm morning replay cadence (seconds) — matches SceneAtmospherePresets morning mood.
const TRACE_STAGGER_SEC: float = 2.6
const TRACE_UNFURL_SEC: float = 3.2
const TRACE_HOLD_SEC: float = 2.8
const TRACE_FADE_SEC: float = 2.2
const TRACE_LIFETIME_SEC: float = TRACE_UNFURL_SEC + TRACE_HOLD_SEC + TRACE_FADE_SEC
const REPLAY_FADE_IN_SEC: float = 0.85
const REPLAY_FADE_OUT_SEC: float = 0.65
const MAX_BREEZE_DRIFT_PX: float = 4.2
const REDUCED_MOTION_STATIC_ALPHA: float = 0.78

## Canonical morning sunlight palette (warm cream-gold, zero #000000 / #FFFFFF).
const COLOR_GOLD_HALO_GLASS: Color = Color(0.980, 0.906, 0.710, 1.0)
const COLOR_GOLD_BODY_GLASS: Color = Color(0.992, 0.933, 0.765, 1.0)
const COLOR_GOLD_CORE_GLASS: Color = Color(0.996, 0.969, 0.875, 1.0)

const COLOR_GOLD_HALO_TANGERINE: Color = Color(0.969, 0.808, 0.514, 1.0)
const COLOR_GOLD_BODY_TANGERINE: Color = Color(0.988, 0.867, 0.608, 1.0)
const COLOR_GOLD_CORE_TANGERINE: Color = Color(0.996, 0.945, 0.812, 1.0)

const COLOR_GOLD_HALO_WARM: Color = Color(0.976, 0.871, 0.635, 1.0)
const COLOR_GOLD_BODY_WARM: Color = Color(0.992, 0.914, 0.718, 1.0)
const COLOR_GOLD_CORE_WARM: Color = Color(0.996, 0.961, 0.855, 1.0)

@export var replay_window_norm: Rect2 = DEFAULT_REPLAY_WINDOW_NORM:
	set(value):
		set_replay_window_norm(value)
	get:
		return _replay_window_norm

@export_range(0.15, 1.0, 0.05) var master_intensity: float = 0.90:
	set(value):
		_master_intensity = clampf(value, 0.15, 1.0)
		if _replaying:
			queue_redraw()
	get:
		return _master_intensity

@export var loop_replay: bool = true

var _replay_window_norm: Rect2 = DEFAULT_REPLAY_WINDOW_NORM
var _master_intensity: float = 0.90

var _built: bool = false
var _reduced_motion: bool = false
var _tap_replace_drag: bool = false
var _font_scale: float = 1.0
var _family_boundary_locked: bool = false
var _bound_settings: Node = null

## Stored trace entries (bounded to MAX_STORED_TRACES == 4).
var _traces: Array[Dictionary] = []
var _next_trace_seq: int = 1

## Epilogue ribbon reflection metadata loaded from res://data/v10/epilogue/ending_*.json
## (purely data + signal emission; GestureMemoryRibbon never draws text panels, preserving 0.0 HUD occlusion).
var _epilogue_ending_id: String = ""
var _epilogue_ribbon_lines: Array[Dictionary] = []
var _emitted_reflection_indices: Dictionary[int, bool] = {}

## Active recording buffer.
var _recording: bool = false
var _active_points: PackedVector2Array = PackedVector2Array()
var _active_source_kind: StringName = SOURCE_WARM_SURFACE
var _active_prop_id: StringName = &""
var _active_scene_id: StringName = &""
var _active_act_tag: StringName = &"prologue"
var _active_family_linked: bool = false

## Act IV morning replay runtime state.
var _replaying: bool = false
var _fading_out: bool = false
var _replay_elapsed_sec: float = 0.0
var _replay_cycle_index: int = 0
var _replay_fade_alpha: float = 0.0
var _fade_in_elapsed_sec: float = 0.0
var _fade_out_elapsed_sec: float = 0.0
var _fade_out_start_alpha: float = 0.0


func _ready() -> void:
	ensure_layout()
	add_to_group(&"qa_gesture_ribbon")
	bind_app_settings()
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_resized):
		vp.size_changed.connect(_on_viewport_resized)
	set_process(false)


func _exit_tree() -> void:
	prepare_shutdown()


func _process(delta: float) -> void:
	if not _replaying:
		set_process(false)
		return
	if _reduced_motion:
		set_process(false)
		return
	step_replay(delta)


func ensure_layout() -> void:
	if _built:
		return
	_built = true
	name = "GestureMemoryRibbon"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	clip_contents = true
	visible = false
	modulate = Color(1.0, 1.0, 1.0, 1.0)


func bind_app_settings(settings_node: Node = null) -> void:
	unbind_app_settings()
	var target: Node = settings_node
	if target == null and is_inside_tree():
		target = get_node_or_null("/root/AppSettings")
	if target == null:
		return
	_bound_settings = target
	if target.has_signal(&"settings_updated"):
		if not target.is_connected(&"settings_updated", _on_app_settings_updated):
			target.connect(&"settings_updated", _on_app_settings_updated)
	if target.has_method(&"snapshot"):
		var snap_raw: Variant = target.call(&"snapshot")
		if snap_raw is Dictionary:
			apply_settings(snap_raw as Dictionary)


func unbind_app_settings() -> void:
	if _bound_settings != null and is_instance_valid(_bound_settings):
		if _bound_settings.has_signal(&"settings_updated") and _bound_settings.is_connected(&"settings_updated", _on_app_settings_updated):
			_bound_settings.disconnect(&"settings_updated", _on_app_settings_updated)
	_bound_settings = null


func apply_settings(snapshot: Dictionary) -> void:
	if snapshot.has("reduced_motion"):
		set_reduced_motion(bool(snapshot.get("reduced_motion", false)))
	if snapshot.has("tap_replace_drag"):
		set_tap_replace_drag(bool(snapshot.get("tap_replace_drag", false)))
	if snapshot.has("font_scale"):
		set_font_scale(float(snapshot.get("font_scale", 1.0)))


func set_reduced_motion(enabled: bool) -> void:
	if _reduced_motion == enabled:
		return
	_reduced_motion = enabled
	if _replaying:
		if _fading_out and _reduced_motion:
			_finish_stop_replay()
			return
		_fading_out = false
		_fade_in_elapsed_sec = REPLAY_FADE_IN_SEC
		_replay_fade_alpha = 1.0
		visible = not _traces.is_empty()
		set_process((not _reduced_motion) and (not _traces.is_empty()))
		queue_redraw()


func is_reduced_motion() -> bool:
	return _reduced_motion


func set_tap_replace_drag(enabled: bool) -> void:
	_tap_replace_drag = enabled


func is_tap_replace_drag() -> bool:
	return _tap_replace_drag


func set_font_scale(scale: float) -> void:
	if is_nan(scale) or is_inf(scale):
		_font_scale = 1.0
		return
	_font_scale = clampf(scale, 1.0, 1.35)


func get_font_scale() -> float:
	return _font_scale


## Irreversible family boundary lock: purges any family-linked trace and rejects future ones.
func set_family_boundary_locked(locked: bool) -> void:
	if _family_boundary_locked:
		return
	if not locked:
		return
	_family_boundary_locked = true
	if _recording and _active_family_linked:
		cancel_recording()
	var filtered: Array[Dictionary] = []
	for entry: Dictionary in _traces:
		if not bool(entry.get("family_linked", false)):
			filtered.append(entry)
	var changed: bool = filtered.size() != _traces.size()
	_traces = filtered
	_filter_epilogue_lines_for_family_boundary()
	if changed and _replaying:
		if _traces.is_empty():
			stop_morning_replay(true)
		else:
			queue_redraw()
	family_boundary_locked_changed.emit(true)


func is_family_boundary_locked() -> bool:
	return _family_boundary_locked


func set_replay_window_norm(rect_norm: Rect2) -> void:
	var x: float = clampf(rect_norm.position.x, 0.0, 0.90)
	var y: float = clampf(rect_norm.position.y, 0.0, 0.72)
	var w: float = clampf(rect_norm.size.x, 0.10, 1.0 - x)
	var h: float = clampf(rect_norm.size.y, 0.10, 0.78 - y)
	_replay_window_norm = Rect2(x, y, w, h)
	if _replaying:
		queue_redraw()


## Begins capturing a normalized (0..1) gesture stroke during Prologue / Act I tactile moments.
func begin_recording(
	source_kind: StringName = SOURCE_WARM_SURFACE,
	prop_id: StringName = &"",
	scene_id: StringName = &"",
	act_tag: StringName = &"prologue",
	family_linked: bool = false
) -> void:
	ensure_layout()
	if _family_boundary_locked and family_linked:
		_recording = false
		_active_points.clear()
		return
	_recording = true
	_active_points = PackedVector2Array()
	_active_source_kind = _normalize_source_kind(source_kind)
	_active_prop_id = prop_id
	_active_scene_id = scene_id
	_active_act_tag = act_tag if act_tag != &"" else &"prologue"
	_active_family_linked = family_linked
	recording_started.emit(_active_source_kind, _active_prop_id)


## Appends a normalized (0..1, 0..1) gesture sample to the active recording.
func record_point_norm(norm_pos: Vector2) -> bool:
	if not _recording:
		return false
	if is_nan(norm_pos.x) or is_nan(norm_pos.y) or is_inf(norm_pos.x) or is_inf(norm_pos.y):
		return false
	var clamped: Vector2 = Vector2(clampf(norm_pos.x, 0.0, 1.0), clampf(norm_pos.y, 0.0, 1.0))
	if _active_points.size() >= MAX_POINTS_PER_TRACE:
		return false
	if not _active_points.is_empty():
		var prev: Vector2 = _active_points[_active_points.size() - 1]
		if prev.distance_to(clamped) < MIN_POINT_SPACING_NORM:
			return false
	_active_points.append(clamped)
	return true


## Converts a local pointer coordinate inside `surface_rect` to normalized (0..1) and records it.
func record_point_in_rect(local_pos: Vector2, surface_rect: Rect2) -> bool:
	if not _recording:
		return false
	if surface_rect.size.x <= 1.0 or surface_rect.size.y <= 1.0:
		return false
	var norm_pos: Vector2 = Vector2(
		(local_pos.x - surface_rect.position.x) / surface_rect.size.x,
		(local_pos.y - surface_rect.position.y) / surface_rect.size.y
	)
	return record_point_norm(norm_pos)


## Completes the active recording, smoothing & storing up to MAX_STORED_TRACES (4).
func finish_recording(commit: bool = true) -> bool:
	if not _recording:
		return false
	_recording = false
	var raw_pts: PackedVector2Array = _active_points
	var src_kind: StringName = _active_source_kind
	var prop_id: StringName = _active_prop_id
	var scene_id: StringName = _active_scene_id
	var act_tag: StringName = _active_act_tag
	var fam_linked: bool = _active_family_linked
	_active_points = PackedVector2Array()

	if not commit:
		return false
	if _family_boundary_locked and fam_linked:
		return false
	if raw_pts.size() == 1 and _tap_replace_drag:
		raw_pts = _build_tap_arc_points(raw_pts[0], src_kind)
	if raw_pts.size() < MIN_RECORD_POINTS:
		return false

	return _store_processed_trace(raw_pts, src_kind, prop_id, scene_id, act_tag, fam_linked)


func cancel_recording() -> void:
	_recording = false
	_active_points = PackedVector2Array()


func is_recording() -> bool:
	return _recording


## One-shot helper for recording an already-collected normalized (0..1) trace.
func record_trace_points(
	points_norm: PackedVector2Array,
	source_kind: StringName = SOURCE_WARM_SURFACE,
	prop_id: StringName = &"",
	scene_id: StringName = &"",
	act_tag: StringName = &"prologue",
	family_linked: bool = false
) -> bool:
	ensure_layout()
	if _family_boundary_locked and family_linked:
		return false
	if points_norm.size() == 1 and _tap_replace_drag:
		var arc: PackedVector2Array = _build_tap_arc_points(points_norm[0], _normalize_source_kind(source_kind))
		return _store_processed_trace(arc, _normalize_source_kind(source_kind), prop_id, scene_id, act_tag, family_linked)
	if points_norm.size() < MIN_RECORD_POINTS:
		return false
	return _store_processed_trace(points_norm, _normalize_source_kind(source_kind), prop_id, scene_id, act_tag, family_linked)


## Accessibility parity (`tap_replace_drag = true` or tap-triggered warm gestures):
## records a natural curved sunlit swipe centered near `center_norm`.
func record_tap_gesture(
	center_norm: Vector2 = Vector2(0.50, 0.48),
	source_kind: StringName = SOURCE_WARM_SURFACE,
	prop_id: StringName = &"",
	scene_id: StringName = &"",
	act_tag: StringName = &"prologue",
	family_linked: bool = false
) -> bool:
	ensure_layout()
	if _family_boundary_locked and family_linked:
		return false
	var safe_center: Vector2 = Vector2(
		clampf(center_norm.x, 0.16, 0.84),
		clampf(center_norm.y, 0.16, 0.84)
	)
	var norm_kind: StringName = _normalize_source_kind(source_kind)
	var arc: PackedVector2Array = _build_tap_arc_points(safe_center, norm_kind)
	return _store_processed_trace(arc, norm_kind, prop_id, scene_id, act_tag, family_linked)


## Optional poetic fallback traces when entering Act IV morning with zero recorded gestures.
func seed_fallback_morning_traces() -> int:
	ensure_layout()
	if not _traces.is_empty():
		return _traces.size()
	var glass_arc: PackedVector2Array = PackedVector2Array([
		Vector2(0.18, 0.56),
		Vector2(0.32, 0.40),
		Vector2(0.50, 0.34),
		Vector2(0.68, 0.42),
		Vector2(0.80, 0.50),
	])
	var peel_arc: PackedVector2Array = PackedVector2Array([
		Vector2(0.28, 0.64),
		Vector2(0.42, 0.52),
		Vector2(0.56, 0.56),
		Vector2(0.70, 0.44),
	])
	_store_processed_trace(glass_arc, SOURCE_GLASS_WIPE, &"prop_fog_glass", &"scene_01_rain_commute_store", &"prologue", false)
	_store_processed_trace(peel_arc, SOURCE_TANGERINE_PEEL, &"prop_tangerine", &"scene_02_apt_night_desk", &"act1", false)
	return _traces.size()


## Starts Act IV Monday morning golden dust-ribbon replay across the open window.
func start_morning_replay(loop: bool = true, include_fallback_if_empty: bool = false) -> bool:
	ensure_layout()
	loop_replay = loop
	if _traces.is_empty() and include_fallback_if_empty:
		seed_fallback_morning_traces()
	if _traces.is_empty():
		_replaying = false
		_fading_out = false
		visible = false
		set_process(false)
		return false

	_replaying = true
	_fading_out = false
	_replay_elapsed_sec = 0.0
	_replay_cycle_index = 0
	_fade_out_elapsed_sec = 0.0
	_fade_out_start_alpha = 0.0
	_emitted_reflection_indices.clear()
	visible = true

	if _reduced_motion or not is_inside_tree():
		_fade_in_elapsed_sec = REPLAY_FADE_IN_SEC
		_replay_fade_alpha = 1.0
		set_process(not _reduced_motion)
	else:
		_fade_in_elapsed_sec = 0.0
		_replay_fade_alpha = 0.0
		set_process(true)

	queue_redraw()
	replay_started.emit(_traces.size(), _reduced_motion)
	return true


func stop_morning_replay(immediate: bool = false) -> void:
	if not _replaying and not visible:
		return
	if immediate or _reduced_motion or not is_inside_tree() or _replay_fade_alpha <= 0.005:
		_finish_stop_replay()
		return
	_fading_out = true
	_fade_out_elapsed_sec = 0.0
	_fade_out_start_alpha = _replay_fade_alpha
	set_process(true)


## Deterministic replay advancement (used by `_process` and headless tests).
func step_replay(delta_sec: float) -> void:
	if not _replaying or delta_sec <= 0.0:
		return
	if _reduced_motion:
		return

	if _fading_out:
		_fade_out_elapsed_sec += delta_sec
		var out_t: float = clampf(_fade_out_elapsed_sec / REPLAY_FADE_OUT_SEC, 0.0, 1.0)
		_replay_fade_alpha = clampf(_fade_out_start_alpha * cos(out_t * PI * 0.5), 0.0, 1.0)
		if out_t >= 1.0 or _replay_fade_alpha <= 0.002:
			_finish_stop_replay()
			return
	elif _replay_fade_alpha < 1.0:
		_fade_in_elapsed_sec += delta_sec
		var in_t: float = clampf(_fade_in_elapsed_sec / REPLAY_FADE_IN_SEC, 0.0, 1.0)
		_replay_fade_alpha = clampf(sin(in_t * PI * 0.5), 0.0, 1.0)

	var cycle_dur: float = _compute_cycle_duration_sec()
	if cycle_dur <= 0.001:
		return
	_replay_elapsed_sec += delta_sec
	if _replay_elapsed_sec >= cycle_dur:
		if loop_replay:
			var completed_cycles: int = int(floorf(_replay_elapsed_sec / cycle_dur))
			_replay_elapsed_sec = fmod(_replay_elapsed_sec, cycle_dur)
			_replay_cycle_index += completed_cycles
			_emitted_reflection_indices.clear()
			replay_cycle_completed.emit(_replay_cycle_index)
		else:
			_replay_elapsed_sec = cycle_dur
			_replay_cycle_index += 1
			replay_cycle_completed.emit(_replay_cycle_index)
			_finish_stop_replay()
			return
	_check_and_emit_epilogue_reflections()
	queue_redraw()


## Scrubs replay directly to a specific timestamp (for deterministic QA & GPU gallery capture).
func set_replay_progress_for_test(elapsed_sec: float) -> void:
	ensure_layout()
	if _traces.is_empty():
		return
	if not _replaying:
		_replaying = true
		visible = true
	_fading_out = false
	_fade_in_elapsed_sec = REPLAY_FADE_IN_SEC
	_replay_fade_alpha = 1.0
	var cycle_dur: float = maxf(0.1, _compute_cycle_duration_sec())
	var clamped: float = maxf(0.0, elapsed_sec)
	_replay_elapsed_sec = fmod(clamped, cycle_dur) if loop_replay else minf(clamped, cycle_dur)
	queue_redraw()


func is_replaying() -> bool:
	return _replaying


func get_trace_count() -> int:
	return _traces.size()


func get_max_traces() -> int:
	return MAX_STORED_TRACES


func get_trace(index: int) -> Dictionary:
	if index < 0 or index >= _traces.size():
		return {}
	return _copy_public_trace(_traces[index])


func get_all_traces() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in _traces:
		out.append(_copy_public_trace(entry))
	return out


func clear_traces() -> void:
	_traces.clear()
	_active_points = PackedVector2Array()
	_recording = false
	if _replaying:
		stop_morning_replay(true)


## Exports stored traces as JSON-safe dictionaries for WarmthLedgerState persistence.
func export_traces() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in _traces:
		if _family_boundary_locked and bool(entry.get("family_linked", false)):
			continue
		var pts_packed: PackedVector2Array = entry.get("points", PackedVector2Array()) as PackedVector2Array
		var pts_json: Array[Array] = []
		for p: Vector2 in pts_packed:
			pts_json.append([snappedf(p.x, 0.0001), snappedf(p.y, 0.0001)])
		out.append({
			"trace_id": String(entry.get("trace_id", "")),
			"source_kind": String(entry.get("source_kind", String(SOURCE_WARM_SURFACE))),
			"prop_id": String(entry.get("prop_id", "")),
			"scene_id": String(entry.get("scene_id", "")),
			"act_tag": String(entry.get("act_tag", "prologue")),
			"family_linked": bool(entry.get("family_linked", false)),
			"mote_seed": int(entry.get("mote_seed", 104729)),
			"points": pts_json,
		})
	return out


## Imports JSON-safe serialized traces, enforcing (0..1) clamping, cap <= 4, and family lock.
func import_traces(serialized: Array) -> int:
	ensure_layout()
	_traces.clear()
	for raw_item: Variant in serialized:
		if not (raw_item is Dictionary):
			continue
		var item: Dictionary = raw_item as Dictionary
		var fam_linked: bool = bool(item.get("family_linked", false))
		if _family_boundary_locked and fam_linked:
			continue
		var raw_pts_var: Variant = item.get("points", [])
		if not (raw_pts_var is Array):
			continue
		var collected: PackedVector2Array = PackedVector2Array()
		for pt_var: Variant in (raw_pts_var as Array):
			var parsed_pt: Vector2 = _parse_serialized_point(pt_var)
			if not is_nan(parsed_pt.x) and not is_nan(parsed_pt.y):
				collected.append(Vector2(clampf(parsed_pt.x, 0.0, 1.0), clampf(parsed_pt.y, 0.0, 1.0)))
				if collected.size() >= MAX_POINTS_PER_TRACE:
					break
		if collected.size() < MIN_RECORD_POINTS:
			continue
		var src_kind: StringName = _normalize_source_kind(StringName(String(item.get("source_kind", "warm_surface"))))
		var prop_id: StringName = StringName(String(item.get("prop_id", "")))
		var scene_id: StringName = StringName(String(item.get("scene_id", "")))
		var act_tag: StringName = StringName(String(item.get("act_tag", "prologue")))
		var custom_seed: int = int(item.get("mote_seed", 0))
		var custom_id: String = String(item.get("trace_id", ""))
		_store_processed_trace(collected, src_kind, prop_id, scene_id, act_tag, fam_linked, custom_seed, custom_id, false)
	if _replaying:
		if _traces.is_empty():
			stop_morning_replay(true)
		else:
			queue_redraw()
	return _traces.size()


## Loads epilogue golden-ribbon reflection lines from res://data/v10/epilogue/ending_*.json.
## Supports exact ending_id, short prefix/route_id (e.g. "chen", "ending_01", "boundary", "silence"),
## or a direct res:// JSON path. Respects irreversible `family_boundary_locked` sanitization.
func load_epilogue_ribbon_lines(ending_id: String, base_dir: String = EPILOGUE_DATA_DIR) -> Array[Dictionary]:
	ensure_layout()
	_epilogue_ribbon_lines.clear()
	_emitted_reflection_indices.clear()
	var query: String = ending_id.strip_edges()
	_epilogue_ending_id = ""
	if query.is_empty():
		epilogue_ribbon_lines_loaded.emit("", 0)
		return []

	var resolved_path: String = _resolve_epilogue_json_path(query, base_dir)
	if resolved_path.is_empty() or not FileAccess.file_exists(resolved_path):
		epilogue_ribbon_lines_loaded.emit(query, 0)
		return []

	var raw_text: String = FileAccess.get_file_as_string(resolved_path)
	if raw_text.is_empty():
		epilogue_ribbon_lines_loaded.emit(query, 0)
		return []

	var parser: JSON = JSON.new()
	if parser.parse(raw_text) != OK or not (parser.data is Dictionary):
		epilogue_ribbon_lines_loaded.emit(query, 0)
		return []

	var doc: Dictionary = parser.data as Dictionary
	var canonical_ending: String = String(doc.get("ending_id", resolved_path.get_file().get_basename()))
	var route_id: String = String(doc.get("route_id", ""))
	var doc_boundary_safe: bool = bool(doc.get("family_boundary_safe", true))
	if _family_boundary_locked and not doc_boundary_safe:
		epilogue_ribbon_lines_loaded.emit(canonical_ending, 0)
		return []

	var raw_list: Array = []
	for array_key: String in EPILOGUE_RIBBON_ARRAY_KEYS:
		if doc.has(array_key):
			var candidate: Variant = doc.get(array_key)
			if candidate is Array and not (candidate as Array).is_empty():
				raw_list = candidate as Array
				break

	var idx: int = 0
	for item_var: Variant in raw_list:
		var normalized: Dictionary = _normalize_epilogue_ribbon_item(item_var, canonical_ending, route_id, idx)
		if normalized.is_empty():
			continue
		_epilogue_ribbon_lines.append(normalized)
		idx += 1

	_epilogue_ending_id = canonical_ending
	epilogue_ribbon_lines_loaded.emit(_epilogue_ending_id, _epilogue_ribbon_lines.size())
	return get_epilogue_ribbon_lines()


func get_epilogue_ribbon_lines() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in _epilogue_ribbon_lines:
		out.append(entry.duplicate(true))
	return out


func get_epilogue_ribbon_texts() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for entry: Dictionary in _epilogue_ribbon_lines:
		var line_str: String = String(entry.get("line", ""))
		if not line_str.is_empty():
			out.append(line_str)
	return out


func get_epilogue_ending_id() -> String:
	return _epilogue_ending_id


func get_epilogue_line_for_trace(trace_index: int) -> Dictionary:
	if _epilogue_ribbon_lines.is_empty() or trace_index < 0:
		return {}
	var mapped_idx: int = trace_index % _epilogue_ribbon_lines.size()
	return _epilogue_ribbon_lines[mapped_idx].duplicate(true)


func clear_epilogue_ribbon_lines() -> void:
	_epilogue_ending_id = ""
	_epilogue_ribbon_lines.clear()
	_emitted_reflection_indices.clear()


## Purely atmospheric translucent light ribbons: zero HUD occlusion and zero click blocking.
func measure_hud_occlusion_ratio() -> float:
	return 0.0


## Diagnostic snapshot for QA layout audits & headless verification.
func get_replay_snapshot() -> Dictionary:
	var active_visible: int = 0
	var visible_motes: int = 0
	if _replaying and visible and _replay_fade_alpha > 0.005:
		for i: int in range(_traces.size()):
			var state: Dictionary = _evaluate_trace_visual_state(i)
			if float(state["alpha"]) > 0.01 and float(state["unfurl"]) > 0.01:
				active_visible += 1
				var motes_arr: Array = _traces[i].get("motes", []) as Array
				visible_motes += motes_arr.size()
	return {
		"trace_count": _traces.size(),
		"max_traces": MAX_STORED_TRACES,
		"is_recording": _recording,
		"is_replaying": _replaying,
		"reduced_motion": _reduced_motion,
		"tap_replace_drag": _tap_replace_drag,
		"font_scale": _font_scale,
		"family_boundary_locked": _family_boundary_locked,
		"static_mode_active": _replaying and _reduced_motion,
		"processing_active": is_processing(),
		"mouse_filter_ignore": mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"hud_occlusion_ratio": measure_hud_occlusion_ratio(),
		"replay_elapsed_sec": _replay_elapsed_sec,
		"replay_fade_alpha": _replay_fade_alpha,
		"active_visible_ribbons": active_visible,
		"visible_dust_motes": visible_motes,
		"replay_window_norm": _replay_window_norm,
		"epilogue_ending_id": _epilogue_ending_id,
		"epilogue_ribbon_line_count": _epilogue_ribbon_lines.size(),
	}


func prepare_shutdown() -> void:
	unbind_app_settings()
	_recording = false
	_replaying = false
	_fading_out = false
	_replay_fade_alpha = 0.0
	_fade_in_elapsed_sec = 0.0
	_fade_out_elapsed_sec = 0.0
	_fade_out_start_alpha = 0.0
	_replay_elapsed_sec = 0.0
	_active_points = PackedVector2Array()
	_traces.clear()
	_epilogue_ending_id = ""
	_epilogue_ribbon_lines.clear()
	_emitted_reflection_indices.clear()
	set_process(false)
	visible = false


func _draw() -> void:
	if not _replaying or _traces.is_empty():
		return
	var master_alpha: float = _replay_fade_alpha * _master_intensity
	if master_alpha <= 0.005:
		return

	var canvas_size: Vector2 = size
	if canvas_size.x <= 1.0 or canvas_size.y <= 1.0:
		var vp: Viewport = get_viewport()
		if vp != null:
			canvas_size = vp.get_visible_rect().size
		else:
			canvas_size = Vector2(1280.0, 720.0)

	var win_rect: Rect2 = Rect2(
		Vector2(_replay_window_norm.position.x * canvas_size.x, _replay_window_norm.position.y * canvas_size.y),
		Vector2(_replay_window_norm.size.x * canvas_size.x, _replay_window_norm.size.y * canvas_size.y)
	)

	for i: int in range(_traces.size()):
		var state: Dictionary = _evaluate_trace_visual_state(i)
		var trace_alpha: float = float(state["alpha"]) * master_alpha
		var unfurl: float = float(state["unfurl"])
		if trace_alpha <= 0.008 or unfurl <= 0.005:
			continue
		_draw_single_ribbon(_traces[i], i, win_rect, unfurl, trace_alpha, float(state["drift_phase"]))


func _draw_single_ribbon(
	entry: Dictionary,
	trace_index: int,
	win_rect: Rect2,
	unfurl: float,
	trace_alpha: float,
	drift_phase: float
) -> void:
	var pts: PackedVector2Array = entry.get("points", PackedVector2Array()) as PackedVector2Array
	var cum_u: PackedFloat32Array = entry.get("cum_u", PackedFloat32Array()) as PackedFloat32Array
	if pts.size() < 2 or cum_u.size() != pts.size():
		return

	var sub_pts: PackedVector2Array = PackedVector2Array()
	var sub_u: PackedFloat32Array = PackedFloat32Array()
	var count: int = pts.size()

	for idx: int in range(count):
		var u_val: float = cum_u[idx]
		if u_val <= unfurl:
			sub_pts.append(_map_norm_to_window(pts[idx], win_rect, u_val, trace_index, drift_phase))
			sub_u.append(u_val)
		else:
			if idx > 0:
				var prev_u: float = cum_u[idx - 1]
				var seg_len: float = maxf(0.0001, u_val - prev_u)
				var frac: float = clampf((unfurl - prev_u) / seg_len, 0.0, 1.0)
				var tip_norm: Vector2 = pts[idx - 1].lerp(pts[idx], frac)
				sub_pts.append(_map_norm_to_window(tip_norm, win_rect, unfurl, trace_index, drift_phase))
				sub_u.append(unfurl)
			break

	if sub_pts.size() < 2:
		return

	var src_kind: StringName = StringName(String(entry.get("source_kind", "warm_surface")))
	var palette: Dictionary = _palette_for_source(src_kind)
	var c_halo: Color = palette["halo"] as Color
	var c_body: Color = palette["body"] as Color
	var c_core: Color = palette["core"] as Color

	var inv_unfurl: float = 1.0 / maxf(unfurl, 0.001)
	var halo_colors: PackedColorArray = PackedColorArray()
	var body_colors: PackedColorArray = PackedColorArray()
	var core_colors: PackedColorArray = PackedColorArray()
	var sub_count: int = sub_pts.size()
	halo_colors.resize(sub_count)
	body_colors.resize(sub_count)
	core_colors.resize(sub_count)

	for k: int in range(sub_count):
		var local_t: float = clampf(sub_u[k] * inv_unfurl, 0.0, 1.0)
		var taper: float = _smooth_ribbon_taper(local_t)
		var shimmer: float = 1.0
		if not _reduced_motion:
			shimmer = 0.90 + 0.10 * sin(drift_phase * 1.4 + local_t * 5.2 + float(trace_index) * 1.1)
		var a_base: float = trace_alpha * taper * shimmer
		halo_colors[k] = Color(c_halo.r, c_halo.g, c_halo.b, clampf(a_base * 0.14, 0.0, 0.35))
		body_colors[k] = Color(c_body.r, c_body.g, c_body.b, clampf(a_base * 0.34, 0.0, 0.65))
		core_colors[k] = Color(c_core.r, c_core.g, c_core.b, clampf(a_base * 0.56, 0.0, 0.85))

	# Three layered translucent sunlit passes: soft bloom -> honey dust -> delicate gold filament.
	draw_polyline_colors(sub_pts, halo_colors, 11.0, true)
	draw_polyline_colors(sub_pts, body_colors, 4.4, true)
	draw_polyline_colors(sub_pts, core_colors, 1.8, true)

	# Delicate sunlit dust motes floating along the unfurled gesture ribbon.
	var motes_raw: Variant = entry.get("motes", [])
	if motes_raw is Array:
		for mote_var: Variant in (motes_raw as Array):
			if not (mote_var is Dictionary):
				continue
			var mote: Dictionary = mote_var as Dictionary
			var mote_u: float = float(mote.get("u", 0.5))
			if mote_u > unfurl:
				continue
			var base_norm: Vector2 = _sample_norm_at_u(pts, cum_u, mote_u)
			var screen_pt: Vector2 = _map_norm_to_window(base_norm, win_rect, mote_u, trace_index, drift_phase)
			var offset_x: float = float(mote.get("ox", 0.0))
			var offset_y: float = float(mote.get("oy", 0.0))
			var m_phase: float = float(mote.get("phase", 0.0))
			if not _reduced_motion:
				offset_x += clampf(sin(drift_phase * 0.9 + m_phase) * 3.0, -MAX_BREEZE_DRIFT_PX, MAX_BREEZE_DRIFT_PX)
				offset_y += clampf(cos(drift_phase * 0.75 + m_phase) * 2.4 - 1.2, -MAX_BREEZE_DRIFT_PX, MAX_BREEZE_DRIFT_PX)
			var radius: float = float(mote.get("radius", 2.0))
			var twinkle: float = 1.0 if _reduced_motion else (0.68 + 0.32 * sin(drift_phase * 1.8 + m_phase))
			var m_alpha: float = clampf(trace_alpha * 0.42 * twinkle, 0.0, 0.72)
			var mote_pos: Vector2 = screen_pt + Vector2(offset_x, offset_y)
			draw_circle(mote_pos, radius * 2.1, Color(c_halo.r, c_halo.g, c_halo.b, m_alpha * 0.28))
			draw_circle(mote_pos, radius, Color(c_core.r, c_core.g, c_core.b, m_alpha))

	# Gentle sunlit dust-glint at the unfurling tip during active motion.
	if not _reduced_motion and unfurl < 0.995:
		var tip_pt: Vector2 = sub_pts[sub_pts.size() - 1]
		var tip_alpha: float = clampf(trace_alpha * 0.52, 0.0, 0.78)
		draw_circle(tip_pt, 6.2, Color(c_halo.r, c_halo.g, c_halo.b, tip_alpha * 0.30))
		draw_circle(tip_pt, 2.5, Color(c_core.r, c_core.g, c_core.b, tip_alpha))


func _evaluate_trace_visual_state(trace_index: int) -> Dictionary:
	if _reduced_motion:
		# Calm static sunlit golden traces: zero drift, gentle depth attenuation for older traces.
		var depth_weight: float = lerpf(0.68, 1.0, float(trace_index + 1) / float(maxi(1, _traces.size())))
		return {
			"unfurl": 1.0,
			"alpha": REDUCED_MOTION_STATIC_ALPHA * depth_weight,
			"drift_phase": 0.0,
		}

	var cycle_dur: float = _compute_cycle_duration_sec()
	var start_time: float = float(trace_index) * TRACE_STAGGER_SEC
	var local_t: float = _replay_elapsed_sec - start_time
	if loop_replay and local_t < 0.0 and _replay_cycle_index > 0:
		local_t += cycle_dur

	if local_t < 0.0 or local_t > TRACE_LIFETIME_SEC:
		return {
			"unfurl": 0.0,
			"alpha": 0.0,
			"drift_phase": _replay_elapsed_sec,
		}

	var unfurl: float = 1.0
	var alpha: float = 1.0
	if local_t < TRACE_UNFURL_SEC:
		var u_raw: float = clampf(local_t / TRACE_UNFURL_SEC, 0.0, 1.0)
		# Ease-out cubic feels like a unhurried human hand in morning sunlight.
		unfurl = 1.0 - pow(1.0 - u_raw, 3.0)
		alpha = clampf(u_raw / 0.18, 0.0, 1.0)
	elif local_t < TRACE_UNFURL_SEC + TRACE_HOLD_SEC:
		unfurl = 1.0
		alpha = 1.0
	else:
		var fade_t: float = clampf((local_t - TRACE_UNFURL_SEC - TRACE_HOLD_SEC) / TRACE_FADE_SEC, 0.0, 1.0)
		unfurl = 1.0
		alpha = 1.0 - fade_t * fade_t * (3.0 - 2.0 * fade_t)

	return {
		"unfurl": unfurl,
		"alpha": clampf(alpha, 0.0, 1.0),
		"drift_phase": _replay_elapsed_sec,
	}


func _map_norm_to_window(
	norm_pt: Vector2,
	win_rect: Rect2,
	u_along: float,
	trace_index: int,
	drift_phase: float
) -> Vector2:
	var px: float = win_rect.position.x + norm_pt.x * win_rect.size.x
	var py: float = win_rect.position.y + norm_pt.y * win_rect.size.y
	if not _reduced_motion:
		# Subtle sunlit morning curtain breeze drift (strictly <= 4.2 px).
		var wave: float = drift_phase * 0.85 + u_along * 3.1 + float(trace_index) * 1.4
		var dx: float = clampf(sin(wave) * 3.2 + sin(wave * 0.5) * 1.0, -MAX_BREEZE_DRIFT_PX, MAX_BREEZE_DRIFT_PX)
		var dy: float = clampf(cos(wave * 0.8) * 2.2 - 1.1, -MAX_BREEZE_DRIFT_PX, MAX_BREEZE_DRIFT_PX)
		px += dx
		py += dy
	return Vector2(px, py)


func _store_processed_trace(
	raw_points: PackedVector2Array,
	source_kind: StringName,
	prop_id: StringName,
	scene_id: StringName,
	act_tag: StringName,
	family_linked: bool,
	custom_seed: int = 0,
	custom_id: String = "",
	emit_signal: bool = true
) -> bool:
	var cleaned: PackedVector2Array = _sanitize_points(raw_points)
	if cleaned.size() < MIN_RECORD_POINTS:
		return false
	var smoothed: PackedVector2Array = _chaikin_smooth(cleaned)
	var resampled: PackedVector2Array = _resample_uniform(smoothed, RESAMPLE_POINTS)
	if resampled.size() < MIN_RECORD_POINTS:
		return false
	var cum_u: PackedFloat32Array = _compute_cumulative_u(resampled)

	var trace_id: String = custom_id if not custom_id.is_empty() else ("trace_%d" % _next_trace_seq)
	var mote_seed: int = custom_seed if custom_seed != 0 else (104729 + _next_trace_seq * 7919)
	_next_trace_seq += 1

	var motes: Array[Dictionary] = _generate_dust_motes(mote_seed)
	var record: Dictionary = {
		"trace_id": trace_id,
		"source_kind": source_kind,
		"prop_id": prop_id,
		"scene_id": scene_id,
		"act_tag": act_tag,
		"family_linked": family_linked,
		"mote_seed": mote_seed,
		"points": resampled,
		"cum_u": cum_u,
		"motes": motes,
	}

	_traces.append(record)
	while _traces.size() > MAX_STORED_TRACES:
		_traces.remove_at(0)

	var stored_idx: int = _traces.size() - 1
	if emit_signal:
		trace_recorded.emit(stored_idx, _traces.size(), source_kind)
	if _replaying:
		queue_redraw()
	return true


func _sanitize_points(raw: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in raw:
		if is_nan(p.x) or is_nan(p.y) or is_inf(p.x) or is_inf(p.y):
			continue
		var clamped: Vector2 = Vector2(clampf(p.x, 0.0, 1.0), clampf(p.y, 0.0, 1.0))
		if out.is_empty() or out[out.size() - 1].distance_to(clamped) >= 0.004:
			out.append(clamped)
	if out.size() == 1 and raw.size() >= 2:
		var last_p: Vector2 = raw[raw.size() - 1]
		if not is_nan(last_p.x) and not is_nan(last_p.y) and not is_inf(last_p.x) and not is_inf(last_p.y):
			var nudged: Vector2 = Vector2(
				clampf(out[0].x + 0.03, 0.0, 1.0),
				clampf(out[0].y - 0.015, 0.0, 1.0)
			)
			out.append(nudged)
	return out


func _chaikin_smooth(pts: PackedVector2Array) -> PackedVector2Array:
	if pts.size() <= 2:
		return pts
	var out: PackedVector2Array = PackedVector2Array()
	out.append(pts[0])
	for i: int in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		out.append(a.lerp(b, 0.25))
		out.append(a.lerp(b, 0.75))
	out.append(pts[pts.size() - 1])
	return out


func _resample_uniform(pts: PackedVector2Array, target_count: int) -> PackedVector2Array:
	var n: int = pts.size()
	if n <= 2:
		return pts
	var count: int = clampi(target_count, 4, MAX_POINTS_PER_TRACE)
	var cum: PackedFloat32Array = PackedFloat32Array()
	cum.resize(n)
	cum[0] = 0.0
	var total_len: float = 0.0
	for i: int in range(1, n):
		total_len += pts[i - 1].distance_to(pts[i])
		cum[i] = total_len
	if total_len <= 0.0001:
		return PackedVector2Array([pts[0], pts[n - 1]])

	var out: PackedVector2Array = PackedVector2Array()
	out.resize(count)
	out[0] = pts[0]
	out[count - 1] = pts[n - 1]

	var seg_idx: int = 0
	for k: int in range(1, count - 1):
		var target_d: float = (float(k) / float(count - 1)) * total_len
		while seg_idx < n - 2 and cum[seg_idx + 1] < target_d:
			seg_idx += 1
		var d0: float = cum[seg_idx]
		var d1: float = cum[seg_idx + 1]
		var span: float = maxf(0.00001, d1 - d0)
		var frac: float = clampf((target_d - d0) / span, 0.0, 1.0)
		out[k] = pts[seg_idx].lerp(pts[seg_idx + 1], frac)
	return out


func _compute_cumulative_u(pts: PackedVector2Array) -> PackedFloat32Array:
	var n: int = pts.size()
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	if n == 0:
		return out
	out[0] = 0.0
	var total: float = 0.0
	for i: int in range(1, n):
		total += pts[i - 1].distance_to(pts[i])
		out[i] = total
	if total <= 0.0001:
		for i: int in range(n):
			out[i] = float(i) / float(maxi(1, n - 1))
		return out
	for i: int in range(n):
		out[i] = out[i] / total
	out[n - 1] = 1.0
	return out


func _sample_norm_at_u(pts: PackedVector2Array, cum_u: PackedFloat32Array, u_target: float) -> Vector2:
	var n: int = pts.size()
	if n == 0:
		return Vector2(0.5, 0.5)
	if n == 1 or u_target <= 0.0:
		return pts[0]
	if u_target >= 1.0:
		return pts[n - 1]
	for i: int in range(1, n):
		if cum_u[i] >= u_target:
			var u0: float = cum_u[i - 1]
			var u1: float = cum_u[i]
			var frac: float = clampf((u_target - u0) / maxf(0.00001, u1 - u0), 0.0, 1.0)
			return pts[i - 1].lerp(pts[i], frac)
	return pts[n - 1]


func _generate_dust_motes(seed_val: int) -> Array[Dictionary]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	var out: Array[Dictionary] = []
	for i: int in range(MOTES_PER_TRACE):
		var u_pos: float = clampf((float(i) + 0.5) / float(MOTES_PER_TRACE) + rng.randf_range(-0.04, 0.04), 0.06, 0.94)
		out.append({
			"u": u_pos,
			"ox": rng.randf_range(-10.0, 10.0),
			"oy": rng.randf_range(-10.0, 10.0),
			"radius": rng.randf_range(1.4, 2.7),
			"phase": rng.randf_range(0.0, TAU),
		})
	return out


func _build_tap_arc_points(center_norm: Vector2, source_kind: StringName) -> PackedVector2Array:
	var cx: float = clampf(center_norm.x, 0.18, 0.82)
	var cy: float = clampf(center_norm.y, 0.18, 0.82)
	if source_kind == SOURCE_TANGERINE_PEEL:
		return PackedVector2Array([
			Vector2(clampf(cx - 0.11, 0.05, 0.95), clampf(cy - 0.06, 0.05, 0.95)),
			Vector2(clampf(cx - 0.02, 0.05, 0.95), clampf(cy - 0.10, 0.05, 0.95)),
			Vector2(clampf(cx + 0.09, 0.05, 0.95), clampf(cy - 0.02, 0.05, 0.95)),
			Vector2(clampf(cx + 0.06, 0.05, 0.95), clampf(cy + 0.09, 0.05, 0.95)),
			Vector2(clampf(cx - 0.04, 0.05, 0.95), clampf(cy + 0.11, 0.05, 0.95)),
		])
	return PackedVector2Array([
		Vector2(clampf(cx - 0.16, 0.05, 0.95), clampf(cy + 0.06, 0.05, 0.95)),
		Vector2(clampf(cx - 0.05, 0.05, 0.95), clampf(cy - 0.05, 0.05, 0.95)),
		Vector2(clampf(cx + 0.08, 0.05, 0.95), clampf(cy - 0.03, 0.05, 0.95)),
		Vector2(clampf(cx + 0.17, 0.05, 0.95), clampf(cy + 0.04, 0.05, 0.95)),
	])


func _normalize_source_kind(raw_kind: StringName) -> StringName:
	var lower: String = String(raw_kind).strip_edges().to_lower()
	match lower:
		"glass_wipe", "wipe", "fog_glass", "condensation", "window":
			return SOURCE_GLASS_WIPE
		"tangerine_peel", "peel", "tangerine", "orange":
			return SOURCE_TANGERINE_PEEL
		"ambient_breeze", "breeze", "morning":
			return SOURCE_AMBIENT_BREEZE
		_:
			return SOURCE_WARM_SURFACE


func _palette_for_source(source_kind: StringName) -> Dictionary:
	match source_kind:
		SOURCE_GLASS_WIPE:
			return {
				"halo": COLOR_GOLD_HALO_GLASS,
				"body": COLOR_GOLD_BODY_GLASS,
				"core": COLOR_GOLD_CORE_GLASS,
			}
		SOURCE_TANGERINE_PEEL:
			return {
				"halo": COLOR_GOLD_HALO_TANGERINE,
				"body": COLOR_GOLD_BODY_TANGERINE,
				"core": COLOR_GOLD_CORE_TANGERINE,
			}
		_:
			return {
				"halo": COLOR_GOLD_HALO_WARM,
				"body": COLOR_GOLD_BODY_WARM,
				"core": COLOR_GOLD_CORE_WARM,
			}


func _smooth_ribbon_taper(u: float) -> float:
	var edge_in: float = clampf(u / 0.14, 0.0, 1.0)
	var edge_out: float = clampf((1.0 - u) / 0.16, 0.0, 1.0)
	var s_in: float = edge_in * edge_in * (3.0 - 2.0 * edge_in)
	var s_out: float = edge_out * edge_out * (3.0 - 2.0 * edge_out)
	return clampf(s_in * s_out, 0.0, 1.0)


func _compute_cycle_duration_sec() -> float:
	if _traces.is_empty():
		return 0.0
	return maxf(TRACE_LIFETIME_SEC, float(_traces.size() - 1) * TRACE_STAGGER_SEC + TRACE_LIFETIME_SEC)


func _copy_public_trace(entry: Dictionary) -> Dictionary:
	var pts: PackedVector2Array = entry.get("points", PackedVector2Array()) as PackedVector2Array
	return {
		"trace_id": String(entry.get("trace_id", "")),
		"source_kind": StringName(String(entry.get("source_kind", "warm_surface"))),
		"prop_id": StringName(String(entry.get("prop_id", ""))),
		"scene_id": StringName(String(entry.get("scene_id", ""))),
		"act_tag": StringName(String(entry.get("act_tag", "prologue"))),
		"family_linked": bool(entry.get("family_linked", false)),
		"mote_seed": int(entry.get("mote_seed", 0)),
		"points": pts.duplicate(),
	}


func _parse_serialized_point(pt_var: Variant) -> Vector2:
	if pt_var is Vector2:
		return pt_var as Vector2
	if pt_var is Array:
		var arr: Array = pt_var as Array
		if arr.size() >= 2:
			return Vector2(float(arr[0]), float(arr[1]))
	if pt_var is Dictionary:
		var d: Dictionary = pt_var as Dictionary
		if d.has("x") and d.has("y"):
			return Vector2(float(d["x"]), float(d["y"]))
	return Vector2(NAN, NAN)


func _finish_stop_replay() -> void:
	var was_replaying: bool = _replaying
	_replaying = false
	_fading_out = false
	_replay_fade_alpha = 0.0
	_fade_in_elapsed_sec = 0.0
	_fade_out_elapsed_sec = 0.0
	_fade_out_start_alpha = 0.0
	visible = false
	set_process(false)
	queue_redraw()
	if was_replaying:
		replay_stopped.emit()


func _resolve_epilogue_json_path(query: String, base_dir: String) -> String:
	if query.begins_with("res://") or query.begins_with("user://"):
		return query if FileAccess.file_exists(query) else ""

	var direct_name: String = query if query.ends_with(".json") else (query + ".json")
	var direct_path: String = base_dir.path_join(direct_name)
	if FileAccess.file_exists(direct_path):
		return direct_path

	var lower_q: String = query.to_lower()
	if lower_q.ends_with(".json"):
		lower_q = lower_q.substr(0, lower_q.length() - 5)

	var dir: DirAccess = DirAccess.open(base_dir)
	if dir == null:
		return ""

	var files: Array[String] = []
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and fname.begins_with("ending_") and fname.ends_with(".json"):
			files.append(fname)
		fname = dir.get_next()
	dir.list_dir_end()
	files.sort()

	# Pass 1: filename prefix or token match (e.g. "ending_01", "chen", "boundary", "silence").
	for f: String in files:
		var stem: String = f.get_basename().to_lower()
		if stem == lower_q or stem.begins_with(lower_q + "_") or stem.contains("_" + lower_q + "_") or stem.ends_with("_" + lower_q):
			return base_dir.path_join(f)

	# Pass 2: match JSON ending_id or route_id metadata.
	for f: String in files:
		var full_path: String = base_dir.path_join(f)
		var txt: String = FileAccess.get_file_as_string(full_path)
		if txt.is_empty():
			continue
		var p: JSON = JSON.new()
		if p.parse(txt) != OK or not (p.data is Dictionary):
			continue
		var d: Dictionary = p.data as Dictionary
		var doc_ending: String = String(d.get("ending_id", "")).to_lower()
		var doc_route: String = String(d.get("route_id", "")).to_lower()
		if doc_ending == lower_q or doc_route == lower_q:
			return full_path

	return ""


func _normalize_epilogue_ribbon_item(
	item_var: Variant,
	ending_id: String,
	route_id: String,
	index: int
) -> Dictionary:
	if item_var is String:
		var plain_text: String = (item_var as String).strip_edges()
		if plain_text.is_empty():
			return {}
		return {
			"ribbon_id": "%s_line_%02d" % [ending_id, index + 1],
			"ending_id": ending_id,
			"route_id": route_id,
			"line": plain_text,
			"thought_text": "",
			"gesture": "",
			"trigger_flag": "",
			"family_boundary_safe": true,
		}

	if not (item_var is Dictionary):
		return {}

	var item: Dictionary = item_var as Dictionary
	var is_safe: bool = bool(item.get("family_boundary_safe", true))
	var line_text: String = _pick_first_non_empty_string(item, ["subtitle", "line_text", "line", "text"])
	var thought_text: String = String(item.get("thought_text", "")).strip_edges()

	if _family_boundary_locked and not is_safe:
		var alt_line: String = _pick_first_non_empty_string(item, ["boundary_alt_subtitle", "boundary_alt_line", "boundary_alt_text"])
		if alt_line.is_empty():
			return {}
		line_text = alt_line
		var alt_thought: String = String(item.get("boundary_alt_thought_text", "")).strip_edges()
		if not alt_thought.is_empty():
			thought_text = alt_thought
		is_safe = true

	if line_text.is_empty():
		return {}

	var rid: String = _pick_first_non_empty_string(item, ["ribbon_id", "reflection_id", "id"])
	if rid.is_empty():
		rid = "%s_line_%02d" % [ending_id, index + 1]
	var gesture_tag: String = _pick_first_non_empty_string(item, ["gesture", "gesture_verb", "gesture_tag", "trigger_gesture"])
	var trig_flag: String = String(item.get("trigger_flag", "")).strip_edges()

	return {
		"ribbon_id": rid,
		"ending_id": ending_id,
		"route_id": route_id,
		"line": line_text,
		"thought_text": thought_text,
		"gesture": gesture_tag,
		"trigger_flag": trig_flag,
		"family_boundary_safe": is_safe,
	}


func _pick_first_non_empty_string(dict: Dictionary, keys: PackedStringArray) -> String:
	for k: String in keys:
		if dict.has(k):
			var s: String = String(dict.get(k, "")).strip_edges()
			if not s.is_empty():
				return s
	return ""


func _filter_epilogue_lines_for_family_boundary() -> void:
	if not _family_boundary_locked or _epilogue_ribbon_lines.is_empty():
		return
	var kept: Array[Dictionary] = []
	for entry: Dictionary in _epilogue_ribbon_lines:
		if bool(entry.get("family_boundary_safe", true)):
			kept.append(entry)
	_epilogue_ribbon_lines = kept


func _check_and_emit_epilogue_reflections() -> void:
	if _epilogue_ribbon_lines.is_empty() or _traces.is_empty():
		return
	for i: int in range(_traces.size()):
		if _emitted_reflection_indices.has(i):
			continue
		var state: Dictionary = _evaluate_trace_visual_state(i)
		if float(state["unfurl"]) >= 0.25 and float(state["alpha"]) > 0.10:
			_emitted_reflection_indices[i] = true
			var reflection: Dictionary = get_epilogue_line_for_trace(i)
			if not reflection.is_empty():
				ribbon_reflection_triggered.emit(i, reflection)


func _on_app_settings_updated(snapshot: Dictionary) -> void:
	apply_settings(snapshot)


func _on_viewport_resized() -> void:
	if _replaying:
		queue_redraw()
