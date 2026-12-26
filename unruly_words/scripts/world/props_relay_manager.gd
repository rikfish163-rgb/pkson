class_name PropsRelayManager
extends Node3D
## 跨周叙事纪念物与因果外键管理器（M09 / M12）。
## 从 res://data/props_catalog.json 加载全部 22 件 prop_* 定义，管理四象限落位、
## State_* 多态切换、bound_entry_id 反向索引与 EventBus 5 步硬删即时物理回滚。

const CATALOG_PATH := "res://data/props_catalog.json"
const MODEL_SLOTS_PATH := "res://scripts/model_slots.gd"
const QUADRANTS: Array[String] = [
	"QUAD_DESK",
	"QUAD_WINDOW",
	"QUAD_KITCHEN_CORNER",
	"QUAD_SHELF",
]
const LIGHT_PHASES: Array[String] = [
	"night",
	"lamp",
	"overcast",
	"dusk",
	"morning",
]

## 同象限复用同一 glb_slot 的次级纪念物防重叠微调锚点（桌面顶面 Y=0.0 房间坐标系）
const PROP_ANCHOR_OVERRIDES: Dictionary = {
	"prop_soup_bowl": {"pos": [-0.88, 0.29], "rot_deg": 12.0},
	"prop_chopsticks": {"pos": [-1.01, 0.43], "rot_deg": -8.0},
	"prop_wax_letter": {"pos": [0.62, -0.68], "rot_deg": -6.0},
	"prop_garlic_jar": {"pos": [-1.48, -0.56], "rot_deg": 15.0},
	"prop_transit_card": {"pos": [1.94, -0.34], "rot_deg": -10.0},
	"prop_medical_slip": {"pos": [1.96, -0.04], "rot_deg": 8.0},
	"prop_watch_band": {"pos": [1.86, 0.16], "rot_deg": -18.0},
}

var _catalog_loaded: bool = false
var _catalog_props: Dictionary = {}
var _glb_slots: Dictionary = {}
var _cursor_stages: Dictionary = {}
var _souvenir_slots: Array[Dictionary] = []

## 象限容器映射：quad_id -> Node3D（外部注册优先，未注册时回退内部容器）
var _quadrant_roots: Dictionary = {}
var _internal_quad_roots: Dictionary = {}

## 运行时活跃物件状态与节点映射
var _active_props: Dictionary = {}
var _prop_nodes: Dictionary = {}
var _baseline_props: Dictionary = {}
var _entry_to_props: Dictionary = {}
var _prop_tweens: Dictionary = {}
var _active_tweens: Array[Tween] = []

var _model_slots: Variant = null
var _cursor_node: Node3D = null
var _cursor_stage: int = 1
var _reduced_motion: bool = false
var _current_light_phase: String = "night"
var _suppress_bus_emit: bool = false


func _enter_tree() -> void:
	_ensure_catalog_loaded()
	_connect_event_bus()


func _ready() -> void:
	_ensure_catalog_loaded()
	_connect_event_bus()


func _exit_tree() -> void:
	_disconnect_event_bus()
	_kill_all_tweens()
	for pid_var: Variant in _prop_nodes.keys():
		var holder: Variant = _prop_nodes.get(pid_var, null)
		if holder is Node and is_instance_valid(holder) and (holder as Node).get_parent() == null:
			(holder as Node).free()
	_prop_nodes.clear()
	_active_props.clear()
	_baseline_props.clear()
	_entry_to_props.clear()
	_quadrant_roots.clear()
	_internal_quad_roots.clear()
	_catalog_props.clear()
	_glb_slots.clear()
	_cursor_stages.clear()
	_souvenir_slots.clear()
	_cursor_node = null
	_model_slots = null
	_catalog_loaded = false


## 从 ConfigRegistry 或 res://data/props_catalog.json 加载全部 22 件 prop_* 定义。
func load_catalog(config_registry: RefCounted = null) -> bool:
	var raw_table: Dictionary = {}
	if config_registry != null and config_registry.has_method("get_table"):
		var from_reg: Variant = config_registry.call("get_table", "props_catalog")
		if from_reg is Dictionary and not (from_reg as Dictionary).is_empty():
			raw_table = (from_reg as Dictionary).duplicate(true)

	if raw_table.is_empty():
		var ledger: Node = _get_autoload_node("SoulLedger")
		if ledger != null:
			var cfg: Variant = ledger.get("config")
			if cfg is RefCounted and (cfg as RefCounted).has_method("get_table"):
				var tbl: Variant = (cfg as RefCounted).call("get_table", "props_catalog")
				if tbl is Dictionary and not (tbl as Dictionary).is_empty():
					raw_table = (tbl as Dictionary).duplicate(true)

	if raw_table.is_empty():
		var f: FileAccess = FileAccess.open(CATALOG_PATH, FileAccess.READ)
		if f == null:
			push_error("PropsRelayManager: 无法读取 %s (err=%d)" % [CATALOG_PATH, FileAccess.get_open_error()])
			return false
		var text: String = f.get_as_text()
		f.close()
		var parsed: Variant = JSON.parse_string(text)
		if not (parsed is Dictionary):
			push_error("PropsRelayManager: %s JSON 解析失败" % CATALOG_PATH)
			return false
		raw_table = parsed as Dictionary

	_catalog_props.clear()
	_glb_slots.clear()
	_cursor_stages.clear()
	_souvenir_slots.clear()

	var slots_raw: Variant = raw_table.get("glb_slots", {})
	if slots_raw is Dictionary:
		for slot_key: Variant in (slots_raw as Dictionary).keys():
			var sdef: Variant = (slots_raw as Dictionary).get(slot_key)
			if sdef is Dictionary:
				_glb_slots[String(slot_key)] = (sdef as Dictionary).duplicate(true)

	var stages_raw: Variant = raw_table.get("cursor_stages", [])
	if stages_raw is Array:
		for item: Variant in stages_raw as Array:
			if item is Dictionary:
				var st_num: int = int((item as Dictionary).get("stage", 0))
				if st_num > 0:
					_cursor_stages[st_num] = (item as Dictionary).duplicate(true)

	var souv_raw: Variant = raw_table.get("souvenir_slots", [])
	if souv_raw is Array:
		for s_item: Variant in souv_raw as Array:
			if s_item is Dictionary:
				_souvenir_slots.append((s_item as Dictionary).duplicate(true))

	var props_raw: Variant = raw_table.get("props", {})
	if props_raw is Dictionary:
		for prop_key: Variant in (props_raw as Dictionary).keys():
			var pdef: Variant = (props_raw as Dictionary).get(prop_key)
			if pdef is Dictionary:
				var pid: String = String((pdef as Dictionary).get("prop_id", prop_key))
				_catalog_props[pid] = _normalize_prop_def(pid, pdef as Dictionary)
	elif props_raw is Array:
		for p_item: Variant in props_raw as Array:
			if p_item is Dictionary:
				var pid: String = String((p_item as Dictionary).get("prop_id", ""))
				if pid != "":
					_catalog_props[pid] = _normalize_prop_def(pid, p_item as Dictionary)

	_catalog_loaded = not _catalog_props.is_empty()
	return _catalog_loaded


## 将各象限节点绑定为父级容器（如 {"QUAD_DESK": node_a, "QUAD_SHELF": node_b}）。
func register_quadrant_roots(roots: Dictionary) -> void:
	_ensure_catalog_loaded()
	for quad_key: Variant in roots.keys():
		var qid: String = String(quad_key)
		var candidate: Variant = roots.get(quad_key)
		if candidate is Node3D and is_instance_valid(candidate):
			_quadrant_roots[qid] = candidate as Node3D

	for pid_var: Variant in _prop_nodes.keys():
		var pid: String = String(pid_var)
		var holder_var: Variant = _prop_nodes.get(pid, null)
		if not (holder_var is Node3D) or not is_instance_valid(holder_var):
			continue
		var holder: Node3D = holder_var as Node3D
		var pdef: Dictionary = _catalog_props.get(pid, {})
		var qid: String = String(pdef.get("quadrant", "QUAD_DESK"))
		var target_parent: Node3D = _get_or_create_quadrant_parent(qid)
		if holder.get_parent() != target_parent:
			if holder.get_parent() != null:
				holder.get_parent().remove_child(holder)
			target_parent.add_child(holder)
		_place_holder_at_anchor(holder, pid, pdef, target_parent)


## 可选绑定红光标实例，用于 cursor_stage_changed 驱动 State_Halo1 / State_Halo2。
func bind_cursor_node(cursor_node: Node3D) -> void:
	_cursor_node = cursor_node
	if _cursor_node != null and is_instance_valid(_cursor_node):
		apply_cursor_stage(_cursor_stage, false)


## 生成或更新指定 prop_id，切换 State_* 分支、绑定外键并派发 EventBus.prop_state_changed。
func spawn_or_update_prop(prop_id: String, state_name: String = "", bound_entry_id: String = "", animate: bool = true) -> Node3D:
	_ensure_catalog_loaded()
	if not _catalog_props.has(prop_id):
		push_warning("PropsRelayManager: 未知 prop_id '%s'" % prop_id)
		return null

	var pdef: Dictionary = _catalog_props[prop_id]
	var state_info: Array = _resolve_state_info(pdef, state_name)
	var resolved_state: String = String(state_info[0])
	var state_node_name: String = String(state_info[1])
	var quadrant: String = String(pdef.get("quadrant", "QUAD_DESK"))
	var glb_slot: String = String(pdef.get("glb_slot", ""))

	var prev_record: Dictionary = _active_props.get(prop_id, {})
	var prev_bound: String = String(prev_record.get("bound_entry_id", ""))
	var effective_bound: String = bound_entry_id

	if effective_bound == "" and prev_record.is_empty():
		_baseline_props[prop_id] = true
	if prev_bound != "" and prev_bound != effective_bound:
		_unbind_entry_index(prev_bound, prop_id)
	if effective_bound != "":
		_bind_entry_index(effective_bound, prop_id)

	var parent_root: Node3D = _get_or_create_quadrant_parent(quadrant)
	var holder: Node3D = null
	var is_new_visual: bool = false
	var existing_var: Variant = _prop_nodes.get(prop_id, null)
	if existing_var is Node3D and is_instance_valid(existing_var):
		holder = existing_var as Node3D
		if not holder.visible:
			is_new_visual = true
		if holder.get_parent() != parent_root:
			if holder.get_parent() != null:
				holder.get_parent().remove_child(holder)
			parent_root.add_child(holder)
	else:
		holder = _create_prop_holder(prop_id, pdef)
		parent_root.add_child(holder)
		_prop_nodes[prop_id] = holder
		is_new_visual = true

	_place_holder_at_anchor(holder, prop_id, pdef, parent_root)
	holder.visible = true

	var model_root: Node3D = holder.get_node_or_null("PropModel") as Node3D
	if model_root != null:
		_apply_prop_polymorphism(prop_id, model_root, resolved_state, state_node_name, animate and not _reduced_motion)
		if animate and not _reduced_motion and is_inside_tree():
			_animate_prop_transition(prop_id, model_root, is_new_visual)
		else:
			model_root.position.y = 0.0
			model_root.scale = Vector3.ONE

	_active_props[prop_id] = {
		"prop_id": prop_id,
		"state": resolved_state,
		"state_node": state_node_name,
		"bound_entry_id": effective_bound,
		"quadrant": quadrant,
		"glb_slot": glb_slot,
	}

	_emit_prop_state_changed(prop_id, quadrant, resolved_state, effective_bound)
	return holder


## 切换指定物件的多态状态（保留既有 bound_entry_id）；非法 prop_id 或未知状态返回 false。
func set_prop_state(prop_id: String, state_name: String, animate: bool = true) -> bool:
	_ensure_catalog_loaded()
	if not _catalog_props.has(prop_id):
		return false
	var pdef: Dictionary = _catalog_props[prop_id]
	var state_info: Array = _resolve_state_info(pdef, state_name)
	var is_valid: bool = bool(state_info[2])
	if not is_valid:
		return false
	var existing_bound: String = ""
	if _active_props.has(prop_id):
		existing_bound = String((_active_props[prop_id] as Dictionary).get("bound_entry_id", ""))
	var node: Node3D = spawn_or_update_prop(prop_id, String(state_info[0]), existing_bound, animate)
	return node != null


## 立即物理回滚所有绑定了 entry_id 的纪念物（非基线物件隐藏消失，基线物件恢复默认态）。
func rollback_entry(entry_id: String) -> Array[String]:
	_ensure_catalog_loaded()
	var affected: Array[String] = []
	if entry_id == "":
		return affected

	if _entry_to_props.has(entry_id):
		var indexed: Variant = _entry_to_props.get(entry_id, [])
		if indexed is Array:
			for pid_var: Variant in indexed as Array:
				var pid: String = String(pid_var)
				if pid != "" and not affected.has(pid):
					affected.append(pid)
		_entry_to_props.erase(entry_id)

	for pid_var: Variant in _active_props.keys():
		var pid: String = String(pid_var)
		var rec: Dictionary = _active_props.get(pid, {})
		if String(rec.get("bound_entry_id", "")) == entry_id and not affected.has(pid):
			affected.append(pid)

	for pid: String in affected:
		_rollback_single_prop(pid)

	return affected


## 根据 SoulLedger 的 room_props 状态字典全量同步当前房间物件（读档 / 终幕回放调用）。
func sync_from_ledger_snapshot(room_props: Dictionary) -> void:
	_ensure_catalog_loaded()
	var source_props: Dictionary = room_props
	if source_props.has("room_props") and source_props.get("room_props") is Dictionary and not _catalog_props.has("room_props"):
		source_props = source_props.get("room_props") as Dictionary

	_kill_all_tweens()
	_entry_to_props.clear()
	_baseline_props.clear()

	for existing_pid_var: Variant in _active_props.keys().duplicate():
		var existing_pid: String = String(existing_pid_var)
		if not source_props.has(existing_pid):
			_hide_and_deactivate_prop(existing_pid)

	for raw_pid: Variant in source_props.keys():
		var pid: String = String(raw_pid)
		if not _catalog_props.has(pid):
			continue
		var entry_val: Variant = source_props.get(raw_pid)
		var raw_state: String = ""
		var bound_id: String = ""
		if entry_val is Dictionary:
			var ed: Dictionary = entry_val as Dictionary
			raw_state = String(ed.get("state", ""))
			var b_var: Variant = ed.get("bound_entry_id", "")
			bound_id = "" if b_var == null else String(b_var)
		elif entry_val is String:
			raw_state = String(entry_val)

		# StateLedgerDomain.delete_memory 会写入 {"state": "default", "bound_entry_id": null} 墓碑记录
		if raw_state == "default" and bound_id == "":
			_hide_and_deactivate_prop(pid)
			continue

		spawn_or_update_prop(pid, raw_state, bound_id, false)


func get_active_props() -> Dictionary:
	return _active_props.duplicate(true)


func get_catalog_count() -> int:
	_ensure_catalog_loaded()
	return _catalog_props.size()


func get_prop_definition(prop_id: String) -> Dictionary:
	_ensure_catalog_loaded()
	var found: Variant = _catalog_props.get(prop_id, null)
	if found is Dictionary:
		return (found as Dictionary).duplicate(true)
	return {}


func get_prop_node(prop_id: String) -> Node3D:
	var n: Variant = _prop_nodes.get(prop_id, null)
	if n is Node3D and is_instance_valid(n):
		return n as Node3D
	return null


func get_props_for_entry(entry_id: String) -> Array[String]:
	var result: Array[String] = []
	var arr: Variant = _entry_to_props.get(entry_id, [])
	if arr is Array:
		for item: Variant in arr as Array:
			result.append(String(item))
	return result


## 驱动红光标 Lv.1..Lv.5 的 State_Halo1 / State_Halo2 多态显隐。
func apply_cursor_stage(stage: int, animate: bool = true) -> bool:
	_ensure_catalog_loaded()
	_cursor_stage = clampi(stage, 1, 5)
	var target_cursor: Node3D = _resolve_cursor_node()
	if target_cursor == null:
		return false

	var slots_helper: Variant = _get_model_slots()
	if slots_helper != null and slots_helper.has_method("set_variant"):
		slots_helper.call("set_variant", target_cursor, "stage_%d" % _cursor_stage, animate and not _reduced_motion)

	var stage_cfg: Dictionary = _cursor_stages.get(_cursor_stage, {})
	var active_list: Array = stage_cfg.get("active_nodes", []) as Array
	var show_halo1: bool = active_list.has("State_Halo1") or _cursor_stage >= 2
	var show_halo2: bool = active_list.has("State_Halo2") or _cursor_stage >= 4
	if not stage_cfg.is_empty():
		show_halo1 = active_list.has("State_Halo1")
		show_halo2 = active_list.has("State_Halo2")

	var matched_any: bool = false
	for halo1_name: String in ["State_Halo1", "Halo1"]:
		var h1: Node3D = target_cursor.find_child(halo1_name, true, false) as Node3D
		if h1 != null:
			h1.visible = show_halo1
			matched_any = true
	for halo2_name: String in ["State_Halo2", "Halo2"]:
		var h2: Node3D = target_cursor.find_child(halo2_name, true, false) as Node3D
		if h2 != null:
			h2.visible = show_halo2
			matched_any = true
	return matched_any


func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled
	if _reduced_motion:
		_kill_all_tweens()


func clear_all_props() -> void:
	_kill_all_tweens()
	for pid_var: Variant in _prop_nodes.keys():
		var holder: Variant = _prop_nodes.get(pid_var, null)
		if holder is Node3D and is_instance_valid(holder):
			var h3d: Node3D = holder as Node3D
			h3d.visible = false
			if h3d.get_parent() != null:
				h3d.get_parent().remove_child(h3d)
			h3d.free()
	_prop_nodes.clear()
	_active_props.clear()
	_baseline_props.clear()
	_entry_to_props.clear()


# ───────── 内部实现 ─────────

func _ensure_catalog_loaded() -> void:
	if not _catalog_loaded:
		load_catalog()
	_connect_event_bus()


func _get_autoload_node(node_name: String) -> Node:
	if is_inside_tree():
		return get_node_or_null("/root/" + node_name)
	var loop: MainLoop = Engine.get_main_loop()
	if loop is SceneTree and (loop as SceneTree).root != null:
		return (loop as SceneTree).root.get_node_or_null(node_name)
	return null


func _get_model_slots() -> Variant:
	if _model_slots == null and ResourceLoader.exists(MODEL_SLOTS_PATH):
		_model_slots = load(MODEL_SLOTS_PATH)
	return _model_slots


func _normalize_prop_def(prop_id: String, raw: Dictionary) -> Dictionary:
	var out: Dictionary = raw.duplicate(true)
	out["prop_id"] = prop_id
	var glb_slot: String = String(out.get("glb_slot", ""))
	var slot_def: Dictionary = _glb_slots.get(glb_slot, {})

	var default_st: String = String(out.get("default_state", out.get("neutral_state", "neutral_idle")))
	if default_st == "":
		default_st = "neutral_idle"
	out["default_state"] = default_st
	out["neutral_state"] = String(out.get("neutral_state", default_st))

	if not (out.get("states") is Array):
		var variants_fallback: Variant = out.get("variants", [default_st])
		out["states"] = variants_fallback if variants_fallback is Array else [default_st]

	if not (out.get("state_nodes") is Dictionary):
		out["state_nodes"] = {}

	var quad: String = String(out.get("quadrant", slot_def.get("quadrant", "QUAD_DESK")))
	if not QUADRANTS.has(quad):
		quad = "QUAD_DESK"
	out["quadrant"] = quad

	if not (out.get("anchor") is Dictionary):
		if PROP_ANCHOR_OVERRIDES.has(prop_id):
			var base_anchor: Dictionary = (slot_def.get("anchor", {}) as Dictionary).duplicate(true)
			var over: Dictionary = PROP_ANCHOR_OVERRIDES[prop_id]
			for k: Variant in over.keys():
				base_anchor[k] = over[k]
			out["anchor"] = base_anchor
		elif slot_def.get("anchor") is Dictionary:
			out["anchor"] = (slot_def.get("anchor") as Dictionary).duplicate(true)
		else:
			out["anchor"] = {"pos": [0.0, 0.0], "size": [0.18, 0.18], "rot_deg": 0.0}

	var dims: Variant = out.get("dimensions_m", slot_def.get("dimensions_m", [0.18, 0.18, 0.12]))
	out["dimensions_m"] = dims if dims is Array else [0.18, 0.18, 0.12]
	return out


func _resolve_state_info(pdef: Dictionary, requested_state: String) -> Array:
	var default_st: String = String(pdef.get("default_state", "neutral_idle"))
	var states: Array = pdef.get("states", []) as Array
	var state_nodes: Dictionary = pdef.get("state_nodes", {}) as Dictionary

	if requested_state == "" or requested_state == "default" or requested_state == "neutral":
		return [default_st, String(state_nodes.get(default_st, "")), true]

	if states.has(requested_state) or state_nodes.has(requested_state):
		return [requested_state, String(state_nodes.get(requested_state, "")), true]

	var candidate_node: String = requested_state if requested_state.begins_with("State_") else ("State_" + requested_state)
	for st_key: Variant in state_nodes.keys():
		var mapped_node: String = String(state_nodes.get(st_key, ""))
		if mapped_node != "" and (mapped_node == requested_state or mapped_node == candidate_node):
			return [String(st_key), mapped_node, true]

	var glb_slot: String = String(pdef.get("glb_slot", ""))
	var poly_nodes: Array = (_glb_slots.get(glb_slot, {}) as Dictionary).get("polymorphic_nodes", []) as Array
	if poly_nodes.has(candidate_node):
		return [requested_state, candidate_node, true]

	return [default_st, String(state_nodes.get(default_st, "")), false]


func _get_or_create_quadrant_parent(quad_id: String) -> Node3D:
	var safe_quad: String = quad_id if QUADRANTS.has(quad_id) else "QUAD_DESK"
	var external_var: Variant = _quadrant_roots.get(safe_quad, null)
	if external_var is Node3D and is_instance_valid(external_var):
		return external_var as Node3D

	var internal_var: Variant = _internal_quad_roots.get(safe_quad, null)
	if internal_var is Node3D and is_instance_valid(internal_var):
		return internal_var as Node3D

	var container := Node3D.new()
	container.name = "RelayRoot_" + safe_quad
	add_child(container)
	_internal_quad_roots[safe_quad] = container
	return container


func _create_prop_holder(prop_id: String, pdef: Dictionary) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Prop_" + prop_id
	holder.set_meta("prop_id", prop_id)

	var glb_slot: String = String(pdef.get("glb_slot", "paper_note"))
	var target_size: Vector3 = _target_size_from_dims(pdef.get("dimensions_m", [0.18, 0.18, 0.12]) as Array)

	var model_node: Node3D = null
	var slots_helper: Variant = _get_model_slots()
	if slots_helper != null and slots_helper.has_method("make"):
		var made: Variant = slots_helper.call("make", glb_slot, target_size)
		if made is Node3D:
			model_node = made as Node3D

	if model_node == null:
		model_node = _make_minimal_fallback_node(glb_slot, target_size)

	model_node.name = "PropModel"
	holder.add_child(model_node)

	if glb_slot != "window_frame" and glb_slot != "desk" and slots_helper != null and slots_helper.has_method("make_contact_shadow"):
		var shadow_var: Variant = slots_helper.call("make_contact_shadow", target_size.x * 1.18, target_size.z * 1.18, 0.26)
		if shadow_var is Node3D:
			var shadow_node: Node3D = shadow_var as Node3D
			shadow_node.name = "ContactShadow"
			holder.add_child(shadow_node)

	return holder


func _target_size_from_dims(dims: Array) -> Vector3:
	## props_catalog.json 的 dimensions_m 格式为 [W(X), D(Z), H(Y)]，转换为 Godot Vector3(X, Y, Z)。
	if dims.size() >= 3:
		return Vector3(
			maxf(0.01, float(dims[0])),
			maxf(0.008, float(dims[2])),
			maxf(0.01, float(dims[1]))
		)
	return Vector3(0.18, 0.12, 0.18)


func _make_minimal_fallback_node(glb_slot: String, target_size: Vector3) -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.name = glb_slot + "_box"
	var bm := BoxMesh.new()
	bm.size = target_size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("F7F1E5") if glb_slot == "paper_note" else Color("C8B294")
	mat.roughness = 0.72
	mi.material_override = mat
	mi.position = Vector3(0.0, target_size.y * 0.5, 0.0)
	root.add_child(mi)
	return root


func _place_holder_at_anchor(holder: Node3D, prop_id: String, pdef: Dictionary, parent_root: Node3D) -> void:
	var glb_slot: String = String(pdef.get("glb_slot", ""))
	for marker_name: String in ["Anchor_" + prop_id, "Anchor_" + glb_slot]:
		var marker: Node3D = parent_root.find_child(marker_name, false, false) as Node3D
		if marker != null:
			holder.position = marker.position
			holder.rotation = marker.rotation
			return

	var anchor: Dictionary = pdef.get("anchor", {}) as Dictionary
	var pos_arr: Array = anchor.get("pos", [0.0, 0.0]) as Array
	var room_pos := Vector3.ZERO
	if pos_arr.size() == 2:
		room_pos = Vector3(float(pos_arr[0]), 0.0, float(pos_arr[1]))
	elif pos_arr.size() >= 3:
		room_pos = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))

	var rot_deg: float = float(anchor.get("rot_deg", 0.0))

	if is_inside_tree() and parent_root.is_inside_tree() and holder.is_inside_tree():
		holder.global_position = global_transform * room_pos
	else:
		holder.position = parent_root.transform.affine_inverse() * room_pos
	holder.rotation_degrees = Vector3(0.0, rot_deg, 0.0)


func _apply_prop_polymorphism(prop_id: String, model_root: Node3D, resolved_state: String, state_node_name: String, animate: bool) -> void:
	var slots_helper: Variant = _get_model_slots()
	if slots_helper != null and slots_helper.has_method("set_variant"):
		var arg_variant: String = state_node_name if state_node_name != "" else "default"
		slots_helper.call("set_variant", model_root, arg_variant, animate)

	_enforce_state_branch_visibility(model_root, state_node_name)
	_apply_non_branch_state_details(prop_id, model_root, resolved_state)


func _enforce_state_branch_visibility(node: Node, active_state_node: String) -> void:
	for child: Node in node.get_children():
		if child is Node3D and String(child.name).begins_with("State_"):
			(child as Node3D).visible = (active_state_node != "" and String(child.name) == active_state_node)
		else:
			_enforce_state_branch_visibility(child, active_state_node)


func _apply_non_branch_state_details(prop_id: String, model_root: Node3D, resolved_state: String) -> void:
	match prop_id:
		"prop_cat_figurine":
			model_root.rotation_degrees.y = 180.0 if resolved_state == "facing_away" else 0.0
		"prop_watch_band":
			model_root.rotation_degrees.x = 90.0 if resolved_state == "resting_face_down" else 0.0
		"prop_phone":
			var edge_glow: MeshInstance3D = model_root.find_child("Mesh_EdgeGlow", true, false) as MeshInstance3D
			if edge_glow != null:
				var lit: bool = (resolved_state == "screen_lit_down")
				edge_glow.visible = lit
				if lit:
					var glow_mat := StandardMaterial3D.new()
					glow_mat.albedo_color = Color("FFB978")
					glow_mat.emission_enabled = true
					glow_mat.emission = Color("FFB978")
					glow_mat.emission_energy_multiplier = 0.52
					edge_glow.material_override = glow_mat


func _animate_prop_transition(prop_id: String, model_root: Node3D, is_new_spawn: bool) -> void:
	_kill_prop_tween(prop_id)
	var tw: Tween = create_tween()
	tw.bind_node(model_root)
	_prop_tweens[prop_id] = tw
	_active_tweens.append(tw)

	if is_new_spawn:
		model_root.position.y = 0.14
		model_root.scale = Vector3.ONE * 0.92
		tw.set_parallel(true)
		tw.tween_property(model_root, "position:y", 0.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(model_root, "scale", Vector3.ONE, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		model_root.scale = Vector3(1.04, 0.95, 1.04)
		tw.tween_property(model_root, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _rollback_single_prop(prop_id: String) -> void:
	if not _catalog_props.has(prop_id):
		return
	_kill_prop_tween(prop_id)
	var pdef: Dictionary = _catalog_props[prop_id]
	var neutral_st: String = String(pdef.get("neutral_state", "neutral_idle"))
	var state_nodes: Dictionary = pdef.get("state_nodes", {}) as Dictionary
	var neutral_node: String = String(state_nodes.get(neutral_st, ""))
	var quadrant: String = String(pdef.get("quadrant", "QUAD_DESK"))
	var glb_slot: String = String(pdef.get("glb_slot", ""))

	var holder: Node3D = get_prop_node(prop_id)
	if holder != null:
		var model_root: Node3D = holder.get_node_or_null("PropModel") as Node3D
		if model_root != null:
			model_root.position.y = 0.0
			model_root.scale = Vector3.ONE
			_apply_prop_polymorphism(prop_id, model_root, neutral_st, neutral_node, false)

	if _baseline_props.has(prop_id):
		if holder != null:
			holder.visible = true
		_active_props[prop_id] = {
			"prop_id": prop_id,
			"state": neutral_st,
			"state_node": neutral_node,
			"bound_entry_id": "",
			"quadrant": quadrant,
			"glb_slot": glb_slot,
		}
	else:
		if holder != null:
			holder.visible = false
		_active_props.erase(prop_id)

	_emit_prop_state_changed(prop_id, quadrant, neutral_st, "")


func _hide_and_deactivate_prop(prop_id: String) -> void:
	_kill_prop_tween(prop_id)
	var prev: Dictionary = _active_props.get(prop_id, {})
	var prev_bound: String = String(prev.get("bound_entry_id", ""))
	if prev_bound != "":
		_unbind_entry_index(prev_bound, prop_id)
	var holder: Node3D = get_prop_node(prop_id)
	if holder != null:
		var pdef: Dictionary = _catalog_props.get(prop_id, {})
		var neutral_st: String = String(pdef.get("neutral_state", "neutral_idle"))
		var neutral_node: String = String((pdef.get("state_nodes", {}) as Dictionary).get(neutral_st, ""))
		var model_root: Node3D = holder.get_node_or_null("PropModel") as Node3D
		if model_root != null:
			model_root.position.y = 0.0
			model_root.scale = Vector3.ONE
			_apply_prop_polymorphism(prop_id, model_root, neutral_st, neutral_node, false)
		holder.visible = false
	_active_props.erase(prop_id)


func _bind_entry_index(entry_id: String, prop_id: String) -> void:
	if entry_id == "" or prop_id == "":
		return
	var bucket: Array[String] = []
	if _entry_to_props.has(entry_id) and _entry_to_props[entry_id] is Array:
		for item: Variant in _entry_to_props[entry_id] as Array:
			bucket.append(String(item))
	if not bucket.has(prop_id):
		bucket.append(prop_id)
	_entry_to_props[entry_id] = bucket


func _unbind_entry_index(entry_id: String, prop_id: String) -> void:
	if not _entry_to_props.has(entry_id):
		return
	var next_bucket: Array[String] = []
	var raw: Variant = _entry_to_props.get(entry_id, [])
	if raw is Array:
		for item: Variant in raw as Array:
			var s: String = String(item)
			if s != prop_id:
				next_bucket.append(s)
	if next_bucket.is_empty():
		_entry_to_props.erase(entry_id)
	else:
		_entry_to_props[entry_id] = next_bucket


func _resolve_cursor_node() -> Node3D:
	if _cursor_node != null and is_instance_valid(_cursor_node):
		return _cursor_node
	for q_var: Variant in _quadrant_roots.values():
		if q_var is Node3D and is_instance_valid(q_var):
			var found: Node3D = (q_var as Node3D).find_child("cursor_red*", true, false) as Node3D
			if found != null:
				_cursor_node = found
				return _cursor_node
	if is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
		var scene_cursor: Node3D = get_tree().current_scene.find_child("cursor_red*", true, false) as Node3D
		if scene_cursor != null:
			_cursor_node = scene_cursor
			return _cursor_node
	return null


func _emit_prop_state_changed(prop_id: String, quadrant: String, state_name: String, bound_entry_id: String) -> void:
	if _suppress_bus_emit:
		return
	var bus: Node = _get_autoload_node("EventBus")
	if bus == null:
		return
	_suppress_bus_emit = true
	if bus.has_method("publish_prop_state"):
		bus.call("publish_prop_state", prop_id, quadrant, state_name, bound_entry_id)
	elif bus.has_signal("prop_state_changed"):
		bus.emit_signal("prop_state_changed", prop_id, state_name, bound_entry_id)
	_suppress_bus_emit = false


func _connect_event_bus() -> void:
	var bus: Node = _get_autoload_node("EventBus")
	if bus == null:
		return
	if bus.has_signal("entry_hard_deleted") and not bus.is_connected("entry_hard_deleted", _on_bus_entry_hard_deleted):
		bus.connect("entry_hard_deleted", _on_bus_entry_hard_deleted)
	if bus.has_signal("cursor_stage_changed") and not bus.is_connected("cursor_stage_changed", _on_bus_cursor_stage_changed):
		bus.connect("cursor_stage_changed", _on_bus_cursor_stage_changed)
	if bus.has_signal("settings_changed") and not bus.is_connected("settings_changed", _on_bus_settings_changed):
		bus.connect("settings_changed", _on_bus_settings_changed)
	if bus.has_signal("light_phase_changed") and not bus.is_connected("light_phase_changed", _on_bus_light_phase_changed):
		bus.connect("light_phase_changed", _on_bus_light_phase_changed)


func _disconnect_event_bus() -> void:
	var bus: Node = _get_autoload_node("EventBus")
	if bus == null:
		return
	if bus.has_signal("entry_hard_deleted") and bus.is_connected("entry_hard_deleted", _on_bus_entry_hard_deleted):
		bus.disconnect("entry_hard_deleted", _on_bus_entry_hard_deleted)
	if bus.has_signal("cursor_stage_changed") and bus.is_connected("cursor_stage_changed", _on_bus_cursor_stage_changed):
		bus.disconnect("cursor_stage_changed", _on_bus_cursor_stage_changed)
	if bus.has_signal("settings_changed") and bus.is_connected("settings_changed", _on_bus_settings_changed):
		bus.disconnect("settings_changed", _on_bus_settings_changed)
	if bus.has_signal("light_phase_changed") and bus.is_connected("light_phase_changed", _on_bus_light_phase_changed):
		bus.disconnect("light_phase_changed", _on_bus_light_phase_changed)


func _on_bus_entry_hard_deleted(entry_id: String, _state_epoch: int, affected_props: Array) -> void:
	var rolled: Array[String] = rollback_entry(entry_id)
	for extra_var: Variant in affected_props:
		var extra_pid: String = String(extra_var)
		if extra_pid != "" and not rolled.has(extra_pid) and _catalog_props.has(extra_pid):
			_rollback_single_prop(extra_pid)


func _on_bus_cursor_stage_changed(stage: int) -> void:
	apply_cursor_stage(stage, true)


func _on_bus_settings_changed(settings: Dictionary) -> void:
	if settings.has("reduced_motion"):
		set_reduced_motion(bool(settings.get("reduced_motion", false)))


func _on_bus_light_phase_changed(phase: String, _duration: float) -> void:
	var phase_map: Dictionary = {
		"night": "night",
		"lamp": "lamp",
		"overcast": "overcast",
		"dusk": "dusk",
		"morning": "morning",
	}
	_current_light_phase = String(phase_map.get(phase, "night"))


func _kill_prop_tween(prop_id: String) -> void:
	if _prop_tweens.has(prop_id):
		var tw: Variant = _prop_tweens.get(prop_id, null)
		if tw is Tween and (tw as Tween).is_valid():
			(tw as Tween).kill()
		_prop_tweens.erase(prop_id)


func _kill_all_tweens() -> void:
	for tw: Tween in _active_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_active_tweens.clear()
	_prop_tweens.clear()
