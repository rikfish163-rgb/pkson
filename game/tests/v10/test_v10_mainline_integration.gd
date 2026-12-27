# res://tests/v10/test_v10_mainline_integration.gd
# End-to-end regression for v10 mandatory mainline integration.
#
# Verifies:
#   1. All six route programs cover every safe v10 content category and data set,
#      with acyclic beat graphs and unique per-chapter beat ids.
#   2. Family boundary lock removes unsafe phone threads/voices/terms across all routes.
#   3. Choice pagination (>3 choices), visible reply/consequence hold, and continue feedback.
#   4. Real MainSceneController reaching prologue gate, replying to a choice, pausing inside
#      the gate, resuming at the next unfinished chapter, and returning to core Act I.
#   5. Full six-gate journey to the finale and the post-finale keepsake easter egg.
#
# Run:
#   godot --headless --audio-driver Dummy --path /home/dianrobot/pkson/game \
#     --script res://tests/v10/test_v10_mainline_integration.gd
extends SceneTree

const MAIN_SCENE_PATH: String = "res://scenes/main.tscn"
const ROUTES: Array[String] = ["chen", "zhen", "zhou", "qiao", "gu", "self"]
const EXPECTED_GATES: Array[String] = [
	"prologue_extension",
	"act1_deep_evening",
	"act2_blackout_encounter",
	"act3_dusk_care",
	"act4_morning_gesture",
	"epilogue_afterglow",
]
const FAMILY_TERMS: Array[String] = [
	"父母", "妈妈", "爸爸", "回家", "和解", "原谅", "他们其实",
]

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []
var _case_results: Array[Dictionary] = []


func _initialize() -> void:
	await _run_all()
	var verdict: String = "PASS" if (_failed == 0 and _passed > 0) else "FAIL"
	var summary: Dictionary = {
		"suite": "test_v10_mainline_integration",
		"verdict": verdict,
		"assertions_passed": _passed,
		"assertions_failed": _failed,
		"cases": _case_results,
		"failures": _failures,
	}
	print(JSON.stringify(summary, "  "))
	quit(1 if _failed > 0 or _passed == 0 else 0)


func _run_all() -> void:
	await process_frame
	_clear_save_slots()
	var test_names: Array[String] = [
		"test_all_route_programs_cover_v10_content",
		"test_family_boundary_lock_filters_all_route_programs",
		"test_all_mainline_voice_beats_resolve_to_packaged_audio",
		"test_choice_pagination_and_visible_reply_feedback",
		"test_main_scene_gate_choice_save_resume_and_act1_return",
		"test_full_six_gate_journey_and_keepsake_easter_egg",
	]
	for test_name: String in test_names:
		var before_pass: int = _passed
		var before_fail: int = _failed
		var finished: Variant = await call(test_name)
		if finished != true:
			_record_fail("%s did not finish cleanly (runtime error?)" % test_name)
		var case_passed: int = _passed - before_pass
		var case_failed: int = _failed - before_fail
		_case_results.append({
			"name": test_name,
			"passed": case_passed,
			"failed": case_failed,
			"status": "PASS" if case_failed == 0 and case_passed > 0 else "FAIL",
		})


func _assert_true(condition: bool, label: String) -> void:
	if condition:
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


func _clear_save_slots() -> void:
	var saves_dir: String = ProjectSettings.globalize_path("user://saves")
	for slot_name: String in ["slot_1.json", "slot_1.json.tmp", "slot_1.json.bak"]:
		var path: String = saves_dir.path_join(slot_name)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


# ------------------------------------------------------------------------------
# 1. Complete program coverage across all six routes
# ------------------------------------------------------------------------------

func test_all_route_programs_cover_v10_content() -> bool:
	var registry: V10ContentRegistry = V10ContentRegistry.new("res://data/v10")
	registry.load_all()
	var director: V10MainlineDirector = V10MainlineDirector.new()
	root.add_child(director)
	director.configure(registry, null, null)

	for route: String in ROUTES:
		var summary: Dictionary = director.get_program_summary(route, false)
		var gates: Dictionary = summary.get("gates", {}) as Dictionary
		var categories: Dictionary = summary.get("categories", {}) as Dictionary
		var coverage: Dictionary = summary.get("coverage", {}) as Dictionary
		var gate_order: Array = summary.get("gate_order", []) as Array

		_assert_eq(gate_order.size(), 6, "%s program has six mainline gates" % route)
		for gate_id: String in EXPECTED_GATES:
			_assert_true(gates.has(gate_id), "%s program includes gate %s" % [route, gate_id])
			_assert_true(int((gates.get(gate_id, {}) as Dictionary).get("beat_count", 0)) > 20, "%s gate %s carries real playable beats" % [route, gate_id])

		for category: String in [
			"route", "interlude", "vignette", "dialogue", "encounter", "explore",
			"ritual", "phone", "moment", "radio", "callback", "keepsake", "album",
			"diary", "epilogue",
		]:
			_assert_true(int(categories.get(category, 0)) > 0, "%s mainline program includes category %s" % [route, category])

		_assert_eq((coverage.get("route_chapter_ids", []) as Array).size(), 6, "%s includes six route chapters" % route)
		_assert_eq((coverage.get("interlude_ids", []) as Array).size(), 1, "%s includes its route interlude" % route)
		_assert_eq((coverage.get("vignette_ids", []) as Array).size(), 6, "%s includes all six vignettes" % route)
		_assert_eq((coverage.get("encounter_ids", []) as Array).size(), 6, "%s includes all six street encounters" % route)
		_assert_eq((coverage.get("radio_program_ids", []) as Array).size(), 9, "%s includes all nine radio programs" % route)
		_assert_eq((coverage.get("radio_segment_ids", []) as Array).size(), 132, "%s includes all 132 radio segments" % route)
		_assert_eq((coverage.get("ritual_ids", []) as Array).size(), 30, "%s includes all 30 domestic rituals" % route)
		_assert_eq((coverage.get("micro_action_pack_ids", []) as Array).size(), 9, "%s includes all nine micro-action packs" % route)
		_assert_eq((coverage.get("diary_ids", []) as Array).size(), 60, "%s includes all 60 diary reflections" % route)
		_assert_eq((coverage.get("album_entry_ids", []) as Array).size(), 56, "%s includes all 56 companion album entries" % route)
		_assert_eq((coverage.get("keepsake_ids", []) as Array).size(), 56, "%s includes all 56 keepsake stories" % route)
		_assert_eq((coverage.get("explore_scene_ids", []) as Array).size(), 10, "%s includes all ten exploration scenes" % route)
		_assert_eq((coverage.get("hotspot_ids", []) as Array).size(), 111, "%s includes every hotspot" % route)
		_assert_eq((coverage.get("guided_whisper_ids", []) as Array).size(), 40, "%s includes all 40 guided whispers" % route)
		_assert_eq((coverage.get("linger_thought_ids", []) as Array).size(), 120, "%s includes all 120 linger thoughts" % route)
		_assert_eq((coverage.get("noticeboard_ids", []) as Array).size(), 20, "%s includes all 20 noticeboard notes" % route)
		_assert_eq((coverage.get("ambient_event_ids", []) as Array).size(), 48, "%s includes all 48 ambient micro-events" % route)
		_assert_eq((coverage.get("moment_ids", []) as Array).size(), 18, "%s includes all 18 Moments posts" % route)
		_assert_eq((coverage.get("epilogue_ending_ids", []) as Array).size(), 1, "%s includes its selected epilogue ending" % route)
		_assert_true((coverage.get("phone_thread_ids", []) as Array).size() >= 20, "%s includes route-safe WeChat threads" % route)
		_assert_true((coverage.get("dialogue_ids", []) as Array).size() >= 3, "%s includes universal and route deep conversations" % route)
		_assert_true((coverage.get("callback_ids", []) as Array).size() >= 3, "%s includes route callbacks" % route)
		_assert_true(int(summary.get("beat_count", 0)) >= 2000, "%s mainline program is substantial (%s beats)" % [route, str(summary.get("beat_count", 0))])
		_assert_true(int(summary.get("choice_count", 0)) >= 300, "%s mainline program has authored choices" % route)

		var graph_errors: int = 0
		var duplicate_errors: int = 0
		for gate_id: String in EXPECTED_GATES:
			var chapters: Array[Dictionary] = director.build_gate_program(gate_id, route, false)
			for chapter: Dictionary in chapters:
				var beats: Array = chapter.get("beats", []) as Array
				var id_to_idx: Dictionary = {}
				for i: int in range(beats.size()):
					var bid: String = String((beats[i] as Dictionary).get("beat_id", ""))
					if bid.is_empty() or id_to_idx.has(bid):
						duplicate_errors += 1
					id_to_idx[bid] = i
				for beat_var: Variant in beats:
					var beat: Dictionary = beat_var as Dictionary
					var choices: Array = beat.get("choices", []) as Array
					if choices.is_empty():
						var next_id: String = String(beat.get("next", ""))
						if not next_id.is_empty() and not id_to_idx.has(next_id):
							graph_errors += 1
					else:
						for choice_var: Variant in choices:
							if not (choice_var is Dictionary):
								graph_errors += 1
								continue
							var c_next: String = String((choice_var as Dictionary).get("next", ""))
							if not c_next.is_empty() and not id_to_idx.has(c_next):
								graph_errors += 1
				if _chapter_graph_has_cycle(beats, id_to_idx):
					graph_errors += 1
		_assert_eq(graph_errors, 0, "%s program has zero broken next pointers or beat-graph cycles" % route)
		_assert_eq(duplicate_errors, 0, "%s chapters have unique beat ids" % route)

	director.queue_free()
	await process_frame
	return true


func _chapter_graph_has_cycle(beats: Array, id_to_idx: Dictionary) -> bool:
	var colors: Dictionary = {}
	for i: int in range(beats.size()):
		if int(colors.get(i, 0)) == 0 and _graph_dfs(beats, i, colors, id_to_idx):
			return true
	return false


func _graph_dfs(beats: Array, start: int, colors: Dictionary, id_to_idx: Dictionary) -> bool:
	colors[start] = 1
	var beat: Dictionary = beats[start] as Dictionary
	var targets: Array[int] = []
	var choices: Array = beat.get("choices", []) as Array
	if not choices.is_empty():
		for choice_var: Variant in choices:
			if choice_var is Dictionary:
				var nid: String = String((choice_var as Dictionary).get("next", ""))
				if not nid.is_empty() and id_to_idx.has(nid):
					targets.append(int(id_to_idx[nid]))
		if targets.is_empty() and start + 1 < beats.size():
			targets.append(start + 1)
	else:
		var beat_next: String = String(beat.get("next", ""))
		if not beat_next.is_empty() and id_to_idx.has(beat_next):
			targets.append(int(id_to_idx[beat_next]))
		elif not bool(beat.get("end", false)) and start + 1 < beats.size():
			targets.append(start + 1)
	for target_idx: int in targets:
		var color: int = int(colors.get(target_idx, 0))
		if color == 1:
			return true
		if color == 0 and _graph_dfs(beats, target_idx, colors, id_to_idx):
			return true
	colors[start] = 2
	return false


# ------------------------------------------------------------------------------
# 2. Family boundary lock filtering
# ------------------------------------------------------------------------------

func test_family_boundary_lock_filters_all_route_programs() -> bool:
	var registry: V10ContentRegistry = V10ContentRegistry.new("res://data/v10")
	registry.load_all()
	var director: V10MainlineDirector = V10MainlineDirector.new()
	root.add_child(director)
	director.configure(registry, null, null)

	for route: String in ROUTES:
		var unlocked: Dictionary = director.get_program_summary(route, false)
		var locked: Dictionary = director.get_program_summary(route, true)
		var unlocked_phone: int = (unlocked.get("coverage", {}) as Dictionary).get("phone_thread_ids", []).size()
		var locked_phone: int = (locked.get("coverage", {}) as Dictionary).get("phone_thread_ids", []).size()
		_assert_true(locked_phone < unlocked_phone, "%s boundary lock removes unsafe phone threads" % route)
		_assert_eq((locked.get("coverage", {}) as Dictionary).get("vignette_ids", []).size(), 6, "%s locked mode keeps all safe vignettes" % route)
		_assert_eq((locked.get("coverage", {}) as Dictionary).get("hotspot_ids", []).size(), 111, "%s locked mode keeps all safe scene details" % route)

		var violations: int = 0
		for gate_id: String in EXPECTED_GATES:
			var chapters: Array[Dictionary] = director.build_gate_program(gate_id, route, true)
			for chapter: Dictionary in chapters:
				for beat_var: Variant in (chapter.get("beats", []) as Array):
					if not (beat_var is Dictionary):
						continue
					var beat: Dictionary = beat_var as Dictionary
					if not bool(beat.get("family_boundary_safe", true)):
						violations += 1
					if bool(beat.get("boundary_skip", false)):
						violations += 1
					var voice_key: String = String(beat.get("voice_key", beat.get("character_voice_key", ""))).to_lower()
					if voice_key.contains("home_voice") or voice_key == "mother" or voice_key == "father":
						violations += 1
					var text_blob: String = String(beat.get("subtitle", "")) + " " + String(beat.get("thought_text", ""))
					for term: String in FAMILY_TERMS:
						if text_blob.contains(term):
							violations += 1
					for choice_var: Variant in (beat.get("choices", []) as Array):
						if not (choice_var is Dictionary):
							continue
						var choice: Dictionary = choice_var as Dictionary
						if not bool(choice.get("family_boundary_safe", true)):
							violations += 1
						var choice_blob: String = (
							String(choice.get("label_text", "")) + " " +
							String(choice.get("reply_subtitle", "")) + " " +
							String(choice.get("reply_thought", ""))
						)
						for term: String in FAMILY_TERMS:
							if choice_blob.contains(term):
								violations += 1
		_assert_eq(violations, 0, "%s locked program leaks zero family-boundary content" % route)
		var locked_chapters_ok: bool = true
		for gate_id: String in EXPECTED_GATES:
			if director.build_gate_program(gate_id, route, true).is_empty():
				locked_chapters_ok = false
		_assert_true(locked_chapters_ok, "%s locked mode still populates all six gates" % route)

	director.queue_free()
	await process_frame
	return true


# ------------------------------------------------------------------------------
# 2b. Every mainline voice/radio/WeChat beat resolves to a packaged real OGG
# ------------------------------------------------------------------------------

func test_all_mainline_voice_beats_resolve_to_packaged_audio() -> bool:
	var registry: V10ContentRegistry = V10ContentRegistry.new("res://data/v10")
	registry.load_all()
	var bridge: V10AudioBridge = V10AudioBridge.new()
	root.add_child(bridge)
	bridge.load_all_manifests()
	var director: V10MainlineDirector = V10MainlineDirector.new()
	root.add_child(director)
	director.configure(registry, null, null)

	var voice_total: int = 0
	var voice_resolved: int = 0
	var radio_total: int = 0
	var radio_resolved: int = 0
	var reply_voice_total: int = 0
	var reply_voice_resolved: int = 0
	for route: String in ROUTES:
		for gate_id: StringName in V10MainlineDirector.GATE_ORDER:
			for chapter: Dictionary in director.build_gate_program(String(gate_id), route, false):
				for beat_var: Variant in (chapter.get("beats", []) as Array):
					if not (beat_var is Dictionary):
						continue
					var beat: Dictionary = beat_var as Dictionary
					var has_voice: bool = false
					for key: String in ["v10_voice_line_id", "voice_id", "voice_key", "voice_res_path"]:
						if not String(beat.get(key, "")).strip_edges().is_empty():
							has_voice = true
					if has_voice:
						voice_total += 1
						var payload: Dictionary = {}
						if beat.get("audio_payload") is Dictionary:
							payload = beat.get("audio_payload") as Dictionary
						var hint: Dictionary = beat.duplicate(true)
						for p_key: Variant in payload.keys():
							if not hint.has(p_key):
								hint[p_key] = payload[p_key]
						var lookup_key: String = String(beat.get(
							"v10_voice_line_id",
							beat.get("voice_id", beat.get("voice_key", beat.get("beat_id", "")))
						))
						var resolved_path: String = String(bridge.resolve_v10_voice_path(StringName(lookup_key), hint))
						if not resolved_path.is_empty() and (FileAccess.file_exists(resolved_path) or ResourceLoader.exists(resolved_path)):
							voice_resolved += 1
						if String(beat.get("audio_channel", "")) == "radio":
							radio_total += 1
							if not resolved_path.is_empty():
								radio_resolved += 1
					for choice_var: Variant in (beat.get("choices", []) as Array):
						if not (choice_var is Dictionary):
							continue
						var choice: Dictionary = choice_var as Dictionary
						var reply_voice_id: String = String(choice.get("reply_voice_line_id", "")).strip_edges()
						if reply_voice_id.is_empty():
							continue
						reply_voice_total += 1
						var reply_path: String = String(bridge.resolve_v10_voice_path(StringName(reply_voice_id), choice))
						if reply_path.is_empty() and not String(choice.get("reply_voice_key", "")).is_empty():
							reply_path = String(bridge.resolve_v10_voice_path(StringName(String(choice.get("reply_voice_key", ""))), choice))
						if not reply_path.is_empty() and (FileAccess.file_exists(reply_path) or ResourceLoader.exists(reply_path)):
							reply_voice_resolved += 1
	_assert_true(voice_total >= 2000, "all six route programs contain a rich real-voice footprint (%s beats)" % str(voice_total))
	_assert_eq(voice_resolved, voice_total, "every route mainline voice/radio/WeChat beat resolves to a packaged real OGG")
	_assert_eq(radio_resolved, radio_total, "all scheduled radio beats resolve to real collected-voice audio")
	_assert_true(reply_voice_total >= 50, "authored choice replies carry real voice lines")
	_assert_eq(reply_voice_resolved, reply_voice_total, "every authored choice reply voice resolves to a packaged OGG")
	bridge.queue_free()
	director.queue_free()
	await process_frame
	return true


# ------------------------------------------------------------------------------
# 3. Choice pagination, reply hold, and explicit feedback
# ------------------------------------------------------------------------------

func test_choice_pagination_and_visible_reply_feedback() -> bool:
	var host: Control = Control.new()
	host.size = Vector2(1280.0, 720.0)
	root.add_child(host)
	var subtitle: MinimalSubtitleBar = MinimalSubtitleBar.new()
	var choices: ChoicePills = ChoicePills.new()
	var presenter: RichDialoguePresenter = RichDialoguePresenter.new()
	host.add_child(subtitle)
	host.add_child(choices)
	host.add_child(presenter)
	await process_frame
	presenter.bind_hud_anchors(subtitle, choices, null)
	presenter.set_family_boundary_locked(false)
	presenter.set_reduced_motion(true)
	choices.set_reduced_motion(true)
	subtitle.set_reduced_motion(true)

	var chapter: Dictionary = {
		"chapter_id": "test_pagination_chapter",
		"title": "选择反馈测试",
		"beats": [
			{
				"beat_id": "choose_one",
				"kind": "choice",
				"subtitle": "雨还在下，你想怎么回去？",
				"thought_text": "先听听自己更想选哪一个。",
				"duration_sec": 1.8,
				"family_boundary_safe": true,
				"choices": [
					{"choice_id": "c1", "label_text": "走骑楼", "reply_subtitle": "屋檐把雨挡在外面。", "reply_thought": "鞋尖还是湿了一点。", "family_boundary_safe": true},
					{"choice_id": "c2", "label_text": "等雨小点", "reply_subtitle": "你在门口站了一会儿。", "reply_thought": "雨声慢慢匀了。", "family_boundary_safe": true},
					{"choice_id": "c3", "label_text": "借把伞", "reply_subtitle": "老板递来一把旧伞。", "reply_thought": "伞柄被很多人握得发亮。", "family_boundary_safe": true},
					{"choice_id": "c4", "label_text": "慢慢走", "reply_subtitle": "雨点落在肩上，很轻。", "reply_thought": "路灯把水洼照成一地碎金。", "family_boundary_safe": true},
				],
			},
			{
				"beat_id": "after_choice",
				"kind": "dialogue",
				"subtitle": "巷口的灯还亮着。",
				"thought_text": "你继续往前走。",
				"duration_sec": 1.6,
				"family_boundary_safe": true,
			},
		],
	}
	var started: bool = presenter.present_mainline_chapter(chapter, true)
	_assert_true(started, "mainline chapter presents in RichDialoguePresenter")
	_assert_eq(choices.get_active_pill_count(), 3, "four authored choices paginate into three pills")
	var page_one_buttons: Array[Button] = choices.get_choice_buttons()
	_assert_true(page_one_buttons.size() == 3 and page_one_buttons[2].text == "还有选择", "the third pill opens the remaining choice page")

	presenter.select_sequence_choice(&"__v10_more_choices__", true)
	var page_two_buttons: Array[Button] = choices.get_choice_buttons()
	_assert_eq(page_two_buttons.size(), 2, "second page keeps the remaining two authored choices")
	_assert_true(page_two_buttons[0].text == "借把伞" and page_two_buttons[1].text == "慢慢走", "no authored choice is dropped during pagination")

	page_two_buttons[0].pressed.emit()
	_assert_true(presenter.is_showing_sequence_reply(), "choice enters the visible reply phase")
	_assert_true(presenter.get_sequence_reply_hold_sec() >= 0.9, "reply hold lasts long enough to read")
	_assert_true(subtitle.has_active_subtitle(), "reply subtitle stays on screen")
	_assert_eq(String(subtitle.get("_raw_line_text")), "老板递来一把旧伞。", "reply subtitle shows the authored response")
	_assert_true(presenter.has_active_thought(), "authored consequence remains visible in the thought layer")
	_assert_eq(presenter.get_sequence_beat_index(), 0, "next beat does not overwrite the reply immediately")
	_assert_true(choices.visible and choices.get_active_pill_count() == 2, "selected choice pills remain visible during feedback")
	var reply_buttons: Array[Button] = choices.get_choice_buttons()
	_assert_true(reply_buttons[0].disabled and reply_buttons[1].disabled, "selected pills lock while the reply is held")

	var moved: bool = presenter.complete_sequence_reply(true)
	_assert_true(moved, "completing the reply advances to the next beat")
	_assert_eq(presenter.get_sequence_beat_index(), 1, "sequence advances after the reply hold")
	_assert_true(subtitle.has_active_subtitle() and String(subtitle.get("_raw_line_text")) == "巷口的灯还亮着。", "next beat appears after reply feedback completes")
	_assert_eq(choices.get_active_pill_count(), 1, "non-choice beat exposes a visible continue button")

	var advance_hits: Array[bool] = []
	presenter.sequence_advance_requested.connect(func() -> void: advance_hits.append(true))
	var continue_buttons: Array[Button] = choices.get_choice_buttons()
	if not continue_buttons.is_empty():
		continue_buttons[0].pressed.emit()
	_assert_eq(advance_hits.size(), 1, "pressing continue emits immediate feedback")

	presenter.stop_sequence(true)
	host.queue_free()
	await process_frame
	return true


# ------------------------------------------------------------------------------
# 4. Main scene gate entry, reply hold, save/resume and return to Act I
# ------------------------------------------------------------------------------

func test_main_scene_gate_choice_save_resume_and_act1_return() -> bool:
	_clear_save_slots()
	var runtime: Node = root.get_node("StoryRuntime")
	runtime.call("set_instant_holds_for_tests", true)
	var main: MainSceneController = (load(MAIN_SCENE_PATH) as PackedScene).instantiate() as MainSceneController
	root.add_child(main)
	await process_frame
	await _drive_core_until_gate(main, runtime)
	_assert_eq(String(runtime.call("get_waiting_v10_mainline_gate_id")), "prologue_extension", "prologue reaches mandatory v10 gate")
	_assert_true(main.call("_is_v10_mainline_active"), "v10 mainline director becomes active at the gate")

	var presenter: RichDialoguePresenter = main.get_rich_dialogue_presenter() as RichDialoguePresenter
	var director: Node = main.get_v10_mainline_director()
	var first_chapter_id: String = String(director.call("get_current_chapter_id"))
	_assert_true(first_chapter_id.begins_with("route_"), "first gate chapter is the active route chapter")
	_assert_true(presenter.is_sequence_active() and presenter.get_sequence_kind() == &"mainline", "mainline chapter plays through RichDialoguePresenter")
	_assert_true(main.get_subtitle_bar().has_active_subtitle(), "chapter title/intro subtitle is visible immediately")
	_assert_eq(main.get_choice_pills().get_active_pill_count(), 1, "chapter intro exposes a clear enter/continue action")

	var audio_node: Node = root.get_node("AudioStage")
	var sync_checked: bool = false
	for i: int in range(40):
		if presenter.is_waiting_for_sequence_choice() or not presenter.is_sequence_active():
			break
		var current_audio_beat: Dictionary = presenter.get_current_sequence_beat()
		var current_choices: Array = current_audio_beat.get("choices", []) as Array
		var beat_has_voice: bool = (
			not String(current_audio_beat.get("v10_voice_line_id", "")).strip_edges().is_empty()
			and int(current_audio_beat.get("voice_chunk_count", 1)) == 1
			and String(current_audio_beat.get("audio_channel", "")).is_empty()
		)
		if current_choices.is_empty() and beat_has_voice:
			var actual_audio_sec: float = float(audio_node.call("get_active_voice_duration_sec"))
			var planned_audio_sec: float = float(current_audio_beat.get("duration_sec", 0.0))
			if actual_audio_sec > planned_audio_sec + 0.4:
				_assert_true(
					float(main.get("_v10_mainline_wait_sec")) >= actual_audio_sec + 0.1,
					"mainline subtitle wait extends to the real OGG voice duration"
				)
				sync_checked = true
		presenter.call("advance_sequence", true)
	_assert_true(sync_checked, "mainline route encountered and verified a real voice longer than its authored beat duration")
	_assert_true(presenter.is_waiting_for_sequence_choice(), "route chapter reaches an authored choice")
	var choice_beat: Dictionary = presenter.get_current_sequence_beat()
	var choice_index_before: int = presenter.get_sequence_beat_index()
	var choice_list: Array = choice_beat.get("choices", []) as Array
	_assert_true(choice_list.size() >= 2, "route choice presents multiple authored options")
	var chosen_id: StringName = StringName(String((choice_list[0] as Dictionary).get("choice_id", "")))
	var chosen_data: Dictionary = choice_list[0] as Dictionary

	var buttons_before: Array[Button] = main.get_choice_pills().get_choice_buttons()
	var press_idx: int = 0
	for i: int in range(buttons_before.size()):
		if buttons_before[i].text == String(chosen_data.get("label_text", "")):
			press_idx = i
			break
	buttons_before[press_idx].pressed.emit()
	_assert_true(presenter.is_showing_sequence_reply(), "clicking a choice opens the visible consequence reply")
	_assert_true(main.get_subtitle_bar().has_active_subtitle(), "choice response remains on the subtitle bar instead of being overwritten")
	_assert_true(presenter.has_active_thought(), "choice consequence appears in the thought layer")
	_assert_true(main.get_choice_pills().get_active_pill_count() > 0, "clicked pills stay visible during settle/reply feedback")
	var reply_hold: float = presenter.get_sequence_reply_hold_sec()
	_assert_true(reply_hold >= 0.9, "reply hold duration is readable")

	# Main controller owns the reply timer and advances only after the hold.
	main.call("_step_v10_mainline", reply_hold + 0.2)
	_assert_true(not presenter.is_showing_sequence_reply(), "controller timer completes the reply phase after its hold")
	_assert_true(presenter.get_sequence_beat_index() > choice_index_before, "reply completion advances to the next beat index")

	# Finish exactly the first chapter, then save mid-gate.
	var guard: int = 0
	while String(director.call("get_current_chapter_id")) == first_chapter_id and guard < 500:
		guard += 1
		_drive_one_presenter_step(presenter)
		if not presenter.is_sequence_active() or bool(main.call("_is_v10_mainline_active")) == false:
			break
	var second_chapter_id: String = String(director.call("get_current_chapter_id"))
	_assert_true(not second_chapter_id.is_empty() and second_chapter_id != first_chapter_id, "first route chapter completes and the next chapter starts")
	_assert_true(bool(runtime.call("has_v10_chapter_completed", first_chapter_id)), "completed chapter progress is committed to the save profile")

	main.prepare_shutdown()
	main.queue_free()
	await process_frame
	await process_frame

	var main_resumed: MainSceneController = (load(MAIN_SCENE_PATH) as PackedScene).instantiate() as MainSceneController
	root.add_child(main_resumed)
	await process_frame
	var continue_button: Button = main_resumed.get_title_screen().find_child("ContinueButton", true, false) as Button
	_assert_true(continue_button != null and not continue_button.disabled, "saved mid-gate run exposes Continue")
	continue_button.pressed.emit()
	await process_frame
	var resumed_director: Node = main_resumed.get_v10_mainline_director()
	var resumed_presenter: RichDialoguePresenter = main_resumed.get_rich_dialogue_presenter() as RichDialoguePresenter
	_assert_true(main_resumed.call("_is_v10_mainline_active"), "Continue re-enters the v10 gate without replaying the finished core event")
	_assert_eq(String(resumed_director.call("get_current_chapter_id")), second_chapter_id, "resume skips the completed chapter and opens the next unfinished one")
	_assert_eq(resumed_presenter.get_sequence_id(), second_chapter_id, "resumed presenter shows the unfinished chapter directly")

	# Drain the rest of the prologue gate and prove return to core Act I.
	var drain_guard: int = 0
	while bool(main_resumed.call("_is_v10_mainline_active")) and drain_guard < 1000:
		drain_guard += 1
		if resumed_presenter.is_sequence_active():
			_drive_one_presenter_step(resumed_presenter)
		else:
			await process_frame
	await process_frame
	_assert_true(bool(runtime.call("has_v10_gate_completed", &"prologue_extension")), "prologue v10 gate marks completed")
	_assert_true(not bool(runtime.call("is_waiting_v10_mainline_gate")), "StoryRuntime leaves the gate hold after completion")
	var current_event: SceneEventDef = runtime.call("current_event") as SceneEventDef
	_assert_true(current_event != null and current_event.event_id == &"A1_LIGHT_PHONE", "gate completion resumes core Act I at A1_LIGHT_PHONE")
	_assert_true(main_resumed.get_subtitle_bar().has_active_subtitle(), "core dialogue HUD returns when the gate ends")

	main_resumed.prepare_shutdown()
	main_resumed.queue_free()
	await process_frame
	await process_frame
	return true


# ------------------------------------------------------------------------------
# 5. Full six-gate journey + post-finale easter egg in actual MainSceneController
# ------------------------------------------------------------------------------

func test_full_six_gate_journey_and_keepsake_easter_egg() -> bool:
	_clear_save_slots()
	var runtime: Node = root.get_node("StoryRuntime")
	runtime.call("set_instant_holds_for_tests", true)
	var main: MainSceneController = (load(MAIN_SCENE_PATH) as PackedScene).instantiate() as MainSceneController
	root.add_child(main)
	await process_frame
	var gates_seen: Array[String] = []
	runtime.connect("v10_mainline_gate_requested", func(gate_id: StringName) -> void:
		gates_seen.append(String(gate_id))
	)
	(main.get_title_screen().find_child("EnterButton", true, false) as Button).pressed.emit()
	var presenter: RichDialoguePresenter = main.get_rich_dialogue_presenter() as RichDialoguePresenter
	var iterations: int = 0
	var choices_selected: int = 0
	var idle_frames: int = 0
	while iterations < 10000:
		iterations += 1
		if bool(main.call("_is_v10_mainline_active")):
			if presenter.is_sequence_active():
				if presenter.is_waiting_for_sequence_choice():
					choices_selected += 1
					var beat_now: Dictionary = presenter.get_current_sequence_beat()
					var options: Array = beat_now.get("choices", []) as Array
					if options.is_empty():
						break
					var pick: StringName = StringName(String((options[0] as Dictionary).get("choice_id", "")))
					presenter.call("select_sequence_choice", pick, true)
					if presenter.is_showing_sequence_reply():
						presenter.call("complete_sequence_reply", true)
				elif presenter.is_showing_sequence_reply():
					presenter.call("complete_sequence_reply", true)
				else:
					presenter.call("advance_sequence", true)
			else:
				idle_frames += 1
				await process_frame
				if idle_frames > 50:
					break
			continue
		var finale: FinaleMontageView = main.get_finale_view()
		if finale != null and finale.is_playing():
			break
		var snapshot: WarmthLedgerState = runtime.call("snapshot") as WarmthLedgerState
		if snapshot.journey_completed:
			break
		if bool(runtime.call("is_in_free_roam_window")):
			if main.is_in_v10_free_roam():
				main.exit_v10_free_roam(true)
			else:
				runtime.call("advance_beat")
			continue
		if bool(runtime.call("is_in_silence_hold")):
			runtime.call("step_holds", 10.0)
			continue
		var beat: DialogueBeat = runtime.call("current_beat") as DialogueBeat
		if beat == null:
			idle_frames += 1
			await process_frame
			if idle_frames > 200:
				break
			continue
		idle_frames = 0
		if not beat.choices.is_empty():
			runtime.call("submit_choice", beat.choices[0].choice_id)
		else:
			runtime.call("advance_beat")
	await process_frame

	_assert_eq(gates_seen, EXPECTED_GATES, "a complete player journey passes through all six v10 gates in order")
	_assert_true(choices_selected > 100, "the mainline journey contains over one hundred real choice beats")
	var final_state: WarmthLedgerState = runtime.call("snapshot") as WarmthLedgerState
	_assert_true(final_state.journey_completed, "the six-gate journey completes without dead ends")
	for gate_id: String in EXPECTED_GATES:
		_assert_true(bool(runtime.call("has_v10_gate_completed", StringName(gate_id))), "gate %s is persisted complete" % gate_id)

	var finale_view: FinaleMontageView = main.get_finale_view()
	_assert_true(finale_view != null and finale_view.is_playing(), "core finale montage opens after the v10 epilogue gate")
	if finale_view != null:
		finale_view.advance_time(40.0)
		var stay_button: Button = finale_view.find_child("StayHereButton", true, false) as Button
		_assert_true(stay_button != null and stay_button.is_visible_in_tree(), "completed montage offers the stay/keepsake entry")
		stay_button.pressed.emit()
		await process_frame
		await process_frame
		_assert_true(main.is_in_v10_free_roam(), "staying remains in the morning room")
		_assert_true(bool(main.call("_is_v10_mainline_active")), "staying automatically starts the v10 keepsake easter egg")
		_assert_eq(presenter.get_sequence_id(), "v10_afterglow_easter_egg", "easter egg uses the dedicated afterglow chapter")
		_assert_true(presenter.get_sequence_beat_count() >= 7, "easter egg carries postcard/epilogue content before its final choices")

		# Choose the visible keepsake-writing option and verify the composer opens.
		var afterglow_guard: int = 0
		while bool(main.call("_is_v10_mainline_active")) and afterglow_guard < 80:
			afterglow_guard += 1
			if presenter.is_waiting_for_sequence_choice():
				var options_now: Array = presenter.get_current_sequence_beat().get("choices", []) as Array
				var write_id: StringName = &"afterglow_write"
				for option_var: Variant in options_now:
					if option_var is Dictionary and String((option_var as Dictionary).get("choice_id", "")) == "afterglow_write":
						write_id = &"afterglow_write"
				presenter.call("select_sequence_choice", write_id, true)
				if presenter.is_showing_sequence_reply():
					presenter.call("complete_sequence_reply", true)
			elif presenter.is_showing_sequence_reply():
				presenter.call("complete_sequence_reply", true)
			else:
				presenter.call("advance_sequence", true)
		await process_frame
		await process_frame
		_assert_true(main.get_v10_epilogue_letter_composer().call("is_composer_open"), "final easter-egg choice opens the real letter composer")
		_assert_true(not String(main.get("_v10_pending_epilogue_wax_phrase")).is_empty(), "carryout phrase is carried into the keepsake ritual")

	main.prepare_shutdown()
	main.queue_free()
	await process_frame
	await process_frame
	return true


# ------------------------------------------------------------------------------
# Shared playthrough helpers
# ------------------------------------------------------------------------------

func _drive_core_until_gate(main: MainSceneController, runtime: Node) -> void:
	var enter_button: Button = main.get_title_screen().find_child("EnterButton", true, false) as Button
	enter_button.pressed.emit()
	for i: int in range(400):
		if bool(runtime.call("is_waiting_v10_mainline_gate")):
			return
		if bool(runtime.call("is_in_free_roam_window")):
			if main.is_in_v10_free_roam():
				main.exit_v10_free_roam(true)
			else:
				runtime.call("advance_beat")
			continue
		if bool(runtime.call("is_in_silence_hold")):
			runtime.call("step_holds", 10.0)
			continue
		var beat: DialogueBeat = runtime.call("current_beat") as DialogueBeat
		if beat == null:
			break
		if not beat.choices.is_empty():
			runtime.call("submit_choice", beat.choices[0].choice_id)
		else:
			runtime.call("advance_beat")


func _drive_one_presenter_step(presenter: RichDialoguePresenter) -> void:
	if not presenter.is_sequence_active():
		return
	if presenter.is_waiting_for_sequence_choice():
		var beat_now: Dictionary = presenter.get_current_sequence_beat()
		var options: Array = beat_now.get("choices", []) as Array
		if options.is_empty():
			return
		var pick: StringName = StringName(String((options[0] as Dictionary).get("choice_id", "")))
		presenter.call("select_sequence_choice", pick, true)
		if presenter.is_showing_sequence_reply():
			presenter.call("complete_sequence_reply", true)
	elif presenter.is_showing_sequence_reply():
		presenter.call("complete_sequence_reply", true)
	else:
		presenter.call("advance_sequence", true)
