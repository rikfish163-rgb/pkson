extends SceneTree

const _Meta := preload("res://scripts/domain/meta_codex_domain.gd")
const _Set := preload("res://scripts/domain/settings_domain.gd")
var fails := 0

func _check(c: bool, m: String) -> void:
	if not c:
		fails += 1
		print("FAIL: ", m)

func _init() -> void:
	var dir := "user://test_sandbox/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for n in ["meta_codex.json", "settings.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir + n))
	var m := _Meta.new(dir)
	_check(m.load() == OK, "meta load empty")
	_check(m.record_witnessed("pack_a", "v1", ["lamp", "door"]) == OK, "witness")
	_check(m.record_witnessed("pack_a", "v1", ["lamp"]) == OK, "witness dup")
	_check(m.record_witnessed("", "v1", []) == ERR_INVALID_PARAMETER, "empty pack")
	_check(m.record_run_completed("slot_1", "fin_x") == OK, "run")
	var m2 := _Meta.new(dir)
	_check(m2.load() == OK, "meta reload")
	var d: Dictionary = m2.get_data()
	_check(d["witnessed_life_packs"] == ["pack_a"], "packs dedup")
	_check(d["witnessed_variants"].size() == 2, "variants")
	_check(not FileAccess.file_exists(dir + "meta_codex.json.tmp"), "no tmp left")
	_check(not "raw_text" in JSON.stringify(d), "no raw text")
	var s := _Set.new(dir)
	_check(s.load() == OK, "set load")
	_check(s.get_font_scale() == 1.0, "default scale")
	_check(s.set_setting("font_scale", 1.2) == OK, "scale 1.2")
	_check(s.set_setting("font_scale", 1.5) == ERR_INVALID_PARAMETER, "bad scale")
	_check(s.set_setting("bogus", true) == ERR_INVALID_PARAMETER, "unknown key")
	_check(s.set_setting("reduced_motion", "yes") == ERR_INVALID_PARAMETER, "bad type")
	_check(s.set_setting("master_vol_db", -500.0) == ERR_INVALID_PARAMETER, "bad db")
	_check(s.set_setting("do_not_prompt_reconcile", true) == OK, "reconcile")
	_check(s.get_font_scale() == 1.2, "scale kept after reject")
	var s2 := _Set.new(dir)
	_check(s2.load() == OK, "set reload")
	_check(s2.get_font_scale() == 1.2 and s2.is_reconcile_blocked(), "persisted")
	var mem := _Set.new(dir, true)
	mem.set_setting("high_contrast", true)
	_check(mem.get_setting("high_contrast") == true, "memory only")
	print("RESULT: ", "PASS" if fails == 0 else "FAIL(%d)" % fails)
	quit(1 if fails > 0 else 0)
