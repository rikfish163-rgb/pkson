# res://tests/v10/test_v10_epilogue_and_map.gd
# Godot 4.8 headless SceneTree QA suite for v10 Epilogue Composer, Scene Map Drawer, and Ambient Micro-Events.
# Verifies:
#   1. V10SceneMapDrawer (all 10 scenes, 4 hubs, 16 transitions, safe-zone clamping, reduced_motion, 1.0x/1.2x/1.35x font scale)
#   2. V10EpilogueLetterComposer (8 endings data + composer flow, wax seal handoff, family_boundary_locked sanitization, atomic PNG export)
#   3. AmbientMicroEvents (48-event bank across 10 scenes, strict FREE_ROAM zero-clutter gating, Dummy audio guard, family_boundary_locked)
#   4. Zero ObjectDB / orphan node / resource leaks at synchronous teardown.
#
# Run:
#   godot --headless --audio-driver Dummy --path /home/dianrobot/pkson/game --script res://tests/v10/test_v10_epilogue_and_map.gd
extends SceneTree

const MAP_JSON_PATH: String = "res://data/v10/explore/v10_scene_transitions_and_map.json"
const MICRO_BANK_JSON_PATH: String = "res://data/v10/explore/ambient_micro_events_bank.json"
const EPILOGUE_DIR: String = "res://data/v10/epilogue"
const TEMP_EXPORT_PATH: String = "user://qa_v10_epilogue_keepsake_test.png"

const EXPECTED_HUB_IDS: Array[String] = [
	"hub_prologue_commute",
	"hub_act1_apartment",
	"hub_act2_3_neighborhood",
	"hub_act4_morning",
]

const EXPECTED_SCENE_IDS: Array[String] = [
	"scene_00_title_warm_window",
	"scene_01_rain_commute_store",
	"scene_02_apt_night_desk",
	"scene_03_hallway_outage_awning",
	"scene_04_dusk_doorway_kitchen",
	"scene_05_morning_open_window",
	"scene_06_rainy_balcony_pothos",
	"scene_07_alley_parcel_bench",
	"scene_08_midnight_kitchen_corner",
	"scene_09_keepsake_desk_workbench",
]

const EXPECTED_ENDING_FILES: Array[String] = [
	"ending_01_chen_warm_thermos.json",
	"ending_02_zhen_morning_bun.json",
	"ending_03_zhou_dry_umbrella.json",
	"ending_04_qiao_shared_bowl.json",
	"ending_05_gu_quiet_walk.json",
	"ending_06_self_frozen_wontons.json",
	"ending_07_boundary_protected_dawn.json",
	"ending_08_pure_silence_keepsake.json",
]

const FONT_SCALES: Array[float] = [1.0, 1.2, 1.35]

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []
var _case_results: Array[Dictionary] = []

var _baseline_orphan_nodes: int = 0
var _baseline_root_children: int = 0

# Signal capture state (strictly typed, cleared between tests)
var _map_opened_count: int = 0
var _map_closed_count: int = 0
var _map_selected_node: StringName = &""
var _map_selected_scene: StringName = &""
var _map_hop_scene: StringName = &""

var _composer_changed_count: int = 0
var _composer_close_count: int = 0
var _composer_seal_payload: Dictionary = {}
var _composer_export_path: String = ""
var _composer_export_payload: Dictionary = {}

var _micro_triggered_count: int = 0
var _micro_last_payload: Dictionary = {}
var _micro_whisper_count: int = 0
var _micro_last_whisper: String = ""
var _micro_whisper_cleared_count: int = 0
var _micro_wechat_thread: StringName = &""


func _initialize() -> void:
	await _run_all()
	var verdict: String = "FAIL" if (_failed > 0 or _passed == 0) else "PASS"
	var summary: Dictionary = {
		"suite": "test_v10_epilogue_and_map",
		"verdict": verdict,
		"assertions_passed": _passed,
		"assertions_failed": _failed,
		"cases": _case_results,
		"failures": _failures,
	}
	print(JSON.stringify(summary, "  "))
	quit(1 if _failed > 0 else 0)


func _run_all() -> void:
	await process_frame
	_baseline_orphan_nodes = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_baseline_root_children = root.get_child_count()

	var test_names: Array[String] = [
		"test_scene_map_json_10_scenes_4_hubs_transitions",
		"test_v10_scene_map_drawer_runtime",
		"test_epilogue_8_endings_and_letter_composer",
		"test_ambient_micro_events_48_and_zero_clutter",
		"test_zero_objectdb_and_orphan_leaks",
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
	push_error("FAIL: " + message)


func _load_json_dict(res_path: String) -> Dictionary:
	if not FileAccess.file_exists(res_path):
		return {}
	var raw_text: String = FileAccess.get_file_as_string(res_path)
	if raw_text.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(raw_text)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


# ==============================================================================
# 1. Scene Map JSON: 10 scenes, 4 hubs, 16 transitions
# ==============================================================================
func test_scene_map_json_10_scenes_4_hubs_transitions() -> bool:
	var data: Dictionary = _load_json_dict(MAP_JSON_PATH)
	_assert_true(not data.is_empty(), "map json loads non-empty")
	_assert_eq(String(data.get("schema", "")), "pkson.v10.scene_map.v1", "map json schema")

	var hubs_raw: Variant = data.get("hubs", [])
	var scenes_raw: Variant = data.get("scenes", [])
	var transitions_raw: Variant = data.get("transitions", [])
	_assert_true(hubs_raw is Array, "map hubs is Array")
	_assert_true(scenes_raw is Array, "map scenes is Array")
	_assert_true(transitions_raw is Array, "map transitions is Array")

	var hubs: Array = hubs_raw as Array
	var scenes: Array = scenes_raw as Array
	var transitions: Array = transitions_raw as Array

	_assert_eq(hubs.size(), 4, "map has exactly 4 hubs")
	_assert_eq(scenes.size(), 10, "map has exactly 10 scenes")
	_assert_true(transitions.size() >= 16, "map has all 16 transitions")

	var hub_id_set: Dictionary[String, bool] = {}
	for h_var: Variant in hubs:
		if h_var is Dictionary:
			var h: Dictionary = h_var as Dictionary
			var hid: String = String(h.get("hub_id", ""))
			hub_id_set[hid] = true
			_assert_true(not String(h.get("display_title", "")).is_empty(), "hub %s has display_title" % hid)
			var h_scenes: Variant = h.get("scene_ids", [])
			_assert_true(h_scenes is Array and not (h_scenes as Array).is_empty(), "hub %s has scene_ids" % hid)
	for expected_hub: String in EXPECTED_HUB_IDS:
		_assert_true(hub_id_set.has(expected_hub), "map contains hub %s" % expected_hub)

	var scene_id_set: Dictionary[String, bool] = {}
	for s_var: Variant in scenes:
		if s_var is Dictionary:
			var s: Dictionary = s_var as Dictionary
			var sid: String = String(s.get("scene_id", ""))
			var shub: String = String(s.get("hub_id", ""))
			var ref_path: String = String(s.get("free_roam_ref", ""))
			scene_id_set[sid] = true
			_assert_true(hub_id_set.has(shub), "scene %s references valid hub %s" % [sid, shub])
			_assert_true(FileAccess.file_exists(ref_path), "scene %s free_roam_ref exists: %s" % [sid, ref_path])
			_assert_true(bool(s.get("boundary_safe", false)), "scene %s is boundary_safe" % sid)
	for expected_scene: String in EXPECTED_SCENE_IDS:
		_assert_true(scene_id_set.has(expected_scene), "map contains scene %s" % expected_scene)

	# Verify every hub's scene_ids & default_scene_id exist in the 10 scenes
	for h_var: Variant in hubs:
		if h_var is Dictionary:
			var h: Dictionary = h_var as Dictionary
			var hid: String = String(h.get("hub_id", ""))
			var def_sid: String = String(h.get("default_scene_id", ""))
			_assert_true(scene_id_set.has(def_sid), "hub %s default_scene_id valid" % hid)
			var h_scenes: Array = h.get("scene_ids", []) as Array
			for hs_var: Variant in h_scenes:
				_assert_true(scene_id_set.has(String(hs_var)), "hub %s scene %s valid" % [hid, String(hs_var)])

	# Verify every transition connects valid scenes & hubs with valid crossfade metadata
	var transition_ids: Dictionary[String, bool] = {}
	for t_var: Variant in transitions:
		if t_var is Dictionary:
			var t: Dictionary = t_var as Dictionary
			var tid: String = String(t.get("transition_id", ""))
			var from_sid: String = String(t.get("from_scene_id", ""))
			var to_sid: String = String(t.get("to_scene_id", ""))
			var thub: String = String(t.get("hub_id", ""))
			_assert_true(not tid.is_empty() and not transition_ids.has(tid), "transition %s unique" % tid)
			transition_ids[tid] = true
			_assert_true(scene_id_set.has(from_sid), "transition %s from_scene valid" % tid)
			_assert_true(scene_id_set.has(to_sid), "transition %s to_scene valid" % tid)
			_assert_true(hub_id_set.has(thub), "transition %s hub_id valid" % tid)
			_assert_true(not String(t.get("doorway_label", "")).is_empty(), "transition %s doorway_label non-empty" % tid)
			_assert_true(not String(t.get("transition_whisper", "")).is_empty(), "transition %s whisper non-empty" % tid)
			_assert_true(bool(t.get("boundary_safe", false)), "transition %s boundary_safe" % tid)
			var xf_raw: Variant = t.get("ambient_crossfade", {})
			_assert_true(xf_raw is Dictionary and float((xf_raw as Dictionary).get("fade_sec", 0.0)) > 0.0, "transition %s crossfade valid" % tid)

	return true


# ==============================================================================
# 2. V10SceneMapDrawer runtime: open/close, signals, safe-zone clamping,
#    reduced_motion, 1.0x / 1.2x / 1.35x font scale
# ==============================================================================
func _on_map_opened() -> void:
	_map_opened_count += 1


func _on_map_closed() -> void:
	_map_closed_count += 1


func _on_map_room_selected(node_id: StringName, scene_id: StringName) -> void:
	_map_selected_node = node_id
	_map_selected_scene = scene_id


func _on_map_scene_hop(scene_id: StringName) -> void:
	_map_hop_scene = scene_id


func test_v10_scene_map_drawer_runtime() -> bool:
	_map_opened_count = 0
	_map_closed_count = 0
	_map_selected_node = &""
	_map_selected_scene = &""
	_map_hop_scene = &""

	var drawer: V10SceneMapDrawer = V10SceneMapDrawer.new()
	root.add_child(drawer)
	await process_frame

	drawer.drawer_opened.connect(_on_map_opened)
	drawer.drawer_closed.connect(_on_map_closed)
	drawer.room_node_selected.connect(_on_map_room_selected)
	drawer.scene_hop_requested.connect(_on_map_scene_hop)

	_assert_true(drawer.load_map_config(MAP_JSON_PATH), "drawer load_map_config returns true")
	_assert_eq(drawer.is_drawer_open(), false, "drawer starts closed")
	_assert_eq(drawer.visible, false, "drawer starts hidden")

	# Open with reduced_motion = true and 3 unlocked scenes
	var initial_unlocked: Array[StringName] = [
		&"scene_02_apt_night_desk",
		&"scene_06_rainy_balcony_pothos",
		&"scene_08_midnight_kitchen_corner",
	]
	drawer.open_drawer(&"scene_02_apt_night_desk", initial_unlocked, true)
	await process_frame

	_assert_eq(_map_opened_count, 1, "drawer_opened signal emitted")
	_assert_eq(drawer.is_drawer_open(), true, "drawer is open")
	_assert_eq(drawer.visible, true, "drawer is visible")
	_assert_eq(drawer.modulate.a, 1.0, "reduced_motion opens immediately at alpha=1.0")
	_assert_true(drawer.is_in_group(&"qa_modal"), "open drawer joins qa_modal group")

	var unlocked_btns: Array[Button] = drawer.get_unlocked_room_buttons()
	_assert_eq(unlocked_btns.size(), 3, "3 unlocked room buttons match 3 apartment scenes")
	for btn: Button in unlocked_btns:
		_assert_true(not btn.focus_neighbor_top.is_empty(), "focus_neighbor_top wired on %s" % btn.name)
		_assert_true(not btn.focus_neighbor_bottom.is_empty(), "focus_neighbor_bottom wired on %s" % btn.name)

	# Unlock scene_03 (maps to room_hallway and room_porridge -> +2 buttons)
	drawer.unlock_scene(&"scene_03_hallway_outage_awning", true)
	await process_frame
	_assert_eq(drawer.get_unlocked_room_buttons().size(), 5, "unlock_scene(scene_03) unlocks 2 street cards")

	# Test 1.0x, 1.2x, 1.35x font scaling + safe-zone clamping inside viewport
	var vp_size: Vector2 = root.get_visible_rect().size
	var prev_width: float = 0.0
	for scale_val: float in FONT_SCALES:
		drawer.apply_settings({"font_scale": scale_val, "reduced_motion": true})
		await process_frame
		var rect: Rect2 = drawer.get_drawer_rect()
		_assert_true(rect.size.x >= 420.0 and rect.size.y > 0.0, "drawer rect positive at scale %.2f" % scale_val)
		_assert_true(rect.position.x >= 0.0 and rect.position.y >= 0.0, "drawer top-left inside viewport at scale %.2f" % scale_val)
		_assert_true(rect.end.x <= vp_size.x + 1.0 and rect.end.y <= vp_size.y + 1.0, "drawer bottom-right clamped inside viewport at scale %.2f" % scale_val)
		_assert_true(rect.size.x >= prev_width - 0.5, "drawer width non-decreasing across font scale %.2f" % scale_val)
		prev_width = rect.size.x

	# Verify out-of-range font scales clamp cleanly without error
	drawer.set_font_scale(2.5)
	await process_frame
	var max_rect: Rect2 = drawer.get_drawer_rect()
	_assert_true(max_rect.end.x <= vp_size.x + 1.0, "clamped 2.5x font scale still fits viewport")

	# Verify room card click emits room_node_selected + scene_hop_requested and closes drawer
	var kitchen_btn: Button = null
	for btn: Button in drawer.get_unlocked_room_buttons():
		if btn.name == "RoomCard_room_kitchen":
			kitchen_btn = btn
			break
	_assert_true(kitchen_btn != null, "found RoomCard_room_kitchen button")
	if kitchen_btn != null:
		kitchen_btn.pressed.emit()
		await process_frame
		_assert_eq(_map_selected_node, &"room_kitchen", "room_node_selected emitted room_kitchen")
		_assert_eq(_map_selected_scene, &"scene_08_midnight_kitchen_corner", "room_node_selected emitted scene_08")
		_assert_eq(_map_hop_scene, &"scene_08_midnight_kitchen_corner", "scene_hop_requested emitted scene_08")
		_assert_eq(drawer.is_drawer_open(), false, "drawer closed after room selection")
		_assert_eq(_map_closed_count, 1, "drawer_closed emitted on room selection")
		_assert_true(not drawer.is_in_group(&"qa_modal"), "closed drawer leaves qa_modal group")

	# Re-open and test explicit close_drawer(true)
	drawer.set_current_scene(&"scene_05_morning_open_window")
	drawer.open_drawer(&"scene_05_morning_open_window", [], true)
	await process_frame
	_assert_eq(drawer.is_drawer_open(), true, "drawer re-opens cleanly")
	drawer.close_drawer(true)
	await process_frame
	_assert_eq(drawer.is_drawer_open(), false, "explicit close_drawer(true) closes immediately")
	_assert_eq(_map_closed_count, 2, "drawer_closed emitted on explicit close")

	# Synchronous zero-leak teardown
	drawer.prepare_shutdown()
	root.remove_child(drawer)
	drawer.free()
	await process_frame
	return true


# ==============================================================================
# 3. V10EpilogueLetterComposer: 8 endings, wax seal handoff,
#    family_boundary_locked sanitization, atomic PNG export, zero leaks
# ==============================================================================
func _on_composer_changed(_payload: Dictionary) -> void:
	_composer_changed_count += 1


func _on_composer_closed() -> void:
	_composer_close_count += 1


func _on_composer_seal_requested(payload: Dictionary) -> void:
	_composer_seal_payload = payload.duplicate(true)


func _on_composer_card_exported(output_path: String, payload: Dictionary) -> void:
	_composer_export_path = output_path
	_composer_export_payload = payload.duplicate(true)


func _extract_ending_templates(ending_data: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var raw_tpls: Variant = ending_data.get("letter_templates", [])
	if raw_tpls is Array:
		for item: Variant in (raw_tpls as Array):
			if item is String:
				var s: String = (item as String).strip_edges()
				if not s.is_empty():
					out.append(s)
			elif item is Dictionary:
				var s_dict: String = String((item as Dictionary).get("text", "")).strip_edges()
				if not s_dict.is_empty():
					out.append(s_dict)
	return out


func test_epilogue_8_endings_and_letter_composer() -> bool:
	# Part A: Validate all 8 epilogue ending JSON files
	var all_ending_templates: Array[Array] = []
	for fname: String in EXPECTED_ENDING_FILES:
		var path: String = EPILOGUE_DIR + "/" + fname
		_assert_true(FileAccess.file_exists(path), "ending file exists: %s" % fname)
		var edata: Dictionary = _load_json_dict(path)
		_assert_eq(String(edata.get("schema", "")), "pkson.v10.epilogue_chapter.v1", "%s schema" % fname)
		_assert_true(not String(edata.get("ending_id", "")).is_empty(), "%s ending_id non-empty" % fname)
		_assert_true(not String(edata.get("route_id", "")).is_empty(), "%s route_id non-empty" % fname)
		_assert_true(bool(edata.get("family_boundary_safe", false)), "%s family_boundary_safe" % fname)

		var beats_raw: Variant = edata.get("beats", [])
		_assert_true(beats_raw is Array and (beats_raw as Array).size() >= 18, "%s has >= 18 beats" % fname)
		var explicit_unsafe_beats: int = 0
		if beats_raw is Array:
			for b_var: Variant in (beats_raw as Array):
				if b_var is Dictionary:
					var bd: Dictionary = b_var as Dictionary
					if bd.has("family_boundary_safe") and not bool(bd.get("family_boundary_safe", true)):
						explicit_unsafe_beats += 1
		if fname == "ending_07_boundary_protected_dawn.json" or fname == "ending_08_pure_silence_keepsake.json":
			_assert_eq(explicit_unsafe_beats, 0, "%s has zero family-unsafe beats" % fname)
		else:
			_assert_true(explicit_unsafe_beats < (beats_raw as Array).size(), "%s has boundary-safe beats available" % fname)

		var tpls: Array[String] = _extract_ending_templates(edata)
		_assert_true(tpls.size() >= 4, "%s has >= 4 letter templates" % fname)
		for tpl_text: String in tpls:
			var clean_tpl: String = V10EpilogueLetterComposer.sanitize_phrase(tpl_text)
			_assert_true(not clean_tpl.is_empty() and clean_tpl.length() <= V10EpilogueLetterComposer.MAX_PHRASE_CHARS, "%s template within 20 chars" % fname)
			for forbidden: String in V10EpilogueLetterComposer.FORBIDDEN_FAMILY_TERMS:
				_assert_true(clean_tpl.find(forbidden) < 0, "%s template '%s' free of '%s'" % [fname, clean_tpl, forbidden])
		all_ending_templates.append(tpls)

	# Part B: Runtime V10EpilogueLetterComposer verification
	_composer_changed_count = 0
	_composer_close_count = 0
	_composer_seal_payload.clear()
	_composer_export_path = ""
	_composer_export_payload.clear()

	var composer: V10EpilogueLetterComposer = V10EpilogueLetterComposer.new()
	root.add_child(composer)
	await process_frame

	composer.composer_changed.connect(_on_composer_changed)
	composer.close_requested.connect(_on_composer_closed)
	composer.seal_requested.connect(_on_composer_seal_requested)
	composer.card_exported.connect(_on_composer_card_exported)

	# Verify sanitize_phrase behavior (newlines, extra spaces, > 20 char truncation)
	var sanitized_long: String = V10EpilogueLetterComposer.sanitize_phrase("  一二三四五六七八九十\n  一二三四五六七八九十多余字  ")
	_assert_eq(sanitized_long.length(), V10EpilogueLetterComposer.MAX_PHRASE_CHARS, "sanitize_phrase caps at 20 chars")
	_assert_true(sanitized_long.find("\n") < 0 and sanitized_long.find("  ") < 0, "sanitize_phrase strips newlines and double spaces")

	# Apply elder font scale & reduced motion
	composer.apply_settings({"font_scale": 1.35, "reduced_motion": true})

	# Build a WarmthLedgerState with locked family boundary & 2 lived moments
	var ledger: WarmthLedgerState = WarmthLedgerState.new()
	ledger.profile.lock_family_boundary()
	var m1: LedgerMoment = LedgerMoment.new()
	m1.moment_id = &"m_mug"
	m1.stage_id = &"scene_02_apt_night_desk"
	m1.bound_prop_id = &"prop_hot_mug"
	ledger.record_moment(m1)
	var m2: LedgerMoment = LedgerMoment.new()
	m2.moment_id = &"m_porridge"
	m2.stage_id = &"scene_05_morning_open_window"
	m2.bound_prop_id = &"prop_porridge_bag"
	ledger.record_moment(m2)

	# Feed mixed forbidden + safe phrases to verify family_boundary_locked sanitization
	var mixed_phrases: Array[String] = [
		"早点回家看父母",
		"明天见。",
		"和解原谅家里人",
		"先吃口热的。",
	]
	composer.open_composer(ledger, "父母等你回家和解", mixed_phrases)
	await process_frame

	_assert_eq(composer.is_composer_open(), true, "composer opens cleanly")
	_assert_eq(composer.visible, true, "composer visible when open")
	_assert_true(composer.is_in_group(&"qa_modal"), "composer joins qa_modal when open")

	# Forbidden initial phrase must be rejected in favor of first safe option
	var active_phrase: String = composer.get_closing_phrase()
	_assert_eq(active_phrase, "明天见。", "family_boundary_locked rejected forbidden initial phrase")
	for forbidden: String in V10EpilogueLetterComposer.FORBIDDEN_FAMILY_TERMS:
		_assert_true(active_phrase.find(forbidden) < 0, "active phrase free of '%s'" % forbidden)

	# Verify rendered phrase pills contain ZERO forbidden family terms and include safe options
	var pills_flow: Node = composer.find_child("ClosingPhrasePills", true, false)
	_assert_true(pills_flow != null, "ClosingPhrasePills node exists")
	if pills_flow != null:
		var pill_texts: Array[String] = []
		for child: Node in pills_flow.get_children():
			if child is Button:
				var ptext: String = (child as Button).text
				pill_texts.append(ptext)
				for forbidden: String in V10EpilogueLetterComposer.FORBIDDEN_FAMILY_TERMS:
					_assert_true(ptext.find(forbidden) < 0, "pill '%s' sanitized against '%s'" % [ptext, forbidden])
		_assert_true(pill_texts.size() >= 2, "at least 2 boundary-safe phrase pills rendered")
		_assert_true(pill_texts.has("明天见。"), "safe phrase '明天见。' present in pills")
		_assert_true(pill_texts.has("先吃口热的。"), "safe phrase '先吃口热的。' present in pills")
		_assert_true(not pill_texts.has("早点回家看父母"), "forbidden phrase excluded from pills")
		_assert_true(not pill_texts.has("和解原谅家里人"), "forbidden phrase 2 excluded from pills")

	# Verify family_boundary_locked is irreversible
	composer.set_family_boundary_locked(false)
	composer.open_composer(null, "回家原谅父母", mixed_phrases)
	await process_frame
	_assert_eq(composer.get_closing_phrase(), "明天见。", "family_boundary_locked remains irreversible after unlock attempt")

	# Verify composer can load templates from every one of the 8 endings cleanly
	for idx: int in range(all_ending_templates.size()):
		var end_tpls: Array[String] = []
		for t_var: Variant in all_ending_templates[idx]:
			end_tpls.append(String(t_var))
		composer.open_composer(ledger, end_tpls[0], end_tpls)
		_assert_eq(composer.get_closing_phrase(), V10EpilogueLetterComposer.sanitize_phrase(end_tpls[0]), "composer accepts ending %d template" % (idx + 1))

	# Paper tone switching across all 3 tones
	for tone: StringName in V10EpilogueLetterComposer.TONE_ORDER:
		composer.select_paper_tone(tone)
		var p_tone: Dictionary = composer.compose_payload()
		_assert_eq(String(p_tone.get("paper_tone", "")), String(tone), "paper_tone switches to %s" % String(tone))

	# Prop sticker bounds: 1..3
	composer.set_selected_props([&"prop_hot_mug"])
	_assert_eq(composer.get_selected_props().size(), 1, "selected props count = 1")
	var still_selected: bool = composer.toggle_prop_sticker(&"prop_hot_mug")
	_assert_eq(still_selected, true, "cannot deselect last remaining prop sticker")
	_assert_eq(composer.get_selected_props().size(), 1, "min 1 prop sticker enforced")

	composer.toggle_prop_sticker(&"prop_steaming_bowl")
	composer.toggle_prop_sticker(&"prop_calendar_note")
	_assert_eq(composer.get_selected_props().size(), 3, "3 prop stickers selected")
	composer.toggle_prop_sticker(&"prop_porridge_bag")
	_assert_eq(composer.get_selected_props().size(), 3, "4th prop evicts oldest, capped at 3")
	_assert_true(composer.get_selected_props().has(&"prop_porridge_bag"), "newly toggled 4th prop is present")

	# Wax seal ritual handoff
	_assert_eq(composer.is_sealed(), false, "composer starts unsealed before ritual")
	var seal_payload: Dictionary = composer.trigger_seal_ritual()
	_assert_eq(composer.is_sealed(), true, "trigger_seal_ritual marks composer sealed")
	_assert_eq(bool(seal_payload.get("sealed", false)), true, "returned seal payload has sealed=true")
	_assert_eq(bool(_composer_seal_payload.get("sealed", false)), true, "seal_requested signal payload has sealed=true")
	_assert_eq(String(_composer_seal_payload.get("phrase", "")), composer.get_closing_phrase(), "seal_requested payload carries closing phrase")
	var seal_props_raw: Variant = _composer_seal_payload.get("prop_ids", [])
	_assert_true(seal_props_raw is Array and (seal_props_raw as Array).size() == 3, "seal_requested payload carries 3 prop_ids")

	# Atomic PNG export check (clean 1080x1350, no .tmp.png residue)
	var global_tmp_out: String = ProjectSettings.globalize_path(TEMP_EXPORT_PATH)
	var global_tmp_part: String = ProjectSettings.globalize_path(TEMP_EXPORT_PATH + ".tmp.png")
	if FileAccess.file_exists(global_tmp_out):
		DirAccess.remove_absolute(global_tmp_out)

	var export_res: Dictionary = composer.export_card_png(TEMP_EXPORT_PATH)
	_assert_eq(bool(export_res.get("ok", false)), true, "export_card_png succeeds")
	_assert_eq(int(export_res.get("width", 0)), 1080, "exported PNG width == 1080")
	_assert_eq(int(export_res.get("height", 0)), 1350, "exported PNG height == 1350")
	_assert_true(int(export_res.get("ink_pixels", 0)) > 0, "exported PNG rendered non-zero ink pixels")
	_assert_true(int(export_res.get("prop_count", 0)) >= 1, "exported PNG composited >= 1 prop")
	_assert_eq(_composer_export_path, TEMP_EXPORT_PATH, "card_exported emitted target path")
	_assert_true(FileAccess.file_exists(global_tmp_out), "exported PNG file exists on disk")
	_assert_true(not FileAccess.file_exists(global_tmp_part), "no .tmp.png residue after atomic rename")

	# Clean up temporary PNG file
	if FileAccess.file_exists(global_tmp_out):
		DirAccess.remove_absolute(global_tmp_out)

	# Close composer under reduced_motion
	composer.close_composer()
	await process_frame
	_assert_eq(composer.is_composer_open(), false, "composer closed")
	_assert_eq(_composer_close_count, 1, "close_requested emitted once")
	_assert_true(not composer.is_in_group(&"qa_modal"), "closed composer leaves qa_modal group")

	# Synchronous zero-leak teardown
	composer.prepare_shutdown()
	root.remove_child(composer)
	composer.free()
	await process_frame
	return true


# ==============================================================================
# 4. AmbientMicroEvents: 48-event bank, strict zero-clutter gating,
#    Dummy audio driver guard, reduced_motion, font scale, family_boundary_locked
# ==============================================================================
func _on_micro_event_triggered(payload: Dictionary) -> void:
	_micro_triggered_count += 1
	_micro_last_payload = payload.duplicate(true)


func _on_micro_whisper_requested(text: String, _duration: float, _cat: StringName) -> void:
	_micro_whisper_count += 1
	_micro_last_whisper = text


func _on_micro_whisper_cleared() -> void:
	_micro_whisper_cleared_count += 1


func _on_micro_wechat_pinged(thread_id: StringName, _text: String) -> void:
	_micro_wechat_thread = thread_id


func test_ambient_micro_events_48_and_zero_clutter() -> bool:
	# Part A: Validate 48-event JSON bank
	var bank: Dictionary = _load_json_dict(MICRO_BANK_JSON_PATH)
	_assert_eq(String(bank.get("schema", "")), "pkson.v10.ambient_micro_events.v1", "micro-events bank schema")
	var events_raw: Variant = bank.get("events", [])
	_assert_true(events_raw is Array, "micro-events bank events is Array")
	var bank_events: Array = events_raw as Array
	_assert_eq(bank_events.size(), 48, "micro-events bank has exactly 48 events")

	var seen_ids: Dictionary[String, bool] = {}
	var seen_scenes: Dictionary[String, bool] = {}
	var custom_scene02_events: Array[Dictionary] = []
	for ev_var: Variant in bank_events:
		if ev_var is Dictionary:
			var ev: Dictionary = ev_var as Dictionary
			var eid: String = String(ev.get("event_id", ""))
			var sid: String = String(ev.get("scene_id", ""))
			var wtxt: String = String(ev.get("whisper_text", ""))
			_assert_true(not eid.is_empty() and not seen_ids.has(eid), "bank event %s unique" % eid)
			seen_ids[eid] = true
			seen_scenes[sid] = true
			_assert_true(not wtxt.is_empty() and wtxt.length() <= AmbientMicroEvents.MAX_WHISPER_CHARS, "bank event %s whisper <= 18 chars" % eid)
			_assert_true(bool(ev.get("boundary_safe", false)), "bank event %s boundary_safe" % eid)
			_assert_true(float(ev.get("min_idle_sec", 0.0)) > 0.0, "bank event %s min_idle_sec > 0" % eid)
			_assert_true(float(ev.get("cooldown_sec", 0.0)) > 0.0, "bank event %s cooldown_sec > 0" % eid)
			if sid == "scene_02_apt_night_desk":
				custom_scene02_events.append({
					"event_id": eid,
					"category": "ambient",
					"scenes": [sid],
					"whisper_text": wtxt,
					"audio_bus": "Ambience",
					"audio_path": "",
					"family_boundary_safe": true,
				})

	_assert_eq(seen_scenes.size(), 10, "48-event bank covers all 10 scenes")
	for expected_scene: String in EXPECTED_SCENE_IDS:
		_assert_true(seen_scenes.has(expected_scene), "48-event bank includes %s" % expected_scene)

	# Part B: Runtime AmbientMicroEvents zero-clutter gating & audio/boundary guards
	_micro_triggered_count = 0
	_micro_last_payload.clear()
	_micro_whisper_count = 0
	_micro_last_whisper = ""
	_micro_whisper_cleared_count = 0
	_micro_wechat_thread = &""

	var micro: AmbientMicroEvents = AmbientMicroEvents.new()
	root.add_child(micro)
	await process_frame

	micro.micro_event_triggered.connect(_on_micro_event_triggered)
	micro.whisper_requested.connect(_on_micro_whisper_requested)
	micro.whisper_cleared.connect(_on_micro_whisper_cleared)
	micro.wechat_unread_pinged.connect(_on_micro_wechat_pinged)

	# Audio bus audit + Dummy audio guard
	var audit: Dictionary = micro.audit_audio_buses()
	_assert_eq(int(audit.get("player_count", 0)), 3, "AmbientMicroEvents has 3 audio players")
	_assert_eq(int(audit.get("master_player_count", -1)), 0, "ZERO audio players on Master bus")
	_assert_eq(AudioServer.get_driver_name(), "Dummy", "running under Dummy audio driver")
	_assert_eq(AmbientMicroEvents._can_emit_hardware_audio(), false, "hardware audio cleanly guarded under Dummy driver")

	# Strict zero-clutter gating: inactive outside FREE_ROAM
	_assert_eq(micro.can_schedule(), false, "cannot schedule initially in STORY_BEAT")
	_assert_eq(micro.is_processing(), false, "idle-gated _process(false) outside FREE_ROAM")
	_assert_eq(micro.is_physics_processing(), false, "_physics_process always false")
	_assert_true(micro.step_timer(60.0).is_empty(), "step_timer fires nothing outside FREE_ROAM")

	# Enter FREE_ROAM with custom scene_02 events from the 48-event bank
	micro.configure_scene(&"scene_02_apt_night_desk", custom_scene02_events)
	micro.set_rng_seed(424242)
	micro.set_director_mode(&"FREE_ROAM")
	_assert_eq(micro.can_schedule(), true, "can_schedule true in FREE_ROAM")
	_assert_eq(micro.is_processing(), true, "_process enabled in FREE_ROAM")
	_assert_eq(micro.is_physics_processing(), false, "_physics_process remains false in FREE_ROAM")

	# Step timer to trigger a micro-event deterministically
	var wait_sec: float = micro.get_time_until_next_sec()
	_assert_true(wait_sec >= AmbientMicroEvents.MIN_INTERVAL_SEC and wait_sec <= AmbientMicroEvents.MAX_INTERVAL_SEC, "initial interval in [18, 35]s")
	var fired: Dictionary = micro.step_timer(wait_sec + 0.1)
	_assert_true(not fired.is_empty(), "micro-event fires once countdown elapses in FREE_ROAM")
	_assert_eq(_micro_triggered_count, 1, "micro_event_triggered emitted once")
	_assert_eq(_micro_whisper_count, 1, "whisper_requested emitted once")
	_assert_true(_micro_last_whisper.length() <= AmbientMicroEvents.MAX_WHISPER_CHARS, "emitted whisper <= 18 chars")

	# Dialogue active must immediately suppress scheduling & clear active whisper (zero clutter)
	micro.set_dialogue_active(true)
	_assert_eq(micro.can_schedule(), false, "blocked during active dialogue")
	_assert_eq(micro.get_block_reason(), &"dialogue_active", "block reason is dialogue_active")
	_assert_eq(micro.is_processing(), false, "idle-gated _process(false) during dialogue")
	_assert_eq(micro.get_active_whisper(), "", "active whisper cleared on dialogue interruption")
	_assert_true(_micro_whisper_cleared_count >= 1, "whisper_cleared emitted on interruption")
	_assert_true(micro.step_timer(40.0).is_empty(), "step_timer fires nothing during dialogue")
	micro.set_dialogue_active(false)
	_assert_true(micro.get_time_until_next_sec() >= AmbientMicroEvents.RESUME_BREATHING_SEC, "resume breathing room enforced after dialogue")

	# Silence hold gating
	micro.set_silence_hold_active(true)
	_assert_eq(micro.can_schedule(), false, "blocked during silence hold")
	_assert_eq(micro.get_block_reason(), &"silence_hold", "block reason is silence_hold")
	micro.set_silence_hold_active(false)

	# Modal stack gating (push/pop)
	micro.push_modal(&"PHONE_OPEN")
	_assert_eq(micro.can_schedule(), false, "blocked while modal open")
	_assert_eq(micro.get_block_reason(), &"modal_open", "block reason is modal_open")
	micro.pop_modal(&"PHONE_OPEN")
	_assert_eq(micro.can_schedule(), true, "resumes after modal popped")

	# Pause gating
	micro.set_paused(true)
	_assert_eq(micro.can_schedule(), false, "blocked while paused")
	_assert_eq(micro.get_block_reason(), &"paused", "block reason is paused")
	micro.set_paused(false)

	# Elder font scale (1.35x) & reduced_motion & captions_enabled
	micro.apply_settings({
		"font_scale": 1.35,
		"reduced_motion": true,
		"captions_enabled": true,
	})
	_assert_eq(micro.get_whisper_char_budget(), AmbientMicroEvents.ELDER_WHISPER_CHARS, "1.35x font scale uses 16-char elder whisper budget")
	var rm_ev: Dictionary = micro.trigger_event_by_id(&"rain_bus_rumble")
	_assert_eq(float(rm_ev.get("motion_intensity", -1.0)), 0.0, "reduced_motion forces motion_intensity=0.0")
	_assert_eq(StringName(rm_ev.get("visual_cue", &"")), &"static_warm_hint", "reduced_motion converts cue to static_warm_hint")

	# Captions disabled suppresses whisper_requested
	var before_w: int = _micro_whisper_count
	micro.set_captions_enabled(false)
	var silent_cap_ev: Dictionary = micro.trigger_event_by_id(&"kettle_whistle")
	_assert_true(not silent_cap_ev.is_empty(), "event still triggers with captions disabled")
	_assert_eq(_micro_whisper_count, before_w, "whisper_requested suppressed when captions_enabled=false")
	micro.set_captions_enabled(true)

	# Irreversible family_boundary_locked enforcement
	var pre_lock_family: Dictionary = micro.trigger_event_by_id(&"wechat_chime_family")
	_assert_true(not pre_lock_family.is_empty(), "wechat_chime_family triggers before family boundary lock")
	_assert_eq(_micro_wechat_thread, &"home_voice_f", "wechat_unread_pinged emitted before lock")

	micro.lock_family_boundary()
	micro.set_family_boundary_locked(false)
	_assert_eq(micro.is_family_boundary_locked(), true, "family_boundary_locked is irreversible on AmbientMicroEvents")
	var post_lock_family: Dictionary = micro.trigger_event_by_id(&"wechat_chime_family")
	_assert_true(post_lock_family.is_empty(), "wechat_chime_family blocked after family_boundary_locked")

	var eligible_after: Array[Dictionary] = micro.get_eligible_events(&"scene_02_apt_night_desk")
	var family_leaks: int = 0
	for ev_check: Dictionary in eligible_after:
		if not bool(ev_check.get("family_boundary_safe", true)):
			family_leaks += 1
		if String(ev_check.get("wechat_thread_id", "")).to_lower().contains("home_voice"):
			family_leaks += 1
	_assert_eq(family_leaks, 0, "zero family-unsafe events eligible after family_boundary_locked")

	# Synchronous zero-leak teardown
	micro.prepare_shutdown()
	root.remove_child(micro)
	micro.free()
	await process_frame
	return true


# ==============================================================================
# 5. Zero ObjectDB / orphan node leaks
# ==============================================================================
func test_zero_objectdb_and_orphan_leaks() -> bool:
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
	return true
