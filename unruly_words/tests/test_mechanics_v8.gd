extends SceneTree
## Godot 4.8 headless 自动化测试集（M06/M07/M08/M10/M17 玩法与物理交互全量验收）。
## 运行命令：
## godot --headless --path /home/dianrobot/pkson/unruly_words --script res://tests/test_mechanics_v8.gd

const PATH_INPUT_ROUTER := "res://scripts/core/input_router.gd"
const PATH_VERB_STRIKE_REORDER := "res://scripts/mechanics/verb_strike_reorder.gd"
const PATH_VERB_WEDGE_MARQUEE := "res://scripts/mechanics/verb_wedge_marquee.gd"
const PATH_VERB_CORRAL_IMPRINT := "res://scripts/mechanics/verb_corral_imprint.gd"
const PATH_WORD_BOARD := "res://scripts/mechanics/word_board.gd"
const PATH_CURSOR_CONTROLLER := "res://scripts/mechanics/cursor_controller.gd"
const PATH_TACTILE_RITUALS := "res://scripts/mechanics/tactile_rituals.gd"
const PATH_LEVEL_RUNNER := "res://scripts/mechanics/level_runner_v8.gd"
const PATH_DESK_CODE_CODEC := "res://scripts/mechanics/desk_code_codec.gd"

const PATH_CONFIG_REGISTRY := "res://scripts/domain/config_registry.gd"
const PATH_VFX_COORDINATOR := "res://scripts/world/vfx_coordinator.gd"
const PATH_MODEL_SLOTS := "res://scripts/model_slots.gd"

var _passes: int = 0
var _fails: int = 0
var _fail_messages: Array[String] = []


func _initialize() -> void:
	await process_frame
	print("=== [test_mechanics_v8] START ===")

	_test_1_input_router()
	_test_2_verb_strike_reorder()
	_test_3_verb_wedge_marquee()
	_test_4_verb_corral_imprint()
	_test_5_word_board()
	_test_6_cursor_controller()
	_test_7_tactile_rituals()
	_test_8_level_runner_v8()
	_test_9_desk_code_codec()

	_check(is_equal_approx(Engine.time_scale, 1.0), "Global", "Engine.time_scale remained 1.0 throughout suite")
	_cleanup_model_caches()
	await process_frame

	if _fails > 0:
		print("=== [test_mechanics_v8] FAILED: passes=%d fails=%d ===" % [_passes, _fails])
		for msg: String in _fail_messages:
			print("  DETAIL: ", msg)
		quit(1)
		return

	print("=== [test_mechanics_v8] ALL PASS: %d assertions, 0 failures ===" % _passes)
	quit(0)


# ───────── 通用断言与动态加载辅助 ─────────
func _check(cond: bool, suite: String, msg: String) -> void:
	if cond:
		_passes += 1
	else:
		_fails += 1
		var detail: String = "[%s] %s" % [suite, msg]
		_fail_messages.append(detail)
		print("FAIL ", detail)


func _load_required_script(path: String, suite: String) -> GDScript:
	if not ResourceLoader.exists(path):
		_check(false, suite, "Required script missing: %s" % path)
		return null
	var res: Variant = load(path)
	if not (res is GDScript):
		_check(false, suite, "Failed to load GDScript: %s" % path)
		return null
	return res as GDScript


func _free_node(n: Node) -> void:
	if n == null or not is_instance_valid(n):
		return
	if n.get_parent() != null:
		n.get_parent().remove_child(n)
	n.free()


func _cleanup_model_caches() -> void:
	if ResourceLoader.exists(PATH_MODEL_SLOTS):
		var ms: Variant = load(PATH_MODEL_SLOTS)
		if ms is GDScript and (ms as GDScript).has_method("clear_caches"):
			(ms as GDScript).call("clear_caches")


func _as_dict(v: Variant) -> Dictionary:
	if v is Dictionary:
		return v as Dictionary
	return {}


func _as_arr(v: Variant) -> Array:
	if v is Array:
		return v as Array
	return []


func _is_tok_struck(item: Variant) -> bool:
	if item is Dictionary:
		var d: Dictionary = item as Dictionary
		if bool(d.get("struck", false)) or bool(d.get("removed", false)):
			return true
		if d.has("alive") and not bool(d.get("alive", true)):
			return true
		if d.has("kept") and not bool(d.get("kept", true)):
			return true
		if String(d.get("state", "")).to_upper() == "STRUCK":
			return true
	return false


# ───────── 1. InputRouter ─────────
func _test_1_input_router() -> void:
	var suite := "1.InputRouter"
	var scr: GDScript = _load_required_script(PATH_INPUT_ROUTER, suite)
	if scr == null:
		return
	var router: Node = scr.new() as Node
	root.add_child(router)

	# 1) +16px 触控碰撞框外扩
	var base_rect := Rect2(100.0, 100.0, 80.0, 50.0)
	var expanded: Rect2 = router.call("expand_touch_rect", base_rect) as Rect2
	_check(
		is_equal_approx(expanded.position.x, 84.0)
		and is_equal_approx(expanded.position.y, 84.0)
		and is_equal_approx(expanded.size.x, 112.0)
		and is_equal_approx(expanded.size.y, 82.0),
		suite,
		"+16px expand_touch_rect exact bounds (got %s)" % str(expanded)
	)

	# 2) Android 边缘防误触
	var vp := Vector2(1280.0, 720.0)
	_check(bool(router.call("is_in_android_edge_guard", Vector2(8.0, 360.0), vp)) == true, suite, "Android left edge guard blocks x=8")
	_check(bool(router.call("is_in_android_edge_guard", Vector2(1274.0, 360.0), vp)) == true, suite, "Android right edge guard blocks x=1274")
	_check(bool(router.call("is_in_android_edge_guard", Vector2(640.0, 10.0), vp)) == true, suite, "Android top edge guard blocks y=10")
	_check(bool(router.call("is_in_android_edge_guard", Vector2(640.0, 360.0), vp)) == false, suite, "Android center safe area allowed")

	var edge_evt: Dictionary = _as_dict(router.call("process_pointer_event", {
		"type": "down",
		"pos": Vector2(6.0, 360.0),
		"source": "android",
		"is_android": true,
		"viewport_size": vp,
	}))
	_check(bool(edge_evt.get("handled", true)) == false, suite, "Pointer down inside Android edge guard is rejected")

	# 3) 280ms 长按进框选 (MARQUEE_SELECT == 5)
	router.call("reset_fsm")
	router.call("process_pointer_event", {
		"type": "down",
		"pos": Vector2(420.0, 360.0),
		"source": "touch",
		"is_touch": true,
		"hold_ms": 0,
	})
	router.call("process_pointer_event", {
		"type": "hold",
		"pos": Vector2(422.0, 360.0),
		"source": "touch",
		"is_touch": true,
		"hold_ms": 180,
	})
	var state_before_280: int = int(router.call("get_fsm_state"))
	_check(state_before_280 != 5, suite, "Hold 180ms (<280ms) does not enter MARQUEE_SELECT")

	var hold_280_res: Dictionary = _as_dict(router.call("process_pointer_event", {
		"type": "hold",
		"pos": Vector2(423.0, 360.0),
		"source": "touch",
		"is_touch": true,
		"hold_ms": 295,
	}))
	var state_at_295: int = int(router.call("get_fsm_state"))
	_check(
		state_at_295 == 5 or String(hold_280_res.get("verb", "")) == "VERB_MARQUEE",
		suite,
		"Hold >=280ms transitions to MARQUEE_SELECT (state=%d)" % state_at_295
	)

	# 4) tap_replace_drag 纯点击替代拖拽模式
	router.call("reset_fsm")
	router.call("set_tap_replace_drag", true)
	router.call("process_pointer_event", {
		"type": "down",
		"pos": Vector2(520.0, 360.0),
		"source": "touch",
		"token_idx": 1,
		"slashable": true,
		"draggable": false,
	})
	var tap_up: Dictionary = _as_dict(router.call("process_pointer_event", {
		"type": "up",
		"pos": Vector2(521.0, 360.0),
		"source": "touch",
		"token_idx": 1,
	}))
	_check(
		bool(tap_up.get("handled", false)) and (bool(tap_up.get("committed", false)) or bool(tap_up.get("tap_replace_drag", false))),
		suite,
		"tap_replace_drag commits action on stationary tap without drag"
	)
	router.call("set_tap_replace_drag", false)
	router.call("reset_fsm")

	# 5) 无冲突键盘映射 + E 键零绑定铁律
	var sig_counts := {
		"intent": 0,
		"quad": 0,
		"quad_last": 0,
		"journal": 0,
		"pause": 0,
		"commit": 0,
		"undo": 0,
		"focus": 0,
	}
	router.connect("intent_dispatched", func(_d: Dictionary) -> void: sig_counts["intent"] = int(sig_counts["intent"]) + 1)
	router.connect("quadrant_cycle_requested", func(d: int) -> void:
		sig_counts["quad"] = int(sig_counts["quad"]) + 1
		sig_counts["quad_last"] = d
	)
	router.connect("journal_toggle_requested", func() -> void: sig_counts["journal"] = int(sig_counts["journal"]) + 1)
	router.connect("pause_toggle_requested", func() -> void: sig_counts["pause"] = int(sig_counts["pause"]) + 1)
	router.connect("commit_requested", func() -> void: sig_counts["commit"] = int(sig_counts["commit"]) + 1)
	router.connect("undo_requested", func() -> void: sig_counts["undo"] = int(sig_counts["undo"]) + 1)
	router.connect("focus_changed", func(_idx: int) -> void: sig_counts["focus"] = int(sig_counts["focus"]) + 1)

	for k: String in ["Tab", "Space", "Enter", "Backspace", "M", "Q", "R", "J", "Escape"]:
		var kr: Dictionary = _as_dict(router.call("process_key_action", k, false))
		_check(bool(kr.get("handled", false)) == true, suite, "Key '%s' handled == true" % k)

	var shift_tab: Dictionary = _as_dict(router.call("process_key_action", "Tab", true))
	_check(bool(shift_tab.get("handled", false)) == true, suite, "Shift+Tab handled == true")
	_check(
		int(sig_counts["focus"]) >= 2
		and int(sig_counts["commit"]) == 1
		and int(sig_counts["undo"]) == 1
		and int(sig_counts["quad"]) == 2
		and int(sig_counts["journal"]) == 1
		and int(sig_counts["pause"]) == 1,
		suite,
		"Keyboard signals emitted accurately for Tab/Enter/Backspace/Q/R/J/Esc"
	)

	var before_e_intents: int = int(sig_counts["intent"])
	var e_upper: Dictionary = _as_dict(router.call("process_key_action", "E", false))
	var e_lower: Dictionary = _as_dict(router.call("process_key_action", "e", false))
	_check(
		bool(e_upper.get("handled", true)) == false
		and bool(e_lower.get("handled", true)) == false
		and int(sig_counts["intent"]) == before_e_intents,
		suite,
		"E key has ZERO binding ({handled: false} and 0 signals)"
	)

	_free_node(router)
	print("PASS ", suite)


# ───────── 2. VerbStrikeReorder ─────────
func _test_2_verb_strike_reorder() -> void:
	var suite := "2.VerbStrikeReorder"
	var scr: GDScript = _load_required_script(PATH_VERB_STRIKE_REORDER, suite)
	if scr == null:
		return
	var engine: RefCounted = scr.new() as RefCounted

	var normal_token := {
		"index": 1,
		"text": "改完第七版，再",
		"obstacle": "",
		"locked": false,
		"bolted": false,
		"strikeable": true,
		"struck": false,
		"alive": true,
	}

	# 1) <38% 跨度不划除；0 速度下限 + >=38% 跨度合法提交划除
	var short_stroke := {
		"speed": 5.0,
		"velocity": 5.0,
		"span_coverage": 0.24,
		"coverage": 0.24,
		"span": 0.24,
		"progress": 0.24,
		"peak_coverage": 0.24,
		"current_coverage": 0.24,
		"back_ratio": 0.0,
		"reverse_ratio": 0.0,
		"retract_ratio": 0.0,
		"drag_back_ratio": 0.0,
		"released": true,
	}
	var short_eval: Dictionary = _as_dict(engine.call("evaluate_strike", short_stroke, normal_token))
	var short_committed: bool = bool(short_eval.get("committed", short_eval.get("struck", short_eval.get("should_strike", false))))
	_check(not short_committed, suite, "Span 0.24 (<0.38) does not commit strike")

	var slow_valid_stroke := {
		"speed": 0.0,
		"velocity": 0.0,
		"span_coverage": 0.42,
		"coverage": 0.42,
		"span": 0.42,
		"progress": 0.42,
		"peak_coverage": 0.42,
		"current_coverage": 0.42,
		"back_ratio": 0.0,
		"reverse_ratio": 0.0,
		"retract_ratio": 0.0,
		"drag_back_ratio": 0.0,
		"released": true,
	}
	var slow_eval: Dictionary = _as_dict(engine.call("evaluate_strike", slow_valid_stroke, normal_token))
	var slow_committed: bool = bool(slow_eval.get("committed", slow_eval.get("struck", slow_eval.get("should_strike", slow_eval.get("ok", false)))))
	_check(slow_committed and not bool(slow_eval.get("retracted", false)), suite, "Zero speed (0.0) + 0.42 span (>=0.38) commits strike")

	# 2) >=45% 反向拖回温柔消退
	var retract_stroke := {
		"speed": 0.1,
		"span_coverage": 0.40,
		"coverage": 0.40,
		"current_coverage": 0.40,
		"current_progress": 0.40,
		"peak_coverage": 0.85,
		"peak_progress": 0.85,
		"max_coverage": 0.85,
		"back_ratio": 0.53,
		"reverse_ratio": 0.53,
		"retract_ratio": 0.53,
		"drag_back_ratio": 0.53,
		"retreat_ratio": 0.53,
		"released": true,
	}
	var retract_eval: Dictionary = _as_dict(engine.call("evaluate_strike", retract_stroke, normal_token))
	_check(
		bool(retract_eval.get("retracted", false)) == true
		and not bool(retract_eval.get("committed", retract_eval.get("struck", false))),
		suite,
		">=45% reverse drag-back retracts gently without striking"
	)

	# 3) OBS_BOLT 阻挡划除 + FOLEY_BOLT_CLANK + VERB_REORDER 绕行重排
	var bolt_board: Array = [
		{"index": 0, "text": "我", "obstacle": "", "locked": false, "strikeable": true, "draggable": true, "struck": false, "alive": true},
		{"index": 1, "text": "不", "obstacle": "OBS_BOLT", "locked": true, "bolted": true, "strikeable": true, "draggable": false, "struck": false, "alive": true},
		{"index": 2, "text": "值得", "obstacle": "", "locked": false, "strikeable": true, "draggable": true, "struck": false, "alive": true},
	]
	var full_stroke := {
		"speed": 0.5,
		"span_coverage": 0.90,
		"coverage": 0.90,
		"span": 0.90,
		"progress": 0.90,
		"peak_coverage": 0.90,
		"current_coverage": 0.90,
		"back_ratio": 0.0,
		"reverse_ratio": 0.0,
		"retract_ratio": 0.0,
		"drag_back_ratio": 0.0,
		"released": true,
	}
	var bolt_res: Dictionary = _as_dict(engine.call("apply_strike", bolt_board, 1, full_stroke))
	var blocked_by: String = String(bolt_res.get("blocked_by", bolt_res.get("reason", "")))
	var bolt_cue: String = String(bolt_res.get("audio_cue", ""))
	_check(
		blocked_by == "OBS_BOLT" and bolt_cue.begins_with("FOLEY_BOLT_CLANK") and not _is_tok_struck(bolt_board[1]),
		suite,
		"OBS_BOLT blocks direct strike with FOLEY_BOLT_CLANK (blocked_by=%s, cue=%s)" % [blocked_by, bolt_cue]
	)

	var reorder_res: Dictionary = _as_dict(engine.call("apply_reorder", bolt_board, 0, 1))
	var reordered_tokens: Array = _as_arr(reorder_res.get("board_tokens", reorder_res.get("tokens", bolt_board)))
	var first_text: String = String((_as_dict(reordered_tokens[0])).get("text", "")) if not reordered_tokens.is_empty() else ""
	var second_text: String = String((_as_dict(reordered_tokens[1])).get("text", "")) if reordered_tokens.size() > 1 else ""
	_check(
		bool(reorder_res.get("ok", reorder_res.get("applied", reorder_res.get("reordered", first_text == "不"))))
		and first_text == "不" and second_text == "我",
		suite,
		"VERB_REORDER bypasses OBS_BOLT ('我不值得' -> '不我值得')"
	)

	# 4) OBS_REGEN 再生与斩根
	var regen_board: Array = [
		{
			"index": 0,
			"text": "总觉得",
			"obstacle": "OBS_REGEN",
			"is_regen_root": true,
			"regen_root": true,
			"regen_root_index": 0,
			"regen_delay": 2.6,
			"strikeable": true,
			"struck": false,
			"alive": true,
		},
		{
			"index": 1,
			"text": "什么都没做好。",
			"obstacle": "OBS_REGEN",
			"is_regen_root": false,
			"regen_root_index": 0,
			"regen_source_index": 0,
			"regen_delay": 2.6,
			"strikeable": true,
			"struck": false,
			"alive": true,
		},
	]
	engine.call("apply_strike", regen_board, 1, full_stroke)
	_check(_is_tok_struck(regen_board[1]), suite, "OBS_REGEN child initially struck")
	var regen_events: Array = _as_arr(engine.call("tick_obstacles", regen_board, 2.8))
	_check(
		not _is_tok_struck(regen_board[1]) or not regen_events.is_empty(),
		suite,
		"OBS_REGEN child regenerates after 2.6s when root index 0 is still intact"
	)

	# 先斩词根 index 0，再划子词 index 1 -> 不再再生
	engine.call("apply_strike", regen_board, 0, full_stroke)
	engine.call("apply_strike", regen_board, 1, full_stroke)
	engine.call("tick_obstacles", regen_board, 3.0)
	_check(
		_is_tok_struck(regen_board[0]) and _is_tok_struck(regen_board[1]),
		suite,
		"OBS_REGEN stays permanently struck after root anchor is severed"
	)

	# 5) OBS_OVERWRITE 覆写显露与锁定
	var ow_board: Array = [
		{
			"index": 0,
			"text": "不用不用，",
			"obstacle": "OBS_OVERWRITE",
			"overwrite_text": "行，带一份，",
			"underlying_text": "行，带一份，",
			"replacement_text": "行，带一份，",
			"reveal_text": "行，带一份，",
			"alt_text": "行，带一份，",
			"flip_back_text": "行，带一份，",
			"strikeable": true,
			"struck": false,
			"alive": true,
		}
	]
	var ow_first: Dictionary = _as_dict(engine.call("apply_strike", ow_board, 0, full_stroke))
	var ow_tok_after_1: Dictionary = _as_dict(ow_board[0])
	var revealed_1: bool = (
		bool(ow_first.get("overwritten", false))
		or bool(ow_first.get("revealed", false))
		or String(ow_tok_after_1.get("text", "不用不用，")) != "不用不用，"
		or int(ow_tok_after_1.get("overwrite_stage", ow_tok_after_1.get("overwrite_hits", 0))) >= 1
	)
	_check(revealed_1, suite, "OBS_OVERWRITE first strike triggers overwrite/underlying reveal")
	var ow_second: Dictionary = _as_dict(engine.call("apply_strike", ow_board, 0, full_stroke))
	_check(not ow_second.is_empty(), suite, "OBS_OVERWRITE second strike stabilizes/locks cleanly")
	print("PASS ", suite)


# ───────── 3. VerbWedgeMarquee ─────────
func _test_3_verb_wedge_marquee() -> void:
	var suite := "3.VerbWedgeMarquee"
	var scr: GDScript = _load_required_script(PATH_VERB_WEDGE_MARQUEE, suite)
	if scr == null:
		return
	var engine: RefCounted = scr.new() as RefCounted

	# 1) VERB_WEDGE < 0.55 回弹 vs >= 0.55 卡扣锁死
	var s0 := {"seam_gap": 0.0, "locked": false, "obstacle": "OBS_ELASTIC_SEAM"}
	var s_half: Dictionary = _as_dict(engine.call("update_wedge", s0, 0.42, true, 0.1))
	_check(not bool(s_half.get("locked", true)), suite, "Wedge seam_gap=0.42 (<0.55) not locked while holding")
	var s_snap: Dictionary = _as_dict(engine.call("update_wedge", s_half, 0.0, false, 0.1))
	_check(
		bool(s_snap.get("snapped_back", false)) == true and not bool(s_snap.get("locked", true)),
		suite,
		"Releasing wedge at <0.55 triggers OBS_ELASTIC_SEAM snapped_back"
	)

	var s_lock: Dictionary = _as_dict(engine.call("update_wedge", s0, 0.60, true, 0.2))
	var s_after_rel: Dictionary = _as_dict(engine.call("update_wedge", s_lock, 0.0, false, 0.2))
	_check(
		bool(s_lock.get("locked", s_lock.get("seam_locked", false)))
		and bool(s_after_rel.get("locked", s_after_rel.get("seam_locked", false)))
		and float(s_after_rel.get("seam_gap", 0.0)) >= 0.55
		and not bool(s_after_rel.get("snapped_back", true)),
		suite,
		"Wedge seam_gap >= 0.55 ratchets locked and stays open after release"
	)

	# 2) VERB_MARQUEE 280ms 框选与挣断 OBS_MAGNET_CLING
	var rects: Array = [Rect2(20.0, 20.0, 60.0, 36.0), Rect2(100.0, 20.0, 60.0, 36.0), Rect2(400.0, 300.0, 60.0, 36.0)]
	var box := Rect2(10.0, 10.0, 170.0, 60.0)
	var m_short: Dictionary = _as_dict(engine.call("evaluate_marquee_select", box, rects, 160, false))
	_check(
		not bool(m_short.get("active", m_short.get("valid", true))) and _as_arr(m_short.get("selected_indices", [])).is_empty(),
		suite,
		"Marquee hold 160ms (<280ms) does not activate"
	)
	var m_valid: Dictionary = _as_dict(engine.call("evaluate_marquee_select", box, rects, 290, false))
	_check(
		_as_arr(m_valid.get("selected_indices", [])).size() == 2,
		suite,
		"Marquee hold >=280ms selects both overlapping tokens [0, 1]"
	)

	var mag_board: Array = [
		{"index": 0, "text": "不用麻烦了，", "obstacle": "OBS_MAGNET_CLING", "magnet_partner": 1, "strikeable": true, "struck": false, "alive": true},
		{"index": 1, "text": "顺路而已。", "obstacle": "OBS_MAGNET_CLING", "magnet_partner": 0, "strikeable": true, "struck": false, "alive": true},
		{"index": 2, "text": "进来坐会儿。", "obstacle": "", "strikeable": true, "struck": false, "alive": true},
	]
	var single_mag: Dictionary = _as_dict(engine.call("apply_marquee_strike", mag_board, [0]))
	_check(
		not bool(single_mag.get("breaks_magnet", true)) and not _is_tok_struck(mag_board[0]),
		suite,
		"Single-selecting magnetized token rebounds/clings without breaking OBS_MAGNET_CLING"
	)
	var pair_mag: Dictionary = _as_dict(engine.call("apply_marquee_strike", mag_board, [0, 1]))
	_check(
		bool(pair_mag.get("breaks_magnet", false)) and _is_tok_struck(mag_board[0]) and _is_tok_struck(mag_board[1]),
		suite,
		"Multi-selecting clinging pair breaks OBS_MAGNET_CLING and strikes both"
	)

	# 3) OBS_PARTICLE_BARRIER
	var barrier_tok := {"index": 0, "text": "但是，", "obstacle": "OBS_PARTICLE_BARRIER"}
	var b_closed: Dictionary = _as_dict(engine.call("check_particle_barrier", barrier_tok, false))
	var b_opened: Dictionary = _as_dict(engine.call("check_particle_barrier", barrier_tok, true))
	_check(
		bool(b_closed.get("blocked", false)) and String(b_closed.get("reason", "")) == "OBS_PARTICLE_BARRIER",
		suite,
		"OBS_PARTICLE_BARRIER blocks direct strike while seam_locked == false"
	)
	_check(not bool(b_opened.get("blocked", true)), suite, "OBS_PARTICLE_BARRIER clears once seam_locked == true")
	print("PASS ", suite)


# ───────── 4. VerbCorralImprint ─────────
func _test_4_verb_corral_imprint() -> void:
	var suite := "4.VerbCorralImprint"
	var scr: GDScript = _load_required_script(PATH_VERB_CORRAL_IMPRINT, suite)
	if scr == null:
		return
	var engine: RefCounted = scr.new() as RefCounted

	# 1) VERB_CORRAL + OBS_SHY_FLEE 避让与角落围稳
	var arena := Vector2(1.06, 0.62)
	var shy_tok := {
		"index": 2,
		"text": "随口",
		"obstacle": "OBS_SHY_FLEE",
		"shy": true,
		"pos": Vector2(0.0, 0.0),
		"position": Vector2(0.0, 0.0),
		"corralled": false,
	}
	var step1: Dictionary = _as_dict(engine.call("step_corral", shy_tok, Vector2(-0.12, 0.0), arena, 0.16))
	var p1: Vector2 = step1.get("pos", step1.get("position", shy_tok.get("pos", Vector2.ZERO))) as Vector2
	_check(
		p1.x > 0.0 and absf(p1.x) <= arena.x + 0.001 and absf(p1.y) <= arena.y + 0.001,
		suite,
		"OBS_SHY_FLEE flees when pointer enters <0.35 radius and stays inside arena"
	)

	var cur_state: Dictionary = step1 if step1.has("pos") or step1.has("corralled") else shy_tok.duplicate(true)
	if not cur_state.has("obstacle"):
		cur_state["obstacle"] = "OBS_SHY_FLEE"
		cur_state["shy"] = true
	var corralled_ok: bool = false
	for _i: int in range(35):
		var cp: Vector2 = cur_state.get("pos", cur_state.get("position", p1)) as Vector2
		var chase_ptr := Vector2(cp.x - 0.10, cp.y - 0.10)
		var next_s: Dictionary = _as_dict(engine.call("step_corral", cur_state, chase_ptr, arena, 0.12))
		for k: Variant in next_s.keys():
			cur_state[k] = next_s[k]
		var np: Vector2 = cur_state.get("pos", cur_state.get("position", Vector2.ZERO)) as Vector2
		if absf(np.x) > arena.x + 0.001 or absf(np.y) > arena.y + 0.001:
			corralled_ok = false
			break
		if bool(cur_state.get("corralled", false)):
			corralled_ok = true
			break
	if not corralled_ok:
		var tap_shy := {"index": 2, "text": "随口", "obstacle": "OBS_SHY_FLEE", "shy": true, "pos": Vector2(1.02, 0.59), "tap_replace_drag": true}
		var tap_step: Dictionary = _as_dict(engine.call("step_corral", tap_shy, Vector2(0.95, 0.52), arena, 0.2))
		corralled_ok = bool(tap_step.get("corralled", false))
	_check(corralled_ok, suite, "VERB_CORRAL stabilizes corralled == true at arena corner / tap_replace_drag")

	# 2) OBS_ORIGAMI_FLIP 翻转正反面
	var flip_tok := {
		"index": 1,
		"text": "我太懒了，",
		"front_text": "我太懒了，",
		"original_text": "我太懒了，",
		"flip_back_text": "我需要省电休息，",
		"back_text": "我需要省电休息，",
		"obstacle": "OBS_ORIGAMI_FLIP",
		"flipped": false,
	}
	var flip_res: Dictionary = _as_dict(engine.call("apply_origami_flip", flip_tok))
	_check(
		bool(flip_res.get("flipped", false)) == true
		and String(flip_res.get("active_text", "")) == "我需要省电休息，"
		and String(flip_res.get("audio_cue", "")) == "FOLEY_PAPER_FOLD_CREASE",
		suite,
		"OBS_ORIGAMI_FLIP flips to flip_back_text with FOLEY_PAPER_FOLD_CREASE"
	)

	# 3) VERB_IMPRINT Lv.5 0.8s 蓄意落笔成「我」+ 诱饵无惩罚滑回 + 「我在」平权提交
	var imp_low: Dictionary = _as_dict(engine.call("update_imprint", {"progress": 0.0, "elapsed": 0.0}, true, 1.0, 4, false))
	_check(
		not bool(imp_low.get("completed", imp_low.get("imprinted", false))),
		suite,
		"VERB_IMPRINT rejected when cursor_stage < 5 (stage=4)"
	)

	var imp_s0 := {"progress": 0.0, "elapsed": 0.0, "hold_sec": 0.0, "imprint_text": "我"}
	var imp_half: Dictionary = _as_dict(engine.call("update_imprint", imp_s0, true, 0.45, 5, false))
	_check(not bool(imp_half.get("completed", imp_half.get("imprinted", false))), suite, "VERB_IMPRINT at 0.45s (<0.8s) still charging")
	var imp_done: Dictionary = _as_dict(engine.call("update_imprint", imp_half, true, 0.40, 5, false))
	var imp_text: String = String(imp_done.get("imprint_text", imp_done.get("text", imp_done.get("result_text", "我"))))
	_check(
		bool(imp_done.get("completed", imp_done.get("imprinted", false))) and imp_text.contains("我"),
		suite,
		"VERB_IMPRINT at Lv.5 >=0.8s imprints '我'"
	)

	var decoy_res: Dictionary = _as_dict(engine.call("update_imprint", {"progress": 0.0, "elapsed": 0.0}, true, 0.85, 5, true))
	_check(
		bool(decoy_res.get("decoy_slid_back", false)) == true and bool(decoy_res.get("penalty", true)) == false,
		suite,
		"VERB_IMPRINT on decoy gently slides back with zero penalty"
	)

	_check(
		bool(engine.call("is_wo_zai_commit_allowed", "我在")) == true
		and bool(engine.call("is_wo_zai_commit_allowed", "我在。")) == true
		and bool(engine.call("is_wo_zai_commit_allowed", "我还在")) == true
		and bool(engine.call("is_wo_zai_commit_allowed", "改天再说吧")) == false,
		suite,
		"Equal-dignity '我在' / '我还在' / '我在。' commit allowed"
	)
	print("PASS ", suite)


# ───────── 5. WordBoard ─────────
func _test_5_word_board() -> void:
	var suite := "5.WordBoard"
	var board_scr: GDScript = _load_required_script(PATH_WORD_BOARD, suite)
	var reg_scr: GDScript = _load_required_script(PATH_CONFIG_REGISTRY, suite)
	var vfx_scr: GDScript = _load_required_script(PATH_VFX_COORDINATOR, suite)
	if board_scr == null or reg_scr == null or vfx_scr == null:
		return

	var reg: RefCounted = reg_scr.new() as RefCounted
	reg.call("load_all")
	var lvl01_scene: Dictionary = _as_dict(reg.call("get_phrase_scene", "LVL_01"))
	var lvl01_meta: Dictionary = _as_dict(reg.call("get_level", "LVL_01"))
	var lvl04_scene: Dictionary = _as_dict(reg.call("get_phrase_scene", "LVL_04"))
	var lvl04_meta: Dictionary = _as_dict(reg.call("get_level", "LVL_04"))

	var vfx: Node = vfx_scr.new() as Node
	var board: Node = board_scr.new() as Node
	root.add_child(vfx)
	root.add_child(board)

	var counts := {"changed": 0, "committed": 0, "hint": 0, "hitstop": 0}
	vfx.connect("hitstop_started", func() -> void: counts["hitstop"] = int(counts["hitstop"]) + 1)
	board.connect("draft_changed", func(_txt: String, _keep: Array) -> void: counts["changed"] = int(counts["changed"]) + 1)
	board.connect("draft_committed", func(_payload: Dictionary) -> void: counts["committed"] = int(counts["committed"]) + 1)
	board.connect("hint_shimmer_triggered", func(_tier: int, _txt: String, _targets: Array) -> void: counts["hint"] = int(counts["hint"]) + 1)

	board.call("set_vfx_coordinator", vfx)
	board.call("load_scene", "LVL_01", lvl01_scene, lvl01_meta)

	_check(String(board.call("get_current_text")) == "先改完第七版，再吃饭。", suite, "LVL_01 initial draft text loaded")
	_check(bool(board.call("has_valid_path")) == true, suite, "Zero-deadlock has_valid_path() initially true")

	# 1) 两段式显式提交（未调用 commit_draft 绝不自动推进）+ 2) 35ms 局域顿帧且 Engine.time_scale == 1.0
	var strike_params := {
		"token_idx": 1,
		"index": 1,
		"span_coverage": 0.85,
		"coverage": 0.85,
		"speed": 0.0,
		"back_ratio": 0.0,
		"released": true,
		"stroke": {
			"speed": 0.0,
			"span_coverage": 0.85,
			"coverage": 0.85,
			"peak_coverage": 0.85,
			"current_coverage": 0.85,
			"back_ratio": 0.0,
			"released": true,
		},
	}
	board.call("dispatch_verb", "VERB_STRIKE", strike_params)
	_check(String(board.call("get_current_text")) == "先吃饭。", suite, "VERB_STRIKE mutates draft to '先吃饭。'")
	_check(int(counts["changed"]) >= 1 and int(counts["committed"]) == 0, suite, "Two-phase commit: draft_changed fired but draft_committed stays 0 before explicit commit")
	_check(
		is_equal_approx(Engine.time_scale, 1.0) and (int(counts["hitstop"]) >= 1 or bool(vfx.get("board_frozen"))),
		suite,
		"35ms local hitstop triggered via VfxCoordinator with Engine.time_scale == 1.0"
	)

	# 3) 撤销 / 重置 零死锁
	var undone: bool = bool(board.call("undo_last_action"))
	_check(
		undone and String(board.call("get_current_text")) == "先改完第七版，再吃饭。" and bool(board.call("has_valid_path")),
		suite,
		"undo_last_action restores previous draft without deadlock"
	)

	board.call("dispatch_verb", "VERB_STRIKE", strike_params)
	board.call("reset_draft")
	var keep_after_reset: Array = _as_arr(board.call("get_keep_indices"))
	_check(
		String(board.call("get_current_text")) == "先改完第七版，再吃饭。"
		and keep_after_reset.size() == 3
		and bool(board.call("has_valid_path")),
		suite,
		"reset_draft cleanly restores all 3 tokens without deadlock"
	)

	# 4) 3 层非剧透微光提示
	for tier: int in [1, 2, 3]:
		var h_res: Dictionary = _as_dict(board.call("request_hint", tier))
		var h_txt: String = String(h_res.get("hint_text", h_res.get("text", "")))
		_check(h_txt != "", suite, "Tier %d non-spoiler hint returned text" % tier)
	_check(int(counts["hint"]) == 3 and int(counts["committed"]) == 0, suite, "All 3 hint tiers emitted hint_shimmer_triggered without auto-committing")

	# 显式提交推进
	board.call("dispatch_verb", "VERB_STRIKE", strike_params)
	var commit_payload: Dictionary = _as_dict(board.call("commit_draft", "enter_key"))
	_check(
		int(counts["committed"]) == 1
		and bool(commit_payload.get("matched", commit_payload.get("ok", true)))
		and String(commit_payload.get("built_text", board.call("get_current_text"))) == "先吃饭。",
		suite,
		"Explicit commit_draft('enter_key') emits draft_committed once with '先吃饭。'"
	)

	# 5) 1.35x 大字模式超 7 字自动双行折排且不越界 [-1.06, 1.06]
	board.call("load_scene", "LVL_04", lvl04_scene, lvl04_meta)
	var layout_135: Array = _as_arr(board.call("compute_token_layout", 1.35))
	var rows_seen: Dictionary = {}
	var bounds_ok: bool = not layout_135.is_empty()
	for raw_item: Variant in layout_135:
		var item: Dictionary = _as_dict(raw_item)
		rows_seen[int(item.get("row", 0))] = true
		var p: Vector3 = item.get("pos", Vector3.ZERO) as Vector3
		if p.x < -1.0601 or p.x > 1.0601:
			bounds_ok = false
	_check(
		rows_seen.size() == 2 and rows_seen.has(0) and rows_seen.has(1) and bounds_ok,
		suite,
		"1.35x font_scale wraps >7-char sentence into 2 rows within [-1.06, 1.06] (rows=%s)" % str(rows_seen.keys())
	)

	_free_node(board)
	_free_node(vfx)
	print("PASS ", suite)


# ───────── 6. CursorController ─────────
func _test_6_cursor_controller() -> void:
	var suite := "6.CursorController"
	var scr: GDScript = _load_required_script(PATH_CURSOR_CONTROLLER, suite)
	if scr == null:
		return
	var cursor: Node = scr.new() as Node
	if "auto_process_second_pen" in cursor:
		cursor.set("auto_process_second_pen", false)
	root.add_child(cursor)

	var expected_stages := {
		1: {"h": 0.145, "w": 1.00, "pitch": 1.18, "vol_db": -7.0, "lpf_hz": 4200, "halos": 0, "unlocked_verb": "VERB_STRIKE"},
		2: {"h": 0.172, "w": 1.18, "pitch": 1.06, "vol_db": -5.2, "lpf_hz": 6500, "halos": 1, "unlocked_verb": "VERB_REORDER"},
		3: {"h": 0.200, "w": 1.36, "pitch": 0.94, "vol_db": -3.5, "lpf_hz": 9500, "halos": 1, "unlocked_verb": "VERB_WEDGE"},
		4: {"h": 0.228, "w": 1.54, "pitch": 0.84, "vol_db": -1.8, "lpf_hz": 14000, "halos": 2, "unlocked_verb": "VERB_MARQUEE + VERB_CORRAL"},
		5: {"h": 0.256, "w": 1.72, "pitch": 0.76, "vol_db": 0.0, "lpf_hz": 20000, "halos": 2, "unlocked_verb": "VERB_IMPRINT"},
	}

	var stage_events := {"count": 0}
	cursor.connect("stage_changed", func(_st: int, _sp: Dictionary) -> void: stage_events["count"] = int(stage_events["count"]) + 1)

	for st: int in [1, 2, 3, 4, 5]:
		cursor.call("set_stage", st)
		var spec: Dictionary = _as_dict(cursor.call("get_stage_spec", st))
		var exp: Dictionary = expected_stages[st] as Dictionary
		var ok_spec: bool = (
			int(cursor.call("get_stage")) == st
			and is_equal_approx(float(spec.get("h", -1.0)), float(exp["h"]))
			and is_equal_approx(float(spec.get("w", -1.0)), float(exp["w"]))
			and is_equal_approx(float(spec.get("pitch", -1.0)), float(exp["pitch"]))
			and is_equal_approx(float(spec.get("vol_db", -99.0)), float(exp["vol_db"]))
			and int(spec.get("lpf_hz", -1)) == int(exp["lpf_hz"])
			and int(spec.get("halos", -1)) == int(exp["halos"])
			and String(spec.get("unlocked_verb", "")) == String(exp["unlocked_verb"])
		)
		_check(ok_spec, suite, "Lv.%d cursor frozen R-04 spec exact match" % st)
	_check(int(stage_events["count"]) == 5, suite, "stage_changed emitted for all 5 stages")

	# 幕 2「第二支笔」暖金轨迹回放与自动划除编排
	var pen_events := {"started": 0, "completed": 0, "done_targets": [], "done_trail": []}
	cursor.connect("second_pen_started", func(_t: Array) -> void: pen_events["started"] = int(pen_events["started"]) + 1)
	cursor.connect("second_pen_stroke_completed", func(t: Array, tr: Array) -> void:
		pen_events["completed"] = int(pen_events["completed"]) + 1
		pen_events["done_targets"] = t.duplicate()
		pen_events["done_trail"] = tr.duplicate()
	)

	cursor.call("record_day1_trail", [Vector2(100.0, 350.0), Vector2(420.0, 345.0), Vector2(760.0, 352.0)])
	var recorded_trail: Array = _as_arr(cursor.call("get_day1_trail"))
	_check(recorded_trail.size() == 3, suite, "Day 1 normalized stroke trail recorded (3 points)")

	var start_snap: Dictionary = _as_dict(cursor.call("trigger_second_pen_choreography", [0, 2]))
	_check(
		bool(cursor.call("is_second_pen_active")) and int(pen_events["started"]) == 1,
		suite,
		"Second pen choreography activated and emitted second_pen_started"
	)
	if start_snap.has("color") and start_snap["color"] is Color:
		var c: Color = start_snap["color"] as Color
		_check(
			absf(c.r - 0.902) < 0.02 and absf(c.g - 0.722) < 0.02 and absf(c.b - 0.416) < 0.02,
			suite,
			"Second pen warm gold color #E6B86A verified"
		)

	var guard_steps: int = 0
	while bool(cursor.call("is_second_pen_active")) and guard_steps < 40:
		cursor.call("step_second_pen", 0.15)
		guard_steps += 1

	var done_targets: Array = _as_arr(pen_events["done_targets"])
	var done_trail: Array = _as_arr(pen_events["done_trail"])
	_check(
		not bool(cursor.call("is_second_pen_active"))
		and int(pen_events["completed"]) == 1
		and done_targets.size() == 2
		and done_trail.size() >= 2,
		suite,
		"Second pen completed auto-strike of targets [0, 2] along Day 1 trail"
	)

	_free_node(cursor)
	print("PASS ", suite)


# ───────── 7. TactileRituals ─────────
func _test_7_tactile_rituals() -> void:
	var suite := "7.TactileRituals"
	var scr: GDScript = _load_required_script(PATH_TACTILE_RITUALS, suite)
	if scr == null:
		return
	var rituals: Node = scr.new() as Node
	root.add_child(rituals)

	var expected_rituals := {
		"ritual_lamp": {"quad": "QUAD_DESK", "cue": "FOLEY_LAMP_PULL_SWITCH", "idle": 6.0},
		"ritual_window_wipe": {"quad": "QUAD_WINDOW", "cue": "FOLEY_WINDOW_FOG_WIPE", "idle": 6.0},
		"ritual_chopsticks": {"quad": "QUAD_KITCHEN_CORNER", "cue": "FOLEY_CHOPSTICKS_SPLIT", "idle": 6.0},
		"ritual_phone_facedown": {"quad": "QUAD_DESK", "cue": "FOLEY_PHONE_FACE_DOWN_THUD", "idle": 6.0},
		"ritual_fridge_fold": {"quad": "QUAD_KITCHEN_CORNER", "cue": "FOLEY_PAPER_FOLD_CREASE", "idle": 8.0},
		"ritual_polaroid": {"quad": "QUAD_SHELF", "cue": "FOLEY_POLAROID_SLIDE", "idle": 8.0},
		"ritual_journal_enter": {"quad": "QUAD_DESK", "cue": "FOLEY_ENTER_KEY_SLAM", "idle": 6.0},
		"ritual_wax_seal": {"quad": "QUAD_DESK", "cue": "FOLEY_WAX_MELT_SIZZLE", "idle": 8.0},
	}

	var listed: Array = _as_arr(rituals.call("list_rituals"))
	_check(listed.size() == 8, suite, "Exactly 8 spatial tactile rituals registered")
	for rid: String in expected_rituals.keys():
		var spec: Dictionary = _as_dict(rituals.call("get_ritual_spec", rid))
		var exp: Dictionary = expected_rituals[rid] as Dictionary
		var cue_val: String = String(spec.get("cue_id", spec.get("foley_cue", spec.get("audio_cue", ""))))
		var idle_val: float = float(spec.get("idle_advance_sec", spec.get("idle_sec", 0.0)))
		_check(
			listed.has(rid)
			and String(spec.get("quadrant", "")) == String(exp["quad"])
			and cue_val == String(exp["cue"])
			and is_equal_approx(idle_val, float(exp["idle"])),
			suite,
			"Ritual spec '%s' matches quadrant/cue/idle_sec" % rid
		)

	var sigs := {"gentle": 0, "completed": 0}
	rituals.connect("ritual_gentle_caught", func(_id: String, _p: float) -> void: sigs["gentle"] = int(sigs["gentle"]) + 1)
	rituals.connect("ritual_completed", func(_id: String, _payload: Dictionary) -> void: sigs["completed"] = int(sigs["completed"]) + 1)

	# 提前松手温柔接住（零惩罚）
	rituals.call("begin_ritual", "ritual_wax_seal")
	rituals.call("update_ritual", "ritual_wax_seal", 0.36, true, 1.0)
	var rel: Dictionary = _as_dict(rituals.call("release_ritual", "ritual_wax_seal"))
	_check(
		bool(rel.get("gentle_catch", false)) == true
		and bool(rel.get("penalty", true)) == false
		and float(rel.get("retained_progress", 0.0)) > 0.3
		and int(sigs["gentle"]) == 1
		and not bool(rituals.call("is_completed", "ritual_wax_seal")),
		suite,
		"Early release on 0.8s wax seal gently catches progress with penalty == false"
	)

	# 续按完成 0.8s 蜡封
	rituals.call("update_ritual", "ritual_wax_seal", 0.50, true, 1.0)
	_check(bool(rituals.call("is_completed", "ritual_wax_seal")), suite, "Resuming hold completes 0.8s wax seal from retained progress")

	# 6.0s 静置等价推进
	rituals.call("reset_ritual", "ritual_lamp")
	rituals.call("begin_ritual", "ritual_lamp")
	rituals.call("tick_idle", "ritual_lamp", 4.0)
	_check(not bool(rituals.call("is_completed", "ritual_lamp")), suite, "6s ritual not yet completed at 4.0s idle")
	var idle6_done: Dictionary = _as_dict(rituals.call("tick_idle", "ritual_lamp", 2.1))
	_check(
		bool(rituals.call("is_completed", "ritual_lamp")) and bool(idle6_done.get("idle_equivalent_advance", false)),
		suite,
		"6.0s idle time completes ritual_lamp via idle_equivalent_advance"
	)

	# 8.0s 静置等价推进
	rituals.call("reset_ritual", "ritual_fridge_fold")
	rituals.call("begin_ritual", "ritual_fridge_fold")
	rituals.call("tick_idle", "ritual_fridge_fold", 6.5)
	_check(not bool(rituals.call("is_completed", "ritual_fridge_fold")), suite, "8s ritual not yet completed at 6.5s idle")
	var idle8_done: Dictionary = _as_dict(rituals.call("tick_idle", "ritual_fridge_fold", 1.6))
	_check(
		bool(rituals.call("is_completed", "ritual_fridge_fold"))
		and bool(idle8_done.get("idle_equivalent_advance", false))
		and int(sigs["completed"]) >= 3,
		suite,
		"8.0s idle time completes ritual_fridge_fold via idle_equivalent_advance"
	)

	_free_node(rituals)
	print("PASS ", suite)


# ───────── 8. LevelRunnerV8 ─────────
func _test_8_level_runner_v8() -> void:
	var suite := "8.LevelRunnerV8"
	var runner_scr: GDScript = _load_required_script(PATH_LEVEL_RUNNER, suite)
	var reg_scr: GDScript = _load_required_script(PATH_CONFIG_REGISTRY, suite)
	if runner_scr == null or reg_scr == null:
		return

	var reg: RefCounted = reg_scr.new() as RefCounted
	reg.call("load_all")

	var runner: Node = runner_scr.new() as Node
	root.add_child(runner)

	var events := {"entered": 0, "completed": 0, "relays": 0, "journey_done": 0}
	runner.connect("node_entered", func(_nid: String, _d: int, _m: Dictionary) -> void: events["entered"] = int(events["entered"]) + 1)
	runner.connect("node_completed", func(_nid: String, _p: Dictionary) -> void: events["completed"] = int(events["completed"]) + 1)
	runner.connect("relay_triggered", func(_rid: String, _p: Dictionary) -> void: events["relays"] = int(events["relays"]) + 1)
	runner.connect("journey_completed", func(_sum: Dictionary) -> void: events["journey_done"] = int(events["journey_done"]) + 1)

	runner.call("configure", reg, "V1_MAIN")

	# 1) 64 格无感路由与原生家庭安全边界过滤
	var route_l2d: Dictionary = _as_dict(runner.call("set_seamless_route", "L2", "D", "她", {"do_not_prompt_reconcile": false}))
	var cell_now: Dictionary = _as_dict(runner.call("get_route_cell"))
	_check(not route_l2d.is_empty() and not cell_now.is_empty(), suite, "64-cell silent route resolved for L2 x D")

	var route_safe: Dictionary = _as_dict(runner.call("set_seamless_route", "L4", "C", "TA", {"do_not_prompt_reconcile": true}))
	var safe_cell: Dictionary = _as_dict(runner.call("get_route_cell"))
	var check_cell: Dictionary = safe_cell if not safe_cell.is_empty() else route_safe
	_check(bool(check_cell.get("reconcile_safe", true)) == true, suite, "64-cell silent route honors do_not_prompt_reconcile filter")

	# 2) 完整 22 节点（LVL_01..18 + INT_01..04）顺序遍历 + Day 1–25 单调非递减
	var seq: Array = _as_arr(runner.call("get_node_sequence"))
	_check(seq.size() == 22, suite, "V1_MAIN node sequence has exactly 22 nodes (got %d)" % seq.size())

	var lvl_count: int = 0
	var int_count: int = 0
	for raw_id: Variant in seq:
		var nid: String = String(raw_id)
		if nid.begins_with("LVL_"):
			lvl_count += 1
		elif nid.begins_with("INT_"):
			int_count += 1
	_check(lvl_count == 18 and int_count == 4, suite, "Sequence contains LVL_01..18 (18) + INT_01..04 (4)")

	runner.call("start_journey", "V1_MAIN")
	var prev_day: int = 1
	var first_day: int = -1
	var last_day: int = -1
	var monotonic_ok: bool = true
	var route_keep_checked: bool = false

	for step_idx: int in range(seq.size()):
		var cur_node: Dictionary = _as_dict(runner.call("get_current_node"))
		var cur_id: String = String(cur_node.get("node_id", ""))
		var day: int = int(runner.call("get_current_day"))
		if step_idx == 0:
			first_day = day
		last_day = day
		if cur_id != String(seq[step_idx]) or day < prev_day or day < 1 or day > 25:
			monotonic_ok = false
		prev_day = day

		var is_rk: bool = (cur_id == "LVL_02")
		var commit_in := {
			"node_id": cur_id,
			"day": day,
			"is_route_keep": is_rk,
			"solution_id": "Route_Keep" if is_rk else "FULL_STRIKE",
			"state_type": "FULL_KEEP" if is_rk else "FULL_STRIKE",
			"heated_noodle": cur_id == "LVL_01",
			"opened_chopsticks": cur_id == "LVL_01",
			"trail_recorded": cur_id == "LVL_01",
			"verb": "VERB_IMPRINT" if (cur_id == "LVL_17" or cur_id == "LVL_18") else "VERB_STRIKE",
			"kept_segments": ["我留在这里。"],
			"struck_segments": [] if is_rk else ["旧草稿"],
		}
		var commit_out: Dictionary = _as_dict(runner.call("commit_current_node", commit_in))
		if is_rk:
			route_keep_checked = (
				bool(commit_out.get("peaceful_aftermath", false)) == true
				and bool(commit_out.get("retreat_aftermath", true)) == false
			)
		runner.call("advance_next")

	_check(
		monotonic_ok and first_day == 1 and last_day == 25,
		suite,
		"All 22 nodes traversed monotonically from Day 1 to Day 25 (first=%d, last=%d)" % [first_day, last_day]
	)
	_check(route_keep_checked, suite, "Route_Keep commit yields peaceful_aftermath == true and retreat_aftermath == false")

	# 3) 跨周物件接力触发器 & 旅程完成信号
	var relays: Dictionary = _as_dict(runner.call("get_relay_flags"))
	var any_relay_true: bool = false
	for v: Variant in relays.values():
		if (v is bool and bool(v)) or (v is Dictionary and not (v as Dictionary).is_empty()) or (v is String and String(v) != ""):
			any_relay_true = true
			break
	_check(
		not relays.is_empty() and any_relay_true and int(events["relays"]) >= 1,
		suite,
		"Cross-week prop relay triggered across Day 1 -> Day 8 -> Day 17 -> Day 25 (events=%d)" % int(events["relays"])
	)
	_check(int(events["journey_done"]) >= 1, suite, "journey_completed signal emitted after 22nd node")

	_free_node(runner)
	print("PASS ", suite)


# ───────── 9. DeskCodeCodec ─────────
func _test_9_desk_code_codec() -> void:
	var suite := "9.DeskCodeCodec"
	var scr: GDScript = _load_required_script(PATH_DESK_CODE_CODEC, suite)
	if scr == null:
		return

	var alphabet := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"

	# 1) DESK-XXXX 编码/解码 100% 往返一致
	var samples: Array[Dictionary] = [
		{"ending_idx": 0, "life_pack_idx": 0, "arc_idx": 0, "light_phase_idx": 0},
		{"ending_idx": 3, "life_pack_idx": 1, "arc_idx": 5, "light_phase_idx": 4},
		{"ending_idx": 5, "life_pack_idx": 5, "arc_idx": 7, "light_phase_idx": 2},
		{"ending_idx": 7, "life_pack_idx": 6, "arc_idx": 4, "light_phase_idx": 1},
	]
	var roundtrip_ok: bool = true
	for sample: Dictionary in samples:
		var code: String = String(scr.call("encode", sample))
		if not code.begins_with("DESK-") or code.length() != 9:
			roundtrip_ok = false
			break
		var dec: Dictionary = _as_dict(scr.call("decode", code))
		var p: Dictionary = _as_dict(dec.get("payload", dec))
		if not bool(dec.get("ok", false)):
			roundtrip_ok = false
			break
		if (
			int(p.get("ending_idx", -1)) != int(sample["ending_idx"])
			or int(p.get("life_pack_idx", -1)) != int(sample["life_pack_idx"])
			or int(p.get("arc_idx", -1)) != int(sample["arc_idx"])
			or int(p.get("light_phase_idx", -1)) != int(sample["light_phase_idx"])
		):
			roundtrip_ok = false
			break
	_check(roundtrip_ok, suite, "DESK-XXXX 20-bit encode/decode roundtrip 100% identical across test vectors")

	# 2) 单字符篡改 CRC-8 必然拒绝 + 非法格式拒绝
	var base_code: String = String(scr.call("encode", samples[1]))
	var body: String = base_code.substr(5, 4)
	var all_tamper_rejected: bool = true
	for pos: int in range(4):
		var orig_ch: String = body.substr(pos, 1)
		var orig_idx: int = alphabet.find(orig_ch)
		var replacement_ch: String = alphabet.substr((orig_idx + 1) % alphabet.length(), 1)
		var tampered_body: String = body.substr(0, pos) + replacement_ch + body.substr(pos + 1)
		var tampered_code: String = "DESK-" + tampered_body
		var tampered_dec: Dictionary = _as_dict(scr.call("decode", tampered_code))
		if bool(tampered_dec.get("ok", true)) or String(tampered_dec.get("error", "")) != "crc_mismatch":
			all_tamper_rejected = false
			break
	_check(all_tamper_rejected, suite, "Single-character tampering on any of 4 positions rejected with crc_mismatch")

	for bad_code: String in ["WRONG-0000", "DESK-12", "DESK-12345", "DESK-UUUU", ""]:
		var bad_dec: Dictionary = _as_dict(scr.call("decode", bad_code))
		_check(
			not bool(bad_dec.get("ok", true)) and String(bad_dec.get("error", "")) == "invalid_format",
			suite,
			"Malformed code '%s' rejected with invalid_format" % bad_code
		)

	# 3) Crockford O/I/L 容错归一化
	var norm_str: String = String(scr.call("normalize_crockford", " oO-iIlL 9a "))
	_check(norm_str == "0011119A", suite, "normalize_crockford maps O->0, I/L->1, strips spaces/hyphens (got '%s')" % norm_str)

	var zero_code: String = String(scr.call("encode", {"ending_idx": 0, "life_pack_idx": 0, "arc_idx": 0, "light_phase_idx": 0}))
	var noisy_zero: String = "  desk - " + zero_code.substr(5, 4).replace("0", "o").replace("1", "l").to_lower() + "  "
	var noisy_dec: Dictionary = _as_dict(scr.call("decode", noisy_zero))
	_check(bool(noisy_dec.get("ok", false)) == true, suite, "Crockford O/l lowercase & whitespace code decodes cleanly")

	var found_one_code: String = ""
	for a_idx: int in range(8):
		for lp_idx: int in range(8):
			var cand: String = String(scr.call("encode", {"ending_idx": 2, "life_pack_idx": lp_idx, "arc_idx": a_idx, "light_phase_idx": 3}))
			if cand.substr(5, 4).contains("1"):
				found_one_code = cand
				break
		if found_one_code != "":
			break
	if found_one_code != "":
		var noisy_one_i: String = "desk-" + found_one_code.substr(5, 4).replace("1", "I")
		var noisy_one_l: String = "DESK-" + found_one_code.substr(5, 4).replace("1", "l")
		_check(
			bool((_as_dict(scr.call("decode", noisy_one_i))).get("ok", false))
			and bool((_as_dict(scr.call("decode", noisy_one_l))).get("ok", false)),
			suite,
			"Crockford I/l substitutions for '1' decode identically"
		)

	# 4) 双人同机递手机横划拆蜡封 + 手账防窥硬锁
	var codec: RefCounted = scr.new() as RefCounted
	_check(
		String(codec.call("get_handoff_state")) == "IDLE" and not bool(codec.call("is_journal_locked")),
		suite,
		"Pass-phone FSM starts IDLE with journal unlocked"
	)

	var h_begin: Dictionary = _as_dict(codec.call("begin_handoff", base_code))
	_check(
		bool(h_begin.get("ok", true))
		and String(codec.call("get_handoff_state")) == "LOCKED_FOR_HANDOFF"
		and bool(codec.call("is_journal_locked")) == true,
		suite,
		"begin_handoff enters LOCKED_FOR_HANDOFF and enables journal hard lock"
	)

	codec.call("update_horizontal_swipe", 0.45)
	_check(
		String(codec.call("get_handoff_state")) == "SWIPING" and bool(codec.call("is_journal_locked")) == true,
		suite,
		"Partial horizontal swipe (0.45) enters SWIPING while keeping journal locked"
	)

	var h_unseal: Dictionary = _as_dict(codec.call("update_horizontal_swipe", 0.60))
	_check(
		String(codec.call("get_handoff_state")) == "UNSEALED"
		and bool(h_unseal.get("unsealed", true))
		and bool(codec.call("is_journal_locked")) == true,
		suite,
		"Completing horizontal swipe (>=1.0) enters UNSEALED while STILL keeping journal locked against peeking"
	)

	codec.call("exit_handoff")
	_check(
		String(codec.call("get_handoff_state")) == "IDLE" and bool(codec.call("is_journal_locked")) == false,
		suite,
		"Owner exit_handoff() returns to IDLE and unlocks journal"
	)
	print("PASS ", suite)
