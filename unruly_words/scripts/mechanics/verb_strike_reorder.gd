class_name VerbStrikeReorder
extends RefCounted
## Pure mechanics engine for VERB_STRIKE, VERB_REORDER, OBS_REGEN, OBS_BOLT, and OBS_OVERWRITE (v8.0.6).

const VERB_STRIKE: String = "VERB_STRIKE"
const VERB_REORDER: String = "VERB_REORDER"
const OBS_REGEN: String = "OBS_REGEN"
const OBS_BOLT: String = "OBS_BOLT"
const OBS_OVERWRITE: String = "OBS_OVERWRITE"

const MIN_SPEED_THRESHOLD: float = 0.0
const MIN_SPAN_COVERAGE: float = 0.38
const REVERSIBLE_BACK_RATIO: float = 0.45
const DEFAULT_REGEN_DELAY: float = 2.6
const DEFAULT_OVERWRITE_LOCK_DELAY: float = 1.2
const LOCAL_HITSTOP_SEC: float = 0.035

const AUDIO_BOLT_CLANK: String = "FOLEY_BOLT_CLANK"
const AUDIO_STRIKE_COMMIT: String = "FOLEY_PEN_STRIKE_COMMIT"
const AUDIO_STRIKE_RETREAT: String = "FOLEY_PEN_STRIKE_RETREAT"
const AUDIO_REGEN_SPRING: String = "FOLEY_WOOD_SPRING_BACK"
const AUDIO_OVERWRITE_REVEAL: String = "FOLEY_PAPER_UNFOLD"
const AUDIO_REORDER_DROP: String = "FOLEY_WOOD_TILE_DROP"

const _UNDERLYING_KEYS: Array[String] = [
	"underlying_text", "overwrite_text", "reveal_text", "revealed_text",
	"rewritten_text", "rewrite_text", "new_text", "after_text", "bottom_text",
	"layer_back_text", "hidden_text", "under_text", "inner_text", "real_text",
	"true_text", "sub_text", "base_text", "alt_text", "replacement_text",
	"target_text", "next_text", "flip_back_text",
]


func evaluate_strike(stroke: Dictionary, token_state: Dictionary) -> Dictionary:
	var speed: float = _extract_speed(stroke)
	var coverage: float = _extract_span_coverage(stroke, token_state)
	var back_ratio: float = _extract_back_ratio(stroke)

	if back_ratio >= REVERSIBLE_BACK_RATIO:
		return _make_eval_result(true, false, false, true, false, "", "retracted", AUDIO_STRIKE_RETREAT, 0.0, speed, coverage, back_ratio)
	if _is_bolted(token_state):
		return _make_eval_result(false, false, false, false, true, OBS_BOLT, OBS_BOLT, AUDIO_BOLT_CLANK, 0.0, speed, coverage, back_ratio)
	if _has_obstacle(token_state, OBS_OVERWRITE) and _bool_val(token_state, "overwrite_locked", false):
		var locked_res: Dictionary = _make_eval_result(false, false, _is_token_struck(token_state), false, true, OBS_OVERWRITE, "overwrite_locked", "", 0.0, speed, coverage, back_ratio)
		locked_res["locked"] = true
		locked_res["overwrite_locked"] = true
		return locked_res
	if not _is_strikeable(token_state):
		return _make_eval_result(false, false, _is_token_struck(token_state), false, true, "NON_STRIKEABLE", "non_strikeable", "", 0.0, speed, coverage, back_ratio)
	if speed < MIN_SPEED_THRESHOLD or coverage < MIN_SPAN_COVERAGE:
		return _make_eval_result(false, false, false, false, false, "", "insufficient_span_coverage", "", 0.0, speed, coverage, back_ratio)

	var is_overwrite: bool = _has_obstacle(token_state, OBS_OVERWRITE)
	var ow_stage: int = _int_val(token_state, "overwrite_stage", 0)
	var is_first_peel: bool = is_overwrite and ow_stage == 0
	var will_strike: bool = not is_overwrite or (ow_stage >= 1 and not _has_underlying_text(token_state, stroke))
	var cue: String = AUDIO_OVERWRITE_REVEAL if is_first_peel else AUDIO_STRIKE_COMMIT
	var res: Dictionary = _make_eval_result(true, true, will_strike, false, false, "", "overwrite_reveal" if is_first_peel else "strike_committed", cue, LOCAL_HITSTOP_SEC, speed, coverage, back_ratio)
	res["overwritten"] = is_overwrite
	return res


func apply_strike(board_tokens: Array, token_idx: int, stroke: Dictionary) -> Dictionary:
	_ensure_token_indices(board_tokens)
	if token_idx < 0 or token_idx >= board_tokens.size() or not (board_tokens[token_idx] is Dictionary):
		return {"ok": false, "applied": false, "committed": false, "struck": false, "retracted": false, "blocked": false, "blocked_by": "", "reason": "invalid_token_index", "token_idx": token_idx, "penalty": false}

	var token: Dictionary = board_tokens[token_idx]
	var effective_stroke: Dictionary = {"span_coverage": 1.0, "speed": 0.0, "back_ratio": 0.0} if stroke.is_empty() else stroke
	var eval_res: Dictionary = evaluate_strike(effective_stroke, token)
	eval_res["token_idx"] = token_idx
	if not _bool_val(eval_res, "committed", false):
		eval_res["applied"] = false
		return eval_res

	var chained_targets: Array[int] = _collect_chained_targets(board_tokens, token_idx, effective_stroke)
	var struck_indices: Array[int] = []
	for target_i: int in chained_targets:
		if not (board_tokens[target_i] is Dictionary):
			continue
		var t_dict: Dictionary = board_tokens[target_i]
		if target_i != token_idx and (_is_bolted(t_dict) or not _is_strikeable(t_dict)):
			continue
		_apply_single_token_strike(board_tokens, target_i, t_dict, effective_stroke, chained_targets, eval_res)
		if _is_token_struck(t_dict):
			struck_indices.append(target_i)

	_cancel_orphaned_regens(board_tokens)
	eval_res["applied"] = true
	eval_res["struck"] = _is_token_struck(token)
	eval_res["struck_indices"] = struck_indices
	eval_res["regen_pending"] = _bool_val(token, "regen_pending", false)
	eval_res["regen_delay"] = _float_val(token, "regen_timer", 0.0)
	eval_res["text"] = _str_val(token, "text", "")
	eval_res["keep_indices"] = _collect_keep_indices(board_tokens)
	return eval_res


func apply_reorder(board_tokens: Array, from_idx: int, to_idx: int) -> Dictionary:
	_ensure_token_indices(board_tokens)
	var count: int = board_tokens.size()
	if from_idx < 0 or from_idx >= count or to_idx < 0 or to_idx >= count:
		return {"ok": false, "applied": false, "committed": false, "reordered": false, "blocked": false, "blocked_by": "", "reason": "index_out_of_bounds", "from_idx": from_idx, "to_idx": to_idx, "penalty": false}

	if board_tokens[from_idx] is Dictionary:
		var from_tok: Dictionary = board_tokens[from_idx]
		if _is_bolted(from_tok):
			return {"ok": false, "applied": false, "committed": false, "reordered": false, "blocked": true, "blocked_by": OBS_BOLT, "reason": OBS_BOLT, "audio_cue": AUDIO_BOLT_CLANK, "from_idx": from_idx, "to_idx": to_idx, "penalty": false}
		if not _bool_val(from_tok, "draggable", true):
			return {"ok": false, "applied": false, "committed": false, "reordered": false, "blocked": true, "blocked_by": "NON_DRAGGABLE", "reason": "non_draggable", "audio_cue": "", "from_idx": from_idx, "to_idx": to_idx, "penalty": false}

	if from_idx == to_idx:
		return {"ok": true, "applied": false, "committed": false, "reordered": false, "blocked": false, "blocked_by": "", "bypassed_bolt": false, "audio_cue": "", "from_idx": from_idx, "to_idx": to_idx, "board_tokens": board_tokens, "order": _collect_texts(board_tokens), "keep_indices": _collect_keep_indices(board_tokens), "penalty": false}

	var bypassed_bolt: bool = false
	for i: int in range(mini(from_idx, to_idx), maxi(from_idx, to_idx) + 1):
		if i != from_idx and board_tokens[i] is Dictionary and _is_bolted(board_tokens[i]):
			bypassed_bolt = true
			break

	var moved: Variant = board_tokens.pop_at(from_idx)
	board_tokens.insert(to_idx, moved)
	for i: int in range(board_tokens.size()):
		if board_tokens[i] is Dictionary:
			(board_tokens[i] as Dictionary)["slot_index"] = i
	return {"ok": true, "applied": true, "committed": true, "reordered": true, "blocked": false, "blocked_by": "", "bypassed_bolt": bypassed_bolt, "audio_cue": AUDIO_REORDER_DROP, "from_idx": from_idx, "to_idx": to_idx, "board_tokens": board_tokens, "order": _collect_texts(board_tokens), "keep_indices": _collect_keep_indices(board_tokens), "penalty": false}


func tick_obstacles(board_tokens: Array, delta: float) -> Array:
	var events: Array = []
	if delta <= 0.0:
		return events
	_cancel_orphaned_regens(board_tokens)
	for i: int in range(board_tokens.size()):
		if not (board_tokens[i] is Dictionary):
			continue
		var token: Dictionary = board_tokens[i]
		var timer_val: float = _float_val(token, "regen_timer", 0.0)
		if _bool_val(token, "regen_pending", false) or (timer_val > 0.0 and _is_token_struck(token)):
			var root_slot: int = _resolve_regen_root_slot(board_tokens, i, token)
			if _is_root_eliminated(board_tokens, i, root_slot):
				token["regen_pending"] = false
				token["regen_timer"] = 0.0
			else:
				var rem: float = (timer_val if timer_val > 0.0 else DEFAULT_REGEN_DELAY) - delta
				if rem <= 0.0:
					token["regen_pending"] = false
					token["regen_timer"] = 0.0
					token["struck"] = false
					token["is_struck"] = false
					token["alive"] = true
					token["regen_count"] = _int_val(token, "regen_count", 0) + 1
					events.append({"type": "regen", "event": OBS_REGEN, "obstacle": OBS_REGEN, "index": i, "token_idx": i, "text": _str_val(token, "text", ""), "regenerated": true, "audio_cue": AUDIO_REGEN_SPRING})
				else:
					token["regen_timer"] = rem
		if _has_obstacle(token, OBS_OVERWRITE) and _int_val(token, "overwrite_stage", 0) == 1 and not _bool_val(token, "overwrite_locked", false):
			var lock_rem: float = _float_val(token, "overwrite_lock_timer", DEFAULT_OVERWRITE_LOCK_DELAY) - delta
			if lock_rem <= 0.0:
				token["overwrite_lock_timer"] = 0.0
				token["overwrite_stage"] = 2
				token["overwrite_locked"] = true
				token["stabilized"] = true
				token["locked"] = true
				events.append({"type": "overwrite_locked", "event": OBS_OVERWRITE, "obstacle": OBS_OVERWRITE, "index": i, "token_idx": i, "text": _str_val(token, "text", ""), "locked": true, "overwrite_locked": true})
			else:
				token["overwrite_lock_timer"] = lock_rem
	return events


static func _make_eval_result(ok: bool, committed: bool, struck: bool, retracted: bool, blocked: bool, blocked_by: String, reason: String, cue: String, hitstop: float, speed: float, coverage: float, back_ratio: float) -> Dictionary:
	return {"ok": ok, "valid": committed, "committed": committed, "should_strike": struck, "struck": struck, "retracted": retracted, "blocked": blocked, "blocked_by": blocked_by, "reason": reason, "audio_cue": cue, "hitstop_sec": hitstop, "speed": speed, "span_coverage": coverage, "back_ratio": back_ratio, "penalty": false}


func _apply_single_token_strike(board_tokens: Array, target_i: int, token: Dictionary, stroke: Dictionary, chained_targets: Array[int], out_res: Dictionary) -> void:
	if _has_obstacle(token, OBS_OVERWRITE):
		var stage: int = _int_val(token, "overwrite_stage", 0)
		var has_under: bool = _has_underlying_text(token, stroke)
		if stage == 0:
			var old_text: String = _str_val(token, "text", "")
			token["surface_text"] = old_text
			if has_under:
				var next_txt: String = _get_underlying_text(token, stroke)
				token["text"] = next_txt
				if token.has("active_text"):
					token["active_text"] = next_txt
			token["overwritten"] = true
			token["revealed"] = true
			token["overwrite_stage"] = 1
			token["overwrite_hits"] = 1
			token["overwrite_lock_timer"] = _float_val(token, "overwrite_lock_delay", DEFAULT_OVERWRITE_LOCK_DELAY)
			token["struck"] = false
			token["is_struck"] = false
			token["alive"] = true
			if _bool_val(token, "lock_on_reveal", false):
				token["overwrite_stage"] = 2
				token["overwrite_locked"] = true
				token["stabilized"] = true
				token["locked"] = true
			if target_i == _int_val(out_res, "token_idx", -1):
				out_res["overwritten"] = true
				out_res["revealed"] = true
				out_res["previous_text"] = old_text
				out_res["revealed_text"] = _str_val(token, "text", "")
				out_res["active_text"] = _str_val(token, "text", "")
				out_res["locked"] = _bool_val(token, "overwrite_locked", false)
				out_res["overwrite_locked"] = _bool_val(token, "overwrite_locked", false)
			return
		if stage == 1 and not _bool_val(token, "overwrite_locked", false):
			token["overwrite_stage"] = 2
			token["overwrite_hits"] = 2
			token["overwrite_lock_timer"] = 0.0
			token["overwrite_locked"] = true
			token["stabilized"] = true
			token["locked"] = true
			if not has_under or _bool_val(token, "strike_on_second", false):
				token["struck"] = true
				token["is_struck"] = true
				token["alive"] = false
			if target_i == _int_val(out_res, "token_idx", -1):
				out_res["overwritten"] = true
				out_res["revealed"] = true
				out_res["locked"] = true
				out_res["overwrite_locked"] = true
				out_res["stabilized"] = true
			return

	token["struck"] = true
	token["is_struck"] = true
	token["alive"] = false
	if _should_schedule_regen(board_tokens, target_i, token, stroke, chained_targets):
		var delay: float = _float_val(token, "regen_delay", DEFAULT_REGEN_DELAY)
		token["regen_pending"] = true
		token["regen_timer"] = delay if delay > 0.0 else DEFAULT_REGEN_DELAY
	else:
		token["regen_pending"] = false
		token["regen_timer"] = 0.0


func _should_schedule_regen(board_tokens: Array, target_i: int, token: Dictionary, stroke: Dictionary, chained_targets: Array[int]) -> bool:
	if _bool_val(token, "is_regen_root", false) or _bool_val(token, "regen_root", false):
		return false
	if not _has_obstacle(token, OBS_REGEN) and _find_board_regen_root(board_tokens) < 0:
		return false
	var root_slot: int = _resolve_regen_root_slot(board_tokens, target_i, token)
	if root_slot == target_i or chained_targets.has(root_slot):
		return false
	if _bool_val(stroke, "one_shot_chain", false) or _bool_val(stroke, "continuous_strike", false) or _bool_val(stroke, "chain_strike", false):
		return false
	return not _is_root_eliminated(board_tokens, target_i, root_slot)


func _resolve_regen_root_slot(board_tokens: Array, token_slot: int, token: Dictionary) -> int:
	for key: String in ["regen_root_index", "regen_source_index", "root_index", "anchor_index", "regen_anchor_index"]:
		if token.has(key) and token.get(key) != null:
			var wanted_id: int = _int_val(token, key, 0)
			for s: int in range(board_tokens.size()):
				if board_tokens[s] is Dictionary:
					var sd: Dictionary = board_tokens[s]
					var orig_id: int = _int_val(sd, "orig_index", _int_val(sd, "index", s))
					if orig_id == wanted_id:
						return s
			return wanted_id
	var board_root: int = _find_board_regen_root(board_tokens)
	return board_root if (board_root >= 0 and board_root != token_slot) else 0


func _find_board_regen_root(board_tokens: Array) -> int:
	for i: int in range(board_tokens.size()):
		if board_tokens[i] is Dictionary:
			var td: Dictionary = board_tokens[i]
			if _bool_val(td, "is_regen_root", false) or _bool_val(td, "regen_root", false):
				return i
	if not board_tokens.is_empty() and board_tokens[0] is Dictionary:
		var first_tok: Dictionary = board_tokens[0]
		if _has_obstacle(first_tok, OBS_REGEN) and not first_tok.has("regen_root_index"):
			return 0
	return -1


func _is_root_eliminated(board_tokens: Array, token_slot: int, root_slot: int) -> bool:
	if root_slot < 0 or root_slot >= board_tokens.size() or root_slot == token_slot:
		return true
	return not (board_tokens[root_slot] is Dictionary) or _is_token_struck(board_tokens[root_slot])


func _cancel_orphaned_regens(board_tokens: Array) -> void:
	for i: int in range(board_tokens.size()):
		if board_tokens[i] is Dictionary:
			var td: Dictionary = board_tokens[i]
			if _bool_val(td, "regen_pending", false) or _float_val(td, "regen_timer", 0.0) > 0.0:
				if _is_root_eliminated(board_tokens, i, _resolve_regen_root_slot(board_tokens, i, td)):
					td["regen_pending"] = false
					td["regen_timer"] = 0.0


func _collect_chained_targets(board_tokens: Array, primary_idx: int, stroke: Dictionary) -> Array[int]:
	var targets: Array[int] = [primary_idx]
	for key: String in ["chained_indices", "combo_indices", "multi_indices", "indices", "target_indices", "also_struck"]:
		var arr_var: Variant = stroke.get(key, null)
		if arr_var is Array:
			for item: Variant in (arr_var as Array):
				if item is int or item is float:
					var idx: int = int(item)
					if idx >= 0 and idx < board_tokens.size() and not targets.has(idx):
						targets.append(idx)
	if _bool_val(stroke, "continuous_strike", false) or _bool_val(stroke, "one_shot_chain", false) or _bool_val(stroke, "chain_strike", false):
		if board_tokens[primary_idx] is Dictionary:
			var root_slot: int = _resolve_regen_root_slot(board_tokens, primary_idx, board_tokens[primary_idx])
			if root_slot >= 0 and root_slot < board_tokens.size() and not targets.has(root_slot):
				targets.append(root_slot)
	return targets


static func _extract_speed(stroke: Dictionary) -> float:
	for key: String in ["speed", "velocity", "swipe_speed", "stroke_speed"]:
		var val: Variant = stroke.get(key, null)
		if val is Vector2:
			return (val as Vector2).length()
		if val is Vector3:
			return (val as Vector3).length()
		if val is float or val is int:
			return absf(float(val))
	var dur: float = _float_val(stroke, "duration", 0.0)
	return absf(_float_val(stroke, "distance", 0.0)) / dur if dur > 0.0 else 0.0


static func _extract_span_coverage(stroke: Dictionary, token_state: Dictionary) -> float:
	for key: String in ["span_coverage", "coverage", "span_ratio", "progress", "end_coverage", "final_coverage", "current_coverage", "current_progress", "max_coverage", "peak_coverage"]:
		if stroke.get(key, null) is float or stroke.get(key, null) is int:
			return clampf(_float_val(stroke, key, 0.0), 0.0, 1.0)
	var width: float = _float_val(stroke, "token_width", _float_val(token_state, "width", _float_val(token_state, "token_width", 0.0)))
	for span_key: String in ["span", "stroke_span", "covered_width", "dx", "distance"]:
		if stroke.get(span_key, null) is float or stroke.get(span_key, null) is int:
			var raw_span: float = absf(_float_val(stroke, span_key, 0.0))
			return clampf(raw_span / width if width > 0.0 else raw_span, 0.0, 1.0)
	var pts_var: Variant = stroke.get("points", stroke.get("trail", null))
	if pts_var is Array and (pts_var as Array).size() >= 2:
		var min_x: float = INF
		var max_x: float = -INF
		for p: Variant in (pts_var as Array):
			if p is Vector2 or p is Vector3:
				var px: float = (p as Vector2).x if p is Vector2 else (p as Vector3).x
				min_x = minf(min_x, px)
				max_x = maxf(max_x, px)
		if max_x >= min_x:
			return clampf((max_x - min_x) / (width if width > 0.0 else 1.0), 0.0, 1.0)
	return 0.0


static func _extract_back_ratio(stroke: Dictionary) -> float:
	for key: String in ["back_ratio", "reverse_ratio", "drag_back_ratio", "retract_ratio", "retreat_ratio", "return_ratio", "backtrack_ratio"]:
		if stroke.get(key, null) is float or stroke.get(key, null) is int:
			return clampf(_float_val(stroke, key, 0.0), 0.0, 1.0)
	var peak_cov: float = _float_val(stroke, "peak_coverage", _float_val(stroke, "max_coverage", _float_val(stroke, "peak_progress", -1.0)))
	var end_cov: float = _float_val(stroke, "end_coverage", _float_val(stroke, "final_coverage", _float_val(stroke, "current_coverage", _float_val(stroke, "current_progress", -1.0))))
	if peak_cov > 0.0 and end_cov >= 0.0 and peak_cov > end_cov:
		return clampf((peak_cov - end_cov) / peak_cov, 0.0, 1.0)
	var pts_var: Variant = stroke.get("points", stroke.get("trail", null))
	if pts_var is Array and (pts_var as Array).size() >= 3 and (pts_var as Array)[0] is Vector2:
		var pts: Array = pts_var
		var start_x: float = (pts[0] as Vector2).x
		var last_x: float = (pts[pts.size() - 1] as Vector2).x
		var max_disp: float = 0.0
		var dir_sign: float = 0.0
		for p: Variant in pts:
			if p is Vector2 and absf((p as Vector2).x - start_x) > max_disp:
				max_disp = absf((p as Vector2).x - start_x)
				dir_sign = signf((p as Vector2).x - start_x)
		if max_disp > 0.0001 and dir_sign != 0.0:
			var back_dist: float = ((start_x + dir_sign * max_disp) - last_x) * dir_sign
			if back_dist > 0.0:
				return clampf(back_dist / max_disp, 0.0, 1.0)
	return 0.0


static func _has_obstacle(token_state: Dictionary, obs_id: String) -> bool:
	var single: Variant = token_state.get("obstacle", null)
	if (single is String or single is StringName) and str(single) == obs_id:
		return true
	var multi: Variant = token_state.get("obstacles", null)
	if multi is Array:
		for item: Variant in (multi as Array):
			if item != null and str(item) == obs_id:
				return true
	return false


static func _is_bolted(token_state: Dictionary) -> bool:
	if _bool_val(token_state, "unbolted", false) or _bool_val(token_state, "bolt_released", false) or _bool_val(token_state, "bolt_unlocked", false):
		return false
	return _bool_val(token_state, "bolted", false) if token_state.get("bolted", null) != null else _has_obstacle(token_state, OBS_BOLT)


static func _is_strikeable(token_state: Dictionary) -> bool:
	if not _bool_val(token_state, "strikeable", true):
		return false
	return _bool_val(token_state, "slashable", true)


static func _is_token_struck(token_state: Dictionary) -> bool:
	if _bool_val(token_state, "struck", false) or _bool_val(token_state, "is_struck", false) or _bool_val(token_state, "removed", false):
		return true
	return not _bool_val(token_state, "alive", true)


static func _has_underlying_text(token_state: Dictionary, stroke: Dictionary) -> bool:
	return _get_underlying_text(token_state, stroke) != ""


static func _get_underlying_text(token_state: Dictionary, stroke: Dictionary) -> String:
	for key: String in _UNDERLYING_KEYS:
		var sv: Variant = stroke.get(key, null)
		if (sv is String or sv is StringName) and str(sv) != "":
			return str(sv)
		var tv: Variant = token_state.get(key, null)
		if (tv is String or tv is StringName) and str(tv) != "":
			return str(tv)
	return ""


static func _ensure_token_indices(board_tokens: Array) -> void:
	for i: int in range(board_tokens.size()):
		if board_tokens[i] is Dictionary:
			var td: Dictionary = board_tokens[i]
			if td.get("index", null) == null:
				td["index"] = i
			td["slot_index"] = i


static func _collect_texts(board_tokens: Array) -> Array[String]:
	var out: Array[String] = []
	for item: Variant in board_tokens:
		if item is Dictionary:
			if not _is_token_struck(item):
				out.append(_str_val(item, "text", ""))
		elif item != null:
			out.append(str(item))
	return out


static func _collect_keep_indices(board_tokens: Array) -> Array[int]:
	var out: Array[int] = []
	for i: int in range(board_tokens.size()):
		var item: Variant = board_tokens[i]
		if item is Dictionary:
			if not _is_token_struck(item):
				var td: Dictionary = item
				out.append(_int_val(td, "orig_index", _int_val(td, "index", i)))
		else:
			out.append(i)
	return out


static func _float_val(d: Dictionary, k: String, fallback: float) -> float:
	var v: Variant = d.get(k, null)
	return float(v) if (v is float or v is int) else fallback


static func _int_val(d: Dictionary, k: String, fallback: int) -> int:
	var v: Variant = d.get(k, null)
	return int(v) if (v is int or v is float) else fallback


static func _bool_val(d: Dictionary, k: String, fallback: bool) -> bool:
	var v: Variant = d.get(k, null)
	return bool(v) if v is bool else (bool(v) if (v is int or v is float) else fallback)


static func _str_val(d: Dictionary, k: String, fallback: String) -> String:
	var v: Variant = d.get(k, null)
	return str(v) if (v is String or v is StringName) else fallback
