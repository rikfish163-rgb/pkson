extends SceneTree

## Headless logic verification for 《留一颗给明早》（Prototype D）dual-track state machine.
## Verifies initial state, restrained SAVED_RADIANT path, SAVED_WARMTH path,
## obsessive full-strike BURNOUT path, and optional 3D sibling contract checks.

const SCENE_PATH: String = "res://scenes/prototype_d/save_heart_for_tomorrow.tscn"
const MAIN_SCRIPT: GDScript = preload("res://scripts/prototype_d/prototype_d_main.gd")

var _passed: int = 0
var _failed: int = 0
var _skipped: int = 0


func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: ", label)


func _skip(label: String) -> void:
	_skipped += 1
	print("SKIP: ", label)


func _initialize() -> void:
	await process_frame
	var packed_res: Resource = ResourceLoader.load(SCENE_PATH)
	_assert_true(packed_res is PackedScene, "save_heart_for_tomorrow.tscn loads as PackedScene")
	if not (packed_res is PackedScene):
		print("PROTOTYPE_D_LOGIC passed=%d failed=%d skipped=%d" % [_passed, _failed, _skipped])
		quit(1)
		return

	var main: Node3D = (packed_res as PackedScene).instantiate() as Node3D
	_assert_true(main != null and main.get_script() == MAIN_SCRIPT, "PrototypeDMain instantiates cleanly")
	if main == null or main.get_script() != MAIN_SCRIPT:
		print("PROTOTYPE_D_LOGIC passed=%d failed=%d skipped=%d" % [_passed, _failed, _skipped])
		quit(1)
		return

	root.add_child(main)
	await process_frame

	_test_initial_state(main)
	_test_restrained_radiant_path(main)
	_test_obsessive_burnout_path(main)
	_test_warmth_path(main)
	_test_optional_siblings(main)

	main.call("prepare_shutdown")
	main.queue_free()
	await process_frame
	await process_frame
	print("PROTOTYPE_D_LOGIC passed=%d failed=%d skipped=%d" % [_passed, _failed, _skipped])
	quit(1 if _failed > 0 else 0)


func _test_initial_state(main: Node3D) -> void:
	var s: Dictionary = main.call("get_state_summary") as Dictionary
	_assert_true(int(s["night_energy"]) == 42, "initial night_energy == 42")
	_assert_true(int(s["love_level"]) == 0, "initial love_level == 0")
	_assert_true(float(s["love_growth"]) <= 0.75, "initial love_growth <= 0.75")
	_assert_true(String(s["ending"]) == "", "initial ending is empty")
	_assert_true(String(s["phase"]) == "night", "initial phase is night")


func _test_restrained_radiant_path(main: Node3D) -> void:
	main.call("reset_run")
	var g0: float = float(main.get("love_growth"))

	main.call("force_complete_strike", &"strike_food")
	var s1: Dictionary = main.call("get_state_summary") as Dictionary
	_assert_true(int(s1["night_energy"]) == 32, "after strike_food energy == 32")
	_assert_true(int(s1["love_level"]) == 1, "after strike_food love_level == 1")
	_assert_true(float(s1["love_growth"]) > g0, "love_growth strictly increases after strike_food")
	var g1: float = float(s1["love_growth"])

	main.call("force_complete_strike", &"strike_lamp")
	var s2: Dictionary = main.call("get_state_summary") as Dictionary
	_assert_true(int(s2["night_energy"]) == 22, "after strike_lamp energy == 22")
	_assert_true(int(s2["love_level"]) == 2, "after strike_lamp love_level == 2")
	_assert_true(float(s2["love_growth"]) > g1, "love_growth strictly increases after strike_lamp")
	_assert_true(is_equal_approx(float(s2["love_growth"]), 1.04), "after 2 care strikes love_growth == 1.04")
	var g2: float = float(s2["love_growth"])

	main.call("force_complete_wedge")
	var s3: Dictionary = main.call("get_state_summary") as Dictionary
	_assert_true(int(s3["night_energy"]) == 16, "after wedge_tomorrow energy == 16")
	_assert_true(bool(s3["wedge_completed"]), "wedge_completed is true")
	_assert_true(int(s3["love_level"]) == 3, "after wedge love_level == 3")
	_assert_true(float(s3["love_growth"]) > g2, "love_growth strictly increases after wedge")
	var g3: float = float(s3["love_growth"])

	var end_res: Dictionary = main.call("force_seal_tomorrow") as Dictionary
	_assert_true(String(end_res["ending"]) == "SAVED_RADIANT", "restrained path yields SAVED_RADIANT")
	_assert_true(String(end_res["day_phase"]) == "morning_radiant", "radiant ending sets morning_radiant")
	_assert_true(int(end_res["saved_energy"]) == 16, "radiant ending saves 16 energy")
	_assert_true(int(end_res["love_level"]) == 4, "radiant ending love_level == 4")
	_assert_true(float(end_res["love_growth"]) > g3, "love_growth strictly increases on radiant seal")
	_assert_true(float(end_res["love_growth"]) >= 1.25, "radiant ending love_growth >= 1.25")
	var end_card: Control = main.call("get_ending_card") as Control
	_assert_true(end_card != null and end_card.visible, "ending card shown on seal")


func _test_obsessive_burnout_path(main: Node3D) -> void:
	main.call("reset_run")
	main.call("force_complete_strike", &"strike_food")
	main.call("force_complete_strike", &"strike_lamp")
	main.call("force_complete_strike", &"strike_phone")
	var before_trap: Dictionary = main.call("get_state_summary") as Dictionary
	_assert_true(int(before_trap["night_energy"]) == 10, "after 3 care strikes energy == 10")
	_assert_true(String(before_trap["hint"]).contains("14"), "low energy warning references 14")

	var trap_level: int = int(before_trap["love_level"])
	var trap_growth: float = float(before_trap["love_growth"])
	main.call("force_complete_strike", &"strike_trap")
	var after_trap: Dictionary = main.call("get_state_summary") as Dictionary
	_assert_true(int(after_trap["night_energy"]) == 0, "strike_trap drains remaining energy to 0")
	_assert_true(int(after_trap["love_level"]) == trap_level, "strike_trap does not grow love_level")
	_assert_true(is_equal_approx(float(after_trap["love_growth"]), trap_growth), "strike_trap does not grow love_growth")

	main.call("force_complete_wedge")
	var end_res: Dictionary = main.call("force_seal_tomorrow") as Dictionary
	_assert_true(String(end_res["ending"]) == "BURNOUT", "all-strike path yields BURNOUT")
	_assert_true(String(end_res["day_phase"]) == "morning_burnout", "burnout sets morning_burnout")
	_assert_true(int(end_res["love_level"]) == 0, "burnout resets love_level to 0")
	_assert_true(float(end_res["love_growth"]) <= 0.72, "burnout love_growth <= 0.72")
	_assert_true(int(end_res["saved_energy"]) == 0, "burnout saves 0 energy")


func _test_warmth_path(main: Node3D) -> void:
	main.call("reset_run")
	main.call("force_complete_strike", &"strike_food")
	main.call("force_complete_wedge")
	var end_res: Dictionary = main.call("force_seal_tomorrow") as Dictionary
	_assert_true(String(end_res["ending"]) == "SAVED_WARMTH", "1-care + wedge path yields SAVED_WARMTH")
	_assert_true(String(end_res["day_phase"]) == "morning_warm", "warm ending sets morning_warm")
	_assert_true(int(end_res["saved_energy"]) == 26, "warm ending saves 26 energy")
	_assert_true(float(end_res["love_growth"]) >= 1.25, "warm ending love_growth >= 1.25")


func _test_optional_siblings(main: Node3D) -> void:
	var w: Node3D = main.call("get_world") as Node3D
	var b: Node3D = main.call("get_board") as Node3D
	var c: Node3D = main.call("get_cursor") as Node3D
	if w == null or b == null or c == null:
		_skip("sibling 3D scripts not merged in this worktree yet (world=%s board=%s cursor=%s)" % [
			str(w != null), str(b != null), str(c != null),
		])
		return

	main.call("reset_run")
	_assert_true(w.has_method("get_camera") and w.call("get_camera") is Camera3D, "DeskWorld3D provides Camera3D")
	_assert_true(b.has_method("is_wedge_completed") and not bool(b.call("is_wedge_completed")), "WordPuzzleBoard3D resets wedge")
	_assert_true(c.has_method("get_love_growth") and float(c.call("get_love_growth")) <= 0.75, "HeartResourceCursor3D starts small")

	main.call("force_complete_strike", &"strike_food")
	main.call("force_complete_strike", &"strike_lamp")
	main.call("force_complete_wedge")
	main.call("force_seal_tomorrow")
	_assert_true(bool(b.call("is_wedge_completed")), "WordPuzzleBoard3D wedge completed after flow")
	_assert_true(float(c.call("get_love_growth")) >= 1.25, "HeartResourceCursor3D grew after radiant seal")
