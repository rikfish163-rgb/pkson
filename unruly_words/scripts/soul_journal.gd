extends Node
## The three completed chapters are the only saved data. The short story is ephemeral.
const MD_PATH := "user://soul.md"
var entries: Array[Dictionary] = []
var preview := false

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	preview = "--smoke-test" in args or "--capture-shots" in args or "--rehearse" in args

func reset_run() -> void:
	entries.clear()

func record_act(act_index: int, struck_text: String, kept_text: String, tag: String) -> void:
	var item := {"act":act_index, "tag":tag, "struck":struck_text, "kept":kept_text}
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
	if preview: return OK
	var md := "# 字不听话\n\n"
	for e in rows:
		md += "## %s\n- ~~%s~~\n- **%s**\n\n" % [e.tag, e.struck, e.kept]
	var path := ProjectSettings.globalize_path(MD_PATH)
	var f := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not f: return FileAccess.get_open_error()
	f.store_string(md)
	f.flush()
	var error := f.get_error()
	f.close()
	if error == OK: error = DirAccess.rename_absolute(path+".tmp",path)
	if error != OK: DirAccess.remove_absolute(path+".tmp")
	return error
