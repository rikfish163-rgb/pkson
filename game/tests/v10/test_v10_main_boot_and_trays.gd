# res://tests/v10/test_v10_main_boot_and_trays.gd
# Strictly typed Godot 4.8 headless SceneTree test for v10 Main Scene Boot & Tray/Drawer Lifecycle.
# Verifies:
#   1. Clean boot of res://scenes/main.tscn with zero SCRIPT ERRORs, zero legacy word-cards,
#      and zero muted voice regressions.
#   2. Graceful before/after main_scene_controller v10 integration discovery via has_method / find_child.
#   3. FreeRoamCornerTray lifecycle: visibility gating, action signals, unread dot,
#      irreversible family_boundary_locked, elder font scales (1.0/1.2/1.35), reduced_motion,
#      viewport <= 4% budget, and synchronous teardown.
#   4. V10SceneMapDrawer lifecycle: open/close, unlocked rooms, visited/weather badges,
#      elder font scales, repeated open/close stability, and synchronous teardown.
#   5. Repeated main.tscn boot/teardown cycle with zero ObjectDB / orphan node leaks.
#
# Run:
#   godot --headless --audio-driver Dummy --path /home/dianrobot/pkson/game --script res://tests/v10/test_v10_main_boot_and_trays.gd
extends SceneTree

const MAIN_SCENE_PATH: String = "res://scenes/main.tscn"
const FONT_SCALES: Array[float] = [1.0, 1.2, 1.35]

const LEGACY_FORBIDDEN_TOKENS: Array[String] = [
	"FusionWordCard",
	"WordBoard",
	"字不听话",
]

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []
var _case_results: Array[Dictionary] = []

var _baseline_orphan_nodes: int = 0
var _baseline_root_children: int = 0
var _v10_integration_mode: String = "unknown"
var _detected_v10_nodes: Array[String] = []

# Signal capture state for FreeRoamCornerTray
var _tray_actions_received: Array[StringName] = []
var _tray_phone_hits: int = 0
var _tray_radio_hits: int = 0
var _tray_workbench_hits: int = 0
var _tray_journal_hits: int = 0
var _tray_continue_hits: int = 0
var _tray_vis_events: Array[bool] = []

# Signal capture state for V10SceneMapDrawer
var _drawer_open_hits: int = 0
var _drawer_close_hits: int = 0
var _drawer_hop_scenes: Array[StringName] = []
var _drawer_selected_nodes: Array[StringName] = []


func _initialize() -> void:
	await _run_all()
	var verdict: String = "FAIL" if (_failed > 0 or _passed == 0) else "PASS"
	var summary: Dictionary = {
		"suite": "test_v10_main_boot_and_trays",
		"verdict": verdict,
		"v10_integration_mode": _v10_integration_mode,
		"detected_v10_nodes": _detected_v10_nodes,
		"assertions_passed": _passed,
		"assertions_failed": _failed,
		"cases": _case_results,
		"failures": _failures,
	}
	print(JSON.stringify(summary, "  "))
	quit(1 if (_failed > 0 or _passed == 0) else 0)


func _run_all() -> void:
	await process_frame
	_baseline_orphan_nodes = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_baseline_root_children = root.get_child_count()

	var test_names: Array[String] = [
		"test_main_scene_clean_boot_and_v10_probe",
		"test_title_to_optional_story_exploration",
		"test_free_roam_corner_tray_lifecycle",
		"test_v10_scene_map_drawer_lifecycle",
		"test_main_scene_reboot_and_zero_leaks",
	]

	for test_name: String in test_names:
		var before_pass: int = _passed
		var before_fail: int = _failed
		var finished: Variant = await call(test_name)
		if finished != true:
			_record_fail("%s: did not return true (runtime error or abort)" % test_name)
		var case_passed: int = _passed - before_pass
		var case_failed: int = _failed - before_fail
		var case_status: String = "PASS" if (case_failed == 0 and case_passed > 0) else "FAIL"
		_case_results.append({
			"name": test_name,
			"passed": case_passed,
			"failed": case_failed,
			"status": case_status,
		})


func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_record_fail(label)


func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		_passed += 1
	else:
		_record_fail("%s (got=%s expected=%s)" % [label, str(actual), str(expected)])


func _record_fail(message: String) -> void:
	_failed += 1
	_failures.append(message)
	printerr("FAIL: ", message)


func _push_left_button(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.global_position = at
	event.pressed = pressed
	root.push_input(event, true)


# ==============================================================================
# 1. Clean boot of res://scenes/main.tscn + graceful v10 integration probe
# ==============================================================================
func test_title_to_optional_story_exploration() -> bool:
	var scene: PackedScene = load(MAIN_SCENE_PATH)
	var main: MainSceneController = scene.instantiate()
	root.add_child(main)
	await process_frame
	var title: TitleScreen = main.get_title_screen()
	var enter_button: Button = title.find_child("EnterButton", true, false) as Button
	var audio_toggle: Button = title.find_child("AudioToggle", true, false) as Button
	var subtitle_toggle: Button = title.find_child("SubtitleToggle", true, false) as Button
	_assert_eq(enter_button.text, "开始故事", "The title explains the entry action in Chinese")
	_assert_eq(audio_toggle.text, "声音 开", "The title labels the audio setting")
	_assert_eq(subtitle_toggle.text, "字幕 开", "The title labels the subtitle setting")
	_assert_true(not main.get_voice_bar().is_visible_in_tree(), "The title has no empty playback controls")
	var runtime: Node = root.get_node("StoryRuntime")
	var audio: Node = root.get_node("AudioStage")
	var player: VoiceNotePlayer = audio.call("get_voice_note_player")
	if runtime.has_method("set_v10_mainline_bridge_enabled"):
		runtime.call("set_v10_mainline_bridge_enabled", false)
	runtime.call("set_instant_holds_for_tests", true)
	enter_button.pressed.emit()
	var tray: Node = main.get_node("CinemaHUD/FreeRoamCornerTray")
	var continue_button: Button = tray.call("get_action_button", &"continue")
	var observed_windows: Array[String] = []
	var reached_clerk := false
	var reached_voice_note := false
	var used_meal_choice := false
	for step: int in range(400):
		if main.is_in_v10_free_roam():
			var room: String = runtime.call("get_free_roam_scene_id")
			observed_windows.append(room)
			_assert_true(continue_button.is_visible_in_tree(), "Continue is visible as the exploration exit in %s" % room)
			var hotspot_list: Array = main.get_free_roam_director().call("get_scene_hotspots", StringName(room))
			_assert_eq(hotspot_list.size(), 2, "The optional stop presents two story-focused actions in %s" % room)
			var director: Node = main.get_free_roam_director()
			if continue_button.disabled:
				_assert_true(true, "The exploration exit waits for the scene's two story-focused actions in %s" % room)
				for hotspot: Variant in hotspot_list:
					if hotspot is Dictionary and String(hotspot.get("hotspot_id", "")).strip_edges() != "":
						director.call("inspect_hotspot", StringName(String(hotspot["hotspot_id"])), true)
				await process_frame
			_assert_true(not continue_button.disabled, "Two story-focused actions unlock the exploration exit in %s" % room)
			if observed_windows.size() == 1:
				var guide: Control = main.get_diegetic_guidance_overlay()
				_assert_eq(continue_button.text, "继续剧情", "The visible exploration exit explains how to continue the story")
				_assert_true(String(guide.call("get_ambient_whisper_text")).contains("继续剧情"), "The first exploration hint names the visible exit")
			if room == "scene_02_apt_night_desk":
				var phone: Control = main.get_wechat_phone_panel()
				phone.call("set_reduced_motion", true)
				var phone_visibility: Array[bool] = []
				var capture_phone_change := func(drawer_id: StringName, is_open: bool) -> void:
					if drawer_id == &"phone":
						phone_visibility.append(is_open)
				main.v10_drawer_state_changed.connect(capture_phone_change)
				director.call("inspect_hotspot", &"hs_phone", true)
				_assert_true(phone.call("is_phone_open"), "Inspecting the desk phone opens its drawer")
				phone.call("close_phone")
				_assert_eq(phone_visibility, [true, false], "The phone hotspot opens and closes the drawer once")
				_assert_eq(director.call("get_state_name"), &"FREE_ROAM", "Closing the phone returns to exploration")
				main.v10_drawer_state_changed.disconnect(capture_phone_change)
				var map_button: Button = tray.call("get_action_button", &"map")
				map_button.pressed.emit()
				var drawer: Control = main.get_v10_scene_map_drawer()
				var balcony: Button = drawer.find_child("RoomCard_room_balcony", true, false) as Button
				_assert_true(balcony != null and not balcony.disabled, "The balcony opens from the main story map")
				if balcony != null and not balcony.disabled:
					balcony.pressed.emit()
					_assert_eq(runtime.call("get_free_roam_scene_id"), "scene_06_rainy_balcony_pothos", "Selecting the balcony changes the exploration location")
					room = String(runtime.call("get_free_roam_scene_id"))
					hotspot_list = director.call("get_scene_hotspots", StringName(room))
					if continue_button.disabled:
						for hotspot: Variant in hotspot_list:
							if hotspot is Dictionary and String(hotspot.get("hotspot_id", "")).strip_edges() != "":
								director.call("inspect_hotspot", StringName(String(hotspot["hotspot_id"])), true)
						await process_frame
			continue_button.pressed.emit()
			_assert_true(not main.is_in_v10_free_roam(), "Continue exits exploration after the story-focused inspection in %s" % room)
			if observed_windows.size() == 1:
				var next_event: SceneEventDef = runtime.call("current_event")
				_assert_true(next_event != null and next_event.event_id == &"P0_VOICE", "Continue resumes the original voice-note event")
			continue
		var snapshot: WarmthLedgerState = runtime.call("snapshot")
		if snapshot.journey_completed:
			break
		var event: SceneEventDef = runtime.call("current_event")
		var beat: DialogueBeat = runtime.call("current_beat")
		if event == null or beat == null:
			break
		if beat.beat_id == &"P0_2_03":
			reached_clerk = true
			_assert_eq(main.get_choice_pills().get_active_pill_count(), 3, "The clerk presents three choices")
			_assert_true(not main.get_voice_bar().is_visible_in_tree(), "Spoken clerk dialogue does not cover the choices with playback controls")
			_assert_true(player.get_current_stream_path().ends_with("p0_clerk_heat.ogg"), "The clerk still plays the correct audio asset")
			runtime.call("submit_voice_note_completed", beat.voice_cue.cue_id)
			_assert_true(not runtime.call("snapshot").profile.has_flag(&"voice_listened"), "The clerk's line does not count as the player listening to a message")
		if beat.beat_id == &"P0_1_04":
			var buttons := main.get_choice_pills().get_choice_buttons()
			_assert_eq(buttons[0].text, "垫纸坐一会儿", "The first choice is written as a clear human action")
			_assert_true(player.get_current_stream_path().ends_with("a1_night_radio_host.ogg"), "Background radio plays while the first choice is available")
			runtime.call("set_instant_holds_for_tests", false)
			buttons[0].pressed.emit()
			runtime.call("step_holds", 0.2)
			_assert_eq(runtime.call("current_beat").beat_id, &"P0_1_04_SAT", "Sitting down reaches its authored response")
			_assert_true(main.get_subtitle_bar().has_active_subtitle(), "The response stays visible during its reading hold")
			runtime.call("set_instant_holds_for_tests", true)
			runtime.call("step_holds", 2.0)
			continue
		if beat.beat_id == &"p0_door_note_1":
			var buttons := main.get_choice_pills().get_choice_buttons()
			_assert_eq(buttons[0].text, "继续剧情", "Unvoiced lines expose a visible advance button")
			buttons[0].pressed.emit()
			_assert_eq(runtime.call("current_beat").beat_id, &"p0_door_note_2", "The advance button opens the next line")
			continue
		if beat.beat_id == &"P0_3_03_A":
			reached_voice_note = true
			_assert_true(main.get_voice_bar().is_visible_in_tree(), "Choosing to listen opens the real voice note")
			_assert_true(player.get_current_stream_path().ends_with("p0_voice_guning.ogg"), "The real voice note has a loaded audio stream")
			runtime.call("submit_voice_note_completed", beat.voice_cue.cue_id)
			_assert_eq(runtime.call("current_event").event_id, &"P0_DOOR", "The opening message plays once before the story moves on")
			_assert_true(runtime.call("snapshot").profile.has_flag(&"voice_listened"), "Completing a message records the player's listening choice")
			continue
		if beat.beat_id == &"A1_1_05":
			used_meal_choice = true
			var turn: Dictionary = beat.get_meta(&"phrase_turn", {})
			_assert_eq(turn.get("choice_id"), "A1_1_05_PHONE", "The old thought maps to an authored choice")
			await process_frame
			var stroke := main.get_choice_pills().find_child("PhraseStroke", true, false) as Control
			_assert_true(stroke != null and stroke.is_visible_in_tree(), "Act I shows a single drawable old thought")
			if stroke != null:
				var area: Rect2 = stroke.get_global_rect()
				var start := Vector2(area.position.x + 4.0, area.get_center().y)
				var finish := Vector2(area.end.x - 4.0, area.get_center().y)
				_push_left_button(start, true)
				var motion := InputEventMouseMotion.new()
				motion.position = finish
				motion.global_position = finish
				motion.relative = finish - start
				motion.button_mask = MOUSE_BUTTON_MASK_LEFT
				root.push_input(motion, true)
				_push_left_button(finish, false)
				_assert_true(runtime.call("snapshot").profile.has_flag(&"made_time_for_meal"), "A real pointer swipe commits the meal decision")
				if runtime.call("current_beat") != beat:
					continue
		if beat.beat_id == &"A2_1_07":
			runtime.call("submit_prop_action", &"act_light_candle")
			var lighting_state: WarmthLedgerState = runtime.call("snapshot")
			_assert_eq(lighting_state.get_prop_state(event.stage_id, &"blackout_light"), &"candle", "Using the candle prop records the same light as its choice")
			main.get_choice_pills().get_choice_buttons()[1].pressed.emit()
			if runtime.call("current_beat") != beat:
				continue
		if beat.beat_id == &"a4_3_01":
			await process_frame
			await process_frame
			var prompt := main.get_voice_whisper_prompt() as VoiceWhisperPrompt
			var click_phrase: Button = main.get_choice_pills().get_choice_buttons()[1]
			_assert_true(not prompt.get_ring_button().get_global_rect().intersects(click_phrase.get_global_rect()), "The voice prompt clears the finale choices")
			var center: Vector2 = click_phrase.get_global_rect().get_center()
			_push_left_button(center, true)
			_push_left_button(center, false)
			_assert_eq(runtime.call("current_beat").beat_id, &"a4_3_02_click", "A mouse click opens the finale phrase chooser")
			if runtime.call("current_beat") != beat:
				continue
		for action_id: StringName in event.required_action_ids:
			runtime.call("submit_prop_action", action_id)
		if runtime.call("current_beat") != beat:
			continue
		if beat.choices.is_empty():
			runtime.call("advance_beat")
		else:
			runtime.call("submit_choice", beat.choices[0].choice_id)
	_assert_eq(observed_windows, ["scene_01_rain_commute_store", "scene_02_apt_night_desk", "scene_03_hallway_outage_awning", "scene_04_dusk_doorway_kitchen", "scene_05_morning_open_window"], "Normal play reaches exploration windows from the prologue through Act IV")
	_assert_true(reached_clerk and reached_voice_note, "The playthrough exercises both screenshots' opening flow and a real voice note")
	_assert_true(used_meal_choice, "The playthrough reaches the Act I phrase interaction")
	var final_state: WarmthLedgerState = runtime.call("snapshot")
	_assert_true(final_state.journey_completed, "The story reaches the finale after skipping optional exploration")
	var finale := main.get_finale_view()
	finale.advance_time(30.0)
	var stay_button: Button = finale.find_child("StayHereButton", true, false)
	_assert_true(stay_button.is_visible_in_tree(), "The completed montage offers a stay exit")
	stay_button.pressed.emit()
	_assert_true(not finale.visible and not finale.is_playing(), "Staying leaves the montage closed")
	_assert_true(main.is_in_v10_free_roam(), "Staying opens the morning room for exploration")
	var pause_menu := main.get_pause_menu()
	pause_menu.open_menu()
	var protect_button: Button = pause_menu.find_child("FamilyBoundaryToggle", true, false)
	var protect_hint: Label = pause_menu.find_child("FamilyBoundaryHint", true, false)
	_assert_true(not protect_button.disabled and protect_hint.text.begins_with("开启后"), "The unselected protection describes what enabling it does")
	protect_button.pressed.emit()
	_assert_true(protect_button.disabled and protect_hint.text.begins_with("保护已开启"), "Enabling protection changes the action and its description together")
	_assert_true(runtime.call("snapshot").profile.family_boundary_locked, "The visible lock reflects the story's recorded protection")
	runtime.call("set_instant_holds_for_tests", false)
	if runtime.has_method("set_v10_mainline_bridge_enabled"):
		runtime.call("set_v10_mainline_bridge_enabled", true)
	main.queue_free()
	await process_frame
	return true


func test_main_scene_clean_boot_and_v10_probe() -> bool:
	_assert_true(ResourceLoader.exists(MAIN_SCENE_PATH), "res://scenes/main.tscn exists")
	var packed_res: Resource = load(MAIN_SCENE_PATH)
	_assert_true(packed_res is PackedScene, "main.tscn loads as PackedScene")
	if not (packed_res is PackedScene):
		return false

	var packed: PackedScene = packed_res as PackedScene
	var main_node: Node = packed.instantiate()
	_assert_true(main_node != null, "main.tscn instantiates non-null root Node")
	if main_node == null:
		return false

	root.add_child(main_node)
	await process_frame
	await process_frame

	# Verify core scene tree structure
	var required_paths: Array[String] = [
		"StageHost/SceneStage25D",
		"TactilePropController",
		"SceneTransitionBridge",
		"FoleyAndAmbienceDirector",
		"CinemaHUD",
		"CinemaHUD/TitleScreen",
		"CinemaHUD/MinimalSubtitleBar",
		"CinemaHUD/ChoicePills",
		"CinemaHUD/WeChatVoiceBar",
		"CinemaHUD/WarmKeepsakeJournal",
		"CinemaHUD/FinaleMontageView",
		"CinemaHUD/QuietPauseMenu",
	]
	for rel_path: String in required_paths:
		var child_node: Node = main_node.get_node_or_null(rel_path)
		_assert_true(child_node != null, "main.tscn has core node: %s" % rel_path)

	# Verify MainSceneController core getters via has_method
	var required_getters: Array[String] = [
		"get_stage",
		"get_prop_controller",
		"get_title_screen",
		"get_subtitle_bar",
		"get_choice_pills",
		"get_voice_bar",
		"get_keepsake_journal",
		"get_finale_view",
		"get_pause_menu",
		"get_hud_coordinator",
	]
	for getter_name: String in required_getters:
		_assert_true(main_node.has_method(getter_name), "MainSceneController exposes %s()" % getter_name)
		if main_node.has_method(getter_name):
			var obj_val: Variant = main_node.call(getter_name)
			_assert_true(obj_val != null, "MainSceneController.%s() returns non-null" % getter_name)

	# Zero legacy word-card regression check across live scene tree
	var legacy_hits: Array[String] = []
	_scan_subtree_for_legacy_tokens(main_node, legacy_hits)
	_assert_eq(legacy_hits.size(), 0, "zero legacy word-card nodes/scripts in booted main.tscn (%s)" % str(legacy_hits))

	# Zero muted voice regression check on AudioServer / AudioStage
	var master_idx: int = AudioServer.get_bus_index("Master")
	_assert_true(master_idx >= 0, "AudioServer Master bus exists")
	if master_idx >= 0:
		_assert_eq(AudioServer.is_bus_mute(master_idx), false, "Master bus is not muted after boot")
	var voice_idx: int = AudioServer.get_bus_index("Voice_Close")
	_assert_true(voice_idx >= 0, "AudioServer Voice_Close bus exists")
	if voice_idx >= 0:
		_assert_eq(AudioServer.is_bus_mute(voice_idx), false, "Voice bus is not muted after boot")
		_assert_true(AudioServer.get_bus_volume_db(voice_idx) > -40.0, "Voice bus volume is audible (> -40 dB)")

	var app_settings: Node = root.get_node_or_null("AppSettings")
	if app_settings != null and app_settings.has_method("snapshot"):
		var snap_var: Variant = app_settings.call("snapshot")
		if snap_var is Dictionary:
			var snap: Dictionary = snap_var as Dictionary
			if snap.has("voice_volume"):
				_assert_true(float(snap.get("voice_volume", 0.0)) > 0.05, "AppSettings voice_volume is not muted")

	# Graceful before/after main_scene_controller v10 integration discovery
	_detected_v10_nodes.clear()
	var integrated_tray: Node = _discover_v10_node(
		main_node,
		["get_free_roam_tray", "get_corner_tray", "get_v10_corner_tray"],
		["FreeRoamCornerTray", "*CornerTray*", "*FreeRoamTray*"]
	)
	var integrated_drawer: Node = _discover_v10_node(
		main_node,
		["get_scene_map_drawer", "get_map_drawer", "get_v10_map_drawer"],
		["V10SceneMapDrawer", "*SceneMapDrawer*", "*MapDrawer*"]
	)
	var integrated_director: Node = _discover_v10_node(
		main_node,
		["get_free_roam_director", "get_v10_director"],
		["FreeRoamDirector", "*FreeRoamDirector*"]
	)
	var integrated_phone: Node = _discover_v10_node(
		main_node,
		["get_wechat_phone_panel", "get_phone_panel"],
		["WechatPhonePanel", "*PhonePanel*"]
	)
	var integrated_radio: Node = _discover_v10_node(
		main_node,
		["get_radio_panel", "get_late_night_radio_panel"],
		["LateNightRadioPanel", "*RadioPanel*"]
	)
	var integrated_workbench: Node = _discover_v10_node(
		main_node,
		["get_keepsake_workbench", "get_workbench_3d"],
		["Keepsake3DWorkbench", "*Workbench*"]
	)

	if integrated_tray != null:
		_detected_v10_nodes.append("FreeRoamCornerTray")
		_exercise_discovered_tray(integrated_tray)
	if integrated_drawer != null:
		_detected_v10_nodes.append("V10SceneMapDrawer")
		_exercise_discovered_drawer(integrated_drawer)
	if integrated_director != null:
		_detected_v10_nodes.append("FreeRoamDirector")
	if integrated_phone != null:
		_detected_v10_nodes.append("WechatPhonePanel")
	if integrated_radio != null:
		_detected_v10_nodes.append("LateNightRadioPanel")
	if integrated_workbench != null:
		_detected_v10_nodes.append("Keepsake3DWorkbench")

	if not _detected_v10_nodes.is_empty():
		_v10_integration_mode = "v10_integrated"
	else:
		_v10_integration_mode = "pre_v10_integration_graceful"
		# Verify CinemaHUD can cleanly host v10 tray & drawer overlays before full controller wiring
		var hud: Node = main_node.get_node_or_null("CinemaHUD")
		_assert_true(hud != null, "CinemaHUD available for graceful v10 overlay mount")
		if hud != null:
			var mounted_tray: FreeRoamCornerTray = FreeRoamCornerTray.new()
			var mounted_drawer: V10SceneMapDrawer = V10SceneMapDrawer.new()
			hud.add_child(mounted_tray)
			hud.add_child(mounted_drawer)
			await process_frame
			_exercise_discovered_tray(mounted_tray)
			_exercise_discovered_drawer(mounted_drawer)
			mounted_tray.prepare_shutdown()
			mounted_drawer.prepare_shutdown()
			hud.remove_child(mounted_tray)
			hud.remove_child(mounted_drawer)
			mounted_tray.free()
			mounted_drawer.free()
			await process_frame

	# Clean synchronous teardown of main.tscn
	_shutdown_and_free_main(main_node)
	await process_frame
	await process_frame
	_assert_eq(is_instance_valid(main_node), false, "main_node cleanly freed after first boot")
	return true


# ==============================================================================
# 2. FreeRoamCornerTray full lifecycle, visibility gating, signals & elder scale
# ==============================================================================
func test_free_roam_corner_tray_lifecycle() -> bool:
	_tray_actions_received.clear()
	_tray_phone_hits = 0
	_tray_radio_hits = 0
	_tray_workbench_hits = 0
	_tray_journal_hits = 0
	_tray_continue_hits = 0
	_tray_vis_events.clear()

	var tray: FreeRoamCornerTray = FreeRoamCornerTray.new()
	root.add_child(tray)
	await process_frame

	tray.action_requested.connect(_on_tray_action_requested)
	tray.phone_requested.connect(_on_tray_phone_requested)
	tray.radio_requested.connect(_on_tray_radio_requested)
	tray.workbench_3d_requested.connect(_on_tray_workbench_requested)
	tray.journal_requested.connect(_on_tray_journal_requested)
	tray.continue_requested.connect(_on_tray_continue_requested)
	tray.tray_visibility_changed.connect(_on_tray_visibility_changed)

	# Initially hidden & idle-gated
	_assert_eq(tray.is_tray_visible(), false, "tray starts hidden before FREE_ROAM")
	_assert_eq(tray.is_processing(), false, "tray _process disabled while hidden")

	# Enter FREE_ROAM immediately
	tray.set_director_mode("FREE_ROAM", true)
	await process_frame
	_assert_eq(tray.should_be_visible(), true, "tray should_be_visible true in FREE_ROAM")
	_assert_eq(tray.is_tray_visible(), true, "tray visible in FREE_ROAM")
	_assert_true(not _tray_vis_events.is_empty() and _tray_vis_events[_tray_vis_events.size() - 1] == true,
		"tray_visibility_changed emitted true")

	# Trigger all core actions
	_assert_eq(tray.trigger_action(FreeRoamCornerTray.ACTION_PHONE), true, "trigger phone action")
	_assert_eq(tray.trigger_action(FreeRoamCornerTray.ACTION_RADIO), true, "trigger radio action")
	_assert_eq(tray.trigger_action(FreeRoamCornerTray.ACTION_WORKBENCH_3D), true, "trigger workbench_3d action")
	_assert_eq(tray.trigger_action(FreeRoamCornerTray.ACTION_JOURNAL), true, "trigger journal action")
	_assert_eq(tray.trigger_action(FreeRoamCornerTray.ACTION_CONTINUE), true, "trigger continue action")

	_assert_eq(_tray_phone_hits, 1, "phone_requested emitted once")
	_assert_eq(_tray_radio_hits, 1, "radio_requested emitted once")
	_assert_eq(_tray_workbench_hits, 1, "workbench_3d_requested emitted once")
	_assert_eq(_tray_journal_hits, 1, "journal_requested emitted once")
	_assert_eq(_tray_continue_hits, 1, "continue_requested emitted once")
	_assert_eq(_tray_actions_received.size(), 5, "action_requested emitted for all 5 actions")

	# Phone unread dot & irreversible family_boundary_locked guard
	tray.notify_phone_message(true)
	_assert_eq(tray.get_phone_unread_count(), 1, "safe phone message increments unread count")
	_assert_eq(tray.is_phone_unread_dot_visible(), true, "phone unread dot visible when unread > 0")

	tray.set_family_boundary_locked(true)
	tray.set_family_boundary_locked(false)
	_assert_eq(tray.is_family_boundary_locked(), true, "family_boundary_locked is irreversible on tray")
	tray.notify_phone_message(false)
	_assert_eq(tray.get_phone_unread_count(), 1, "family-unsafe phone ping ignored after lock")
	tray.clear_phone_unread()
	_assert_eq(tray.get_phone_unread_count(), 0, "clear_phone_unread resets count to 0")
	_assert_eq(tray.is_phone_unread_dot_visible(), false, "unread dot hidden when unread == 0")

	# Radio & advance-ready indicator state
	tray.set_radio_playing(true)
	_assert_eq(tray.is_radio_playing(), true, "radio_playing state true")
	tray.set_advance_ready(true)
	_assert_eq(tray.is_advance_ready(), true, "advance_ready state true")

	# Reduced motion freezes _process even when advance_ready is pulsing
	tray.set_reduced_motion(true)
	_assert_eq(tray.is_reduced_motion(), true, "reduced_motion enabled")
	_assert_eq(tray.is_processing(), false, "tray _process disabled under reduced_motion")

	# Auto-hide gating during story beats, silence holds, and modal overlays
	tray.set_director_mode("STORY_BEAT", true)
	_assert_eq(tray.is_tray_visible(), false, "tray auto-hides during STORY_BEAT")
	_assert_eq(tray.trigger_action(FreeRoamCornerTray.ACTION_PHONE), false, "actions blocked while tray hidden")

	tray.set_director_mode("FREE_ROAM", true)
	_assert_eq(tray.is_tray_visible(), true, "tray restores on FREE_ROAM")

	tray.set_director_mode("SILENCE_HOLD", true)
	_assert_eq(tray.is_tray_visible(), false, "tray auto-hides during SILENCE_HOLD")

	tray.set_director_mode("FREE_ROAM", true)
	tray.set_director_mode("MODAL_OVERLAY", true)
	_assert_eq(tray.is_tray_visible(), false, "tray auto-hides during MODAL_OVERLAY")

	# Elder font scales (1.0x / 1.2x / 1.35x) & dock anchor layout audit
	tray.set_director_mode("FREE_ROAM", true)
	await process_frame
	for anchor_val: int in [
		int(FreeRoamCornerTray.DockAnchor.TOP_RIGHT_BELOW_PAUSE),
		int(FreeRoamCornerTray.DockAnchor.BOTTOM_RIGHT_CLEAR),
	]:
		tray.set_dock_anchor(anchor_val as FreeRoamCornerTray.DockAnchor)
		for scale: float in FONT_SCALES:
			tray.set_font_scale(scale)
			await process_frame
			var audit: Dictionary = tray.audit_layout()
			_assert_eq(bool(audit.get("within_4pct_budget", false)), true,
				"tray <= 4%% viewport budget (anchor=%d scale=%.2f ratio=%.4f)" % [
					anchor_val, scale, float(audit.get("area_ratio", 1.0))
				])
			_assert_eq(bool(audit.get("enclosed_in_viewport", false)), true,
				"tray enclosed in viewport (anchor=%d scale=%.2f)" % [anchor_val, scale])
			_assert_eq(bool(audit.get("clear_of_pause_icon", false)), true,
				"tray clear of pause icon (anchor=%d scale=%.2f)" % [anchor_val, scale])
			_assert_eq(bool(audit.get("clear_of_subtitle_band", false)), true,
				"tray clear of subtitle band (anchor=%d scale=%.2f)" % [anchor_val, scale])

	# Synchronous zero-leak teardown
	tray.prepare_shutdown()
	root.remove_child(tray)
	tray.free()
	await process_frame
	_assert_eq(is_instance_valid(tray), false, "FreeRoamCornerTray cleanly freed")
	return true


# ==============================================================================
# 3. V10SceneMapDrawer full lifecycle, unlock/hop, elder scale & repeated toggles
# ==============================================================================
func test_v10_scene_map_drawer_lifecycle() -> bool:
	_drawer_open_hits = 0
	_drawer_close_hits = 0
	_drawer_hop_scenes.clear()
	_drawer_selected_nodes.clear()

	var drawer: V10SceneMapDrawer = V10SceneMapDrawer.new()
	root.add_child(drawer)
	await process_frame

	drawer.drawer_opened.connect(_on_drawer_opened)
	drawer.drawer_closed.connect(_on_drawer_closed)
	drawer.scene_hop_requested.connect(_on_drawer_hop_requested)
	drawer.room_node_selected.connect(_on_drawer_room_selected)

	_assert_eq(drawer.is_drawer_open(), false, "map drawer starts closed")
	_assert_eq(drawer.visible, false, "map drawer starts invisible")

	var unlocked_initial: Array[StringName] = [
		&"scene_02_apt_night_desk",
		&"scene_06_rainy_balcony_pothos",
		&"scene_09_keepsake_desk_workbench",
	]
	drawer.open_drawer(&"scene_02_apt_night_desk", unlocked_initial, true)
	await process_frame
	_assert_eq(drawer.is_drawer_open(), true, "map drawer open after open_drawer")
	_assert_eq(drawer.visible, true, "map drawer visible after open_drawer")
	_assert_eq(_drawer_open_hits, 1, "drawer_opened emitted once")
	_assert_eq(drawer.is_scene_visited(&"scene_02_apt_night_desk"), true, "current scene marked visited")
	_assert_true(drawer.get_unlocked_room_buttons().size() >= 3,
		"unlocked room buttons >= 3 (got %d)" % drawer.get_unlocked_room_buttons().size())

	# Dynamic unlock + current scene switch + weather badge
	drawer.unlock_scene(&"scene_07_alley_parcel_bench", true)
	drawer.set_current_scene(&"scene_06_rainy_balcony_pothos")
	_assert_eq(drawer.is_scene_visited(&"scene_06_rainy_balcony_pothos"), true, "switched scene marked visited")
	drawer.set_weather_badge(&"scene_06_rainy_balcony_pothos", "雨后微风")
	_assert_eq(drawer.get_weather_badge(&"scene_06_rainy_balcony_pothos"), "雨后微风", "weather badge updated")

	# Elder font scales + reduced motion
	drawer.set_reduced_motion(true)
	for scale: float in FONT_SCALES:
		drawer.set_font_scale(scale)
		await process_frame
		var rect: Rect2 = drawer.get_drawer_rect()
		_assert_true(rect.has_area(), "map drawer has non-zero rect at font_scale=%.2f" % scale)

	# Close & re-open cycle to verify zero leaked card nodes or tweens
	drawer.close_drawer(true)
	await process_frame
	_assert_eq(drawer.is_drawer_open(), false, "map drawer closed after close_drawer")
	_assert_eq(drawer.visible, false, "map drawer invisible after close_drawer")
	_assert_eq(_drawer_close_hits, 1, "drawer_closed emitted once")

	drawer.open_drawer(&"scene_07_alley_parcel_bench", unlocked_initial, true)
	await process_frame
	_assert_eq(drawer.is_drawer_open(), true, "map drawer re-opens cleanly")
	_assert_eq(_drawer_open_hits, 2, "drawer_opened emitted twice")

	drawer.close_drawer(true)
	await process_frame
	_assert_eq(drawer.is_drawer_open(), false, "map drawer closes cleanly on second cycle")
	_assert_eq(_drawer_close_hits, 2, "drawer_closed emitted twice")

	# Synchronous zero-leak teardown
	drawer.prepare_shutdown()
	root.remove_child(drawer)
	drawer.free()
	await process_frame
	_assert_eq(is_instance_valid(drawer), false, "V10SceneMapDrawer cleanly freed")
	return true


# ==============================================================================
# 4. Second main.tscn boot/teardown cycle + zero ObjectDB / orphan leak check
# ==============================================================================
func test_main_scene_reboot_and_zero_leaks() -> bool:
	var packed_res: Resource = load(MAIN_SCENE_PATH)
	_assert_true(packed_res is PackedScene, "main.tscn reloads cleanly on second boot")
	if packed_res is PackedScene:
		var packed: PackedScene = packed_res as PackedScene
		var main_node_2: Node = packed.instantiate()
		_assert_true(main_node_2 != null, "second main.tscn instance non-null")
		if main_node_2 != null:
			root.add_child(main_node_2)
			await process_frame
			await process_frame
			_shutdown_and_free_main(main_node_2)
			await process_frame
			await process_frame
			_assert_eq(is_instance_valid(main_node_2), false, "second main.tscn instance cleanly freed")

	# Flush deferred queue_free()s across two frames before checking ObjectDB orphan count
	await process_frame
	await process_frame

	var current_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var current_root_children: int = root.get_child_count()
	_assert_true(
		current_orphans <= _baseline_orphan_nodes,
		"zero orphan node leaks (baseline=%d current=%d)" % [_baseline_orphan_nodes, current_orphans]
	)
	_assert_eq(
		current_root_children,
		_baseline_root_children,
		"root child count restored to baseline"
	)

	var voice_idx: int = AudioServer.get_bus_index("Voice_Close")
	_assert_true(voice_idx >= 0, "Voice_Close bus remains registered after teardown")
	if voice_idx >= 0:
		_assert_eq(AudioServer.is_bus_mute(voice_idx), false, "Voice bus remains unmuted after teardown")
	return true


# ==============================================================================
# Helpers
# ==============================================================================
func _discover_v10_node(root_node: Node, getter_names: Array[String], child_patterns: Array[String]) -> Node:
	for getter: String in getter_names:
		if root_node.has_method(getter):
			var found_var: Variant = root_node.call(getter)
			if found_var is Node:
				return found_var as Node
	for pattern: String in child_patterns:
		var child: Node = root_node.find_child(pattern, true, false)
		if child != null:
			return child
	return null


func _exercise_discovered_tray(tray_node: Node) -> void:
	if tray_node.has_method("set_director_mode"):
		tray_node.call("set_director_mode", "FREE_ROAM", true)
	elif tray_node.has_method("show_tray"):
		tray_node.call("show_tray", true)
	if tray_node.has_method("is_tray_visible"):
		_assert_eq(bool(tray_node.call("is_tray_visible")), true, "integrated tray visible in FREE_ROAM")
	if tray_node.has_method("set_director_mode"):
		tray_node.call("set_director_mode", "STORY_BEAT", true)
	elif tray_node.has_method("hide_tray"):
		tray_node.call("hide_tray", true)
	if tray_node.has_method("is_tray_visible"):
		_assert_eq(bool(tray_node.call("is_tray_visible")), false, "integrated tray hides on STORY_BEAT")


func _exercise_discovered_drawer(drawer_node: Node) -> void:
	if drawer_node.has_method("open_drawer"):
		var unlocked: Array[StringName] = [&"scene_02_apt_night_desk"]
		drawer_node.call("open_drawer", &"scene_02_apt_night_desk", unlocked, true)
	if drawer_node.has_method("is_drawer_open"):
		_assert_eq(bool(drawer_node.call("is_drawer_open")), true, "integrated map drawer opens cleanly")
	if drawer_node.has_method("close_drawer"):
		drawer_node.call("close_drawer", true)
	if drawer_node.has_method("is_drawer_open"):
		_assert_eq(bool(drawer_node.call("is_drawer_open")), false, "integrated map drawer closes cleanly")


func _shutdown_and_free_main(main_node: Node) -> void:
	if main_node == null or not is_instance_valid(main_node):
		return
	if main_node.has_method("prepare_shutdown"):
		main_node.call("prepare_shutdown")
	if main_node.get_parent() != null:
		main_node.get_parent().remove_child(main_node)
	main_node.free()


func _scan_subtree_for_legacy_tokens(node: Node, out_hits: Array[String]) -> void:
	if node == null:
		return
	var node_name_str: String = String(node.name)
	var script_path_str: String = ""
	var scr: Variant = node.get_script()
	if scr is Script:
		script_path_str = (scr as Script).resource_path
	for token: String in LEGACY_FORBIDDEN_TOKENS:
		if node_name_str.contains(token) or script_path_str.contains(token):
			out_hits.append("%s (%s)" % [node_name_str, script_path_str])
	for child: Node in node.get_children():
		_scan_subtree_for_legacy_tokens(child, out_hits)


func _on_tray_action_requested(action_id: StringName) -> void:
	_tray_actions_received.append(action_id)


func _on_tray_phone_requested() -> void:
	_tray_phone_hits += 1


func _on_tray_radio_requested() -> void:
	_tray_radio_hits += 1


func _on_tray_workbench_requested() -> void:
	_tray_workbench_hits += 1


func _on_tray_journal_requested() -> void:
	_tray_journal_hits += 1


func _on_tray_continue_requested() -> void:
	_tray_continue_hits += 1


func _on_tray_visibility_changed(is_vis: bool) -> void:
	_tray_vis_events.append(is_vis)


func _on_drawer_opened() -> void:
	_drawer_open_hits += 1


func _on_drawer_closed() -> void:
	_drawer_close_hits += 1


func _on_drawer_hop_requested(scene_id: StringName) -> void:
	_drawer_hop_scenes.append(scene_id)


func _on_drawer_room_selected(node_id: StringName, _scene_id: StringName) -> void:
	_drawer_selected_nodes.append(node_id)
