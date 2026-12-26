class_name VerbCorralImprint
extends RefCounted
## 玩法动词与障碍处理器：实现 VERB_CORRAL（围捕/安抚胆怯逃逸词块 OBS_SHY_FLEE）、
## OBS_ORIGAMI_FLIP（折纸双面翻转）以及 VERB_IMPRINT（Lv.5 0.8s 蓄意落笔成「我」、诱饵无惩罚滑回、「我在」平权提交）。

const VERB_CORRAL: String = "VERB_CORRAL"
const VERB_IMPRINT: String = "VERB_IMPRINT"
const OBS_SHY_FLEE: String = "OBS_SHY_FLEE"
const OBS_ORIGAMI_FLIP: String = "OBS_ORIGAMI_FLIP"

const SHY_FLEE_RADIUS: float = 0.35
const SHY_FLEE_SPEED: float = 0.85
const SHY_CORNER_MARGIN: float = 0.08

const IMPRINT_MIN_CURSOR_STAGE: int = 5
const IMPRINT_HOLD_SEC: float = 0.8
const DEFAULT_IMPRINT_TEXT: String = "我"

const AUDIO_CUE_ORIGAMI_FLIP: String = "FOLEY_PAPER_FOLD_CREASE"
const AUDIO_CUE_CORRAL_LATCH: String = "FOLEY_CORRAL_NET_LATCH"
const AUDIO_CUE_IMPRINT_STAMP: String = "FOLEY_IMPRINT_STAMP_RESONANCE"

const WO_ZAI_ALLOWED_TEXTS: Array[String] = ["我在", "我还在", "我在。", "我还在。"]
const _PLACEHOLDER_TOKENS: Array[String] = ["【　】", "【 】", "[]", "[ ]"]

var _tap_replace_drag: bool = false


func set_tap_replace_drag(enabled: bool) -> void:
	_tap_replace_drag = enabled


func is_tap_replace_drag() -> bool:
	return _tap_replace_drag


func step_corral(
	token_state: Dictionary,
	pointer_pos: Vector2,
	arena_half_extents: Vector2,
	delta: float
) -> Dictionary:
	## 推进胆怯词块（OBS_SHY_FLEE）围捕步进：
	## 指针进入 SHY_FLEE_RADIUS (0.35) 时轻柔避让并钳制在书桌棋盘边界 arena_half_extents 内；
	## 围赶至角落或处于 tap_replace_drag 模式时稳定锁定 corralled = true。
	var half_x: float = maxf(absf(arena_half_extents.x), 0.001)
	var half_y: float = maxf(absf(arena_half_extents.y), 0.001)

	var raw_pos: Vector2 = _extract_vec2(token_state.get("pos", token_state.get("position", Vector2.ZERO)))
	var pos: Vector2 = Vector2(clampf(raw_pos.x, -half_x, half_x), clampf(raw_pos.y, -half_y, half_y))

	var is_shy: bool = _is_shy_token(token_state)
	var was_corralled: bool = bool(token_state.get("corralled", false))
	var tap_mode: bool = bool(token_state.get("tap_replace_drag", _tap_replace_drag))

	var next_pos: Vector2 = pos
	var corralled: bool = was_corralled
	var fled: bool = false

	var offset: Vector2 = pos - pointer_pos
	var dist: float = offset.length()
	var corner_tol_x: float = minf(SHY_CORNER_MARGIN, half_x * 0.25)
	var corner_tol_y: float = minf(SHY_CORNER_MARGIN, half_y * 0.25)

	if not is_shy:
		fled = false
	elif was_corralled or tap_mode:
		corralled = true
		fled = false
	else:
		if dist < SHY_FLEE_RADIUS:
			var dir: Vector2 = Vector2.ZERO
			if dist > 0.0001:
				dir = offset / dist
			elif pos.length_squared() > 0.0001:
				dir = pos.normalized()
			else:
				dir = Vector2(1.0, 1.0).normalized()

			var dt: float = maxf(delta, 0.0)
			var base_speed: float = float(token_state.get("flee_speed", SHY_FLEE_SPEED))
			var proximity: float = clampf(1.0 - (dist / SHY_FLEE_RADIUS), 0.25, 1.0)
			var step_dist: float = base_speed * lerpf(0.55, 1.0, proximity) * dt
			var candidate: Vector2 = pos + dir * step_dist
			next_pos = Vector2(clampf(candidate.x, -half_x, half_x), clampf(candidate.y, -half_y, half_y))
			fled = dt > 0.0

		var reached_corner: bool = (
			absf(next_pos.x) >= (half_x - corner_tol_x - 1e-5)
			and absf(next_pos.y) >= (half_y - corner_tol_y - 1e-5)
		)
		if reached_corner and (fled or dist <= SHY_FLEE_RADIUS):
			corralled = true

	var at_corner: bool = (
		absf(next_pos.x) >= (half_x - corner_tol_x - 1e-5)
		and absf(next_pos.y) >= (half_y - corner_tol_y - 1e-5)
	)
	var newly_corralled: bool = corralled and (not was_corralled)

	var result: Dictionary = token_state.duplicate(true)
	result["verb"] = VERB_CORRAL
	result["pos"] = next_pos
	result["corralled"] = corralled
	result["fled"] = fled
	result["at_corner"] = at_corner
	result["distance"] = (next_pos - pointer_pos).length()
	result["calm_progress"] = 1.0 if corralled else float(token_state.get("calm_progress", 0.0))
	result["audio_cue"] = AUDIO_CUE_CORRAL_LATCH if newly_corralled else ""

	_sync_dict_in_place(token_state, result)
	return result


func apply_origami_flip(token_state: Dictionary) -> Dictionary:
	## 翻转折纸词块（OBS_ORIGAMI_FLIP）切换正反面文本，返回翻转状态与纸张折痕音效名。
	var raw_curr: Variant = token_state.get("active_text", token_state.get("text", ""))
	var curr_text: String = raw_curr if raw_curr is String else ("" if raw_curr == null else str(raw_curr))

	var raw_back: Variant = token_state.get("flip_back_text", null)
	var back_text: String = raw_back if raw_back is String else ""

	if token_state.has("obstacle"):
		var raw_obs: Variant = token_state.get("obstacle", null)
		var obs_str: String = raw_obs if raw_obs is String else ""
		if (obs_str != "" and obs_str != OBS_ORIGAMI_FLIP) or (obs_str == "" and back_text == ""):
			return {"flipped": false, "is_back_side": false, "active_text": curr_text, "audio_cue": ""}

	if back_text == "":
		return {"flipped": false, "is_back_side": false, "active_text": curr_text, "audio_cue": ""}

	var raw_front: Variant = token_state.get("front_text", null)
	var front_text: String = raw_front if (raw_front is String and raw_front != "") else curr_text

	var currently_back: bool = false
	if token_state.has("is_back_side"):
		currently_back = bool(token_state.get("is_back_side", false))
	elif token_state.has("flipped") and raw_front == null:
		currently_back = bool(token_state.get("flipped", false))
	else:
		currently_back = (curr_text == back_text and front_text != back_text)

	var next_back: bool = not currently_back
	var active_text: String = back_text if next_back else front_text

	var updates: Dictionary = {
		"front_text": front_text,
		"flip_back_text": back_text,
		"is_back_side": next_back,
		"flipped": true,
		"active_text": active_text,
		"text": active_text,
		"obstacle": OBS_ORIGAMI_FLIP,
		"audio_cue": AUDIO_CUE_ORIGAMI_FLIP,
	}
	_sync_dict_in_place(token_state, updates)
	return updates.duplicate(true)


func update_imprint(
	imprint_state: Dictionary,
	holding: bool,
	delta: float,
	cursor_stage: int,
	is_decoy: bool = false
) -> Dictionary:
	## 推进 VERB_IMPRINT 蓄意落笔状态机：
	## 需光标等级 >= 5（IMPRINT_MIN_CURSOR_STAGE）且连续长按 >= 0.8s（IMPRINT_HOLD_SEC）落笔成「我」（或目标印记）；
	## 若对诱饵词块尝试落印，诱饵轻柔滑回原位且零惩罚（decoy_slid_back: true, penalty: false）。
	var decoy_flag: bool = is_decoy or bool(imprint_state.get("is_decoy", false))
	var target_text: String = _resolve_imprint_target_text(imprint_state)
	var result: Dictionary = imprint_state.duplicate(true)
	result["verb"] = VERB_IMPRINT
	result["target_text"] = target_text
	result["cursor_stage"] = cursor_stage
	result["penalty"] = false

	if decoy_flag:
		if result.has("home_pos"):
			result["pos"] = result.get("home_pos")
		var slid_back: bool = holding or bool(imprint_state.get("decoy_slid_back", false)) or is_decoy
		_fill_imprint_fields(result, false, 0.0, 0.0, "", cursor_stage < IMPRINT_MIN_CURSOR_STAGE, slid_back, "")
		_sync_dict_in_place(imprint_state, result)
		return result

	if cursor_stage < IMPRINT_MIN_CURSOR_STAGE:
		_fill_imprint_fields(result, false, 0.0, 0.0, "", true, false, "")
		_sync_dict_in_place(imprint_state, result)
		return result

	if bool(imprint_state.get("imprinted", false)):
		var kept_hold: float = maxf(float(imprint_state.get("hold_sec", IMPRINT_HOLD_SEC)), IMPRINT_HOLD_SEC)
		_fill_imprint_fields(result, true, kept_hold, 1.0, target_text, false, false, AUDIO_CUE_IMPRINT_STAMP)
		result["active_text"] = target_text
		result["text"] = target_text
		_sync_dict_in_place(imprint_state, result)
		return result

	if holding:
		var prev_hold: float = maxf(float(imprint_state.get("hold_sec", imprint_state.get("elapsed", 0.0))), 0.0)
		var hold_sec: float = prev_hold + maxf(delta, 0.0)
		var completed: bool = (hold_sec + 1e-6) >= IMPRINT_HOLD_SEC
		var progress: float = 1.0 if completed else clampf(hold_sec / IMPRINT_HOLD_SEC, 0.0, 1.0)
		var out_text: String = target_text if completed else ""
		var cue: String = AUDIO_CUE_IMPRINT_STAMP if completed else ""
		_fill_imprint_fields(result, completed, hold_sec, progress, out_text, false, false, cue)
		if completed:
			result["active_text"] = target_text
			result["text"] = target_text
	else:
		_fill_imprint_fields(result, false, 0.0, 0.0, "", false, false, "")

	_sync_dict_in_place(imprint_state, result)
	return result


func is_wo_zai_commit_allowed(built_text: String) -> bool:
	## 平权允许「我在」/「我还在」/「我在。」/「我还在。」直接提交过关。
	return WO_ZAI_ALLOWED_TEXTS.has(_normalize_commit_text(built_text))


static func _fill_imprint_fields(
	out: Dictionary,
	imprinted: bool,
	hold_sec: float,
	progress: float,
	imprint_text: String,
	stage_locked: bool,
	decoy_slid_back: bool,
	audio_cue: String
) -> void:
	out["imprinted"] = imprinted
	out["completed"] = imprinted
	out["hold_sec"] = hold_sec
	out["elapsed"] = hold_sec
	out["progress"] = progress
	out["imprint_text"] = imprint_text
	out["stage_locked"] = stage_locked
	out["decoy_slid_back"] = decoy_slid_back
	out["penalty"] = false
	out["audio_cue"] = audio_cue


static func _normalize_commit_text(text: String) -> String:
	var out: String = text.replace("\r\n", "\n").replace("\r", "\n")
	out = out.replace("\u200b", "").replace("\ufeff", "")
	return out.strip_edges()


static func _is_shy_token(token_state: Dictionary) -> bool:
	if token_state.has("obstacle") or token_state.has("shy"):
		var raw_obs: Variant = token_state.get("obstacle", null)
		var obs_str: String = raw_obs if raw_obs is String else ""
		return (obs_str == OBS_SHY_FLEE) or bool(token_state.get("shy", false))
	return true


static func _resolve_imprint_target_text(imprint_state: Dictionary) -> String:
	for key: String in ["target_text", "imprint_text", "expected_imprint"]:
		var raw_val: Variant = imprint_state.get(key, null)
		if raw_val is String:
			var candidate: String = (raw_val as String).strip_edges()
			if candidate != "" and not _PLACEHOLDER_TOKENS.has(candidate):
				return candidate
	return DEFAULT_IMPRINT_TEXT


static func _extract_vec2(raw: Variant) -> Vector2:
	if raw is Vector2:
		return raw
	if raw is Vector3:
		var v3: Vector3 = raw
		return Vector2(v3.x, v3.z)
	if raw is Array:
		var arr: Array = raw
		if arr.size() >= 2:
			return Vector2(float(arr[0]), float(arr[1]))
	if raw is Dictionary:
		var d: Dictionary = raw
		return Vector2(float(d.get("x", 0.0)), float(d.get("y", d.get("z", 0.0))))
	return Vector2.ZERO


static func _sync_dict_in_place(target: Dictionary, source: Dictionary) -> void:
	if target.is_read_only():
		return
	for key: Variant in source.keys():
		target[key] = source[key]
