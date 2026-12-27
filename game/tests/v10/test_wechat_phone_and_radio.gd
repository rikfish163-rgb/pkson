# res://tests/v10/test_wechat_phone_and_radio.gd
# Godot 4.8 headless SceneTree QA Suite 4 for 《给明天留一份》 v10.0:
# Verifies WeChatPhonePanel (multi-turn chats, voice note click signal,
# silent "先不回" equal dignity, strict family_boundary_locked exclusion)
# and LateNightRadioPanel (4 stations, tuning dial, captions, 0 leaks),
# plus auto-discovered v10 phone/radio JSON data packs.
# Run:
#   godot --headless --audio-driver Dummy --path /home/dianrobot/pkson/game \
#     --script res://tests/v10/test_wechat_phone_and_radio.gd
extends SceneTree

const WECHAT_PANEL_SCRIPT_PATH: String = "res://scripts/v10/wechat_phone_panel.gd"
const RADIO_PANEL_SCRIPT_PATH: String = "res://scripts/v10/late_night_radio_panel.gd"
const V10_REGISTRY_SCRIPT_PATH: String = "res://scripts/v10/v10_content_registry.gd"
const V9_WECHAT_BAR_SCRIPT_PATH: String = "res://scripts/ui/wechat_voice_bar.gd"

const PHONE_DATA_DIR: String = "res://data/v10/phone"
const RADIO_DATA_DIR: String = "res://data/v10/radio"

const EXPECTED_PHONE_PACKS: Array[String] = [
	"wechat_neighbors_community.json",
	"wechat_friends_intimacy.json",
	"wechat_work_and_self.json",
	"wechat_family_and_boundary.json",
]

const EXPECTED_RADIO_PACKS: Array[String] = [
	"channel_01_late_night_stories.json",
	"channel_02_cantonese_old_street.json",
	"channel_03_youth_and_commute.json",
	"channel_04_elders_morning_market.json",
]

const EXPECTED_RADIO_FREQS: Array[float] = [88.6, 93.4, 98.2, 103.8]

const BANNED_LEGACY_SUBSTRINGS: Array[String] = [
	"字不听话",
	"word_card",
	"word_tile",
	"strikethrough",
]

const BANNED_BOUNDARY_SUBSTRINGS: Array[String] = [
	"回家吧",
	"什么时候回家",
	"赶紧回家",
	"回来吧",
	"原谅家里",
	"血浓于水",
]

const SILENT_DIGNITY_KEYWORDS: Array[String] = [
	"先不回",
	"扣下手机",
	"已读放着",
	"先放着",
	"放着",
	"不回",
	"静音",
	"合上",
	"收起",
]

var _passed: int = 0
var _failed: int = 0
var _pending: int = 0
var _failures: Array[String] = []
var _pending_items: Array[String] = []
var _case_results: Array[Dictionary] = []

var _data_census: Dictionary = {
	"phone_packs_found": 0,
	"extra_thread_packs_found": 0,
	"phone_threads_total": 0,
	"phone_threads_safe": 0,
	"phone_threads_unsafe": 0,
	"phone_turns_total": 0,
	"phone_voice_bars_total": 0,
	"phone_silent_choices_total": 0,
	"moments_posts_found": 0,
	"moments_posts_safe": 0,
	"radio_channels_found": 0,
	"radio_special_broadcasts_found": 0,
	"radio_segments_total": 0,
	"radio_special_segments_total": 0,
	"radio_frequencies": [],
	"wechat_panel_landed": false,
	"radio_panel_landed": false,
	"v10_registry_landed": false,
}

# Signal capture state for runtime panel tests
var _voice_signal_count: int = 0
var _voice_signal_last_path: String = ""
var _voice_signal_last_transcript: String = ""
var _voice_signal_last_duration: float = 0.0

var _radio_play_count: int = 0
var _radio_play_last_path: String = ""
var _radio_play_last_caption: String = ""
var _radio_play_last_station: String = ""
var _radio_closed_count: int = 0


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	await process_frame

	var test_names: Array[String] = [
		"test_v9_baseline_wechat_and_boundary_invariants",
		"test_v10_wechat_data_packs_and_boundary_safety",
		"test_v10_radio_data_packs_and_four_stations",
		"test_wechat_phone_panel_runtime_and_boundary_exclusion",
		"test_late_night_radio_panel_runtime_four_stations_and_captions",
		"test_zero_orphan_nodes_and_clean_shutdown",
	]

	for test_name: String in test_names:
		var before_pass: int = _passed
		var before_fail: int = _failed
		var before_pending: int = _pending
		var finished: Variant = await call(test_name)
		if finished != true:
			_record_fail("%s: did not return true (runtime error or abort)" % test_name)
		var case_passed: int = _passed - before_pass
		var case_failed: int = _failed - before_fail
		var case_pending: int = _pending - before_pending
		var case_status: String = "PASS"
		if case_failed > 0:
			case_status = "FAIL"
		elif case_pending > 0 and case_passed == 0:
			case_status = "PENDING"
		elif case_pending > 0:
			case_status = "PARTIAL_PENDING"
		elif case_passed == 0:
			case_status = "FAIL"
		_case_results.append({
			"name": test_name,
			"passed": case_passed,
			"failed": case_failed,
			"pending": case_pending,
			"status": case_status,
		})

	await process_frame
	await process_frame

	var verdict: String = "FAIL"
	if _failed == 0 and _passed > 0:
		verdict = "PASS_WITH_PENDING" if _pending > 0 else "PASS"

	var summary: Dictionary = {
		"suite": "test_wechat_phone_and_radio",
		"verdict": verdict,
		"assertions_passed": _passed,
		"assertions_failed": _failed,
		"pending_count": _pending,
		"pending_items": _pending_items,
		"data_census": _data_census,
		"cases": _case_results,
		"failures": _failures,
	}
	print(JSON.stringify(summary, "  "))
	quit(1 if (_failed > 0 or _passed == 0) else 0)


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


func _record_pending(item: String) -> void:
	_pending += 1
	_pending_items.append(item)


func _contains_any_substring(haystack: String, needles: Array[String]) -> String:
	var lower_hay: String = haystack.to_lower()
	for needle: String in needles:
		if lower_hay.find(needle.to_lower()) >= 0:
			return needle
	return ""


func _load_json_dict(res_path: String) -> Dictionary:
	if not FileAccess.file_exists(res_path):
		return {}
	var text: String = FileAccess.get_file_as_string(res_path)
	if text.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


func _list_json_files(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(dir_path)):
		return out
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return out
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and fname.ends_with(".json"):
			out.append(fname)
		fname = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out


func _create_viewport_host(vp_size: Vector2i) -> Dictionary:
	var vp: SubViewport = SubViewport.new()
	vp.size = vp_size
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(vp)

	var mount: Control = Control.new()
	mount.name = "TestMount"
	mount.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp.add_child(mount)

	return {"vp": vp, "mount": mount}


func _dispose_viewport_host(host: Dictionary, panel: Node) -> void:
	if is_instance_valid(panel):
		if panel.has_method("prepare_shutdown"):
			panel.call("prepare_shutdown")
		panel.queue_free()
	var vp_var: Variant = host.get("vp", null)
	if vp_var is SubViewport:
		var vp: SubViewport = vp_var as SubViewport
		if is_instance_valid(vp):
			vp.queue_free()


func _collect_visible_texts(root_node: Node) -> Array[String]:
	var texts: Array[String] = []
	if not is_instance_valid(root_node):
		return texts
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var current: Node = stack.pop_back() as Node
		if current is CanvasItem:
			var ci: CanvasItem = current as CanvasItem
			if not ci.visible:
				continue
		if current is Label:
			var lbl: Label = current as Label
			if not lbl.text.strip_edges().is_empty():
				texts.append(lbl.text)
		elif current is RichTextLabel:
			var rtl: RichTextLabel = current as RichTextLabel
			var plain: String = rtl.get_parsed_text()
			if not plain.strip_edges().is_empty():
				texts.append(plain)
		elif current is BaseButton:
			if current is Button:
				var btn: Button = current as Button
				if not btn.text.strip_edges().is_empty():
					texts.append(btn.text)
		for child: Node in current.get_children():
			stack.append(child)
	return texts


func _find_buttons(root_node: Node) -> Array[Button]:
	var buttons: Array[Button] = []
	if not is_instance_valid(root_node):
		return buttons
	for child: Node in root_node.find_children("*", "Button", true, false):
		if child is Button:
			buttons.append(child as Button)
	return buttons


# ---------------------------------------------------------------------------
# Case 1: Baseline v9 WeChatVoiceBar + ImplicitProfile boundary lock sanity
# ---------------------------------------------------------------------------
func test_v9_baseline_wechat_and_boundary_invariants() -> bool:
	var profile: ImplicitProfile = ImplicitProfile.new()
	_assert_eq(profile.family_boundary_locked, false, "baseline ImplicitProfile starts unlocked")
	profile.lock_family_boundary()
	_assert_eq(profile.family_boundary_locked, true, "baseline ImplicitProfile locks family_boundary_locked")
	profile.family_boundary_locked = false
	_assert_eq(profile.family_boundary_locked, true, "baseline ImplicitProfile family_boundary_locked is irreversible")

	_assert_true(FileAccess.file_exists(V9_WECHAT_BAR_SCRIPT_PATH), "baseline v9 wechat_voice_bar.gd exists")
	var bar_res: Resource = ResourceLoader.load(V9_WECHAT_BAR_SCRIPT_PATH)
	_assert_true(bar_res is GDScript, "baseline v9 WeChatVoiceBar loads as GDScript")
	if bar_res is GDScript:
		var bar_script: GDScript = bar_res as GDScript
		var inst: Variant = bar_script.new()
		_assert_true(inst is Control, "baseline v9 WeChatVoiceBar instantiates as Control")
		if inst is Control:
			var bar_ctrl: Control = inst as Control
			var host: Dictionary = _create_viewport_host(Vector2i(1280, 720))
			var mount: Control = host["mount"] as Control
			mount.add_child(bar_ctrl)
			await process_frame
			_dispose_viewport_host(host, bar_ctrl)
			await process_frame
			await process_frame

	_data_census["v10_registry_landed"] = FileAccess.file_exists(V10_REGISTRY_SCRIPT_PATH)
	return true


# ---------------------------------------------------------------------------
# Case 2: Auto-discover & validate v10 WeChat phone JSON packs
# ---------------------------------------------------------------------------
func test_v10_wechat_data_packs_and_boundary_safety() -> bool:
	var found_files: Array[String] = _list_json_files(PHONE_DATA_DIR)
	_data_census["phone_packs_found"] = found_files.size()

	for expected_name: String in EXPECTED_PHONE_PACKS:
		if not found_files.has(expected_name):
			_record_pending("Missing v10 phone data pack: %s/%s" % [PHONE_DATA_DIR, expected_name])

	if found_files.is_empty():
		return true

	var total_threads: int = 0
	var extra_packs_count: int = 0
	var moments_posts_count: int = 0
	var moments_safe_count: int = 0
	var safe_threads: int = 0
	var unsafe_threads: int = 0
	var total_turns: int = 0
	var total_voice_bars: int = 0
	var total_silent_choices: int = 0

	for fname: String in found_files:
		var full_path: String = "%s/%s" % [PHONE_DATA_DIR, fname]
		var pack: Dictionary = _load_json_dict(full_path)
		_assert_true(not pack.is_empty(), "phone pack parses as JSON dict: %s" % fname)
		if pack.is_empty():
			continue

		var raw_text: String = FileAccess.get_file_as_string(full_path)
		var legacy_hit: String = _contains_any_substring(raw_text, BANNED_LEGACY_SUBSTRINGS)
		_assert_eq(legacy_hit, "", "phone pack %s has zero legacy word-card strings" % fname)

		var schema_str: String = String(pack.get("schema", ""))
		if schema_str == "pkson.v10.wechat_moments.v1":
			var posts_var: Variant = pack.get("posts", [])
			_assert_true(posts_var is Array and (posts_var as Array).size() >= 6, "moments pack %s has >= 6 posts" % fname)
			if posts_var is Array:
				var posts: Array = posts_var as Array
				for p_idx: int in range(posts.size()):
					var p_var: Variant = posts[p_idx]
					if p_var is Dictionary:
						var p_dict: Dictionary = p_var as Dictionary
						moments_posts_count += 1
						var pid: String = String(p_dict.get("post_id", "post_%d" % p_idx))
						_assert_true(not String(p_dict.get("author_name", "")).strip_edges().is_empty(), "moments post %s has author_name" % pid)
						_assert_true(not String(p_dict.get("caption", "")).strip_edges().is_empty(), "moments post %s has caption" % pid)
						_assert_true(p_dict.has("family_boundary_safe") and (p_dict["family_boundary_safe"] is bool), "moments post %s declares bool family_boundary_safe" % pid)
						if bool(p_dict.get("family_boundary_safe", false)):
							moments_safe_count += 1
							var cap: String = String(p_dict.get("caption", ""))
							_assert_eq(_contains_any_substring(cap, BANNED_BOUNDARY_SUBSTRINGS), "", "safe moments post %s has zero forced-reconciliation text" % pid)
						var acts_var: Variant = p_dict.get("player_actions", [])
						if acts_var is Array and not (acts_var as Array).is_empty():
							var has_quiet_action: bool = false
							for act_var: Variant in (acts_var as Array):
								if act_var is Dictionary:
									var alabel: String = String((act_var as Dictionary).get("label", ""))
									if alabel.find("划过") >= 0 or alabel.find("不") >= 0 or alabel.find("静") >= 0 or alabel.find("放着") >= 0:
										has_quiet_action = true
										break
							_assert_true(has_quiet_action, "moments post %s includes quiet equal-dignity scroll-past action" % pid)
			continue

		_assert_eq(schema_str, "pkson.v10.wechat_threads.v1", "phone pack %s schema matches pkson.v10.wechat_threads.v1" % fname)

		var threads_var: Variant = pack.get("threads", [])
		_assert_true(threads_var is Array, "phone pack %s has threads array" % fname)
		if not (threads_var is Array):
			continue
		var threads: Array = threads_var as Array
		var is_extra_pack: bool = fname.begins_with("extra_thread_")
		if is_extra_pack:
			extra_packs_count += 1
			_assert_true(threads.size() >= 1 and threads.size() <= 4, "extra phone pack %s has 1..4 threads (got %d)" % [fname, threads.size()])
		else:
			_assert_true(threads.size() >= 3 and threads.size() <= 6, "phone pack %s has 3..6 threads (got %d)" % [fname, threads.size()])

		var pack_safe_count: int = 0
		var pack_unsafe_count: int = 0

		for idx: int in range(threads.size()):
			var th_var: Variant = threads[idx]
			if not (th_var is Dictionary):
				_record_fail("phone pack %s thread[%d] is not a Dictionary" % [fname, idx])
				continue
			var th: Dictionary = th_var as Dictionary
			total_threads += 1

			var tid: String = String(th.get("thread_id", "thread_%d" % idx))
			var has_boundary_key: bool = th.has("family_boundary_safe") and (th["family_boundary_safe"] is bool)
			_assert_true(has_boundary_key, "phone thread %s declares bool family_boundary_safe" % tid)
			var is_safe: bool = bool(th.get("family_boundary_safe", false))
			if is_safe:
				safe_threads += 1
				pack_safe_count += 1
			else:
				unsafe_threads += 1
				pack_unsafe_count += 1

			var turns_var: Variant = th.get("turns", th.get("messages", []))
			_assert_true(turns_var is Array, "phone thread %s has turns array" % tid)
			if not (turns_var is Array):
				continue
			var turns: Array = turns_var as Array
			var effective_turn_depth: int = turns.size()
			for dt_var: Variant in turns:
				if dt_var is Dictionary:
					var dt_choices: Variant = (dt_var as Dictionary).get("choices", [])
					if dt_choices is Array:
						var max_followups: int = 0
						for dc_var: Variant in (dt_choices as Array):
							if dc_var is Dictionary:
								var fups: Variant = (dc_var as Dictionary).get("followups", [])
								if fups is Array and (fups as Array).size() > max_followups:
									max_followups = (fups as Array).size()
								elif (dc_var as Dictionary).get("contact_followup", null) is String and not String((dc_var as Dictionary).get("contact_followup", "")).is_empty():
									if max_followups < 1:
										max_followups = 1
						effective_turn_depth += max_followups
			_assert_true(effective_turn_depth >= 6, "phone thread %s has multi-turn depth >= 6 (got %d)" % [tid, effective_turn_depth])
			total_turns += effective_turn_depth

			var thread_has_silent_choice: bool = false
			var thread_has_voice_bar: bool = false

			for t_idx: int in range(turns.size()):
				var turn_var: Variant = turns[t_idx]
				if not (turn_var is Dictionary):
					continue
				var turn: Dictionary = turn_var as Dictionary
				var kind: String = String(turn.get("kind", turn.get("type", "text")))

				if kind == "voice" or kind == "voice_bar":
					thread_has_voice_bar = true
					total_voice_bars += 1
					var transcript: String = String(turn.get("transcript", ""))
					var duration_sec: float = float(turn.get("duration_sec", 0.0))
					_assert_true(transcript.length() > 0 and transcript.length() <= 24, "voice bar %s[%d] transcript len in 1..24 (len=%d)" % [tid, t_idx, transcript.length()])
					_assert_true(duration_sec > 0.0, "voice bar %s[%d] duration_sec > 0" % [tid, t_idx])

				if is_safe:
					var turn_text: String = String(turn.get("text", "")) + " " + String(turn.get("transcript", ""))
					var boundary_hit: String = _contains_any_substring(turn_text, BANNED_BOUNDARY_SUBSTRINGS)
					_assert_eq(boundary_hit, "", "safe phone thread %s[%d] has zero forced-reconciliation text" % [tid, t_idx])

				var choices_var: Variant = turn.get("choices", [])
				if choices_var is Array:
					var choices: Array = choices_var as Array
					for c_var: Variant in choices:
						if c_var is Dictionary:
							var c_dict: Dictionary = c_var as Dictionary
							var c_label: String = String(c_dict.get("label", ""))
							var is_silent: bool = bool(c_dict.get("is_silent", c_dict.get("silent_choice", false)))
							if is_silent or not _contains_any_substring(c_label, SILENT_DIGNITY_KEYWORDS).is_empty():
								thread_has_silent_choice = true
								total_silent_choices += 1

			# Also allow thread-level reply_choices if present
			var top_choices_var: Variant = th.get("choices", th.get("reply_choices", []))
			if top_choices_var is Array:
				var top_choices: Array = top_choices_var as Array
				for tc_var: Variant in top_choices:
					if tc_var is Dictionary:
						var tc_dict: Dictionary = tc_var as Dictionary
						var tc_label: String = String(tc_dict.get("label", ""))
						var tc_silent: bool = bool(tc_dict.get("is_silent", tc_dict.get("silent_choice", false)))
						if tc_silent or not _contains_any_substring(tc_label, SILENT_DIGNITY_KEYWORDS).is_empty():
							thread_has_silent_choice = true
							total_silent_choices += 1

			_assert_true(thread_has_silent_choice, "phone thread %s includes equal-dignity silent choice (先不回/已读放着)" % tid)
			if thread_has_voice_bar:
				_passed += 1

		if fname == "wechat_family_and_boundary.json":
			_assert_true(pack_unsafe_count >= 2, "wechat_family_and_boundary.json marks >= 2 family threads family_boundary_safe=false (got %d)" % pack_unsafe_count)
			_assert_true(pack_safe_count >= 2, "wechat_family_and_boundary.json provides >= 2 boundary-safe replacement threads (got %d)" % pack_safe_count)

	_data_census["extra_thread_packs_found"] = extra_packs_count
	_data_census["moments_posts_found"] = moments_posts_count
	_data_census["moments_posts_safe"] = moments_safe_count
	_data_census["phone_threads_total"] = total_threads
	_data_census["phone_threads_safe"] = safe_threads
	_data_census["phone_threads_unsafe"] = unsafe_threads
	_data_census["phone_turns_total"] = total_turns
	_data_census["phone_voice_bars_total"] = total_voice_bars
	_data_census["phone_silent_choices_total"] = total_silent_choices
	_assert_true(total_voice_bars > 0, "phone packs contain playable voice bars (got %d)" % total_voice_bars)
	return true


# ---------------------------------------------------------------------------
# Case 3: Auto-discover & validate v10 Late-Night Radio JSON packs
# ---------------------------------------------------------------------------
func test_v10_radio_data_packs_and_four_stations() -> bool:
	var found_files: Array[String] = _list_json_files(RADIO_DATA_DIR)
	_data_census["radio_channels_found"] = found_files.size()

	for expected_name: String in EXPECTED_RADIO_PACKS:
		if not found_files.has(expected_name):
			_record_pending("Missing v10 radio channel pack: %s/%s" % [RADIO_DATA_DIR, expected_name])

	if found_files.is_empty():
		return true

	var total_segments: int = 0
	var special_broadcasts_found: int = 0
	var special_segments_total: int = 0
	var freqs_found: Array[float] = []
	var seen_channel_ids: Dictionary = {}

	for fname: String in found_files:
		var full_path: String = "%s/%s" % [RADIO_DATA_DIR, fname]
		var ch: Dictionary = _load_json_dict(full_path)
		_assert_true(not ch.is_empty(), "radio pack parses as JSON dict: %s" % fname)
		if ch.is_empty():
			continue

		var raw_text: String = FileAccess.get_file_as_string(full_path)
		var legacy_hit: String = _contains_any_substring(raw_text, BANNED_LEGACY_SUBSTRINGS)
		_assert_eq(legacy_hit, "", "radio pack %s has zero legacy word-card strings" % fname)

		var is_special: bool = fname.begins_with("special_broadcast_")
		var schema_str: String = String(ch.get("schema", ""))
		if is_special:
			special_broadcasts_found += 1
			_assert_true(schema_str.begins_with("pkson.v10.radio_"), "special broadcast %s schema starts with pkson.v10.radio_ (got %s)" % [fname, schema_str])
		else:
			_assert_eq(schema_str, "pkson.v10.radio_channel.v1", "radio pack %s schema matches pkson.v10.radio_channel.v1" % fname)

		var cid: String = String(ch.get("channel_id", ch.get("broadcast_id", "")))
		_assert_true(not cid.is_empty() and not seen_channel_ids.has(cid), "radio pack %s has unique id=%s" % [fname, cid])
		seen_channel_ids[cid] = true

		var freq: float = float(ch.get("frequency_mhz", 0.0))
		if not is_special or ch.has("frequency_mhz"):
			_assert_true(freq >= 87.5 and freq <= 108.0, "radio pack %s frequency_mhz in FM band (got %.1f)" % [fname, freq])
			freqs_found.append(freq)

		var station_name: String = String(ch.get("station_name", ch.get("title", "")))
		_assert_true(not station_name.strip_edges().is_empty(), "radio pack %s has non-empty station_name/title" % fname)

		var segs_var: Variant = ch.get("segments", [])
		_assert_true(segs_var is Array, "radio pack %s has segments array" % fname)
		if not (segs_var is Array):
			continue
		var segs: Array = segs_var as Array
		if is_special:
			_assert_true(segs.size() >= 4 and segs.size() <= 24, "special broadcast %s has 4..24 segments (got %d)" % [fname, segs.size()])
			special_segments_total += segs.size()
		else:
			_assert_true(segs.size() >= 12 and segs.size() <= 16, "radio pack %s has 12..16 segments (got %d)" % [fname, segs.size()])
		total_segments += segs.size()

		for s_idx: int in range(segs.size()):
			var seg_var: Variant = segs[s_idx]
			if not (seg_var is Dictionary):
				_record_fail("radio pack %s segment[%d] is not a Dictionary" % [fname, s_idx])
				continue
			var seg: Dictionary = seg_var as Dictionary
			var caption: String = String(seg.get("display_caption", seg.get("caption", "")))
			var intro: String = String(seg.get("host_intro", ""))
			var dur: float = float(seg.get("duration_sec", 0.0))
			var wav_rel: String = String(seg.get("source_wav_rel", ""))
			var ogg_path: String = String(seg.get("target_ogg_path", seg.get("ogg_path", "")))
			_assert_true(caption.length() > 0 and caption.length() <= 24, "radio %s seg[%d] display_caption len in 1..24 (len=%d)" % [cid, s_idx, caption.length()])
			if not intro.is_empty() or not is_special:
				_assert_true(intro.length() > 0 and intro.length() <= 24, "radio %s seg[%d] host_intro len in 1..24 (len=%d)" % [cid, s_idx, intro.length()])
			_assert_true(dur > 0.0, "radio %s seg[%d] duration_sec > 0" % [cid, s_idx])
			if not is_special:
				_assert_true(not wav_rel.is_empty() and not ogg_path.is_empty(), "radio %s seg[%d] declares source_wav_rel & target_ogg_path" % [cid, s_idx])
			else:
				_assert_true(not wav_rel.is_empty() or not ogg_path.is_empty(), "special radio %s seg[%d] declares audio source/target path" % [cid, s_idx])

	if special_broadcasts_found == 0:
		_record_pending("No special_broadcast_*.json landed yet under %s" % RADIO_DATA_DIR)

	freqs_found.sort()
	_data_census["radio_special_broadcasts_found"] = special_broadcasts_found
	_data_census["radio_special_segments_total"] = special_segments_total
	_data_census["radio_segments_total"] = total_segments
	_data_census["radio_frequencies"] = freqs_found

	if found_files.size() >= 4:
		for expected_f: float in EXPECTED_RADIO_FREQS:
			var matched_f: bool = false
			for got_f: float in freqs_found:
				if is_equal_approx(got_f, expected_f):
					matched_f = true
					break
			_assert_true(matched_f, "radio packs cover expected station FM %.1f" % expected_f)

	return true


# ---------------------------------------------------------------------------
# Synthetic fixtures for runtime panel verification
# ---------------------------------------------------------------------------
func _build_wechat_probe_threads() -> Array[Dictionary]:
	return [
		{
			"thread_id": "probe_mom_unsafe",
			"contact_id": "mom_unsafe",
			"contact_name": "妈妈",
			"display_name": "妈妈",
			"family_boundary_safe": false,
			"unread_count": 1,
			"turns": [
				{
					"turn_id": "pm_01",
					"sender": "contact",
					"speaker": "妈妈",
					"kind": "text",
					"text": "周末赶紧回家吧，别一个人在外面",
					"typing_delay_sec": 0.1,
				},
			],
		},
		{
			"thread_id": "probe_chen_safe",
			"contact_id": "chen_apo",
			"contact_name": "陈阿婆",
			"display_name": "陈阿婆",
			"family_boundary_safe": true,
			"unread_count": 2,
			"turns": [
				{
					"turn_id": "pc_01",
					"sender": "contact",
					"speaker": "陈阿婆",
					"kind": "text",
					"text": "楼下买菜顺手多拿了一头蒜。",
					"typing_delay_sec": 0.1,
				},
				{
					"turn_id": "pc_02",
					"sender": "contact",
					"speaker": "陈阿婆",
					"kind": "voice",
					"voice_res_path": "res://assets/audio/voices/lines/a2_chen_garlic.ogg",
					"ogg_path": "res://assets/audio/voices/lines/a2_chen_garlic.ogg",
					"transcript": "帮我看看这袋蒜，坏了就扔。",
					"duration_sec": 3.66,
					"typing_delay_sec": 0.1,
				},
				{
					"turn_id": "pc_03",
					"sender": "player",
					"speaker": "我",
					"kind": "reply_prompt",
					"choices": [
						{
							"choice_id": "pc_c1",
							"label": "趁热喝两口",
							"is_silent": false,
							"reply_text": "刚喝了两口，还烫着呢。",
							"contact_followup": "好，明天空桶放门外就行。",
						},
						{
							"choice_id": "pc_c2_silent",
							"label": "先不回",
							"is_silent": true,
							"reply_text": "",
							"consequence_note": "把手机扣在了桌边。",
						},
					],
				},
			],
		},
		{
			"thread_id": "probe_soy_milk_safe",
			"contact_id": "soy_milk_regulars",
			"contact_name": "豆浆店常客群",
			"display_name": "豆浆店常客群",
			"family_boundary_safe": true,
			"unread_count": 1,
			"turns": [
				{
					"turn_id": "ps_01",
					"sender": "contact",
					"speaker": "豆浆店老板",
					"kind": "text",
					"text": "明早六点半开锅，老位置留着。",
					"typing_delay_sec": 0.1,
				},
			],
		},
	]


func _build_radio_probe_channels() -> Array[Dictionary]:
	return [
		{
			"channel_id": "channel_03_youth_and_commute",
			"frequency_mhz": 88.6,
			"station_name": "FM 88.6 末班车与青春频道",
			"mood": "bright_commute",
			"segments": [
				{
					"segment_id": "p886_01",
					"target_ogg_path": "res://assets/audio/voices/radio_and_life/child_001.ogg",
					"display_caption": "今晚末班车比平时慢三分钟。",
					"host_intro": "末班车靠站了。",
					"duration_sec": 3.2,
					"age_group": "01_child",
				},
				{
					"segment_id": "p886_02",
					"target_ogg_path": "res://assets/audio/voices/radio_and_life/teen_001.ogg",
					"display_caption": "书包里还揣着半块橘子。",
					"host_intro": "放学路上的小事。",
					"duration_sec": 2.8,
					"age_group": "02_teen",
				},
			],
		},
		{
			"channel_id": "channel_01_late_night_stories",
			"frequency_mhz": 93.4,
			"station_name": "FM 93.4 深夜暖光台",
			"mood": "late_night_rain",
			"segments": [
				{
					"segment_id": "p934_01",
					"target_ogg_path": "res://assets/audio/voices/radio_and_life/young_male_001.ogg",
					"display_caption": "每天带小女儿走路上学",
					"host_intro": "十一点整，听段早上的路。",
					"duration_sec": 2.69,
					"age_group": "03_young_adult",
				},
			],
		},
		{
			"channel_id": "channel_02_cantonese_old_street",
			"frequency_mhz": 98.2,
			"station_name": "FM 98.2 粤语旧街夜话",
			"mood": "cantonese_rain",
			"segments": [
				{
					"segment_id": "p982_01",
					"target_ogg_path": "res://assets/audio/voices/radio_and_life/yue_female_003.ogg",
					"display_caption": "到时需要帮手就出声。",
					"host_intro": "落雨收衫，隔壁阿姐留低一句。",
					"duration_sec": 2.37,
					"age_group": "07_cantonese",
				},
			],
		},
		{
			"channel_id": "channel_04_elders_morning_market",
			"frequency_mhz": 103.8,
			"station_name": "FM 103.8 晨光与长辈慢电台",
			"mood": "morning_market",
			"segments": [
				{
					"segment_id": "p1038_01",
					"target_ogg_path": "res://assets/audio/voices/radio_and_life/elder_001.ogg",
					"display_caption": "早市头茬青菜最水灵。",
					"host_intro": "早安，先听一段菜场声。",
					"duration_sec": 3.1,
					"age_group": "06_elderly",
				},
			],
		},
	]


func _on_voice_note_clicked(ogg_path: Variant, transcript: Variant, duration: Variant) -> void:
	_voice_signal_count += 1
	_voice_signal_last_path = String(ogg_path)
	_voice_signal_last_transcript = String(transcript)
	_voice_signal_last_duration = float(duration)


func _on_radio_segment_requested(ogg_path: Variant, caption: Variant, station_id: Variant) -> void:
	_radio_play_count += 1
	_radio_play_last_path = String(ogg_path)
	_radio_play_last_caption = String(caption)
	_radio_play_last_station = String(station_id)


func _on_radio_closed() -> void:
	_radio_closed_count += 1


func _try_feed_wechat_threads(panel: Control, threads: Array[Dictionary], family_locked: bool) -> void:
	if panel.has_method("set_family_boundary_locked"):
		panel.call("set_family_boundary_locked", family_locked)
	elif panel.has_method("set_boundary_locked"):
		panel.call("set_boundary_locked", family_locked)

	if panel.has_method("set_threads"):
		var argc: int = _get_method_arg_count(panel, "set_threads")
		if argc >= 2:
			panel.call("set_threads", threads, family_locked)
		else:
			panel.call("set_threads", threads)
	elif panel.has_method("load_threads"):
		var argc_l: int = _get_method_arg_count(panel, "load_threads")
		if argc_l >= 2:
			panel.call("load_threads", threads, family_locked)
		else:
			panel.call("load_threads", threads)
	elif panel.has_method("open_phone"):
		var argc_o: int = _get_method_arg_count(panel, "open_phone")
		if argc_o >= 2:
			panel.call("open_phone", threads, family_locked)
		elif argc_o == 1:
			panel.call("open_phone", threads)
		else:
			panel.call("open_phone")
	elif panel.has_method("open"):
		var argc_op: int = _get_method_arg_count(panel, "open")
		if argc_op >= 2:
			panel.call("open", threads, family_locked)
		elif argc_op == 1:
			panel.call("open", family_locked)
		else:
			panel.call("open")


func _get_method_arg_count(obj: Object, method_name: String) -> int:
	for m: Dictionary in obj.get_method_list():
		if String(m.get("name", "")) == method_name:
			var args_var: Variant = m.get("args", [])
			if args_var is Array:
				return (args_var as Array).size()
	return 0


# ---------------------------------------------------------------------------
# Case 4: Runtime verification of WeChatPhonePanel (auto-discovered)
# ---------------------------------------------------------------------------
func test_wechat_phone_panel_runtime_and_boundary_exclusion() -> bool:
	var landed: bool = FileAccess.file_exists(WECHAT_PANEL_SCRIPT_PATH)
	_data_census["wechat_panel_landed"] = landed
	if not landed:
		_record_pending("WeChatPhonePanel script not yet landed: %s" % WECHAT_PANEL_SCRIPT_PATH)
		return true

	var res: Resource = ResourceLoader.load(WECHAT_PANEL_SCRIPT_PATH)
	_assert_true(res is GDScript, "WeChatPhonePanel loads cleanly as GDScript")
	if not (res is GDScript):
		return true

	var script: GDScript = res as GDScript
	var inst: Variant = script.new()
	_assert_true(inst is Control, "WeChatPhonePanel instantiates as Control")
	if not (inst is Control):
		return true

	var panel: Control = inst as Control
	var host: Dictionary = _create_viewport_host(Vector2i(1280, 720))
	var mount: Control = host["mount"] as Control
	mount.add_child(panel)
	await process_frame

	# 1. Verify required voice_note_clicked signal
	_assert_true(panel.has_signal("voice_note_clicked"), "WeChatPhonePanel declares signal voice_note_clicked")
	_voice_signal_count = 0
	_voice_signal_last_path = ""
	_voice_signal_last_transcript = ""
	_voice_signal_last_duration = 0.0
	var voice_cb: Callable = Callable(self, "_on_voice_note_clicked")
	if panel.has_signal("voice_note_clicked"):
		panel.connect("voice_note_clicked", voice_cb)

	# 2. Strict family_boundary_locked=true exclusion check
	var probe_threads: Array[Dictionary] = _build_wechat_probe_threads()
	_try_feed_wechat_threads(panel, probe_threads, true)
	panel.visible = true
	await process_frame
	await process_frame

	var visible_texts_locked: Array[String] = _collect_visible_texts(panel)
	var joined_locked: String = "\n".join(visible_texts_locked)
	_assert_true(joined_locked.find("妈妈") == -1, "WeChatPhonePanel hides unsafe '妈妈' thread when family_boundary_locked=true")
	_assert_true(joined_locked.find("赶紧回家吧") == -1, "WeChatPhonePanel excludes forced-reconciliation text when family_boundary_locked=true")

	if panel.has_method("get_visible_threads"):
		var vt_var: Variant = panel.call("get_visible_threads")
		if vt_var is Array:
			var vt: Array = vt_var as Array
			for item: Variant in vt:
				if item is Dictionary:
					var d: Dictionary = item as Dictionary
					_assert_true(bool(d.get("family_boundary_safe", true)), "get_visible_threads() returns only family_boundary_safe=true when locked")

	# 3. Select safe multi-turn thread (陈阿婆) and verify voice note click + silent 先不回 dignity
	if panel.has_method("select_thread"):
		panel.call("select_thread", "probe_chen_safe")
		await process_frame
	else:
		for btn: Button in _find_buttons(panel):
			if btn.visible and btn.text.find("陈阿婆") >= 0:
				btn.emit_signal("pressed")
				await process_frame
				break

	# Trigger voice note pill via button or method
	var triggered_voice: bool = false
	for btn: Button in _find_buttons(panel):
		if not btn.visible:
			continue
		if btn.text.find("″") >= 0 or btn.text.find("\"") >= 0 or btn.text.find("语音") >= 0 or btn.text.find("蒜") >= 0 or btn.name.to_lower().find("voice") >= 0:
			btn.emit_signal("pressed")
			triggered_voice = true
			await process_frame
			break
	if not triggered_voice and panel.has_method("trigger_voice_note"):
		panel.call("trigger_voice_note", "res://assets/audio/voices/lines/a2_chen_garlic.ogg", "帮我看看这袋蒜，坏了就扔。", 3.66)
		triggered_voice = true
		await process_frame

	_assert_true(triggered_voice, "WeChatPhonePanel exposes an interactive voice note pill/trigger")
	if triggered_voice and panel.has_signal("voice_note_clicked"):
		_assert_true(_voice_signal_count >= 1, "WeChatPhonePanel emits voice_note_clicked on voice pill activation")
		_assert_true(not _voice_signal_last_path.is_empty(), "voice_note_clicked emits non-empty ogg_path")
		_assert_true(_voice_signal_last_duration > 0.0, "voice_note_clicked emits duration > 0")

	# 4. Verify equal-dignity silent choice (先不回 / 扣下手机 / 已读放着)
	var silent_btn: Button = null
	for btn: Button in _find_buttons(panel):
		if not btn.visible:
			continue
		if not _contains_any_substring(btn.text, SILENT_DIGNITY_KEYWORDS).is_empty():
			silent_btn = btn
			break
	_assert_true(silent_btn != null, "WeChatPhonePanel renders equal-dignity silent option (先不回 / 扣下手机)")
	if silent_btn != null:
		_assert_eq(silent_btn.disabled, false, "silent option '先不回' is enabled with equal dignity")
		silent_btn.emit_signal("pressed")
		await process_frame

	# 5. Font scale & reduced_motion checks
	for scale_val: float in [1.0, 1.2, 1.35]:
		if panel.has_method("set_font_scale"):
			panel.call("set_font_scale", scale_val)
		elif panel.has_method("apply_font_scale"):
			panel.call("apply_font_scale", scale_val)
		await process_frame
	if panel.has_method("set_reduced_motion"):
		panel.call("set_reduced_motion", true)
		await process_frame

	# 6. Also verify load_threads_from_disk() loads all landed packs including extra_thread_*.json
	#    while preserving strict family_boundary_locked=true exclusion!
	if panel.has_method("load_threads_from_disk"):
		var disk_loaded: int = int(panel.call("load_threads_from_disk", PHONE_DATA_DIR))
		await process_frame
		_assert_true(disk_loaded >= 14, "WeChatPhonePanel.load_threads_from_disk() loads landed safe+extra threads (got %d)" % disk_loaded)
		if panel.has_method("get_visible_contact_names"):
			var names_var: Variant = panel.call("get_visible_contact_names")
			if names_var is PackedStringArray:
				var names_psa: PackedStringArray = names_var as PackedStringArray
				_assert_true(not names_psa.has("妈妈"), "disk-loaded locked WeChatPhonePanel excludes '妈妈'")

	if panel.has_signal("voice_note_clicked") and panel.is_connected("voice_note_clicked", voice_cb):
		panel.disconnect("voice_note_clicked", voice_cb)

	_dispose_viewport_host(host, panel)
	await process_frame
	await process_frame
	return true


# ---------------------------------------------------------------------------
# Case 5: Runtime verification of LateNightRadioPanel (auto-discovered)
# ---------------------------------------------------------------------------
func test_late_night_radio_panel_runtime_four_stations_and_captions() -> bool:
	var landed: bool = FileAccess.file_exists(RADIO_PANEL_SCRIPT_PATH)
	_data_census["radio_panel_landed"] = landed
	if not landed:
		_record_pending("LateNightRadioPanel script not yet landed: %s" % RADIO_PANEL_SCRIPT_PATH)
		return true

	var res: Resource = ResourceLoader.load(RADIO_PANEL_SCRIPT_PATH)
	_assert_true(res is GDScript, "LateNightRadioPanel loads cleanly as GDScript")
	if not (res is GDScript):
		return true

	var script: GDScript = res as GDScript
	var inst: Variant = script.new()
	_assert_true(inst is Control, "LateNightRadioPanel instantiates as Control")
	if not (inst is Control):
		return true

	var panel: Control = inst as Control
	var host: Dictionary = _create_viewport_host(Vector2i(1280, 720))
	var mount: Control = host["mount"] as Control
	mount.add_child(panel)
	await process_frame

	_assert_true(panel.has_signal("segment_playback_requested"), "LateNightRadioPanel declares signal segment_playback_requested")
	_assert_true(panel.has_signal("radio_closed"), "LateNightRadioPanel declares signal radio_closed")

	_radio_play_count = 0
	_radio_play_last_path = ""
	_radio_play_last_caption = ""
	_radio_play_last_station = ""
	_radio_closed_count = 0

	var play_cb: Callable = Callable(self, "_on_radio_segment_requested")
	var close_cb: Callable = Callable(self, "_on_radio_closed")
	if panel.has_signal("segment_playback_requested"):
		panel.connect("segment_playback_requested", play_cb)
	if panel.has_signal("radio_closed"):
		panel.connect("radio_closed", close_cb)

	var channels: Array[Dictionary] = _build_radio_probe_channels()
	if panel.has_method("set_channels"):
		panel.call("set_channels", channels)
	elif panel.has_method("load_channels"):
		panel.call("load_channels", channels)
	elif panel.has_method("set_stations"):
		panel.call("set_stations", channels)
	elif panel.has_method("open_radio"):
		if _get_method_arg_count(panel, "open_radio") >= 1:
			panel.call("open_radio", channels)
		else:
			panel.call("open_radio")
	panel.visible = true
	await process_frame

	# Tune across all 4 stations (88.6 / 93.4 / 98.2 / 103.8)
	var tuned_stations: int = 0
	for s_idx: int in range(channels.size()):
		var ch_dict: Dictionary = channels[s_idx]
		var freq: float = float(ch_dict.get("frequency_mhz", 93.4))
		var cid: String = String(ch_dict.get("channel_id", ""))
		if panel.has_method("select_station"):
			panel.call("select_station", s_idx)
			tuned_stations += 1
		elif panel.has_method("tune_to_station"):
			panel.call("tune_to_station", cid)
			tuned_stations += 1
		elif panel.has_method("tune_frequency"):
			panel.call("tune_frequency", freq)
			tuned_stations += 1
		elif panel.has_method("set_frequency"):
			panel.call("set_frequency", freq)
			tuned_stations += 1
		else:
			# Try driving a Range (HSlider/Slider) tuning dial directly
			for r_node: Node in panel.find_children("*", "Range", true, false):
				if r_node is Range:
					var dial: Range = r_node as Range
					dial.value = freq if dial.max_value >= 80.0 else float(s_idx)
					tuned_stations += 1
					break
		await process_frame

	_assert_true(tuned_stations == 4, "LateNightRadioPanel tunes across all 4 stations (tuned=%d)" % tuned_stations)

	# Trigger playback / next segment
	if panel.has_method("play_current_segment"):
		panel.call("play_current_segment")
		await process_frame
	elif panel.has_method("next_segment"):
		panel.call("next_segment")
		await process_frame
	else:
		for btn: Button in _find_buttons(panel):
			if btn.visible and (btn.text.find("播放") >= 0 or btn.text.find("下一段") >= 0 or btn.text.find("换段") >= 0 or btn.text.find("收听") >= 0):
				btn.emit_signal("pressed")
				await process_frame
				break

	if panel.has_signal("segment_playback_requested"):
		_assert_true(_radio_play_count >= 1, "LateNightRadioPanel emits segment_playback_requested")
		if _radio_play_count >= 1:
			_assert_true(not _radio_play_last_caption.is_empty() and _radio_play_last_caption.length() <= 22, "radio caption len in 1..22 (got len=%d)" % _radio_play_last_caption.length())
			_assert_eq(_contains_any_substring(_radio_play_last_caption, BANNED_LEGACY_SUBSTRINGS), "", "radio caption has zero legacy word-card text")

	# Font scale & reduced_motion checks
	for scale_val: float in [1.0, 1.2, 1.35]:
		if panel.has_method("set_font_scale"):
			panel.call("set_font_scale", scale_val)
		elif panel.has_method("apply_font_scale"):
			panel.call("apply_font_scale", scale_val)
		await process_frame
	if panel.has_method("set_reduced_motion"):
		panel.call("set_reduced_motion", true)
		await process_frame

	# 6. Also verify load_channels_from_directory() loads all landed FM stations (6+ channels + specials)
	if panel.has_method("load_channels_from_directory"):
		var dir_loaded: int = int(panel.call("load_channels_from_directory", RADIO_DATA_DIR))
		await process_frame
		_assert_true(dir_loaded >= 4, "LateNightRadioPanel.load_channels_from_directory() loads >= 4 stations (got %d)" % dir_loaded)
		if panel.has_method("get_station_count"):
			var sc: int = int(panel.call("get_station_count"))
			_assert_true(sc >= 4, "LateNightRadioPanel reports >= 4 stations after directory load (got %d)" % sc)

	if panel.has_signal("segment_playback_requested") and panel.is_connected("segment_playback_requested", play_cb):
		panel.disconnect("segment_playback_requested", play_cb)
	if panel.has_signal("radio_closed") and panel.is_connected("radio_closed", close_cb):
		panel.disconnect("radio_closed", close_cb)

	_dispose_viewport_host(host, panel)
	await process_frame
	await process_frame
	return true


# ---------------------------------------------------------------------------
# Case 6: Zero orphan nodes & clean shutdown
# ---------------------------------------------------------------------------
func test_zero_orphan_nodes_and_clean_shutdown() -> bool:
	await process_frame
	await process_frame
	await process_frame
	var orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_assert_eq(orphans, 0, "zero orphan nodes before quit()")
	return true
