class_name CursorController
extends Node3D
## 无名红光标 Lv.1–5 规范控制器 + 幕 2 核弹反转「第二支笔」暖金编排控制器（R-04）。
## 纯局部时间线推进，不使用 Engine.time_scale；外部 Autoload 均通过安全节点查找访问。

signal stage_changed(stage: int, spec: Dictionary)
signal second_pen_started(target_indices: Array)
signal second_pen_stroke_completed(target_indices: Array, trail: Array)

const MIN_STAGE: int = 1
const MAX_STAGE: int = 5
const BASE_CURSOR_HEIGHT: float = 0.16
const BASE_CURSOR_SIZE: Vector3 = Vector3(0.048, 0.16, 0.036)

const RED_CURSOR_COLOR: Color = Color(0.863, 0.259, 0.200, 1.0)
const SECOND_PEN_COLOR: Color = Color(0.902, 0.722, 0.416, 1.0)
const SECOND_PEN_HEX: String = "#E6B86A"
const SECOND_PEN_DURATION_SEC: float = 0.80

const MODEL_SLOTS_PATH: String = "res://scripts/model_slots.gd"
const ARENA_SPAN_X: float = 1.60
const ARENA_SPAN_Z: float = 0.72
const PEN_HOVER_Y: float = 0.022

const STAGE_SPECS: Dictionary = {
	1: {
		"stage": 1,
		"name": "Lv.1 初来",
		"h": 0.145,
		"w": 1.00,
		"pitch": 1.18,
		"vol_db": -7.0,
		"lpf_hz": 4200,
		"halos": 0,
		"unlocked_verb": "VERB_STRIKE",
	},
	2: {
		"stage": 2,
		"name": "Lv.2 挪步",
		"h": 0.172,
		"w": 1.18,
		"pitch": 1.06,
		"vol_db": -5.2,
		"lpf_hz": 6500,
		"halos": 1,
		"unlocked_verb": "VERB_REORDER",
	},
	3: {
		"stage": 3,
		"name": "Lv.3 撑缝",
		"h": 0.200,
		"w": 1.36,
		"pitch": 0.94,
		"vol_db": -3.5,
		"lpf_hz": 9500,
		"halos": 1,
		"unlocked_verb": "VERB_WEDGE",
	},
	4: {
		"stage": 4,
		"name": "Lv.4 围捕",
		"h": 0.228,
		"w": 1.54,
		"pitch": 0.84,
		"vol_db": -1.8,
		"lpf_hz": 14000,
		"halos": 2,
		"unlocked_verb": "VERB_MARQUEE + VERB_CORRAL",
	},
	5: {
		"stage": 5,
		"name": "Lv.5 成我",
		"h": 0.256,
		"w": 1.72,
		"pitch": 0.76,
		"vol_db": 0.0,
		"lpf_hz": 20000,
		"halos": 2,
		"unlocked_verb": "VERB_IMPRINT",
	},
}

const DEFAULT_FALLBACK_TRAIL: Array[Vector2] = [
	Vector2(0.0, 0.50),
	Vector2(0.34, 0.485),
	Vector2(0.68, 0.51),
	Vector2(1.0, 0.50),
]

var auto_process_second_pen: bool = true
var second_pen_duration: float = SECOND_PEN_DURATION_SEC

var _current_stage: int = 1
var _visuals_ready: bool = false

var _red_cursor_root: Node3D = null
var _cursor_body: Node3D = null
var _halo1_nodes: Array[Node3D] = []
var _halo2_nodes: Array[Node3D] = []

var _second_pen_root: Node3D = null
var _second_pen_trail_mesh: MeshInstance3D = null
var _second_pen_material: StandardMaterial3D = null

var _day1_trail: Array[Vector2] = []
var _active_second_pen_trail: Array[Vector2] = []
var _second_pen_targets: Array[int] = []
var _second_pen_struck: Array[int] = []
var _second_pen_active: bool = false
var _second_pen_completed_once: bool = false
var _second_pen_elapsed: float = 0.0


func _init() -> void:
	_ensure_visuals()
	_apply_stage_visuals(_current_stage)


func _ready() -> void:
	_ensure_visuals()
	_apply_stage_visuals(_current_stage)


func _process(delta: float) -> void:
	if auto_process_second_pen and _second_pen_active:
		step_second_pen(delta)


func set_stage(stage: int) -> Dictionary:
	var prev_stage: int = _current_stage
	_current_stage = clampi(stage, MIN_STAGE, MAX_STAGE)
	_ensure_visuals()
	var spec: Dictionary = _apply_stage_visuals(_current_stage)
	_notify_stage_changed(_current_stage, spec, _current_stage != prev_stage)
	stage_changed.emit(_current_stage, spec.duplicate(true))
	return spec


func get_stage() -> int:
	return _current_stage


func get_stage_spec(stage: int = -1) -> Dictionary:
	var target_stage: int = _current_stage if stage < 0 else clampi(stage, MIN_STAGE, MAX_STAGE)
	var raw: Dictionary = STAGE_SPECS.get(target_stage, STAGE_SPECS[1]) as Dictionary
	return raw.duplicate(true)


func record_day1_trail(points: Array) -> void:
	_day1_trail.clear()
	if points.is_empty():
		return
	var normalized: Array[Vector2] = _normalize_trail_points(points)
	for pt: Vector2 in normalized:
		_day1_trail.append(pt)


func get_day1_trail() -> Array:
	var out: Array = []
	for pt: Vector2 in _day1_trail:
		out.append(pt)
	return out


func trigger_second_pen_choreography(target_indices: Array, custom_trail: Array = []) -> Dictionary:
	_ensure_visuals()
	_second_pen_targets.clear()
	for raw_idx: Variant in target_indices:
		var idx: int = int(raw_idx)
		if not _second_pen_targets.has(idx):
			_second_pen_targets.append(idx)

	_second_pen_struck.clear()
	_active_second_pen_trail.clear()

	var chosen_trail: Array[Vector2] = []
	if not custom_trail.is_empty():
		chosen_trail = _normalize_trail_points(custom_trail)
	elif not _day1_trail.is_empty():
		for pt: Vector2 in _day1_trail:
			chosen_trail.append(pt)

	if chosen_trail.size() < 2:
		for fallback_pt: Vector2 in DEFAULT_FALLBACK_TRAIL:
			chosen_trail.append(fallback_pt)

	for pt: Vector2 in chosen_trail:
		_active_second_pen_trail.append(pt)

	_second_pen_elapsed = 0.0
	_second_pen_active = true
	_second_pen_completed_once = false
	second_pen_duration = maxf(0.05, second_pen_duration)

	var start_pt: Vector2 = _sample_trail(_active_second_pen_trail, 0.0)
	var start_world: Vector3 = _norm_to_world(start_pt)
	if _second_pen_root != null:
		_second_pen_root.position = start_world
		_second_pen_root.visible = true
	if _second_pen_trail_mesh != null:
		_update_trail_ribbon(start_world, start_world)
		_second_pen_trail_mesh.visible = true

	var ad: Node = _get_autoload("AudioDirector")
	if ad != null and ad.has_method("play_cue"):
		ad.call("play_cue", "FOLEY_PEN_STRIKE_HOLD", start_world)

	second_pen_started.emit(_to_untyped_int_array(_second_pen_targets))
	return _build_second_pen_snapshot(0.0, [], start_pt)


func step_second_pen(delta: float) -> Dictionary:
	_ensure_visuals()
	if not _second_pen_active:
		var idle_prog: float = 1.0 if _second_pen_completed_once else 0.0
		var idle_pt: Vector2 = _sample_trail(_active_second_pen_trail, idle_prog)
		return _build_second_pen_snapshot(idle_prog, [], idle_pt)

	var dt: float = maxf(0.0, delta)
	var dur: float = maxf(0.05, second_pen_duration)
	_second_pen_elapsed = minf(dur, _second_pen_elapsed + dt)
	var progress: float = clampf(_second_pen_elapsed / dur, 0.0, 1.0)

	var start_pt: Vector2 = _sample_trail(_active_second_pen_trail, 0.0)
	var cur_pt: Vector2 = _sample_trail(_active_second_pen_trail, progress)
	var start_world: Vector3 = _norm_to_world(start_pt)
	var cur_world: Vector3 = _norm_to_world(cur_pt)

	if _second_pen_root != null:
		_second_pen_root.position = cur_world
	if _second_pen_trail_mesh != null:
		_update_trail_ribbon(start_world, cur_world)

	var newly_struck: Array[int] = []
	var count: int = _second_pen_targets.size()
	for i: int in range(count):
		var threshold: float = float(i + 1) / float(count)
		var target_idx: int = _second_pen_targets[i]
		if progress + 0.00001 >= threshold and not _second_pen_struck.has(target_idx):
			_second_pen_struck.append(target_idx)
			newly_struck.append(target_idx)

	if not newly_struck.is_empty():
		_emit_local_hitstop(0.035)

	if progress >= 1.0 - 0.00001:
		for target_idx: int in _second_pen_targets:
			if not _second_pen_struck.has(target_idx):
				_second_pen_struck.append(target_idx)
				newly_struck.append(target_idx)
		_second_pen_active = false
		_second_pen_completed_once = true
		progress = 1.0
		if _second_pen_root != null:
			_second_pen_root.visible = false
		if _second_pen_trail_mesh != null:
			_second_pen_trail_mesh.visible = false
		var ad: Node = _get_autoload("AudioDirector")
		if ad != null and ad.has_method("play_cue"):
			ad.call("play_cue", "FOLEY_PEN_STRIKE_COMMIT", cur_world)
		second_pen_stroke_completed.emit(
			_to_untyped_int_array(_second_pen_targets),
			_to_untyped_vec2_array(_active_second_pen_trail)
		)

	return _build_second_pen_snapshot(progress, newly_struck, cur_pt)


func is_second_pen_active() -> bool:
	return _second_pen_active


func get_second_pen_color() -> Color:
	return SECOND_PEN_COLOR


func get_active_halo_count() -> int:
	var spec: Dictionary = get_stage_spec(_current_stage)
	return int(spec.get("halos", 0))


func get_cursor_body_scale() -> Vector3:
	_ensure_visuals()
	if _cursor_body != null:
		return _cursor_body.scale
	return Vector3.ONE


func cancel_second_pen() -> void:
	_second_pen_active = false
	if _second_pen_root != null:
		_second_pen_root.visible = false
	if _second_pen_trail_mesh != null:
		_second_pen_trail_mesh.visible = false


# ───────── 内部几何与光环同步 ─────────
func _ensure_visuals() -> void:
	if _visuals_ready:
		return
	_visuals_ready = true

	_red_cursor_root = _build_cursor_instance("RedCursorRoot", RED_CURSOR_COLOR, false)
	add_child(_red_cursor_root)

	_cursor_body = _red_cursor_root.find_child("BodyPivot", true, false) as Node3D
	if _cursor_body == null:
		_cursor_body = _red_cursor_root

	_halo1_nodes.clear()
	_halo2_nodes.clear()
	for h1_name: String in ["Halo1", "State_Halo1"]:
		var n1: Node3D = _red_cursor_root.find_child(h1_name, true, false) as Node3D
		if n1 != null and not _halo1_nodes.has(n1):
			_halo1_nodes.append(n1)
	for h2_name: String in ["Halo2", "State_Halo2"]:
		var n2: Node3D = _red_cursor_root.find_child(h2_name, true, false) as Node3D
		if n2 != null and not _halo2_nodes.has(n2):
			_halo2_nodes.append(n2)

	_second_pen_root = _build_cursor_instance("SecondPenWarmGold", SECOND_PEN_COLOR, true)
	_second_pen_root.visible = false
	add_child(_second_pen_root)

	_second_pen_trail_mesh = MeshInstance3D.new()
	_second_pen_trail_mesh.name = "SecondPenTrailRibbon"
	var ribbon_box := BoxMesh.new()
	ribbon_box.size = Vector3(1.0, 0.006, 0.018)
	_second_pen_trail_mesh.mesh = ribbon_box
	_second_pen_trail_mesh.material_override = _make_pen_material(SECOND_PEN_COLOR, 0.24, 0.42, 0.95)
	_second_pen_trail_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_second_pen_trail_mesh.visible = false
	add_child(_second_pen_trail_mesh)


func _build_cursor_instance(node_name: String, primary_color: Color, force_tint: bool) -> Node3D:
	var holder := Node3D.new()
	holder.name = node_name

	var built_from_slots: Node3D = null
	if not force_tint and ResourceLoader.exists(MODEL_SLOTS_PATH):
		var slots_res: Variant = load(MODEL_SLOTS_PATH)
		if slots_res is GDScript and (slots_res as GDScript).has_method("make"):
			var made: Variant = (slots_res as GDScript).call("make", "cursor_red", BASE_CURSOR_SIZE)
			if made is Node3D:
				built_from_slots = made as Node3D

	if built_from_slots != null:
		holder.add_child(built_from_slots)
		return holder

	var pivot := Node3D.new()
	pivot.name = "BodyPivot"
	holder.add_child(pivot)

	var body_mat: StandardMaterial3D = _make_pen_material(primary_color, 0.26, 0.35 if force_tint else 0.14, 0.78)
	var core_mat: StandardMaterial3D = _make_pen_material(primary_color.lightened(0.28), 0.18, 0.10, 0.95)
	var ring_color: Color = SECOND_PEN_COLOR if force_tint else Color(0.949, 0.745, 0.329, 1.0)
	var ring_mat: StandardMaterial3D = _make_pen_material(ring_color, 0.26, 0.82, 0.80)
	if force_tint:
		_second_pen_material = body_mat

	var stem := MeshInstance3D.new()
	var stem_box := BoxMesh.new()
	stem_box.size = Vector3(BASE_CURSOR_SIZE.x * 0.48, BASE_CURSOR_SIZE.y - 0.026, BASE_CURSOR_SIZE.z * 0.84)
	stem.mesh = stem_box
	stem.position = Vector3(0.0, BASE_CURSOR_SIZE.y * 0.5, 0.0)
	stem.material_override = body_mat
	pivot.add_child(stem)

	var core := MeshInstance3D.new()
	var core_box := BoxMesh.new()
	core_box.size = Vector3(BASE_CURSOR_SIZE.x * 0.20, BASE_CURSOR_SIZE.y - 0.036, BASE_CURSOR_SIZE.z * 0.96)
	core.mesh = core_box
	core.position = Vector3(0.0, BASE_CURSOR_SIZE.y * 0.5, 0.002)
	core.material_override = core_mat
	pivot.add_child(core)

	for serif_y: float in [0.0085, BASE_CURSOR_SIZE.y - 0.0085]:
		var serif := MeshInstance3D.new()
		var serif_box := BoxMesh.new()
		serif_box.size = Vector3(BASE_CURSOR_SIZE.x * 1.18, 0.017, BASE_CURSOR_SIZE.z)
		serif.mesh = serif_box
		serif.position = Vector3(0.0, serif_y, 0.0)
		serif.material_override = body_mat
		pivot.add_child(serif)

	var halo1 := MeshInstance3D.new()
	halo1.name = "Halo1"
	var torus1 := TorusMesh.new()
	torus1.inner_radius = 0.030
	torus1.outer_radius = 0.037
	halo1.mesh = torus1
	halo1.position = Vector3(0.0, 0.006, 0.0)
	halo1.material_override = ring_mat
	halo1.visible = false
	pivot.add_child(halo1)

	var halo2 := MeshInstance3D.new()
	halo2.name = "Halo2"
	var torus2 := TorusMesh.new()
	torus2.inner_radius = 0.044
	torus2.outer_radius = 0.049
	halo2.mesh = torus2
	halo2.position = Vector3(0.0, BASE_CURSOR_SIZE.y * 0.45, 0.0)
	halo2.rotation_degrees = Vector3(18.0, 0.0, -16.0)
	halo2.material_override = ring_mat
	halo2.visible = false
	pivot.add_child(halo2)

	return holder


func _make_pen_material(albedo: Color, roughness: float, metallic: float, emission_energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = roughness
	mat.metallic = metallic
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = albedo
		mat.emission_energy_multiplier = emission_energy
	return mat


func _apply_stage_visuals(stage: int) -> Dictionary:
	var spec: Dictionary = get_stage_spec(stage)
	var h_val: float = float(spec.get("h", 0.145))
	var w_val: float = float(spec.get("w", 1.00))
	var halos_count: int = int(spec.get("halos", 0))

	if _cursor_body != null:
		var h_scale: float = h_val / BASE_CURSOR_HEIGHT
		_cursor_body.scale = Vector3(w_val, h_scale, w_val)

	for n1: Node3D in _halo1_nodes:
		if is_instance_valid(n1):
			n1.visible = halos_count >= 1
	for n2: Node3D in _halo2_nodes:
		if is_instance_valid(n2):
			n2.visible = halos_count >= 2

	return spec


func _notify_stage_changed(stage: int, spec: Dictionary, play_pulse: bool) -> void:
	var unlocked_verb: String = String(spec.get("unlocked_verb", ""))
	var eb: Node = _get_autoload("EventBus")
	if eb != null:
		if eb.has_method("publish_cursor_stage"):
			eb.call("publish_cursor_stage", stage, unlocked_verb)
		elif eb.has_signal("cursor_stage_changed"):
			eb.emit_signal("cursor_stage_changed", stage)

	var ad: Node = _get_autoload("AudioDirector")
	if ad != null:
		if ad.has_method("set_cursor_stage"):
			ad.call("set_cursor_stage", stage, spec.duplicate(true))
		elif "_cursor_level" in ad:
			ad.set("_cursor_level", stage)
		if play_pulse:
			var cue_pos: Vector3 = global_position if is_inside_tree() else position
			if ad.has_method("play_cue"):
				ad.call("play_cue", "FOLEY_CURSOR_PULSE_LV", cue_pos)
			elif ad.has_method("play"):
				ad.call("play", "FOLEY_CURSOR_PULSE_LV", float(spec.get("vol_db", -4.0)), 0.0, float(spec.get("pitch", 1.0)))


# ───────── 轨迹归一化与插值 ─────────
func _normalize_trail_points(raw_points: Array) -> Array[Vector2]:
	var parsed: Array[Vector2] = []
	for item: Variant in raw_points:
		if item is Vector2:
			parsed.append(item as Vector2)
		elif item is Vector2i:
			var vi: Vector2i = item as Vector2i
			parsed.append(Vector2(float(vi.x), float(vi.y)))
		elif item is Vector3:
			var v3: Vector3 = item as Vector3
			var py: float = v3.z if (is_zero_approx(v3.y) and not is_zero_approx(v3.z)) else v3.y
			parsed.append(Vector2(v3.x, py))
		elif item is Dictionary:
			var d: Dictionary = item as Dictionary
			parsed.append(Vector2(float(d.get("x", 0.0)), float(d.get("y", d.get("z", 0.0)))))
		elif item is Array:
			var arr: Array = item as Array
			if arr.size() >= 2:
				parsed.append(Vector2(float(arr[0]), float(arr[1])))

	var out: Array[Vector2] = []
	if parsed.is_empty():
		return out
	if parsed.size() == 1:
		out.append(Vector2(0.0, 0.5))
		out.append(Vector2(1.0, 0.5))
		return out

	var min_x: float = parsed[0].x
	var max_x: float = parsed[0].x
	var min_y: float = parsed[0].y
	var max_y: float = parsed[0].y
	for pt: Vector2 in parsed:
		min_x = minf(min_x, pt.x)
		max_x = maxf(max_x, pt.x)
		min_y = minf(min_y, pt.y)
		max_y = maxf(max_y, pt.y)

	var span_x: float = max_x - min_x
	var span_y: float = max_y - min_y
	var max_span: float = maxf(span_x, span_y)
	var mid_y: float = (min_y + max_y) * 0.5
	var total: int = parsed.size()

	for i: int in range(total):
		var pt: Vector2 = parsed[i]
		var nx: float = float(i) / float(total - 1) if span_x <= 0.00001 else (pt.x - min_x) / span_x
		var ny: float = 0.5
		if max_span > 0.00001 and span_y > 0.00001:
			ny = clampf(0.5 + (pt.y - mid_y) / max_span, 0.0, 1.0)
		out.append(Vector2(clampf(nx, 0.0, 1.0), ny))

	return out


func _sample_trail(trail: Array[Vector2], t: float) -> Vector2:
	if trail.is_empty():
		return Vector2(clampf(t, 0.0, 1.0), 0.5)
	if trail.size() == 1:
		return trail[0]
	var clamped_t: float = clampf(t, 0.0, 1.0)
	var scaled: float = clamped_t * float(trail.size() - 1)
	var seg_idx: int = mini(int(floor(scaled)), trail.size() - 2)
	var local_t: float = scaled - float(seg_idx)
	return trail[seg_idx].lerp(trail[seg_idx + 1], local_t)


func _norm_to_world(norm_pt: Vector2) -> Vector3:
	var wx: float = (norm_pt.x - 0.5) * ARENA_SPAN_X
	var wz: float = (norm_pt.y - 0.5) * ARENA_SPAN_Z
	return Vector3(wx, PEN_HOVER_Y, wz)


func _update_trail_ribbon(from_pos: Vector3, to_pos: Vector3) -> void:
	if _second_pen_trail_mesh == null:
		return
	var diff: Vector3 = to_pos - from_pos
	var flat_len: float = Vector2(diff.x, diff.z).length()
	_second_pen_trail_mesh.position = (from_pos + to_pos) * 0.5 - Vector3(0.0, 0.010, 0.0)
	_second_pen_trail_mesh.scale = Vector3(maxf(0.008, flat_len), 1.0, 1.0)
	if flat_len > 0.0001:
		_second_pen_trail_mesh.rotation.y = -atan2(diff.z, diff.x)
	else:
		_second_pen_trail_mesh.rotation.y = 0.0


func _build_second_pen_snapshot(progress: float, newly_struck: Array[int], current_pt: Vector2) -> Dictionary:
	var world_p: Vector3 = _second_pen_root.position if _second_pen_root != null else _norm_to_world(current_pt)
	return {
		"ok": true,
		"active": _second_pen_active,
		"completed": _second_pen_completed_once and not _second_pen_active,
		"progress": progress,
		"elapsed": _second_pen_elapsed,
		"duration": second_pen_duration,
		"color": SECOND_PEN_COLOR,
		"pen_color": SECOND_PEN_COLOR,
		"color_hex": SECOND_PEN_HEX,
		"target_indices": _to_untyped_int_array(_second_pen_targets),
		"struck_indices": _to_untyped_int_array(_second_pen_struck),
		"newly_struck": _to_untyped_int_array(newly_struck),
		"trail": _to_untyped_vec2_array(_active_second_pen_trail),
		"current_point": current_pt,
		"world_pos": world_p,
	}


func _to_untyped_int_array(src: Array[int]) -> Array:
	var out: Array = []
	for v: int in src:
		out.append(v)
	return out


func _to_untyped_vec2_array(src: Array[Vector2]) -> Array:
	var out: Array = []
	for v: Vector2 in src:
		out.append(v)
	return out


func _emit_local_hitstop(duration_sec: float = 0.035) -> void:
	var eb: Node = _get_autoload("EventBus")
	if eb != null:
		if eb.has_method("request_board_hitstop"):
			eb.call("request_board_hitstop", duration_sec)
		elif eb.has_signal("board_hitstop_requested"):
			eb.emit_signal("board_hitstop_requested", duration_sec)


func _get_autoload(autoload_name: String) -> Node:
	if is_inside_tree():
		var in_tree_node: Node = get_node_or_null("/root/" + autoload_name)
		if in_tree_node != null:
			return in_tree_node
	var top: Node = self
	while top.get_parent() != null:
		top = top.get_parent()
	if top != self:
		var ancestor_child: Node = top.get_node_or_null(autoload_name)
		if ancestor_child != null:
			return ancestor_child
	var loop: MainLoop = Engine.get_main_loop()
	if loop is SceneTree:
		var rt: Window = (loop as SceneTree).root
		if rt != null:
			return rt.get_node_or_null(autoload_name)
	return null
