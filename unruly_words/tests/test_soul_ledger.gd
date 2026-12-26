extends SceneTree
## Run with an isolated user dir:
## XDG_DATA_HOME=/tmp/ul_ledger godot --headless --path . -s res://tests/test_soul_ledger.gd
var _fails := 0

func _check(ok: bool, msg: String) -> void:
	if ok: print("PASS ", msg)
	else:
		_fails += 1
		print("FAIL ", msg)

func _initialize() -> void:
	var S: Script = load("res://scripts/core/soul_ledger.gd")
	var n: Node = S.new()
	n.set("name", "SoulLedger")
	root.add_child(n)
	n._ready()  # SceneTree._initialize runs before deferred _ready; invoke explicitly for headless test
	_check(n.get("preview") == false and n.get("memory_only") == false, "disk mode by default")
	_check(str(n.get("MD_PATH")) == "user://soul.md", "MD_PATH")
	n.record_act(1, "旧", "新", "一 · 看见自己")
	n.record_act(2, "a", "b", "二 · 认出被爱")
	n.record_act(2, "c", "d", "二 · 认出被爱")
	var es: Array = n.get("entries")
	_check(es.size() == 2 and es[1].act == 2 and es[1].struck == "c" and es[1].kept == "d" and es[1].tag == "二 · 认出被爱", "entries upsert")
	var md := FileAccess.get_file_as_string("user://soul.md")
	_check(md.contains("认出被爱") and md.contains("~~c~~") and md.contains("**d**"), "md on disk")
	_check(not FileAccess.file_exists("user://soul.md.tmp"), "atomic")
	_check(n.remove_act(9) == ERR_DOES_NOT_EXIST, "remove missing")
	_check(n.remove_act(1) == OK and n.get("entries").size() == 1, "remove ok")
	_check(not FileAccess.get_file_as_string("user://soul.md").contains("看见自己"), "md updated after remove")
	# replay sandbox: no disk writes
	n.enter_chapter_replay("slot_1")
	_check(n.is_replay_mode(), "replay on")
	n.record_act(3, "x", "y", "三")
	_check(not FileAccess.get_file_as_string("user://soul.md").contains("三"), "replay does not write")
	_check(n.commit_entry({}).get("ok", true) == false, "replay blocks commit")
	n.exit_chapter_replay()
	_check(not n.is_replay_mode(), "replay off")
	n.reset_run()
	_check(n.get("entries").is_empty(), "reset_run")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://soul.md"))
	# preview mode
	var P: Node = S.new()
	P.set("preview", true)
	P.record_act(1, "a", "b", "t")
	_check(P.get("entries").size() == 1 and not FileAccess.file_exists("user://soul.md"), "preview no disk")
	P.free()
	# v8 commit_entry + delete_memory + set_prop_state integration against real StateLedgerDomain
	var cr: Dictionary = n.commit_entry({
		"entry_id": "e_int_01",
		"node_id": "LVL_01",
		"act": 0,
		"day": 1,
		"column": "self_care",
		"quadrant": "QUAD_DESK",
		"verb": "VERB_STRIKE",
		"kept_segments": ["先", "吃饭。"],
		"struck_segments": ["改完第七版，再"],
		"bound_prop_id": "prop_noodle_bowl",
		"delivery_state": "acted",
		"opt_in_reality": true,
	})
	_check(cr.get("ok", false) == true, "v8 commit_entry ok")
	var pr: Dictionary = n.set_prop_state("prop_noodle_bowl", "QUAD_DESK", "warm_double_egg", "e_int_01")
	_check(pr.get("ok", false) == true, "v8 set_prop_state ok")
	var dr: Dictionary = n.delete_memory("e_int_01")
	_check(dr.get("ok", false) == true and "prop_noodle_bowl" in dr.get("affected_props", []), "v8 delete_memory ok + prop rollback")
	_check(n.get("config") != null, "config registry loaded")
	# missing/invalid settings key rejected safely
	_check(n.set_setting("x", 1) == ERR_INVALID_PARAMETER, "set_setting rejects unknown key")
	_check(n.set_setting("font_scale", 1.2) == OK, "set_setting valid font_scale")
	n.prepare_shutdown()
	print("RESULT fails=", _fails)
	quit(1 if _fails > 0 else 0)
