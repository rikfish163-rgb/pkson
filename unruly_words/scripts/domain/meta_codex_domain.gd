class_name MetaCodexDomain
extends RefCounted
## Cross-run witness index (meta_codex.json). Never stores raw player text.

const SCHEMA_VERSION := 1
const FILE_NAME := "meta_codex.json"
const KEYS := ["schema_version", "witnessed_life_packs", "witnessed_variants", "unlocked_props", "journal_stages_seen", "runs_completed"]

var _path: String
var _memory_only: bool
var _data: Dictionary = {}


func _init(base_dir: String = "user://", memory_only: bool = false) -> void:
	_memory_only = memory_only
	_path = base_dir.path_join(FILE_NAME)
	_data = _empty()


static func _empty() -> Dictionary:
	return {"schema_version": SCHEMA_VERSION, "witnessed_life_packs": [], "witnessed_variants": [],
		"unlocked_props": {}, "journal_stages_seen": [], "runs_completed": []}


func get_data() -> Dictionary:
	return _data.duplicate(true)


func load() -> Error:
	_data = _empty()
	if _memory_only or not FileAccess.file_exists(_path):
		return OK
	var f := FileAccess.open(_path, FileAccess.READ)
	if f == null:
		return FileAccess.get_open_error()
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return ERR_PARSE_ERROR
	var d: Dictionary = parsed
	var clean := _empty()
	for k: String in KEYS:
		if d.has(k) and typeof(d[k]) == typeof(clean[k]):
			clean[k] = d[k]
	clean["schema_version"] = SCHEMA_VERSION
	_data = clean
	return OK


func save() -> Error:
	return _commit(_data)


func record_witnessed(life_pack: String, variant_id: String, prop_ids: Array) -> Error:
	if life_pack.is_empty() or variant_id.is_empty():
		return ERR_INVALID_PARAMETER
	var next := _data.duplicate(true)
	_add_unique(next["witnessed_life_packs"], life_pack)
	_add_unique(next["witnessed_variants"], variant_id)
	var props: Dictionary = next["unlocked_props"]
	for p: Variant in prop_ids:
		var pid := str(p)
		if pid.is_empty():
			continue
		var lst: Array = props.get(pid, [])
		_add_unique(lst, life_pack)
		props[pid] = lst
	return _commit(next)


func record_run_completed(slot_id: String, finale_variant: String) -> Error:
	if slot_id.is_empty():
		return ERR_INVALID_PARAMETER
	var next := _data.duplicate(true)
	var runs: Array = next["runs_completed"]
	runs.append({"slot_id": slot_id, "finale_variant": finale_variant})
	if not finale_variant.is_empty():
		_add_unique(next["witnessed_variants"], finale_variant)
	return _commit(next)


static func _add_unique(arr: Array, v: Variant) -> void:
	if not arr.has(v):
		arr.append(v)


func _commit(next: Dictionary) -> Error:
	if not _memory_only:
		var e := _atomic_write(_path, next)
		if e != OK:
			return e
	_data = next.duplicate(true)
	return OK


static func _atomic_write(path: String, d: Dictionary) -> Error:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(d, "\t"))
	f.flush()
	f.close()
	var rf := FileAccess.open(tmp, FileAccess.READ)
	if rf == null:
		return ERR_FILE_CANT_OPEN
	var back: Variant = JSON.parse_string(rf.get_as_text())
	rf.close()
	if typeof(back) != TYPE_DICTIONARY:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
		return ERR_PARSE_ERROR
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))
