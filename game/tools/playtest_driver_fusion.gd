extends SceneTree

## REAL-INPUT GPU Playtest Driver for COMPLETE 5-Act Soft-Anchored Fusion (Gate G3).
## Strictly injects real InputEventMouseMotion / InputEventMouseButton via
## Input.parse_input_event() — ZERO force_complete_* or state cheat calls!

var _out_dir: String = ""
var _frames_dir: String = ""
var _record_frames: bool = false
var _frame_counter: int = 0
var _total_input_events: int = 0
var _max_audio_peak_db: float = -120.0
var _start_usec: int = 0
var _main_node: Node = null
var _director: FusionActDirector = null
var _last_mouse_pos: Vector2 = Vector2(640.0, 360.0)
var _persona_results: Dictionary = {
	"thoughtful": false,
	"random_clicker_did_not_win": false,
	"early_release_cancelled": false,
	"symptom_regen_observed": false,
}


func _init() -> void:
	_parse_args()
	_start_usec = Time.get_ticks_usec()
	_run.call_deferred()


func _parse_args() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for a: String in args:
		if a.begins_with("--out-dir="):
			_out_dir = a.substr(len("--out-dir="))
		elif a == "--no-video":
			_record_frames = false
	if _out_dir.is_empty():
		_out_dir = ProjectSettings.globalize_path("res://../build/swarm_v3/playtest_out")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_frames_dir = _out_dir.path_join("frames")
	if not args.has("--no-video"):
		_record_frames = true
		DirAccess.make_dir_recursive_absolute(_frames_dir)


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		printerr("PLAYTEST_FAIL: cannot load res://scenes/main.tscn")
		quit(2)
		return
	_main_node = packed.instantiate()
	root.add_child(_main_node)
	await _wait_frames(18)

	_director = _main_node.call("get_fusion_director") as FusionActDirector
	if _director == null:
		printerr("PLAYTEST_FAIL: missing FusionActDirector on main.tscn")
		quit(2)
		return

	var vbar: Node = _main_node.get_node_or_null("CinemaHUD/WeChatVoiceBar")
	var title_vbar_vis: bool = (vbar != null and vbar is CanvasItem and (vbar as CanvasItem).visible)
	print("DEBUG_TITLE_VOICE_BAR_VISIBLE=" + str(title_vbar_vis))

	# === ACT 0: Title Screen ===
	await _record_wait(14)
	_save_shot("01_title_warm_window.png")

	var enter_btn: Button = _find_button_by_text(root, "进入")
	if enter_btn == null:
		printerr("PLAYTEST_FAIL: missing Enter button")
		quit(2)
		return
	await _click_at(enter_btn.get_global_rect().get_center())
	if not await _wait_for_act("act1", 60):
		quit(2)
		return
	await _record_wait(16)

	# === ACT 1: Rain Commute / Store (Logical Subtraction STRIKE x2) ===
	var act1_cards: Array[Control] = _director.get_active_cards()
	if not await _perform_strike_strip(act1_cards[0] as FusionWordCard, "strike_umbrella"):
		printerr("PLAYTEST_FAIL: strike_umbrella failed")
		quit(2)
		return
	await _record_wait(10)
	if not await _perform_strike_strip(act1_cards[1] as FusionWordCard, ""):
		printerr("PLAYTEST_FAIL: strike_meal failed")
		quit(2)
		return
	_save_shot("02_act1_warm_meal.png")
	await _wait_for_act("act2", 140)
	await _record_wait(14)

	# === ACT 2: Night Desk (Anxious Phone STRIKE + Elastic WEDGE) ===
	var act2_cards: Array[Control] = _director.get_active_cards()
	var phone_card: FusionWordCard = act2_cards[0] as FusionWordCard
	var wedge_card: FusionSpecialCards.WedgeCard = act2_cards[1] as FusionSpecialCards.WedgeCard
	if not await _perform_strike_strip(phone_card, ""):
		printerr("PLAYTEST_FAIL: act2_strike_phone failed")
		quit(2)
		return
	await _record_wait(8)
	if not await _perform_wedge_strip(wedge_card, "wedge_tomorrow"):
		printerr("PLAYTEST_FAIL: act2_wedge_tomorrow failed")
		quit(2)
		return
	_save_shot("03_act2_night_desk_wedge.png")
	await _wait_for_act("act3", 180)
	await _record_wait(14)

	# === ACT 3: Outage Hallway (Warm Light STRIKE + Shy-Fleeing REORDER) ===
	var act3_cards: Array[Control] = _director.get_active_cards()
	if act3_cards.size() >= 2:
		if not await _perform_strike_strip(act3_cards[0] as FusionWordCard, ""):
			printerr("PLAYTEST_FAIL: act3_strike_warm_light failed")
			quit(2)
			return
		await _record_wait(8)
		var reorder_card: FusionSpecialCards.ReorderCard = act3_cards[1] as FusionSpecialCards.ReorderCard
		if not await _perform_reorder_strip(reorder_card, "reorder_kindness"):
			printerr("PLAYTEST_FAIL: act3_reorder_kindness failed")
			quit(2)
			return
	else:
		var reorder_card_fb: FusionSpecialCards.ReorderCard = act3_cards[0] as FusionSpecialCards.ReorderCard
		if not await _perform_reorder_strip(reorder_card_fb, "reorder_kindness"):
			printerr("PLAYTEST_FAIL: act3_reorder_kindness failed")
			quit(2)
			return
	_save_shot("04_act3_hallway_reorder.png")
	await _wait_for_act("act4", 180)
	await _record_wait(14)

	# === ACT 4: Dusk Doorway (Symptom Regen Probe + Root HOLD_CUT + Boundary Pill) ===
	var hold_card: FusionSpecialCards.HoldCutCard = _director.get_active_cards()[0] as FusionSpecialCards.HoldCutCard
	# First click the symptom and wait for genuine 1.4s regeneration!
	await _click_at(hold_card.get_symptom_center_screen())
	var regen_guard: int = 0
	while not hold_card.has_regrown_once() and regen_guard < 160:
		await process_frame
		_sample_audio_and_maybe_record(regen_guard)
		regen_guard += 1
	_persona_results["symptom_regen_observed"] = hold_card.has_regrown_once() and not hold_card.is_completed()
	if not await _perform_hold_cut(hold_card):
		printerr("PLAYTEST_FAIL: act4_hold_cut failed")
		quit(2)
		return
	await _record_wait(10)
	_save_shot("04b_act4_dusk_hold_cut.png")
	var b_btn: Button = _director.get_boundary_lock_button()
	if b_btn == null or not b_btn.visible:
		printerr("PLAYTEST_FAIL: act4 boundary pill missing")
		quit(2)
		return
	await _click_at(b_btn.get_global_rect().get_center())
	await _wait_for_act("act5", 120)
	await _record_wait(20)

	# === ACT 5: Morning Open Window (Second Pen Replay + 54-Heart WAX_SEAL + Keepsake Postcard) ===
	var wax_card: FusionSpecialCards.WaxSealCard = _director.get_active_cards()[0] as FusionSpecialCards.WaxSealCard
	if not await _perform_wax_seal_strip(wax_card, "wax_seal_morning"):
		printerr("PLAYTEST_FAIL: act5_wax_seal failed")
		quit(2)
		return
	var guard_pk: int = 0
	while not _director.is_keepsake_visible() and guard_pk < 180:
		await process_frame
		_sample_audio_and_maybe_record(guard_pk)
		guard_pk += 1
	await _record_wait(16)
	_save_shot("05_act5_morning_keepsake.png")

	var snap_a: Dictionary = _director.get_telemetry_snapshot()
	_persona_results["thoughtful"] = (
		int(snap_a.get("acts_visited_count", 0)) >= 5
		and int(snap_a.get("meaningful_interactions", 0)) >= 7
		and int(snap_a.get("distinct_verbs", 0)) == 5
		and int(snap_a.get("cursor_hearts_end", 0)) == 54
		and _director.is_keepsake_visible()
	)

	# === Restart via real button click ===
	var restart_btn: Button = _director.get_restart_button()
	if restart_btn == null or not restart_btn.visible:
		printerr("PLAYTEST_FAIL: Restart button missing on Keepsake Postcard")
		quit(2)
		return
	await _click_at(restart_btn.get_global_rect().get_center())
	await _wait_for_act("act1", 40)

	# === Persona B: Random Clicker Probe ===
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261227
	for _i: int in range(20):
		await _click_at(Vector2(rng.randf_range(60.0, 1220.0), rng.randf_range(60.0, 660.0)))
	var snap_b: Dictionary = _director.get_telemetry_snapshot()
	_persona_results["random_clicker_did_not_win"] = (
		int(snap_b.get("meaningful_interactions", 0)) == 0
		and String(snap_b.get("current_act_id", "")) == "act1"
	)

	# === Persona C: Short-Drag Reversible Probe ===
	var retry_card: FusionWordCard = _director.get_active_cards()[0] as FusionWordCard
	var ep: Dictionary = retry_card.get_strike_drag_endpoints_screen()
	var p0: Vector2 = ep["start"] as Vector2
	var p_short: Vector2 = p0.lerp(ep["end"] as Vector2, 0.22)
	await _move_mouse_smooth(p0, 5)
	_send_mouse_button(p0, true)
	await _move_mouse_smooth(p_short, 6)
	_send_mouse_button(p_short, false)
	await _wait_frames(6)
	_persona_results["early_release_cancelled"] = not retry_card.is_completed()

	var elapsed_sec: float = float(Time.get_ticks_usec() - _start_usec) / 1000000.0
	var telemetry: Dictionary = {
		"input_mode": "real_events",
		"adapter": OS.get_name() + " / " + RenderingServer.get_video_adapter_name(),
		"duration_sec": snappedf(elapsed_sec, 0.01),
		"total_input_events": _total_input_events,
		"recorded_frames": _frame_counter,
		"audio_peak_db": snappedf(_max_audio_peak_db, 0.01),
		"title_voice_bar_visible": title_vbar_vis,
		"acts_visited": snap_a.get("acts_visited", []),
		"acts_visited_count": int(snap_a.get("acts_visited_count", 0)),
		"watercolor_plates_rendered": int(snap_a.get("watercolor_plates_rendered", 0)),
		"plates": snap_a.get("plates", []),
		"meaningful_interactions": int(snap_a.get("meaningful_interactions", 0)),
		"distinct_verbs": int(snap_a.get("distinct_verbs", 0)),
		"verbs_used": snap_a.get("verbs_used", []),
		"cursor_hearts_start": int(snap_a.get("cursor_hearts_start", 20)),
		"cursor_hearts_end": int(snap_a.get("cursor_hearts_end", 20)),
		"cursor_growth": snappedf(float(snap_a.get("cursor_growth", 0.72)), 0.01),
		"boundary_choice_id": String(snap_a.get("boundary_choice_id", "")),
		"keepsake_count": int(snap_a.get("keepsake_count", 0)),
		"personas_passed": _persona_results,
	}
	var f: FileAccess = FileAccess.open(_out_dir.path_join("playtest_telemetry.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(telemetry, "  "))
		f.close()

	var all_ok: bool = (
		not title_vbar_vis
		and int(telemetry["watercolor_plates_rendered"]) >= 6
		and bool(_persona_results["thoughtful"])
		and bool(_persona_results["random_clicker_did_not_win"])
		and bool(_persona_results["early_release_cancelled"])
		and bool(_persona_results["symptom_regen_observed"])
	)
	print("PLAYTEST_DRIVER_DONE: ok=%s events=%d frames=%d acts=%d verbs=%d hearts=%d->%d" % [
		str(all_ok), _total_input_events, _frame_counter,
		int(telemetry["acts_visited_count"]), int(telemetry["distinct_verbs"]),
		int(telemetry["cursor_hearts_start"]), int(telemetry["cursor_hearts_end"])
	])
	if _main_node.has_method("prepare_shutdown"):
		_main_node.call("prepare_shutdown")
	_main_node.queue_free()
	await _wait_frames(4)
	quit(0 if all_ok else 1)


func _perform_strike_strip(card: FusionWordCard, strip_name: String) -> bool:
	var tid: String = card.card_id
	var seen: Array[bool] = [false]
	var cb := func(cid: String, _h: int) -> void:
		if cid == tid:
			seen[0] = true
	_director.fusion_completed_card.connect(cb)
	var ep: Dictionary = card.get_strike_drag_endpoints_screen()
	var p0: Vector2 = ep["start"] as Vector2
	var p1: Vector2 = ep["end"] as Vector2
	await _move_mouse_smooth(p0, 8)
	if not strip_name.is_empty():
		_save_shot("motion_%s_t0.png" % strip_name)
	_send_mouse_button(p0, true)
	await _move_mouse_smooth(p0.lerp(p1, 0.35), 8)
	if not strip_name.is_empty():
		_save_shot("motion_%s_t1.png" % strip_name)
	await _move_mouse_smooth(p0.lerp(p1, 0.80), 8)
	if not strip_name.is_empty():
		_save_shot("motion_%s_t2.png" % strip_name)
	await _move_mouse_smooth(p1, 5)
	_send_mouse_button(p1, false)
	await _record_wait(12)
	if not strip_name.is_empty():
		_save_shot("motion_%s_t3.png" % strip_name)
	if _director.fusion_completed_card.is_connected(cb):
		_director.fusion_completed_card.disconnect(cb)
	return seen[0] or (is_instance_valid(card) and card.is_completed())


func _perform_wedge_strip(card: FusionSpecialCards.WedgeCard, strip_name: String) -> bool:
	var tid: String = card.card_id
	var seen: Array[bool] = [false]
	var cb := func(cid: String, _h: int) -> void:
		if cid == tid:
			seen[0] = true
	_director.fusion_completed_card.connect(cb)
	var ep: Dictionary = card.get_drag_endpoints_screen()
	var p0: Vector2 = ep["start"] as Vector2
	var p1: Vector2 = ep["end"] as Vector2
	await _move_mouse_smooth(p0, 8)
	_save_shot("motion_%s_t0.png" % strip_name)
	_send_mouse_button(p0, true)
	await _move_mouse_smooth(p0.lerp(p1, 0.35), 8)
	_save_shot("motion_%s_t1.png" % strip_name)
	await _move_mouse_smooth(p0.lerp(p1, 0.80), 8)
	_save_shot("motion_%s_t2.png" % strip_name)
	await _move_mouse_smooth(p1, 6)
	_send_mouse_button(p1, false)
	await _record_wait(14)
	_save_shot("motion_%s_t3.png" % strip_name)
	if _director.fusion_completed_card.is_connected(cb):
		_director.fusion_completed_card.disconnect(cb)
	return seen[0] or (is_instance_valid(card) and card.is_completed())


func _perform_reorder_strip(card: FusionSpecialCards.ReorderCard, strip_name: String) -> bool:
	var tid: String = card.card_id
	var seen: Array[bool] = [false]
	var cb := func(cid: String, _h: int) -> void:
		if cid == tid:
			seen[0] = true
	_director.fusion_completed_card.connect(cb)
	var ep: Dictionary = card.get_tile_drag_endpoints_screen()
	var p0: Vector2 = ep["start"] as Vector2
	var p1: Vector2 = ep["end"] as Vector2
	await _move_mouse_smooth(p0, 8)
	_save_shot("motion_%s_t0.png" % strip_name)
	_send_mouse_button(p0, true)
	await _move_mouse_smooth(p0.lerp(p1, 0.35), 8)
	_save_shot("motion_%s_t1.png" % strip_name)
	await _move_mouse_smooth(p0.lerp(p1, 0.80), 8)
	_save_shot("motion_%s_t2.png" % strip_name)
	await _move_mouse_smooth(p1, 5)
	_send_mouse_button(p1, false)
	await _record_wait(8)
	_save_shot("motion_%s_t3.png" % strip_name)
	if _director.fusion_completed_card.is_connected(cb):
		_director.fusion_completed_card.disconnect(cb)
	return seen[0] or (is_instance_valid(card) and card.is_completed())


func _perform_hold_cut(card: FusionSpecialCards.HoldCutCard) -> bool:
	var tid: String = card.card_id
	var seen: Array[bool] = [false]
	var cb := func(cid: String, _h: int) -> void:
		if cid == tid:
			seen[0] = true
	_director.fusion_completed_card.connect(cb)
	var ep: Dictionary = card.get_root_drag_endpoints_screen()
	var p0: Vector2 = ep["start"] as Vector2
	var p1: Vector2 = ep["end"] as Vector2
	await _move_mouse_smooth(p0, 8)
	_send_mouse_button(p0, true)
	await _move_mouse_smooth(p1, 16)
	_send_mouse_button(p1, false)
	await _record_wait(14)
	if _director.fusion_completed_card.is_connected(cb):
		_director.fusion_completed_card.disconnect(cb)
	return seen[0] or (is_instance_valid(card) and card.is_completed())


func _perform_wax_seal_strip(card: FusionSpecialCards.WaxSealCard, strip_name: String) -> bool:
	var tid: String = card.card_id
	var seen: Array[bool] = [false]
	var cb := func(cid: String, _h: int) -> void:
		if cid == tid:
			seen[0] = true
	_director.fusion_completed_card.connect(cb)
	var c: Vector2 = card.get_seal_center_screen()
	await _move_mouse_smooth(c, 8)
	await _record_wait(6)
	_save_shot("motion_%s_t0.png" % strip_name)
	_send_mouse_button(c, true)
	# True mid-hold capture timing (~30% and ~68% of 0.85s hold)
	await _record_wait(10)
	_save_shot("motion_%s_t1.png" % strip_name)
	await _record_wait(12)
	_save_shot("motion_%s_t2.png" % strip_name)
	var guard: int = 0
	while not seen[0] and guard < 180:
		await process_frame
		_sample_audio_and_maybe_record(guard)
		guard += 1
	_send_mouse_button(c, false)
	await _record_wait(10)
	_save_shot("motion_%s_t3.png" % strip_name)
	if _director.fusion_completed_card.is_connected(cb):
		_director.fusion_completed_card.disconnect(cb)
	return seen[0] or (is_instance_valid(card) and card.is_completed())


func _wait_for_act(target_act: String, max_frames: int) -> bool:
	for i: int in range(max_frames):
		if String(_director.get_telemetry_snapshot().get("current_act_id", "")) == target_act:
			return true
		await process_frame
		_sample_audio_and_maybe_record(i)
	printerr("PLAYTEST_FAIL: timed out waiting for act '%s'" % target_act)
	return false


func _move_mouse_smooth(target: Vector2, steps: int) -> void:
	var start: Vector2 = _last_mouse_pos
	for i: int in range(1, steps + 1):
		var t: float = float(i) / float(maxi(1, steps))
		var pos: Vector2 = start.lerp(target, t)
		var ev := InputEventMouseMotion.new()
		ev.position = pos
		ev.global_position = pos
		ev.relative = pos - _last_mouse_pos
		ev.button_mask = Input.get_mouse_button_mask()
		_last_mouse_pos = pos
		Input.parse_input_event(ev)
		_total_input_events += 1
		await process_frame
		_sample_audio_and_maybe_record(i)


func _click_at(pos: Vector2) -> void:
	await _move_mouse_smooth(pos, 5)
	_send_mouse_button(pos, true)
	await _wait_frames(3)
	_send_mouse_button(pos, false)
	await _wait_frames(3)


func _send_mouse_button(pos: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	_last_mouse_pos = pos
	Input.parse_input_event(ev)
	_total_input_events += 1


func _record_wait(frames: int) -> void:
	for i: int in range(frames):
		await process_frame
		_sample_audio_and_maybe_record(i)


func _wait_frames(frames: int) -> void:
	for _i: int in range(frames):
		await process_frame
		_sample_audio()


func _sample_audio_and_maybe_record(step_idx: int) -> void:
	_sample_audio()
	if _record_frames and step_idx % 2 == 0 and _frame_counter < 300:
		_frame_counter += 1
		var img: Image = root.get_texture().get_image()
		if img != null and not img.is_empty():
			img.save_png(_frames_dir.path_join("frame_%04d.png" % _frame_counter))


func _sample_audio() -> void:
	for b: int in range(AudioServer.bus_count):
		var peak: float = AudioServer.get_bus_peak_volume_left_db(b, 0)
		if peak > _max_audio_peak_db:
			_max_audio_peak_db = peak


func _save_shot(filename: String) -> void:
	var img: Image = root.get_texture().get_image()
	if img != null and not img.is_empty():
		img.save_png(_out_dir.path_join(filename))


func _find_button_by_text(node: Node, target_text: String) -> Button:
	if node is Button:
		var btn: Button = node as Button
		if btn.visible and btn.text.strip_edges() == target_text:
			return btn
	for child: Node in node.get_children():
		var found: Button = _find_button_by_text(child, target_text)
		if found != null:
			return found
	return null
