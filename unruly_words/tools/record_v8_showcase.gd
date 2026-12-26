extends Node
## Frame-accurate RTX 3070 live gameplay showcase recorder for res://scenes/main_v8.tscn.
## Run with: godot --write-movie /tmp/v8_showcase.avi --fixed-fps 30 --audio-driver Dummy --path ... res://tools/record_v8_showcase.tscn

var app: Node = null


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(1280, 720))
	var sl: Node = get_node_or_null("/root/SoulLedger")
	if sl != null:
		if "memory_only" in sl: sl.set("memory_only", true)
		if "preview" in sl: sl.set("preview", true)
		if "state" in sl and sl.get("state") != null and sl.get("state").has_method("reset_slot"):
			sl.get("state").call("reset_slot", "slot_1", "v1_full")
	var packed: Resource = load("res://scenes/main_v8.tscn")
	app = (packed as PackedScene).instantiate()
	app.set("auto_parse_cli", false)
	add_child(app)
	call_deferred("_run_choreography")


func _wait(frames: int) -> void:
	for _i in range(frames):
		await get_tree().process_frame


func _glide_cursor(from_pt: Vector2, to_pt: Vector2, frames: int, pressed: bool = false) -> void:
	if pressed:
		app.call("_handle_desk_pointer_down", from_pt, false)
	for i in range(1, frames + 1):
		var t: float = float(i) / float(maxi(frames, 1))
		var eased: float = t * t * (3.0 - 2.0 * t)
		app.call("_handle_desk_pointer_move", from_pt.lerp(to_pt, eased))
		await get_tree().process_frame
	if pressed:
		app.call("_handle_desk_pointer_up", to_pt, false)


func _run_choreography() -> void:
	# Beat 1 (0:00-0:05.5): Full-bleed Indie Title Screen with living lamp glow & dust motes
	await _wait(165)

	# Beat 2 (0:05.5-0:10.5): Click "开始故事" -> Onboarding Sticky Notes
	app.call("_on_start_full_story", "slot_1")
	await _wait(45)
	var ob: Node = app.get("onboarding_ui")
	if ob != null and ob.has_method("select_note"):
		ob.call("select_note", "L2", 0)
	await _wait(105)

	# Beat 3 (0:10.5-0:24.5): Day 1 LVL_01 Real 3D Letterpress Strike + Insert + 3D Enter Key Slam
	app.call("_on_onboarding_completed", {"life_pack": "L2", "conflict_arc": "D", "pronoun": "TA"})
	await _wait(65)
	var wb: Node = app.get("word_board")
	var cam: Camera3D = app.get("camera_rig").call("get_camera") as Camera3D
	var tok_c: Vector2 = wb.call("get_token_center_xz", 1) as Vector2
	var p_left: Vector2 = cam.unproject_position(Vector3(tok_c.x - 0.22, 0.045, tok_c.y))
	var p_right: Vector2 = cam.unproject_position(Vector3(tok_c.x + 0.22, 0.045, tok_c.y))
	var p_hover: Vector2 = cam.unproject_position(Vector3(tok_c.x - 0.28, 0.045, tok_c.y + 0.14))
	# Glide hover to start of middle block
	await _glide_cursor(p_hover, p_left, 24, false)
	await _wait(12)
	# Live 3D strike across "改完第七版，再"
	await _glide_cursor(p_left, p_right, 34, true)
	await _wait(40)
	# Splice warm cotton insert chip "+ 热好面再"
	app.call("_on_stage_insert_chip_toggled", "热好面再")
	await _wait(42)
	# Briefly peek at compact desktop evidence slip
	app.call("_on_stage_inspect_evidence")
	await _wait(50)
	# Glide cursor to 3D Big Red Enter Key & slam it!
	var enter_screen: Vector2 = cam.unproject_position(Vector3(1.18, 0.045, 0.08))
	await _glide_cursor(p_right, enter_screen, 26, false)
	app.call("_handle_desk_pointer_down", enter_screen, false)
	await _wait(4)
	app.call("_handle_desk_pointer_up", enter_screen, false)
	await _wait(95)

	# Beat 4 (0:24.5-0:33.5): INT_01 Rain Window Interlude & Live 3D Mirror Fog Wipe
	app.call("_on_stage_advance_next")
	await _wait(50)
	app.call("_on_stage_ritual_hold_changed", "ritual_window_wipe", true)
	for step_i in range(42):
		var a: float = float(step_i) * 0.24
		var uv := Vector2(0.48 + cos(a) * 0.19, 0.48 + sin(a) * 0.15)
		app.get("room_quadrants").call("wipe_mirror", uv, 0.15)
		await get_tree().process_frame
	app.call("_on_stage_ritual_hold_changed", "ritual_window_wipe", false)
	await _wait(75)

	# Beat 5 (0:33.5-0:44.5): Act 2 LVL_08 Golden Second Pen ("第二支笔") + Day 1 Hot Noodles on Desk!
	app.call("load_story_node", "LVL_08")
	await _wait(45)
	var cur: Node = app.get("cursor_controller")
	for step_j in range(50):
		if cur != null and cur.has_method("step_second_pen"):
			cur.call("step_second_pen", 0.033)
		await get_tree().process_frame
	await _wait(120)

	# Beat 6 (0:44.5-0:53.5): Open Live Journal Drawer -> Entries Tab -> Soul.md Raw Page -> Close
	app.call("open_journal_drawer")
	await _wait(110)
	var jd: Node = app.get("journal_drawer_ui")
	if jd != null and jd.has_method("select_tab"):
		jd.call("select_tab", 1)
	await _wait(80)
	if jd != null and jd.has_method("select_tab"):
		jd.call("select_tab", 0)
	app.call("close_journal_drawer")
	await _wait(30)

	# Beat 7 (0:53.5-1:03.5): Finale Morning Postcard + Co-Play Pass-Phone Wax Seal!
	app.call("open_finale_receipt", {"ending_variant": "SELF_CARE_DAWN"}, false)
	await _wait(135)
	var fr: Node = app.get("finale_receipt_ui")
	if fr != null and fr.has_method("enter_pass_phone_mode"):
		fr.call("enter_pass_phone_mode")
	await _wait(120)

	# Beat 8 (1:03.5-1:07): Return to Title Screen for calm outro
	app.call("show_title_screen")
	await _wait(90)
	get_tree().quit(0)
