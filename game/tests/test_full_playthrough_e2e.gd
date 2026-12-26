# res://tests/test_full_playthrough_e2e.gd
# Full E2E headless playthrough test suite for 《给明天留一份》 (Godot 4.8).
# Simulates all 6 demographic routes (chen, zhen, zhou, qiao, gu, self) +
# family_boundary_locked=true + pure-silence playthrough from P0_BUS through
# A4_FINALE_KEEPSAKE, verifies WarmthLedger atomic save/reload/hard-delete prop
# rollback with zero disk residue, verifies zero FORBIDDEN_TELEMETRY_KEYS on disk,
# and writes <repo>/build/v9_swarm/e2e_playthrough_report.json.
#
# Run:
#   godot --headless --path game --script res://tests/test_full_playthrough_e2e.gd
extends SceneTree

const STORY_RUNTIME_SCRIPT_PATH: String = "res://scripts/core/story_runtime.gd"
const AUDIO_STAGE_SCRIPT_PATH: String = "res://scripts/audio/audio_stage.gd"
const STORY_DATA_DIR: String = "res://data/story"
static func _resolve_report_output_path() -> String:
	var game_dir: String = ProjectSettings.globalize_path("res://").simplify_path()
	if game_dir.ends_with("/"):
		game_dir = game_dir.left(game_dir.length() - 1)
	return game_dir.get_base_dir().path_join("build/v9_swarm/e2e_playthrough_report.json")

const MAX_STEPS_PER_RUN: int = 500
const START_EVENT_ID: StringName = &"P0_BUS"
const FINALE_EVENT_ID: StringName = &"act4_love_others"
const FINALE_REQUIRED_BEATS: Array[StringName] = [
	&"a4_4_01_montage",
	&"a4_4_04_journal",
	&"a4_4_05_exits",
	&"a4_4_06_end",
]

const BLOCKED_FAMILY_VOICES: Array[String] = [
	"home_voice_f",
	"home_voice_m",
	"anchor_home_voice_f",
	"anchor_home_voice_m",
	"mother",
	"father",
	"home_thread",
	"parents",
]

const FORBIDDEN_FAMILY_TERMS: Array[String] = [
	"回家",
	"父母",
	"妈妈",
	"爸爸",
	"和解",
	"原谅",
	"他们其实",
]

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []
var _case_results: Array[Dictionary] = []
var _temp_dirs: Array[String] = []
var _audited_save_files: Array[String] = []

var _playthrough_reports: Array[Dictionary] = []
var _distinctness_report: Dictionary = {}
var _family_safety_report: Dictionary = {}
var _rollback_report: Dictionary = {}
var _telemetry_report: Dictionary = {}

# Per-run signal capture buffers (cleared before each simulated playthrough).
var _run_visited_events: Array[String] = []
var _run_visited_beats: Array[String] = []
var _run_text_lines: Array[String] = []
var _run_voice_keys: Array[String] = []
var _run_voice_cues: Array[String] = []
var _run_tactile_actions: Array[String] = []
var _run_family_violations: Array[String] = []
var _run_reverted_props: Array[String] = []
var _run_journey_ended: bool = false
var _run_final_state: WarmthLedgerState = null
var _run_check_family_lock: bool = false


func _initialize() -> void:
	var test_names: Array[String] = [
		"test_six_demographic_routes_e2e",
		"test_family_boundary_locked_e2e",
		"test_pure_silence_playthrough_e2e",
		"test_warmth_ledger_save_reload_and_atomic_hard_delete_e2e",
		"test_zero_forbidden_telemetry_keys_on_disk",
	]

	for test_name: String in test_names:
		var before_pass: int = _passed
		var before_fail: int = _failed
		var finished: Variant = call(test_name)
		if finished != true:
			_record_fail("%s: did not finish cleanly (runtime error?)" % test_name)
		var case_passed: int = _passed - before_pass
		var case_failed: int = _failed - before_fail
		_case_results.append({
			"name": test_name,
			"passed": case_passed,
			"failed": case_failed,
			"status": "PASS" if case_failed == 0 and case_passed > 0 else "FAIL",
		})

	var report_path: String = _resolve_report_output_path()
	var report_ok: bool = _write_report_json(report_path)
	if not report_ok:
		_record_fail("failed to write E2E report to " + report_path)

	for temp_dir: String in _temp_dirs:
		_cleanup_user_dir(temp_dir)

	var verdict: String = "PASS" if (_failed == 0 and _passed > 0) else "FAIL"
	var summary: Dictionary = {
		"suite": "test_full_playthrough_e2e",
		"verdict": verdict,
		"report_path": report_path,
		"assertions_passed": _passed,
		"assertions_failed": _failed,
		"playthrough_count": _playthrough_reports.size(),
		"cases": _case_results,
		"failures": _failures,
	}
	print(JSON.stringify(summary, "  "))
	quit(1 if _failed > 0 or _passed == 0 else 0)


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


func test_six_demographic_routes_e2e() -> bool:
	var route_configs: Array[Dictionary] = [
		{
			"scenario_id": "route_chen",
			"expected_route": &"chen",
			"expected_act2_event": &"A2_R1_CHEN",
			"expected_act3_beat": &"a3_2_04_chen_a",
			"expected_act4_beat": &"a4_2_chen_01",
			"expected_voice_key": "chen_apo",
			"lock_family": false,
			"choices": {
				&"P0_1_04": &"P0_1_04_SIT",
				&"P0_2_03": &"P0_2_03_HEAT",
				&"P0_3_02": &"P0_3_02_LISTEN",
				&"P0_4_07": &"P0_4_07_LEAVE",
				&"a3_2_02": &"a3_hold_listen",
				&"a4_3_01": &"a4_v_click",
				&"a4_4_05_exits": &"a4_exit_take",
			},
		},
		{
			"scenario_id": "route_zhen",
			"expected_route": &"zhen",
			"expected_act2_event": &"A2_R2_ZHEN",
			"expected_act3_beat": &"a3_2_04_zhen_a",
			"expected_act4_beat": &"a4_2_zhen_02",
			"expected_voice_key": "azhen",
			"lock_family": false,
			"choices": {
				&"P0_1_04": &"P0_1_04_STAND",
				&"P0_2_03": &"P0_2_03_COLD",
				&"P0_3_02": &"P0_3_02_FLIP",
				&"P0_4_07": &"P0_4_07_STAND",
				&"a3_2_02": &"a3_hold_listen",
				&"a4_3_01": &"a4_v_click",
				&"a4_4_05_exits": &"a4_exit_take",
			},
		},
		{
			"scenario_id": "route_zhou",
			"expected_route": &"zhou",
			"expected_act2_event": &"A2_R3_ZHOU",
			"expected_act3_beat": &"a3_2_04_zhou_a",
			"expected_act4_beat": &"a4_2_zhou_02",
			"expected_voice_key": "zhoushu",
			"lock_family": false,
			"choices": {
				&"P0_1_04": &"P0_1_04_SIT",
				&"P0_2_03": &"P0_2_03_HEAT",
				&"P0_3_02": &"P0_3_02_PREVIEW",
				&"P0_4_07": &"P0_4_07_TAKE",
				&"a3_2_02": &"a3_hold_listen",
				&"a4_3_01": &"a4_v_click",
				&"a4_4_05_exits": &"a4_exit_take",
			},
		},
		{
			"scenario_id": "route_qiao",
			"expected_route": &"qiao",
			"expected_act2_event": &"A2_R4_QIAO",
			"expected_act3_beat": &"a3_2_04_qiao_a",
			"expected_act4_beat": &"a4_2_qiao_03",
			"expected_voice_key": "qiaoqiao",
			"lock_family": false,
			"choices": {
				&"P0_1_04": &"P0_1_04_BAG",
				&"P0_2_03": &"P0_2_03_DRINK",
				&"P0_3_02": &"P0_3_02_LISTEN",
				&"P0_4_07": &"P0_4_07_TAKE",
				&"a3_2_02": &"a3_hold_listen",
				&"a4_3_01": &"a4_v_click",
				&"a4_4_05_exits": &"a4_exit_take",
			},
		},
		{
			"scenario_id": "route_gu",
			"expected_route": &"gu",
			"expected_act2_event": &"A2_R5_PENG",
			"expected_act3_beat": &"a3_2_04_gu_a",
			"expected_act4_beat": &"a4_2_gu_02",
			"expected_voice_key": "xiaogu",
			"lock_family": false,
			"choices": {
				&"P0_1_04": &"P0_1_04_SIT",
				&"P0_2_03": &"P0_2_03_HEAT",
				&"P0_3_02": &"P0_3_02_LISTEN",
				&"P0_4_07": &"P0_4_07_TAKE",
				&"a3_2_02": &"a3_hold_listen",
				&"a4_3_01": &"a4_v_click",
				&"a4_4_05_exits": &"a4_exit_take",
			},
		},
		{
			"scenario_id": "route_self",
			"expected_route": &"self",
			"expected_act2_event": &"A2_R6_STAIR",
			"expected_act3_beat": &"a3_2_04_self_a",
			"expected_act4_beat": &"a4_2_self_02",
			"expected_voice_key": "pengge",
			"lock_family": true,
			"choices": {
				&"P0_1_04": &"P0_1_04_SIT",
				&"P0_2_03": &"P0_2_03_HEAT",
				&"P0_3_02": &"P0_3_02_LISTEN",
				&"P0_4_07": &"P0_4_07_TAKE",
				&"a3_2_02": &"a3_hold_listen",
				&"a4_3_01": &"a4_v_click",
				&"a4_4_05_exits": &"a4_exit_stay",
			},
		},
	]

	var unique_routes: Dictionary[String, bool] = {}
	var unique_text_hashes: Dictionary[String, bool] = {}
	var unique_voice_hashes: Dictionary[String, bool] = {}
	var unique_beat_paths: Dictionary[String, bool] = {}
	var unique_carryouts: Dictionary[String, bool] = {}
	var six_route_names: Array[String] = []

	for cfg: Dictionary in route_configs:
		var report: Dictionary = _run_full_playthrough(cfg)
		_playthrough_reports.append(report)

		var scenario_id: String = String(cfg["scenario_id"])
		var expected_route: String = String(cfg["expected_route"])
		six_route_names.append(expected_route)

		_assert_eq(bool(report.get("reached_start", false)), true, "%s starts at P0_BUS" % scenario_id)
		_assert_eq(bool(report.get("reached_finale", false)), true, "%s reaches A4_FINALE_KEEPSAKE" % scenario_id)
		_assert_eq(bool(report.get("journey_completed", false)), true, "%s completes with zero dead ends" % scenario_id)
		_assert_eq(String(report.get("resolved_route", "")), expected_route, "%s resolves expected route" % scenario_id)

		var visited_events: Array = report.get("visited_events", []) as Array
		var visited_beats: Array = report.get("visited_beats", []) as Array
		var voice_keys: Array = report.get("voice_keys", []) as Array

		var expected_a2: String = String(cfg["expected_act2_event"])
		var expected_a3: String = String(cfg["expected_act3_beat"])
		var expected_a4: String = String(cfg["expected_act4_beat"])
		var expected_vk: String = String(cfg["expected_voice_key"])

		_assert_true(visited_events.has(expected_a2), "%s visits Act II mirror event %s" % [scenario_id, expected_a2])
		_assert_true(visited_beats.has(expected_a3), "%s visits Act III route beat %s" % [scenario_id, expected_a3])
		_assert_true(visited_beats.has(expected_a4), "%s visits Act IV route beat %s" % [scenario_id, expected_a4])
		_assert_true(voice_keys.has(expected_vk), "%s emits route voice key %s" % [scenario_id, expected_vk])
		_assert_true(int(report.get("text_line_count", 0)) >= 12, "%s has rich non-empty text footprint" % scenario_id)
		_assert_true(voice_keys.size() >= 3, "%s has multi-voice audio footprint" % scenario_id)

		unique_routes[String(report.get("resolved_route", ""))] = true
		unique_text_hashes[String(report.get("text_footprint_hash", ""))] = true
		unique_voice_hashes[String(report.get("voice_footprint_hash", ""))] = true
		unique_beat_paths[String(report.get("beat_path_hash", ""))] = true
		var carryout: String = String(report.get("carryout_phrase", ""))
		_assert_true(not carryout.is_empty(), "%s resolves non-empty route carryout phrase" % scenario_id)
		unique_carryouts[carryout] = true

	_assert_eq(unique_routes.size(), 6, "all 6 demographic routes resolve distinctly")
	_assert_eq(unique_text_hashes.size(), 6, "all 6 demographic routes have distinct text footprints")
	_assert_eq(unique_voice_hashes.size(), 6, "all 6 demographic routes have distinct voice footprints")
	_assert_eq(unique_beat_paths.size(), 6, "all 6 demographic routes follow distinct beat paths")
	_assert_eq(unique_carryouts.size(), 6, "all 6 demographic routes yield distinct carryout phrases")

	_distinctness_report = {
		"six_routes_tested": six_route_names,
		"unique_resolved_routes": unique_routes.size(),
		"unique_text_footprints": unique_text_hashes.size(),
		"unique_voice_footprints": unique_voice_hashes.size(),
		"unique_beat_paths": unique_beat_paths.size(),
		"unique_carryout_phrases": unique_carryouts.size(),
	}
	return true


func test_family_boundary_locked_e2e() -> bool:
	# 1. Full playthrough with family_boundary_locked=true overlaid on a non-self route (zhen),
	#    confirming A2_R6_STAIR + zero home_voice_f/m, zero "回家", zero parent-reconcile choices.
	var locked_overlay_cfg: Dictionary = {
		"scenario_id": "family_boundary_locked_overlay",
		"expected_route": &"zhen",
		"lock_family": true,
		"attempt_home_contact_probe": true,
		"choices": {
			&"P0_1_04": &"P0_1_04_STAND",
			&"P0_2_03": &"P0_2_03_COLD",
			&"P0_3_02": &"P0_3_02_FLIP",
			&"P0_4_07": &"P0_4_07_STAND",
			&"a3_2_02": &"a3_hold_listen",
			&"a4_3_01": &"a4_v_fold",
			&"a4_4_05_exits": &"a4_exit_stay",
		},
	}
	var overlay_report: Dictionary = _run_full_playthrough(locked_overlay_cfg)
	_playthrough_reports.append(overlay_report)

	_assert_eq(bool(overlay_report.get("family_boundary_locked", false)), true, "overlay run keeps family_boundary_locked=true")
	_assert_eq(bool(overlay_report.get("reached_finale", false)), true, "locked overlay run reaches A4_FINALE_KEEPSAKE")
	_assert_eq(bool(overlay_report.get("journey_completed", false)), true, "locked overlay run completes cleanly")
	var overlay_events: Array = overlay_report.get("visited_events", []) as Array
	_assert_true(overlay_events.has("A2_R6_STAIR"), "locked overlay run enters A2_R6_STAIR")
	var overlay_violations: Array = overlay_report.get("forbidden_family_hits", []) as Array
	_assert_eq(overlay_violations.size(), 0, "locked overlay run has zero family/home_voice/回家 violations")

	# 2. Adversarial home-contact probe: lock family boundary, force contact_is_home flag,
	#    choose P0_3_02_LISTEN, and verify P0_3_04_HOME (home_voice_f) NEVER fires.
	var locked_home_probe_cfg: Dictionary = {
		"scenario_id": "family_boundary_locked_home_probe",
		"expected_route": &"self",
		"lock_family": true,
		"attempt_home_contact_probe": true,
		"choices": {
			&"P0_1_04": &"P0_1_04_SIT",
			&"P0_2_03": &"P0_2_03_HEAT",
			&"P0_3_02": &"P0_3_02_LISTEN",
			&"P0_4_07": &"P0_4_07_TAKE",
			&"a3_2_02": &"a3_hold_listen",
			&"a4_3_01": &"a4_v_click",
			&"a4_4_05_exits": &"a4_exit_stay",
		},
	}
	var probe_report: Dictionary = _run_full_playthrough(locked_home_probe_cfg)
	_playthrough_reports.append(probe_report)

	var probe_beats: Array = probe_report.get("visited_beats", []) as Array
	var probe_violations: Array = probe_report.get("forbidden_family_hits", []) as Array
	_assert_true(not probe_beats.has("P0_3_04_HOME"), "locked home-contact probe NEVER visits P0_3_04_HOME")
	_assert_eq(probe_violations.size(), 0, "locked home-contact probe has zero family violations")
	_assert_eq(bool(probe_report.get("journey_completed", false)), true, "locked home-contact probe completes cleanly")

	# 3. Verify BranchRouter + StoryRuntime hard-block synthetic parent-reconcile event/beat & EXIT_WARM_FAMILY_SAFE.
	var router: BranchRouter = BranchRouter.new()
	var locked_profile: ImplicitProfile = ImplicitProfile.new()
	locked_profile.add_track_weight(NarrativeTypes.PrimaryTrack.FAMILY_INTIMATE, 3.0)
	locked_profile.lock_family_boundary()
	var allowed_exits: Array[StringName] = router.allowed_exits(locked_profile)
	_assert_true(allowed_exits.has(BranchRouter.EXIT_BOUNDARY_SELF), "locked profile includes EXIT_BOUNDARY_SELF")
	_assert_true(not allowed_exits.has(BranchRouter.EXIT_WARM_FAMILY_SAFE), "locked profile excludes EXIT_WARM_FAMILY_SAFE")
	_assert_eq(router.is_voice_key_allowed(&"home_voice_f", locked_profile), false, "router blocks home_voice_f")
	_assert_eq(router.is_voice_key_allowed(&"home_voice_m", locked_profile), false, "router blocks home_voice_m")

	var reconcile_ev: SceneEventDef = SceneEventDef.new()
	reconcile_ev.event_id = &"SYNTH_PARENT_RECONCILE"
	reconcile_ev.is_family_reconcile_prompt = true
	_assert_eq(router.is_event_allowed(reconcile_ev, locked_profile), false, "router blocks is_family_reconcile_prompt event")

	# 4. Verify AudioStage refuses BOTH home_voice_f and home_voice_m when family_boundary_locked=true.
	var audio_blocked_f: bool = false
	var audio_blocked_m: bool = false
	var audio_script: Resource = ResourceLoader.load(AUDIO_STAGE_SCRIPT_PATH)
	_assert_true(audio_script is GDScript, "audio_stage.gd loads cleanly for family lock check")
	if audio_script is GDScript:
		var stage_node: Node = (audio_script as GDScript).new() as Node
		stage_node.name = "E2EFamilyLockAudioStage"
		root.add_child(stage_node)
		stage_node.call("set_family_boundary_locked", true)

		var cue_f: VoiceCue = VoiceCue.new()
		cue_f.character_voice_key = &"home_voice_f"
		cue_f.bus_name = AudioBusNames.VOICE_CLOSE
		stage_node.call("play_voice", cue_f, NarrativeTypes.DialectAffinity.MANDARIN, 104729)
		var state_f: VoiceNoteViewState = stage_node.call("get_voice_state") as VoiceNoteViewState
		audio_blocked_f = (
			state_f != null
			and state_f.transport == NarrativeTypes.VoiceTransport.IDLE
			and state_f.cue_id == &""
			and not BLOCKED_FAMILY_VOICES.has(String(state_f.cue_id))
		)
		_assert_true(audio_blocked_f, "AudioStage silently refuses home_voice_f with zero fallback when family_boundary_locked=true")

		var cue_m: VoiceCue = VoiceCue.new()
		cue_m.character_voice_key = &"home_voice_m"
		cue_m.bus_name = AudioBusNames.VOICE_CLOSE
		stage_node.call("play_voice", cue_m, NarrativeTypes.DialectAffinity.MANDARIN, 104729)
		var state_m: VoiceNoteViewState = stage_node.call("get_voice_state") as VoiceNoteViewState
		audio_blocked_m = (
			state_m != null
			and state_m.transport == NarrativeTypes.VoiceTransport.IDLE
			and state_m.cue_id == &""
			and not BLOCKED_FAMILY_VOICES.has(String(state_m.cue_id))
		)
		_assert_true(audio_blocked_m, "AudioStage silently refuses home_voice_m with zero fallback when family_boundary_locked=true")

		_free_node_sync(stage_node)

	_family_safety_report = {
		"overlay_scenario_id": "family_boundary_locked_overlay",
		"probe_scenario_id": "family_boundary_locked_home_probe",
		"overlay_violations": overlay_violations.size(),
		"probe_violations": probe_violations.size(),
		"p0_3_04_home_blocked": not probe_beats.has("P0_3_04_HOME"),
		"audio_stage_blocked_home_voice_f": audio_blocked_f,
		"audio_stage_blocked_home_voice_m": audio_blocked_m,
		"exit_warm_family_safe_excluded": not allowed_exits.has(BranchRouter.EXIT_WARM_FAMILY_SAFE),
	}
	return true


func test_pure_silence_playthrough_e2e() -> bool:
	var silence_cfg: Dictionary = {
		"scenario_id": "pure_silence",
		"expected_route": &"zhen",
		"lock_family": false,
		"pure_silence": true,
		"choices": {
			&"P0_2_03": &"P0_2_03_COLD",
			&"A1_2_05": &"A1_2_05_WATER",
			&"A2_1_07": &"A2_1_07_PHONE",
			&"a3_2_02": &"a3_phone_face_down",
			&"a3_3_05": &"a3_no_reply",
			&"a4_3_01": &"a4_v_fold",
			&"a4_4_05_exits": &"a4_exit_stay",
		},
	}
	var silence_report: Dictionary = _run_full_playthrough(silence_cfg)
	_playthrough_reports.append(silence_report)

	var beats: Array = silence_report.get("visited_beats", []) as Array
	_assert_eq(bool(silence_report.get("reached_start", false)), true, "pure_silence starts at P0_BUS")
	_assert_eq(bool(silence_report.get("reached_finale", false)), true, "pure_silence reaches A4_FINALE_KEEPSAKE")
	_assert_eq(bool(silence_report.get("journey_completed", false)), true, "pure_silence finishes with zero dead ends")
	_assert_true(beats.has("a4_3_02_fold"), "pure_silence takes silent fold beat a4_3_02_fold")
	_assert_true(not beats.has("a4_3_02_mic"), "pure_silence never requires microphone beat a4_3_02_mic")
	_assert_true(not beats.has("a4_3_02_click"), "pure_silence never requires spoken click beat a4_3_02_click")
	_assert_true(beats.has("a4_4_06_end"), "pure_silence reaches closing beat a4_4_06_end")
	return true


func test_warmth_ledger_save_reload_and_atomic_hard_delete_e2e() -> bool:
	var save_dir: String = _make_temp_user_dir("e2e_ledger_rollback")
	var slot_id: StringName = &"slot_1"
	var save_file_path: String = save_dir.path_join("slot_1.json")
	var tmp_file_path: String = save_file_path + ".tmp"
	var bak_file_path: String = save_file_path + ".bak"

	var target_moment_id: StringName = &"A1_SAVE_TOMORROW_a1_place_note_cup"
	var kept_moment_id: StringName = &"A1_HOT_MEAL_a1_hold_steam_cup"
	var door_moment_id: StringName = &"P0_DOOR_p0_door_lift_bag"
	var desk_stage_id: StringName = &"scene_02_apt_night_desk"
	var target_prop_id: StringName = &"prop_calendar_note"
	var target_prop_key: StringName = WarmthLedgerState.make_prop_key(desk_stage_id, target_prop_id)
	var kept_prop_id: StringName = &"prop_hot_cup"

	# Phase 1: Play live through P0_BUS -> A1_SAVE_TOMORROW triggering tactile prop actions.
	var rt_first: Node = _create_story_runtime(save_dir, false)
	_assert_true(rt_first != null, "first StoryRuntime instantiates cleanly")
	if rt_first == null:
		return true
	_connect_runtime_signals(rt_first, false)

	rt_first.call("start_new", NarrativeTypes.RunMode.FULL_RUN, 104729, slot_id)

	var triggered_door_prop: bool = false
	var triggered_cup_prop: bool = false
	var triggered_note_prop: bool = false
	var phase1_steps: int = 0
	var reached_save_checkpoint: bool = false

	while phase1_steps < MAX_STEPS_PER_RUN and not _run_journey_ended:
		phase1_steps += 1
		if bool(rt_first.call("is_in_silence_hold")):
			rt_first.call("step_holds", 10.0)
			continue
		var ev: SceneEventDef = rt_first.call("current_event") as SceneEventDef
		var beat: DialogueBeat = rt_first.call("current_beat") as DialogueBeat
		if ev == null or beat == null:
			break
		if ev.event_id == &"P0_DOOR" and not triggered_door_prop and beat.beat_id == &"P0_4_07":
			triggered_door_prop = true
			rt_first.call("submit_prop_action", &"p0_door_lift_bag")
			continue
		if ev.event_id == &"A1_HOT_MEAL" and not triggered_cup_prop and beat.beat_id == &"A1_2_05":
			triggered_cup_prop = true
			rt_first.call("submit_prop_action", &"a1_hold_steam_cup")
			continue
		if ev.event_id == &"A1_SAVE_TOMORROW" and not triggered_note_prop and beat.beat_id == &"A1_4_04":
			triggered_note_prop = true
			rt_first.call("submit_prop_action", &"a1_place_note_cup")
			reached_save_checkpoint = true
			break
		if not beat.choices.is_empty():
			rt_first.call("submit_choice", beat.choices[0].choice_id)
		else:
			rt_first.call("advance_beat")

	_assert_true(reached_save_checkpoint, "reached A1_SAVE_TOMORROW tactile prop checkpoint")
	var snap_before: WarmthLedgerState = rt_first.call("snapshot") as WarmthLedgerState
	_assert_true(snap_before.has_moment(door_moment_id), "door moment recorded before reload")
	_assert_true(snap_before.has_moment(kept_moment_id), "steam cup moment recorded before reload")
	_assert_true(snap_before.has_moment(target_moment_id), "note-under-cup moment recorded before reload")
	_assert_eq(snap_before.get_prop_state(desk_stage_id, target_prop_id), &"note_under_cup", "note prop state set before reload")
	_assert_eq(snap_before.get_prop_state(desk_stage_id, kept_prop_id), &"steam_softened", "cup prop state set before reload")

	_free_node_sync(rt_first)

	_assert_true(FileAccess.file_exists(save_file_path), "slot_1.json exists on disk after save")
	_assert_true(not FileAccess.file_exists(tmp_file_path), "zero .tmp residue after atomic save")
	_assert_true(FileAccess.file_exists(bak_file_path), "normal multi-commit atomic save retains crash-recovery .bak")
	_audited_save_files.append(save_file_path)

	# Phase 2: Boot brand-new StoryRuntime, reload from disk, verify persistence, then hard-delete 1 moment.
	var rt_second: Node = _create_story_runtime(save_dir, false)
	_assert_true(rt_second != null, "second StoryRuntime instantiates cleanly for reload")
	if rt_second == null:
		return true
	_connect_runtime_signals(rt_second, false)

	var resumed_ok: bool = bool(rt_second.call("continue_saved", slot_id))
	_assert_eq(resumed_ok, true, "continue_saved reloads slot_1 from disk")

	var snap_reloaded: WarmthLedgerState = rt_second.call("snapshot") as WarmthLedgerState
	_assert_eq(snap_reloaded.current_event_id, &"A1_SAVE_TOMORROW", "reloaded state resumes at A1_SAVE_TOMORROW")
	_assert_true(snap_reloaded.has_moment(target_moment_id), "target moment persisted across reload")
	_assert_true(snap_reloaded.has_moment(kept_moment_id), "kept moment persisted across reload")
	_assert_eq(snap_reloaded.get_prop_state(desk_stage_id, target_prop_id), &"note_under_cup", "target prop state persisted across reload")

	_run_reverted_props.clear()
	rt_second.call("delete_moment", target_moment_id)

	var snap_after_del: WarmthLedgerState = rt_second.call("snapshot") as WarmthLedgerState
	_assert_true(not snap_after_del.has_moment(target_moment_id), "hard-deleted moment removed from live state")
	_assert_true(snap_after_del.has_moment(kept_moment_id), "unrelated steam cup moment preserved after single delete")
	_assert_true(snap_after_del.has_moment(door_moment_id), "unrelated door moment preserved after single delete")
	_assert_eq(snap_after_del.get_prop_state(desk_stage_id, target_prop_id), &"default", "bound room prop state rolled back to default")
	_assert_true(not snap_after_del.stage_prop_states.has(target_prop_key), "reverted prop key erased from stage_prop_states")
	_assert_eq(snap_after_del.get_prop_state(desk_stage_id, kept_prop_id), &"steam_softened", "unrelated room prop state intact")
	_assert_true(_run_reverted_props.has(String(target_prop_key)), "prop_state_reverted signal fired for reverted room prop")

	# Phase 3: Direct raw-disk inspection + fresh WarmthLedger reload to guarantee zero disk residue.
	_assert_true(not FileAccess.file_exists(bak_file_path), "zero .bak residue after remove_moment_and_save hard-delete")
	_assert_true(not FileAccess.file_exists(tmp_file_path), "zero .tmp residue after remove_moment_and_save hard-delete")
	var disk_files: PackedStringArray = _list_dir_files(save_dir)
	var residual_files: Array[String] = []
	for fname: String in disk_files:
		if fname.ends_with(".tmp") or fname.ends_with(".bak") or fname.contains(".corrupt."):
			residual_files.append(fname)
	_assert_eq(residual_files.size(), 0, "zero .tmp/.bak/.corrupt residue files on disk after hard-delete")

	var raw_json_after: String = FileAccess.get_file_as_string(save_file_path)
	_assert_true(not raw_json_after.is_empty(), "slot_1.json readable after hard-delete")
	_assert_true(not raw_json_after.contains(String(target_moment_id)), "deleted moment_id absent from raw disk JSON")
	_assert_true(not raw_json_after.contains(String(target_prop_id)), "reverted prop_node_id absent from raw disk JSON")
	_assert_true(not raw_json_after.contains("note_under_cup"), "reverted prop state absent from raw disk JSON")
	_assert_true(raw_json_after.contains(String(kept_moment_id)), "unrelated moment still present in raw disk JSON")

	var fresh_ledger: WarmthLedger = WarmthLedger.new(save_dir, false)
	var reloaded_after_del: WarmthLedgerState = fresh_ledger.load_state(slot_id)
	_assert_eq(fresh_ledger.last_status(), "loaded", "fresh WarmthLedger cleanly reloads post-delete save")
	_assert_true(not reloaded_after_del.has_moment(target_moment_id), "reloaded post-delete state has no deleted moment")
	_assert_eq(reloaded_after_del.get_prop_state(desk_stage_id, target_prop_id), &"default", "reloaded post-delete prop state is default")
	_assert_eq(reloaded_after_del.get_prop_state(desk_stage_id, kept_prop_id), &"steam_softened", "reloaded post-delete unrelated prop intact")

	# Also verify optional plain-Markdown export produces clean keepsake notes with zero deleted residue.
	var notes_err: Error = fresh_ledger.export_notes(slot_id)
	_assert_eq(notes_err, OK, "WarmthLedger.export_notes succeeds")
	var notes_path: String = save_dir.path_join("slot_1_warmth_notes.md")
	if FileAccess.file_exists(notes_path):
		var notes_txt: String = FileAccess.get_file_as_string(notes_path)
		_assert_true(not notes_txt.contains(String(target_moment_id)), "exported notes contain zero deleted moment residue")

	# Phase 4: Finish resumed playthrough to A4_FINALE_KEEPSAKE to prove save/reload + delete causes zero dead ends.
	var phase4_steps: int = _drive_runtime_to_completion(rt_second, {}, false)
	_assert_true(phase4_steps > 0 and phase4_steps < MAX_STEPS_PER_RUN, "reloaded playthrough advances cleanly after delete")
	_assert_eq(_run_journey_ended, true, "reloaded playthrough reaches journey_ended after single-moment hard-delete")
	_assert_true(_run_visited_beats.has("a4_4_06_end"), "reloaded playthrough reaches A4_FINALE_KEEPSAKE closing beat")

	_free_node_sync(rt_second)

	_rollback_report = {
		"deleted_moment_id": String(target_moment_id),
		"reverted_prop_key": String(target_prop_key),
		"kept_moment_id": String(kept_moment_id),
		"reverted_signal_received": _run_reverted_props.has(String(target_prop_key)),
		"residual_disk_files": residual_files,
		"raw_disk_zero_residue": not raw_json_after.contains(String(target_moment_id))
			and not raw_json_after.contains(String(target_prop_id))
			and not raw_json_after.contains("note_under_cup"),
		"reloaded_prop_state_after_delete": String(reloaded_after_del.get_prop_state(desk_stage_id, target_prop_id)),
		"resumed_run_reached_finale": _run_journey_ended and _run_visited_beats.has("a4_4_06_end"),
	}
	return true


func test_zero_forbidden_telemetry_keys_on_disk() -> bool:
	_assert_true(_audited_save_files.size() >= 9, "at least 9 on-disk save files generated across E2E scenarios")

	var scanned_files: int = 0
	var forbidden_hits: Array[String] = []

	for file_path: String in _audited_save_files:
		if not FileAccess.file_exists(file_path):
			_record_fail("expected save file missing during telemetry audit: " + file_path)
			continue
		scanned_files += 1
		var raw_text: String = FileAccess.get_file_as_string(file_path)
		var parser: JSON = JSON.new()
		var parse_err: Error = parser.parse(raw_text)
		_assert_eq(parse_err, OK, "disk save JSON parses cleanly: " + file_path.get_file())
		if parse_err == OK and parser.data is Dictionary:
			var payload: Dictionary = parser.data as Dictionary
			var val_err: String = WarmthLedger.validate_payload(payload)
			_assert_eq(val_err, "", "WarmthLedger.validate_payload clean for " + file_path.get_file())
			var nested_hits: Array[String] = _find_forbidden_keys_recursive(payload, "")
			for hit: String in nested_hits:
				forbidden_hits.append("%s:%s" % [file_path.get_file(), hit])

		for forbidden_key: String in WarmthLedgerState.FORBIDDEN_TELEMETRY_KEYS:
			if raw_text.contains("\"%s\"" % forbidden_key):
				forbidden_hits.append("%s:raw:%s" % [file_path.get_file(), forbidden_key])

	_assert_eq(forbidden_hits.size(), 0, "ZERO FORBIDDEN_TELEMETRY_KEYS found in any on-disk save file")

	# Negative guard check: confirm WarmthLedger.validate_payload rejects every forbidden key.
	var rejected_all: bool = true
	for forbidden_key: String in WarmthLedgerState.FORBIDDEN_TELEMETRY_KEYS:
		var bad_payload: Dictionary = WarmthLedgerState.new().to_dict()
		bad_payload[forbidden_key] = 42
		if WarmthLedger.validate_payload(bad_payload).is_empty():
			rejected_all = false
			_record_fail("validate_payload failed to reject forbidden key: " + forbidden_key)
	_assert_true(rejected_all, "WarmthLedger.validate_payload rejects all %d FORBIDDEN_TELEMETRY_KEYS" % WarmthLedgerState.FORBIDDEN_TELEMETRY_KEYS.size())

	_telemetry_report = {
		"save_files_scanned": scanned_files,
		"forbidden_key_dictionary_size": WarmthLedgerState.FORBIDDEN_TELEMETRY_KEYS.size(),
		"forbidden_hits": forbidden_hits,
		"negative_guard_all_rejected": rejected_all,
	}
	return true


func _run_full_playthrough(cfg: Dictionary) -> Dictionary:
	var scenario_id: String = String(cfg.get("scenario_id", "unnamed"))
	var lock_family: bool = bool(cfg.get("lock_family", false))
	var pure_silence: bool = bool(cfg.get("pure_silence", false))
	var attempt_home_probe: bool = bool(cfg.get("attempt_home_contact_probe", false))
	var choice_map: Dictionary = cfg.get("choices", {}) as Dictionary

	var save_dir: String = _make_temp_user_dir("e2e_" + scenario_id)
	var slot_id: StringName = &"slot_1"
	var save_path: String = save_dir.path_join("slot_1.json")

	var rt: Node = _create_story_runtime(save_dir, false)
	_assert_true(rt != null, "%s StoryRuntime loads cleanly" % scenario_id)
	if rt == null:
		return {"scenario_id": scenario_id, "error": "runtime_init_failed"}

	_connect_runtime_signals(rt, lock_family)
	rt.call("start_new", NarrativeTypes.RunMode.FULL_RUN, 104729, slot_id)

	if lock_family:
		rt.call("lock_family_boundary")
	if attempt_home_probe:
		# Inject contact_is_home directly into active state's profile flags to verify
		# P0_3_04_HOME (home_voice_f) stays hard-blocked even under adversarial home-contact flags.
		var active_state: Variant = rt.get("_state")
		if active_state is WarmthLedgerState:
			(active_state as WarmthLedgerState).profile.set_flag(&"contact_is_home")

	var step_count: int = _drive_runtime_to_completion(rt, choice_map, pure_silence)
	_assert_true(step_count > 0 and step_count < MAX_STEPS_PER_RUN, "%s completes within step bound (%d/%d)" % [scenario_id, step_count, MAX_STEPS_PER_RUN])

	var resolved_route: StringName = rt.call("active_route") as StringName
	var resolved_track: StringName = rt.call("active_six_track") as StringName
	var carryout_phrase: String = String(rt.call("get_route_carryout_phrase", resolved_route))
	var is_locked_after: bool = bool(rt.call("is_family_boundary_locked"))
	var final_snap: WarmthLedgerState = _run_final_state if _run_final_state != null else (rt.call("snapshot") as WarmthLedgerState)

	_free_node_sync(rt)

	if FileAccess.file_exists(save_path):
		_audited_save_files.append(save_path)

	var disk_forbidden: Array[String] = []
	if FileAccess.file_exists(save_path):
		var raw_disk: String = FileAccess.get_file_as_string(save_path)
		var parser: JSON = JSON.new()
		if parser.parse(raw_disk) == OK and parser.data is Dictionary:
			disk_forbidden = _find_forbidden_keys_recursive(parser.data as Dictionary, "")

	var reached_start: bool = _run_visited_events.size() > 0 and _run_visited_events[0] == String(START_EVENT_ID)
	var reached_finale: bool = _run_visited_events.has(String(FINALE_EVENT_ID))
	for req_beat: StringName in FINALE_REQUIRED_BEATS:
		if not _run_visited_beats.has(String(req_beat)):
			reached_finale = false

	var joined_text: String = "\n".join(_run_text_lines)
	var joined_voices: String = "|".join(_run_voice_cues)
	var joined_beats: String = ",".join(_run_visited_beats)

	return {
		"scenario_id": scenario_id,
		"expected_route": String(cfg.get("expected_route", "")),
		"resolved_route": String(resolved_route),
		"resolved_six_track": String(resolved_track),
		"family_boundary_locked": is_locked_after,
		"pure_silence": pure_silence,
		"reached_start": reached_start,
		"reached_finale": reached_finale,
		"journey_completed": _run_journey_ended and final_snap.journey_completed,
		"completed_exit_id": String(final_snap.completed_exit_id),
		"carryout_phrase": carryout_phrase,
		"step_count": step_count,
		"event_count": _run_visited_events.size(),
		"beat_count": _run_visited_beats.size(),
		"visited_events": _run_visited_events.duplicate(),
		"visited_beats": _run_visited_beats.duplicate(),
		"voice_keys": _dedupe_strings(_run_voice_keys),
		"voice_cues": _run_voice_cues.duplicate(),
		"text_line_count": _run_text_lines.size(),
		"text_footprint_hash": joined_text.sha256_text(),
		"voice_footprint_hash": joined_voices.sha256_text(),
		"beat_path_hash": joined_beats.sha256_text(),
		"forbidden_family_hits": _run_family_violations.duplicate(),
		"forbidden_telemetry_keys_on_disk": disk_forbidden,
	}


func _drive_runtime_to_completion(rt: Node, choice_map: Dictionary, pure_silence: bool) -> int:
	var steps: int = 0
	while steps < MAX_STEPS_PER_RUN and not _run_journey_ended:
		steps += 1
		if bool(rt.call("is_in_silence_hold")):
			rt.call("step_holds", 10.0)
			continue

		var ev: SceneEventDef = rt.call("current_event") as SceneEventDef
		var beat: DialogueBeat = rt.call("current_beat") as DialogueBeat
		if ev == null or beat == null:
			_record_fail("dead end: null current_event or current_beat while not in hold (step=%d)" % steps)
			return steps

		var before_sig: String = _runtime_cursor_signature(rt)

		if not beat.choices.is_empty():
			var chosen_id: StringName = _pick_choice_for_beat(beat, choice_map, pure_silence)
			if chosen_id == &"":
				_record_fail("dead end: no valid choice found on beat %s" % String(beat.beat_id))
				return steps
			rt.call("submit_choice", chosen_id)
		else:
			if beat.voice_cue != null and beat.voice_cue.cue_id != &"":
				rt.call("submit_voice_note_completed", beat.voice_cue.cue_id, &"finished")
				if not _run_journey_ended and _runtime_cursor_signature(rt) == before_sig:
					rt.call("advance_beat")
			else:
				rt.call("advance_beat")

		if not _run_journey_ended and _runtime_cursor_signature(rt) == before_sig:
			_record_fail("dead end: cursor stalled on %s (step=%d)" % [before_sig, steps])
			return steps

	return steps


func _pick_choice_for_beat(beat: DialogueBeat, choice_map: Dictionary, pure_silence: bool) -> StringName:
	if choice_map.has(beat.beat_id):
		var scripted_id: StringName = StringName(String(choice_map[beat.beat_id]))
		for choice: BeatChoice in beat.choices:
			if choice.choice_id == scripted_id:
				return scripted_id
	if pure_silence:
		for choice: BeatChoice in beat.choices:
			if choice.is_quiet_option:
				return choice.choice_id
	if not beat.choices.is_empty():
		return beat.choices[0].choice_id
	return &""


func _runtime_cursor_signature(rt: Node) -> String:
	var ev: SceneEventDef = rt.call("current_event") as SceneEventDef
	var beat: DialogueBeat = rt.call("current_beat") as DialogueBeat
	var ev_s: String = String(ev.event_id) if ev != null else "null"
	var beat_s: String = String(beat.beat_id) if beat != null else "null"
	var hold_s: String = "1" if bool(rt.call("is_in_silence_hold")) else "0"
	return "%s|%s|%s|%d" % [ev_s, beat_s, hold_s, _run_visited_beats.size()]


func _create_story_runtime(save_dir: String, memory_only: bool) -> Node:
	var script_res: Resource = ResourceLoader.load(STORY_RUNTIME_SCRIPT_PATH)
	if not (script_res is GDScript):
		_record_fail("failed to load story_runtime.gd")
		return null
	var rt: Node = (script_res as GDScript).new() as Node
	rt.name = "E2EStoryRuntime"
	var store: WarmthLedger = WarmthLedger.new(save_dir, memory_only)
	rt.call("configure", null, store)
	root.add_child(rt)
	var loaded: bool = bool(rt.call("load_story_bundle", STORY_DATA_DIR))
	if not loaded:
		_record_fail("StoryRuntime failed to load story bundle from " + STORY_DATA_DIR)
		_free_node_sync(rt)
		return null
	return rt


func _connect_runtime_signals(rt: Node, check_family_lock: bool) -> void:
	_run_visited_events.clear()
	_run_visited_beats.clear()
	_run_text_lines.clear()
	_run_voice_keys.clear()
	_run_voice_cues.clear()
	_run_tactile_actions.clear()
	_run_family_violations.clear()
	_run_reverted_props.clear()
	_run_journey_ended = false
	_run_final_state = null
	_run_check_family_lock = check_family_lock

	rt.connect("event_entered", _on_event_entered)
	rt.connect("beat_started", _on_beat_started)
	rt.connect("tactile_resolved", _on_tactile_resolved)
	rt.connect("journey_ended", _on_journey_ended)
	rt.connect("prop_state_reverted", _on_prop_state_reverted)


func _on_event_entered(ev: SceneEventDef) -> void:
	if ev == null:
		return
	_run_visited_events.append(String(ev.event_id))
	if _run_check_family_lock and ev.is_family_reconcile_prompt:
		_run_family_violations.append("event:%s:is_family_reconcile_prompt" % String(ev.event_id))


func _on_beat_started(beat: DialogueBeat) -> void:
	if beat == null:
		return
	var bid: String = String(beat.beat_id)
	_run_visited_beats.append(bid)

	var trimmed_line: String = beat.line_text.strip_edges()
	if not trimmed_line.is_empty():
		_run_text_lines.append("%s:%s" % [bid, trimmed_line])

	if beat.voice_cue != null:
		var vk: String = String(beat.voice_cue.character_voice_key)
		var cid: String = String(beat.voice_cue.cue_id)
		if not vk.is_empty():
			_run_voice_keys.append(vk)
		_run_voice_cues.append("%s:%s/%s" % [bid, vk, cid])
		if _run_check_family_lock:
			var rp: String = String(beat.voice_cue.role_pool)
			if BLOCKED_FAMILY_VOICES.has(vk) or BLOCKED_FAMILY_VOICES.has(rp) or BLOCKED_FAMILY_VOICES.has(cid):
				_run_family_violations.append("beat:%s:blocked_voice:%s/%s/%s" % [bid, vk, rp, cid])

	if beat.has_meta(&"voice_note"):
		var vn_raw: Variant = beat.get_meta(&"voice_note")
		if vn_raw is Dictionary:
			var vn_dict: Dictionary = vn_raw as Dictionary
			var vn_spk: String = String(vn_dict.get("speaker_branch_id", ""))
			var vn_cue: String = String(vn_dict.get("cue_id", ""))
			if not vn_spk.is_empty() and not _run_voice_keys.has(vn_spk):
				_run_voice_keys.append(vn_spk)
			if not vn_cue.is_empty():
				_run_voice_cues.append("%s:vn:%s/%s" % [bid, vn_spk, vn_cue])
			if _run_check_family_lock:
				if BLOCKED_FAMILY_VOICES.has(vn_spk) or BLOCKED_FAMILY_VOICES.has(vn_cue):
					_run_family_violations.append("beat:%s:blocked_voice_note:%s/%s" % [bid, vn_spk, vn_cue])

	if _run_check_family_lock:
		if beat.has_meta(&"is_family_reconcile_prompt") and bool(beat.get_meta(&"is_family_reconcile_prompt")):
			_run_family_violations.append("beat:%s:is_family_reconcile_prompt" % bid)
		_scan_text_for_family_terms(bid, "line_text", beat.line_text)
		_scan_text_for_family_terms(bid, "speaker_display", beat.speaker_display)
		for choice: BeatChoice in beat.choices:
			_scan_text_for_family_terms(bid, "choice:" + String(choice.choice_id), choice.label_text)


func _scan_text_for_family_terms(beat_id: String, field_name: String, text: String) -> void:
	if text.is_empty():
		return
	for term: String in FORBIDDEN_FAMILY_TERMS:
		if text.contains(term):
			_run_family_violations.append("beat:%s:%s:contains_%s" % [beat_id, field_name, term])


func _on_tactile_resolved(action: TactilePropAction) -> void:
	if action != null:
		_run_tactile_actions.append(String(action.action_id))


func _on_journey_ended(final_state: WarmthLedgerState) -> void:
	_run_journey_ended = true
	_run_final_state = final_state


func _on_prop_state_reverted(stage_id: StringName, prop_id: StringName) -> void:
	_run_reverted_props.append("%s:%s" % [String(stage_id), String(prop_id)])


func _find_forbidden_keys_recursive(node: Variant, path_prefix: String) -> Array[String]:
	var hits: Array[String] = []
	if node is Dictionary:
		var d: Dictionary = node as Dictionary
		for raw_k: Variant in d.keys():
			var key_s: String = String(raw_k)
			var cur_path: String = key_s if path_prefix.is_empty() else ("%s.%s" % [path_prefix, key_s])
			if WarmthLedgerState.FORBIDDEN_TELEMETRY_KEYS.has(key_s):
				hits.append(cur_path)
			var sub_hits: Array[String] = _find_forbidden_keys_recursive(d[raw_k], cur_path)
			for sh: String in sub_hits:
				hits.append(sh)
	elif node is Array:
		var arr: Array = node as Array
		for i: int in range(arr.size()):
			var sub_hits_a: Array[String] = _find_forbidden_keys_recursive(arr[i], "%s[%d]" % [path_prefix, i])
			for sha: String in sub_hits_a:
				hits.append(sha)
	return hits


func _dedupe_strings(items: Array[String]) -> Array[String]:
	var seen: Dictionary[String, bool] = {}
	var out: Array[String] = []
	for s: String in items:
		if not seen.has(s):
			seen[s] = true
			out.append(s)
	return out


func _make_temp_user_dir(tag: String) -> String:
	var dir_path: String = "user://%s_%d_%d" % [tag, OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	_temp_dirs.append(dir_path)
	return dir_path


func _list_dir_files(dir_path: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var abs_dir: String = ProjectSettings.globalize_path(dir_path)
	var d: DirAccess = DirAccess.open(abs_dir)
	if d == null:
		return out
	d.list_dir_begin()
	var fname: String = d.get_next()
	while not fname.is_empty():
		if not d.current_is_dir():
			out.append(fname)
		fname = d.get_next()
	d.list_dir_end()
	return out


func _cleanup_user_dir(dir_path: String) -> void:
	var abs_dir: String = ProjectSettings.globalize_path(dir_path)
	var d: DirAccess = DirAccess.open(abs_dir)
	if d == null:
		return
	d.list_dir_begin()
	var fname: String = d.get_next()
	while not fname.is_empty():
		if not d.current_is_dir():
			DirAccess.remove_absolute(abs_dir.path_join(fname))
		fname = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(abs_dir)


func _free_node_sync(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node.has_method("prepare_shutdown"):
		node.call("prepare_shutdown")
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func _write_report_json(report_path: String) -> bool:
	var parent_dir: String = report_path.get_base_dir()
	var mk_err: Error = DirAccess.make_dir_recursive_absolute(parent_dir)
	if mk_err != OK and mk_err != ERR_ALREADY_EXISTS:
		return false

	var verdict: String = "PASS" if (_failed == 0 and _passed > 0) else "FAIL"
	var payload: Dictionary = {
		"schema": "pkson.reboot_v9.e2e_playthrough_report.v1",
		"suite": "test_full_playthrough_e2e",
		"verdict": verdict,
		"godot_version": Engine.get_version_info().get("string", "4.8"),
		"generated_at_unix": int(Time.get_unix_time_from_system()),
		"assertions_passed": _passed,
		"assertions_failed": _failed,
		"distinctness": _distinctness_report,
		"family_boundary_safety": _family_safety_report,
		"warmth_ledger_rollback": _rollback_report,
		"telemetry_audit": _telemetry_report,
		"playthroughs": _playthrough_reports,
		"cases": _case_results,
		"failures": _failures,
	}

	var tmp_path: String = report_path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload, "  ") + "\n")
	f.flush()
	var write_err: Error = f.get_error()
	f.close()
	if write_err != OK:
		DirAccess.remove_absolute(tmp_path)
		return false
	return DirAccess.rename_absolute(tmp_path, report_path) == OK
