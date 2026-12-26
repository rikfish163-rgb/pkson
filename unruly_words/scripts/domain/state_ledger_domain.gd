class_name StateLedgerDomain
extends RefCounted
## soul_state.json v3 domain (RefCounted only; zero Node / EventBus deps).
## Commit-Before-Publish: rename_absolute(.tmp -> soul_state.json) is the only commit point.

const SCHEMA_VERSION := 3
const SLOT_IDS := ["slot_1", "slot_2", "slot_3", "p0_showcase"]
const FORBIDDEN_KEYS := ["nudge_tier", "model_inference", "hesitation_ms", "drag_back_count"]
const RUN_MODES := ["p0_showcase", "v1_full"]
const NEUTRAL_PROP_STATE := "default"
const _SLOT_KEYS := ["run_mode", "state_epoch", "calendar_day", "current_node_id", "safety_boundaries", "story_fact", "player_action", "room_props", "receipt_artifacts"]
const _STORY_ARRAYS := ["confirmed_facts", "counterpart_knows", "temporary_spaces", "closed_boundaries"]
const _ACTION_ARRAYS := ["coping_trace", "entries", "withdrawn_drafts", "observed_kindness"]
const _CASCADE_ACTION := ["coping_trace", "withdrawn_drafts", "observed_kindness"]
const _ENTRY_KEYS := ["entry_id", "node_id", "act", "day", "column", "quadrant", "verb", "kept_segments", "struck_segments", "bound_prop_id", "delivery_state", "opt_in_reality"]

var _base_dir: String
var _memory_only: bool
var _state: Dictionary = {}
var _read_only := false

func _init(base_dir: String = "user://", memory_only: bool = false) -> void:
	_base_dir = base_dir
	_memory_only = memory_only
	_state = _default_state()

func _p(file_name: String) -> String: return _base_dir.path_join(file_name)
func _g(path: String) -> String: return ProjectSettings.globalize_path(path)
func _read_json(path: String) -> Variant:
	var j := JSON.new()
	return j.data if j.parse(FileAccess.get_file_as_string(path)) == OK else null

# ---------- load / recover ----------
func load_or_recover() -> Dictionary:
	_read_only = false
	_state = _default_state()
	if _memory_only:
		return {"ok": true, "status": "fresh", "notice": ""}
	DirAccess.make_dir_recursive_absolute(_g(_base_dir))
	var main := _p("soul_state.json")
	var tmp := main + ".tmp"
	var main_exists := FileAccess.file_exists(main)
	var parsed: Variant = _read_json(main) if main_exists else null
	if parsed is Dictionary:
		var data: Dictionary = _intify(parsed)
		var ver: int = int(data.get("schema_version", 0))
		if ver > SCHEMA_VERSION:
			_state = data
			_read_only = true
			return {"ok": true, "status": "future_readonly", "notice": "存档来自更新版本，本次只读，不会被覆盖。"}
		if ver == SCHEMA_VERSION and _validate_state(data) == "":
			_state = _fill_slots(data)
			if FileAccess.file_exists(tmp): DirAccess.remove_absolute(_g(tmp))
			return {"ok": true, "status": "loaded", "notice": ""}
	var tmp_data: Variant = _read_json(tmp) if FileAccess.file_exists(tmp) else null
	if tmp_data is Dictionary:
		var td: Dictionary = _intify(tmp_data)
		if int(td.get("schema_version", 0)) == SCHEMA_VERSION and _validate_state(td) == "":
			if main_exists: _quarantine(main)
			if DirAccess.rename_absolute(_g(tmp), _g(main)) == OK:
				_state = _fill_slots(td)
				return {"ok": true, "status": "recovered_tmp", "notice": "已从断电残留的临时文件恢复存档。"}
	if main_exists:
		var q := _quarantine(main)
		if FileAccess.file_exists(tmp): DirAccess.remove_absolute(_g(tmp))
		_commit(_default_state())
		return {"ok": true, "status": "quarantined", "notice": "存档无法读取，已原样保留为 %s。" % q.get_file()}
	if FileAccess.file_exists(tmp): DirAccess.remove_absolute(_g(tmp))
	if FileAccess.file_exists(_p("soul.md")):
		var mig := _migrate_v0(FileAccess.get_file_as_string(_p("soul.md")))
		if not mig.is_empty() and _commit(mig) == OK:
			return {"ok": true, "status": "migrated_v0", "notice": "已把旧版手账导入第一个存档。"}
	return {"ok": true, "status": "fresh", "notice": ""}

func _quarantine(path: String) -> String:
	var stamp := int(Time.get_unix_time_from_system())
	var dest := _p("soul_state.corrupt.%d.json" % stamp)
	var n := 1
	while FileAccess.file_exists(dest):
		dest = _p("soul_state.corrupt.%d_%d.json" % [stamp, n])
		n += 1
	DirAccess.rename_absolute(_g(path), _g(dest))
	return dest

func _migrate_v0(md: String) -> Dictionary:
	var rows: Array = []
	var cur: Dictionary = {}
	for raw in md.split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("## "):
			cur = {"struck": "", "kept": ""}
			rows.append(cur)
		elif cur.is_empty(): continue
		elif line.begins_with("- ~~") and line.ends_with("~~"): cur["struck"] = line.substr(4, line.length() - 6)
		elif line.begins_with("- **") and line.ends_with("**"): cur["kept"] = line.substr(4, line.length() - 6)
	if rows.is_empty(): return {}
	var next := _default_state()
	var entries: Array = next["slots"]["slot_1"]["player_action"]["entries"]
	for i in rows.size():
		var r: Dictionary = rows[i]
		entries.append({"entry_id": "legacy_%d" % (i + 1), "node_id": "LEGACY_V0", "act": mini(i, 4), "day": 1, "column": "self_care", "quadrant": "QUAD_DESK", "verb": "VERB_STRIKE", "kept_segments": [r["kept"]], "struck_segments": [r["struck"]], "bound_prop_id": null, "delivery_state": "acted", "opt_in_reality": false})
	return next

# ---------- schema shape & validation ----------
func _default_slot(run_mode: String, epoch: int = 1) -> Dictionary:
	return {"run_mode": run_mode, "state_epoch": epoch, "calendar_day": 1, "current_node_id": "", "safety_boundaries": [],
		"story_fact": {"life_pack": null, "n2_option": null, "route_resolution": {"mode": null, "primary": null, "secondary": null},
			"confirmed_facts": [], "counterpart_knows": [], "temporary_spaces": [], "closed_boundaries": []},
		"player_action": {"n0_snapshot": _neutral_n0(), "coping_trace": [], "entries": [], "withdrawn_drafts": [], "observed_kindness": []},
		"room_props": {}, "receipt_artifacts": []}

func _neutral_n0() -> Dictionary:
	return {"source_entry_id": null, "heated_noodle": false, "opened_chopsticks": false, "struck_tokens": [], "phone_flipped": false}

func _default_state() -> Dictionary:
	var slots := {}
	for id in SLOT_IDS: slots[id] = _default_slot("p0_showcase" if id == "p0_showcase" else "v1_full")
	return {"schema_version": SCHEMA_VERSION, "active_slot_id": "slot_1", "slots": slots}

func _fill_slots(data: Dictionary) -> Dictionary:
	for id in SLOT_IDS:
		if not data["slots"].has(id): data["slots"][id] = _default_slot("p0_showcase" if id == "p0_showcase" else "v1_full")
	return data

func _intify(v: Variant) -> Variant:
	if v is Dictionary:
		var d := {}
		for k in v: d[k] = _intify(v[k])
		return d
	if v is Array:
		var a := []
		for x in v: a.append(_intify(x))
		return a
	if v is float and is_equal_approx(v, roundf(v)) and absf(v) < 1.0e15:
		return int(v)
	return v

func _validate_state(s: Dictionary) -> String:
	if s.get("schema_version") != SCHEMA_VERSION: return "schema_version"
	if not (s.get("active_slot_id") in SLOT_IDS) or not (s.get("slots") is Dictionary): return "active_slot_id/slots"
	for id in s["slots"]:
		if not (id in SLOT_IDS) or not (s["slots"][id] is Dictionary): return "slot " + str(id)
		var err := _validate_slot(s["slots"][id])
		if err != "": return "%s: %s" % [id, err]
	return ""

func _validate_slot(sl: Dictionary) -> String:
	for k in _SLOT_KEYS:
		if not sl.has(k): return "missing " + k
	if not (sl["run_mode"] in RUN_MODES) or not (sl["state_epoch"] is int) or sl["state_epoch"] < 1: return "run_mode/epoch"
	if not (sl["calendar_day"] is int) or sl["calendar_day"] < 1 or sl["calendar_day"] > 25: return "calendar_day"
	if not (sl["safety_boundaries"] is Array) or not (sl["receipt_artifacts"] is Array) or not (sl["room_props"] is Dictionary): return "containers"
	var sf: Variant = sl["story_fact"]
	var pa: Variant = sl["player_action"]
	if not (sf is Dictionary) or not (pa is Dictionary) or not (pa.get("n0_snapshot") is Dictionary) or not (sf.get("route_resolution") is Dictionary): return "sf/pa"
	for k in _STORY_ARRAYS:
		if not (sf.get(k) is Array): return "sf." + k
	for k in _ACTION_ARRAYS:
		if not (pa.get(k) is Array): return "pa." + k
	var seen := {}
	for e in pa["entries"]:
		if not (e is Dictionary): return "entry"
		for k in _ENTRY_KEYS:
			if not e.has(k): return "entry." + k
		if not (e["entry_id"] is String) or e["entry_id"] == "" or seen.has(e["entry_id"]): return "entry_id"
		seen[e["entry_id"]] = true
	for p in sl["room_props"].values():
		if not (p is Dictionary) or not p.has("state") or not p.has("bound_entry_id"): return "room_props"
	return ""

func _assert_privacy_clean(v: Variant) -> bool:
	if v is Dictionary:
		for k in v:
			if str(k) in FORBIDDEN_KEYS or not _assert_privacy_clean(v[k]): return false
	elif v is Array:
		for x in v:
			if not _assert_privacy_clean(x): return false
	return true

# ---------- single atomic commit ----------
func _commit(next_state: Dictionary) -> Error:
	if _read_only: return ERR_LOCKED
	if not _assert_privacy_clean(next_state) or _validate_state(next_state) != "": return ERR_INVALID_DATA
	if not _memory_only:
		var err := _persist(next_state)
		if err != OK: return err
	_state = next_state
	if not _memory_only: _write_soul_md()
	return OK

func _persist(next_state: Dictionary) -> Error:
	var main := _p("soul_state.json")
	var tmp := main + ".tmp"
	DirAccess.make_dir_recursive_absolute(_g(_base_dir))
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null: return FileAccess.get_open_error()
	f.store_string(JSON.stringify(next_state, "\t"))
	f.flush()
	var werr := f.get_error()
	f.close()
	var back: Variant = _read_json(tmp) if werr == OK else null
	if werr != OK or not (back is Dictionary) or int(back.get("schema_version", 0)) != SCHEMA_VERSION:
		DirAccess.remove_absolute(_g(tmp))
		return werr if werr != OK else ERR_FILE_CORRUPT
	var rerr := DirAccess.rename_absolute(_g(tmp), _g(main))
	if rerr != OK:
		DirAccess.remove_absolute(_g(tmp))
	elif FileAccess.file_exists(main + ".bak"):
		DirAccess.remove_absolute(_g(main + ".bak"))
	return rerr

func _write_soul_md() -> void:
	var path := _p("soul.md")
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("soul.md compile skipped: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(compile_soul_md(get_active_slot_id()))
	f.flush()
	f.close()
	if DirAccess.rename_absolute(_g(path + ".tmp"), _g(path)) != OK:
		push_warning("soul.md rename failed")
		DirAccess.remove_absolute(_g(path + ".tmp"))

func _result(err: Error, slot_id: String, extra: Dictionary = {}) -> Dictionary:
	var r := {"ok": err == OK, "error": int(err), "state_epoch": get_slot(slot_id).get("state_epoch", 0)}
	r.merge(extra)
	return r

func _next_slot(slot_id: String) -> Array:
	var next: Dictionary = _state.duplicate(true)
	return [next, next["slots"][slot_id]]

# ---------- queries ----------
func is_read_only() -> bool: return _read_only
func get_state() -> Dictionary: return _state.duplicate(true)
func get_active_slot_id() -> String: return str(_state.get("active_slot_id", "slot_1"))
func get_slot(slot_id: String) -> Dictionary:
	var slots: Variant = _state.get("slots", {})
	return slots[slot_id].duplicate(true) if slots is Dictionary and slots.get(slot_id) is Dictionary else {}

func clone_readonly_snapshot(slot_id: String) -> Dictionary:
	var sl := get_slot(slot_id)
	if sl.is_empty(): return {}
	sl["slot_id"] = slot_id
	sl["snapshot_epoch"] = sl["state_epoch"]
	return sl

func has_active_cause(slot_id: String, prop_id: String) -> bool:
	var sl := get_slot(slot_id)
	if sl.is_empty() or not sl["room_props"].has(prop_id): return false
	var bound: Variant = sl["room_props"][prop_id]["bound_entry_id"]
	if bound == null: return false
	for e in sl["player_action"]["entries"]:
		if e["entry_id"] == bound: return true
	return false

# ---------- writes ----------
func set_active_slot(slot_id: String) -> Error:
	if _read_only: return ERR_LOCKED
	if not (slot_id in SLOT_IDS): return ERR_INVALID_PARAMETER
	var next: Dictionary = _state.duplicate(true)
	next["active_slot_id"] = slot_id
	return _commit(next)

func reset_slot(slot_id: String, run_mode: String) -> Dictionary:
	if _read_only: return _result(ERR_LOCKED, slot_id)
	if not (slot_id in SLOT_IDS) or not (run_mode in RUN_MODES): return _result(ERR_INVALID_PARAMETER, slot_id)
	var next: Dictionary = _state.duplicate(true)
	var epoch := int(get_slot(slot_id).get("state_epoch", 0)) + 1
	next["slots"][slot_id] = _default_slot(run_mode, maxi(epoch, 1))
	return _result(_commit(next), slot_id)

func commit_entry(slot_id: String, entry: Dictionary) -> Dictionary:
	var eid := str(entry.get("entry_id", ""))
	if _read_only: return _result(ERR_LOCKED, slot_id, {"entry_id": eid})
	if get_slot(slot_id).is_empty() or eid == "": return _result(ERR_INVALID_PARAMETER, slot_id, {"entry_id": eid})
	var pair := _next_slot(slot_id)
	var entries: Array = pair[1]["player_action"]["entries"]
	var clean: Dictionary = _intify(entry.duplicate(true))
	var idx := entries.find_custom(func(e: Dictionary) -> bool: return e["entry_id"] == eid)
	if idx >= 0: entries[idx] = clean
	else: entries.append(clean)
	pair[1]["state_epoch"] = int(pair[1]["state_epoch"]) + 1
	return _result(_commit(pair[0]), slot_id, {"entry_id": eid})

func set_prop_state(slot_id: String, prop_id: String, state_name: String, bound_entry_id: String) -> Dictionary:
	if _read_only: return _result(ERR_LOCKED, slot_id)
	if get_slot(slot_id).is_empty() or prop_id == "" or state_name == "": return _result(ERR_INVALID_PARAMETER, slot_id)
	var pair := _next_slot(slot_id)
	pair[1]["room_props"][prop_id] = {"state": state_name, "bound_entry_id": null if bound_entry_id == "" else bound_entry_id}
	pair[1]["state_epoch"] = int(pair[1]["state_epoch"]) + 1
	return _result(_commit(pair[0]), slot_id)

## 5-step Commit-Before-Publish hard delete:
## 1 build cascaded next_state, 2 state_epoch+1 invalidates in-flight jobs,
## 3 _commit() (rename_absolute is the sole commit point), 4 memory swap, 5 purge receipt PNGs + recompile soul.md.
func delete_memory(slot_id: String, entry_id: String) -> Dictionary:
	if _read_only: return _result(ERR_LOCKED, slot_id, {"affected_props": []})
	var sl := get_slot(slot_id)
	var found := false
	for e in sl.get("player_action", {}).get("entries", []):
		found = found or e["entry_id"] == entry_id
	if not found: return _result(ERR_DOES_NOT_EXIST, slot_id, {"affected_props": []})
	var pair := _next_slot(slot_id)
	var s: Dictionary = pair[1]
	var pa: Dictionary = s["player_action"]
	pa["entries"] = pa["entries"].filter(func(e: Dictionary) -> bool: return e["entry_id"] != entry_id)
	for k in _CASCADE_ACTION:
		pa[k] = pa[k].filter(func(e: Dictionary) -> bool: return e.get("source_entry_id") != entry_id)
	for k in _STORY_ARRAYS:
		s["story_fact"][k] = s["story_fact"][k].filter(func(e: Dictionary) -> bool: return e.get("source_entry_id") != entry_id)
	if pa["n0_snapshot"].get("source_entry_id") == entry_id:
		pa["n0_snapshot"] = _neutral_n0()
	var affected: Array = []
	for pid in s["room_props"]:
		if s["room_props"][pid]["bound_entry_id"] == entry_id:
			s["room_props"][pid] = {"state": NEUTRAL_PROP_STATE, "bound_entry_id": null}
			affected.append(pid)
	var purged: Array = s["receipt_artifacts"].filter(func(a: Dictionary) -> bool: return entry_id in a.get("bound_entry_ids", []))
	s["receipt_artifacts"] = s["receipt_artifacts"].filter(func(a: Dictionary) -> bool: return not (entry_id in a.get("bound_entry_ids", [])))
	s["state_epoch"] = int(s["state_epoch"]) + 1
	var err := _commit(pair[0])
	if err == OK and not _memory_only:
		for a in purged:
			var fn := str(a.get("file_name", "")).get_file()
			if fn != "" and FileAccess.file_exists(_p(fn)): DirAccess.remove_absolute(_g(_p(fn)))
	return _result(err, slot_id, {"affected_props": affected if err == OK else []})

# ---------- one-way soul.md compile ----------
func compile_soul_md(slot_id: String) -> String:
	var sl := get_slot(slot_id)
	var md := "# 字不听话\n\n> 由游戏单向生成，修改此文件不会影响存档。\n\n## 我划掉与留下的\n"
	if sl.is_empty(): return md
	for e in sl["player_action"]["entries"]:
		md += "\n### #%s · 第%d天\n- ~~%s~~\n- **%s**\n" % [e["entry_id"], int(e["day"]), "".join(PackedStringArray(e["struck_segments"])), "".join(PackedStringArray(e["kept_segments"]))]
	md += "\n## 已确认的事\n"
	for f in sl["story_fact"]["confirmed_facts"]: md += "- %s（#%s）\n" % [f["fact_id"], f["source_entry_id"]]
	for f in sl["story_fact"]["counterpart_knows"]: md += "- %s 知道了 %s（#%s）\n" % [f["target"], f["fact_id"], f["source_entry_id"]]
	md += "\n## 屋里的东西\n"
	for pid in sl["room_props"]: md += "- %s：%s（#%s）\n" % [pid, sl["room_props"][pid]["state"], sl["room_props"][pid]["bound_entry_id"]]
	md += "\n## 边界\n"
	for b in sl["safety_boundaries"]: md += "- %s：%s%s\n" % [b["topic"], b["rule"], "" if b["enabled"] else "（已关闭）"]
	for b in sl["story_fact"]["closed_boundaries"]: md += "- 对 %s 关上了门（#%s）\n" % [b["target"], b["source_entry_id"]]
	for b in sl["story_fact"]["temporary_spaces"]: md += "- 与 %s 的临时空间：%s（#%s）\n" % [b["target"], b["scope"], b["source_entry_id"]]
	md += "\n## 没发出的话与看见的好\n"
	for d in sl["player_action"]["withdrawn_drafts"]: md += "- %s（#%s）\n" % [d["text"], d["source_entry_id"]]
	for k in sl["player_action"]["observed_kindness"]: md += "- %s：%s（#%s）\n" % [k["source"], k["fact"], k["source_entry_id"]]
	return md
