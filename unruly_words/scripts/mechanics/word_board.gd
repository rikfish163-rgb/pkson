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
const PATH_PAPER_FONT: String = "res://assets/fonts/PaperDesk.ttf"
const PATH_MODEL_SLOTS: String = "res://scripts/model_slots.gd"

const TILE_BASE_HEIGHT: float = 0.042
const TILE_BASE_DEPTH: float = 0.148
const TILE_HIT_PAD_DEFAULT: float = 0.035
const HOVER_LIFT_Y: float = 0.008
const TILE_SHAKE_DURATION_SEC: float = 0.18
const LABEL_FONT_PX: int = 64

const COLOR_WALNUT_BASE: Color = Color("#4E3828")
const COLOR_WALNUT_PLINTH: Color = Color("#362519")
const COLOR_FACE_NORMAL: Color = Color("#F5EFE4")
const COLOR_FACE_STRUCK: Color = Color("#DDD2C0")
const COLOR_FACE_HOVER: Color = Color("#FBF2DF")
const COLOR_FACE_BOLTED: Color = Color("#EFE2DC")
const COLOR_FACE_INSERT: Color = Color("#FAF1DB")
const COLOR_INK_NORMAL: Color = Color("#201B18")
const COLOR_INK_STRUCK: Color = Color("#6E635B")
const COLOR_CINNABAR: Color = Color("#C43A2B")
const COLOR_OBS_REGEN: Color = Color("#E09D42")
const COLOR_OBS_BOLT: Color = Color("#5E5A56")
const COLOR_OBS_SEAM: Color = Color("#D95A3A")
const COLOR_OBS_MAGNET: Color = Color("#C84A38")
const COLOR_OBS_PEEL: Color = Color("#E8D5B0")
const COLOR_OBS_ORIGAMI: Color = Color("#D6A85A")
const COLOR_OBS_IMPRINT: Color = Color("#D94832")
const COLOR_GOLD_RIM: Color = Color("#C49A58")
const COLOR_MARQUEE_GOLD: Color = Color("#D87246")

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
var _inserted_tile_node: Node3D = null
var _live_strike_mesh: MeshInstance3D = null
var _live_marquee_root: Node3D = null

var _board_visible: bool = true
var _hovered_token_idx: int = -1
var _anim_time: float = 0.0
var _tile_shakes: Dictionary = {}

var _paper_font: Font = null
var _model_slots_script: GDScript = null
var _shared_walnut_mat: StandardMaterial3D = null
var _shared_plinth_mat: StandardMaterial3D = null
var _shared_bolt_mat: StandardMaterial3D = null
var _shared_strike_mat: StandardMaterial3D = null
var _shared_peel_mat: StandardMaterial3D = null
var _shared_gold_rim_mat: StandardMaterial3D = null
var _live_strike_mat: StandardMaterial3D = null
var _live_marquee_edge_mat: StandardMaterial3D = null
var _live_marquee_fill_mat: StandardMaterial3D = null

var _token_algebra_script: GDScript = null
var _config_registry: RefCounted = null
var _strike_reorder: RefCounted = null
var _wedge_marquee: RefCounted = null
var _corral_imprint: RefCounted = null


func _ready() -> void:
	_ensure_visual_root()
	_ensure_visual_assets()
	_ensure_helpers()


func _exit_tree() -> void:
	_cleanup_visuals_and_caches()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_cleanup_visuals_and_caches()


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	_anim_time += delta
	if not _board_tokens.is_empty():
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
	_tick_visual_animations(delta)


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
	_hovered_token_idx = -1
	_tile_shakes.clear()
	set_live_strike_preview(false, Vector2.ZERO, Vector2.ZERO, 0.0)
	set_live_marquee_box(false, Vector2.ZERO, Vector2.ZERO)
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
	_hovered_token_idx = -1
	_tile_shakes.clear()
	set_live_strike_preview(false, Vector2.ZERO, Vector2.ZERO, 0.0)
	set_live_marquee_box(false, Vector2.ZERO, Vector2.ZERO)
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
	var tile_d: float = _compute_tile_depth(safe_scale)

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

			if str(tok.get("obstacle", "")) == "OBS_SHY_FLEE" and not bool(tok.get("_shy_pos_init", false)):
				var home_xz := Vector2(center_x, row_z)
				tok["pos"] = home_xz
				tok["pos_2d"] = home_xz
				tok["_shy_home_xz"] = home_xz
				tok["_shy_pos_init"] = true

			var pos3: Vector3 = Vector3(center_x, DESK_TOKEN_Y, row_z)
			layout.append({
				"index": b_idx,
				"orig_index": int(tok.get("orig_index", b_idx)),
				"text": texts[b_idx],
				"row": r_idx,
				"col": c_idx,
				"pos": pos3,
				"width": w,
				"depth": tile_d,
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
	_refresh_all_anchor_styles()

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


func get_board_snapshot() -> Dictionary:
	_ensure_helpers()
	var tokens_out: Array = []
	for i in range(_board_tokens.size()):
		var tok: Dictionary = _board_tokens[i]
		var obs_str: String = str(tok.get("obstacle", ""))
		tokens_out.append({
			"index": i,
			"orig_index": int(tok.get("orig_index", i)),
			"text": str(tok.get("active_text", tok.get("text", ""))),
			"struck": _is_token_struck(tok),
			"obstacle": obs_str,
			"locked": bool(tok.get("locked", false)) or obs_str == "OBS_BOLT",
			"flipped": bool(tok.get("is_back_side", tok.get("flipped", false))),
			"flip_back_text": str(tok.get("flip_back_text", "")),
			"overwritten": bool(tok.get("overwritten", false)),
			"corralled": bool(tok.get("corralled", false)),
			"imprinted": bool(tok.get("imprinted", false)),
		})

	var built_now: String = get_current_text()
	var is_valid_commit: bool = false
	var matched_mode: String = ""
	var matched_echo: String = ""
	if _node_id != "" or not _board_tokens.is_empty() or not _scene_data.is_empty():
		var eval_res: Dictionary = _evaluate_current_draft("check")
		built_now = str(eval_res.get("built_text", built_now))
		var bl_hits: Array = _algebra_check_blacklist(built_now, _get_blacklist())
		is_valid_commit = bool(eval_res.get("matched", false)) and bl_hits.is_empty()
		if is_valid_commit:
			matched_mode = str(eval_res.get("state_type", eval_res.get("mode", "")))
			matched_echo = str(eval_res.get("echo_text", built_now))

	var insert_pool_out: Array = []
	var raw_pool: Variant = _scene_data.get("insert_pool", [])
	if raw_pool is Array:
		insert_pool_out = (raw_pool as Array).duplicate(true)

	var verbs_out: Array = []
	var raw_verbs: Variant = _level_data.get("verbs", _scene_data.get("verbs", []))
	if raw_verbs is Array:
		verbs_out = (raw_verbs as Array).duplicate(true)

	var obstacles_out: Array = []
	var raw_obs_list: Variant = _level_data.get("obstacles", _scene_data.get("obstacles", []))
	if raw_obs_list is Array:
		obstacles_out = (raw_obs_list as Array).duplicate(true)

	var hints_out: Array = []
	for h_str: String in _resolve_hints_list():
		hints_out.append(h_str)

	return {
		"node_id": _node_id,
		"tokens": tokens_out,
		"built_text": built_now,
		"ins_text": _ins_text,
		"ins_pos": _ins_pos,
		"insert_pool": insert_pool_out,
		"verbs": verbs_out,
		"obstacles": obstacles_out,
		"supports_route_keep": bool(_level_data.get("supports_route_keep", true)),
		"is_valid_commit": is_valid_commit,
		"matched_mode": matched_mode,
		"matched_echo": matched_echo,
		"prop_clues": str(_scene_data.get("prop_clues", "")),
		"route_keep_echo": str(_scene_data.get("route_keep_echo", "")),
		"hints": hints_out,
		"can_undo": not _undo_stack.is_empty(),
	}


func set_insert_choice(ins_text: String, ins_pos: int = -1) -> Dictionary:
	_ensure_helpers()
	var clean_text: String = ins_text.strip_edges()
	var should_toggle_off: bool = (
		clean_text == ""
		or (clean_text == _ins_text and (ins_pos < 0 or ins_pos == _ins_pos))
	)
	if should_toggle_off:
		if _ins_text == "" and _ins_pos < 0:
			return {
				"ok": true,
				"applied": false,
				"toggled_off": true,
				"ins_text": "",
				"ins_pos": -1,
				"insert_text": "",
				"insert_pos": -1,
				"built_text": get_current_text(),
			}
		var before_clear: Dictionary = _capture_state()
		_ins_text = ""
		_ins_pos = -1
		_push_undo_snapshot(before_clear)
		_committed = false
		compute_token_layout(_font_scale)
		draft_changed.emit(get_current_text(), get_keep_indices())
		return {
			"ok": true,
			"applied": true,
			"toggled_off": true,
			"ins_text": "",
			"ins_pos": -1,
			"insert_text": "",
			"insert_pos": -1,
			"built_text": get_current_text(),
		}

	var resolved_pos: int = ins_pos
	if resolved_pos < 0:
		resolved_pos = _resolve_canonical_insert_pos(clean_text)

	if clean_text == _ins_text and resolved_pos == _ins_pos:
		return {
			"ok": true,
			"applied": false,
			"toggled_off": false,
			"ins_text": _ins_text,
			"ins_pos": _ins_pos,
			"insert_text": _ins_text,
			"insert_pos": _ins_pos,
			"built_text": get_current_text(),
		}

	var before_snap: Dictionary = _capture_state()
	_ins_text = clean_text
	_ins_pos = resolved_pos
	_push_undo_snapshot(before_snap)
	_committed = false
	compute_token_layout(_font_scale)
	draft_changed.emit(get_current_text(), get_keep_indices())
	return {
		"ok": true,
		"applied": true,
		"toggled_off": false,
		"ins_text": _ins_text,
		"ins_pos": _ins_pos,
		"insert_text": _ins_text,
		"insert_pos": _ins_pos,
		"built_text": get_current_text(),
	}


func set_board_visible(v: bool) -> void:
	_board_visible = v
	_ensure_visual_root()
	if _tokens_root != null and is_instance_valid(_tokens_root):
		_tokens_root.visible = v
	if not v:
		set_live_strike_preview(false, Vector2.ZERO, Vector2.ZERO, 0.0)
		set_live_marquee_box(false, Vector2.ZERO, Vector2.ZERO)


func set_live_strike_preview(active: bool, start_xz: Vector2, cur_xz: Vector2, retreat_ratio: float = 0.0) -> void:
	if not active:
		if _live_strike_mesh != null and is_instance_valid(_live_strike_mesh):
			_live_strike_mesh.visible = false
		return
	_ensure_visual_root()
	_ensure_visual_assets()
	_ensure_live_strike_node()
	if _live_strike_mesh == null or not is_instance_valid(_live_strike_mesh):
		return

	var delta_xz: Vector2 = cur_xz - start_xz
	var seg_len: float = delta_xz.length()
	if seg_len < 0.004:
		_live_strike_mesh.visible = false
		return

	var fade_t: float = clampf(retreat_ratio / maxf(STRIKE_RETRACT_RATIO, 0.01), 0.0, 1.0)
	var alpha: float = lerpf(0.92, 0.14, fade_t)
	var ribbon_d: float = lerpf(0.016, 0.007, fade_t)
	var bm: BoxMesh = _live_strike_mesh.mesh as BoxMesh
	if bm != null:
		bm.size = Vector3(seg_len, 0.0035, ribbon_d)
	if _live_strike_mat != null:
		_live_strike_mat.albedo_color = Color(COLOR_CINNABAR.r, COLOR_CINNABAR.g, COLOR_CINNABAR.b, alpha)

	var mid_xz: Vector2 = (start_xz + cur_xz) * 0.5
	_live_strike_mesh.position = Vector3(mid_xz.x, 0.072, mid_xz.y)
	_live_strike_mesh.rotation = Vector3(0.0, atan2(-delta_xz.y, delta_xz.x), 0.0)
	_live_strike_mesh.visible = true


func set_live_marquee_box(active: bool, a_xz: Vector2, b_xz: Vector2) -> void:
	if not active:
		if _live_marquee_root != null and is_instance_valid(_live_marquee_root):
			_live_marquee_root.visible = false
		return
	_ensure_visual_root()
	_ensure_visual_assets()
	_ensure_live_marquee_node()
	if _live_marquee_root == null or not is_instance_valid(_live_marquee_root):
		return

	var min_x: float = minf(a_xz.x, b_xz.x)
	var max_x: float = maxf(a_xz.x, b_xz.x)
	var min_z: float = minf(a_xz.y, b_xz.y)
	var max_z: float = maxf(a_xz.y, b_xz.y)
	var span_x: float = max_x - min_x
	var span_z: float = max_z - min_z
	if span_x < 0.004 and span_z < 0.004:
		_live_marquee_root.visible = false
		return

	var cx: float = (min_x + max_x) * 0.5
	var cz: float = (min_z + max_z) * 0.5
	var edge_t: float = 0.0075
	var edge_h: float = 0.003

	var top_mi: MeshInstance3D = _live_marquee_root.get_node_or_null("TopEdge") as MeshInstance3D
	var bot_mi: MeshInstance3D = _live_marquee_root.get_node_or_null("BottomEdge") as MeshInstance3D
	var left_mi: MeshInstance3D = _live_marquee_root.get_node_or_null("LeftEdge") as MeshInstance3D
	var right_mi: MeshInstance3D = _live_marquee_root.get_node_or_null("RightEdge") as MeshInstance3D
	var fill_mi: MeshInstance3D = _live_marquee_root.get_node_or_null("FillPlane") as MeshInstance3D

	if top_mi != null and top_mi.mesh is BoxMesh:
		(top_mi.mesh as BoxMesh).size = Vector3(maxf(edge_t, span_x + edge_t), edge_h, edge_t)
		top_mi.position = Vector3(cx, 0.068, min_z)
	if bot_mi != null and bot_mi.mesh is BoxMesh:
		(bot_mi.mesh as BoxMesh).size = Vector3(maxf(edge_t, span_x + edge_t), edge_h, edge_t)
		bot_mi.position = Vector3(cx, 0.068, max_z)
	if left_mi != null and left_mi.mesh is BoxMesh:
		(left_mi.mesh as BoxMesh).size = Vector3(edge_t, edge_h, maxf(0.002, span_z - edge_t))
		left_mi.position = Vector3(min_x, 0.068, cz)
	if right_mi != null and right_mi.mesh is BoxMesh:
		(right_mi.mesh as BoxMesh).size = Vector3(edge_t, edge_h, maxf(0.002, span_z - edge_t))
		right_mi.position = Vector3(max_x, 0.068, cz)
	if fill_mi != null and fill_mi.mesh is BoxMesh:
		(fill_mi.mesh as BoxMesh).size = Vector3(maxf(0.002, span_x), 0.001, maxf(0.002, span_z))
		fill_mi.position = Vector3(cx, 0.0665, cz)

	_live_marquee_root.visible = true


func set_hovered_token(idx: int) -> void:
	var next_idx: int = idx if (idx >= 0 and idx < _board_tokens.size()) else -1
	if _hovered_token_idx == next_idx:
		return
	var prev_idx: int = _hovered_token_idx
	_hovered_token_idx = next_idx
	if prev_idx >= 0 and prev_idx < _token_anchors.size():
		_refresh_single_anchor_style(prev_idx)
		_apply_anchor_transform(prev_idx)
	if _hovered_token_idx >= 0 and _hovered_token_idx < _token_anchors.size():
		_refresh_single_anchor_style(_hovered_token_idx)
		_apply_anchor_transform(_hovered_token_idx)


func play_tile_shake(idx: int) -> void:
	if idx < 0 or idx >= _board_tokens.size():
		return
	_tile_shakes[idx] = TILE_SHAKE_DURATION_SEC
	_apply_anchor_transform(idx)


func pick_token_at_desk(desk_xz: Vector2, pad: float = 0.035) -> int:
	if _board_tokens.is_empty():
		return -1
	if _last_layout.size() != _board_tokens.size():
		compute_token_layout(_font_scale)

	var eff_pad: float = maxf(0.0, pad)
	var best_idx: int = -1
	var best_score: float = INF
	for i in range(_board_tokens.size()):
		var b: Dictionary = get_token_bounds(i)
		if b.is_empty():
			continue
		var cx: float = float(b["center_x"])
		var cz: float = float(b["center_z"])
		var raw_hw: float = float(b["width"]) * 0.5
		var raw_hd: float = float(b["depth"]) * 0.5
		var dx: float = absf(desk_xz.x - cx)
		var dz: float = absf(desk_xz.y - cz)
		if dx <= raw_hw + eff_pad and dz <= raw_hd + eff_pad:
			var inside_raw: bool = (dx <= raw_hw and dz <= raw_hd)
			var score: float = (dx * dx + dz * dz) - (10.0 if inside_raw else 0.0)
			if score < best_score:
				best_score = score
				best_idx = i
	return best_idx


func pick_tokens_crossed_by_segment(a_xz: Vector2, b_xz: Vector2) -> Array[int]:
	var out: Array[int] = []
	if _board_tokens.is_empty():
		return out
	if _last_layout.size() != _board_tokens.size():
		compute_token_layout(_font_scale)

	var seg_vec: Vector2 = b_xz - a_xz
	var hits: Array[Dictionary] = []
	for i in range(_board_tokens.size()):
		var b: Dictionary = get_token_bounds(i)
		if b.is_empty():
			continue
		var cx: float = float(b["center_x"])
		var cz: float = float(b["center_z"])
		var w: float = float(b["width"]) + TILE_HIT_PAD_DEFAULT * 2.0
		var d: float = float(b["depth"]) + TILE_HIT_PAD_DEFAULT * 2.0
		var padded_rect := Rect2(Vector2(cx - w * 0.5, cz - d * 0.5), Vector2(w, d))
		var t_enter: float = _segment_intersects_rect_t(a_xz, b_xz, padded_rect)
		if t_enter >= 0.0:
			var proj: float = (Vector2(cx, cz) - a_xz).dot(seg_vec)
			hits.append({"idx": i, "t": t_enter, "proj": proj})

	hits.sort_custom(func(lhs: Dictionary, rhs: Dictionary) -> bool:
		var lt: float = float(lhs["t"])
		var rt: float = float(rhs["t"])
		if not is_equal_approx(lt, rt):
			return lt < rt
		return float(lhs["proj"]) < float(rhs["proj"])
	)
	for h: Dictionary in hits:
		out.append(int(h["idx"]))
	return out


func pick_tokens_in_rect(a_xz: Vector2, b_xz: Vector2) -> Array[int]:
	var out: Array[int] = []
	if _board_tokens.is_empty():
		return out
	if _last_layout.size() != _board_tokens.size():
		compute_token_layout(_font_scale)

	var box := Rect2(
		Vector2(minf(a_xz.x, b_xz.x), minf(a_xz.y, b_xz.y)),
		Vector2(absf(b_xz.x - a_xz.x), absf(b_xz.y - a_xz.y))
	)
	for i in range(_board_tokens.size()):
		var b: Dictionary = get_token_bounds(i)
		if b.is_empty():
			continue
		var cx: float = float(b["center_x"])
		var cz: float = float(b["center_z"])
		var w: float = float(b["width"])
		var d: float = float(b["depth"])
		var tok_rect := Rect2(Vector2(cx - w * 0.5, cz - d * 0.5), Vector2(w, d))
		if box.intersects(tok_rect, true):
			out.append(i)
	return out


func get_token_center_xz(idx: int) -> Vector2:
	if _last_layout.size() != _board_tokens.size() and not _board_tokens.is_empty():
		compute_token_layout(_font_scale)
	if idx < 0 or idx >= _last_layout.size():
		return Vector2.ZERO
	return _get_token_effective_xz(idx)


func get_token_bounds(idx: int) -> Dictionary:
	if _last_layout.size() != _board_tokens.size() and not _board_tokens.is_empty():
		compute_token_layout(_font_scale)
	if idx < 0 or idx >= _last_layout.size():
		return {}
	var entry: Dictionary = _last_layout[idx]
	var center_xz: Vector2 = _get_token_effective_xz(idx)
	return {
		"center_x": center_xz.x,
		"center_z": center_xz.y,
		"width": float(entry.get("width", 0.20)),
		"depth": float(entry.get("depth", _compute_tile_depth(_font_scale))),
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
		play_tile_shake(board_idx)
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
			play_tile_shake(board_idx)
			_notify_vfx_bolt_clank()
		res["ok"] = false
		res["applied"] = false
		return res

	var prev_tok_dict: Dictionary = (before_snap["board_tokens"] as Array)[board_idx] as Dictionary
	var changed: bool = (
		get_current_text() != before_text
		or get_keep_indices() != before_keep
		or _is_token_struck(_board_tokens[board_idx]) != _is_token_struck(prev_tok_dict)
		or bool(_board_tokens[board_idx].get("overwritten", false)) != bool(prev_tok_dict.get("overwritten", false))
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
			play_tile_shake(from_idx)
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
		compute_token_layout(_font_scale)
		if _seam_locked and not was_locked:
			_notify_vfx_wedge_locked()
			_trigger_hitstop(HITSTOP_DURATION_SEC)
		draft_changed.emit(get_current_text(), get_keep_indices())
	else:
		_refresh_all_anchor_styles()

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

	if res.get("pos") is Vector2:
		var next_xz: Vector2 = res["pos"] as Vector2
		tok["pos"] = next_xz
		tok["pos_2d"] = next_xz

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
	else:
		_apply_anchor_transform(board_idx)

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
			if res.has("is_back_side"):
				tok["is_back_side"] = bool(res["is_back_side"])
				tok["flipped"] = bool(res["is_back_side"])
			elif res.has("flipped"):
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
	else:
		_refresh_imprint_visuals()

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
	compute_token_layout(_font_scale)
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
		_tokens_root.visible = _board_visible
		add_child(_tokens_root)


func _ensure_visual_assets() -> void:
	if _paper_font == null and ResourceLoader.exists(PATH_PAPER_FONT):
		var f_res: Variant = load(PATH_PAPER_FONT)
		if f_res is Font:
			_paper_font = f_res as Font

	if _model_slots_script == null and ResourceLoader.exists(PATH_MODEL_SLOTS):
		var ms_res: Variant = load(PATH_MODEL_SLOTS)
		if ms_res is GDScript:
			_model_slots_script = ms_res as GDScript

	if _shared_walnut_mat == null:
		_shared_walnut_mat = _make_pbr_material(COLOR_WALNUT_BASE, 0.72, 0.04)
	if _shared_plinth_mat == null:
		_shared_plinth_mat = _make_pbr_material(COLOR_WALNUT_PLINTH, 0.82, 0.02)
	if _shared_bolt_mat == null:
		_shared_bolt_mat = _make_pbr_material(COLOR_OBS_BOLT, 0.34, 0.78)
	if _shared_strike_mat == null:
		_shared_strike_mat = _make_pbr_material(COLOR_CINNABAR, 0.42, 0.02, COLOR_CINNABAR, 0.22)
	if _shared_peel_mat == null:
		_shared_peel_mat = _make_pbr_material(COLOR_OBS_PEEL, 0.78, 0.0)
	if _shared_gold_rim_mat == null:
		_shared_gold_rim_mat = _make_pbr_material(COLOR_GOLD_RIM, 0.32, 0.72, COLOR_GOLD_RIM, 0.14)


func _make_pbr_material(
	albedo: Color,
	roughness: float = 0.72,
	metallic: float = 0.0,
	emission: Color = Color.BLACK,
	emission_energy: float = 0.0
) -> StandardMaterial3D:
	if _model_slots_script != null and _model_slots_script.has_method("make_material"):
		var m_var: Variant = _model_slots_script.call("make_material", albedo, roughness, metallic, emission, emission_energy)
		if m_var is StandardMaterial3D:
			return m_var as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = roughness
	mat.metallic = metallic
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = emission_energy
	return mat


func _cleanup_visuals_and_caches() -> void:
	_clear_token_anchors()
	_free_child_node(_inserted_tile_node)
	_inserted_tile_node = null
	_free_child_node(_live_strike_mesh)
	_live_strike_mesh = null
	_free_child_node(_live_marquee_root)
	_live_marquee_root = null
	_tile_shakes.clear()
	_hovered_token_idx = -1

	_paper_font = null
	_model_slots_script = null
	_token_algebra_script = null
	_config_registry = null
	_strike_reorder = null
	_wedge_marquee = null
	_corral_imprint = null
	_shared_walnut_mat = null
	_shared_plinth_mat = null
	_shared_bolt_mat = null
	_shared_strike_mat = null
	_shared_peel_mat = null
	_shared_gold_rim_mat = null
	_live_strike_mat = null
	_live_marquee_edge_mat = null
	_live_marquee_fill_mat = null


func _free_child_node(n: Node) -> void:
	if n != null and is_instance_valid(n):
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		n.free()


func _clear_token_anchors() -> void:
	for anchor: Node3D in _token_anchors:
		_free_child_node(anchor)
	_token_anchors.clear()


func _compute_tile_depth(safe_scale: float) -> float:
	return clampf(TILE_BASE_DEPTH * minf(clampf(safe_scale, 0.5, 2.5), 1.26), 0.125, 0.188)


func _compute_fitted_label_pixel_size(text_str: String, tile_w: float, tile_d: float) -> float:
	var char_count: int = maxi(1, text_str.length())
	var est_px_w: float = float(char_count) * float(LABEL_FONT_PX) * 1.04
	var est_px_h: float = float(LABEL_FONT_PX) * 1.22
	if _paper_font != null and text_str != "":
		var measured: Vector2 = _paper_font.get_string_size(text_str, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_PX)
		if measured.x > 1.0:
			est_px_w = maxf(measured.x, float(char_count) * float(LABEL_FONT_PX) * 0.62)
		if measured.y > 1.0:
			est_px_h = maxf(measured.y, float(LABEL_FONT_PX) * 1.05)

	var usable_w: float = maxf(0.03, tile_w * 0.94 * 0.85)
	var usable_d: float = maxf(0.03, tile_d * 0.88 * 0.72)
	var px_by_w: float = usable_w / maxf(est_px_w, 1.0)
	var px_by_h: float = usable_d / maxf(est_px_h, 1.0)
	return clampf(minf(px_by_w, px_by_h), 0.00022, 0.00175)


func _sync_token_anchors(layout: Array[Dictionary]) -> void:
	_ensure_visual_root()
	_ensure_visual_assets()
	if _tokens_root != null and is_instance_valid(_tokens_root):
		_tokens_root.visible = _board_visible

	while _token_anchors.size() > layout.size():
		var extra: Node3D = _token_anchors.pop_back()
		_free_child_node(extra)

	while _token_anchors.size() < layout.size():
		var anchor: Node3D = _create_token_block_node(_token_anchors.size())
		_tokens_root.add_child(anchor)
		_token_anchors.append(anchor)

	for i in range(layout.size()):
		var entry: Dictionary = layout[i]
		var node: Node3D = _token_anchors[i]
		node.name = "TokenBlock_%d" % i
		node.set_meta("index", int(entry.get("index", i)))
		node.set_meta("orig_index", int(entry.get("orig_index", i)))
		node.set_meta("text", str(entry.get("text", "")))
		node.set_meta("struck", bool(entry.get("struck", false)))
		node.set_meta("shimmer", _shimmer_indices.has(i))
		_update_token_block_geometry_and_style(i, node, entry)
		_apply_anchor_transform(i)

	_sync_inserted_tile_visual(layout)


func _create_token_block_node(idx: int) -> Node3D:
	var anchor := Node3D.new()
	anchor.name = "TokenBlock_%d" % idx

	var plinth := _make_box_mesh_node("TilePlinth", Vector3(0.18, DESK_TOKEN_Y, 0.14), Vector3(0.0, -DESK_TOKEN_Y * 0.5, 0.0), _shared_plinth_mat)
	anchor.add_child(plinth)

	var tile_base := _make_box_mesh_node("TileBase", Vector3(0.20, TILE_BASE_HEIGHT, TILE_BASE_DEPTH), Vector3(0.0, TILE_BASE_HEIGHT * 0.5, 0.0), _shared_walnut_mat)
	anchor.add_child(tile_base)

	var face_mat: StandardMaterial3D = _make_pbr_material(COLOR_FACE_NORMAL, 0.88, 0.0)
	var face_plate := _make_box_mesh_node("FacePlate", Vector3(0.188, 0.005, TILE_BASE_DEPTH * 0.88), Vector3(0.0, 0.043, 0.0), face_mat)
	anchor.add_child(face_plate)

	var word_label := Label3D.new()
	word_label.name = "WordLabel"
	word_label.position = Vector3(0.0, 0.0475, 0.0)
	word_label.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	if _paper_font != null:
		word_label.font = _paper_font
	word_label.font_size = LABEL_FONT_PX
	word_label.shaded = false
	word_label.double_sided = true
	word_label.outline_size = 0
	word_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	word_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	word_label.modulate = COLOR_INK_NORMAL
	word_label.render_priority = 2
	anchor.add_child(word_label)

	var strike_bar := _make_box_mesh_node("StrikeBar", Vector3(0.18, 0.0034, 0.016), Vector3(0.0, 0.050, 0.0), _shared_strike_mat)
	strike_bar.rotation_degrees = Vector3(0.0, -2.8, 0.0)
	strike_bar.visible = false
	anchor.add_child(strike_bar)

	# Obstacle signifiers
	var regen_mat: StandardMaterial3D = _make_pbr_material(COLOR_OBS_REGEN, 0.48, 0.08, COLOR_OBS_REGEN, 0.55)
	var regen_rail := _make_box_mesh_node("ObsRegenRail", Vector3(0.184, 0.008, TILE_BASE_DEPTH + 0.014), Vector3(0.0, 0.005, 0.0), regen_mat)
	regen_rail.visible = false
	anchor.add_child(regen_rail)

	var bolt_l := _make_cyl_mesh_node("ObsBoltLeft", 0.0072, 0.009, Vector3(-0.08, 0.0455, -0.042), _shared_bolt_mat)
	bolt_l.visible = false
	anchor.add_child(bolt_l)

	var bolt_r := _make_cyl_mesh_node("ObsBoltRight", 0.0072, 0.009, Vector3(0.08, 0.0455, -0.042), _shared_bolt_mat)
	bolt_r.visible = false
	anchor.add_child(bolt_r)

	var seam_mat: StandardMaterial3D = _make_pbr_material(COLOR_OBS_SEAM, 0.38, 0.05, COLOR_OBS_SEAM, 0.58)
	var seam_bar := _make_box_mesh_node("ObsElasticSeamBar", Vector3(0.010, 0.048, TILE_BASE_DEPTH * 0.90), Vector3(0.105, 0.024, 0.0), seam_mat)
	seam_bar.visible = false
	anchor.add_child(seam_bar)

	var magnet_mat: StandardMaterial3D = _make_pbr_material(COLOR_OBS_MAGNET, 0.34, 0.25, Color("#E57B48"), 0.62)
	var magnet_bar := _make_box_mesh_node("ObsMagnetLink", Vector3(0.05, 0.012, 0.022), Vector3(0.12, 0.032, 0.0), magnet_mat)
	magnet_bar.visible = false
	anchor.add_child(magnet_bar)

	var peel_tag := _make_box_mesh_node("ObsOverwritePeel", Vector3(0.032, 0.0035, 0.030), Vector3(0.075, 0.0472, -0.048), _shared_peel_mat)
	peel_tag.rotation_degrees = Vector3(7.0, 20.0, -9.0)
	peel_tag.visible = false
	anchor.add_child(peel_tag)

	var origami_mat: StandardMaterial3D = _make_pbr_material(COLOR_OBS_ORIGAMI, 0.36, 0.45, COLOR_OBS_ORIGAMI, 0.18)
	var origami_fold := MeshInstance3D.new()
	origami_fold.name = "ObsOrigamiFold"
	var prism := PrismMesh.new()
	prism.left_to_right = 1.0
	prism.size = Vector3(0.028, 0.028, 0.004)
	origami_fold.mesh = prism
	origami_fold.material_override = origami_mat
	origami_fold.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	origami_fold.visible = false
	anchor.add_child(origami_fold)

	var imprint_root := Node3D.new()
	imprint_root.name = "ObsImprintRoot"
	imprint_root.visible = false
	var imp_frame_mat: StandardMaterial3D = _make_pbr_material(COLOR_OBS_IMPRINT, 0.32, 0.06, COLOR_OBS_IMPRINT, 0.72)
	var imp_fill_mat: StandardMaterial3D = _make_pbr_material(Color("#EE6244"), 0.26, 0.08, Color("#FF7858"), 1.05)
	imprint_root.add_child(_make_box_mesh_node("FrameTop", Vector3(0.18, 0.003, 0.006), Vector3(0.0, 0.0468, -0.06), imp_frame_mat))
	imprint_root.add_child(_make_box_mesh_node("FrameBottom", Vector3(0.18, 0.003, 0.006), Vector3(0.0, 0.0468, 0.06), imp_frame_mat))
	imprint_root.add_child(_make_box_mesh_node("FrameLeft", Vector3(0.006, 0.003, 0.12), Vector3(-0.09, 0.0468, 0.0), imp_frame_mat))
	imprint_root.add_child(_make_box_mesh_node("FrameRight", Vector3(0.006, 0.003, 0.12), Vector3(0.09, 0.0468, 0.0), imp_frame_mat))
	var fill_bar := _make_box_mesh_node("ImprintFillBar", Vector3(0.01, 0.0036, 0.010), Vector3(0.0, 0.0472, 0.048), imp_fill_mat)
	fill_bar.visible = false
	imprint_root.add_child(fill_bar)
	anchor.add_child(imprint_root)

	return anchor


func _make_box_mesh_node(node_name: String, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	return mi


func _make_cyl_mesh_node(node_name: String, radius: float, height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 16
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	return mi


func _update_token_block_geometry_and_style(idx: int, anchor: Node3D, entry: Dictionary) -> void:
	if anchor == null or not is_instance_valid(anchor):
		return
	var w: float = maxf(0.08, float(entry.get("width", 0.20)))
	var tile_d: float = maxf(0.10, float(entry.get("depth", _compute_tile_depth(_font_scale))))
	var text_str: String = str(entry.get("text", ""))
	var is_struck: bool = bool(entry.get("struck", false))
	var tok: Dictionary = _board_tokens[idx] if (idx >= 0 and idx < _board_tokens.size()) else {}
	var obs_str: String = str(tok.get("obstacle", ""))
	var is_bolted: bool = (obs_str == "OBS_BOLT") or bool(tok.get("locked", false))
	var is_hovered: bool = (idx == _hovered_token_idx)
	var is_shimmer: bool = _shimmer_indices.has(idx)

	var plinth: MeshInstance3D = anchor.get_node_or_null("TilePlinth") as MeshInstance3D
	if plinth != null and plinth.mesh is BoxMesh:
		(plinth.mesh as BoxMesh).size = Vector3(w * 0.96, DESK_TOKEN_Y, tile_d * 0.94)
		plinth.position = Vector3(0.0, -DESK_TOKEN_Y * 0.5, 0.0)

	var tile_base: MeshInstance3D = anchor.get_node_or_null("TileBase") as MeshInstance3D
	if tile_base != null and tile_base.mesh is BoxMesh:
		(tile_base.mesh as BoxMesh).size = Vector3(w, TILE_BASE_HEIGHT, tile_d)
		tile_base.position = Vector3(0.0, TILE_BASE_HEIGHT * 0.5, 0.0)

	var face_plate: MeshInstance3D = anchor.get_node_or_null("FacePlate") as MeshInstance3D
	if face_plate != null and face_plate.mesh is BoxMesh:
		(face_plate.mesh as BoxMesh).size = Vector3(w * 0.94, 0.005, tile_d * 0.88)
		face_plate.position = Vector3(0.0, 0.043, 0.0)
		var fmat: StandardMaterial3D = face_plate.material_override as StandardMaterial3D
		if fmat != null:
			if is_struck:
				fmat.albedo_color = COLOR_FACE_STRUCK
				fmat.emission_enabled = false
			elif is_hovered or is_shimmer:
				fmat.albedo_color = COLOR_FACE_HOVER
				fmat.emission_enabled = true
				fmat.emission = Color("#F5D89A")
				fmat.emission_energy_multiplier = 0.18 if is_hovered else 0.14
			elif is_bolted:
				fmat.albedo_color = COLOR_FACE_BOLTED
				fmat.emission_enabled = false
			else:
				fmat.albedo_color = COLOR_FACE_NORMAL
				fmat.emission_enabled = false

	var word_label: Label3D = anchor.get_node_or_null("WordLabel") as Label3D
	if word_label != null:
		if _paper_font != null and word_label.font != _paper_font:
			word_label.font = _paper_font
		word_label.text = text_str
		word_label.position = Vector3(0.0, 0.0475, 0.0)
		word_label.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		word_label.modulate = COLOR_INK_STRUCK if is_struck else COLOR_INK_NORMAL
		word_label.pixel_size = _compute_fitted_label_pixel_size(text_str, w, tile_d)

	var strike_bar: MeshInstance3D = anchor.get_node_or_null("StrikeBar") as MeshInstance3D
	if strike_bar != null and strike_bar.mesh is BoxMesh:
		(strike_bar.mesh as BoxMesh).size = Vector3(w * 0.90, 0.0034, clampf(tile_d * 0.11, 0.013, 0.020))
		strike_bar.position = Vector3(0.0, 0.050, 0.0)
		strike_bar.rotation_degrees = Vector3(0.0, -2.8, 0.0)
		strike_bar.visible = is_struck

	# 1) OBS_REGEN amber pulse rail
	var regen_rail: MeshInstance3D = anchor.get_node_or_null("ObsRegenRail") as MeshInstance3D
	if regen_rail != null and regen_rail.mesh is BoxMesh:
		var regen_active: bool = (
			(obs_str == "OBS_REGEN" and not is_struck)
			or bool(tok.get("regen_pending", false))
			or float(tok.get("regen_timer", 0.0)) > 0.0
		)
		regen_rail.visible = regen_active
		if regen_active:
			(regen_rail.mesh as BoxMesh).size = Vector3(w * 0.92, 0.008, tile_d + 0.014)
			regen_rail.position = Vector3(0.0, 0.005, 0.0)

	# 2) OBS_BOLT corner pins
	var bolt_l: MeshInstance3D = anchor.get_node_or_null("ObsBoltLeft") as MeshInstance3D
	var bolt_r: MeshInstance3D = anchor.get_node_or_null("ObsBoltRight") as MeshInstance3D
	var show_bolts: bool = (obs_str == "OBS_BOLT") or (bool(tok.get("locked", false)) and not bool(tok.get("overwrite_locked", false)))
	if bolt_l != null:
		bolt_l.visible = show_bolts
		bolt_l.position = Vector3(-w * 0.40, 0.0455, -tile_d * 0.29)
	if bolt_r != null:
		bolt_r.visible = show_bolts
		bolt_r.position = Vector3(w * 0.40, 0.0455, -tile_d * 0.29)

	# 3) OBS_ELASTIC_SEAM / OBS_PARTICLE_BARRIER vertical seam bar
	var seam_bar: MeshInstance3D = anchor.get_node_or_null("ObsElasticSeamBar") as MeshInstance3D
	if seam_bar != null and seam_bar.mesh is BoxMesh:
		var seam_gap: float = clampf(float(_seam_state.get("seam_gap", _seam_state.get("gap", 0.0))), 0.0, 1.0)
		var is_elastic: bool = (obs_str == "OBS_ELASTIC_SEAM") and not is_struck
		var is_barrier: bool = (obs_str == "OBS_PARTICLE_BARRIER") and not is_struck and not _seam_locked and not bool(tok.get("barrier_broken", false))
		seam_bar.visible = is_elastic or is_barrier
		if is_elastic:
			var seam_w: float = 0.008 + seam_gap * 0.030
			(seam_bar.mesh as BoxMesh).size = Vector3(seam_w, 0.048, tile_d * 0.90)
			seam_bar.position = Vector3(w * 0.5 + seam_w * 0.5 + 0.002, 0.024, 0.0)
			var smat: StandardMaterial3D = seam_bar.material_override as StandardMaterial3D
			if smat != null:
				smat.albedo_color = Color("#E89B48") if _seam_locked else COLOR_OBS_SEAM
				smat.emission = smat.albedo_color
				smat.emission_energy_multiplier = 0.85 if _seam_locked else (0.45 + seam_gap * 0.45)
		elif is_barrier:
			(seam_bar.mesh as BoxMesh).size = Vector3(0.007, 0.048, tile_d * 0.90)
			seam_bar.position = Vector3(-w * 0.5 - 0.004, 0.024, 0.0)
			var bmat: StandardMaterial3D = seam_bar.material_override as StandardMaterial3D
			if bmat != null:
				bmat.albedo_color = COLOR_OBS_SEAM
				bmat.emission = COLOR_OBS_SEAM
				bmat.emission_energy_multiplier = 0.40

	# 4) OBS_MAGNET_CLING link bar
	var magnet_bar: MeshInstance3D = anchor.get_node_or_null("ObsMagnetLink") as MeshInstance3D
	if magnet_bar != null and magnet_bar.mesh is BoxMesh:
		var show_magnet: bool = (obs_str == "OBS_MAGNET_CLING") and not is_struck and not bool(tok.get("magnet_broken", false))
		if show_magnet:
			var partner_idx: int = _resolve_magnet_partner_index(idx, tok)
			if partner_idx > idx and partner_idx < _last_layout.size():
				var my_pos: Vector3 = entry.get("pos", Vector3.ZERO) as Vector3
				var p_entry: Dictionary = _last_layout[partner_idx]
				var p_pos: Vector3 = p_entry.get("pos", Vector3.ZERO) as Vector3
				var p_w: float = float(p_entry.get("width", 0.20))
				if is_equal_approx(my_pos.z, p_pos.z):
					var right_edge: float = my_pos.x + w * 0.5
					var next_left_edge: float = p_pos.x - p_w * 0.5
					var bridge_len: float = maxf(0.024, (next_left_edge - right_edge) + 0.028)
					(magnet_bar.mesh as BoxMesh).size = Vector3(bridge_len, 0.011, 0.022)
					magnet_bar.position = Vector3(w * 0.5 + (next_left_edge - right_edge) * 0.5, 0.032, 0.0)
					magnet_bar.visible = true
				else:
					(magnet_bar.mesh as BoxMesh).size = Vector3(0.024, 0.011, 0.024)
					magnet_bar.position = Vector3(w * 0.5 + 0.006, 0.032, 0.0)
					magnet_bar.visible = true
			elif partner_idx >= 0 and partner_idx < idx:
				# Partner already renders the connecting bridge across the gap
				magnet_bar.visible = false
			else:
				(magnet_bar.mesh as BoxMesh).size = Vector3(0.024, 0.011, 0.024)
				magnet_bar.position = Vector3(w * 0.5 + 0.006, 0.032, 0.0)
				magnet_bar.visible = true
		else:
			magnet_bar.visible = false

	# 5) OBS_OVERWRITE cream peel tag
	var peel_tag: MeshInstance3D = anchor.get_node_or_null("ObsOverwritePeel") as MeshInstance3D
	if peel_tag != null and peel_tag.mesh is BoxMesh:
		var show_peel: bool = (obs_str == "OBS_OVERWRITE") and not bool(tok.get("overwritten", false)) and not is_struck
		peel_tag.visible = show_peel
		if show_peel:
			var pw: float = clampf(w * 0.24, 0.022, 0.038)
			var pd: float = clampf(tile_d * 0.26, 0.022, 0.034)
			(peel_tag.mesh as BoxMesh).size = Vector3(pw, 0.0035, pd)
			peel_tag.position = Vector3(w * 0.47 - pw * 0.42, 0.0472, -tile_d * 0.44 + pd * 0.42)

	# 6) OBS_ORIGAMI_FLIP gold corner triangle fold marker
	var origami_fold: MeshInstance3D = anchor.get_node_or_null("ObsOrigamiFold") as MeshInstance3D
	if origami_fold != null and origami_fold.mesh is PrismMesh:
		var show_origami: bool = ((obs_str == "OBS_ORIGAMI_FLIP") or str(tok.get("flip_back_text", "")) != "") and not is_struck
		origami_fold.visible = show_origami
		if show_origami:
			var fsz: float = clampf(minf(w, tile_d) * 0.22, 0.020, 0.032)
			(origami_fold.mesh as PrismMesh).size = Vector3(fsz, fsz, 0.004)
			origami_fold.position = Vector3(w * 0.47 - fsz * 0.5, 0.0472, -tile_d * 0.44 + fsz * 0.5)
			var omat: StandardMaterial3D = origami_fold.material_override as StandardMaterial3D
			if omat != null:
				var is_back: bool = bool(tok.get("is_back_side", tok.get("flipped", false)))
				omat.albedo_color = Color("#E8C274") if is_back else COLOR_OBS_ORIGAMI
				omat.emission_energy_multiplier = 0.36 if is_back else 0.18

	# 7) OBS_IMPRINT vermilion outline frame + fill progress bar
	_update_single_imprint_visual(idx, anchor, w, tile_d, text_str, is_struck, obs_str, tok)


func _resolve_magnet_partner_index(idx: int, tok: Dictionary) -> int:
	if tok.has("magnet_partner") and tok.get("magnet_partner") != null:
		var p: int = int(tok.get("magnet_partner", -1))
		if p >= 0 and p < _board_tokens.size() and not _is_token_struck(_board_tokens[p]):
			return p
	if idx + 1 < _board_tokens.size() and not _is_token_struck(_board_tokens[idx + 1]):
		return idx + 1
	if idx - 1 >= 0 and not _is_token_struck(_board_tokens[idx - 1]):
		return idx - 1
	return -1


func _is_imprint_slot_token(idx: int, text_str: String, obs_str: String, tok: Dictionary) -> bool:
	if obs_str == "OBS_IMPRINT" or text_str.contains("【") or bool(tok.get("imprinted", false)):
		return true
	var raw_verbs: Variant = _level_data.get("verbs", _scene_data.get("verbs", []))
	if raw_verbs is Array and (raw_verbs as Array).has("VERB_IMPRINT"):
		var t_idx: int = _resolve_imprint_target_index({})
		if t_idx == idx:
			return true
	return false


func _update_single_imprint_visual(
	idx: int,
	anchor: Node3D,
	w: float,
	tile_d: float,
	text_str: String,
	is_struck: bool,
	obs_str: String,
	tok: Dictionary
) -> void:
	var imp_root: Node3D = anchor.get_node_or_null("ObsImprintRoot") as Node3D
	if imp_root == null:
		return
	var show_imp: bool = not is_struck and _is_imprint_slot_token(idx, text_str, obs_str, tok)
	imp_root.visible = show_imp
	if not show_imp:
		return

	var fw: float = w * 0.92
	var fd: float = tile_d * 0.86
	var frame_t: float = 0.0055
	var top_b: MeshInstance3D = imp_root.get_node_or_null("FrameTop") as MeshInstance3D
	var bot_b: MeshInstance3D = imp_root.get_node_or_null("FrameBottom") as MeshInstance3D
	var left_b: MeshInstance3D = imp_root.get_node_or_null("FrameLeft") as MeshInstance3D
	var right_b: MeshInstance3D = imp_root.get_node_or_null("FrameRight") as MeshInstance3D
	var fill_b: MeshInstance3D = imp_root.get_node_or_null("ImprintFillBar") as MeshInstance3D

	if top_b != null and top_b.mesh is BoxMesh:
		(top_b.mesh as BoxMesh).size = Vector3(fw, 0.0028, frame_t)
		top_b.position = Vector3(0.0, 0.0468, -fd * 0.5 + frame_t * 0.5)
	if bot_b != null and bot_b.mesh is BoxMesh:
		(bot_b.mesh as BoxMesh).size = Vector3(fw, 0.0028, frame_t)
		bot_b.position = Vector3(0.0, 0.0468, fd * 0.5 - frame_t * 0.5)
	if left_b != null and left_b.mesh is BoxMesh:
		(left_b.mesh as BoxMesh).size = Vector3(frame_t, 0.0028, maxf(0.01, fd - frame_t * 2.0))
		left_b.position = Vector3(-fw * 0.5 + frame_t * 0.5, 0.0468, 0.0)
	if right_b != null and right_b.mesh is BoxMesh:
		(right_b.mesh as BoxMesh).size = Vector3(frame_t, 0.0028, maxf(0.01, fd - frame_t * 2.0))
		right_b.position = Vector3(fw * 0.5 - frame_t * 0.5, 0.0468, 0.0)

	if fill_b != null and fill_b.mesh is BoxMesh:
		var hold_sec: float = float(_imprint_state.get("hold_sec", _imprint_state.get("elapsed", 0.0)))
		var prog: float = clampf(hold_sec / maxf(IMPRINT_HOLD_SEC, 0.01), 0.0, 1.0)
		if bool(tok.get("imprinted", false)) or bool(_imprint_state.get("imprinted", _imprint_state.get("completed", false))):
			prog = 1.0
		var max_bar_w: float = maxf(0.02, fw - frame_t * 2.4)
		fill_b.visible = prog > 0.005
		if fill_b.visible:
			var cur_w: float = maxf(0.004, max_bar_w * prog)
			(fill_b.mesh as BoxMesh).size = Vector3(cur_w, 0.0036, 0.010)
			fill_b.position = Vector3(-max_bar_w * 0.5 + cur_w * 0.5, 0.0473, fd * 0.5 - 0.013)


func _refresh_imprint_visuals() -> void:
	for i in range(mini(_token_anchors.size(), _last_layout.size())):
		var anchor: Node3D = _token_anchors[i]
		if not is_instance_valid(anchor):
			continue
		var entry: Dictionary = _last_layout[i]
		var tok: Dictionary = _board_tokens[i] if i < _board_tokens.size() else {}
		_update_single_imprint_visual(
			i,
			anchor,
			float(entry.get("width", 0.20)),
			float(entry.get("depth", _compute_tile_depth(_font_scale))),
			str(entry.get("text", "")),
			bool(entry.get("struck", false)),
			str(tok.get("obstacle", "")),
			tok
		)


func _refresh_single_anchor_style(idx: int) -> void:
	if idx < 0 or idx >= _token_anchors.size() or idx >= _last_layout.size():
		return
	var anchor: Node3D = _token_anchors[idx]
	if is_instance_valid(anchor):
		_update_token_block_geometry_and_style(idx, anchor, _last_layout[idx])


func _refresh_all_anchor_styles() -> void:
	for i in range(mini(_token_anchors.size(), _last_layout.size())):
		_refresh_single_anchor_style(i)


func _get_token_effective_xz(idx: int) -> Vector2:
	if idx < 0 or idx >= _last_layout.size():
		return Vector2.ZERO
	var entry: Dictionary = _last_layout[idx]
	var base_pos: Vector3 = entry.get("pos", Vector3.ZERO) as Vector3
	var w: float = float(entry.get("width", 0.20))
	var d: float = float(entry.get("depth", _compute_tile_depth(_font_scale)))
	var out_xz := Vector2(base_pos.x, base_pos.z)
	if idx < _board_tokens.size():
		var tok: Dictionary = _board_tokens[idx]
		if str(tok.get("obstacle", "")) == "OBS_SHY_FLEE" and not _is_token_struck(tok):
			var raw_p: Variant = tok.get("pos", tok.get("pos_2d", null))
			if raw_p is Vector2 and bool(tok.get("_shy_pos_init", false)):
				var p2: Vector2 = raw_p as Vector2
				var hw: float = minf(w * 0.5, ARENA_HALF_X - 0.01)
				var hd: float = minf(d * 0.5, ARENA_HALF_Z - 0.01)
				out_xz.x = clampf(p2.x, -ARENA_HALF_X + hw, ARENA_HALF_X - hw)
				out_xz.y = clampf(p2.y, -ARENA_HALF_Z + hd, ARENA_HALF_Z - hd)
	return out_xz


func _apply_anchor_transform(idx: int) -> void:
	if idx < 0 or idx >= _token_anchors.size() or idx >= _last_layout.size():
		return
	var anchor: Node3D = _token_anchors[idx]
	if anchor == null or not is_instance_valid(anchor):
		return

	var eff_xz: Vector2 = _get_token_effective_xz(idx)
	var pos_y: float = DESK_TOKEN_Y
	if idx == _hovered_token_idx:
		pos_y += HOVER_LIFT_Y

	var sway_x: float = 0.0
	var sway_z: float = 0.0
	var rot_y: float = 0.0

	if idx < _board_tokens.size():
		var tok: Dictionary = _board_tokens[idx]
		if str(tok.get("obstacle", "")) == "OBS_SHY_FLEE" and not _is_token_struck(tok) and not bool(tok.get("corralled", false)):
			sway_x += sin(_anim_time * 3.1 + float(idx) * 1.7) * 0.0065
			sway_z += cos(_anim_time * 2.4 + float(idx) * 1.3) * 0.0045
			rot_y += sin(_anim_time * 2.8 + float(idx)) * 1.8

	if _tile_shakes.has(idx):
		var rem: float = float(_tile_shakes[idx])
		if rem > 0.0:
			var env: float = clampf(rem / TILE_SHAKE_DURATION_SEC, 0.0, 1.0)
			var elapsed: float = TILE_SHAKE_DURATION_SEC - rem
			sway_x += sin(elapsed * 96.0) * env * 0.013
			rot_y += sin(elapsed * 82.0) * env * 2.6

	anchor.position = Vector3(eff_xz.x + sway_x, pos_y, eff_xz.y + sway_z)
	anchor.rotation_degrees = Vector3(0.0, rot_y, 0.0)


func _sync_inserted_tile_visual(layout: Array[Dictionary]) -> void:
	var has_insert: bool = (_ins_text.strip_edges() != "" and _ins_pos >= 0)
	if not has_insert:
		if _inserted_tile_node != null and is_instance_valid(_inserted_tile_node):
			_inserted_tile_node.visible = false
		return

	_ensure_visual_root()
	_ensure_visual_assets()
	if _inserted_tile_node == null or not is_instance_valid(_inserted_tile_node):
		_inserted_tile_node = _create_inserted_tile_node()
		_tokens_root.add_child(_inserted_tile_node)

	var safe_scale: float = clampf(_font_scale, 0.5, 2.5)
	var tile_d: float = _compute_tile_depth(safe_scale)
	var max_span_x: float = (ARENA_HALF_X - 0.06) * 2.0
	var base_char_w: float = 0.095 * safe_scale
	var pad_w: float = 0.055 * minf(safe_scale, 1.4)
	var ins_w: float = clampf(float(maxi(1, _ins_text.length())) * base_char_w + pad_w, 0.15, max_span_x * 0.94)

	var kept_entries: Array[Dictionary] = []
	var max_row_z: float = 0.0
	for i in range(layout.size()):
		var e: Dictionary = layout[i]
		var ep: Vector3 = e.get("pos", Vector3.ZERO) as Vector3
		if i == 0 or ep.z > max_row_z:
			max_row_z = ep.z
		if not bool(e.get("struck", false)):
			kept_entries.append(e)

	var splice_x: float = 0.0
	if not kept_entries.is_empty():
		var cpos: int = clampi(_ins_pos, 0, kept_entries.size())
		if cpos <= 0:
			var first_e: Dictionary = kept_entries[0]
			splice_x = (first_e["pos"] as Vector3).x - float(first_e["width"]) * 0.5
		elif cpos >= kept_entries.size():
			var last_e: Dictionary = kept_entries[kept_entries.size() - 1]
			splice_x = (last_e["pos"] as Vector3).x + float(last_e["width"]) * 0.5
		else:
			var left_e: Dictionary = kept_entries[cpos - 1]
			var right_e: Dictionary = kept_entries[cpos]
			var lx: float = (left_e["pos"] as Vector3).x + float(left_e["width"]) * 0.5
			var rx: float = (right_e["pos"] as Vector3).x - float(right_e["width"]) * 0.5
			var lz: float = (left_e["pos"] as Vector3).z
			var rz: float = (right_e["pos"] as Vector3).z
			splice_x = (lx + rx) * 0.5 if is_equal_approx(lz, rz) else lx

	var half_ins_w: float = minf(ins_w * 0.5, ARENA_HALF_X - 0.02)
	var center_x: float = clampf(splice_x, -ARENA_HALF_X + half_ins_w, ARENA_HALF_X - half_ins_w)
	var center_z: float = clampf(max_row_z + tile_d + 0.036, -ARENA_HALF_Z + tile_d * 0.55, ARENA_HALF_Z - tile_d * 0.55)
	if layout.is_empty():
		center_z = 0.0

	var plinth: MeshInstance3D = _inserted_tile_node.get_node_or_null("TilePlinth") as MeshInstance3D
	if plinth != null and plinth.mesh is BoxMesh:
		(plinth.mesh as BoxMesh).size = Vector3(ins_w * 0.96, DESK_TOKEN_Y, tile_d * 0.94)
		plinth.position = Vector3(0.0, -DESK_TOKEN_Y * 0.5, 0.0)

	var base_mi: MeshInstance3D = _inserted_tile_node.get_node_or_null("TileBase") as MeshInstance3D
	if base_mi != null and base_mi.mesh is BoxMesh:
		(base_mi.mesh as BoxMesh).size = Vector3(ins_w, TILE_BASE_HEIGHT, tile_d)
		base_mi.position = Vector3(0.0, TILE_BASE_HEIGHT * 0.5, 0.0)

	var rim_mi: MeshInstance3D = _inserted_tile_node.get_node_or_null("GoldRim") as MeshInstance3D
	if rim_mi != null and rim_mi.mesh is BoxMesh:
		(rim_mi.mesh as BoxMesh).size = Vector3(ins_w * 0.98, 0.004, tile_d * 0.93)
		rim_mi.position = Vector3(0.0, 0.0415, 0.0)

	var face_mi: MeshInstance3D = _inserted_tile_node.get_node_or_null("FacePlate") as MeshInstance3D
	if face_mi != null and face_mi.mesh is BoxMesh:
		(face_mi.mesh as BoxMesh).size = Vector3(ins_w * 0.93, 0.005, tile_d * 0.86)
		face_mi.position = Vector3(0.0, 0.0435, 0.0)

	var caret_mi: MeshInstance3D = _inserted_tile_node.get_node_or_null("SpliceCaret") as MeshInstance3D
	if caret_mi != null:
		caret_mi.visible = not layout.is_empty()
		var caret_local_x: float = clampf(splice_x - center_x, -ins_w * 0.44, ins_w * 0.44)
		caret_mi.position = Vector3(caret_local_x, 0.036, -tile_d * 0.5 - 0.014)

	var lbl: Label3D = _inserted_tile_node.get_node_or_null("WordLabel") as Label3D
	if lbl != null:
		if _paper_font != null and lbl.font != _paper_font:
			lbl.font = _paper_font
		lbl.text = _ins_text
		lbl.pixel_size = _compute_fitted_label_pixel_size(_ins_text, ins_w, tile_d)

	_inserted_tile_node.position = Vector3(center_x, DESK_TOKEN_Y + 0.003, center_z)
	_inserted_tile_node.visible = true


func _create_inserted_tile_node() -> Node3D:
	var root := Node3D.new()
	root.name = "InsertedTileNode"
	root.add_child(_make_box_mesh_node("TilePlinth", Vector3(0.20, DESK_TOKEN_Y, 0.14), Vector3(0.0, -DESK_TOKEN_Y * 0.5, 0.0), _shared_plinth_mat))
	root.add_child(_make_box_mesh_node("TileBase", Vector3(0.22, TILE_BASE_HEIGHT, TILE_BASE_DEPTH), Vector3(0.0, TILE_BASE_HEIGHT * 0.5, 0.0), _shared_walnut_mat))
	root.add_child(_make_box_mesh_node("GoldRim", Vector3(0.215, 0.004, TILE_BASE_DEPTH * 0.93), Vector3(0.0, 0.0415, 0.0), _shared_gold_rim_mat))
	var ins_face_mat: StandardMaterial3D = _make_pbr_material(COLOR_FACE_INSERT, 0.86, 0.0, Color("#F5DCA0"), 0.12)
	root.add_child(_make_box_mesh_node("FacePlate", Vector3(0.205, 0.005, TILE_BASE_DEPTH * 0.86), Vector3(0.0, 0.0435, 0.0), ins_face_mat))
	var caret := _make_box_mesh_node("SpliceCaret", Vector3(0.012, 0.010, 0.024), Vector3(0.0, 0.036, -0.085), _shared_gold_rim_mat)
	root.add_child(caret)

	var lbl := Label3D.new()
	lbl.name = "WordLabel"
	lbl.position = Vector3(0.0, 0.048, 0.0)
	lbl.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	if _paper_font != null:
		lbl.font = _paper_font
	lbl.font_size = LABEL_FONT_PX
	lbl.shaded = false
	lbl.double_sided = true
	lbl.outline_size = 0
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	lbl.modulate = COLOR_INK_NORMAL
	lbl.render_priority = 2
	root.add_child(lbl)
	return root


func _ensure_live_strike_node() -> void:
	if _live_strike_mesh != null and is_instance_valid(_live_strike_mesh):
		return
	if _live_strike_mat == null:
		_live_strike_mat = StandardMaterial3D.new()
		_live_strike_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_live_strike_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_live_strike_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_live_strike_mat.albedo_color = Color(COLOR_CINNABAR.r, COLOR_CINNABAR.g, COLOR_CINNABAR.b, 0.90)
		_live_strike_mat.render_priority = 6
	_live_strike_mesh = _make_box_mesh_node("LiveStrikePreview", Vector3(0.10, 0.0035, 0.016), Vector3(0.0, 0.072, 0.0), _live_strike_mat)
	_live_strike_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_live_strike_mesh.visible = false
	_tokens_root.add_child(_live_strike_mesh)


func _ensure_live_marquee_node() -> void:
	if _live_marquee_root != null and is_instance_valid(_live_marquee_root):
		return
	if _live_marquee_edge_mat == null:
		_live_marquee_edge_mat = StandardMaterial3D.new()
		_live_marquee_edge_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_live_marquee_edge_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_live_marquee_edge_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_live_marquee_edge_mat.albedo_color = Color(COLOR_MARQUEE_GOLD.r, COLOR_MARQUEE_GOLD.g, COLOR_MARQUEE_GOLD.b, 0.90)
		_live_marquee_edge_mat.render_priority = 5
	if _live_marquee_fill_mat == null:
		_live_marquee_fill_mat = StandardMaterial3D.new()
		_live_marquee_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_live_marquee_fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_live_marquee_fill_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_live_marquee_fill_mat.albedo_color = Color(COLOR_MARQUEE_GOLD.r, COLOR_MARQUEE_GOLD.g, COLOR_MARQUEE_GOLD.b, 0.11)
		_live_marquee_fill_mat.render_priority = 4

	_live_marquee_root = Node3D.new()
	_live_marquee_root.name = "LiveMarqueeBox"
	for edge_name: String in ["TopEdge", "BottomEdge", "LeftEdge", "RightEdge"]:
		var edge_mi := _make_box_mesh_node(edge_name, Vector3(0.02, 0.003, 0.0075), Vector3(0.0, 0.068, 0.0), _live_marquee_edge_mat)
		edge_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_live_marquee_root.add_child(edge_mi)
	var fill_mi := _make_box_mesh_node("FillPlane", Vector3(0.02, 0.001, 0.02), Vector3(0.0, 0.0665, 0.0), _live_marquee_fill_mat)
	fill_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_live_marquee_root.add_child(fill_mi)
	_live_marquee_root.visible = false
	_tokens_root.add_child(_live_marquee_root)


func _tick_visual_animations(delta: float) -> void:
	if _token_anchors.is_empty():
		return

	if not _tile_shakes.is_empty():
		var finished: Array[int] = []
		for raw_k: Variant in _tile_shakes.keys():
			var k: int = int(raw_k)
			var next_rem: float = float(_tile_shakes[k]) - delta
			if next_rem <= 0.0:
				finished.append(k)
			else:
				_tile_shakes[k] = next_rem
				_apply_anchor_transform(k)
		for fin_idx: int in finished:
			_tile_shakes.erase(fin_idx)
			_apply_anchor_transform(fin_idx)

	var count: int = mini(_token_anchors.size(), _board_tokens.size())
	for i in range(count):
		var anchor: Node3D = _token_anchors[i]
		if anchor == null or not is_instance_valid(anchor):
			continue
		var tok: Dictionary = _board_tokens[i]
		var obs_str: String = str(tok.get("obstacle", ""))

		if obs_str == "OBS_SHY_FLEE" and not _is_token_struck(tok) and not bool(tok.get("corralled", false)):
			_apply_anchor_transform(i)

		var regen_rail: MeshInstance3D = anchor.get_node_or_null("ObsRegenRail") as MeshInstance3D
		if regen_rail != null and regen_rail.visible:
			var rmat: StandardMaterial3D = regen_rail.material_override as StandardMaterial3D
			if rmat != null:
				var is_regrowing: bool = bool(tok.get("regen_pending", false)) or float(tok.get("regen_timer", 0.0)) > 0.0
				var freq: float = 8.5 if is_regrowing else 3.2
				var pulse: float = 0.5 + 0.5 * sin(_anim_time * freq + float(i))
				rmat.emission_energy_multiplier = lerpf(0.35, 1.15 if is_regrowing else 0.78, pulse)


func _resolve_canonical_insert_pos(clean_text: String) -> int:
	var norm_target: String = _algebra_normalize(clean_text)
	var cur_keep: Array[int] = get_keep_indices()
	var fallback_match_pos: int = -1
	var outcomes: Variant = _scene_data.get("solutions", [])
	if outcomes is Array:
		for raw_sol: Variant in outcomes as Array:
			if not (raw_sol is Dictionary):
				continue
			var sol: Dictionary = raw_sol as Dictionary
			var sol_ins: String = _algebra_normalize(str(sol.get("insert_text", "")))
			if sol_ins == "" or sol_ins != norm_target:
				continue
			var raw_p: Variant = sol.get("insert_pos", 0)
			var cand_pos: int = 0 if raw_p == null else int(raw_p)
			if fallback_match_pos < 0:
				fallback_match_pos = cand_pos
			var sol_keep_raw: Variant = sol.get("keep_indices", [])
			if sol_keep_raw is Array:
				var sol_keep: Array[int] = []
				for k_v: Variant in sol_keep_raw as Array:
					sol_keep.append(int(k_v))
				if sol_keep == cur_keep:
					return cand_pos
	if fallback_match_pos >= 0:
		return fallback_match_pos
	if _seam_locked and _seam_state.has("seam_index"):
		return maxi(0, int(_seam_state.get("seam_index", 0)))
	return cur_keep.size()


static func _segment_intersects_rect_t(a: Vector2, b: Vector2, rect: Rect2) -> float:
	var r: Rect2 = rect.abs()
	var min_x: float = r.position.x
	var max_x: float = r.position.x + r.size.x
	var min_y: float = r.position.y
	var max_y: float = r.position.y + r.size.y

	if a.distance_squared_to(b) < 1e-8:
		if a.x >= min_x and a.x <= max_x and a.y >= min_y and a.y <= max_y:
			return 0.0
		return -1.0

	var d: Vector2 = b - a
	var t_min: float = 0.0
	var t_max: float = 1.0

	if absf(d.x) < 1e-8:
		if a.x < min_x or a.x > max_x:
			return -1.0
	else:
		var tx1: float = (min_x - a.x) / d.x
		var tx2: float = (max_x - a.x) / d.x
		if tx1 > tx2:
			var tmp_x: float = tx1
			tx1 = tx2
			tx2 = tmp_x
		t_min = maxf(t_min, tx1)
		t_max = minf(t_max, tx2)
		if t_min > t_max:
			return -1.0

	if absf(d.y) < 1e-8:
		if a.y < min_y or a.y > max_y:
			return -1.0
	else:
		var ty1: float = (min_y - a.y) / d.y
		var ty2: float = (max_y - a.y) / d.y
		if ty1 > ty2:
			var tmp_y: float = ty1
			ty1 = ty2
			ty2 = tmp_y
		t_min = maxf(t_min, ty1)
		t_max = minf(t_max, ty2)
		if t_min > t_max:
			return -1.0

	return t_min if t_min <= t_max else -1.0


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
		var b: Dictionary = get_token_bounds(i)
		var cx: float = float(b.get("center_x", 0.0))
		var cz: float = float(b.get("center_z", 0.0))
		var w: float = float(b.get("width", 0.24))
		var d: float = float(b.get("depth", 0.16))
		var rect := Rect2(Vector2(cx - w * 0.5, cz - d * 0.5), Vector2(w, d))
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
