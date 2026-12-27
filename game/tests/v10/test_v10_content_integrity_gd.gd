# res://tests/v10/test_v10_content_integrity_gd.gd
# Godot 4.8 headless SceneTree content integrity suite for 《给明天留一份》 v10.0.
# Validates:
#   1. All 13 folders under res://data/v10/ (routes, explore, phone, radio, callbacks,
#      vignettes, interactions, dialogues, epilogue, linger, album, encounters, diary)
#      exist, are non-empty, and parse cleanly as JSON Dictionaries.
#   2. V10ContentRegistry API contract, defensive duplication, alias normalization,
#      census alignment with disk files, and clean clear()/reload().
#   3. Zero legacy word-card & anti-cringe tokens across every string in every JSON file.
#   4. Subtitle length <= 22 chars and choice label length <= 8 chars across all 13 folders.
#   5. Irreversible family_boundary_locked filtering in V10ContentRegistry, ImplicitProfile,
#      WechatPhonePanel, and boundary metadata consistency across JSON data.
#   6. Zero ObjectDB / orphan node / resource leaks after synchronous teardown.
#
# Run:
#   godot --headless --audio-driver Dummy --path /home/dianrobot/pkson/game --check-only --script res://tests/v10/test_v10_content_integrity_gd.gd
#   godot --headless --audio-driver Dummy --path /home/dianrobot/pkson/game --script res://tests/v10/test_v10_content_integrity_gd.gd
extends SceneTree

const DATA_ROOT: String = "res://data/v10"
const PATH_REGISTRY: String = "res://scripts/v10/v10_content_registry.gd"
const PATH_IMPLICIT_PROFILE: String = "res://scripts/domain/implicit_profile.gd"
const PATH_WECHAT_PANEL: String = "res://scripts/v10/wechat_phone_panel.gd"

const ALL_V10_FOLDERS: Array[String] = [
	"routes",
	"explore",
	"phone",
	"radio",
	"callbacks",
	"vignettes",
	"interactions",
	"dialogues",
	"epilogue",
	"linger",
	"album",
	"encounters",
	"diary",
]

const REGISTRY_MANAGED_FOLDERS: Array[String] = [
	"routes",
	"explore",
	"phone",
	"radio",
	"callbacks",
	"vignettes",
]

const SUBTITLE_MAX_CHARS: int = 22
const CHOICE_MAX_CHARS: int = 8

const BANNED_WORD_CARD_AND_CRINGE_TOKENS: Array[String] = [
	"字不听话",
	"WordBoard",
	"word_card",
	"wordcard",
	"word_tile",
	"word_deck",
	"wordshop",
	"词块",
	"词卡",
	"词砖",
	"拼字格",
	"划词",
	"三笔短笺",
	"六关",
	"你值得被温柔以待",
	"一切都会好起来的",
	"明天会更好",
	"加油你最棒",
	"学会爱自己才能",
	"疗愈",
	"治愈之旅",
	"内在小孩",
	"课题分离",
	"原生家庭创伤",
	"回避型依恋",
	"讨好型人格",
	"情绪价值",
	"正能量",
	"恭喜解锁",
	"好感度",
	"温暖值+",
]

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []
var _case_results: Array[Dictionary] = []

var _parsed_by_folder: Dictionary = {}
var _folder_file_counts: Dictionary = {}
var _total_files_parsed: int = 0
var _total_strings_scanned: int = 0
var _total_subtitles_checked: int = 0
var _total_choices_checked: int = 0

var _baseline_nodes: int = 0
var _baseline_orphans: int = 0
var _baseline_root_children: int = 0


func _initialize() -> void:
	await _run_all()
	# Release cached parsed dictionaries before exit to avoid residual references.
	_parsed_by_folder.clear()
	_folder_file_counts.clear()

	var verdict: String = "PASS" if (_failed == 0 and _passed > 0) else "FAIL"
	var summary: Dictionary = {
		"suite": "test_v10_content_integrity_gd",
		"verdict": verdict,
		"assertions_passed": _passed,
		"assertions_failed": _failed,
		"folders_checked": ALL_V10_FOLDERS.size(),
		"total_json_files": _total_files_parsed,
		"total_strings_scanned": _total_strings_scanned,
		"total_subtitles_checked": _total_subtitles_checked,
		"total_choices_checked": _total_choices_checked,
		"cases": _case_results,
		"failures": _failures,
	}
	print(JSON.stringify(summary, "  "))
	print("Results: %d passed, %d failed" % [_passed, _failed])
	quit(1 if (_failed > 0 or _passed == 0) else 0)


func _run_all() -> void:
	await process_frame
	_baseline_nodes = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	_baseline_orphans = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_baseline_root_children = root.get_child_count()

	var test_names: Array[String] = [
		"test_all_13_folders_present_and_parseable",
		"test_v10_content_registry_contract",
		"test_zero_word_card_and_cringe_tokens_all_folders",
		"test_subtitle_and_choice_length_limits_all_folders",
		"test_irreversible_family_boundary_locked_filtering",
		"test_zero_objectdb_and_resource_leaks",
	]

	for test_name: String in test_names:
		var before_pass: int = _passed
		var before_fail: int = _failed
		var finished: Variant = await call(test_name)
		if finished != true:
			_record_fail("%s: did not return true (runtime error or abort)" % test_name)
		var case_passed: int = _passed - before_pass
		var case_failed: int = _failed - before_fail
		_case_results.append({
			"name": test_name,
			"passed": case_passed,
			"failed": case_failed,
			"status": "PASS" if (case_failed == 0 and case_passed > 0) else "FAIL",
		})


func test_all_13_folders_present_and_parseable() -> bool:
	_parsed_by_folder.clear()
	_folder_file_counts.clear()
	_total_files_parsed = 0

	for folder: String in ALL_V10_FOLDERS:
		var dir_path: String = DATA_ROOT.path_join(folder)
		var abs_dir: String = ProjectSettings.globalize_path(dir_path)
		var exists: bool = DirAccess.dir_exists_absolute(abs_dir)
		_assert_true(exists, "folder exists: %s" % dir_path)
		if not exists:
			continue

		var json_paths: PackedStringArray = _list_json_files(dir_path)
		_assert_true(
			json_paths.size() >= 1,
			"folder %s has >= 1 json file (got %d)" % [folder, json_paths.size()]
		)
		_folder_file_counts[folder] = json_paths.size()

		var folder_docs: Dictionary = {}
		var folder_parse_ok: int = 0
		for path: String in json_paths:
			var parsed: Dictionary = _parse_json_dict(path)
			if not parsed.is_empty():
				folder_docs[path] = parsed
				folder_parse_ok += 1
				_total_files_parsed += 1
				var schema_str: String = str(
					parsed.get("schema", parsed.get("schema_version", ""))
				).strip_edges()
				if schema_str.is_empty():
					_record_fail("missing or empty top-level 'schema'/'schema_version' in %s" % path)

		_assert_eq(
			folder_parse_ok,
			json_paths.size(),
			"folder %s: all %d json files parsed cleanly" % [folder, json_paths.size()]
		)
		_parsed_by_folder[folder] = folder_docs

	_assert_true(
		_total_files_parsed >= 80,
		"total parsed v10 JSON files across 13 folders >= 80 (got %d)" % _total_files_parsed
	)
	return true


func test_v10_content_registry_contract() -> bool:
	var reg_res: Resource = load(PATH_REGISTRY)
	_assert_true(reg_res != null and reg_res is Script, "V10ContentRegistry script loads")
	if reg_res == null or not (reg_res is Script):
		return true

	var reg_script: Script = reg_res as Script
	var reg: V10ContentRegistry = reg_script.new() as V10ContentRegistry
	_assert_true(reg != null, "V10ContentRegistry instantiates cleanly")
	if reg == null:
		return true

	_assert_eq(reg.is_loaded(), false, "registry starts unloaded")
	var summary: Dictionary = reg.load_all()
	_assert_eq(reg.is_loaded(), true, "registry is_loaded() == true after load_all()")

	var parse_errors: PackedStringArray = reg.get_parse_errors()
	_assert_eq(
		parse_errors.size(),
		0,
		"V10ContentRegistry zero parse errors (got %s)" % str(parse_errors)
	)

	var file_counts_var: Variant = summary.get("file_counts", {})
	_assert_true(file_counts_var is Dictionary, "summary.file_counts is Dictionary")
	var reg_file_counts: Dictionary = file_counts_var as Dictionary
	for managed_folder: String in REGISTRY_MANAGED_FOLDERS:
		var expected_count: int = int(_folder_file_counts.get(managed_folder, -1))
		var actual_count: int = int(reg_file_counts.get(managed_folder, -2))
		_assert_eq(
			actual_count,
			expected_count,
			"registry file_counts[%s] matches disk (%d)" % [managed_folder, expected_count]
		)

	# Routes
	var route_ids: PackedStringArray = reg.get_all_expanded_route_ids()
	_assert_true(route_ids.size() >= 6, "registry loaded >= 6 expanded routes (got %d)" % route_ids.size())
	_assert_true(
		int(summary.get("route_beats_total", 0)) > 0,
		"registry route_beats_total > 0"
	)
	var route_chen_short: Dictionary = reg.get_expanded_route("chen")
	var route_chen_full: Dictionary = reg.get_expanded_route("route_chen_expanded")
	_assert_true(not route_chen_short.is_empty(), "get_expanded_route('chen') returns data")
	_assert_true(not route_chen_full.is_empty(), "get_expanded_route('route_chen_expanded') resolves alias")
	# Defensive duplication check
	route_chen_short["_qa_mutated"] = true
	var route_chen_fresh: Dictionary = reg.get_expanded_route("chen")
	_assert_eq(
		route_chen_fresh.has("_qa_mutated"),
		false,
		"get_expanded_route returns defensive deep copy"
	)

	# Explore scenes & extras
	var scene_ids: PackedStringArray = reg.get_all_free_roam_scene_ids()
	_assert_eq(scene_ids.size(), 10, "registry loaded all 10 free-roam scenes")
	var s00: Dictionary = reg.get_free_roam_scene("scene_00")
	_assert_true(not s00.is_empty(), "get_free_roam_scene('scene_00') resolves short alias")
	s00["_qa_mutated"] = true
	var s00_fresh: Dictionary = reg.get_free_roam_scene("scene_00")
	_assert_eq(s00_fresh.has("_qa_mutated"), false, "get_free_roam_scene returns defensive deep copy")
	_assert_true(
		int(summary.get("explore_extras_count", 0)) >= 3,
		"registry loaded >= 3 explore extra banks"
	)
	var micro_bank: Dictionary = reg.get_explore_extra("ambient_micro_events_bank")
	_assert_true(not micro_bank.is_empty(), "get_explore_extra('ambient_micro_events_bank') returns data")

	# Phone threads & moments
	var all_threads: Array[Dictionary] = reg.get_wechat_threads(false)
	var all_moments: Array[Dictionary] = reg.get_wechat_moments(false)
	_assert_true(all_threads.size() > 0, "registry loaded WeChat threads (got %d)" % all_threads.size())
	_assert_true(all_moments.size() > 0, "registry loaded WeChat moments (got %d)" % all_moments.size())

	# Radio channels sorted by ascending frequency_mhz
	var channels: Array[Dictionary] = reg.get_radio_channels()
	_assert_true(channels.size() >= 4, "registry loaded >= 4 radio channels (got %d)" % channels.size())
	var prev_freq: float = -1.0
	var freq_sorted: bool = true
	for ch: Dictionary in channels:
		var freq: float = float(ch.get("frequency_mhz", 0.0))
		if freq < prev_freq:
			freq_sorted = false
			break
		prev_freq = freq
	_assert_true(freq_sorted, "radio channels sorted ascending by frequency_mhz")
	if not channels.is_empty():
		var first_ch_id: String = str(channels[0].get("channel_id", ""))
		var fetched_ch: Dictionary = reg.get_radio_channel(first_ch_id)
		_assert_eq(
			str(fetched_ch.get("channel_id", "")),
			first_ch_id,
			"get_radio_channel('%s') returns matching channel" % first_ch_id
		)

	# Callbacks
	var all_callbacks: Array[Dictionary] = reg.get_callbacks_for("", "", false)
	var chen_callbacks: Array[Dictionary] = reg.get_callbacks_for("chen", "", false)
	_assert_true(all_callbacks.size() > 0, "registry loaded callbacks (got %d)" % all_callbacks.size())
	_assert_true(chen_callbacks.size() > 0, "registry get_callbacks_for('chen') non-empty")

	# Vignettes
	var all_vignettes: Array[Dictionary] = reg.get_vignettes(false)
	_assert_true(all_vignettes.size() >= 6, "registry loaded >= 6 vignettes (got %d)" % all_vignettes.size())
	if not all_vignettes.is_empty():
		var sample_scene: String = str(all_vignettes[0].get("scene_id", ""))
		if not sample_scene.is_empty():
			var scene_vigs: Array[Dictionary] = reg.get_vignettes_for_scene(sample_scene, false)
			_assert_true(
				scene_vigs.size() >= 1,
				"get_vignettes_for_scene('%s') returns >= 1 vignette" % sample_scene
			)

	# Clear and force_reload lifecycle
	reg.clear()
	_assert_eq(reg.is_loaded(), false, "registry is_loaded() == false after clear()")
	var reloaded: Dictionary = reg.load_all(true)
	_assert_eq(
		int(reloaded.get("total_files_loaded", -1)),
		int(summary.get("total_files_loaded", -2)),
		"registry load_all(true) reloads identical file count"
	)
	reg.clear()
	reg = null
	return true


func test_zero_word_card_and_cringe_tokens_all_folders() -> bool:
	# Positive self-check so the token scanner cannot pass vacuously.
	_assert_eq(
		_find_banned_token("这里有词卡和拼字格"),
		"词卡",
		"banned token detector catches synthetic word-card string"
	)
	_assert_eq(
		_find_banned_token("legacy word_card prototype"),
		"word_card",
		"banned token detector catches ASCII word_card case-insensitively"
	)
	_assert_eq(
		_find_banned_token("明早给你留一碗热粥。"),
		"",
		"banned token detector accepts clean narrative text"
	)

	_total_strings_scanned = 0
	var hits: Array[String] = []
	for folder: String in ALL_V10_FOLDERS:
		var docs_var: Variant = _parsed_by_folder.get(folder, {})
		if not (docs_var is Dictionary):
			continue
		var docs: Dictionary = docs_var as Dictionary
		for path_var: Variant in docs.keys():
			var path: String = str(path_var)
			var doc: Variant = docs[path_var]
			_scan_tokens_recursive(doc, path, hits)

	_assert_true(
		_total_strings_scanned >= 5000,
		"scanned >= 5000 string fields across all 13 folders (got %d)" % _total_strings_scanned
	)
	_assert_eq(
		hits.size(),
		0,
		"zero word-card / anti-cringe tokens across all 13 folders (hits=%s)" % str(hits.slice(0, 5))
	)
	return true


func test_subtitle_and_choice_length_limits_all_folders() -> bool:
	_total_subtitles_checked = 0
	_total_choices_checked = 0
	var subtitle_violations: Array[String] = []
	var choice_violations: Array[String] = []

	for folder: String in ALL_V10_FOLDERS:
		var docs_var: Variant = _parsed_by_folder.get(folder, {})
		if not (docs_var is Dictionary):
			continue
		var docs: Dictionary = docs_var as Dictionary
		for path_var: Variant in docs.keys():
			var path: String = str(path_var)
			var doc: Variant = docs[path_var]
			_scan_lengths_recursive(doc, path, subtitle_violations, choice_violations)

	_assert_true(
		_total_subtitles_checked >= 1000,
		"checked >= 1000 subtitle/display_caption/line_text fields (got %d)" % _total_subtitles_checked
	)
	_assert_eq(
		subtitle_violations.size(),
		0,
		"all subtitles <= %d chars across all 13 folders (violations=%s)" % [
			SUBTITLE_MAX_CHARS,
			str(subtitle_violations.slice(0, 5)),
		]
	)

	_assert_true(
		_total_choices_checked >= 100,
		"checked >= 100 choice labels across all 13 folders (got %d)" % _total_choices_checked
	)
	_assert_eq(
		choice_violations.size(),
		0,
		"all choice labels <= %d chars across all 13 folders (violations=%s)" % [
			CHOICE_MAX_CHARS,
			str(choice_violations.slice(0, 5)),
		]
	)
	return true


func test_irreversible_family_boundary_locked_filtering() -> bool:
	# 1. V10ContentRegistry filtering check
	var reg_script: Script = load(PATH_REGISTRY) as Script
	var reg: V10ContentRegistry = reg_script.new() as V10ContentRegistry
	reg.load_all()

	var threads_unlocked: Array[Dictionary] = reg.get_wechat_threads(false)
	var threads_locked: Array[Dictionary] = reg.get_wechat_threads(true)
	_assert_true(
		threads_unlocked.size() > threads_locked.size(),
		"family_locked=true filters out boundary-unsafe WeChat threads (%d -> %d)" % [
			threads_unlocked.size(),
			threads_locked.size(),
		]
	)

	# Confirm specific family threads exist when unlocked and vanish when locked.
	var mom_unlocked: Dictionary = reg.get_wechat_thread("wechat_mom_clumsy_care", false)
	var mom_locked: Dictionary = reg.get_wechat_thread("wechat_mom_clumsy_care", true)
	_assert_true(not mom_unlocked.is_empty(), "wechat_mom_clumsy_care present when unlocked")
	_assert_true(mom_locked.is_empty(), "wechat_mom_clumsy_care hard-blocked when family_locked=true")

	var fam_group_unlocked: Dictionary = reg.get_wechat_thread("wechat_family_group_care", false)
	var fam_group_locked: Dictionary = reg.get_wechat_thread("wechat_family_group_care", true)
	_assert_true(not fam_group_unlocked.is_empty(), "wechat_family_group_care present when unlocked")
	_assert_true(fam_group_locked.is_empty(), "wechat_family_group_care hard-blocked when family_locked=true")

	# Verify zero unsafe items leak through any locked query.
	var leaked_entries: Array[String] = []
	for t: Dictionary in threads_locked:
		if not _is_dict_boundary_safe(t):
			leaked_entries.append("thread:" + str(t.get("thread_id", "unknown")))
	for m: Dictionary in reg.get_wechat_moments(true):
		if not _is_dict_boundary_safe(m):
			leaked_entries.append("moment:" + str(m.get("post_id", "unknown")))
	for cb: Dictionary in reg.get_callbacks_for("", "", true):
		if not _is_dict_boundary_safe(cb):
			leaked_entries.append("callback:" + str(cb.get("callback_id", "unknown")))
	for v: Dictionary in reg.get_vignettes(true):
		if not _is_dict_boundary_safe(v):
			leaked_entries.append("vignette:" + str(v.get("vignette_id", "unknown")))
	_assert_eq(
		leaked_entries.size(),
		0,
		"zero boundary-unsafe entries leak under family_locked=true (leaks=%s)" % str(leaked_entries)
	)
	reg.clear()
	reg = null

	# 2. ImplicitProfile irreversible latch check
	var prof_res: Resource = load(PATH_IMPLICIT_PROFILE)
	_assert_true(prof_res != null and prof_res is Script, "ImplicitProfile script loads")
	if prof_res != null and prof_res is Script:
		var prof_script: Script = prof_res as Script
		var profile: ImplicitProfile = prof_script.new() as ImplicitProfile
		_assert_eq(profile.family_boundary_locked, false, "ImplicitProfile starts unlocked")
		profile.lock_family_boundary()
		_assert_eq(profile.family_boundary_locked, true, "ImplicitProfile locks on lock_family_boundary()")
		profile.family_boundary_locked = false
		_assert_eq(
			profile.family_boundary_locked,
			true,
			"ImplicitProfile.family_boundary_locked is irreversible (cannot reset to false)"
		)
		_assert_eq(
			profile.has_boundary(&"family_boundary_locked"),
			true,
			"ImplicitProfile.has_boundary(&'family_boundary_locked') remains true"
		)
		profile = null

	# 3. WechatPhonePanel irreversible latch + synchronous teardown check
	var panel_res: Resource = load(PATH_WECHAT_PANEL)
	_assert_true(panel_res != null and panel_res is Script, "WechatPhonePanel script loads")
	if panel_res != null and panel_res is Script:
		var panel_script: Script = panel_res as Script
		var panel_node: Node = panel_script.new() as Node
		_assert_true(panel_node != null, "WechatPhonePanel instantiates cleanly")
		if panel_node != null:
			root.add_child(panel_node)
			await process_frame
			panel_node.call("set_family_boundary_locked", true)
			_assert_eq(
				bool(panel_node.call("is_family_boundary_locked")),
				true,
				"WechatPhonePanel locks on set_family_boundary_locked(true)"
			)
			panel_node.call("set_family_boundary_locked", false)
			_assert_eq(
				bool(panel_node.call("is_family_boundary_locked")),
				true,
				"WechatPhonePanel.family_boundary_locked is irreversible (cannot unlock)"
			)
			_cleanup_node(panel_node)
			panel_node = null
			await process_frame

	return true


func test_zero_objectdb_and_resource_leaks() -> bool:
	var reg_script: Script = load(PATH_REGISTRY) as Script
	var reg: V10ContentRegistry = reg_script.new() as V10ContentRegistry
	reg.load_all()
	var _s: Dictionary = reg.get_inventory_summary()
	var _t: Array[Dictionary] = reg.get_wechat_threads(true)
	var _r: Array[Dictionary] = reg.get_radio_channels()
	var _c: Array[Dictionary] = reg.get_callbacks_for("", "", true)
	var _v: Array[Dictionary] = reg.get_vignettes(true)
	reg.clear()
	reg = null

	await process_frame
	var after_nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var after_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var after_root_children: int = root.get_child_count()

	_assert_eq(
		after_nodes,
		_baseline_nodes,
		"SceneTree node count returned to baseline (%d)" % _baseline_nodes
	)
	_assert_eq(
		after_orphans,
		_baseline_orphans,
		"orphan node count returned to baseline (%d)" % _baseline_orphans
	)
	_assert_eq(
		after_root_children,
		_baseline_root_children,
		"root child count returned to baseline (%d)" % _baseline_root_children
	)
	return true


func _list_json_files(dir_path: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return out
	if dir.list_dir_begin() != OK:
		return out
	while true:
		var entry: String = dir.get_next()
		if entry.is_empty():
			break
		if entry.begins_with(".") or dir.current_is_dir():
			continue
		if entry.ends_with(".json"):
			out.append(dir_path.path_join(entry))
	dir.list_dir_end()
	out.sort()
	return out


func _parse_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		_record_fail("file does not exist: %s" % path)
		return {}
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		_record_fail("empty JSON file: %s" % path)
		return {}
	var parser: JSON = JSON.new()
	var err: Error = parser.parse(text)
	if err != OK:
		_record_fail(
			"JSON parse error in %s (line %d): %s" % [path, parser.get_error_line(), parser.get_error_message()]
		)
		return {}
	var data: Variant = parser.data
	if not (data is Dictionary):
		_record_fail("top-level JSON is not a Dictionary: %s" % path)
		return {}
	return data as Dictionary


func _find_banned_token(text: String) -> String:
	var lowered: String = text.to_lower()
	for tok: String in BANNED_WORD_CARD_AND_CRINGE_TOKENS:
		if lowered.contains(tok.to_lower()):
			return tok
	return ""


func _scan_tokens_recursive(node: Variant, path: String, hits: Array[String]) -> void:
	if node is String:
		var s: String = node as String
		_total_strings_scanned += 1
		var hit: String = _find_banned_token(s)
		if not hit.is_empty():
			hits.append("%s -> token '%s' in '%s'" % [path, hit, s.left(40)])
	elif node is Dictionary:
		var dict: Dictionary = node as Dictionary
		for raw_k: Variant in dict.keys():
			var k: String = str(raw_k)
			_scan_tokens_recursive(dict[raw_k], "%s.%s" % [path, k], hits)
	elif node is Array:
		var arr: Array = node as Array
		for i: int in range(arr.size()):
			_scan_tokens_recursive(arr[i], "%s[%d]" % [path, i], hits)


func _scan_lengths_recursive(
	node: Variant,
	path: String,
	subtitle_violations: Array[String],
	choice_violations: Array[String]
) -> void:
	if node is Dictionary:
		var dict: Dictionary = node as Dictionary
		for raw_k: Variant in dict.keys():
			var k: String = str(raw_k)
			var v: Variant = dict[raw_k]
			if v is String:
				var s: String = (v as String).strip_edges()
				if k == "subtitle" or k == "display_caption" or k == "line_text":
					_total_subtitles_checked += 1
					if s.length() > SUBTITLE_MAX_CHARS:
						subtitle_violations.append(
							"%s.%s (len=%d > %d): %s" % [path, k, s.length(), SUBTITLE_MAX_CHARS, s]
						)
			elif k == "choices" and v is Array:
				var choices_arr: Array = v as Array
				for i: int in range(choices_arr.size()):
					var ch_var: Variant = choices_arr[i]
					if ch_var is Dictionary:
						var ch_dict: Dictionary = ch_var as Dictionary
						var lbl_var: Variant = ch_dict.get("label", ch_dict.get("short_label", null))
						if lbl_var is String:
							var lbl: String = (lbl_var as String).strip_edges()
							_total_choices_checked += 1
							if lbl.is_empty() or lbl.length() > CHOICE_MAX_CHARS:
								choice_violations.append(
									"%s.choices[%d].label (len=%d > %d): %s" % [
										path,
										i,
										lbl.length(),
										CHOICE_MAX_CHARS,
										lbl,
									]
								)
					_scan_lengths_recursive(
						ch_var,
						"%s.choices[%d]" % [path, i],
						subtitle_violations,
						choice_violations
					)
			elif v is Dictionary or v is Array:
				_scan_lengths_recursive(v, "%s.%s" % [path, k], subtitle_violations, choice_violations)
	elif node is Array:
		var arr: Array = node as Array
		for i: int in range(arr.size()):
			_scan_lengths_recursive(
				arr[i],
				"%s[%d]" % [path, i],
				subtitle_violations,
				choice_violations
			)


func _is_dict_boundary_safe(entry: Dictionary) -> bool:
	if entry.has("family_boundary_safe"):
		var v: Variant = entry["family_boundary_safe"]
		if v is bool and not bool(v):
			return false
	if entry.has("boundary_safe"):
		var b: Variant = entry["boundary_safe"]
		if b is bool and not bool(b):
			return false
	if entry.has("unlock_condition"):
		var uc: Variant = entry["unlock_condition"]
		if uc is String:
			var compact: String = (uc as String).replace(" ", "").to_lower()
			if compact.contains("family_boundary_locked==false"):
				return false
		elif uc is Dictionary:
			var uc_dict: Dictionary = uc as Dictionary
			if uc_dict.has("family_boundary_safe") and not bool(uc_dict["family_boundary_safe"]):
				return false
	return true


func _cleanup_node(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node.has_method("prepare_shutdown"):
		node.call("prepare_shutdown")
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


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
