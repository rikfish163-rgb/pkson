class_name ConfigRegistry
extends RefCounted
## 只读静态配置注册表：从 res://data/*.json 加载全部 8 张配置表并提供安全查询接口。

const TABLE_NAMES: Array[String] = [
	"chapters",
	"levels",
	"phrases_algebra",
	"life_packs",
	"conflict_arcs",
	"props_catalog",
	"localization_zh",
	"audio_cues",
]

var _tables: Dictionary = {}
var _loaded: bool = false

# 快速索引缓存
var _levels_by_id: Dictionary = {}
var _scenes_by_node_id: Dictionary = {}
var _scenes_by_id: Dictionary = {}
var _life_packs_by_id: Dictionary = {}
var _props_by_id: Dictionary = {}
var _glb_slots_by_id: Dictionary = {}


func load_all() -> Dictionary:
	## 加载全部 8 张静态 JSON 配置表；单表缺失或解析失败时记录错误并置为空字典。
	_tables.clear()
	_clear_indices()

	for table_name in TABLE_NAMES:
		var path: String = "res://data/%s.json" % table_name
		_tables[table_name] = _load_json_table(path)

	_rebuild_indices()
	_loaded = true
	return _tables


func is_loaded() -> bool:
	return _loaded


func get_table(table_name: String) -> Dictionary:
	var raw: Variant = _tables.get(table_name, {})
	if raw is Dictionary:
		return raw
	return {}


func get_chapter(act: int) -> Dictionary:
	## 按幕序号 act (0..4) 查询章节或幕元数据。
	var data: Dictionary = get_table("chapters")
	if data.is_empty():
		return {}

	var acts_var: Variant = data.get("acts", null)
	if acts_var is Dictionary:
		var by_str: Variant = acts_var.get(str(act), null)
		if by_str is Dictionary:
			return by_str
	elif acts_var is Array:
		for item in acts_var:
			if item is Dictionary and int(item.get("act_index", item.get("act", -1))) == act:
				return item

	var chapters_var: Variant = data.get("chapters", null)
	if chapters_var is Dictionary:
		var by_str: Variant = chapters_var.get(str(act), null)
		if by_str is Dictionary:
			return by_str
	elif chapters_var is Array:
		var matched_nodes: Array = []
		var act_id: String = ""
		for item in chapters_var:
			if not (item is Dictionary):
				continue
			var item_act: int = int(item.get("act_index", item.get("act", -1)))
			if item_act == act:
				if item.has("nodes") or item.has("node_ids"):
					return item
				matched_nodes.append(item)
				if act_id == "":
					act_id = str(item.get("act_id", ""))
		if not matched_nodes.is_empty():
			return {
				"act": act,
				"act_index": act,
				"act_id": act_id,
				"nodes": matched_nodes,
			}

	return {}


func get_level(node_id: String) -> Dictionary:
	var found: Variant = _levels_by_id.get(node_id, null)
	if found is Dictionary:
		return found
	return {}


func get_all_levels() -> Array:
	var data: Dictionary = get_table("levels")
	var levels_var: Variant = data.get("levels", data.get("items", []))
	if levels_var is Array:
		return levels_var.duplicate()
	if levels_var is Dictionary:
		return levels_var.values()
	return []


func get_phrase_scene(node_id: String) -> Dictionary:
	var by_node: Variant = _scenes_by_node_id.get(node_id, null)
	if by_node is Dictionary:
		return by_node
	var by_scene: Variant = _scenes_by_id.get(node_id, null)
	if by_scene is Dictionary:
		return by_scene
	return {}


func get_life_pack(pack_id: String) -> Dictionary:
	var found: Variant = _life_packs_by_id.get(pack_id, null)
	if found is Dictionary:
		return found
	return {}


func get_conflict_arc(arc_id: String) -> Dictionary:
	var data: Dictionary = get_table("conflict_arcs")
	if data.is_empty():
		return {}

	var arcs_var: Variant = data.get("arcs", data.get("conflict_arcs", null))
	if arcs_var is Dictionary:
		var found: Variant = arcs_var.get(arc_id, null)
		if found is Dictionary:
			return found
	elif arcs_var is Array:
		for item in arcs_var:
			if item is Dictionary and str(item.get("arc_id", item.get("id", ""))) == arc_id:
				return item

	var top_found: Variant = data.get(arc_id, null)
	if top_found is Dictionary:
		return top_found
	return {}


func get_prop(prop_id: String) -> Dictionary:
	var found: Variant = _props_by_id.get(prop_id, null)
	if found is Dictionary:
		return found
	return {}


func get_glb_slot(slot_id: String) -> Dictionary:
	var found: Variant = _glb_slots_by_id.get(slot_id, null)
	if found is Dictionary:
		return found
	return {}


func get_audio_cue(cue_id: String) -> Dictionary:
	var data: Dictionary = get_table("audio_cues")
	if data.is_empty():
		return {}

	for section_key in ["sfx_cues", "ambience_tracks", "cues", "voice_cues"]:
		var section: Variant = data.get(section_key, null)
		if section is Dictionary and section.has(cue_id):
			var entry: Variant = section.get(cue_id)
			if entry is Dictionary:
				return entry

	var top_entry: Variant = data.get(cue_id, null)
	if top_entry is Dictionary:
		return top_entry
	return {}


func tr_zh(key: String, fallback: String = "") -> String:
	## 从 localization_zh.json 按键或点分路径查询中文文案，缺失时返回 fallback。
	var data: Dictionary = get_table("localization_zh")
	if data.is_empty() or key == "":
		return fallback

	var direct: Variant = _extract_text_value(data.get(key, null))
	if direct is String and direct != "":
		return direct

	for container_key in ["strings", "entries", "translations"]:
		var container: Variant = data.get(container_key, null)
		if container is Dictionary:
			var nested_direct: Variant = _extract_text_value(container.get(key, null))
			if nested_direct is String and nested_direct != "":
				return nested_direct
			var by_container_path: String = _resolve_dotted_key(container, key)
			if by_container_path != "":
				return by_container_path

	var by_path: String = _resolve_dotted_key(data, key)
	if by_path != "":
		return by_path

	return fallback


func _load_json_table(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("ConfigRegistry: 无法打开配置表 %s (err=%d)" % [path, FileAccess.get_open_error()])
		return {}

	var raw_text: String = file.get_as_text()
	file.close()

	if raw_text.strip_edges() == "":
		push_error("ConfigRegistry: 配置表内容为空 %s" % path)
		return {}

	var json := JSON.new()
	var parse_err: int = json.parse(raw_text)
	if parse_err != OK:
		push_error("ConfigRegistry: 解析 %s 失败 (line %d): %s" % [path, json.get_error_line(), json.get_error_message()])
		return {}

	var parsed: Variant = json.data
	if parsed is Dictionary:
		return parsed
	if parsed is Array:
		return {"items": parsed}

	push_error("ConfigRegistry: 配置表根节点类型无效 %s" % path)
	return {}


func _clear_indices() -> void:
	_levels_by_id.clear()
	_scenes_by_node_id.clear()
	_scenes_by_id.clear()
	_life_packs_by_id.clear()
	_props_by_id.clear()
	_glb_slots_by_id.clear()


func _rebuild_indices() -> void:
	# levels
	var levels_data: Dictionary = get_table("levels")
	var levels_list: Variant = levels_data.get("levels", levels_data.get("items", []))
	if levels_list is Array:
		for item in levels_list:
			if item is Dictionary:
				var nid: String = str(item.get("node_id", item.get("id", "")))
				if nid != "":
					_levels_by_id[nid] = item
	elif levels_list is Dictionary:
		for nid in levels_list.keys():
			if levels_list[nid] is Dictionary:
				_levels_by_id[str(nid)] = levels_list[nid]

	# phrases_algebra
	var phrases_data: Dictionary = get_table("phrases_algebra")
	var scenes_list: Variant = phrases_data.get("scenes", phrases_data.get("phrases", phrases_data.get("items", [])))
	if scenes_list is Array:
		for scene in scenes_list:
			if scene is Dictionary:
				var nid: String = str(scene.get("node_id", ""))
				var sid: String = str(scene.get("phrase_scene_id", scene.get("scene_id", "")))
				if nid != "":
					_scenes_by_node_id[nid] = scene
				if sid != "":
					_scenes_by_id[sid] = scene
	elif scenes_list is Dictionary:
		for key in scenes_list.keys():
			if scenes_list[key] is Dictionary:
				_scenes_by_node_id[str(key)] = scenes_list[key]

	# life_packs
	var packs_data: Dictionary = get_table("life_packs")
	var packs_list: Variant = packs_data.get("life_packs", packs_data.get("packs", packs_data.get("items", [])))
	if packs_list is Array:
		for pack in packs_list:
			if pack is Dictionary:
				var pid: String = str(pack.get("life_pack_id", pack.get("pack_id", pack.get("id", ""))))
				if pid != "":
					_life_packs_by_id[pid] = pack
	elif packs_list is Dictionary:
		for pid in packs_list.keys():
			if packs_list[pid] is Dictionary:
				_life_packs_by_id[str(pid)] = packs_list[pid]

	# props_catalog & glb_slots
	var props_data: Dictionary = get_table("props_catalog")
	var props_list: Variant = props_data.get("props", props_data.get("items", []))
	if props_list is Array:
		for prop in props_list:
			if prop is Dictionary:
				var prop_id: String = str(prop.get("prop_id", prop.get("id", "")))
				if prop_id != "":
					_props_by_id[prop_id] = prop
				var slot_id: String = str(prop.get("glb_slot", ""))
				if slot_id != "" and not _glb_slots_by_id.has(slot_id):
					_glb_slots_by_id[slot_id] = prop
	elif props_list is Dictionary:
		for prop_id in props_list.keys():
			if props_list[prop_id] is Dictionary:
				_props_by_id[str(prop_id)] = props_list[prop_id]

	var explicit_slots: Variant = props_data.get("glb_slots", null)
	if explicit_slots is Dictionary:
		for slot_id in explicit_slots.keys():
			if explicit_slots[slot_id] is Dictionary:
				_glb_slots_by_id[str(slot_id)] = explicit_slots[slot_id]
	elif explicit_slots is Array:
		for slot in explicit_slots:
			if slot is Dictionary:
				var slot_id: String = str(slot.get("slot_id", slot.get("glb_slot", slot.get("id", ""))))
				if slot_id != "":
					_glb_slots_by_id[slot_id] = slot


func _extract_text_value(raw: Variant) -> Variant:
	if raw is String:
		return raw
	if raw is Dictionary:
		for field in ["text", "zh", "value", "label"]:
			if raw.has(field) and raw[field] is String:
				return raw[field]
	return null


func _resolve_dotted_key(root: Dictionary, dotted_key: String) -> String:
	if not dotted_key.contains("."):
		return ""
	var parts: PackedStringArray = dotted_key.split(".")
	var cursor: Variant = root
	for part in parts:
		if cursor is Dictionary and cursor.has(part):
			cursor = cursor[part]
		else:
			return ""
	var extracted: Variant = _extract_text_value(cursor)
	if extracted is String:
		return extracted
	return ""
