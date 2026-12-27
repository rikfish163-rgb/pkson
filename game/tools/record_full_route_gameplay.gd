extends SceneTree

## Full-route gameplay capture for 《给明天留一份》.
## Drives one real route through the core story, the five free-roam windows,
## both authored phrase turns, the voice note and the morning finale.

const MAIN_SCENE_PATH: String = "res://scenes/main.tscn"
const FRAME_HOLD_SEC: float = 1.0
const ROAM_HOLD_SEC: float = 2.0

var _main: MainSceneController = null
var _story: Node = null
var _phrase_turns: int = 0


func _initialize() -> void:
	_play.call_deferred()


func _play() -> void:
	var packed: PackedScene = load(MAIN_SCENE_PATH)
	_main = packed.instantiate() as MainSceneController
	root.add_child(_main)
	await process_frame
	await process_frame

	_story = root.get_node("StoryRuntime")
	_story.call("set_instant_holds_for_tests", true)
	var start: Button = _main.get_title_screen().find_child("EnterButton", true, false) as Button
	start.pressed.emit()

	for _step: int in range(900):
		await process_frame
		if _main.is_in_v10_free_roam():
			await _play_free_roam_window()
			continue

		var state: WarmthLedgerState = _story.call("snapshot")
		if state.journey_completed:
			break
		var beat: DialogueBeat = _story.call("current_beat")
		if beat == null:
			break

		if beat.has_meta(&"phrase_turn"):
			await _hold(FRAME_HOLD_SEC)
			await _stroke_phrase()
			_phrase_turns += 1
			await _hold(1.45)
			continue

		if beat.beat_id == &"a4_3_01":
			await _hold(FRAME_HOLD_SEC)
			var buttons: Array[Button] = _main.get_choice_pills().get_choice_buttons()
			buttons[1].pressed.emit()
			await _hold(1.45)
			continue

		if beat.choices.is_empty():
			_story.call("advance_beat")
		else:
			_main.get_choice_pills().get_choice_buttons()[0].pressed.emit()
		await _hold(FRAME_HOLD_SEC)

	assert(_phrase_turns == 2)
	assert(_story.call("snapshot").journey_completed)

	var finale: FinaleMontageView = _main.get_finale_view()
	finale.advance_time(30.0)
	await _hold(4.0)
	var stay: Button = finale.find_child("StayHereButton", true, false) as Button
	stay.pressed.emit()
	await _hold(3.0)
	_main.open_v10_drawer(&"epilogue", {})
	await _hold(3.0)
	_main.close_all_v10_drawers(true)
	await _hold(0.5)
	_main.open_v10_drawer(&"wax_seal", {
		"model_id": "heart_wax_seal_3d",
		"wax_seal_mode": true,
		"inscription": "给明天留一份。",
	})
	await _hold(3.0)
	_main.close_all_v10_drawers(true)
	await _hold(1.0)
	assert(_main.is_in_v10_free_roam())
	_main.prepare_shutdown()
	quit()


func _play_free_roam_window() -> void:
	var tray: Control = _main.get_free_roam_corner_tray()
	var director: Node = _main.get_free_roam_director()
	var room := StringName(_story.call("get_free_roam_scene_id"))
	var next: Button = tray.call("get_action_button", &"continue")
	if next.disabled:
		var hotspots: Array = director.call("get_scene_hotspots", room)
		for hotspot: Variant in hotspots:
			if hotspot is Dictionary:
				var hotspot_id := String(hotspot.get("hotspot_id", "")).strip_edges()
				if not hotspot_id.is_empty():
					director.call("inspect_hotspot", StringName(hotspot_id), true)
					await _hold(0.80)
		await process_frame
	assert(not next.disabled)
	await _hold(ROAM_HOLD_SEC)
	next.pressed.emit()
	await _hold(1.45)


func _stroke_phrase() -> void:
	await process_frame
	var phrase: Control = _main.get_choice_pills().find_child("PhraseStroke", true, false) as Control
	assert(phrase != null and phrase.is_visible_in_tree())
	var rect := phrase.get_global_rect()
	var start_pos := Vector2(rect.position.x + 5.0, rect.get_center().y)
	var end_pos := Vector2(rect.end.x - 5.0, rect.get_center().y)
	_push_mouse(start_pos, true)
	for index: int in range(18):
		var t := float(index + 1) / 18.0
		var pos := start_pos.lerp(end_pos, t)
		var motion := InputEventMouseMotion.new()
		motion.position = pos
		motion.global_position = pos
		motion.relative = pos - start_pos
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion, true)
		await process_frame
	_push_mouse(end_pos, false)


func _push_mouse(position: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	event.global_position = position
	event.pressed = pressed
	root.push_input(event, true)


func _hold(seconds: float) -> void:
	var frames := maxi(1, roundi(seconds * 30.0))
	for _i: int in range(frames):
		await process_frame
