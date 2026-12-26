class_name WarmthLedger
extends RefCounted

## Atomic persistence & zero-residue deletion engine for WarmthLedgerState.
## Pure RefCounted: zero Node / SceneTree / Autoload dependencies.
## Commit-Before-Publish: DirAccess.rename_absolute(.tmp -> <slot>.json) is the sole commit point.

const DEFAULT_BASE_DIR: String = "user://saves"
const ALLOWED_SLOTS: PackedStringArray = ["slot_1", "slot_2", "slot_3", "showcase"]

var _base_dir: String = DEFAULT_BASE_DIR
var _memory_only: bool = false
var _memory_slots: Dictionary[StringName, Dictionary] = {}
var _read_only_slots: Dictionary[StringName, bool] = {}
var _last_status: String = "fresh"


func _init(base_dir: String = DEFAULT_BASE_DIR, memory_only: bool = false) -> void:
	configure(base_dir, memory_only)


func configure(base_dir: String, memory_only: bool) -> void:
	_base_dir = base_dir if not base_dir.is_empty() else DEFAULT_BASE_DIR
	_memory_only = memory_only


func is_memory_only() -> bool:
	return _memory_only


func last_status() -> String:
	return _last_status


func is_slot_read_only(slot_id: StringName) -> bool:
	var slot: StringName = _sanitize_slot(slot_id)
	return bool(_read_only_slots.get(slot, false))


func has_save(slot_id: StringName) -> bool:
	var slot: StringName = _sanitize_slot(slot_id)
	if slot == &"":
		return false
	if _memory_only:
		return _memory_slots.has(slot)
	return (
		FileAccess.file_exists(_slot_path(slot))
		or FileAccess.file_exists(_tmp_path(slot))
		or FileAccess.file_exists(_bak_path(slot))
	)


func load_state(slot_id: StringName) -> WarmthLedgerState:
	var slot: StringName = _sanitize_slot(slot_id)
	if slot == &"":
		_last_status = "invalid_slot"
		return WarmthLedgerState.new()
	_read_only_slots.erase(slot)
	if _memory_only:
		if _memory_slots.has(slot):
			_last_status = "loaded_memory"
			return WarmthLedgerState.from_dict(_memory_slots[slot])
		_last_status = "fresh"
		var fresh_mem := WarmthLedgerState.new()
		fresh_mem.slot_id = slot
		return fresh_mem

	var main_path: String = _slot_path(slot)
	var tmp_path: String = _tmp_path(slot)
	var bak_path: String = _bak_path(slot)
	var main_exists: bool = FileAccess.file_exists(main_path)
	if main_exists:
		var parsed: Variant = _read_json(main_path)
		if parsed is Dictionary:
			var checked: Dictionary[String, Variant] = _inspect_loaded_payload(parsed as Dictionary)
			var status: String = String(checked.get("status", "invalid"))
			if status == "future_readonly":
				_read_only_slots[slot] = true
				_last_status = "future_readonly"
				return WarmthLedgerState.from_dict(checked["payload"] as Dictionary)
			if status == "valid" or status == "migrated":
				if FileAccess.file_exists(tmp_path):
					DirAccess.remove_absolute(_globalize(tmp_path))
				_last_status = "loaded" if status == "valid" else "migrated"
				return WarmthLedgerState.from_dict(checked["payload"] as Dictionary)

	if FileAccess.file_exists(tmp_path):
		var tmp_parsed: Variant = _read_json(tmp_path)
		if tmp_parsed is Dictionary:
			var checked_tmp: Dictionary[String, Variant] = _inspect_loaded_payload(tmp_parsed as Dictionary)
			var tmp_status: String = String(checked_tmp.get("status", "invalid"))
			if tmp_status == "valid" or tmp_status == "migrated":
				if main_exists:
					_quarantine(main_path)
				if DirAccess.rename_absolute(_globalize(tmp_path), _globalize(main_path)) == OK:
					_last_status = "recovered_tmp"
					return WarmthLedgerState.from_dict(checked_tmp["payload"] as Dictionary)

	if FileAccess.file_exists(bak_path):
		var bak_parsed: Variant = _read_json(bak_path)
		if bak_parsed is Dictionary:
			var checked_bak: Dictionary[String, Variant] = _inspect_loaded_payload(bak_parsed as Dictionary)
			var bak_status: String = String(checked_bak.get("status", "invalid"))
			if bak_status == "valid" or bak_status == "migrated":
				if main_exists:
					_quarantine(main_path)
				if FileAccess.file_exists(tmp_path):
					DirAccess.remove_absolute(_globalize(tmp_path))
				if DirAccess.copy_absolute(_globalize(bak_path), _globalize(main_path)) == OK:
					_last_status = "recovered_bak"
					return WarmthLedgerState.from_dict(checked_bak["payload"] as Dictionary)

	if main_exists:
		_quarantine(main_path)
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(_globalize(tmp_path))
		_last_status = "quarantined"
	else:
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(_globalize(tmp_path))
		_last_status = "fresh"

	var fresh := WarmthLedgerState.new()
	fresh.slot_id = slot
	return fresh


func save_state(state: WarmthLedgerState) -> Error:
	return _save_state_internal(state, true)


func _save_state_internal(state: WarmthLedgerState, rotate_backup: bool) -> Error:
	if state == null:
		return ERR_INVALID_PARAMETER
	var slot: StringName = _sanitize_slot(state.slot_id)
	if slot == &"":
		return ERR_INVALID_PARAMETER
	if is_slot_read_only(slot):
		_last_status = "future_readonly"
		return ERR_LOCKED

	# Enforce family_boundary_locked irreversibility against any previously committed state.
	var existing_locked: bool = _is_existing_family_boundary_locked(slot)
	if existing_locked and state.profile != null and not state.profile.family_boundary_locked:
		state.profile.lock_family_boundary()

	var payload: Dictionary[String, Variant] = state.to_dict()
	var err_msg: String = validate_payload(payload)
	if not err_msg.is_empty():
		push_error("WarmthLedger: save rejected (%s)" % err_msg)
		return ERR_INVALID_DATA

	if _memory_only:
		_memory_slots[slot] = payload.duplicate(true)
		_last_status = "saved_memory"
		return OK

	var dir_err: Error = DirAccess.make_dir_recursive_absolute(_globalize(_base_dir))
	if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
		return dir_err

	var main_path: String = _slot_path(slot)
	var tmp_path: String = _tmp_path(slot)
	var bak_path: String = _bak_path(slot)
	var json_text: String = JSON.stringify(payload, "\t")
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(json_text)
	file.flush()
	var write_err: Error = file.get_error()
	file.close()
	if write_err != OK:
		DirAccess.remove_absolute(_globalize(tmp_path))
		return write_err

	# Rotate previous committed save to .bak before atomic .tmp -> primary rename
	# (skipped during zero-residue hard delete so removed moments never linger in .bak).
	if rotate_backup and FileAccess.file_exists(main_path):
		var prev_parsed: Variant = _read_json(main_path)
		if prev_parsed is Dictionary and validate_payload(prev_parsed as Dictionary).is_empty():
			DirAccess.copy_absolute(_globalize(main_path), _globalize(bak_path))

	var rename_err: Error = DirAccess.rename_absolute(_globalize(tmp_path), _globalize(main_path))
	if rename_err != OK:
		DirAccess.remove_absolute(_globalize(tmp_path))
		return rename_err

	_last_status = "saved"
	return OK


## Zero-residue hard delete of a single moment: removes moment, rolls back bound stage prop,
## cleans any leftover .tmp / .bak files, and atomically commits the updated state.
func remove_moment_and_save(state: WarmthLedgerState, moment_id: StringName) -> Dictionary[String, Variant]:
	if state == null:
		return {"ok": false, "error": ERR_INVALID_PARAMETER, "reverted_prop_key": &""}
	var reverted_key: StringName = state.remove_moment(moment_id)
	var err: Error = _save_state_internal(state, false)
	if err == OK and not _memory_only:
		var slot: StringName = _sanitize_slot(state.slot_id)
		var bak_path: String = _bak_path(slot)
		if FileAccess.file_exists(bak_path):
			DirAccess.remove_absolute(_globalize(bak_path))
	return {
		"ok": err == OK,
		"error": err,
		"reverted_prop_key": reverted_key,
		"state_epoch": state.state_epoch,
	}


func delete_save(slot_id: StringName) -> Error:
	var slot: StringName = _sanitize_slot(slot_id)
	if slot == &"":
		return ERR_INVALID_PARAMETER
	if _memory_only:
		_memory_slots.erase(slot)
		return OK
	for p: String in [_slot_path(slot), _tmp_path(slot), _slot_path(slot) + ".bak"]:
		if FileAccess.file_exists(p):
			var err: Error = DirAccess.remove_absolute(_globalize(p))
			if err != OK:
				return err
	return OK


## Optional plain-Markdown warm keepsake export (zero scores, zero telemetry, zero legacy strikethroughs).
func export_notes(slot_id: StringName) -> Error:
	if _memory_only:
		return OK
	var state: WarmthLedgerState = load_state(slot_id)
	var lines: PackedStringArray = PackedStringArray(["# 给明天留一份", ""])
	for m: LedgerMoment in state.moments:
		lines.append("- %s" % m.concrete_detail)
	var notes_path: String = _base_dir.path_join("%s_warmth_notes.md" % String(_sanitize_slot(slot_id)))
	var tmp_notes: String = notes_path + ".tmp"
	var dir_err: Error = DirAccess.make_dir_recursive_absolute(_globalize(_base_dir))
	if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
		return dir_err
	var f: FileAccess = FileAccess.open(tmp_notes, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string("\n".join(lines) + "\n")
	f.flush()
	var write_err: Error = f.get_error()
	f.close()
	if write_err != OK:
		DirAccess.remove_absolute(_globalize(tmp_notes))
		return write_err
	return DirAccess.rename_absolute(_globalize(tmp_notes), _globalize(notes_path))


static func validate_payload(payload: Dictionary) -> String:
	var forbidden: String = _find_forbidden_key(payload)
	if not forbidden.is_empty():
		return "forbidden telemetry key: " + forbidden
	if int(payload.get("schema_version", 0)) != WarmthLedgerState.SCHEMA_VERSION:
		return "unsupported schema_version"
	if not (payload.get("profile") is Dictionary):
		return "missing profile"
	if not (payload.get("moments") is Array):
		return "missing moments"
	if not (payload.get("stage_prop_states") is Dictionary):
		return "missing stage_prop_states"
	return ""


static func _find_forbidden_key(node: Variant) -> String:
	if node is Dictionary:
		var d: Dictionary = node as Dictionary
		for k: Variant in d.keys():
			var ks: String = str(k)
			if ks in WarmthLedgerState.FORBIDDEN_TELEMETRY_KEYS:
				return ks
			var nested: String = _find_forbidden_key(d[k])
			if not nested.is_empty():
				return nested
	elif node is Array:
		for item: Variant in (node as Array):
			var nested_arr: String = _find_forbidden_key(item)
			if not nested_arr.is_empty():
				return nested_arr
	return ""


func _is_existing_family_boundary_locked(slot: StringName) -> bool:
	if _memory_only:
		if not _memory_slots.has(slot):
			return false
		var p_mem: Variant = _memory_slots[slot].get("profile", {})
		return p_mem is Dictionary and bool((p_mem as Dictionary).get("family_boundary_locked", false))
	var main_path: String = _slot_path(slot)
	if not FileAccess.file_exists(main_path):
		return false
	var parsed: Variant = _read_json(main_path)
	if not (parsed is Dictionary):
		return false
	var prof: Variant = (parsed as Dictionary).get("profile", {})
	return prof is Dictionary and bool((prof as Dictionary).get("family_boundary_locked", false))


func _sanitize_slot(slot_id: StringName) -> StringName:
	var s: String = String(slot_id).strip_edges()
	if s in ALLOWED_SLOTS:
		return StringName(s)
	return &""


func _slot_path(slot: StringName) -> String:
	return _base_dir.path_join("%s.json" % String(slot))


static func _inspect_loaded_payload(payload: Dictionary) -> Dictionary[String, Variant]:
	var forbidden: String = _find_forbidden_key(payload)
	if not forbidden.is_empty():
		return {"status": "invalid", "payload": {}}
	var ver: int = int(payload.get("schema_version", -1))
	if ver > WarmthLedgerState.SCHEMA_VERSION:
		if not (payload.get("profile") is Dictionary) or not (payload.get("moments") is Array):
			return {"status": "invalid", "payload": {}}
		return {"status": "future_readonly", "payload": payload}
	if ver == WarmthLedgerState.SCHEMA_VERSION:
		if validate_payload(payload).is_empty():
			return {"status": "valid", "payload": payload}
		return {"status": "invalid", "payload": {}}
	if ver >= 0 and ver < WarmthLedgerState.SCHEMA_VERSION:
		var migrated: Dictionary = _migrate_payload(payload)
		if not migrated.is_empty() and validate_payload(migrated).is_empty():
			return {"status": "migrated", "payload": migrated}
	return {"status": "invalid", "payload": {}}


static func _migrate_payload(raw: Dictionary) -> Dictionary:
	if not (raw.get("profile") is Dictionary) or not (raw.get("moments") is Array):
		return {}
	var out: Dictionary = raw.duplicate(true)
	out["schema_version"] = WarmthLedgerState.SCHEMA_VERSION
	if not (out.get("stage_prop_states") is Dictionary):
		out["stage_prop_states"] = {}
	return out


func _bak_path(slot: StringName) -> String:
	return _slot_path(slot) + ".bak"


func _tmp_path(slot: StringName) -> String:
	return _slot_path(slot) + ".tmp"


func _globalize(path: String) -> String:
	if path.begins_with("user://") or path.begins_with("res://"):
		return ProjectSettings.globalize_path(path)
	return path


func _read_json(path: String) -> Variant:
	var txt: String = FileAccess.get_file_as_string(path)
	if txt.is_empty():
		return null
	var parser := JSON.new()
	if parser.parse(txt) != OK:
		return null
	return parser.data


func _quarantine(path: String) -> String:
	var stamp: int = int(Time.get_unix_time_from_system())
	var dest: String = "%s.corrupt.%d" % [path, stamp]
	var n: int = 1
	while FileAccess.file_exists(dest):
		dest = "%s.corrupt.%d_%d" % [path, stamp, n]
		n += 1
	DirAccess.rename_absolute(_globalize(path), _globalize(dest))
	return dest
