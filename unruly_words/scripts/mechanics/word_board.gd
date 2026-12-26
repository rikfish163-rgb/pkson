class_name WordBoard
extends Node3D
## 统一 3D 活字物理棋盘控制器（v8.0.6）：
## 装配 VerbStrikeReorder / VerbWedgeMarquee / VerbCorralImprint / TokenAlgebra，
## 强制两段式显式提交、35ms 局域词块顿帧、1.35x 超 7 字双行折排、3 层非剧透微光提示与零死锁撤销/重置。

signal draft_changed(built_text: String, keep_indices: Array)
signal draft_committed(payload: Dictionary)
signal hint_shimmer_triggered(tier: int, hint_text: String, target_indices: Array)

const ARENA_HALF_X: float = 1.06
const ARENA_HALF_Z: float = 0.62
const DESK_TOKEN_Y: float = 0.022
const HITSTOP_DURATION_SEC: float = 0.035
const WRAP_FONT_SCALE_THRESHOLD: float = 1.35
const WRAP_CHAR_THRESHOLD: int = 7

const WEDGE_SEAM_THRESHOLD: float = 0.55
const STRIKE_MIN_SPAN_COVERAGE: float = 0.38
const STRIKE_RETRACT_RATIO: float = 0.45
const IMPRINT_HOLD_SEC: float = 0.8
const IMPRINT_MIN_CURSOR_STAGE: int = 5
const SHY_FLEE_RADIUS: float = 0.35

const PATH_CONFIG_REGISTRY: String = "res://scripts/domain/config_registry.gd"
const PATH_TOKEN_ALGEBRA: String = "res://scripts/domain/token_algebra.gd"
const PATH_VERB_STRIKE_REORDER: String = "res://scripts/mechanics/verb_strike_reorder.gd"
const PATH_VERB_WEDGE_MARQUEE: String = "res://scripts/mechanics/verb_wedge_marquee.gd"
const PATH_VERB_CORRAL_IMPRINT: String = "res://scripts/mechanics/verb_corral_imprint.gd"

const DEFAULT_HINTS: Array[String] = [
	"留意桌面上微微浮动的词块与周边的日常物件。",
	"试着划过或挪换没被钉住的字块，也可以随时撤回上一步。",
	"按此刻舒服的方式改动后按回车确认，或保留原句直接留白。",
]

const WO_ZAI_ACCEPTED_FORMS: Array[String] = [
	"我在",
	"我在。",
	"我还在",
	"我还在。",
]

const NON_MUTATION_INTENTS: Array[String] = [
	"FOCUS_STEP",
	"COMMIT_DRAFT",
	"UNDO_ACTION",
	"MARQUEE_TOGGLE",
	"QUADRANT_CYCLE",
	"JOURNAL_TOGGLE",
	"PAUSE_TOGGLE",
	"TAP_SELECT_SOURCE",
	"POINTER_DOWN",
	"IDLE",
	"CANCELED",
	"INSPECT_EVIDENCE",
	"STRIKE_PREVIEW",
	"REORDER_DRAG",
]

var _node_id: String = ""
var _scene_data: Dictionary = {}
var _level_data: Dictionary = {}
var _initial_tokens: Array[String] = []
var _initial_templates: Array[Dictionary] = []
var _board_tokens: Array[Dictionary] = []

var _ins_pos: int = -1
var _ins_text: String = ""
var _seam_state: Dictionary = {}
var _seam_locked: bool = false
var _imprint_state: Dictionary = {}

var _undo_stack: Array[Dictionary] = []
var _committed: bool = false
var _commit_count: int = 0
var _last_commit_payload: Dictionary = {}

var _font_scale: float = 1.0
var _last_layout: Array[Dictionary] = []
var _active_hint_tier: int = 0
var _shimmer_indices: Array[int] = []
var _hitstop_count: int = 0
var _last_hitstop_sec: float = 0.0
var _emitting_bus_hint: bool = false

var _vfx_coordinator: Node = null
var _tokens_root: Node3D = null
var _token_anchors: Array[Node3D] = []

var _token_algebra_script: GDScript = null
var _config_registry: RefCounted = null
var _strike_reorder: RefCounted = null
var _wedge_marquee: RefCounted = null
var _corral_imprint: RefCounted = null


func _ready() -> void:
	_ensure_visual_root()
	_ensure_helpers()


func _exit_tree() -> void:
	_clear_token_anchors()


func _process(delta: float) -> void:
	if _board_tokens.is_empty() or delta <= 0.0:
		return
	var has_active_timers: bool = false
	for tok: Dictionary in _board_tokens:
		if (
			str(tok.get("obstacle", "")) == "OBS_REGEN"
			or bool(tok.get("regen_pending", false))
			or float(tok.get("regen_timer", 0.0)) > 0.0
			or float(tok.get("overwrite_lock_timer", 0.0)) > 0.0
		):
			has_active_timers = true
			break
	if has_active_timers:
		tick_obstacles(delta)


func set_vfx_coordinator(vfx: Node) -> void:
	_vfx_coordinator = vfx
	_ensure_visual_root()
	if _vfx_coordinator != null and is_instance_valid(_vfx_coordinator) and _vfx_coordinator.has_method("register_freezable"):
		_vfx_coordinator.call("register_freezable", _tokens_root)


func load_scene(node_id: String, scene_data: Dictionary, level_data: Dictionary = {}) -> void:
	_ensure_visual_root()
	_ensure_helpers()

	_node_id = node_id
	_scene_data = scene_data.duplicate(true)
	_level_data = level_data.duplicate(true)

	if _scene_data.is_empty() and _node_id != "":
		var reg: RefCounted = _get_config_registry()
		if reg != null and reg.has_method("get_phrase_scene"):
			var loaded_scene: Variant = reg.call("get_phrase_scene", _node_id)
			if loaded_scene is Dictionary:
				_scene_data = (loaded_scene as Dictionary).duplicate(true)

	if _level_data.is_empty() and _node_id != "":
		var reg2: RefCounted = _get_config_registry()
		if reg2 != null and reg2.has_method("get_level"):
			var loaded_lvl: Variant = reg2.call("get_level", _node_id)
			if loaded_lvl is Dictionary:
				_level_data = (loaded_lvl as Dictionary).duplicate(true)

	_build_initial_templates()
	_committed = false
	_commit_count = 0
	_last_commit_payload = {}
	_active_hint_tier = 0
	_shimmer_indices.clear()
	_restore_from_templates()
	_undo_stack.clear()
	compute_token_layout(_font_scale)
	draft_changed.emit(get_current_text(), get_keep_indices())


func get_current_text() -> String:
	var active_by_orig: Array[String] = _get_texts_by_orig_index()
	var keep: Array[int] = get_keep_indices()
	return _algebra_build(active_by_orig, keep, _ins_pos, _ins_text)


func get_keep_indices() -> Array[int]:
	var out: Array[int] = []
	for tok: Dictionary in _board_tokens:
		if not _is_token_struck(tok):
			out.append(int(tok.get("orig_index", tok.get("index", 0))))
	return out


func dispatch_verb(verb_id: String, params: Dictionary = {}) -> Dictionary:
	_ensure_helpers()

	var intent_tag: String = str(params.get("intent", "")).strip_edges().to_upper()
	if NON_MUTATION_INTENTS.has(intent_tag):
		return {
			"ok": false,
			"applied": false,
			"ignored": true,
			"intent": intent_tag,
			"auto_committed": false,
		}

	var eff_verb: String = verb_id.strip_edges().to_upper()
	if (eff_verb == "" or eff_verb == "VERB_STRIKE") and params.has("verb"):
		var hinted_verb: String = str(params.get("verb", "")).strip_edges().to_upper()
		if hinted_verb != "":
			eff_verb = hinted_verb

	var phase_tag: String = str(params.get("phase", "")).strip_edges().to_lower()
	if (phase_tag == "pointer_down" or phase_tag == "pointer_move") and eff_verb == "VERB_STRIKE":
		return {
			"ok": false,
			"applied": false,
			"ignored": true,
			"phase": phase_tag,
			"auto_committed": false,
		}

	if bool(params.get("flip", false)) or str(params.get("action", "")).to_lower() == "flip":
		eff_verb = "OBS_ORIGAMI_FLIP"

	var result: Dictionary = {}
	match eff_verb:
		"VERB_STRIKE", "STRIKE":
			result = _handle_strike(params)
		"VERB_REORDER", "REORDER":
			result = _handle_reorder(params)
		"VERB_WEDGE", "WEDGE":
			result = _handle_wedge(params)
		"VERB_MARQUEE", "MARQUEE":
			result = _handle_marquee(params)
		"VERB_CORRAL", "CORRAL":
			result = _handle_corral(params)
		"VERB_IMPRINT", "IMPRINT":
			result = _handle_imprint(params)
		"OBS_ORIGAMI_FLIP", "ORIGAMI_FLIP", "VERB_FLIP", "FLIP":
			result = _handle_origami_flip(params)
		"VERB_INSERT", "INSERT", "SET_INSERT":
			result = _handle_insert(params)
		_:
			result = {
				"ok": false,
				"applied": false,
				"verb": eff_verb,
				"error": "unknown_verb",
			}

	# 两段式显式提交红线：任何动词分发仅更新草稿状态，绝不自动过关。
	result["auto_committed"] = false
	result["draft_committed"] = false
	result["built_text"] = get_current_text()
	result["keep_indices"] = get_keep_indices()
	return result


func commit_draft(commit_method: String = "enter_key") -> Dictionary:
	_ensure_helpers()
	var eval_res: Dictionary = _evaluate_current_draft(commit_method)
	var built_text: String = str(eval_res.get("built_text", get_current_text()))
	var blacklist: Array = _get_blacklist()
	var blacklist_hits: Array = _algebra_check_blacklist(built_text, blacklist)
	var is_matched: bool = bool(eval_res.get("matched", false))
	var is_accepted: bool = is_matched and blacklist_hits.is_empty()

	var keep: Array[int] = get_keep_indices()
	var kept_segments: Array[String] = []
	var struck_indices: Array[int] = []
	var struck_segments: Array[String] = []
	for tok: Dictionary in _board_tokens:
		var orig_idx: int = int(tok.get("orig_index", tok.get("index", 0)))
		var seg_text: String = str(tok.get("active_text", tok.get("text", "")))
		if _is_token_struck(tok):
			struck_indices.append(orig_idx)
			struck_segments.append(seg_text)
		else:
			kept_segments.append(seg_text)

	var payload: Dictionary = {
		"ok": is_accepted,
		"committed": is_accepted,
		"matched": is_matched,
		"node_id": _node_id,
		"commit_method": commit_method,
		"built_text": built_text,
		"echo_text": str(eval_res.get("echo_text", built_text)),
		"solution_id": str(eval_res.get("solution_id", "")),
		"state_type": str(eval_res.get("state_type", "")),
		"mode": str(eval_res.get("state_type", "")),
		"is_route_keep": bool(eval_res.get("is_route_keep", false)),
		"is_wo_zai": bool(eval_res.get("is_wo_zai", false)),
		"tag": str(eval_res.get("tag", "")),
		"delivery": str(eval_res.get("delivery", "sent")),
		"keep_indices": keep.duplicate(),
		"kept_segments": kept_segments,
		"struck_indices": struck_indices,
		"struck_segments": struck_segments,
		"insert_pos": _ins_pos,
		"insert_text": _ins_text,
		"blacklist_hits": blacklist_hits,
	}

	if is_accepted:
		_committed = true
		_commit_count += 1
		_last_commit_payload = payload.duplicate(true)
		_trigger_hitstop(HITSTOP_DURATION_SEC)
		draft_committed.emit(payload.duplicate(true))

	return payload


func undo_last_action() -> bool:
	if _undo_stack.is_empty():
		return false
	var prev: Dictionary = _undo_stack.pop_back()
	_restore_state(prev)
	_committed = false
	compute_token_layout(_font_scale)
	draft_changed.emit(get_current_text(), get_keep_indices())
	return true


func reset_draft() -> void:
	_restore_from_templates()
	_undo_stack.clear()
	_committed = false
	compute_token_layout(_font_scale)
	draft_changed.emit(get_current_text(), get_keep_indices())


func compute_token_layout(font_scale: float = 1.0) -> Array[Dictionary]:
	var safe_scale: float = clampf(font_scale, 0.5, 2.5)
	_font_scale = safe_scale

	var layout: Array[Dictionary] = []
	var count: int = _board_tokens.size()
	if count == 0:
		_last_layout = layout
		_sync_token_anchors(layout)
		return layout

	var texts: Array[String] = []
	var total_chars: int = 0
	for i in range(count):
		var t_str: String = str(_board_tokens[i].get("active_text", _board_tokens[i].get("text", "")))
		texts.append(t_str)
		total_chars += t_str.length()

	var use_two_rows: bool = (safe_scale >= WRAP_FONT_SCALE_THRESHOLD) and (total_chars > WRAP_CHAR_THRESHOLD) and (count >= 2)
	var rows: Array = []
	if not use_two_rows:
		var single_row: Array[int] = []
		for i in range(count):
			single_row.append(i)
		rows.append(single_row)
	else:
		var split_idx: int = _choose_balanced_row_split(texts)
		var row0: Array[int] = []
		var row1: Array[int] = []
		for i in range(split_idx):
			row0.append(i)
		for i in range(split_idx, count):
			row1.append(i)
		rows.append(row0)
		rows.append(row1)

	var max_span_x: float = (ARENA_HALF_X - 0.06) * 2.0
	var base_char_w: float = 0.095 * safe_scale
	var pad_w: float = 0.045 * minf(safe_scale, 1.4)
	var base_gap: float = 0.04 * minf(safe_scale, 1.4)
	var row_z_offset: float = clampf(0.14 * safe_scale, 0.12, ARENA_HALF_Z - 0.12)

	for r_idx in range(rows.size()):
		var row_indices: Array = rows[r_idx]
		var r_count: int = row_indices.size()
		if r_count == 0:
			continue

		var widths: Array[float] = []
		var raw_total_w: float = 0.0
		for c_idx in range(r_count):
			var b_idx: int = int(row_indices[c_idx])
			var c_len: int = maxi(1, texts[b_idx].length())
			var w: float = float(c_len) * base_char_w + pad_w
			widths.append(w)
			raw_total_w += w
		raw_total_w += float(maxi(0, r_count - 1)) * base_gap

		var fit_ratio: float = 1.0
		if raw_total_w > max_span_x and raw_total_w > 0.0001:
			fit_ratio = max_span_x / raw_total_w

		var fitted_gap: float = base_gap * fit_ratio
		var fitted_total_w: float = raw_total_w * fit_ratio
		var cursor_x: float = -fitted_total_w * 0.5
		var row_z: float = 0.0
		if rows.size() == 2:
			row_z = -row_z_offset if r_idx == 0 else row_z_offset

		for c_idx in range(r_count):
			var b_idx: int = int(row_indices[c_idx])
			var tok: Dictionary = _board_tokens[b_idx]
			var w: float = widths[c_idx] * fit_ratio
			var half_w: float = minf(w * 0.5, ARENA_HALF_X - 0.01)
			var center_x: float = clampf(cursor_x + w * 0.5, -ARENA_HALF_X + half_w, ARENA_HALF_X - half_w)
			cursor_x += w + fitted_gap

			var pos3: Vector3 = Vector3(center_x, DESK_TOKEN_Y, row_z)
			layout.append({
				"index": b_idx,
				"orig_index": int(tok.get("orig_index", b_idx)),
				"text": texts[b_idx],
				"row": r_idx,
				"col": c_idx,
				"pos": pos3,
				"width": w,
				"struck": _is_token_struck(tok),
			})

	_last_layout = layout
	_sync_token_anchors(layout)
	return layout


func request_hint(tier: int = 1) -> Dictionary:
	var clamped_tier: int = clampi(tier, 1, 3)
	var hints_list: Array[String] = _resolve_hints_list()
	var hint_idx: int = clampi(clamped_tier - 1, 0, hints_list.size() - 1)
	var hint_text: String = hints_list[hint_idx]
	var targets: Array[int] = _compute_hint_targets(clamped_tier)

	_active_hint_tier = clamped_tier
	_shimmer_indices = targets.duplicate()

	var untyped_targets: Array = []
	for t_idx: int in targets:
		untyped_targets.append(t_idx)

	for i in range(_token_anchors.size()):
		if is_instance_valid(_token_anchors[i]):
			_token_anchors[i].set_meta("shimmer", targets.has(i))

	hint_shimmer_triggered.emit(clamped_tier, hint_text, untyped_targets)

	if not _emitting_bus_hint:
		var bus: Node = _get_event_bus()
		if bus != null and bus.has_signal("hint_requested"):
			_emitting_bus_hint = true
			bus.emit_signal("hint_requested", clamped_tier)
			_emitting_bus_hint = false

	return {
		"ok": true,
		"tier": clamped_tier,
		"hint_text": hint_text,
		"text": hint_text,
		"target_indices": untyped_targets.duplicate(),
		"non_spoiler": true,
	}


func has_valid_path() -> bool:
	if _node_id == "" and _initial_tokens.is_empty() and _scene_data.is_empty():
		return false

	var cur_eval: Dictionary = _evaluate_current_draft("check")
	if bool(cur_eval.get("matched", false)):
		return true

	# 随时可 undo_last_action() / reset_draft() 回到干净初态；检查初态或配置中是否存在任意合法解路径。
	var outcomes: Variant = _scene_data.get("solutions", _scene_data.get("valid_outcomes", _scene_data.get("cases", [])))
	if outcomes is Array and not (outcomes as Array).is_empty():
		for raw_item: Variant in outcomes as Array:
			if raw_item is Dictionary:
				var d: Dictionary = raw_item as Dictionary
				var exp_text: String = str(d.get("expected_text", d.get("expected", "")))
				if exp_text != "" or str(d.get("mode", "")) == "FULL_KEEP":
					return true

	var supports_keep: bool = bool(_level_data.get("supports_route_keep", true))
	if supports_keep and (not _initial_tokens.is_empty() or _scene_data.has("silence_outcome") or str(_level_data.get("node_type", "")) == "INTERLUDE"):
		return true

	if not _initial_tokens.is_empty() and not (outcomes is Array and not (outcomes as Array).is_empty()):
		return true

	return false


func get_snapshot() -> Dictionary:
	return {
		"node_id": _node_id,
		"built_text": get_current_text(),
		"current_text": get_current_text(),
		"keep_indices": get_keep_indices(),
		"tokens": _get_display_texts(),
		"board_tokens": _board_tokens.duplicate(true),
		"insert_pos": _ins_pos,
		"insert_text": _ins_text,
		"seam_locked": _seam_locked,
		"seam_gap": float(_seam_state.get("seam_gap", 0.0)),
		"committed": _committed,
		"is_committed": _committed,
		"commit_count": _commit_count,
		"last_commit_payload": _last_commit_payload.duplicate(true),
		"undo_depth": _undo_stack.size(),
		"can_undo": not _undo_stack.is_empty(),
		"font_scale": _font_scale,
		"active_hint_tier": _active_hint_tier,
		"shimmer_indices": _shimmer_indices.duplicate(),
		"has_valid_path": has_valid_path(),
		"hitstop_count": _hitstop_count,
		"last_hitstop_sec": _last_hitstop_sec,
	}


func tick_obstacles(delta: float) -> Array:
	_ensure_helpers()
	if _board_tokens.is_empty() or delta <= 0.0:
		return []

	var prev_keep: Array[int] = get_keep_indices()
	var prev_text: String = get_current_text()
	var events: Array = []

	if _strike_reorder != null and _strike_reorder.has_method("tick_obstacles"):
		var raw_ev: Variant = _strike_reorder.call("tick_obstacles", _board_tokens, delta)
		if raw_ev is Array:
			events = raw_ev as Array
		_sync_board_token_aliases()
	else:
		events = _fallback_tick_obstacles(delta)

	if get_keep_indices() != prev_keep or get_current_text() != prev_text:
		_committed = false
		compute_token_layout(_font_scale)
		draft_changed.emit(get_current_text(), get_keep_indices())

	return events


# --------- 内部动词处理器 ─────────

func _handle_strike(params: Dictionary) -> Dictionary:
	if _board_tokens.is_empty():
		return {"ok": false, "applied": false, "verb": "VERB_STRIKE", "reason": "empty_board"}

	# 支持单笔连划多个词块（indices / target_indices）
	if params.has("indices") and params["indices"] is Array:
		return _handle_multi_strike(params["indices"] as Array, params)
	if params.has("target_indices") and params["target_indices"] is Array:
		return _handle_multi_strike(params["target_indices"] as Array, params)

	var board_idx: int = _resolve_board_index(params)
	if board_idx < 0 or board_idx >= _board_tokens.size():
		return {"ok": false, "applied": false, "verb": "VERB_STRIKE", "reason": "index_out_of_range"}

	var tok: Dictionary = _board_tokens[board_idx]
	var barrier_res: Dictionary = _check_barrier(tok)
	if bool(barrier_res.get("blocked", false)):
		return {
			"ok": false,
			"applied": false,
			"verb": "VERB_STRIKE",
			"blocked": true,
			"blocked_by": "OBS_PARTICLE_BARRIER",
			"reason": "OBS_PARTICLE_BARRIER",
			"audio_cue": str(barrier_res.get("audio_cue", "FOLEY_WOOD_SPRING_BACK")),
		}

	var stroke: Dictionary = _extract_stroke_dict(params)
	var before_snap: Dictionary = _capture_state()
	var before_text: String = get_current_text()
	var before_keep: Array[int] = get_keep_indices()

	var res: Dictionary = {}
	if _strike_reorder != null and _strike_reorder.has_method("apply_strike"):
		var raw_res: Variant = _strike_reorder.call("apply_strike", _board_tokens, board_idx, stroke)
		if raw_res is Dictionary:
			res = (raw_res as Dictionary).duplicate(true)
		_sync_board_token_aliases()
	else:
		res = _fallback_apply_strike(board_idx, stroke)

	if bool(res.get("retracted", false)):
		_notify_vfx_retract(float(stroke.get("drag_back_ratio", 1.0)))
		res["ok"] = false
		res["applied"] = false
		return res

	var blocked_by: String = str(res.get("blocked_by", res.get("reason", "")))
	if bool(res.get("blocked", false)) or blocked_by == "OBS_BOLT":
		if blocked_by == "OBS_BOLT":
			_notify_vfx_bolt_clank()
		res["ok"] = false
		res["applied"] = false
		return res

	var changed: bool = (
		get_current_text() != before_text
		or get_keep_indices() != before_keep
		or _is_token_struck(_board_tokens[board_idx]) != _is_token_struck((before_snap["board_tokens"] as Array)[board_idx])
	)
	if changed:
		_push_undo_snapshot(before_snap)
		_committed = false
		compute_token_layout(_font_scale)
		_notify_vfx_strike(board_idx)
		draft_changed.emit(get_current_text(), get_keep_indices())
		res["ok"] = true
		res["applied"] = true

	return res


func _handle_multi_strike(raw_indices: Array, params: Dictionary) -> Dictionary:
	var stroke: Dictionary = _extract_stroke_dict(params)
	if bool(stroke.get("retracted", false)) or float(stroke.get("span_coverage", 1.0)) < STRIKE_MIN_SPAN_COVERAGE:
		_notify_vfx_retract(float(stroke.get("drag_back_ratio", 0.0)))
		return {"ok": false, "applied": false, "retracted": bool(stroke.get("retracted", false)), "verb": "VERB_STRIKE"}

	var before_snap: Dictionary = _capture_state()
	var struck_any: bool = false
	var struck_list: Array[int] = []

	# 先按顺序处理锚点词根，确保一笔连划可斩断 OBS_REGEN 根词与后续词块
	for raw_idx: Variant in raw_indices:
		var idx: int = int(raw_idx)
		if idx < 0 or idx >= _board_tokens.size():
			continue
		var tok: Dictionary = _board_tokens[idx]
		if bool(_check_barrier(tok).get("blocked", false)):
			continue
		var sub_res: Dictionary = {}
		if _strike_reorder != null and _strike_reorder.has_method("apply_strike"):
			var r: Variant = _strike_reorder.call("apply_strike", _board_tokens, idx, stroke)
			if r is Dictionary:
				sub_res = r as Dictionary
			_sync_board_token_aliases()
		else:
			sub_res = _fallback_apply_strike(idx, stroke)
		if _is_token_struck(_board_tokens[idx]) or bool(sub_res.get("overwritten", false)):
			struck_any = true
			struck_list.append(idx)

	if struck_any:
		_push_undo_snapshot(before_snap)
		_committed = false
		compute_token_layout(_font_scale)
		_notify_vfx_strike(struck_list[0] if not struck_list.is_empty() else 0)
		draft_changed.emit(get_current_text(), get_keep_indices())

	return {
		"ok": struck_any,
		"applied": struck_any,
		"verb": "VERB_STRIKE",
		"struck_indices": struck_list,
	}


func _handle_reorder(params: Dictionary) -> Dictionary:
	var count: int = _board_tokens.size()
	if count < 2:
		return {"ok": false, "applied": false, "verb": "VERB_REORDER", "reason": "not_enough_tokens"}

	var from_idx: int = int(params.get("from_idx", params.get("from_index", params.get("from", params.get("token_idx", 0)))))
	var to_idx: int = int(params.get("to_idx", params.get("to_index", params.get("to", clampi(from_idx + 1, 0, count - 1)))))
	if from_idx < 0 or from_idx >= count or to_idx < 0 or to_idx >= count:
		return {"ok": false, "applied": false, "verb": "VERB_REORDER", "reason": "index_out_of_range"}
	if from_idx == to_idx:
		return {"ok": false, "applied": false, "verb": "VERB_REORDER", "reason": "same_index"}

	var before_snap: Dictionary = _capture_state()
	var before_keep: Array[int] = get_keep_indices()
	var res: Dictionary = {}

	if _strike_reorder != null and _strike_reorder.has_method("apply_reorder"):
		var raw_res: Variant = _strike_reorder.call("apply_reorder", _board_tokens, from_idx, to_idx)
		if raw_res is Dictionary:
			res = (raw_res as Dictionary).duplicate(true)
		_sync_board_token_aliases()
	else:
		res = _fallback_apply_reorder(from_idx, to_idx)

	var blocked_by: String = str(res.get("blocked_by", res.get("reason", "")))
	if bool(res.get("blocked", false)) or blocked_by == "OBS_BOLT":
		if blocked_by == "OBS_BOLT":
			_notify_vfx_bolt_clank()
		res["ok"] = false
		res["applied"] = false
		return res

	if get_keep_indices() != before_keep:
		_push_undo_snapshot(before_snap)
		_committed = false
		compute_token_layout(_font_scale)
		draft_changed.emit(get_current_text(), get_keep_indices())
		res["ok"] = true
		res["applied"] = true

	return res


func _handle_wedge(params: Dictionary) -> Dictionary:
	var before_snap: Dictionary = _capture_state()
	var was_locked: bool = _seam_locked
	var prev_ins_pos: int = _ins_pos
	var prev_ins_text: String = _ins_text

	if params.has("seam_index") or params.has("insert_pos") or params.has("ins_pos"):
		_seam_state["seam_index"] = int(params.get("seam_index", params.get("insert_pos", params.get("ins_pos", 0))))

	var pull_delta: float = float(params.get("pull_delta", params.get("pull", 0.0)))
	if params.has("seam_gap") and not params.has("pull_delta"):
		var target_gap: float = float(params.get("seam_gap", 0.0))
		var cur_gap: float = float(_seam_state.get("seam_gap", 0.0))
		pull_delta = target_gap - cur_gap

	var holding: bool = bool(params.get("holding", pull_delta > 0.0 or float(params.get("seam_gap", 0.0)) >= WEDGE_SEAM_THRESHOLD))
	var delta: float = float(params.get("delta", 0.016))

	var res: Dictionary = {}
	if _wedge_marquee != null and _wedge_marquee.has_method("update_wedge"):
		var raw_res: Variant = _wedge_marquee.call("update_wedge", _seam_state, pull_delta, holding, delta)
		if raw_res is Dictionary:
			res = (raw_res as Dictionary).duplicate(true)
			_seam_state = res.duplicate(true)
	else:
		res = _fallback_update_wedge(pull_delta, holding)
		_seam_state = res.duplicate(true)

	_seam_locked = bool(res.get("locked", res.get("seam_locked", false)))
	if _seam_locked:
		for tok: Dictionary in _board_tokens:
			tok["seam_locked"] = true
			if str(tok.get("obstacle", "")) == "OBS_PARTICLE_BARRIER":
				tok["barrier_broken"] = true

		if params.has("insert_pos") or params.has("ins_pos") or params.has("seam_index"):
			_ins_pos = int(params.get("insert_pos", params.get("ins_pos", params.get("seam_index", _ins_pos))))
		if params.has("insert_text") or params.has("ins_text"):
			_ins_text = str(params.get("insert_text", params.get("ins_text", "")))
			if _ins_pos < 0:
				_ins_pos = int(_seam_state.get("seam_index", 0))

	var changed: bool = (_seam_locked != was_locked) or (_ins_pos != prev_ins_pos) or (_ins_text != prev_ins_text)
	if changed:
		_push_undo_snapshot(before_snap)
		_committed = false
		if _seam_locked and not was_locked:
			_notify_vfx_wedge_locked()
			_trigger_hitstop(HITSTOP_DURATION_SEC)
		draft_changed.emit(get_current_text(), get_keep_indices())

	res["ok"] = _seam_locked
	res["applied"] = changed
	return res


func _handle_marquee(params: Dictionary) -> Dictionary:
	if _board_tokens.is_empty():
		return {"ok": false, "applied": false, "verb": "VERB_MARQUEE", "reason": "empty_board"}

	var selected_indices: Array = []
	if params.has("selected_indices") and params["selected_indices"] is Array:
		selected_indices = (params["selected_indices"] as Array).duplicate()
	elif params.has("indices") and params["indices"] is Array:
		selected_indices = (params["indices"] as Array).duplicate()
	elif params.has("target_indices") and params["target_indices"] is Array:
		selected_indices = (params["target_indices"] as Array).duplicate()
	elif params.has("box_rect") and params["box_rect"] is Rect2:
		var box_rect: Rect2 = params["box_rect"] as Rect2
		var token_rects: Array = params.get("token_rects", _build_default_token_rects()) as Array
		var hold_ms: int = int(params.get("hold_ms", 300))
		var key_mode: bool = bool(params.get("key_mode", params.get("marquee_mode", false)))
		var sel_res: Dictionary = {}
		if _wedge_marquee != null and _wedge_marquee.has_method("evaluate_marquee_select"):
			var raw_sel: Variant = _wedge_marquee.call("evaluate_marquee_select", box_rect, token_rects, hold_ms, key_mode)
			if raw_sel is Dictionary:
				sel_res = raw_sel as Dictionary
		else:
			sel_res = _fallback_evaluate_marquee(box_rect, token_rects, hold_ms, key_mode)
		if bool(params.get("select_only", false)) or str(params.get("phase", "")) == "pointer_move":
			return sel_res
		if not bool(sel_res.get("active", false)):
			return sel_res
		selected_indices = (sel_res.get("selected_indices", []) as Array).duplicate()

	if selected_indices.is_empty():
		return {"ok": false, "applied": false, "verb": "VERB_MARQUEE", "selected_indices": []}

	var before_snap: Dictionary = _capture_state()
	var before_keep: Array[int] = get_keep_indices()
	var res: Dictionary = {}

	if _wedge_marquee != null and _wedge_marquee.has_method("apply_marquee_strike"):
		var raw_strike: Variant = _wedge_marquee.call("apply_marquee_strike", _board_tokens, selected_indices)
		if raw_strike is Dictionary:
			res = (raw_strike as Dictionary).duplicate(true)
		_sync_board_token_aliases()
	else:
		res = _fallback_apply_marquee_strike(selected_indices)

	if get_keep_indices() != before_keep:
		_push_undo_snapshot(before_snap)
		_committed = false
		compute_token_layout(_font_scale)
		if bool(res.get("breaks_magnet", false)):
			_notify_vfx_thread_snapped()
		_trigger_hitstop(HITSTOP_DURATION_SEC)
		draft_changed.emit(get_current_text(), get_keep_indices())
		res["ok"] = true
		res["applied"] = true

	return res


func _handle_corral(params: Dictionary) -> Dictionary:
	if _board_tokens.is_empty():
		return {"ok": false, "applied": false, "verb": "VERB_CORRAL", "reason": "empty_board"}

	var board_idx: int = _resolve_board_index_for_obstacle(params, "OBS_SHY_FLEE")
	if board_idx < 0 or board_idx >= _board_tokens.size():
		return {"ok": false, "applied": false, "verb": "VERB_CORRAL", "reason": "index_out_of_range"}

	var before_snap: Dictionary = _capture_state()
	var tok: Dictionary = _board_tokens[board_idx]
	var was_corralled: bool = bool(tok.get("corralled", false))
	var tap_mode: bool = bool(params.get("tap_replace_drag", false))
	tok["tap_replace_drag"] = tap_mode

	var pointer_pos: Vector2 = params.get("pointer_pos", Vector2.ZERO) as Vector2 if params.get("pointer_pos") is Vector2 else Vector2.ZERO
	var extents: Vector2 = params.get("arena_half_extents", Vector2(ARENA_HALF_X, ARENA_HALF_Z)) as Vector2 if params.get("arena_half_extents") is Vector2 else Vector2(ARENA_HALF_X, ARENA_HALF_Z)
	var delta: float = float(params.get("delta", 0.05))

	var res: Dictionary = {}
	if _corral_imprint != null and _corral_imprint.has_method("step_corral"):
		var raw_res: Variant = _corral_imprint.call("step_corral", tok, pointer_pos, extents, delta)
		if raw_res is Dictionary:
			res = (raw_res as Dictionary).duplicate(true)
	else:
		res = _fallback_step_corral(tok, pointer_pos, extents, delta)

	if tap_mode or bool(res.get("corralled", false)):
		tok["corralled"] = true
		res["corralled"] = true

	var now_corralled: bool = bool(tok.get("corralled", false))
	var strike_after: bool = bool(params.get("strike_when_corralled", false)) and now_corralled
	if strike_after and not _is_token_struck(tok):
		tok["struck"] = true
		tok["is_struck"] = true

	if now_corralled != was_corralled or strike_after:
		_push_undo_snapshot(before_snap)
		_committed = false
		compute_token_layout(_font_scale)
		draft_changed.emit(get_current_text(), get_keep_indices())

	res["ok"] = now_corralled
	res["applied"] = now_corralled != was_corralled or strike_after
	return res


func _handle_origami_flip(params: Dictionary) -> Dictionary:
	if _board_tokens.is_empty():
		return {"ok": false, "applied": false, "verb": "OBS_ORIGAMI_FLIP", "reason": "empty_board"}

	var board_idx: int = _resolve_board_index_for_obstacle(params, "OBS_ORIGAMI_FLIP")
	if board_idx < 0 or board_idx >= _board_tokens.size():
		return {"ok": false, "applied": false, "verb": "OBS_ORIGAMI_FLIP", "reason": "index_out_of_range"}

	var tok: Dictionary = _board_tokens[board_idx]
	var flip_back: String = str(tok.get("flip_back_text", ""))
	if flip_back == "":
		return {"ok": false, "applied": false, "flipped": false, "active_text": str(tok.get("active_text", ""))}

	var before_snap: Dictionary = _capture_state()
	var prev_text: String = str(tok.get("active_text", tok.get("text", "")))
	var res: Dictionary = {}

	if _corral_imprint != null and _corral_imprint.has_method("apply_origami_flip"):
		var raw_res: Variant = _corral_imprint.call("apply_origami_flip", tok)
		if raw_res is Dictionary:
			res = (raw_res as Dictionary).duplicate(true)
			if res.has("flipped"):
				tok["flipped"] = bool(res["flipped"])
			if res.has("active_text"):
				tok["active_text"] = str(res["active_text"])
				tok["text"] = tok["active_text"]
	else:
		var next_flipped: bool = not bool(tok.get("flipped", false))
		tok["flipped"] = next_flipped
		tok["active_text"] = flip_back if next_flipped else str(tok.get("front_text", prev_text))
		tok["text"] = tok["active_text"]
		res = {
			"flipped": next_flipped,
			"active_text": str(tok["active_text"]),
			"audio_cue": "FOLEY_PAPER_FOLD_CREASE",
		}

	if str(tok.get("active_text", "")) != prev_text:
		_push_undo_snapshot(before_snap)
		_committed = false
		compute_token_layout(_font_scale)
		draft_changed.emit(get_current_text(), get_keep_indices())
		res["ok"] = true
		res["applied"] = true

	return res


func _handle_imprint(params: Dictionary) -> Dictionary:
	var holding: bool = bool(params.get("holding", true))
	var delta: float = float(params.get("delta", IMPRINT_HOLD_SEC))
	var cursor_stage: int = int(params.get("cursor_stage", _level_data.get("cursor_stage", IMPRINT_MIN_CURSOR_STAGE)))
	var target_idx: int = _resolve_imprint_target_index(params)
	var is_decoy: bool = bool(params.get("is_decoy", false))
	if not params.has("is_decoy") and target_idx >= 0 and target_idx < _board_tokens.size():
		is_decoy = bool(_board_tokens[target_idx].get("is_decoy", false))

	var res: Dictionary = {}
	if _corral_imprint != null and _corral_imprint.has_method("update_imprint"):
		var raw_res: Variant = _corral_imprint.call("update_imprint", _imprint_state, holding, delta, cursor_stage, is_decoy)
		if raw_res is Dictionary:
			res = (raw_res as Dictionary).duplicate(true)
			_imprint_state = res.duplicate(true)
	else:
		res = _fallback_update_imprint(holding, delta, cursor_stage, is_decoy)
		_imprint_state = res.duplicate(true)

	if bool(res.get("decoy_slid_back", false)):
		res["penalty"] = false
		res["ok"] = false
		res["applied"] = false
		return res

	var completed: bool = bool(res.get("imprinted", res.get("completed", res.get("committed", false))))
	if completed:
		var before_snap: Dictionary = _capture_state()
		var imprint_text: String = str(params.get("imprint_text", res.get("imprint_text", res.get("text", "我"))))
		if imprint_text == "":
			imprint_text = "我"

		var changed: bool = false
		if params.has("insert_pos") or params.has("insert_text"):
			var next_pos: int = int(params.get("insert_pos", 0))
			var next_txt: String = str(params.get("insert_text", imprint_text))
			if _ins_pos != next_pos or _ins_text != next_txt:
				_ins_pos = next_pos
				_ins_text = next_txt
				changed = true
		elif target_idx >= 0 and target_idx < _board_tokens.size():
			var tok: Dictionary = _board_tokens[target_idx]
			if str(tok.get("active_text", "")) != imprint_text or _is_token_struck(tok):
				tok["active_text"] = imprint_text
				tok["text"] = imprint_text
				tok["imprinted"] = true
				tok["struck"] = false
				tok["is_struck"] = false
				changed = true
		else:
			if _ins_pos != 0 or _ins_text != imprint_text:
				_ins_pos = 0
				_ins_text = imprint_text
				changed = true

		if changed:
			_push_undo_snapshot(before_snap)
			_committed = false
			compute_token_layout(_font_scale)
			_notify_vfx_seal_stamped()
			_trigger_hitstop(HITSTOP_DURATION_SEC)
			draft_changed.emit(get_current_text(), get_keep_indices())
		res["ok"] = true
		res["applied"] = changed

	return res


func _handle_insert(params: Dictionary) -> Dictionary:
	var next_pos: int = int(params.get("insert_pos", params.get("ins_pos", 0)))
	var next_text: String = str(params.get("insert_text", params.get("ins_text", params.get("text", ""))))
	if next_pos == _ins_pos and next_text == _ins_text:
		return {"ok": true, "applied": false, "insert_pos": _ins_pos, "insert_text": _ins_text}

	var before_snap: Dictionary = _capture_state()
	_ins_pos = next_pos
	_ins_text = next_text
	_push_undo_snapshot(before_snap)
	_committed = false
	draft_changed.emit(get_current_text(), get_keep_indices())
	return {
		"ok": true,
		"applied": true,
		"insert_pos": _ins_pos,
		"insert_text": _ins_text,
	}


# --------- 判定、归一化与「我在」平权 ─────────

func _evaluate_current_draft(commit_method: String) -> Dictionary:
	var active_by_orig: Array[String] = _get_texts_by_orig_index()
	var keep: Array[int] = get_keep_indices()
	var built_text: String = _algebra_build(active_by_orig, keep, _ins_pos, _ins_text)
	var norm_built: String = _algebra_normalize(built_text)

	var all_orig_indices: Array[int] = []
	for i in range(_initial_tokens.size()):
		all_orig_indices.append(i)
	var true_original_norm: String = _algebra_normalize(_algebra_build(_initial_tokens, all_orig_indices, -1, ""))
	var has_text_mutation: bool = (active_by_orig != _initial_tokens)
	var truly_untouched: bool = (
		true_original_norm != ""
		and norm_built == true_original_norm
		and _ins_text == ""
		and keep.size() == _initial_tokens.size()
		and not has_text_mutation
	)

	var eval_tokens: Array[String] = active_by_orig if has_text_mutation else _initial_tokens
	var eval_res: Dictionary = _algebra_evaluate_draft(_node_id, eval_tokens, keep, _ins_pos, _ins_text, _scene_data)

	# 防止文本被折纸翻转/落印修改后因长度相同被误判为未触碰原句 Route_Keep
	if has_text_mutation and not truly_untouched:
		if str(eval_res.get("solution_id", "")) == "Route_Keep" and norm_built != true_original_norm:
			eval_res["matched"] = false
			eval_res["is_route_keep"] = false
			eval_res["solution_id"] = ""

	# 「我在」平权提交判定
	var is_wo_zai: bool = _is_wo_zai_allowed(built_text)
	if is_wo_zai:
		eval_res["is_wo_zai"] = true
		if not bool(eval_res.get("matched", false)):
			eval_res["matched"] = true
			eval_res["solution_id"] = "WO_ZAI_EQUAL"
			eval_res["state_type"] = "HALF_STRIKE"
			eval_res["is_route_keep"] = false
			eval_res["built_text"] = built_text
			eval_res["echo_text"] = built_text
			eval_res["delivery"] = "sent"

	# 显式静默/反扣/合上手账或 Route_Keep
	var lower_method: String = commit_method.strip_edges().to_lower()
	if lower_method in ["route_keep", "silence", "phone_facedown", "close_journal", "withdrawn", "muted_and_folded"]:
		var keep_echo: String = str(_scene_data.get("route_keep_echo", built_text))
		var silence_cfg: Variant = _scene_data.get("silence_outcome", {})
		var silence_delivery: String = "withdrawn"
		if silence_cfg is Dictionary:
			keep_echo = str((silence_cfg as Dictionary).get("echo_text", keep_echo))
			silence_delivery = str((silence_cfg as Dictionary).get("delivery", silence_delivery))
		eval_res["matched"] = true
		eval_res["is_route_keep"] = true
		if str(eval_res.get("solution_id", "")) == "":
			eval_res["solution_id"] = "Route_Keep"
		if str(eval_res.get("state_type", "")) == "":
			eval_res["state_type"] = "FULL_KEEP"
		eval_res["echo_text"] = keep_echo
		eval_res["delivery"] = silence_delivery

	# 若场景未配置任何 solutions 列表（如过场节点或最小化单测桩），显式 commit_draft 允许通过
	if not bool(eval_res.get("matched", false)):
		var outcomes: Variant = _scene_data.get("solutions", _scene_data.get("valid_outcomes", _scene_data.get("cases", [])))
		var has_configured_solutions: bool = (outcomes is Array) and not (outcomes as Array).is_empty()
		if not has_configured_solutions:
			eval_res["matched"] = true
			eval_res["solution_id"] = "Route_Keep" if truly_untouched else ("INTERLUDE_PASS" if _board_tokens.is_empty() else "FREE_DRAFT")
			eval_res["state_type"] = "FULL_KEEP" if truly_untouched else "CUSTOM"
			eval_res["is_route_keep"] = truly_untouched
			eval_res["built_text"] = built_text
			eval_res["echo_text"] = str(_scene_data.get("route_keep_echo", built_text)) if truly_untouched else built_text
			eval_res["delivery"] = "sent"

	return eval_res


func _is_wo_zai_allowed(built_text: String) -> bool:
	if _corral_imprint != null and _corral_imprint.has_method("is_wo_zai_commit_allowed"):
		var r: Variant = _corral_imprint.call("is_wo_zai_commit_allowed", built_text)
		if bool(r):
			return true
	var norm: String = _algebra_normalize(built_text)
	return WO_ZAI_ACCEPTED_FORMS.has(norm)


# --------- 局域 35ms 顿帧与 VFX 桥接（零全局时钟污染） ─────────

func _trigger_hitstop(duration_sec: float = HITSTOP_DURATION_SEC) -> void:
	if duration_sec <= 0.0:
		return
	_hitstop_count += 1
	_last_hitstop_sec = duration_sec

	if _vfx_coordinator != null and is_instance_valid(_vfx_coordinator) and _vfx_coordinator.has_method("trigger_board_hitstop"):
		var already_frozen: bool = bool(_vfx_coordinator.get("board_frozen"))
		if _vfx_coordinator.is_inside_tree() or not already_frozen:
			_vfx_coordinator.call("trigger_board_hitstop", duration_sec)
		return

	var bus: Node = _get_event_bus()
	if bus != null:
		if bus.has_method("request_board_hitstop"):
			bus.call("request_board_hitstop", duration_sec)
		elif bus.has_signal("board_hitstop_requested"):
			bus.emit_signal("board_hitstop_requested", duration_sec)


func _notify_vfx_strike(board_idx: int) -> void:
	var hit_pos: Vector3 = Vector3.ZERO
	if board_idx >= 0 and board_idx < _last_layout.size():
		var p: Variant = _last_layout[board_idx].get("pos", Vector3.ZERO)
		if p is Vector3:
			hit_pos = p as Vector3

	if _vfx_coordinator != null and is_instance_valid(_vfx_coordinator):
		if _vfx_coordinator.is_inside_tree() and _vfx_coordinator.has_method("on_strike_committed"):
			_vfx_coordinator.call("on_strike_committed", hit_pos, null)
			_hitstop_count += 1
			_last_hitstop_sec = HITSTOP_DURATION_SEC
			return

	_trigger_hitstop(HITSTOP_DURATION_SEC)


func _notify_vfx_retract(ratio: float) -> void:
	if _vfx_coordinator != null and is_instance_valid(_vfx_coordinator) and _vfx_coordinator.has_method("on_strike_retract"):
		_vfx_coordinator.call("on_strike_retract", ratio)


func _notify_vfx_bolt_clank() -> void:
	if _vfx_coordinator != null and is_instance_valid(_vfx_coordinator) and _vfx_coordinator.has_method("on_bolt_clank"):
		_vfx_coordinator.call("on_bolt_clank")


func _notify_vfx_wedge_locked() -> void:
	if _vfx_coordinator != null and is_instance_valid(_vfx_coordinator) and _vfx_coordinator.has_method("on_wedge_locked"):
		_vfx_coordinator.call("on_wedge_locked")


func _notify_vfx_thread_snapped() -> void:
	if _vfx_coordinator != null and is_instance_valid(_vfx_coordinator) and _vfx_coordinator.has_method("on_thread_snapped"):
		_vfx_coordinator.call("on_thread_snapped", null)


func _notify_vfx_seal_stamped() -> void:
	if _vfx_coordinator != null and is_instance_valid(_vfx_coordinator) and _vfx_coordinator.has_method("on_seal_stamped"):
		_vfx_coordinator.call("on_seal_stamped", null)


# --------- 提示与布局辅助 ─────────

func _choose_balanced_row_split(texts: Array[String]) -> int:
	var count: int = texts.size()
	var total_chars: int = 0
	for s: String in texts:
		total_chars += maxi(1, s.length())

	var best_split: int = 1
	var best_diff: int = 999999
	var prefix_chars: int = 0
	for i in range(count - 1):
		prefix_chars += maxi(1, texts[i].length())
		var rest_chars: int = total_chars - prefix_chars
		var diff: int = absi(prefix_chars - rest_chars)
		if diff < best_diff:
			best_diff = diff
			best_split = i + 1
	return best_split


func _resolve_hints_list() -> Array[String]:
	var raw_hints: Variant = _level_data.get("hints", null)
	if not (raw_hints is Array) or (raw_hints as Array).is_empty():
		raw_hints = _scene_data.get("hints", null)
	if (not (raw_hints is Array) or (raw_hints as Array).is_empty()) and _node_id != "":
		var reg: RefCounted = _get_config_registry()
		if reg != null and reg.has_method("get_level"):
			var lvl: Variant = reg.call("get_level", _node_id)
			if lvl is Dictionary:
				raw_hints = (lvl as Dictionary).get("hints", null)

	var out: Array[String] = []
	if raw_hints is Array:
		for item: Variant in raw_hints as Array:
			var s: String = str(item).strip_edges()
			if s != "":
				out.append(s)

	if out.is_empty():
		for d_hint: String in DEFAULT_HINTS:
			out.append(d_hint)
	return out


func _compute_hint_targets(clamped_tier: int) -> Array[int]:
	var targets: Array[int] = []
	if _board_tokens.is_empty():
		return targets

	# 1) 优先收集有特殊物理障碍/空白落印槽的词块当前盘面索引
	var obstacle_indices: Array[int] = []
	for i in range(_board_tokens.size()):
		var tok: Dictionary = _board_tokens[i]
		if _is_token_struck(tok):
			continue
		var obs: String = str(tok.get("obstacle", ""))
		var txt: String = str(tok.get("active_text", tok.get("text", "")))
		if (obs != "" and obs != "OBS_BOLT") or txt.contains("【"):
			obstacle_indices.append(i)

	# 2) 从 solutions 中提取非 FULL_KEEP 解涉及的目标词块（映射到当前盘面位置）
	var solution_indices: Array[int] = []
	var outcomes: Variant = _scene_data.get("solutions", [])
	if outcomes is Array:
		for raw_sol: Variant in outcomes as Array:
			if not (raw_sol is Dictionary):
				continue
			var sol: Dictionary = raw_sol as Dictionary
			var mode: String = str(sol.get("mode", sol.get("state_type", "")))
			if mode == "FULL_KEEP":
				continue
			var struck_orig: Variant = sol.get("struck_indices", [])
			if struck_orig is Array:
				for raw_orig: Variant in struck_orig as Array:
					var b_idx: int = _find_board_index_by_orig(int(raw_orig))
					if b_idx >= 0 and not _is_token_struck(_board_tokens[b_idx]) and not solution_indices.has(b_idx):
						solution_indices.append(b_idx)
			if not solution_indices.is_empty():
				break

	var merged: Array[int] = []
	for idx1: int in obstacle_indices:
		if not merged.has(idx1):
			merged.append(idx1)
	for idx2: int in solution_indices:
		if not merged.has(idx2):
			merged.append(idx2)

	if merged.is_empty():
		for i in range(_board_tokens.size()):
			var tok2: Dictionary = _board_tokens[i]
			if not _is_token_struck(tok2) and not bool(tok2.get("locked", false)):
				merged.append(i)
				break
	if merged.is_empty():
		merged.append(0)

	var max_pick: int = 1 if clamped_tier == 1 else (2 if clamped_tier == 2 else merged.size())
	for i in range(mini(max_pick, merged.size())):
		targets.append(merged[i])
	return targets


# --------- 状态模板、快照与 3D 锚点同步 ─────────

func _build_initial_templates() -> void:
	_initial_tokens.clear()
	_initial_templates.clear()

	var raw_tokens: Variant = _scene_data.get("tokens", [])
	var raw_physics: Variant = _scene_data.get("token_physics", [])
	var phys_by_idx: Dictionary = {}
	if raw_physics is Array:
		for i in range((raw_physics as Array).size()):
			var p: Variant = (raw_physics as Array)[i]
			if p is Dictionary:
				var pd: Dictionary = p as Dictionary
				var pidx: int = int(pd.get("index", i))
				phys_by_idx[pidx] = pd

	var token_list: Array = []
	if raw_tokens is Array and not (raw_tokens as Array).is_empty():
		token_list = raw_tokens as Array
	elif raw_physics is Array and not (raw_physics as Array).is_empty():
		token_list = raw_physics as Array

	for i in range(token_list.size()):
		var item: Variant = token_list[i]
		var phys: Dictionary = phys_by_idx.get(i, {}) as Dictionary
		var text_str: String = ""
		if item is Dictionary:
			var idict: Dictionary = item as Dictionary
			for k: Variant in idict.keys():
				phys[k] = idict[k]
			text_str = str(idict.get("text", ""))
		else:
			text_str = str(item)

		var raw_obs: Variant = phys.get("obstacle", "")
		var obs_str: String = str(raw_obs) if raw_obs != null else ""
		if obs_str == "<null>" or obs_str == "null":
			obs_str = ""

		var raw_flip: Variant = phys.get("flip_back_text", "")
		var flip_str: String = str(raw_flip) if raw_flip != null else ""
		if flip_str == "<null>" or flip_str == "null":
			flip_str = ""

		var raw_overwrite: Variant = phys.get("overwrite_text", phys.get("under_text", ""))
		var overwrite_str: String = str(raw_overwrite) if raw_overwrite != null else ""
		if overwrite_str == "<null>" or overwrite_str == "null":
			overwrite_str = ""

		var is_bolted: bool = (obs_str == "OBS_BOLT") or bool(phys.get("locked", false))
		_initial_tokens.append(text_str)
		var tpl_entry: Dictionary = {
			"index": i,
			"orig_index": i,
			"text": text_str,
			"front_text": text_str,
			"active_text": text_str,
			"flip_back_text": flip_str,
			"flipped": false,
			"obstacle": obs_str,
			"weight": float(phys.get("weight", 1.0)),
			"locked": is_bolted,
			"strikeable": bool(phys.get("strikeable", true)),
			"struck": false,
			"is_struck": false,
			"alive": true,
			"regen_delay": float(phys.get("regen_delay", 2.6)),
			"regen_timer": 0.0,
			"regen_pending": false,
			"overwrite_text": overwrite_str,
			"overwritten": false,
			"seam_locked": false,
			"barrier_broken": false,
			"magnet_broken": false,
			"corralled": false,
			"pos": Vector2.ZERO,
			"pos_2d": Vector2.ZERO,
			"imprinted": false,
			"is_decoy": bool(phys.get("is_decoy", false)),
		}
		if phys.has("regen_root_index") and phys.get("regen_root_index") != null:
			tpl_entry["regen_root_index"] = int(phys.get("regen_root_index", 0))
		_initial_templates.append(tpl_entry)


func _restore_from_templates() -> void:
	_board_tokens.clear()
	for tpl: Dictionary in _initial_templates:
		_board_tokens.append(tpl.duplicate(true))
	_ins_pos = -1
	_ins_text = ""
	_seam_locked = false
	_seam_state = {
		"seam_index": 0,
		"obstacle": "OBS_ELASTIC_SEAM",
		"seam_gap": 0.0,
		"gap": 0.0,
		"holding": false,
		"locked": false,
		"seam_locked": false,
		"snapped_back": false,
	}
	_imprint_state = {
		"progress": 0.0,
		"hold_sec": 0.0,
		"elapsed": 0.0,
		"imprinted": false,
		"completed": false,
	}


func _capture_state() -> Dictionary:
	return {
		"board_tokens": _board_tokens.duplicate(true),
		"ins_pos": _ins_pos,
		"ins_text": _ins_text,
		"seam_locked": _seam_locked,
		"seam_state": _seam_state.duplicate(true),
		"imprint_state": _imprint_state.duplicate(true),
	}


func _restore_state(snap: Dictionary) -> void:
	_board_tokens.clear()
	var saved_tokens: Variant = snap.get("board_tokens", [])
	if saved_tokens is Array:
		for item: Variant in saved_tokens as Array:
			if item is Dictionary:
				_board_tokens.append((item as Dictionary).duplicate(true))
	_ins_pos = int(snap.get("ins_pos", -1))
	_ins_text = str(snap.get("ins_text", ""))
	_seam_locked = bool(snap.get("seam_locked", false))
	var ss: Variant = snap.get("seam_state", {})
	_seam_state = (ss as Dictionary).duplicate(true) if ss is Dictionary else {}
	var ims: Variant = snap.get("imprint_state", {})
	_imprint_state = (ims as Dictionary).duplicate(true) if ims is Dictionary else {}


func _push_undo_snapshot(snap: Dictionary) -> void:
	_undo_stack.append(snap)


func _ensure_visual_root() -> void:
	if _tokens_root == null or not is_instance_valid(_tokens_root):
		_tokens_root = Node3D.new()
		_tokens_root.name = "TokensRoot"
		add_child(_tokens_root)


func _clear_token_anchors() -> void:
	for anchor: Node3D in _token_anchors:
		if is_instance_valid(anchor):
			if anchor.get_parent() != null:
				anchor.get_parent().remove_child(anchor)
			anchor.free()
	_token_anchors.clear()


func _sync_token_anchors(layout: Array[Dictionary]) -> void:
	_ensure_visual_root()
	while _token_anchors.size() > layout.size():
		var extra: Node3D = _token_anchors.pop_back()
		if is_instance_valid(extra):
			if extra.get_parent() != null:
				extra.get_parent().remove_child(extra)
			extra.free()

	while _token_anchors.size() < layout.size():
		var anchor := Node3D.new()
		anchor.name = "TokenBlock_%d" % _token_anchors.size()
		_tokens_root.add_child(anchor)
		_token_anchors.append(anchor)

	for i in range(layout.size()):
		var entry: Dictionary = layout[i]
		var node: Node3D = _token_anchors[i]
		var p: Variant = entry.get("pos", Vector3.ZERO)
		if p is Vector3:
			node.position = p as Vector3
		node.set_meta("index", int(entry.get("index", i)))
		node.set_meta("orig_index", int(entry.get("orig_index", i)))
		node.set_meta("text", str(entry.get("text", "")))
		node.set_meta("struck", bool(entry.get("struck", false)))
		node.set_meta("shimmer", _shimmer_indices.has(i))


# --------- 动态安全装配与兜底逻辑 ─────────

func _ensure_helpers() -> void:
	if _token_algebra_script == null and ResourceLoader.exists(PATH_TOKEN_ALGEBRA):
		var alg_res: Variant = load(PATH_TOKEN_ALGEBRA)
		if alg_res is GDScript:
			_token_algebra_script = alg_res as GDScript

	if _strike_reorder == null and ResourceLoader.exists(PATH_VERB_STRIKE_REORDER):
		var sr_res: Variant = load(PATH_VERB_STRIKE_REORDER)
		if sr_res is GDScript:
			var inst: Variant = (sr_res as GDScript).new()
			if inst is RefCounted:
				_strike_reorder = inst as RefCounted

	if _wedge_marquee == null and ResourceLoader.exists(PATH_VERB_WEDGE_MARQUEE):
		var wm_res: Variant = load(PATH_VERB_WEDGE_MARQUEE)
		if wm_res is GDScript:
			var inst2: Variant = (wm_res as GDScript).new()
			if inst2 is RefCounted:
				_wedge_marquee = inst2 as RefCounted

	if _corral_imprint == null and ResourceLoader.exists(PATH_VERB_CORRAL_IMPRINT):
		var ci_res: Variant = load(PATH_VERB_CORRAL_IMPRINT)
		if ci_res is GDScript:
			var inst3: Variant = (ci_res as GDScript).new()
			if inst3 is RefCounted:
				_corral_imprint = inst3 as RefCounted


func _get_config_registry() -> RefCounted:
	if _config_registry == null and ResourceLoader.exists(PATH_CONFIG_REGISTRY):
		var reg_res: Variant = load(PATH_CONFIG_REGISTRY)
		if reg_res is GDScript:
			var inst: Variant = (reg_res as GDScript).new()
			if inst is RefCounted:
				_config_registry = inst as RefCounted
				if _config_registry.has_method("load_all"):
					_config_registry.call("load_all")
	return _config_registry


func _get_event_bus() -> Node:
	if is_inside_tree():
		return get_node_or_null("/root/EventBus")
	var loop: MainLoop = Engine.get_main_loop()
	if loop is SceneTree:
		var root_win: Window = (loop as SceneTree).root
		if root_win != null:
			return root_win.get_node_or_null("EventBus")
	return null


func _get_blacklist() -> Array:
	if _scene_data.has("anti_preach_blacklist") and _scene_data["anti_preach_blacklist"] is Array:
		return _scene_data["anti_preach_blacklist"] as Array
	var reg: RefCounted = _get_config_registry()
	if reg != null and reg.has_method("get_table"):
		var tbl: Variant = reg.call("get_table", "phrases_algebra")
		if tbl is Dictionary and (tbl as Dictionary).has("anti_preach_blacklist"):
			var bl: Variant = (tbl as Dictionary).get("anti_preach_blacklist", [])
			if bl is Array:
				return bl as Array
	return []


func _algebra_build(tokens: Array, keep_indices: Array, ins_pos: int, ins_text: String) -> String:
	_ensure_helpers()
	if _token_algebra_script != null:
		return str(_token_algebra_script.call("build", tokens, keep_indices, ins_pos, ins_text))
	var kept: PackedStringArray = PackedStringArray()
	for raw_i: Variant in keep_indices:
		var idx: int = int(raw_i)
		if idx >= 0 and idx < tokens.size():
			kept.append(str(tokens[idx]))
	if ins_pos < 0 or ins_text == "":
		return "".join(kept)
	var pos: int = clampi(ins_pos, 0, kept.size())
	var parts: PackedStringArray = PackedStringArray()
	for i in range(pos):
		parts.append(kept[i])
	parts.append(ins_text)
	for i in range(pos, kept.size()):
		parts.append(kept[i])
	return "".join(parts)


func _algebra_normalize(text: String) -> String:
	_ensure_helpers()
	if _token_algebra_script != null:
		return str(_token_algebra_script.call("normalize_text", text))
	return text.replace("\r\n", "\n").replace("\r", "\n").replace("\u200b", "").replace("\ufeff", "").strip_edges()


func _algebra_evaluate_draft(
	node_id: String,
	tokens: Array,
	keep_indices: Array,
	ins_pos: int,
	ins_text: String,
	scene_data: Dictionary
) -> Dictionary:
	_ensure_helpers()
	if _token_algebra_script != null:
		var r: Variant = _token_algebra_script.call("evaluate_draft", node_id, tokens, keep_indices, ins_pos, ins_text, scene_data)
		if r is Dictionary:
			return (r as Dictionary).duplicate(true)
	var built: String = _algebra_build(tokens, keep_indices, ins_pos, ins_text)
	return {
		"matched": true,
		"solution_id": "FALLBACK",
		"is_route_keep": keep_indices.size() == tokens.size() and ins_text == "",
		"built_text": built,
		"echo_text": built,
		"node_id": node_id,
		"state_type": "FULL_KEEP" if (keep_indices.size() == tokens.size() and ins_text == "") else "CUSTOM",
		"delivery": "sent",
	}


func _algebra_check_blacklist(text: String, blacklist: Array) -> Array:
	_ensure_helpers()
	if _token_algebra_script != null and blacklist.size() > 0:
		var r: Variant = _token_algebra_script.call("check_blacklist", text, blacklist)
		if r is Array:
			return r as Array
	return []


func _get_texts_by_orig_index() -> Array[String]:
	var arr: Array[String] = _initial_tokens.duplicate()
	for tok: Dictionary in _board_tokens:
		var orig_idx: int = int(tok.get("orig_index", tok.get("index", -1)))
		if orig_idx >= 0 and orig_idx < arr.size():
			arr[orig_idx] = str(tok.get("active_text", tok.get("text", arr[orig_idx])))
	return arr


func _get_display_texts() -> Array[String]:
	var out: Array[String] = []
	for tok: Dictionary in _board_tokens:
		out.append(str(tok.get("active_text", tok.get("text", ""))))
	return out


func _is_token_struck(tok: Dictionary) -> bool:
	if bool(tok.get("struck", false)) or bool(tok.get("is_struck", false)):
		return true
	if tok.has("alive") and not bool(tok.get("alive", true)):
		return true
	if str(tok.get("state", "")) == "STRUCK":
		return true
	return false


func _sync_board_token_aliases() -> void:
	for i in range(_board_tokens.size()):
		var tok: Dictionary = _board_tokens[i]
		tok["index"] = i
		var struck_now: bool = _is_token_struck(tok)
		tok["struck"] = struck_now
		tok["is_struck"] = struck_now
		tok["alive"] = not struck_now
		if tok.has("text") and str(tok.get("text", "")) != str(tok.get("front_text", "")) and not bool(tok.get("flipped", false)) and not bool(tok.get("imprinted", false)):
			tok["active_text"] = str(tok["text"])
		elif tok.has("active_text"):
			tok["text"] = str(tok["active_text"])


func _resolve_board_index(params: Dictionary) -> int:
	if params.has("orig_index"):
		var found: int = _find_board_index_by_orig(int(params["orig_index"]))
		if found >= 0:
			return found
	for key: String in ["token_idx", "index", "target_index", "idx", "focus_index"]:
		if params.has(key):
			var raw_i: int = int(params[key])
			if raw_i >= 0 and raw_i < _board_tokens.size():
				return raw_i
	return 0


func _resolve_board_index_for_obstacle(params: Dictionary, obs_name: String) -> int:
	for key: String in ["token_idx", "index", "target_index", "idx", "focus_index"]:
		if params.has(key):
			var candidate: int = int(params[key])
			if candidate >= 0 and candidate < _board_tokens.size():
				return candidate
	for i in range(_board_tokens.size()):
		if str(_board_tokens[i].get("obstacle", "")) == obs_name:
			return i
	return 0


func _resolve_imprint_target_index(params: Dictionary) -> int:
	for key: String in ["token_idx", "index", "target_index", "idx"]:
		if params.has(key):
			var candidate: int = int(params[key])
			if candidate >= 0 and candidate < _board_tokens.size():
				return candidate
	for i in range(_board_tokens.size()):
		var txt: String = str(_board_tokens[i].get("active_text", _board_tokens[i].get("text", "")))
		if txt.contains("【"):
			return i
	return -1


func _find_board_index_by_orig(orig_idx: int) -> int:
	for i in range(_board_tokens.size()):
		if int(_board_tokens[i].get("orig_index", -1)) == orig_idx:
			return i
	return -1


func _extract_stroke_dict(params: Dictionary) -> Dictionary:
	var raw_stroke: Dictionary = params.get("stroke", {}) as Dictionary if params.get("stroke") is Dictionary else {}
	var cov: float = float(raw_stroke.get("span_coverage", raw_stroke.get("coverage", raw_stroke.get("span", params.get("span_coverage", params.get("coverage", 1.0))))))
	var back: float = float(raw_stroke.get("drag_back_ratio", raw_stroke.get("back_ratio", raw_stroke.get("reverse_ratio", params.get("drag_back_ratio", params.get("back_ratio", 0.0))))))
	var spd: float = float(raw_stroke.get("speed", params.get("speed", 1.0)))
	var retr: bool = bool(raw_stroke.get("retracted", params.get("retracted", back >= STRIKE_RETRACT_RATIO)))
	return {
		"span_coverage": cov,
		"coverage": cov,
		"span": cov,
		"speed": spd,
		"drag_back_ratio": back,
		"back_ratio": back,
		"reverse_ratio": back,
		"retracted": retr,
	}


func _check_barrier(tok: Dictionary) -> Dictionary:
	if _wedge_marquee != null and _wedge_marquee.has_method("check_particle_barrier"):
		var r: Variant = _wedge_marquee.call("check_particle_barrier", tok, _seam_locked)
		if r is Dictionary:
			return r as Dictionary
	var obs: String = str(tok.get("obstacle", ""))
	if obs == "OBS_PARTICLE_BARRIER" and not _seam_locked and not bool(tok.get("barrier_broken", false)):
		return {"blocked": true, "reason": "OBS_PARTICLE_BARRIER", "blocked_by": "OBS_PARTICLE_BARRIER"}
	return {"blocked": false, "reason": ""}


func _build_default_token_rects() -> Array:
	if _last_layout.size() != _board_tokens.size():
		compute_token_layout(_font_scale)
	var out: Array = []
	for i in range(_board_tokens.size()):
		var pos3: Vector3 = _last_layout[i].get("pos", Vector3.ZERO) as Vector3 if i < _last_layout.size() else Vector3.ZERO
		var w: float = float(_last_layout[i].get("width", 0.24)) if i < _last_layout.size() else 0.24
		var rect := Rect2(Vector2(pos3.x - w * 0.5, pos3.z - 0.08), Vector2(w, 0.16))
		var entry: Dictionary = _board_tokens[i].duplicate()
		entry["index"] = i
		entry["rect"] = rect
		out.append(entry)
	return out


# --------- 独立 Headless 兜底动词规则（当兄弟脚本尚未挂载时） ─────────

func _fallback_apply_strike(board_idx: int, stroke: Dictionary) -> Dictionary:
	var tok: Dictionary = _board_tokens[board_idx]
	var back_ratio: float = float(stroke.get("drag_back_ratio", 0.0))
	if bool(stroke.get("retracted", false)) or back_ratio >= STRIKE_RETRACT_RATIO:
		return {"ok": false, "struck": false, "retracted": true, "audio_cue": "FOLEY_PEN_STRIKE_RETREAT"}

	var cov: float = float(stroke.get("span_coverage", 1.0))
	var spd: float = float(stroke.get("speed", 0.0))
	if spd < 0.0 or cov < STRIKE_MIN_SPAN_COVERAGE:
		return {"ok": false, "struck": false, "retracted": false, "reason": "insufficient_span"}

	var obs: String = str(tok.get("obstacle", ""))
	if obs == "OBS_BOLT" or bool(tok.get("locked", false)):
		return {"ok": false, "struck": false, "blocked": true, "blocked_by": "OBS_BOLT", "audio_cue": "FOLEY_BOLT_CLANK"}

	if obs == "OBS_OVERWRITE" and not bool(tok.get("overwritten", false)):
		tok["overwritten"] = true
		var under: String = str(tok.get("overwrite_text", ""))
		if under != "":
			tok["active_text"] = under
			tok["text"] = under
			return {"ok": true, "struck": false, "overwritten": true, "active_text": under}

	tok["struck"] = true
	tok["is_struck"] = true
	tok["alive"] = false

	# 若存在再生词根尚未被划除，非词根词块进入再生计时
	var root_idx: int = int(tok.get("regen_root_index", 0))
	var has_active_regen_root: bool = false
	for i in range(_board_tokens.size()):
		var rt: Dictionary = _board_tokens[i]
		if str(rt.get("obstacle", "")) == "OBS_REGEN" and not _is_token_struck(rt):
			has_active_regen_root = true
			root_idx = i
			break
	if has_active_regen_root and board_idx != root_idx:
		tok["regen_timer"] = float(tok.get("regen_delay", 2.6))

	return {"ok": true, "struck": true, "retracted": false, "audio_cue": "FOLEY_PEN_STRIKE_COMMIT"}


func _fallback_apply_reorder(from_idx: int, to_idx: int) -> Dictionary:
	var src_tok: Dictionary = _board_tokens[from_idx]
	if str(src_tok.get("obstacle", "")) == "OBS_BOLT" or bool(src_tok.get("locked", false)):
		return {"ok": false, "blocked": true, "blocked_by": "OBS_BOLT", "audio_cue": "FOLEY_BOLT_CLANK"}
	var moved: Dictionary = _board_tokens.pop_at(from_idx)
	_board_tokens.insert(to_idx, moved)
	_sync_board_token_aliases()
	return {"ok": true, "reordered": true, "from_idx": from_idx, "to_idx": to_idx}


func _fallback_tick_obstacles(delta: float) -> Array:
	var events: Array = []
	var root_alive: bool = false
	for tok: Dictionary in _board_tokens:
		if str(tok.get("obstacle", "")) == "OBS_REGEN" and not _is_token_struck(tok):
			root_alive = true
			break
	for i in range(_board_tokens.size()):
		var tok2: Dictionary = _board_tokens[i]
		var rem: float = float(tok2.get("regen_timer", 0.0))
		if rem <= 0.0:
			continue
		if not root_alive:
			tok2["regen_timer"] = 0.0
			continue
		rem -= delta
		if rem <= 0.0:
			tok2["regen_timer"] = 0.0
			tok2["struck"] = false
			tok2["is_struck"] = false
			tok2["alive"] = true
			events.append({"event": "regenerated", "index": i})
		else:
			tok2["regen_timer"] = rem
	return events


func _fallback_update_wedge(pull_delta: float, holding: bool) -> Dictionary:
	var prev_gap: float = float(_seam_state.get("seam_gap", 0.0))
	var already_locked: bool = bool(_seam_state.get("locked", false))
	if already_locked:
		return {"seam_gap": maxf(prev_gap, WEDGE_SEAM_THRESHOLD), "locked": true, "seam_locked": true, "snapped_back": false}
	var next_gap: float = clampf(prev_gap + pull_delta, 0.0, 1.0)
	if next_gap >= WEDGE_SEAM_THRESHOLD:
		return {"seam_gap": next_gap, "locked": true, "seam_locked": true, "snapped_back": false}
	if not holding:
		return {"seam_gap": 0.0, "locked": false, "seam_locked": false, "snapped_back": next_gap > 0.0}
	return {"seam_gap": next_gap, "locked": false, "seam_locked": false, "snapped_back": false}


func _fallback_evaluate_marquee(box_rect: Rect2, token_rects: Array, hold_ms: int, key_mode: bool) -> Dictionary:
	if not key_mode and hold_ms < 280:
		return {"active": false, "selected_indices": [], "breaks_magnet": false}
	var norm_box: Rect2 = box_rect.abs()
	var sel: Array = []
	for i in range(token_rects.size()):
		var item: Variant = token_rects[i]
		if item is Rect2 and norm_box.intersects((item as Rect2).abs(), true):
			sel.append(i)
		elif item is Dictionary:
			var r: Variant = (item as Dictionary).get("rect", Rect2())
			if r is Rect2 and norm_box.intersects((r as Rect2).abs(), true):
				sel.append(int((item as Dictionary).get("index", i)))
	return {"active": true, "selected_indices": sel, "breaks_magnet": sel.size() >= 2}


func _fallback_apply_marquee_strike(selected_indices: Array) -> Dictionary:
	if selected_indices.size() == 1:
		var single_idx: int = int(selected_indices[0])
		if single_idx >= 0 and single_idx < _board_tokens.size():
			if str(_board_tokens[single_idx].get("obstacle", "")) == "OBS_MAGNET_CLING":
				return {"ok": false, "applied": false, "snapped_back": true, "blocked_by": "OBS_MAGNET_CLING"}
	var struck_list: Array = []
	var breaks_magnet: bool = selected_indices.size() >= 2
	for raw_i: Variant in selected_indices:
		var idx: int = int(raw_i)
		if idx < 0 or idx >= _board_tokens.size():
			continue
		var tok: Dictionary = _board_tokens[idx]
		if str(tok.get("obstacle", "")) == "OBS_BOLT" or bool(tok.get("locked", false)):
			continue
		if selected_indices.size() >= 2:
			tok["barrier_broken"] = true
			tok["magnet_broken"] = true
		tok["struck"] = true
		tok["is_struck"] = true
		tok["alive"] = false
		struck_list.append(idx)
	return {"ok": not struck_list.is_empty(), "applied": not struck_list.is_empty(), "breaks_magnet": breaks_magnet, "struck_indices": struck_list}


func _fallback_step_corral(tok: Dictionary, pointer_pos: Vector2, extents: Vector2, delta: float) -> Dictionary:
	if bool(tok.get("tap_replace_drag", false)):
		tok["corralled"] = true
		return {"corralled": true, "pos": tok.get("pos_2d", Vector2.ZERO)}
	var cur_pos: Vector2 = tok.get("pos_2d", Vector2.ZERO) as Vector2 if tok.get("pos_2d") is Vector2 else Vector2.ZERO
	var diff: Vector2 = cur_pos - pointer_pos
	var dist: float = diff.length()
	if dist < SHY_FLEE_RADIUS:
		var dir: Vector2 = diff.normalized() if dist > 0.0001 else Vector2.RIGHT
		cur_pos += dir * maxf(delta, 0.016) * 1.6
	var safe_ext: Vector2 = Vector2(maxf(extents.x, 0.2), maxf(extents.y, 0.2))
	cur_pos = cur_pos.clamp(-safe_ext, safe_ext)
	tok["pos_2d"] = cur_pos
	var at_corner: bool = absf(cur_pos.x) >= safe_ext.x - 0.05 or absf(cur_pos.y) >= safe_ext.y - 0.05
	if at_corner:
		tok["corralled"] = true
	return {"corralled": bool(tok.get("corralled", false)), "pos": cur_pos}


func _fallback_update_imprint(holding: bool, delta: float, cursor_stage: int, is_decoy: bool) -> Dictionary:
	if cursor_stage < IMPRINT_MIN_CURSOR_STAGE:
		return {"imprinted": false, "completed": false, "blocked_by_stage": true, "required_stage": IMPRINT_MIN_CURSOR_STAGE, "penalty": false}
	if is_decoy:
		return {"imprinted": false, "completed": false, "decoy_slid_back": true, "penalty": false}
	if not holding:
		return {"imprinted": false, "completed": false, "hold_sec": 0.0, "progress": 0.0, "penalty": false}
	var prev_hold: float = float(_imprint_state.get("hold_sec", 0.0))
	var next_hold: float = prev_hold + maxf(delta, 0.0)
	var done: bool = next_hold >= IMPRINT_HOLD_SEC - 0.0001
	return {
		"imprinted": done,
		"completed": done,
		"hold_sec": next_hold,
		"progress": clampf(next_hold / IMPRINT_HOLD_SEC, 0.0, 1.0),
		"imprint_text": "我",
		"penalty": false,
	}
