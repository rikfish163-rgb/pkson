class_name VerbWedgeMarquee
extends RefCounted
## VERB_WEDGE（撑缝插词）与 VERB_MARQUEE（长按/M键拉框多选）及三类障碍：
## OBS_ELASTIC_SEAM、OBS_MAGNET_CLING、OBS_PARTICLE_BARRIER 纯逻辑物理规则引擎。

const VERB_WEDGE: String = "VERB_WEDGE"
const VERB_MARQUEE: String = "VERB_MARQUEE"

const OBS_ELASTIC_SEAM: String = "OBS_ELASTIC_SEAM"
const OBS_MAGNET_CLING: String = "OBS_MAGNET_CLING"
const OBS_PARTICLE_BARRIER: String = "OBS_PARTICLE_BARRIER"
const OBS_BOLT: String = "OBS_BOLT"

const WEDGE_SEAM_THRESHOLD: float = 0.55
const MARQUEE_LONG_PRESS_MS: int = 280
const HITSTOP_DURATION_SEC: float = 0.035

const CUE_WEDGE_STRETCH: String = "FOLEY_WEDGE_CREAK_STRETCH"
const CUE_WEDGE_LOCK: String = "FOLEY_WEDGE_PERIOD_LOCK"
const CUE_SPRING_BACK: String = "FOLEY_WOOD_SPRING_BACK"
const CUE_MARQUEE_HUM: String = "FOLEY_MARQUEE_HUM"
const CUE_THREAD_TENSION: String = "FOLEY_THREAD_TENSION"
const CUE_THREAD_SNAP: String = "FOLEY_THREAD_SNAP"
const CUE_STRIKE_COMMIT: String = "FOLEY_PEN_STRIKE_COMMIT"


func make_seam_state(seam_index: int = 0, obstacle: String = OBS_ELASTIC_SEAM) -> Dictionary:
	## 构造初始字缝状态字典。
	return _build_wedge_dict(seam_index, obstacle, 0.0, false, false, false, false, 0.0, 0.0, "")


func update_wedge(seam_state: Dictionary, pull_delta: float, holding: bool, delta: float) -> Dictionary:
	## 更新撑缝状态：seam_gap >= 0.55 即卡扣锁死允许插词；未达 0.55 松手则弹性回弹（snapped_back: true）。
	var obstacle: String = str(seam_state.get("obstacle", OBS_ELASTIC_SEAM))
	var seam_index: int = int(seam_state.get("seam_index", seam_state.get("index", 0)))
	var prev_gap: float = clampf(float(seam_state.get("seam_gap", seam_state.get("gap", 0.0))), 0.0, 1.0)
	var already_locked: bool = bool(seam_state.get("locked", seam_state.get("seam_locked", false)))
	var prev_snapped: bool = bool(seam_state.get("snapped_back", false))
	var was_holding: bool = bool(seam_state.get("holding", false))
	var elapsed: float = float(seam_state.get("elapsed", 0.0)) + maxf(delta, 0.0)

	if already_locked:
		var locked_gap: float = clampf(maxf(prev_gap, WEDGE_SEAM_THRESHOLD), 0.0, 1.0)
		return _build_wedge_dict(seam_index, obstacle, locked_gap, holding, true, false, false, 0.0, elapsed, "")

	if holding:
		var next_gap: float = clampf(prev_gap + pull_delta, 0.0, 1.0)
		if next_gap >= WEDGE_SEAM_THRESHOLD:
			return _build_wedge_dict(seam_index, obstacle, next_gap, true, true, true, false, 0.0, elapsed, CUE_WEDGE_LOCK)
		var stretch_cue: String = CUE_WEDGE_STRETCH if pull_delta > 0.0 else ""
		return _build_wedge_dict(seam_index, obstacle, next_gap, true, false, false, false, 0.0, elapsed, stretch_cue)

	var candidate_gap: float = clampf(prev_gap + maxf(pull_delta, 0.0), 0.0, 1.0)
	if candidate_gap >= WEDGE_SEAM_THRESHOLD:
		return _build_wedge_dict(seam_index, obstacle, candidate_gap, false, true, true, false, 0.0, elapsed, CUE_WEDGE_LOCK)

	var triggered_snap: bool = (candidate_gap > 0.0) or was_holding
	var snapped_back: bool = triggered_snap or prev_snapped
	var pre_snap: float = candidate_gap if triggered_snap else float(seam_state.get("pre_snap_gap", 0.0))
	var snap_cue: String = CUE_SPRING_BACK if triggered_snap else ""
	return _build_wedge_dict(seam_index, obstacle, 0.0, false, false, false, snapped_back, pre_snap, elapsed, snap_cue)


func _build_wedge_dict(
	seam_index: int, obstacle: String, seam_gap: float, holding: bool, locked: bool,
	just_locked: bool, snapped_back: bool, pre_snap_gap: float, elapsed: float, audio_cue: String
) -> Dictionary:
	return {
		"verb": VERB_WEDGE, "seam_index": seam_index, "obstacle": obstacle,
		"seam_gap": seam_gap, "gap": seam_gap, "threshold": WEDGE_SEAM_THRESHOLD,
		"holding": holding, "locked": locked, "seam_locked": locked, "just_locked": just_locked,
		"can_insert": locked, "insert_allowed": locked, "snapped_back": snapped_back,
		"barrier_broken": locked, "pre_snap_gap": pre_snap_gap, "elapsed": elapsed, "audio_cue": audio_cue,
	}


func evaluate_marquee_select(box_rect: Rect2, token_rects: Array, hold_ms: int, key_mode: bool = false) -> Dictionary:
	## 判定框选激活与命中词块：需 hold_ms >= 280 或键盘 M 模式（key_mode == true）；多选可挣断磁吸。
	var norm_box: Rect2 = box_rect.abs()
	var active: bool = key_mode or (hold_ms >= MARQUEE_LONG_PRESS_MS)
	var selected_indices: Array = []

	if not active:
		return {
			"verb": VERB_MARQUEE, "active": false, "activated": false, "valid": false,
			"key_mode": key_mode, "hold_ms": hold_ms, "required_hold_ms": MARQUEE_LONG_PRESS_MS,
			"box_rect": norm_box, "selected_indices": selected_indices, "count": 0,
			"breaks_magnet": false, "snapped_back": false, "reason": "HOLD_TOO_SHORT", "audio_cue": "",
		}

	var has_dict_meta: bool = false
	var dict_tokens: Array = []

	for i in range(token_rects.size()):
		var raw_item: Variant = token_rects[i]
		if raw_item is Rect2:
			var t_rect: Rect2 = (raw_item as Rect2).abs()
			if norm_box.intersects(t_rect, true):
				selected_indices.append(i)
		elif raw_item is Dictionary:
			has_dict_meta = true
			var d: Dictionary = raw_item
			dict_tokens.append(d)
			var idx: int = int(d.get("index", i))
			var boxable: bool = bool(d.get("boxable", true)) and not bool(d.get("struck", false))
			var raw_rect: Variant = d.get("rect", d.get("bounds", Rect2()))
			if boxable and raw_rect is Rect2:
				var d_rect: Rect2 = (raw_rect as Rect2).abs()
				if norm_box.intersects(d_rect, true):
					selected_indices.append(idx)

	var breaks_magnet: bool = false
	var single_magnet_rebound: bool = false
	if has_dict_meta and not dict_tokens.is_empty():
		var any_obs_declared: bool = false
		for raw_d in dict_tokens:
			var td: Dictionary = raw_d
			if td.has("obstacle") and str(td.get("obstacle", "")) != "":
				any_obs_declared = true
				break
		if any_obs_declared:
			var magnet_eval: Dictionary = _evaluate_magnet_group(dict_tokens, selected_indices)
			breaks_magnet = bool(magnet_eval.get("breaks_magnet", false))
			single_magnet_rebound = bool(magnet_eval.get("magnet_rebounded", false))
		else:
			breaks_magnet = selected_indices.size() >= 2
	else:
		breaks_magnet = selected_indices.size() >= 2

	var cue: String = CUE_THREAD_SNAP if breaks_magnet else (CUE_THREAD_TENSION if single_magnet_rebound else CUE_MARQUEE_HUM)
	return {
		"verb": VERB_MARQUEE, "active": true, "activated": true, "valid": not selected_indices.is_empty(),
		"key_mode": key_mode, "hold_ms": hold_ms, "required_hold_ms": MARQUEE_LONG_PRESS_MS,
		"box_rect": norm_box, "selected_indices": selected_indices, "count": selected_indices.size(),
		"breaks_magnet": breaks_magnet, "snapped_back": single_magnet_rebound,
		"reason": OBS_MAGNET_CLING if single_magnet_rebound else "", "audio_cue": cue,
	}


func apply_marquee_strike(board_tokens: Array, selected_indices: Array) -> Dictionary:
	## 应用框选划除：同时框选互吸词块可挣断 OBS_MAGNET_CLING 并连破 OBS_PARTICLE_BARRIER；单选磁吸词块回弹粘连。
	var total: int = board_tokens.size()
	var clean_selected: Array = []
	for raw_idx in selected_indices:
		var idx: int = int(raw_idx)
		if idx >= 0 and idx < total and not clean_selected.has(idx) and not _is_token_struck(board_tokens[idx]):
			clean_selected.append(idx)

	if clean_selected.is_empty():
		return _build_strike_dict(false, false, false, false, false, "", [], [], _collect_keep_indices(board_tokens), board_tokens, "")

	var magnet_eval: Dictionary = _evaluate_magnet_group(board_tokens, clean_selected)
	var breaks_magnet: bool = bool(magnet_eval.get("breaks_magnet", false))
	if bool(magnet_eval.get("magnet_rebounded", false)):
		var raw_reb: Variant = magnet_eval.get("rebounded_indices", [])
		var reb_indices: Array = raw_reb if raw_reb is Array else clean_selected.duplicate()
		return _build_strike_dict(false, false, false, true, true, OBS_MAGNET_CLING, [], reb_indices, _collect_keep_indices(board_tokens), board_tokens, CUE_THREAD_TENSION)

	var is_combo_marquee: bool = clean_selected.size() >= 2
	var struck_indices: Array = []
	var blocked_indices: Array = []
	var any_barrier_broken: bool = false
	var primary_block_reason: String = ""

	for raw_idx in clean_selected:
		var idx: int = int(raw_idx)
		var item: Variant = board_tokens[idx]
		if item is Dictionary:
			var tok: Dictionary = item
			var obs: String = _get_token_obstacle(tok)
			var is_bolted: bool = (obs == OBS_BOLT and bool(tok.get("locked", true))) or bool(tok.get("bolted", false))
			var strikeable: bool = bool(tok.get("strikeable", true))
			if is_bolted or not strikeable:
				blocked_indices.append(idx)
				if primary_block_reason == "":
					primary_block_reason = OBS_BOLT if is_bolted else "NOT_STRIKEABLE"
				continue
			if obs == OBS_PARTICLE_BARRIER:
				if is_combo_marquee:
					tok["barrier_broken"] = true
					any_barrier_broken = true
				else:
					var barrier_check: Dictionary = check_particle_barrier(tok, bool(tok.get("seam_locked", false)))
					if bool(barrier_check.get("blocked", false)):
						blocked_indices.append(idx)
						if primary_block_reason == "":
							primary_block_reason = OBS_PARTICLE_BARRIER
						continue
			if obs == OBS_MAGNET_CLING and breaks_magnet:
				tok["magnet_broken"] = true
			_mark_token_struck(tok)
			struck_indices.append(idx)
		else:
			struck_indices.append(idx)

	var applied: bool = not struck_indices.is_empty()
	if applied and (breaks_magnet or is_combo_marquee):
		for i in range(total):
			var raw_tok: Variant = board_tokens[i]
			if raw_tok is Dictionary:
				var b_tok: Dictionary = raw_tok
				if _get_token_obstacle(b_tok) == OBS_PARTICLE_BARRIER and not bool(b_tok.get("barrier_broken", false)):
					b_tok["barrier_broken"] = true
					any_barrier_broken = true

	var keep_indices: Array = _collect_keep_indices(board_tokens, struck_indices)
	var blocked: bool = not applied and not blocked_indices.is_empty()
	var cue: String = CUE_THREAD_SNAP if (breaks_magnet and applied) else (CUE_STRIKE_COMMIT if applied else (CUE_SPRING_BACK if blocked else ""))
	var reason: String = primary_block_reason if blocked else ""
	return _build_strike_dict(applied, breaks_magnet and applied, any_barrier_broken, false, blocked, reason, struck_indices, blocked_indices, keep_indices, board_tokens, cue)


func _build_strike_dict(
	applied: bool,
	breaks_magnet: bool,
	barrier_broken: bool,
	snapped_back: bool,
	blocked: bool,
	reason: String,
	struck_indices: Array,
	blocked_indices: Array,
	keep_indices: Array,
	board_tokens: Array,
	audio_cue: String
) -> Dictionary:
	return {
		"ok": applied,
		"applied": applied,
		"verb": VERB_MARQUEE,
		"breaks_magnet": breaks_magnet,
		"barrier_broken": barrier_broken,
		"snapped_back": snapped_back,
		"clung_back": snapped_back,
		"rebounded": snapped_back,
		"blocked": blocked,
		"reason": reason,
		"blocked_by": reason,
		"struck_indices": struck_indices,
		"blocked_indices": blocked_indices,
		"keep_indices": keep_indices,
		"board_tokens": board_tokens,
		"hitstop_sec": HITSTOP_DURATION_SEC if applied else 0.0,
		"audio_cue": audio_cue,
	}


func check_particle_barrier(token_state: Dictionary, seam_locked: bool) -> Dictionary:
	## 检查虚词屏障（OBS_PARTICLE_BARRIER）：未撑缝锁开且未框选连破前阻挡直接划除。
	var obs: String = _get_token_obstacle(token_state)
	var has_barrier: bool = (obs == OBS_PARTICLE_BARRIER) or bool(token_state.get("particle_barrier", false))
	if not has_barrier:
		return {"blocked": false, "reason": "", "blocked_by": "", "obstacle": obs, "barrier_active": false, "barrier_broken": true, "seam_locked": seam_locked, "can_strike": true, "audio_cue": ""}

	var cleared: bool = (
		seam_locked
		or bool(token_state.get("seam_locked", false))
		or bool(token_state.get("barrier_broken", false))
		or bool(token_state.get("barrier_cleared", false))
		or bool(token_state.get("marquee_broken", false))
	)
	if cleared:
		var locked_flag: bool = seam_locked or bool(token_state.get("seam_locked", false))
		return {"blocked": false, "reason": "", "blocked_by": "", "obstacle": OBS_PARTICLE_BARRIER, "barrier_active": false, "barrier_broken": true, "seam_locked": locked_flag, "can_strike": true, "audio_cue": ""}

	return {"blocked": true, "reason": OBS_PARTICLE_BARRIER, "blocked_by": OBS_PARTICLE_BARRIER, "obstacle": OBS_PARTICLE_BARRIER, "barrier_active": true, "barrier_broken": false, "seam_locked": false, "can_strike": false, "audio_cue": CUE_SPRING_BACK}


func _evaluate_magnet_group(tokens: Array, selected_indices: Array) -> Dictionary:
	var active_magnet_indices: Array = []
	var selected_magnet_indices: Array = []

	for i in range(tokens.size()):
		var raw_tok: Variant = tokens[i]
		if not (raw_tok is Dictionary):
			continue
		var tok: Dictionary = raw_tok
		var tok_idx: int = int(tok.get("index", i))
		if _is_token_struck(tok) or bool(tok.get("magnet_broken", false)):
			continue
		if _get_token_obstacle(tok) == OBS_MAGNET_CLING:
			active_magnet_indices.append(tok_idx)
			if selected_indices.has(tok_idx):
				selected_magnet_indices.append(tok_idx)

	if selected_magnet_indices.is_empty():
		return {"breaks_magnet": false, "magnet_rebounded": false, "rebounded_indices": []}
	if selected_indices.size() < 2:
		return {"breaks_magnet": false, "magnet_rebounded": true, "rebounded_indices": selected_magnet_indices}

	for i in range(tokens.size()):
		var raw_tok: Variant = tokens[i]
		if not (raw_tok is Dictionary):
			continue
		var tok: Dictionary = raw_tok
		var tok_idx: int = int(tok.get("index", i))
		if not selected_magnet_indices.has(tok_idx):
			continue
		var partner_raw: Variant = tok.get("magnet_partner", tok.get("partner_index", tok.get("cling_to", null)))
		if partner_raw != null:
			var partner_idx: int = int(partner_raw)
			if partner_idx >= 0 and partner_idx != tok_idx and not selected_indices.has(partner_idx):
				return {"breaks_magnet": false, "magnet_rebounded": true, "rebounded_indices": selected_magnet_indices}

	if active_magnet_indices.size() >= 2 and selected_magnet_indices.size() < 2:
		return {"breaks_magnet": false, "magnet_rebounded": true, "rebounded_indices": selected_magnet_indices}
	return {"breaks_magnet": true, "magnet_rebounded": false, "rebounded_indices": []}


func _get_token_obstacle(tok: Dictionary) -> String:
	var raw_obs: Variant = tok.get("obstacle", "")
	if raw_obs != null and str(raw_obs) != "":
		return str(raw_obs)
	var raw_list: Variant = tok.get("obstacles", null)
	if raw_list is Array:
		var arr: Array = raw_list
		if not arr.is_empty() and arr[0] != null:
			return str(arr[0])
	return ""


func _is_token_struck(item: Variant) -> bool:
	if item is Dictionary:
		var tok: Dictionary = item
		if bool(tok.get("struck", false)):
			return true
		if tok.has("alive") and not bool(tok.get("alive", true)):
			return true
		if str(tok.get("state", "")) == "STRUCK":
			return true
	return false


func _mark_token_struck(tok: Dictionary) -> void:
	tok["struck"] = true
	if tok.has("alive"):
		tok["alive"] = false
	if tok.has("kept"):
		tok["kept"] = false
	if tok.has("state"):
		tok["state"] = "STRUCK"


func _collect_keep_indices(board_tokens: Array, extra_struck: Array = []) -> Array:
	var kept: Array = []
	for i in range(board_tokens.size()):
		if extra_struck.has(i):
			continue
		if not _is_token_struck(board_tokens[i]):
			kept.append(i)
	return kept
