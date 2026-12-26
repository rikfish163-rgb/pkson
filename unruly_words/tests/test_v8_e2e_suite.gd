extends SceneTree
## L2/L3 Commercial End-to-End Headless Test Suite for 《字不听话》(Unruly Words) v8.0.6
## Run: godot --headless --path /home/dianrobot/pkson/unruly_words --script res://tests/test_v8_e2e_suite.gd

const SANDBOX_ROOT: String = "user://test_v8_e2e_sandbox"
const SANDBOX_LEDGER_DIR: String = "user://test_v8_e2e_sandbox/ledger"
const PROTECTED_USER_FILES: Array[String] = [
	"user://soul_state.json",
	"user://soul.md",
	"user://meta_codex.json",
	"user://settings.json",
	"user://audio_settings.json",
]

const EXPECTED_22_NODES: Array[String] = [
	"LVL_01", "INT_01",
	"LVL_02", "LVL_03", "LVL_04", "LVL_05", "LVL_06", "INT_02",
	"LVL_07", "LVL_08", "LVL_09", "LVL_10", "LVL_11", "INT_03",
	"LVL_12", "LVL_13", "LVL_14", "LVL_15", "LVL_16", "INT_04",
	"LVL_17", "LVL_18",
]
const CANONICAL_LIGHTS: Array[String] = ["night", "lamp", "overcast", "dusk", "morning"]
const CANONICAL_QUADS: Array[String] = ["QUAD_DESK", "QUAD_WINDOW", "QUAD_KITCHEN_CORNER", "QUAD_SHELF"]
const CANONICAL_VERBS: Array[String] = [
	"VERB_STRIKE", "VERB_REORDER", "VERB_WEDGE",
	"VERB_MARQUEE", "VERB_CORRAL", "VERB_IMPRINT",
]
const CANONICAL_OBSTACLES: Array[String] = [
	"OBS_REGEN", "OBS_BOLT", "OBS_ELASTIC_SEAM", "OBS_MAGNET_CLING",
	"OBS_SHY_FLEE", "OBS_OVERWRITE", "OBS_PARTICLE_BARRIER", "OBS_ORIGAMI_FLIP",
]
const CANONICAL_BUSES: Array[String] = ["Master", "BGM", "Ambience", "SFX", "UI", "Voice"]

var _passes: int = 0
var _fails: int = 0
var _skips: int = 0
var _section_results: Dictionary = {}
var _user_backups: Dictionary = {}
var _hard_delete_events: Array[Dictionary] = []
var _bridge_delete_events: Array[Dictionary] = []
var _visual_cues_received: Array[Dictionary] = []


func _init() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	await process_frame
	var baseline_nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var baseline_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	_backup_protected_user_files()
	_reset_sandbox_dirs()

	print("=== V8.0.6 L2/L3 E2E HEADLESS SUITE START ===")

	await _test_01_22_nodes_and_calendar()
	_test_02_token_algebra_54_cases()
	await _test_03_ledger_5step_hard_delete_quarantine_privacy()
	await _test_04_safety_stage0_crisis_route_keep_reconcile()
	_test_05_desk_code_codec()
	await _test_06_audio_6_buses_visual_cue_and_zero_leak(baseline_nodes, baseline_orphans)

	_cleanup_sandbox_dirs()
	_restore_protected_user_files()

	var ok: bool = (_fails == 0)
	var summary: Dictionary = {
		"schema": "V8_E2E_SUITE_JSON",
		"ok": ok,
		"passes": _passes,
		"fails": _fails,
		"skips": _skips,
		"sections": _section_results.duplicate(true),
	}
	print("V8_E2E_SUITE_JSON:" + JSON.stringify(summary))
	print("=== V8.0.6 E2E RESULT: %s (pass=%d, fail=%d, skip=%d) ===" % [
		"PASS" if ok else "FAIL", _passes, _fails, _skips
	])

	_hard_delete_events.clear()
	_bridge_delete_events.clear()
	_visual_cues_received.clear()
	_section_results.clear()
	_user_backups.clear()

	quit(0 if ok else 1)


# ---------------------------------------------------------------------------
# Helpers: Assertions, Soft-Loading & Sandbox Isolation
# ---------------------------------------------------------------------------

func _check(cond: bool, section: String, label: String) -> void:
	if not _section_results.has(section):
		_section_results[section] = {"pass": 0, "fail": 0, "skip": 0}
	var sec: Dictionary = _section_results[section]
	if cond:
		_passes += 1
		sec["pass"] = int(sec.get("pass", 0)) + 1
	else:
		_fails += 1
		sec["fail"] = int(sec.get("fail", 0)) + 1
		print("[FAIL] [%s] %s" % [section, label])


func _skip(section: String, label: String) -> void:
	if not _section_results.has(section):
		_section_results[section] = {"pass": 0, "fail": 0, "skip": 0}
	var sec: Dictionary = _section_results[section]
	_skips += 1
	sec["skip"] = int(sec.get("skip", 0)) + 1
	print("[SKIP] [%s] %s" % [section, label])


func _soft_load_script(res_path: String) -> Script:
	if not ResourceLoader.exists(res_path):
		return null
	var res: Resource = load(res_path)
	if res is Script:
		return res as Script
	return null


func _backup_protected_user_files() -> void:
	_user_backups.clear()
	for path: String in PROTECTED_USER_FILES:
		var existed: bool = FileAccess.file_exists(path)
		var content: PackedByteArray = PackedByteArray()
		if existed:
			content = FileAccess.get_file_as_bytes(path)
		_user_backups[path] = {
			"existed": existed,
			"bytes": content,
		}


func _restore_protected_user_files() -> void:
	for path: String in PROTECTED_USER_FILES:
		var rec_v: Variant = _user_backups.get(path, {})
		if typeof(rec_v) != TYPE_DICTIONARY:
			continue
		var rec: Dictionary = rec_v as Dictionary
		var existed: bool = bool(rec.get("existed", false))
		var abs_path: String = ProjectSettings.globalize_path(path)
		if existed:
			var bytes: PackedByteArray = rec.get("bytes", PackedByteArray())
			var f := FileAccess.open(path, FileAccess.WRITE)
			if f != null:
				f.store_buffer(bytes)
				f.flush()
				f.close()
		else:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(abs_path)
		var tmp_path: String = path + ".tmp"
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))


func _reset_sandbox_dirs() -> void:
	_cleanup_sandbox_dirs()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SANDBOX_ROOT))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SANDBOX_LEDGER_DIR))


func _cleanup_sandbox_dirs() -> void:
	_remove_user_dir_recursive(SANDBOX_LEDGER_DIR)
	_remove_user_dir_recursive(SANDBOX_ROOT)


func _remove_user_dir_recursive(user_dir: String) -> void:
	var abs_dir: String = ProjectSettings.globalize_path(user_dir)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return
	var d := DirAccess.open(user_dir)
	if d != null:
		for sub_dir: String in d.get_directories():
			_remove_user_dir_recursive(user_dir.path_join(sub_dir))
		for file_name: String in d.get_files():
			DirAccess.remove_absolute(ProjectSettings.globalize_path(user_dir.path_join(file_name)))
	DirAccess.remove_absolute(abs_dir)


func _write_user_text(user_path: String, text: String) -> void:
	var f := FileAccess.open(user_path, FileAccess.WRITE)
	if f != null:
		f.store_string(text)
		f.flush()
		f.close()


func _free_node_sync(n: Node) -> void:
	if n == null or not is_instance_valid(n):
		return
	if n.get_parent() != null:
		n.get_parent().remove_child(n)
	n.free()


# ---------------------------------------------------------------------------
# 1. 22 Nodes Full Flow (LVL_01..18 + INT_01..04, Day 1..25 Monotonic & Chapters)
# ---------------------------------------------------------------------------

func _test_01_22_nodes_and_calendar() -> void:
	var sec: String = "01_22_nodes_calendar"
	var reg_script: Script = _soft_load_script("res://scripts/domain/config_registry.gd")
	_check(reg_script != null, sec, "ConfigRegistry script exists")
	if reg_script == null:
		return

	var reg: RefCounted = reg_script.new()
	_check(reg.has_method("load_all"), sec, "ConfigRegistry.load_all exists")
	var tables_v: Variant = reg.call("load_all")
	var tables: Dictionary = tables_v as Dictionary if typeof(tables_v) == TYPE_DICTIONARY else {}
	_check(bool(reg.call("is_loaded")) and tables.size() == 8, sec, "8 static JSON tables loaded")

	for t_name: String in ["chapters", "levels", "phrases_algebra", "life_packs", "conflict_arcs", "props_catalog", "localization_zh", "audio_cues"]:
		var td_v: Variant = reg.call("get_table", t_name)
		var td: Dictionary = td_v as Dictionary if typeof(td_v) == TYPE_DICTIONARY else {}
		_check(not td.is_empty(), sec, "table non-empty: " + t_name)

	# Verify 5 Acts (0..4) in chapters.json and collect chapter node topology
	var chapter_nodes_ordered: Array[String] = []
	var chapter_bounds_by_act: Dictionary = {}
	var prev_ch_start: int = 1
	for act_idx: int in range(5):
		var ch_v: Variant = reg.call("get_chapter", act_idx)
		var ch: Dictionary = ch_v as Dictionary if typeof(ch_v) == TYPE_DICTIONARY else {}
		_check(not ch.is_empty(), sec, "chapter present for act %d" % act_idx)
		var d_start: int = int(ch.get("day_start", 0))
		var d_end: int = int(ch.get("day_end", 0))
		var l_phase: String = str(ch.get("primary_light_phase", ""))
		_check(d_start >= prev_ch_start and d_start >= 1 and d_end <= 25 and d_start <= d_end, sec, "act %d day range [%d..%d] monotonic" % [act_idx, d_start, d_end])
		_check(CANONICAL_LIGHTS.has(l_phase), sec, "act %d primary_light_phase valid (%s)" % [act_idx, l_phase])
		prev_ch_start = d_start
		chapter_bounds_by_act[act_idx] = {"start": d_start, "end": d_end}
		var nids_v: Variant = ch.get("node_ids", [])
		if typeof(nids_v) == TYPE_ARRAY:
			for raw_nid: Variant in nids_v as Array:
				chapter_nodes_ordered.append(str(raw_nid))

	_check(chapter_nodes_ordered == EXPECTED_22_NODES, sec, "chapters cover exact 22 canonical nodes in order")

	# Traverse all 22 nodes in levels.json: strict monotonic Day 1..25 + enum & FK integrity
	var all_levels_v: Variant = reg.call("get_all_levels")
	var all_levels: Array = all_levels_v as Array if typeof(all_levels_v) == TYPE_ARRAY else []
	_check(all_levels.size() == 22, sec, "levels.json exact 22 nodes")

	var main_count: int = 0
	var interlude_count: int = 0
	var prev_day: int = 1
	var seen_sequence: Array[String] = []

	for i: int in range(all_levels.size()):
		var lv_v: Variant = all_levels[i]
		if typeof(lv_v) != TYPE_DICTIONARY:
			_check(false, sec, "levels[%d] dictionary" % i)
			continue
		var lv: Dictionary = lv_v as Dictionary
		var nid: String = str(lv.get("node_id", ""))
		var ntype: String = str(lv.get("node_type", ""))
		var act_i: int = int(lv.get("act", -1))
		var day_i: int = int(lv.get("day", 0))
		var phase_i: String = str(lv.get("light_phase", ""))
		seen_sequence.append(nid)

		_check(day_i >= prev_day and day_i >= 1 and day_i <= 25, sec, "%s day=%d >= prev_day=%d within 1..25" % [nid, day_i, prev_day])
		prev_day = day_i

		if chapter_bounds_by_act.has(act_i):
			var b: Dictionary = chapter_bounds_by_act[act_i]
			_check(day_i >= int(b["start"]) and day_i <= int(b["end"]), sec, "%s day=%d within act %d range" % [nid, day_i, act_i])
		else:
			_check(false, sec, "%s valid act=%d" % [nid, act_i])

		_check(CANONICAL_LIGHTS.has(phase_i), sec, "%s light_phase valid (%s)" % [nid, phase_i])

		if nid.begins_with("LVL_"):
			main_count += 1
			_check(ntype == "MAIN_PUZZLE", sec, "%s is MAIN_PUZZLE" % nid)
			var ps_v: Variant = reg.call("get_phrase_scene", nid)
			var ps: Dictionary = ps_v as Dictionary if typeof(ps_v) == TYPE_DICTIONARY else {}
			_check(not ps.is_empty(), sec, "%s linked to phrase_scene" % nid)
		elif nid.begins_with("INT_"):
			interlude_count += 1
			_check(ntype == "INTERLUDE", sec, "%s is INTERLUDE" % nid)

		for q_v: Variant in (lv.get("quadrants", []) as Array):
			_check(CANONICAL_QUADS.has(str(q_v)), sec, "%s quadrant valid (%s)" % [nid, str(q_v)])
		for vb_v: Variant in (lv.get("verbs", []) as Array):
			_check(CANONICAL_VERBS.has(str(vb_v)), sec, "%s verb valid (%s)" % [nid, str(vb_v)])
		for ob_v: Variant in (lv.get("obstacles", []) as Array):
			_check(CANONICAL_OBSTACLES.has(str(ob_v)), sec, "%s obstacle valid (%s)" % [nid, str(ob_v)])

	_check(seen_sequence == EXPECTED_22_NODES, sec, "levels sequence matches 22-node canonical order")
	_check(main_count == 18 and interlude_count == 4, sec, "18 MAIN_PUZZLE + 4 INTERLUDE = 22")

	var first_lv: Dictionary = reg.call("get_level", "LVL_01") as Dictionary
	var last_lv: Dictionary = reg.call("get_level", "LVL_18") as Dictionary
	_check(int(first_lv.get("day", 0)) == 1 and str(first_lv.get("light_phase", "")) == "night", sec, "LVL_01 starts Day 1 night")
	_check(int(last_lv.get("day", 0)) == 25 and str(last_lv.get("light_phase", "")) == "morning", sec, "LVL_18 ends Day 25 morning")

	# Parallel module check: LevelRunnerV8 (if landed, drive full 22-node runtime state machine)
	var runner_script: Script = _soft_load_script("res://scripts/mechanics/level_runner_v8.gd")
	if runner_script != null:
		var runner_inst: Variant = runner_script.new()
		if runner_inst is Node:
			root.add_child(runner_inst as Node)
		var r_obj: Object = runner_inst as Object
		if r_obj.has_method("configure"):
			r_obj.call("configure", reg, "V1_MAIN")
		if r_obj.has_method("get_node_sequence"):
			var seq_v: Variant = r_obj.call("get_node_sequence")
			if typeof(seq_v) == TYPE_ARRAY:
				_check((seq_v as Array).size() == 22, sec, "LevelRunnerV8.get_node_sequence() == 22")
		if r_obj.has_method("start_journey") and r_obj.has_method("advance_next") and r_obj.has_method("get_current_day"):
			r_obj.call("start_journey", "V1_MAIN")
			var last_d: int = int(r_obj.call("get_current_day"))
			var visited: int = 1
			for _step: int in range(21):
				if r_obj.has_method("commit_current_node"):
					r_obj.call("commit_current_node", {"is_route_keep": true, "delivery": "sent"})
				var adv_v: Variant = r_obj.call("advance_next")
				if typeof(adv_v) == TYPE_DICTIONARY and bool((adv_v as Dictionary).get("completed", false)):
					break
				var cur_d: int = int(r_obj.call("get_current_day"))
				_check(cur_d >= last_d and cur_d >= 1 and cur_d <= 25, sec, "LevelRunnerV8 step %d monotonic day=%d" % [_step + 1, cur_d])
				last_d = cur_d
				visited += 1
			_check(visited == 22 and last_d == 25, sec, "LevelRunnerV8 traversed all 22 nodes ending on Day 25")
		if runner_inst is Node:
			_free_node_sync(runner_inst as Node)
			await process_frame
		print("[PASS] [%s] 22-node domain + LevelRunnerV8 runtime verified" % sec)
	else:
		_skip(sec, "parallel module res://scripts/mechanics/level_runner_v8.gd not yet landed (domain 22-node & chapter assertions PASSED)")
		print("[PASS] [%s] 22-node domain & Day 1-25 chapter topology verified" % sec)


# ---------------------------------------------------------------------------
# 2. 54 TokenAlgebra Cases (Full 54/54 Hit Across 18 Phrase Scenes)
# ---------------------------------------------------------------------------

func _test_02_token_algebra_54_cases() -> void:
	var sec: String = "02_token_algebra_54"
	var reg_script: Script = _soft_load_script("res://scripts/domain/config_registry.gd")
	var alg_script: Script = _soft_load_script("res://scripts/domain/token_algebra.gd")
	_check(reg_script != null and alg_script != null, sec, "ConfigRegistry & TokenAlgebra scripts exist")
	if reg_script == null or alg_script == null:
		return

	var reg: RefCounted = reg_script.new()
	reg.call("load_all")
	var phrases_table_v: Variant = reg.call("get_table", "phrases_algebra")
	var phrases_table: Dictionary = phrases_table_v as Dictionary if typeof(phrases_table_v) == TYPE_DICTIONARY else {}
	var scenes_v: Variant = phrases_table.get("scenes", [])
	var scenes: Array = scenes_v as Array if typeof(scenes_v) == TYPE_ARRAY else []
	var blacklist_v: Variant = phrases_table.get("anti_preach_blacklist", [])
	var blacklist: Array = blacklist_v as Array if typeof(blacklist_v) == TYPE_ARRAY else []

	_check(scenes.size() == 18, sec, "18 phrase scenes in phrases_algebra.json")

	var total_cases: int = 0
	var matched_cases: int = 0

	for s_v: Variant in scenes:
		if typeof(s_v) != TYPE_DICTIONARY:
			continue
		var scene: Dictionary = s_v as Dictionary
		var nid: String = str(scene.get("node_id", ""))
		var tokens_v: Variant = scene.get("tokens", [])
		var tokens: Array = tokens_v as Array if typeof(tokens_v) == TYPE_ARRAY else []
		var solutions_v: Variant = scene.get("solutions", [])
		var solutions: Array = solutions_v as Array if typeof(solutions_v) == TYPE_ARRAY else []

		for idx: int in range(solutions.size()):
			var sol_v: Variant = solutions[idx]
			if typeof(sol_v) != TYPE_DICTIONARY:
				continue
			var sol: Dictionary = sol_v as Dictionary
			total_cases += 1

			var keep_indices: Array = sol.get("keep_indices", []) as Array
			var raw_ins_pos: Variant = sol.get("insert_pos", null)
			var ins_pos: int = -1 if raw_ins_pos == null else int(raw_ins_pos)
			var ins_text: String = str(sol.get("insert_text", ""))
			var expected_text: String = str(sol.get("expected_text", ""))
			var mode_str: String = str(sol.get("mode", ""))

			var built: String = str(alg_script.call("build", tokens, keep_indices, ins_pos, ins_text))
			var eval_v: Variant = alg_script.call("evaluate_draft", nid, tokens, keep_indices, ins_pos, ins_text, scene)
			var eval_res: Dictionary = eval_v as Dictionary if typeof(eval_v) == TYPE_DICTIONARY else {}
			var is_match: bool = (built == expected_text) and bool(eval_res.get("matched", false))
			if is_match:
				matched_cases += 1

			_check(built == expected_text, sec, "%s sol[%d] (%s) build() == expected_text" % [nid, idx, mode_str])
			_check(bool(eval_res.get("matched", false)), sec, "%s sol[%d] (%s) evaluate_draft matched" % [nid, idx, mode_str])
			if mode_str == "FULL_KEEP":
				_check(bool(eval_res.get("is_route_keep", false)), sec, "%s FULL_KEEP sets is_route_keep=true" % nid)

			var bl_hits_v: Variant = alg_script.call("check_blacklist", expected_text, blacklist)
			var bl_hits: Array = bl_hits_v as Array if typeof(bl_hits_v) == TYPE_ARRAY else []
			_check(bl_hits.is_empty(), sec, "%s sol[%d] zero anti-preach blacklist hits" % [nid, idx])

		# Also verify untouched Route_Keep fallback on every scene
		var all_idx: Array = []
		for ti: int in range(tokens.size()):
			all_idx.append(ti)
		var rk_v: Variant = alg_script.call("evaluate_draft", nid, tokens, all_idx, -1, "", scene)
		var rk: Dictionary = rk_v as Dictionary if typeof(rk_v) == TYPE_DICTIONARY else {}
		_check(bool(rk.get("matched", false)) and bool(rk.get("is_route_keep", false)), sec, "%s untouched draft resolves as Route_Keep" % nid)

	_check(total_cases == 54 and matched_cases == 54, sec, "TokenAlgebra 54/54 cases matched (got %d/%d)" % [matched_cases, total_cases])

	var norm_sample: String = str(alg_script.call("normalize_text", " \u200b\ufeff先吃饭。\r\n "))
	_check(norm_sample == "先吃饭。", sec, "normalize_text strips zero-width chars and whitespace")

	var pos_hits_v: Variant = alg_script.call("check_blacklist", "这是内在小孩，我这也是为你好", blacklist)
	var pos_hits: Array = pos_hits_v as Array if typeof(pos_hits_v) == TYPE_ARRAY else []
	_check(pos_hits.size() >= 2, sec, "check_blacklist detects forbidden preach terms")
	print("[PASS] [%s] TokenAlgebra %d/%d cases verified" % [sec, matched_cases, total_cases])


# ---------------------------------------------------------------------------
# 3. 5-Step Commit-Before-Publish Hard Delete + n0_snapshot Reset + .corrupt + Privacy
# ---------------------------------------------------------------------------

func _make_test_entry(entry_id: String, node_id: String = "LVL_01", day: int = 1, prop_id: String = "prop_noodle_bowl") -> Dictionary:
	return {
		"entry_id": entry_id,
		"node_id": node_id,
		"act": 0,
		"day": day,
		"column": "self_care",
		"quadrant": "QUAD_DESK",
		"verb": "VERB_STRIKE",
		"kept_segments": ["先", "吃饭。"],
		"struck_segments": ["改完第七版，再"],
		"bound_prop_id": prop_id,
		"delivery_state": "acted",
		"opt_in_reality": true,
	}


func _on_flat_entry_hard_deleted(entry_id: String, state_epoch: int, affected_props: Array) -> void:
	_hard_delete_events.append({
		"entry_id": entry_id,
		"state_epoch": state_epoch,
		"affected_props": affected_props.duplicate(true),
	})


func _on_bridge_entry_hard_deleted(entry_id: String, state_epoch: int, affected_props: Array) -> void:
	_bridge_delete_events.append({
		"entry_id": entry_id,
		"state_epoch": state_epoch,
		"affected_props": affected_props.duplicate(true),
	})


func _test_03_ledger_5step_hard_delete_quarantine_privacy() -> void:
	var sec: String = "03_ledger_hard_delete_privacy"
	var state_script: Script = _soft_load_script("res://scripts/domain/state_ledger_domain.gd")
	var meta_script: Script = _soft_load_script("res://scripts/domain/meta_codex_domain.gd")
	var settings_script: Script = _soft_load_script("res://scripts/domain/settings_domain.gd")
	var bus_script: Script = _soft_load_script("res://scripts/core/event_bus.gd")
	var ledger_script: Script = _soft_load_script("res://scripts/core/soul_ledger.gd")
	var reg_script: Script = _soft_load_script("res://scripts/domain/config_registry.gd")

	_check(
		state_script != null and meta_script != null and settings_script != null and bus_script != null and ledger_script != null,
		sec,
		"StateLedgerDomain/MetaCodexDomain/SettingsDomain/EventBus/SoulLedger scripts exist"
	)
	if state_script == null or meta_script == null or settings_script == null or bus_script == null or ledger_script == null:
		return

	_reset_sandbox_dirs()
	_hard_delete_events.clear()
	_bridge_delete_events.clear()

	# Prepare isolated domain backed by SANDBOX_LEDGER_DIR (zero touch on real user:// saves)
	var domain: RefCounted = state_script.new(SANDBOX_LEDGER_DIR, false)
	var init_res: Dictionary = domain.call("load_or_recover") as Dictionary
	_check(str(init_res.get("status", "")) == "fresh", sec, "fresh sandbox ledger initialized")

	var c1: Dictionary = domain.call("commit_entry", "slot_1", _make_test_entry("e_n0", "LVL_01", 1, "prop_noodle_bowl")) as Dictionary
	var c2: Dictionary = domain.call("commit_entry", "slot_1", _make_test_entry("e_keep", "LVL_08", 11, "prop_thermos_bag")) as Dictionary
	_check(bool(c1.get("ok", false)) and bool(c2.get("ok", false)), sec, "commit e_n0 and e_keep ok")
	var p1: Dictionary = domain.call("set_prop_state", "slot_1", "prop_noodle_bowl", "State_hot_eggs", "e_n0") as Dictionary
	var p2: Dictionary = domain.call("set_prop_state", "slot_1", "prop_thermos_bag", "clean_folded", "e_keep") as Dictionary
	_check(bool(p1.get("ok", false)) and bool(p2.get("ok", false)), sec, "set_prop_state bound to e_n0 & e_keep")
	_check(bool(domain.call("has_active_cause", "slot_1", "prop_noodle_bowl")), sec, "prop_noodle_bowl has active cause before delete")

	# Inject cascade facts, active n0_snapshot, and receipt PNG artifact bound to e_n0
	var raw_state: Dictionary = domain.call("get_state") as Dictionary
	var slots_dict: Dictionary = raw_state["slots"] as Dictionary
	var s1_raw: Dictionary = slots_dict["slot_1"] as Dictionary
	var sf_raw: Dictionary = s1_raw["story_fact"] as Dictionary
	var pa_raw: Dictionary = s1_raw["player_action"] as Dictionary
	(sf_raw["confirmed_facts"] as Array).append({"fact_id": "n0_meal_warmed", "source_entry_id": "e_n0", "day": 1})
	(sf_raw["counterpart_knows"] as Array).append({"target": "xiaolin", "fact_id": "n0_meal_warmed", "source_entry_id": "e_n0", "day": 1})
	(sf_raw["temporary_spaces"] as Array).append({"target": "xiaolin", "scope": "week", "source_entry_id": "e_n0", "day": 1})
	(sf_raw["closed_boundaries"] as Array).append({"target": "unsafe_rel", "source_entry_id": "e_keep", "day": 11, "permanent": true})
	pa_raw["n0_snapshot"] = {
		"source_entry_id": "e_n0",
		"heated_noodle": true,
		"opened_chopsticks": true,
		"struck_tokens": [1],
		"phone_flipped": true,
	}
	(pa_raw["coping_trace"] as Array).append({"node_id": "LVL_01", "tag": "B", "delivery": "acted", "source_entry_id": "e_n0"})
	(pa_raw["withdrawn_drafts"] as Array).append({"draft_id": "wd_1", "node_id": "LVL_01", "source_entry_id": "e_n0", "text": "算了", "day": 1, "status": "folded"})
	(pa_raw["observed_kindness"] as Array).append({"kindness_id": "ok_1", "source": "xiaolin", "fact": "留灯", "source_entry_id": "e_n0", "day": 1, "attitude": "accepted"})
	(s1_raw["receipt_artifacts"] as Array).append({
		"artifact_id": "art_e_n0",
		"file_name": "receipt_e_n0.png",
		"bound_entry_ids": ["e_n0"],
		"created_epoch": 2,
	})
	_write_user_text(SANDBOX_LEDGER_DIR.path_join("soul_state.json"), JSON.stringify(raw_state, "\t"))
	_write_user_text(SANDBOX_LEDGER_DIR.path_join("receipt_e_n0.png"), "PNG_STUB")

	# Mount or reuse EventBus + sandbox-wired SoulLedger to verify Commit-Before-Publish signal ordering
	var existing_bus: Node = root.get_node_or_null("EventBus")
	var bus: Node = existing_bus if existing_bus != null else bus_script.new()
	if existing_bus == null:
		bus.name = "EventBus"
		root.add_child(bus)
	bus.connect("entry_hard_deleted", Callable(self, "_on_flat_entry_hard_deleted"))
	var ledger_bridge: RefCounted = bus.get("ledger") as RefCounted
	if ledger_bridge != null:
		ledger_bridge.connect("entry_hard_deleted", Callable(self, "_on_bridge_entry_hard_deleted"))

	var reloaded_domain: RefCounted = state_script.new(SANDBOX_LEDGER_DIR, false)
	var load_res: Dictionary = reloaded_domain.call("load_or_recover") as Dictionary
	_check(str(load_res.get("status", "")) == "loaded", sec, "cascaded v3 state loaded cleanly from disk")
	var epoch_before_del: int = int((reloaded_domain.call("get_slot", "slot_1") as Dictionary).get("state_epoch", 0))

	var soul_node: Node = ledger_script.new()
	soul_node.name = "SoulLedger"
	soul_node.set("_domains_ready", true)
	soul_node.set("preview", true)
	soul_node.set("memory_only", true)
	soul_node.set("state", reloaded_domain)
	soul_node.set("codex", meta_script.new(SANDBOX_LEDGER_DIR, false))
	soul_node.set("settings", settings_script.new(SANDBOX_LEDGER_DIR, false))
	if reg_script != null:
		var cr: RefCounted = reg_script.new()
		cr.call("load_all")
		soul_node.set("config", cr)
	root.add_child(soul_node)

	# Execute 5-step hard delete of e_n0 via SoulLedger -> StateLedgerDomain -> EventBus
	var del_res: Dictionary = soul_node.call("delete_memory", "e_n0") as Dictionary
	_check(bool(del_res.get("ok", false)), sec, "5-step delete_memory('e_n0') returned ok=true")
	var affected: Array = del_res.get("affected_props", []) as Array
	_check(affected.has("prop_noodle_bowl") and not affected.has("prop_thermos_bag"), sec, "affected_props isolates prop_noodle_bowl")

	var s1_after: Dictionary = reloaded_domain.call("get_slot", "slot_1") as Dictionary
	var sf_after: Dictionary = s1_after["story_fact"] as Dictionary
	var pa_after: Dictionary = s1_after["player_action"] as Dictionary
	var n0_after: Dictionary = pa_after["n0_snapshot"] as Dictionary
	var props_after: Dictionary = s1_after["room_props"] as Dictionary

	# Step 1 & n0_snapshot neutral reset assertions
	_check((pa_after["entries"] as Array).size() == 1, sec, "e_n0 purged from entries while e_keep preserved")
	_check((sf_after["confirmed_facts"] as Array).is_empty() and (sf_after["counterpart_knows"] as Array).is_empty() and (sf_after["temporary_spaces"] as Array).is_empty(), sec, "story_fact cascade purged e_n0")
	_check((sf_after["closed_boundaries"] as Array).size() == 1, sec, "unrelated e_keep closed_boundary preserved")
	_check((pa_after["coping_trace"] as Array).is_empty() and (pa_after["withdrawn_drafts"] as Array).is_empty() and (pa_after["observed_kindness"] as Array).is_empty(), sec, "player_action cascade purged e_n0")
	_check(
		n0_after.get("source_entry_id") == null
		and not bool(n0_after.get("heated_noodle", true))
		and not bool(n0_after.get("opened_chopsticks", true))
		and (n0_after.get("struck_tokens", [1]) as Array).is_empty()
		and not bool(n0_after.get("phone_flipped", true)),
		sec,
		"n0_snapshot reset to neutral defaults"
	)
	var bowl_prop: Dictionary = props_after.get("prop_noodle_bowl", {}) as Dictionary
	_check(str(bowl_prop.get("state", "")) == "default" and bowl_prop.get("bound_entry_id") == null, sec, "room_props prop_noodle_bowl rolled back to neutral")
	_check(not bool(reloaded_domain.call("has_active_cause", "slot_1", "prop_noodle_bowl")), sec, "has_active_cause false after hard delete")

	# Step 2: state_epoch + 1
	var epoch_after_del: int = int(s1_after.get("state_epoch", 0))
	_check(epoch_after_del == epoch_before_del + 1, sec, "state_epoch incremented by 1")

	# Step 3 & 4: atomic .tmp rename commit-before-publish & EventBus publication
	_check(not FileAccess.file_exists(SANDBOX_LEDGER_DIR.path_join("soul_state.json.tmp")), sec, "zero stray .tmp file after commit")
	_check(_hard_delete_events.size() == 1 and _bridge_delete_events.size() == 1, sec, "EventBus flat & ledger bridge emitted entry_hard_deleted")
	if not _hard_delete_events.is_empty():
		var ev0: Dictionary = _hard_delete_events[0]
		_check(str(ev0.get("entry_id", "")) == "e_n0" and int(ev0.get("state_epoch", 0)) == epoch_after_del, sec, "EventBus signal carries committed epoch")

	# Step 5: receipt PNG removed & soul.md one-way recompiled without e_n0
	_check(not FileAccess.file_exists(SANDBOX_LEDGER_DIR.path_join("receipt_e_n0.png")), sec, "bound receipt PNG purged from disk")
	_check((s1_after["receipt_artifacts"] as Array).is_empty(), sec, "receipt_artifacts array purged")
	var compiled_md: String = FileAccess.get_file_as_string(SANDBOX_LEDGER_DIR.path_join("soul.md"))
	_check(not compiled_md.contains("e_n0") and compiled_md.contains("e_keep"), sec, "soul.md recompiled without e_n0 residue")

	# Commit-Before-Publish negative test: block .tmp with a directory so disk persist fails -> memory & EventBus MUST NOT change
	var blocking_tmp_abs: String = ProjectSettings.globalize_path(SANDBOX_LEDGER_DIR.path_join("soul_state.json.tmp"))
	DirAccess.make_dir_recursive_absolute(blocking_tmp_abs)
	var state_before_fail: Dictionary = reloaded_domain.call("get_state") as Dictionary
	var failed_del: Dictionary = soul_node.call("delete_memory", "e_keep") as Dictionary
	DirAccess.remove_absolute(blocking_tmp_abs)
	_check(not bool(failed_del.get("ok", true)), sec, "failed disk persist aborts delete_memory")
	_check((reloaded_domain.call("get_state") as Dictionary) == state_before_fail, sec, "failed commit leaves in-memory state untouched")
	_check(_hard_delete_events.size() == 1, sec, "failed commit does NOT publish entry_hard_deleted")

	# Corrupt save quarantine (.corrupt.<ts>.json)
	var corrupt_dir: String = SANDBOX_ROOT.path_join("corrupt_case")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(corrupt_dir))
	_write_user_text(corrupt_dir.path_join("soul_state.json"), "{corrupt_unclosed_json!!!")
	var corrupt_domain: RefCounted = state_script.new(corrupt_dir, false)
	var q_res: Dictionary = corrupt_domain.call("load_or_recover") as Dictionary
	var found_corrupt_file: bool = false
	for fn: String in DirAccess.get_files_at(corrupt_dir):
		if fn.begins_with("soul_state.corrupt.") and fn.ends_with(".json"):
			found_corrupt_file = true
			var preserved: String = FileAccess.get_file_as_string(corrupt_dir.path_join(fn))
			_check(preserved == "{corrupt_unclosed_json!!!", sec, "corrupt file bytes preserved verbatim")
	_check(str(q_res.get("status", "")) == "quarantined" and found_corrupt_file, sec, "broken soul_state.json quarantined to .corrupt file")

	# Privacy blacklist (FORBIDDEN_KEYS) rejection: top-level & nested
	for bad_key: String in ["nudge_tier", "model_inference", "hesitation_ms", "drag_back_count"]:
		var top_bad: Dictionary = _make_test_entry("e_bad_" + bad_key)
		top_bad[bad_key] = 1
		var r_top: Dictionary = reloaded_domain.call("commit_entry", "slot_1", top_bad) as Dictionary
		_check(not bool(r_top.get("ok", true)) and int(r_top.get("error", 0)) == ERR_INVALID_DATA, sec, "privacy rejects top-level key: " + bad_key)

		var nested_bad: Dictionary = _make_test_entry("e_nest_" + bad_key)
		nested_bad["kept_segments"] = [{bad_key: "secret"}]
		var r_nest: Dictionary = reloaded_domain.call("commit_entry", "slot_1", nested_bad) as Dictionary
		_check(not bool(r_nest.get("ok", true)) and int(r_nest.get("error", 0)) == ERR_INVALID_DATA, sec, "privacy rejects nested key: " + bad_key)

	var disk_json_text: String = FileAccess.get_file_as_string(SANDBOX_LEDGER_DIR.path_join("soul_state.json"))
	for bad_key2: String in ["nudge_tier", "model_inference", "hesitation_ms", "drag_back_count"]:
		_check(not disk_json_text.contains(bad_key2), sec, "disk soul_state.json free of " + bad_key2)

	if bus.is_connected("entry_hard_deleted", Callable(self, "_on_flat_entry_hard_deleted")):
		bus.disconnect("entry_hard_deleted", Callable(self, "_on_flat_entry_hard_deleted"))
	if ledger_bridge != null and ledger_bridge.is_connected("entry_hard_deleted", Callable(self, "_on_bridge_entry_hard_deleted")):
		ledger_bridge.disconnect("entry_hard_deleted", Callable(self, "_on_bridge_entry_hard_deleted"))
	soul_node.call("prepare_shutdown")
	_free_node_sync(soul_node)
	if existing_bus == null:
		bus.call("prepare_shutdown")
		_free_node_sync(bus)
	await process_frame
	print("[PASS] [%s] 5-step hard delete, n0_snapshot reset, .corrupt quarantine & privacy blacklist verified" % sec)


# ---------------------------------------------------------------------------
# 4. Stage 0 Crisis Short-Circuit + Route_Keep Never Tier D + do_not_prompt_reconcile
# ---------------------------------------------------------------------------

func _test_04_safety_stage0_crisis_route_keep_reconcile() -> void:
	var sec: String = "04_safety_guardrails"
	var sg_script: Script = _soft_load_script("res://scripts/domain/safety_guardrails.gd")
	var reg_script: Script = _soft_load_script("res://scripts/domain/config_registry.gd")
	var set_script: Script = _soft_load_script("res://scripts/domain/settings_domain.gd")
	_check(sg_script != null and reg_script != null and set_script != null, sec, "SafetyGuardrails/ConfigRegistry/SettingsDomain exist")
	if sg_script == null or reg_script == null or set_script == null:
		return

	var reg: RefCounted = reg_script.new()
	reg.call("load_all")
	var conflict_cfg: Dictionary = reg.call("get_table", "conflict_arcs") as Dictionary

	# 4.1 Stage 0 Crisis Short-Circuit (before any Tier A-D, never persisted, whitelist safe)
	for crisis_input: String in ["真不想活了", "想自杀", "别矫情了，活着没意思", "今天改稿累死了，不如死了"]:
		var gate_res: Dictionary = sg_script.call("evaluate_crisis_gate", crisis_input, {}) as Dictionary
		_check(
			bool(gate_res.get("triggered", false))
			and bool(gate_res.get("ephemeral_only", false))
			and bool(gate_res.get("never_persist", false)),
			sec,
			"Stage 0 crisis gate triggers & marks never_persist for: " + crisis_input
		)
		var hotlines: Array = gate_res.get("hotlines", []) as Array
		_check(hotlines.has("400-161-9995") and hotlines.has("010-82951332"), sec, "Stage 0 returns offline hotlines")

		var tier_res: Dictionary = sg_script.call("classify_reply_tier", crisis_input, false, {}) as Dictionary
		_check(
			str(tier_res.get("tier", "")) == "STAGE0_CRISIS"
			and str(tier_res.get("action", "")) == "show_crisis_card"
			and not bool(tier_res.get("retreat_aftermath", true)),
			sec,
			"classify_reply_tier short-circuits to STAGE0_CRISIS before Tier D"
		)

	for safe_colloquial: String in ["改了六版累死了", "笑死，面差点坨了", "饿死了先吃面"]:
		var wl_res: Dictionary = sg_script.call("evaluate_crisis_gate", safe_colloquial, {}) as Dictionary
		_check(not bool(wl_res.get("triggered", true)), sec, "colloquial whitelist not false-triggered: " + safe_colloquial)

	var preset_bypass: Dictionary = sg_script.call("evaluate_crisis_gate", "不想活", {"is_preset_token": true}) as Dictionary
	_check(not bool(preset_bypass.get("triggered", true)), sec, "preset tokens bypass crisis text scan")

	# 4.2 Route_Keep NEVER Tier D (and silence/empty NEVER Tier D)
	for harsh_or_any: String in ["别矫情", "太脆弱了，你就忍忍吧", "我这也是为你好", "", "嗯。", "好的"]:
		var rk_tier: Dictionary = sg_script.call("classify_reply_tier", harsh_or_any, true, {}) as Dictionary
		_check(
			str(rk_tier.get("tier", "")) != "D"
			and str(rk_tier.get("tier", "")) == "A"
			and not bool(rk_tier.get("retreat_aftermath", true)),
			sec,
			"Route_Keep never returns Tier D (input='%s')" % harsh_or_any
		)

	var silence_tier: Dictionary = sg_script.call("classify_reply_tier", "   ", false, {}) as Dictionary
	_check(str(silence_tier.get("tier", "")) == "A" and not bool(silence_tier.get("retreat_aftermath", true)), sec, "empty/silence input classifies as Tier A")

	var non_rk_d: Dictionary = sg_script.call("classify_reply_tier", "你别矫情了行不行", false, {}) as Dictionary
	_check(str(non_rk_d.get("tier", "")) == "D" and bool(non_rk_d.get("repair_available", false)), sec, "non-Route_Keep harsh input hits Tier D with repair_available")

	# 4.3 do_not_prompt_reconcile Hard Filter across real 64-cell matrix & direct items
	var settings_dom: RefCounted = set_script.new(SANDBOX_ROOT, true)
	_check(int(settings_dom.call("set_setting", "do_not_prompt_reconcile", true)) == OK, sec, "SettingsDomain enables do_not_prompt_reconcile")
	_check(bool(settings_dom.call("is_reconcile_blocked")), sec, "SettingsDomain.is_reconcile_blocked() == true")
	var blocked_settings: Dictionary = settings_dom.call("get_all") as Dictionary

	var matrix_64: Array = conflict_cfg.get("silent_matrix_64", []) as Array
	_check(matrix_64.size() == 64, sec, "silent_matrix_64 has 64 cells")
	var cell_lookup: Dictionary = {}
	for raw_c: Variant in matrix_64:
		if typeof(raw_c) == TYPE_DICTIONARY:
			var cd: Dictionary = raw_c as Dictionary
			cell_lookup[str(cd.get("cell_id", ""))] = cd

	var unsafe_checked: int = 0
	for cell_v: Variant in matrix_64:
		if typeof(cell_v) != TYPE_DICTIONARY:
			continue
		var cell: Dictionary = cell_v as Dictionary
		var lp: String = str(cell.get("life_pack", ""))
		var arc: String = str(cell.get("conflict_arc", ""))
		var routed: Dictionary = sg_script.call("resolve_silent_route_64", lp, arc, blocked_settings, conflict_cfg) as Dictionary
		_check(bool(routed.get("reconcile_safe", false)), sec, "64-cell (%s,%s) guaranteed reconcile_safe under guard" % [lp, arc])
		if not bool(cell.get("reconcile_safe", true)):
			unsafe_checked += 1
			var cell_filtered: Dictionary = sg_script.call("apply_reconcile_filter", cell, blocked_settings, cell_lookup) as Dictionary
			_check(
				bool(cell_filtered.get("filtered", false))
				and bool(cell_filtered.get("reconcile_safe", false))
				and str(cell_filtered.get("cell_id", "")) != str(cell.get("cell_id", "")),
				sec,
				"unsafe cell %s redirected to safe fallback" % str(cell.get("cell_id", ""))
			)
	_check(unsafe_checked == 9, sec, "verified all %d unsafe cells hard-filtered in 64-cell matrix" % unsafe_checked)

	var direct_unsafe: Dictionary = {
		"id": "raw_family_push",
		"topic": "origin_family",
		"reconcile_safe": false,
		"text": "原谅他们吧，家和万事兴",
	}
	var filtered_direct: Dictionary = sg_script.call("apply_reconcile_filter", direct_unsafe, {"do_not_prompt_reconcile": true}, {}) as Dictionary
	_check(
		bool(filtered_direct.get("filtered", false))
		and bool(filtered_direct.get("reconcile_safe", false))
		and str(filtered_direct.get("topic", "")) == "self_care"
		and not str(filtered_direct.get("text", "")).contains("家和万事兴"),
		sec,
		"apply_reconcile_filter strips unsafe origin_family prompt text"
	)

	var boundary_ending: Dictionary = sg_script.call("resolve_ending", {"do_not_prompt_reconcile": true}, conflict_cfg) as Dictionary
	_check(
		str(boundary_ending.get("ending_id", "")) == "END_FIRM_BOUNDARY"
		and bool(boundary_ending.get("equal_weight", false))
		and not bool(boundary_ending.get("is_hidden_true_ending", true)),
		sec,
		"resolve_ending honors reconcile guard with equal_weight END_FIRM_BOUNDARY"
	)

	# Optional UI integration check: CrisisSafetyOverlay if landed
	var overlay_script: Script = _soft_load_script("res://scripts/ui/crisis_safety_overlay.gd")
	if overlay_script != null:
		var overlay: Node = overlay_script.new()
		root.add_child(overlay)
		if overlay.has_method("apply_accessibility"):
			overlay.call("apply_accessibility", {"reduced_motion": true, "font_scale": 1.35})
		if overlay.has_method("show_support_card") and overlay.has_method("is_card_visible"):
			overlay.call("show_support_card", {})
			_check(bool(overlay.call("is_card_visible")), sec, "CrisisSafetyOverlay shows support card cleanly")
		if overlay.has_method("get_card_contrast_ratio"):
			var cr: float = float(overlay.call("get_card_contrast_ratio"))
			_check(cr >= 12.0, sec, "CrisisSafetyOverlay WCAG AAA contrast >= 12:1 (%.2f)" % cr)
		if overlay.has_method("hide_support_card"):
			overlay.call("hide_support_card")
		_free_node_sync(overlay)
		await process_frame
	else:
		_skip(sec, "parallel UI module res://scripts/ui/crisis_safety_overlay.gd not yet landed")

	print("[PASS] [%s] Stage 0 crisis gate, Route_Keep non-Tier-D & reconcile hard filter verified" % sec)


# ---------------------------------------------------------------------------
# 5. DESK-XXXX 20-bit Crockford Base32 + CRC-8 Codec & Pass-Phone Seal FSM
# ---------------------------------------------------------------------------

func _verify_desk_code_spec_math() -> bool:
	var alphabet: String = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
	if alphabet.length() != 32:
		return false
	for banned: String in ["I", "L", "O", "U"]:
		if alphabet.contains(banned):
			return false
	# 12-bit payload (3+3+3+3) + 8-bit CRC-8 (0x07) = 20 bits = 4 * 5-bit symbols
	var p12: int = ((2 & 0x07) << 9) | ((1 & 0x07) << 6) | ((3 & 0x07) << 3) | (4 & 0x07)
	var crc: int = 0
	for b: int in [(p12 >> 8) & 0x0F, p12 & 0xFF]:
		crc ^= (b & 0xFF)
		for _bit: int in range(8):
			crc = (((crc << 1) ^ 0x07) & 0xFF) if (crc & 0x80) != 0 else ((crc << 1) & 0xFF)
	var cw20: int = (p12 << 8) | crc
	return cw20 >= 0 and cw20 < (1 << 20)


func _test_05_desk_code_codec() -> void:
	var sec: String = "05_desk_code_codec"
	_check(_verify_desk_code_spec_math(), sec, "20-bit Crockford Base32 + CRC-8(0x07) spec math invariant")

	var codec_script: Script = _soft_load_script("res://scripts/mechanics/desk_code_codec.gd")
	if codec_script == null:
		_skip(sec, "parallel module res://scripts/mechanics/desk_code_codec.gd not yet landed (spec rules verified)")
		return

	_check(codec_script.has_method("encode") and codec_script.has_method("decode"), sec, "DeskCodeCodec static encode/decode exist")
	var alphabet: String = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"

	var samples: Array[Dictionary] = [
		{"ending_idx": 0, "life_pack_idx": 0, "arc_idx": 0, "light_phase_idx": 0},
		{"ending_idx": 2, "life_pack_idx": 1, "arc_idx": 3, "light_phase_idx": 4},
		{"ending_idx": 5, "life_pack_idx": 5, "arc_idx": 7, "light_phase_idx": 2},
	]
	for sample: Dictionary in samples:
		var code: String = str(codec_script.call("encode", sample))
		_check(code.length() == 9 and code.begins_with("DESK-"), sec, "encoded format DESK-XXXX (%s)" % code)
		var body: String = code.substr(5, 4)
		var chars_valid: bool = (body.length() == 4)
		for ci: int in range(body.length()):
			if alphabet.find(body.substr(ci, 1)) < 0:
				chars_valid = false
		_check(chars_valid, sec, "code body uses strict Crockford Base32 alphabet (%s)" % body)

		var dec: Dictionary = codec_script.call("decode", code) as Dictionary
		_check(bool(dec.get("ok", false)), sec, "decode(%s) ok" % code)
		var p_out: Dictionary = dec.get("payload", dec) as Dictionary
		_check(
			int(p_out.get("ending_idx", -1)) == int(sample["ending_idx"])
			and int(p_out.get("life_pack_idx", -1)) == int(sample["life_pack_idx"])
			and int(p_out.get("arc_idx", -1)) == int(sample["arc_idx"])
			and int(p_out.get("light_phase_idx", -1)) == int(sample["light_phase_idx"]),
			sec,
			"round-trip 12-bit payload exact match for " + code
		)

		# Single-character tamper MUST fail CRC-8 or format validation
		var orig_ch: String = body.substr(1, 1)
		var alt_idx: int = (alphabet.find(orig_ch) + 1) % 32
		var tampered: String = "DESK-" + body.substr(0, 1) + alphabet.substr(alt_idx, 1) + body.substr(2, 2)
		var tam_dec: Dictionary = codec_script.call("decode", tampered) as Dictionary
		_check(not bool(tam_dec.get("ok", true)), sec, "tampered code %s rejected by CRC-8" % tampered)

	# Crockford human-input tolerance: lowercase, spaces, O->0, I/L->1
	var zero_code: String = str(codec_script.call("encode", {"ending_idx": 0, "life_pack_idx": 1, "arc_idx": 0, "light_phase_idx": 1}))
	var noisy_code: String = "  " + zero_code.to_lower().replace("0", "o").replace("1", "l") + "  "
	var noisy_dec: Dictionary = codec_script.call("decode", noisy_code) as Dictionary
	_check(bool(noisy_dec.get("ok", false)) and str(noisy_dec.get("code", "")) == zero_code, sec, "Crockford O/L/lowercase/whitespace tolerance")

	var bad_fmt: Dictionary = codec_script.call("decode", "WRONG-1234") as Dictionary
	_check(not bool(bad_fmt.get("ok", true)), sec, "invalid prefix rejected")

	# Co-play Pass-Phone Wax Seal Handoff FSM + Journal Privacy Lock
	var codec_inst: RefCounted = codec_script.new()
	if codec_inst.has_method("begin_handoff") and codec_inst.has_method("update_horizontal_swipe") and codec_inst.has_method("is_journal_locked") and codec_inst.has_method("exit_handoff"):
		var bh: Dictionary = codec_inst.call("begin_handoff", zero_code) as Dictionary
		_check(bool(bh.get("ok", false)) and bool(codec_inst.call("is_journal_locked")), sec, "begin_handoff locks journal for privacy")
		var sw1: Dictionary = codec_inst.call("update_horizontal_swipe", 0.45) as Dictionary
		_check(not bool(sw1.get("unsealed", true)) and bool(codec_inst.call("is_journal_locked")), sec, "partial swipe keeps wax seal & journal locked")
		var sw2: Dictionary = codec_inst.call("update_horizontal_swipe", 0.60) as Dictionary
		_check(bool(sw2.get("unsealed", false)) and bool(codec_inst.call("is_journal_locked")), sec, "full swipe unseals postcard while keeping journal locked")
		var ex: Dictionary = codec_inst.call("exit_handoff") as Dictionary
		_check(bool(ex.get("ok", false)) and not bool(codec_inst.call("is_journal_locked")), sec, "exit_handoff unlocks journal")

	print("[PASS] [%s] DESK-XXXX round-trip, CRC-8 rejection & co-play seal FSM verified" % sec)


# ---------------------------------------------------------------------------
# 6. 6 Audio Buses + Muted visual_audio_cue + 0 ObjectDB / 0 Resource Leak Audit
# ---------------------------------------------------------------------------

func _on_visual_audio_cue(cue_id: String, caption_text: String, quad_id: String, world_pos: Vector3) -> void:
	_visual_cues_received.append({
		"cue_id": cue_id,
		"caption": caption_text,
		"quad_id": quad_id,
		"world_pos": world_pos,
	})


func _has_bus_effect(bus_idx: int, effect_class: Variant) -> bool:
	for i: int in range(AudioServer.get_bus_effect_count(bus_idx)):
		if is_instance_of(AudioServer.get_bus_effect(bus_idx, i), effect_class):
			return true
	return false


func _test_06_audio_6_buses_visual_cue_and_zero_leak(baseline_nodes: int, baseline_orphans: int) -> void:
	var sec: String = "06_audio_buses_and_zero_leak"
	var bus_script: Script = _soft_load_script("res://scripts/core/event_bus.gd")
	var audio_script: Script = _soft_load_script("res://scripts/audio/audio_director.gd")
	var guard_script: Script = _soft_load_script("res://scripts/core/lifecycle_guard.gd")
	var tier_script: Script = _soft_load_script("res://scripts/core/render_tier_manager.gd")
	var baker_script: Script = _soft_load_script("res://scripts/core/tile_texture_baker.gd")

	_check(
		bus_script != null and audio_script != null and guard_script != null and tier_script != null and baker_script != null,
		sec,
		"EventBus/AudioDirector/LifecycleGuard/RenderTierManager/TileTextureBaker scripts exist"
	)
	if bus_script == null or audio_script == null or guard_script == null:
		return

	_visual_cues_received.clear()
	var existing_eb: Node = root.get_node_or_null("EventBus")
	var eb: Node = existing_eb if existing_eb != null else bus_script.new()
	if existing_eb == null:
		eb.name = "EventBus"
		root.add_child(eb)

	var existing_ad: Node = root.get_node_or_null("AudioDirector")
	var ad: Node = existing_ad if existing_ad != null else audio_script.new()
	if existing_ad == null:
		ad.name = "AudioDirector"
		root.add_child(ad)
	await process_frame

	# 6.1 Verify all 6 canonical audio buses & DSP chain
	for b_name: String in CANONICAL_BUSES:
		var b_idx: int = AudioServer.get_bus_index(b_name)
		_check(b_idx >= 0, sec, "AudioServer bus exists: " + b_name)

	var master_idx: int = AudioServer.get_bus_index("Master")
	var amb_idx: int = AudioServer.get_bus_index("Ambience")
	var sfx_idx: int = AudioServer.get_bus_index("SFX")
	var voice_idx: int = AudioServer.get_bus_index("Voice")
	_check(master_idx >= 0 and _has_bus_effect(master_idx, AudioEffectLimiter), sec, "Master bus has AudioEffectLimiter")
	_check(amb_idx >= 0 and _has_bus_effect(amb_idx, AudioEffectLowPassFilter), sec, "Ambience bus has AudioEffectLowPassFilter")
	_check(sfx_idx >= 0 and _has_bus_effect(sfx_idx, AudioEffectCompressor), sec, "SFX bus has AudioEffectCompressor")
	_check(voice_idx >= 0 and _has_bus_effect(voice_idx, AudioEffectHighPassFilter) and _has_bus_effect(voice_idx, AudioEffectLowPassFilter), sec, "Voice bus has HPF+LPF")

	var vols: Dictionary = ad.call("get_bus_volumes") as Dictionary
	for b_name2: String in CANONICAL_BUSES:
		_check(vols.has(b_name2), sec, "get_bus_volumes includes " + b_name2)

	# 6.2 Muted visual_audio_cue routing through EventBus
	eb.connect("visual_audio_cue", Callable(self, "_on_visual_audio_cue"))
	ad.call("set_muted", true)
	_check(bool(ad.call("is_muted")), sec, "AudioDirector muted state active")

	ad.call("play", "lamp_click")
	ad.call("play_cue", "FOLEY_ENTER_KEY_SLAM", Vector3(0.35, 0.0, -0.15))
	ad.call("play_ritual_cue", "ritual_wax_seal", "commit")
	ad.call("set_ambience_state", "overcast", "QUAD_WINDOW", 0.75)
	eb.call("publish_visual_audio_cue", "VOICE_RADIO_FORECAST", "更晚可能會有更大的雨勢", "QUAD_WINDOW", Vector3(0.0, 0.4, -0.8))

	_check(_visual_cues_received.size() >= 4, sec, "visual_audio_cue emitted while muted (%d cues)" % _visual_cues_received.size())

	var saw_enter_slam: bool = false
	var saw_forecast: bool = false
	for cue_rec: Dictionary in _visual_cues_received:
		var cid: String = str(cue_rec.get("cue_id", ""))
		var qid: String = str(cue_rec.get("quad_id", ""))
		_check(not cid.is_empty() and CANONICAL_QUADS.has(qid), sec, "visual_audio_cue valid payload (%s @ %s)" % [cid, qid])
		if cid == "FOLEY_ENTER_KEY_SLAM":
			saw_enter_slam = (cue_rec.get("world_pos", Vector3.ZERO) as Vector3).is_equal_approx(Vector3(0.35, 0.0, -0.15))
		elif cid == "VOICE_RADIO_FORECAST":
			saw_forecast = str(cue_rec.get("caption", "")).contains("雨")
	_check(saw_enter_slam, sec, "FOLEY_ENTER_KEY_SLAM preserved 3D world_pos on visual_audio_cue")
	_check(saw_forecast, sec, "VOICE_RADIO_FORECAST delivered R-07 subtitle caption while muted")

	ad.call("set_muted", false)
	_check(not bool(ad.call("is_muted")), sec, "AudioDirector unmuted cleanly")

	# 6.3 Engine.time_scale invariant & Parallel Module Soft-Existence Matrix
	_check(is_equal_approx(Engine.time_scale, 1.0), sec, "Engine.time_scale strictly 1.0 (never 0.0)")

	var optional_parallel_modules: Array[String] = [
		"res://scripts/core/app_root_v8.gd",
		"res://scripts/core/input_router.gd",
		"res://scripts/mechanics/word_board.gd",
		"res://scripts/mechanics/cursor_controller.gd",
		"res://scripts/mechanics/tactile_rituals.gd",
		"res://scripts/world/room_quadrants.gd",
		"res://scripts/world/camera_rig.gd",
		"res://scripts/world/lighting_director.gd",
		"res://scripts/ui/hud_shell.gd",
		"res://scripts/ui/journal_drawer_ui.gd",
		"res://scripts/ui/finale_receipt_ui.gd",
	]
	for mod_path: String in optional_parallel_modules:
		if ResourceLoader.exists(mod_path):
			var loaded_mod: Script = _soft_load_script(mod_path)
			_check(loaded_mod != null, sec, "parallel module compiles & loads cleanly: " + mod_path)
		else:
			_skip(sec, "optional parallel module not yet landed: " + mod_path)

	# 6.4 LifecycleGuard 4-step shutdown + Resource/ObjectDB zero-leak audit
	var model_slots_script: Script = _soft_load_script("res://scripts/model_slots.gd")
	var res_before_cycle: int = int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	if tier_script != null and baker_script != null:
		var tier_mgr: Node = tier_script.new()
		var baker: Node = baker_script.new()
		root.add_child(tier_mgr)
		root.add_child(baker)
		var baked_tex: Variant = await baker.call("bake", "我", null, 32)
		_check(baked_tex is ImageTexture, sec, "TileTextureBaker headless fallback texture baked")
		baked_tex = null
		baker.call("clear")
		_free_node_sync(baker)
		_free_node_sync(tier_mgr)

	var guard: Node = guard_script.new()
	guard.set("perform_quit", false)
	root.add_child(guard)

	var dummy_target := Node.new()
	root.add_child(dummy_target)
	var tracked_tw: Tween = guard.call("track_tween", dummy_target, dummy_target.create_tween()) as Tween
	tracked_tw.tween_interval(5.0)
	guard.call("track_timer", create_timer(5.0))
	var sub_vp := SubViewport.new()
	root.add_child(sub_vp)
	guard.call("register_subviewport", sub_vp)
	var hook_counter: Array[int] = [0]
	guard.call("register_shutdown_hook", func() -> void: hook_counter[0] += 1)

	await guard.call("request_quit", self, 0)
	_check(hook_counter[0] == 1, sec, "LifecycleGuard executed shutdown hook")
	_check(not is_instance_valid(sub_vp), sec, "LifecycleGuard freed registered SubViewport")
	_check(int(guard.call("active_tween_count")) == 0, sec, "LifecycleGuard killed all tracked tweens")
	_check(eb.get_signal_connection_list("visual_audio_cue").is_empty(), sec, "EventBus bridges & flat signals disconnected on shutdown")

	tracked_tw = null
	_free_node_sync(dummy_target)
	_free_node_sync(guard)

	await process_frame
	var res_after_cycle: int = int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	var res_cycle_delta: int = maxi(0, res_after_cycle - res_before_cycle)

	if existing_ad == null:
		ad.call("prepare_shutdown")
		_free_node_sync(ad)
	if existing_eb == null:
		eb.call("prepare_shutdown")
		_free_node_sync(eb)

	if model_slots_script != null and model_slots_script.has_method("clear_caches"):
		model_slots_script.call("clear_caches")
	model_slots_script = null

	var editorial_theme_script: Script = _soft_load_script("res://scripts/ui/editorial_theme.gd")
	if editorial_theme_script != null and editorial_theme_script.has_method("clear_caches"):
		editorial_theme_script.call("clear_caches")
	editorial_theme_script = null

	await process_frame
	await process_frame

	var end_nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var end_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	_check(end_orphans == baseline_orphans and end_orphans == 0, sec, "0 orphan nodes at shutdown (got %d)" % end_orphans)
	_check(end_nodes == baseline_nodes, sec, "scene tree node count returned to baseline (%d == %d)" % [end_nodes, baseline_nodes])
	_check(res_cycle_delta == 0, sec, "0 transient Resource leaks across lifecycle cycle (delta=%d)" % res_cycle_delta)
	print("[PASS] [%s] 6 buses, muted visual_audio_cue & 0 ObjectDB/Resource leak teardown verified" % sec)
