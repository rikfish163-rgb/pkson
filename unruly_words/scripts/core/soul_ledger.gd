extends Node
## Autoload #2 (no class_name). Thin facade over the v8 domains plus a 100% drop-in
## replacement for the legacy SoulJournal API (MD_PATH / entries / preview / record_act ...).
const MD_PATH := "user://soul.md"
const _DOMAIN_PATHS := {
	"state": "res://scripts/domain/state_ledger_domain.gd",
	"codex": "res://scripts/domain/meta_codex_domain.gd",
	"settings": "res://scripts/domain/settings_domain.gd",
	"config": "res://scripts/domain/config_registry.gd",
}

var state = null      # StateLedgerDomain
var codex = null      # MetaCodexDomain
var settings = null   # SettingsDomain
var config = null     # ConfigRegistry or null

# --- legacy SoulJournal surface ---
var entries: Array[Dictionary] = []
var preview := false

var memory_only := false
var _replay_slot := ""
var _replay_snapshot: Dictionary = {}
var _domains_ready := false

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	args.append_array(OS.get_cmdline_args())
	var testing := "--smoke-test" in args or "--capture-shots" in args or "--rehearse" in args
	memory_only = testing and not ("--allow-disk-save" in args)
	preview = memory_only
	_init_domains()

func _load_script(key: String) -> Script:
	var path: String = _DOMAIN_PATHS[key]
	if not ResourceLoader.exists(path): return null
	return load(path) as Script

func _init_domains() -> void:
	if _domains_ready: return
	_domains_ready = true
	var s := _load_script("state")
	if s != null:
		state = s.new("user://", memory_only)
		if state.has_method("load_or_recover"): state.load_or_recover()
	var c := _load_script("codex")
	if c != null:
		codex = c.new("user://", memory_only)
		if codex.has_method("load"): codex.load()
	var t := _load_script("settings")
	if t != null:
		settings = t.new("user://", memory_only)
		if settings.has_method("load"): settings.load()
	var r := _load_script("config")
	if r != null:
		var inst = null
		if r.has_method("load_registry"): inst = r.call("load_registry")
		elif r.has_method("load_all"): inst = r.call("load_all")
		else:
			inst = r.new()
			if inst.has_method("load_all"): inst.load_all()
			elif inst.has_method("load_registry"): inst.load_registry()
		config = inst

func _bus() -> Node:
	return get_node_or_null("/root/EventBus") if is_inside_tree() else null

func _fail(code: int) -> Dictionary:
	return {"ok": false, "error": code}

func _active_slot() -> String:
	if state != null: return str(state.get_active_slot_id())
	return ""

# ---------------- legacy API ----------------
func reset_run() -> void:
	entries.clear()

func record_act(act_index: int, struck_text: String, kept_text: String, tag: String) -> void:
	var item := {"act": act_index, "tag": tag, "struck": struck_text, "kept": kept_text}
	var i := entries.find_custom(func(e): return e.act == act_index)
	if i >= 0: entries[i] = item
	else: entries.append(item)
	var error := _save_md(entries)
	if error != OK: push_error("手账未能保存 %s" % error_string(error))

func remove_act(act_index: int) -> Error:
	var remaining := entries.filter(func(e): return e.act != act_index)
	if remaining.size() == entries.size(): return ERR_DOES_NOT_EXIST
	var error := _save_md(remaining)
	if error == OK: entries = remaining
	return error

func _save_md(rows: Array[Dictionary]) -> Error:
	if preview or is_replay_mode(): return OK
	var md := "# 字不听话\n\n"
	for e in rows:
		md += "## %s\n- ~~%s~~\n- **%s**\n\n" % [e.tag, e.struck, e.kept]
	var path := ProjectSettings.globalize_path(MD_PATH)
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not f: return FileAccess.get_open_error()
	f.store_string(md)
	f.flush()
	var error := f.get_error()
	f.close()
	if error == OK: error = DirAccess.rename_absolute(path + ".tmp", path)
	if error != OK: DirAccess.remove_absolute(path + ".tmp")
	return error

# ---------------- v8 API ----------------
func commit_entry(entry: Dictionary) -> Dictionary:
	if is_replay_mode(): return _fail(ERR_LOCKED)
	if state == null: return _fail(ERR_UNAVAILABLE)
	var slot := _active_slot()
	var res: Dictionary = state.commit_entry(slot, entry)
	if res.get("ok", false):
		var bus := _bus()
		if bus != null and bus.has_method("publish_entry_recorded"):
			bus.publish_entry_recorded(slot, int(res.get("state_epoch", 0)), entry)
	return res

func delete_memory(entry_id: String) -> Dictionary:
	if is_replay_mode(): return _fail(ERR_LOCKED)
	if state == null: return _fail(ERR_UNAVAILABLE)
	var res: Dictionary = state.delete_memory(_active_slot(), entry_id)
	if res.get("ok", false):
		var bus := _bus()
		if bus != null and bus.has_method("publish_entry_hard_deleted"):
			bus.publish_entry_hard_deleted(entry_id, int(res.get("state_epoch", 0)), res.get("affected_props", []))
	return res

func set_prop_state(prop_id: String, quadrant: String, state_name: String, bound_entry_id: String) -> Dictionary:
	if is_replay_mode(): return _fail(ERR_LOCKED)
	if state == null: return _fail(ERR_UNAVAILABLE)
	var res: Dictionary = state.set_prop_state(_active_slot(), prop_id, state_name, bound_entry_id)
	if res.get("ok", false):
		var bus := _bus()
		if bus != null and bus.has_method("publish_prop_state"):
			bus.publish_prop_state(prop_id, quadrant, state_name, bound_entry_id)
	return res

func enter_chapter_replay(slot_id: String) -> void:
	_replay_slot = slot_id
	_replay_snapshot = {}
	if state != null and state.has_method("clone_readonly_snapshot"):
		_replay_snapshot = state.clone_readonly_snapshot(slot_id)

func exit_chapter_replay() -> void:
	_replay_slot = ""
	_replay_snapshot = {}

func is_replay_mode() -> bool:
	return _replay_slot != ""

func get_replay_snapshot() -> Dictionary:
	return _replay_snapshot.duplicate(true)

func set_setting(key: String, value: Variant) -> Error:
	if settings == null: return ERR_UNAVAILABLE
	if is_replay_mode(): return ERR_LOCKED
	var error: Error = settings.set_setting(key, value)
	if error == OK:
		var bus := _bus()
		if bus != null and bus.has_method("publish_settings"):
			bus.publish_settings(settings.get_all())
	return error

func flush_and_clear() -> void:
	exit_chapter_replay()
	entries.clear()
	if codex != null and codex.has_method("save") and not memory_only: codex.save()
	if settings != null and settings.has_method("save") and not memory_only: settings.save()

func prepare_shutdown() -> void:
	flush_and_clear()
	var bus := _bus()
	if bus != null and bus.has_method("prepare_shutdown"): bus.prepare_shutdown()
