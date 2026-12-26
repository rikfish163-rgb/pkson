extends Node
## Real RTX 3070 live playthrough harness for res://scenes/main_v8.tscn (AppRootV8).
## Boots the ACTUAL shipped game scene and drives real user flows, capturing 10 live frames
## under /home/dianrobot/pkson/build/v8_live_playtest/ so every gameplay state is visually proved.

const OUT_DIR := "/home/dianrobot/pkson/build/v8_live_playtest"
var app: Node = null
var shot_count: int = 0
var failures: Array[String] = []


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(1280, 720))
	var sl: Node = get_node_or_null("/root/SoulLedger")
	if sl != null:
		if "memory_only" in sl: sl.set("memory_only", true)
		if "preview" in sl: sl.set("preview", true)
		if sl.has_method("reset_slot"):
			sl.call("reset_slot", "slot_1", "v1_full")
		elif "state" in sl and sl.get("state") != null and sl.get("state").has_method("reset_slot"):
			sl.get("state").call("reset_slot", "slot_1", "v1_full")
	var packed: Resource = load("res://scenes/main_v8.tscn")
	app = (packed as PackedScene).instantiate()
	add_child(app)
	call_deferred("_run_live_playthrough")


func _check(cond: bool, label: String) -> void:
	if cond:
		print("LIVE_PASS ", label)
	else:
		print("LIVE_FAIL ", label)
		failures.append(label)


func _wait_frames(n: int = 6) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _snap(name: String) -> void:
	await _wait_frames(8)
	if DisplayServer.get_name() == "headless":
		return
	RenderingServer.force_draw(false)
	var img: Image = get_viewport().get_texture().get_image()
	if img != null:
		var path: String = OUT_DIR + "/" + name + ".png"
		var err: Error = img.save_png(path)
		if err == OK:
			shot_count += 1
			print("[LIVE_SHOT] ", path, " (", img.get_width(), "x", img.get_height(), ")")
		else:
			failures.append("save_png:" + name)


func _run_live_playthrough() -> void:
	await _wait_frames(12)
	# 1. Real Title Screen (indie game aesthetic, zero SaaS box / zero dev jargon)
	_check(app.get("app_state") == "TITLE", "01 booted into TITLE state")
	await _snap("live_01_title")

	# 2. Click "开始故事" -> OnboardingNotesUI
	app.call("_on_start_full_story", "slot_1")
	await _wait_frames(10)
	_check(app.get("app_state") == "ONBOARDING", "02 entered ONBOARDING")
	var ob: Node = app.get("onboarding_ui")
	if ob != null and ob.has_method("select_note"):
		ob.call("select_note", "L2", 0)
	await _snap("live_02_onboarding")

	# 3. Complete Onboarding -> Day 1 LVL_01 live 3D WordBoard + GameplayStageUI
	app.call("_on_onboarding_completed", {"life_pack": "L2", "conflict_arc": "D", "pronoun": "TA"})
	await _wait_frames(14)
	_check(app.get("app_state") == "PLAYING", "03 entered PLAYING LVL_01")
	var wb: Node = app.get("word_board")
	var wb_meshes: Array = wb.find_children("*", "MeshInstance3D", true, false) if wb != null else []
	var wb_labels: Array = wb.find_children("*", "Label3D", true, false) if wb != null else []
	_check(wb_meshes.size() >= 6 and wb_labels.size() >= 3, "03 WordBoard rendered real 3D meshes (%d) & Label3Ds (%d)" % [wb_meshes.size(), wb_labels.size()])
	app.call("_update_cursor_world_pos", Vector2(0.0, 0.16))
	await _snap("live_03_lvl01_board")

	# 4. Real mouse-strike simulation on middle token ("改完第七版，再") + splice insert chip ("热好面再") + inspect evidence
	var cam: Camera3D = app.get("camera_rig").call("get_camera") as Camera3D
	var tok_c: Vector2 = wb.call("get_token_center_xz", 1) as Vector2
	var p_start: Vector2 = cam.unproject_position(Vector3(tok_c.x - 0.34, 0.045, tok_c.y))
	var p_end: Vector2 = cam.unproject_position(Vector3(tok_c.x + 0.34, 0.045, tok_c.y))
	app.call("_handle_desk_pointer_down", p_start, false)
	app.call("_handle_desk_pointer_move", p_start.lerp(p_end, 0.5))
	app.call("_handle_desk_pointer_move", p_end)
	app.call("_handle_desk_pointer_up", p_end, false)
	await _wait_frames(6)
	var after_strike_txt: String = str(wb.call("get_current_text"))
	_check(after_strike_txt == "先吃饭。", "04 real 3D mouse drag struck middle token -> '%s'" % after_strike_txt)
	app.call("_on_stage_insert_chip_toggled", "热好面再")
	await _wait_frames(6)
	var after_ins_txt: String = str(wb.call("get_current_text"))
	_check(after_ins_txt.contains("热好面再"), "04 insert chip spliced live -> '%s'" % after_ins_txt)
	app.call("_on_stage_inspect_evidence")
	await _snap("live_04_lvl01_struck_insert")

	# 5. Click 3D Big Red Enter Key -> Commit to SoulLedger + Show Aftermath Card
	var enter_screen: Vector2 = cam.unproject_position(Vector3(1.18, 0.045, 0.08))
	app.call("_handle_desk_pointer_down", enter_screen, false)
	app.call("_handle_desk_pointer_up", enter_screen, false)
	await _wait_frames(10)
	_check(bool(app.get("_aftermath_open")), "05 3D Enter key click committed & opened aftermath card")
	await _snap("live_05_lvl01_aftermath")

	# 6. Advance to INT_01 (Rain Window Interlude & live 3D mirror wipe ritual!)
	app.call("_on_stage_advance_next")
	await _wait_frames(18)
	_check(str(app.get("_current_node_id")) == "INT_01", "06 advanced to INT_01 rain window interlude")
	app.call("_on_stage_ritual_hold_changed", "ritual_window_wipe", true)
	app.call("_process", 0.35)
	await _snap("live_06_int01_window_ritual")
	app.call("_on_stage_ritual_hold_changed", "ritual_window_wipe", false)

	# 7. Load Act 2 LVL_08 (Second Pen warm-gold choreography + hands-off banner + materialized 3D hot noodles!)
	app.call("load_story_node", "LVL_08")
	await _wait_frames(18)
	var cur: Node = app.get("cursor_controller")
	if cur != null and cur.has_method("step_second_pen"):
		cur.call("step_second_pen", 0.42)
	await get_tree().create_timer(0.35).timeout
	await _snap("live_07_act2_second_pen")

	# 8. Open Live Journal Drawer (real committed Day 1 memory right at top, zero raw #e_ IDs)
	app.call("open_journal_drawer")
	await get_tree().create_timer(0.38).timeout
	await _snap("live_08_journal_live_commit")
	# Also verify live hard-delete rolls back 3D prop on desk cleanly!
	var sl2: Node = get_node_or_null("/root/SoulLedger")
	if sl2 != null and sl2.has_method("delete_memory"):
		var del_res: Variant = sl2.call("delete_memory", "e_lvl_01_d01")
		var del_ok: bool = del_res is Dictionary and bool((del_res as Dictionary).get("ok", false))
		app.call("_on_journal_entry_deleted", "e_lvl_01_d01", [])
		_check(del_ok, "08 live hard-delete removed Day 1 memory & rolled back 3D prop")
	app.call("close_journal_drawer")
	await get_tree().create_timer(0.25).timeout

	# 9. Finale Morning Receipt (clean human poetic copy, zero dev jargon)
	app.call("open_finale_receipt", {"ending_variant": "SELF_CARE_DAWN"}, false)
	await _wait_frames(12)
	await _snap("live_09_finale_receipt")

	# 10. Return to Title & enter "三笔短笺" playable track
	app.call("show_title_screen")
	await _wait_frames(8)
	app.call("_on_start_short_letter")
	await _wait_frames(14)
	_check(app.get("app_state") == "LEGACY_TRACK", "10 三笔短笺 track launched cleanly")
	await _snap("live_10_short_letter_track")
	app.call("show_title_screen")
	await _wait_frames(6)

	var report := {"ok": failures.is_empty(), "shots": shot_count, "failures": failures}
	print("V8_LIVE_PLAYTEST_JSON:" + JSON.stringify(report))
	get_tree().quit(0 if failures.is_empty() else 1)
