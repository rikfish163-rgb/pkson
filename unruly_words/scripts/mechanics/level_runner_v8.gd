class_name LevelRunnerV8
extends Node
## 完整 22 节点（LVL_01..18 + INT_01..04）状态机、64 格无感分流路由与跨周物件接力调度器。
## 严格遵守 V8_IMPLEMENTATION_CONTRACT.md：零全局 time_scale 篡改、零联网、零问卷打分、纯安全节点访问。

signal node_entered(node_id: String, day: int, meta: Dictionary)
signal node_completed(node_id: String, commit_payload: Dictionary)
signal relay_triggered(relay_id: String, payload: Dictionary)
signal journey_completed(summary: Dictionary)

const MIN_CALENDAR_DAY: int = 1
const MAX_CALENDAR_DAY: int = 25

const SLICE_V1_MAIN: String = "V1_MAIN"
const SLICE_P0_SHORT_LETTER: String = "P0_SHORT_LETTER"
const SLICE_P0_SIX_LEVELS: String = "P0_SIX_LEVELS"

const VALID_LIFE_PACKS: Array[String] = ["L1", "L2", "L3", "L4", "L5", "L6"]
const VALID_CONFLICT_ARCS: Array[String] = ["A", "B", "C", "D", "E", "F", "G", "M"]
const VALID_PRONOUNS: Array[String] = ["TA", "她", "他"]

const RELAY_DAY01_NOODLE_STROKE: String = "day1_noodle_stroke"
const RELAY_DAY08_FRIDGE_ORIGAMI: String = "day8_fridge_origami"
const RELAY_DAY17_SHELF_POLAROID: String = "day17_shelf_polaroid"
const RELAY_DAY25_WAX_IMPRINT: String = "day25_wax_imprint"

const FORBIDDEN_SCORING_KEYS: Array[String] = [
	"love_meter",
	"hesitation_score",
	"nudge_tier",
	"model_inference",
	"hesitation_ms",
	"drag_back_count",
]

const CANONICAL_V1_SEQUENCE: Array[String] = [
	"LVL_01",
	"INT_01",
	"LVL_02",
	"LVL_03",
	"LVL_04",
	"LVL_05",
	"LVL_06",
	"INT_02",
	"LVL_07",
	"LVL_08",
	"LVL_09",
	"LVL_10",
	"LVL_11",
	"INT_03",
	"LVL_12",
	"LVL_13",
	"LVL_14",
	"LVL_15",
	"LVL_16",
	"INT_04",
	"LVL_17",
	"LVL_18",
]

const CANONICAL_P0_SHORT_SEQUENCE: Array[String] = [
	"LVL_01",
	"INT_02",
	"LVL_17",
	"LVL_18",
]

const CANONICAL_P0_SIX_SEQUENCE: Array[String] = [
	"LVL_02",
	"LVL_03",
	"LVL_07",
	"LVL_08",
	"LVL_13",
	"LVL_17",
]

const CANONICAL_DAYS: Dictionary = {
	"LVL_01": 1,
	"INT_01": 2,
	"LVL_02": 2,
	"LVL_03": 3,
	"LVL_04": 4,
	"LVL_05": 5,
	"LVL_06": 6,
	"INT_02": 8,
	"LVL_07": 10,
	"LVL_08": 11,
	"LVL_09": 12,
	"LVL_10": 14,
	"LVL_11": 15,
	"INT_03": 17,
	"LVL_12": 18,
	"LVL_13": 19,
	"LVL_14": 21,
	"LVL_15": 23,
	"LVL_16": 24,
	"INT_04": 24,
	"LVL_17": 25,
	"LVL_18": 25,
}

const CANONICAL_ACTS: Dictionary = {
	"LVL_01": 0,
	"INT_01": 0,
	"LVL_02": 1,
	"LVL_03": 1,
	"LVL_04": 1,
	"LVL_05": 1,
	"LVL_06": 1,
	"INT_02": 1,
	"LVL_07": 2,
	"LVL_08": 2,
	"LVL_09": 2,
	"LVL_10": 2,
	"LVL_11": 2,
	"INT_03": 2,
	"LVL_12": 3,
	"LVL_13": 3,
	"LVL_14": 3,
	"LVL_15": 3,
	"LVL_16": 3,
	"INT_04": 3,
	"LVL_17": 4,
	"LVL_18": 4,
}

var _registry: RefCounted = null
var _configured: bool = false
var _slice_name: String = SLICE_V1_MAIN
var _min_day: int = MIN_CALENDAR_DAY
var _max_day: int = MAX_CALENDAR_DAY
var _node_sequence: Array[String] = []

var _current_index: int = -1
var _current_node_id: String = ""
var _current_node_data: Dictionary = {}
var _current_day: int = 0
var _prev_day: int = 0
var _last_cursor_stage: int = 0
var _current_node_committed: bool = false

var _life_pack: String = "L1"
var _conflict_arc: String = "A"
var _pronoun: String = "TA"
var _route_settings: Dictionary = {}
var _route_cell: Dictionary = {}

var _completed_nodes: Array[String] = []
var _commit_history: Array[Dictionary] = []
var _relay_flags: Dictionary = {}
var _journey_finished: bool = false
var _journey_completed_emitted: bool = false


func _init() -> void:
	_reset_relay_flags()


func configure(registry: RefCounted = null, slice_name: String = SLICE_V1_MAIN) -> void:
	if registry != null:
		_registry = registry
	elif _registry == null:
		var default_reg := ConfigRegistry.new()
		default_reg.load_all()
		_registry = default_reg

	if _registry != null:
		var already_loaded: bool = false
		if _registry.has_method("is_loaded"):
			already_loaded = bool(_registry.call("is_loaded"))
		if not already_loaded and _registry.has_method("load_all"):
			_registry.call("load_all")

	_slice_name = _normalize_slice_name(slice_name)
	_load_calendar_constraints()
	_node_sequence = _build_sequence_for_slice(_slice_name)
	_configured = true

	if _route_cell.is_empty():
		set_seamless_route(_life_pack, _conflict_arc, _pronoun, _route_settings)


func get_node_sequence() -> Array[String]:
	_ensure_configured()
	var copy: Array[String] = []
	for nid: String in _node_sequence:
		copy.append(nid)
	return copy


func start_journey(slice_name: String = SLICE_V1_MAIN) -> Dictionary:
	var target_slice: String = _slice_name if slice_name.strip_edges().is_empty() else _normalize_slice_name(slice_name)
	configure(_registry, target_slice)

	_current_index = -1
	_current_node_id = ""
	_current_node_data.clear()
	_current_day = 0
	_prev_day = 0
	_last_cursor_stage = 0
	_current_node_committed = false
	_completed_nodes.clear()
	_commit_history.clear()
	_journey_finished = false
	_journey_completed_emitted = false
	_reset_relay_flags()

	if _node_sequence.is_empty():
		return {
			"ok": false,
			"error": "empty_sequence",
			"slice_name": _slice_name,
			"sequence": get_node_sequence(),
		}

	var first_res: Dictionary = load_node(_node_sequence[0])
	if not bool(first_res.get("ok", false)):
		return first_res

	return {
		"ok": true,
		"slice_name": _slice_name,
		"sequence": get_node_sequence(),
		"total_nodes": _node_sequence.size(),
		"node_id": _current_node_id,
		"day": _current_day,
		"current_node": get_current_node(),
		"route_cell": get_route_cell(),
		"relay_flags": get_relay_flags(),
	}


func load_node(node_id: String) -> Dictionary:
	_ensure_configured()
	var clean_id: String = node_id.strip_edges()
	if clean_id.is_empty():
		return {
			"ok": false,
			"error": "empty_node_id",
			"node_id": clean_id,
		}

	var level_cfg: Dictionary = _query_level(clean_id)
	var phrase_scene: Dictionary = _query_phrase_scene(clean_id)
	if level_cfg.is_empty() and phrase_scene.is_empty() and not _is_canonical_fallback_allowed(clean_id):
		return {
			"ok": false,
			"error": "unknown_node",
			"node_id": clean_id,
		}

	var day: int = _extract_node_day(clean_id, level_cfg, phrase_scene)
	if day < _min_day or day > _max_day:
		return {
			"ok": false,
			"error": "day_out_of_range",
			"node_id": clean_id,
			"day": day,
			"prev_day": _current_day,
			"min_day": _min_day,
			"max_day": _max_day,
		}

	if _current_day > 0 and day < _current_day:
		return {
			"ok": false,
			"error": "non_monotonic_day",
			"node_id": clean_id,
			"day": day,
			"prev_day": _current_day,
		}

	var act: int = _extract_node_act(clean_id, level_cfg, phrase_scene)
	var chapter_cfg: Dictionary = _query_chapter(act)
	var filtered_scene: Dictionary = (
		SafetyGuardrails.apply_reconcile_filter(phrase_scene, _route_settings)
		if not phrase_scene.is_empty()
		else {}
	)

	var prev_day_val: int = _current_day
	_prev_day = prev_day_val
	_current_day = day
	_current_node_id = clean_id
	_current_node_committed = false
	_current_index = _node_sequence.find(clean_id)

	var node_type: String = str(level_cfg.get("node_type", "INTERLUDE" if clean_id.begins_with("INT_") else "MAIN_PUZZLE"))
	var light_phase: String = str(level_cfg.get("light_phase", chapter_cfg.get("primary_light_phase", "night")))
	var cursor_stage: int = int(level_cfg.get("cursor_stage", chapter_cfg.get("cursor_stage", 1)))
	var quadrants: Array = _dup_array(level_cfg.get("quadrants", filtered_scene.get("quadrants", ["QUAD_DESK"])))
	var verbs: Array = _dup_array(level_cfg.get("verbs", filtered_scene.get("verbs", [])))
	var obstacles: Array = _dup_array(level_cfg.get("obstacles", filtered_scene.get("obstacles", [])))
	var hints: Array = _dup_array(level_cfg.get("hints", []))
	var bound_props: Array = _dup_array(level_cfg.get("bound_props", []))
	var audio_cue_ids: Array = _dup_array(level_cfg.get("audio_cue_ids", []))
	var second_pen_hook: Dictionary = _dup_dict(level_cfg.get("second_pen_hook", {}))
	var raw_title: String = str(level_cfg.get("title", clean_id))
	var arc_hook_id: String = _resolve_arc_node_hook(clean_id)

	_current_node_data = {
		"ok": true,
		"node_id": clean_id,
		"node_type": node_type,
		"act": act,
		"day": day,
		"prev_day": prev_day_val,
		"time": str(level_cfg.get("time", filtered_scene.get("time", "21:00"))),
		"v61_anchor": str(level_cfg.get("v61_anchor", filtered_scene.get("v61_anchor", ""))),
		"title": _bind_pronoun_text(raw_title),
		"light_phase": light_phase,
		"quadrants": quadrants,
		"verbs": verbs,
		"obstacles": obstacles,
		"slices": _dup_array(level_cfg.get("slices", [_slice_name])),
		"cursor_stage": cursor_stage,
		"supports_route_keep": bool(level_cfg.get("supports_route_keep", true)),
		"hints": hints,
		"bound_props": bound_props,
		"audio_cue_ids": audio_cue_ids,
		"second_pen_hook": second_pen_hook,
		"chapter": chapter_cfg.duplicate(true),
		"phrase_scene": filtered_scene,
		"arc_node_hook": arc_hook_id,
		"slice_name": _slice_name,
		"sequence_index": _current_index,
		"pronoun": _pronoun,
		"route_cell": get_route_cell(),
		"relay_flags": get_relay_flags(),
	}

	var entered_meta: Dictionary = _current_node_data.duplicate(true)
	node_entered.emit(clean_id, day, entered_meta)
	_publish_node_entered_to_bus(clean_id, day, act, light_phase, cursor_stage, quadrants)
	_last_cursor_stage = cursor_stage
	return _current_node_data.duplicate(true)


func get_current_node() -> Dictionary:
	return _current_node_data.duplicate(true)


func get_current_day() -> int:
	return _current_day


func set_seamless_route(
	life_pack: String,
	conflict_arc: String,
	pronoun: String = "TA",
	settings: Dictionary = {}
) -> Dictionary:
	_ensure_configured()

	var clean_settings: Dictionary = _sanitize_dict(settings)
	if clean_settings.is_empty():
		clean_settings = _read_ledger_settings_if_available()

	var resolved_from_note: Dictionary = _resolve_p0_note_anchor(life_pack, conflict_arc)
	var norm_pack: String = _normalize_life_pack(str(resolved_from_note.get("life_pack", life_pack)))
	var norm_arc: String = _normalize_conflict_arc(str(resolved_from_note.get("conflict_arc", conflict_arc)))
	var norm_pronoun: String = _normalize_pronoun(pronoun)

	var conflict_cfg: Dictionary = _query_table("conflict_arcs")
	var cell: Dictionary = SafetyGuardrails.resolve_silent_route_64(
		norm_pack,
		norm_arc,
		clean_settings,
		conflict_cfg
	)

	var effective_pack: String = _normalize_life_pack(str(cell.get("life_pack", cell.get("life_pack_id", norm_pack))))
	var effective_arc: String = _normalize_conflict_arc(str(cell.get("conflict_arc", cell.get("conflict_arc_id", norm_arc))))
	var pack_cfg: Dictionary = _query_life_pack(effective_pack)
	if not pack_cfg.is_empty():
		pack_cfg = SafetyGuardrails.apply_reconcile_filter(pack_cfg, clean_settings)
	var arc_cfg: Dictionary = _query_conflict_arc(effective_arc)

	cell["cell_id"] = str(cell.get("cell_id", "CELL_%s_%s" % [effective_pack, effective_arc]))
	cell["life_pack"] = effective_pack
	cell["life_pack_id"] = effective_pack
	cell["conflict_arc"] = effective_arc
	cell["conflict_arc_id"] = effective_arc
	cell["requested_life_pack"] = norm_pack
	cell["requested_conflict_arc"] = norm_arc
	cell["pronoun"] = norm_pronoun
	cell["questionnaire_used"] = false
	cell["reconcile_safe"] = bool(cell.get("reconcile_safe", true))
	cell["filtered"] = bool(cell.get("filtered", false))
	cell["life_pack_label_zh"] = str(pack_cfg.get("label_zh", ""))
	cell["arc_name_zh"] = str(arc_cfg.get("name_zh", ""))
	cell["desk_props"] = _dup_array(pack_cfg.get("desk_props", []))
	cell["node_hooks"] = _dup_dict(arc_cfg.get("node_hooks", {}))

	_life_pack = effective_pack
	_conflict_arc = effective_arc
	_pronoun = norm_pronoun
	_route_settings = clean_settings.duplicate(true)
	_route_cell = _sanitize_dict(cell)

	if not _current_node_data.is_empty():
		_current_node_data["pronoun"] = _pronoun
		_current_node_data["route_cell"] = _route_cell.duplicate(true)
		_current_node_data["arc_node_hook"] = _resolve_arc_node_hook(_current_node_id)

	return _route_cell.duplicate(true)


func get_route_cell() -> Dictionary:
	_ensure_configured()
	if _route_cell.is_empty():
		set_seamless_route(_life_pack, _conflict_arc, _pronoun, _route_settings)
	return _route_cell.duplicate(true)


func commit_current_node(commit_payload: Dictionary = {}) -> Dictionary:
	_ensure_configured()
	if _current_node_id.is_empty():
		return {
			"ok": false,
			"error": "no_active_node",
		}

	var clean_payload: Dictionary = _sanitize_dict(commit_payload)

	# 若提交中附带无感锚定线索（如 INT_01 便签、N3/N4_PRE 应对倾向或称谓），自动静默更新 64 格路由
	if clean_payload.has("life_pack") or clean_payload.has("conflict_arc") or clean_payload.has("pronoun") or clean_payload.has("note_id"):
		var next_pack: String = str(clean_payload.get("note_id", clean_payload.get("life_pack", _life_pack)))
		var next_arc: String = str(clean_payload.get("conflict_arc", _conflict_arc))
		var next_pronoun: String = str(clean_payload.get("pronoun", _pronoun))
		var next_settings: Dictionary = _dup_dict(clean_payload.get("settings", _route_settings))
		set_seamless_route(next_pack, next_arc, next_pronoun, next_settings)

	var scene_data: Dictionary = _dup_dict(_current_node_data.get("phrase_scene", {}))
	var draft_eval: Dictionary = _evaluate_commit_draft(clean_payload, scene_data)
	var is_route_keep: bool = _resolve_is_route_keep(clean_payload, draft_eval)
	var built_text: String = str(
		clean_payload.get(
			"built_text",
			clean_payload.get("text", draft_eval.get("built_text", ""))
		)
	)

	var peaceful_aftermath: bool = true
	var retreat_aftermath: bool = false
	var reply_tier: String = "A"
	var crisis_info: Dictionary = {}

	if is_route_keep:
		# 硬不变量：Route_Keep 走温和余波，永不触发惩罚或 Tier D
		peaceful_aftermath = true
		retreat_aftermath = false
		reply_tier = "A"
	else:
		var is_preset: bool = bool(clean_payload.get("is_preset_token", not clean_payload.has("free_text")))
		var tier_res: Dictionary = SafetyGuardrails.classify_reply_tier(
			built_text,
			false,
			{"crisis_cfg": {"is_preset_token": is_preset}}
		)
		reply_tier = str(tier_res.get("tier", "B"))
		if reply_tier == "STAGE0_CRISIS":
			crisis_info = _dup_dict(tier_res.get("crisis", {}))
			retreat_aftermath = false
			peaceful_aftermath = true
			_publish_crisis_gate_to_bus(_current_node_id)
		else:
			retreat_aftermath = bool(tier_res.get("retreat_aftermath", false))
			peaceful_aftermath = not retreat_aftermath

	var default_keep_echo: String = str(scene_data.get("route_keep_echo", "原样留着也算数。"))
	var raw_echo: String = str(
		clean_payload.get(
			"echo_text",
			default_keep_echo if is_route_keep else str(draft_eval.get("echo_text", built_text))
		)
	)
	var echo_text: String = _bind_pronoun_text(raw_echo)
	var delivery_state: String = str(
		clean_payload.get(
			"delivery_state",
			clean_payload.get("delivery", "kept_peaceful" if is_route_keep else str(draft_eval.get("delivery", "sent")))
		)
	)

	var relay_outcome: Dictionary = _evaluate_relay_on_node(_current_node_id, _current_day, clean_payload, built_text)
	_current_node_committed = true
	if not _completed_nodes.has(_current_node_id):
		_completed_nodes.append(_current_node_id)

	var result: Dictionary = clean_payload.duplicate(true)
	result["ok"] = true
	result["node_id"] = _current_node_id
	result["day"] = _current_day
	result["act"] = int(_current_node_data.get("act", 0))
	result["slice_name"] = _slice_name
	result["is_route_keep"] = is_route_keep
	result["peaceful_aftermath"] = peaceful_aftermath
	result["retreat_aftermath"] = retreat_aftermath
	result["penalty_applied"] = false
	result["penalty"] = 0
	result["tier"] = reply_tier
	result["aftermath_mode"] = (
		"peaceful_route_keep"
		if is_route_keep
		else ("retreat_aftermath" if retreat_aftermath else "gentle_echo")
	)
	result["built_text"] = built_text
	result["echo_text"] = echo_text
	result["delivery_state"] = delivery_state
	result["pronoun"] = _pronoun
	result["route_cell"] = get_route_cell()
	result["relay_triggered"] = bool(relay_outcome.get("triggered", false))
	result["relay_id"] = str(relay_outcome.get("relay_id", ""))
	result["relay_flags"] = get_relay_flags()
	if not crisis_info.is_empty():
		result["crisis"] = crisis_info

	_commit_history.append(_sanitize_dict(result))
	_current_node_data["relay_flags"] = get_relay_flags()

	node_completed.emit(_current_node_id, result.duplicate(true))
	_publish_node_committed_to_bus(result)

	if _is_at_final_sequence_node():
		_journey_finished = true
		_emit_journey_completed_once()

	return result.duplicate(true)


func advance_next() -> Dictionary:
	_ensure_configured()
	if _node_sequence.is_empty():
		return {
			"ok": false,
			"error": "empty_sequence",
		}

	if _current_node_id.is_empty():
		var first_loaded: Dictionary = load_node(_node_sequence[0])
		if bool(first_loaded.get("ok", false)):
			first_loaded["advanced"] = true
			first_loaded["has_next"] = true
			first_loaded["finished"] = false
			first_loaded["journey_completed"] = false
		return first_loaded

	# 若调用方未显式 commit_current_node 直接推进，仍在离开当前节点前自动追踪接力锚点
	if not _current_node_committed:
		_evaluate_relay_on_node(_current_node_id, _current_day, {}, "")
		if not _completed_nodes.has(_current_node_id):
			_completed_nodes.append(_current_node_id)

	var next_index: int = _resolve_next_sequence_index()
	if next_index < 0 or next_index >= _node_sequence.size():
		_journey_finished = true
		var summary: Dictionary = _emit_journey_completed_once()
		return {
			"ok": true,
			"advanced": false,
			"has_next": false,
			"finished": true,
			"journey_completed": true,
			"node_id": "",
			"day": _current_day,
			"summary": summary,
		}

	var next_node_id: String = _node_sequence[next_index]
	var loaded: Dictionary = load_node(next_node_id)
	if not bool(loaded.get("ok", false)):
		return loaded

	loaded["advanced"] = true
	loaded["has_next"] = true
	loaded["finished"] = false
	loaded["journey_completed"] = false
	return loaded


func get_relay_flags() -> Dictionary:
	return _relay_flags.duplicate(true)


# ---------------- Internal Helpers ----------------

func _ensure_configured() -> void:
	if not _configured or _registry == null:
		configure(_registry, _slice_name)


func _reset_relay_flags() -> void:
	_relay_flags = {
		RELAY_DAY01_NOODLE_STROKE: false,
		RELAY_DAY08_FRIDGE_ORIGAMI: false,
		RELAY_DAY17_SHELF_POLAROID: false,
		RELAY_DAY25_WAX_IMPRINT: false,
		"LVL_01": false,
		"INT_02": false,
		"INT_03": false,
		"LVL_18": false,
		"heated_noodle": false,
		"stroke_recorded": false,
		"origami_folded": false,
		"fridge_echo_unfolded": false,
		"polaroid_archived": false,
		"wax_seal_imprinted": false,
		"imprint_character": "",
		"triggered_relays": [],
		"relay_count": 0,
		"chain_completed": false,
	}


func _normalize_slice_name(raw_slice: String) -> String:
	var s: String = raw_slice.strip_edges()
	if s.is_empty():
		return SLICE_V1_MAIN
	var upper: String = s.to_upper()
	match upper:
		"V1_MAIN", "V1_FULL", "V1":
			return SLICE_V1_MAIN
		"P0_SHORT_LETTER", "P0_SHORT":
			return SLICE_P0_SHORT_LETTER
		"P0_SIX_LEVELS", "P0_SHOWCASE", "P0_SIX":
			return SLICE_P0_SIX_LEVELS
		_:
			return s


func _load_calendar_constraints() -> void:
	_min_day = MIN_CALENDAR_DAY
	_max_day = MAX_CALENDAR_DAY
	var chapters_table: Dictionary = _query_table("chapters")
	var cal_var: Variant = chapters_table.get("calendar_range", null)
	if cal_var is Dictionary:
		var cal: Dictionary = cal_var as Dictionary
		_min_day = int(cal.get("min_day", MIN_CALENDAR_DAY))
		_max_day = int(cal.get("max_day", MAX_CALENDAR_DAY))


func _build_sequence_for_slice(target_slice: String) -> Array[String]:
	var ordered_candidates: Array[String] = []
	var seen: Dictionary = {}

	# 1. 优先从 chapters.json 的 act 0..4 读取标准节点顺序
	for act_idx: int in range(5):
		var chap: Dictionary = _query_chapter(act_idx)
		var nids_var: Variant = chap.get("node_ids", chap.get("nodes", []))
		if nids_var is Array:
			for raw_nid: Variant in nids_var as Array:
				var nid: String = ""
				if raw_nid is Dictionary:
					nid = str((raw_nid as Dictionary).get("node_id", ""))
				else:
					nid = str(raw_nid)
				if not nid.is_empty() and not seen.has(nid):
					seen[nid] = true
					ordered_candidates.append(nid)

	# 2. 补充 levels.json 中存在但未在 chapters 列出的节点
	var all_levels: Array = _query_all_levels()
	for raw_lv: Variant in all_levels:
		if raw_lv is Dictionary:
			var nid: String = str((raw_lv as Dictionary).get("node_id", ""))
			if not nid.is_empty() and not seen.has(nid):
				seen[nid] = true
				ordered_candidates.append(nid)

	# 3. 按 levels.json 的 slices 字段过滤目标切片并校验单调非递减日期
	var filtered: Array[String] = []
	var last_day: int = 0
	for nid: String in ordered_candidates:
		var lv: Dictionary = _query_level(nid)
		if lv.is_empty():
			continue
		var slices_var: Variant = lv.get("slices", [])
		var matches_slice: bool = false
		if slices_var is Array:
			for sl: Variant in slices_var as Array:
				if str(sl) == target_slice:
					matches_slice = true
					break
		elif target_slice == SLICE_V1_MAIN:
			matches_slice = true

		if matches_slice:
			var lv_day: int = int(lv.get("day", CANONICAL_DAYS.get(nid, last_day)))
			if lv_day >= _min_day and lv_day <= _max_day and lv_day >= last_day:
				filtered.append(nid)
				last_day = lv_day

	if not filtered.is_empty():
		return filtered

	# 4. 静态兜底（当测试注入空/极简 Mock ConfigRegistry 时仍保证切片可运行）
	var fallback_src: Array[String] = CANONICAL_V1_SEQUENCE
	if target_slice == SLICE_P0_SHORT_LETTER:
		fallback_src = CANONICAL_P0_SHORT_SEQUENCE
	elif target_slice == SLICE_P0_SIX_LEVELS:
		fallback_src = CANONICAL_P0_SIX_SEQUENCE

	var out: Array[String] = []
	for item: String in fallback_src:
		out.append(item)
	return out


func _evaluate_relay_on_node(
	node_id: String,
	day: int,
	payload: Dictionary,
	built_text: String
) -> Dictionary:
	# 辅线追踪：LVL_06 冰箱折纸蓄力与 LVL_17 落笔字符预记录（不额外发射 4 拍主接力信号）
	if node_id == "LVL_06":
		_relay_flags["origami_folded"] = true
	elif node_id == "LVL_17":
		var cand_char: String = str(payload.get("imprint_character", payload.get("imprint_text", ""))).strip_edges()
		if cand_char.is_empty():
			if built_text.find("我在") != -1:
				cand_char = "我在"
			elif built_text.find("我") != -1:
				cand_char = "我"
		if not cand_char.is_empty():
			_relay_flags["imprint_character"] = cand_char

	var relay_id: String = ""
	var relay_payload: Dictionary = {}

	if node_id == "LVL_01" and not bool(_relay_flags.get(RELAY_DAY01_NOODLE_STROKE, false)):
		relay_id = RELAY_DAY01_NOODLE_STROKE
		var heated: bool = bool(payload.get("heated_noodle", payload.get("opened_chopsticks", true)))
		var stroke_saved: bool = bool(payload.get("stroke_recorded", true))
		_relay_flags[RELAY_DAY01_NOODLE_STROKE] = true
		_relay_flags["LVL_01"] = true
		_relay_flags["heated_noodle"] = heated
		_relay_flags["stroke_recorded"] = stroke_saved
		relay_payload = {
			"relay_id": relay_id,
			"stage": 1,
			"node_id": node_id,
			"day": day,
			"prop_ids": ["prop_noodle_bowl", "prop_chopsticks"],
			"heated_noodle": heated,
			"stroke_recorded": stroke_saved,
			"next_target_node": "INT_02",
		}
	elif node_id == "INT_02" and not bool(_relay_flags.get(RELAY_DAY08_FRIDGE_ORIGAMI, false)):
		relay_id = RELAY_DAY08_FRIDGE_ORIGAMI
		var from_day1: bool = bool(_relay_flags.get(RELAY_DAY01_NOODLE_STROKE, false))
		_relay_flags[RELAY_DAY08_FRIDGE_ORIGAMI] = true
		_relay_flags["INT_02"] = true
		_relay_flags["fridge_echo_unfolded"] = true
		relay_payload = {
			"relay_id": relay_id,
			"stage": 2,
			"node_id": node_id,
			"day": day,
			"prop_ids": ["prop_sticky_note", "prop_fridge_magnet"],
			"upstream_day1_seeded": from_day1,
			"replays_day1_stroke": from_day1,
			"fridge_echo_unfolded": true,
			"next_target_node": "INT_03",
		}
	elif node_id == "INT_03" and not bool(_relay_flags.get(RELAY_DAY17_SHELF_POLAROID, false)):
		relay_id = RELAY_DAY17_SHELF_POLAROID
		var from_day8: bool = bool(_relay_flags.get(RELAY_DAY08_FRIDGE_ORIGAMI, false))
		_relay_flags[RELAY_DAY17_SHELF_POLAROID] = true
		_relay_flags["INT_03"] = true
		_relay_flags["polaroid_archived"] = true
		relay_payload = {
			"relay_id": relay_id,
			"stage": 3,
			"node_id": node_id,
			"day": day,
			"prop_ids": ["prop_polaroid_frame", "prop_noodle_bowl", "prop_mug_warm"],
			"upstream_day8_echoed": from_day8,
			"polaroid_archived": true,
			"next_target_node": "LVL_18",
		}
	elif node_id == "LVL_18" and not bool(_relay_flags.get(RELAY_DAY25_WAX_IMPRINT, false)):
		relay_id = RELAY_DAY25_WAX_IMPRINT
		var imprint_char: String = str(
			payload.get(
				"imprint_character",
				payload.get("imprint_text", _relay_flags.get("imprint_character", ""))
			)
		).strip_edges()
		if imprint_char.is_empty():
			imprint_char = "我在" if built_text.find("我在") != -1 else "我"
		_relay_flags[RELAY_DAY25_WAX_IMPRINT] = true
		_relay_flags["LVL_18"] = true
		_relay_flags["wax_seal_imprinted"] = true
		_relay_flags["imprint_character"] = imprint_char
		relay_payload = {
			"relay_id": relay_id,
			"stage": 4,
			"node_id": node_id,
			"day": day,
			"prop_ids": ["prop_wax_letter", "prop_polaroid_frame", "prop_sticky_note"],
			"wax_seal_imprinted": true,
			"imprint_character": imprint_char,
			"upstream_day1_seeded": bool(_relay_flags.get(RELAY_DAY01_NOODLE_STROKE, false)),
			"upstream_day8_echoed": bool(_relay_flags.get(RELAY_DAY08_FRIDGE_ORIGAMI, false)),
			"upstream_day17_archived": bool(_relay_flags.get(RELAY_DAY17_SHELF_POLAROID, false)),
		}

	if relay_id.is_empty():
		return {"triggered": false, "relay_id": ""}

	var triggered_list: Array = _dup_array(_relay_flags.get("triggered_relays", []))
	if not triggered_list.has(relay_id):
		triggered_list.append(relay_id)
	_relay_flags["triggered_relays"] = triggered_list
	_relay_flags["relay_count"] = triggered_list.size()
	_relay_flags["chain_completed"] = _is_expected_relay_chain_complete()

	relay_payload["chain_completed"] = bool(_relay_flags["chain_completed"])
	relay_payload["relay_count"] = int(_relay_flags["relay_count"])
	relay_triggered.emit(relay_id, relay_payload.duplicate(true))
	return {
		"triggered": true,
		"relay_id": relay_id,
		"payload": relay_payload,
	}


func _is_expected_relay_chain_complete() -> bool:
	var expected_nodes: Array[String] = ["LVL_01", "INT_02", "INT_03", "LVL_18"]
	var checked_any: bool = false
	for rnid: String in expected_nodes:
		if _node_sequence.has(rnid):
			checked_any = true
			if not bool(_relay_flags.get(rnid, false)):
				return false
	if not checked_any:
		return (
			bool(_relay_flags.get(RELAY_DAY01_NOODLE_STROKE, false))
			and bool(_relay_flags.get(RELAY_DAY08_FRIDGE_ORIGAMI, false))
			and bool(_relay_flags.get(RELAY_DAY17_SHELF_POLAROID, false))
			and bool(_relay_flags.get(RELAY_DAY25_WAX_IMPRINT, false))
		)
	return true


func _evaluate_commit_draft(payload: Dictionary, scene_data: Dictionary) -> Dictionary:
	if scene_data.is_empty():
		return {}
	var tokens_var: Variant = payload.get("tokens", scene_data.get("tokens", []))
	var keep_var: Variant = payload.get("keep_indices", null)
	if not (tokens_var is Array) or not (keep_var is Array):
		return {}
	var ins_pos: int = int(payload.get("insert_pos", -1)) if payload.get("insert_pos", null) != null else -1
	var ins_text: String = str(payload.get("insert_text", ""))
	return TokenAlgebra.evaluate_draft(
		_current_node_id,
		tokens_var as Array,
		keep_var as Array,
		ins_pos,
		ins_text,
		scene_data
	)


func _resolve_is_route_keep(payload: Dictionary, draft_eval: Dictionary) -> bool:
	if payload.has("is_route_keep"):
		return bool(payload.get("is_route_keep", false))
	var sol_id: String = str(payload.get("solution_id", draft_eval.get("solution_id", "")))
	var mode_str: String = str(payload.get("state_type", payload.get("mode", draft_eval.get("state_type", ""))))
	if sol_id == "Route_Keep" or mode_str in ["FULL_KEEP", "ROUTE_KEEP"]:
		return true
	return bool(draft_eval.get("is_route_keep", false))


func _resolve_next_sequence_index() -> int:
	if _current_index >= 0:
		return _current_index + 1
	var idx: int = _node_sequence.find(_current_node_id)
	if idx >= 0:
		return idx + 1
	for i: int in range(_node_sequence.size()):
		var candidate_id: String = _node_sequence[i]
		var candidate_day: int = _extract_node_day(candidate_id, _query_level(candidate_id), {})
		if candidate_day >= _current_day and not _completed_nodes.has(candidate_id):
			return i
	return _node_sequence.size()


func _is_at_final_sequence_node() -> bool:
	if _node_sequence.is_empty():
		return false
	if _current_index >= 0:
		return _current_index == _node_sequence.size() - 1
	return _current_node_id == _node_sequence[_node_sequence.size() - 1]


func _build_journey_summary() -> Dictionary:
	var chapters_table: Dictionary = _query_table("chapters")
	var titles_dict: Dictionary = _dup_dict(chapters_table.get("finale_titles", {}))
	var title_key: String = "p0_six" if _slice_name == SLICE_P0_SIX_LEVELS else "v1"
	var finale_title: String = str(titles_dict.get(title_key, "《二十五天，留下来的三样东西》"))
	return {
		"slice_name": _slice_name,
		"total_nodes": _node_sequence.size(),
		"completed_nodes": _completed_nodes.duplicate(),
		"completed_count": _completed_nodes.size(),
		"final_day": _current_day,
		"finale_title": finale_title,
		"pronoun": _pronoun,
		"route_cell": get_route_cell(),
		"relay_flags": get_relay_flags(),
	}


func _emit_journey_completed_once() -> Dictionary:
	var summary: Dictionary = _build_journey_summary()
	if not _journey_completed_emitted:
		_journey_completed_emitted = true
		journey_completed.emit(summary.duplicate(true))
	return summary


func _resolve_p0_note_anchor(raw_pack_or_note: String, raw_arc: String) -> Dictionary:
	var key: String = raw_pack_or_note.strip_edges()
	if key.begins_with("note_"):
		var packs_table: Dictionary = _query_table("life_packs")
		var notes_var: Variant = packs_table.get("p0_unlabeled_notes", [])
		if notes_var is Array:
			for item: Variant in notes_var as Array:
				if item is Dictionary:
					var d: Dictionary = item as Dictionary
					if str(d.get("note_id", "")) == key:
						var mapped_pack: String = str(d.get("mapped_pack_id", "L1"))
						var mapped_arc: String = raw_arc.strip_edges()
						if mapped_arc.is_empty():
							mapped_arc = str(d.get("conflict_arc_hint", "A"))
						return {"life_pack": mapped_pack, "conflict_arc": mapped_arc}
	return {"life_pack": raw_pack_or_note, "conflict_arc": raw_arc}


func _normalize_life_pack(raw_pack: String) -> String:
	var cleaned: String = raw_pack.strip_edges().to_upper()
	if VALID_LIFE_PACKS.has(cleaned):
		return cleaned
	if cleaned.length() >= 2 and cleaned.begins_with("L"):
		var prefix2: String = cleaned.substr(0, 2)
		if VALID_LIFE_PACKS.has(prefix2):
			return prefix2
	return "L1"


func _normalize_conflict_arc(raw_arc: String) -> String:
	var cleaned: String = raw_arc.strip_edges().to_upper()
	if VALID_CONFLICT_ARCS.has(cleaned):
		return cleaned
	if cleaned.begins_with("ARC_") and cleaned.length() >= 5:
		var suffix: String = cleaned.substr(4, 1)
		if VALID_CONFLICT_ARCS.has(suffix):
			return suffix
	return "A"


func _normalize_pronoun(raw_pronoun: String) -> String:
	var cleaned: String = raw_pronoun.strip_edges()
	if cleaned.to_upper() == "TA":
		return "TA"
	if VALID_PRONOUNS.has(cleaned):
		return cleaned
	return "TA"


func _bind_pronoun_text(text: String) -> String:
	if text.is_empty():
		return text
	var out: String = text.replace("{PRONOUN}", _pronoun).replace("{{pronoun}}", _pronoun)
	if _pronoun != "TA":
		out = out.replace("TA", _pronoun)
	return out


func _resolve_arc_node_hook(node_id: String) -> String:
	if node_id.is_empty():
		return ""
	var hooks_var: Variant = _route_cell.get("node_hooks", {})
	if hooks_var is Dictionary:
		var hooks: Dictionary = hooks_var as Dictionary
		if hooks.has(node_id):
			return str(hooks.get(node_id, ""))
	return ""


func _is_canonical_fallback_allowed(node_id: String) -> bool:
	if not CANONICAL_DAYS.has(node_id):
		return false
	return _query_all_levels().is_empty()


func _extract_node_day(node_id: String, level_cfg: Dictionary, phrase_scene: Dictionary) -> int:
	if level_cfg.has("day"):
		return int(level_cfg.get("day", 0))
	if phrase_scene.has("day"):
		return int(phrase_scene.get("day", 0))
	if CANONICAL_DAYS.has(node_id):
		return int(CANONICAL_DAYS.get(node_id, 0))
	return -1


func _extract_node_act(node_id: String, level_cfg: Dictionary, phrase_scene: Dictionary) -> int:
	if level_cfg.has("act"):
		return int(level_cfg.get("act", 0))
	if phrase_scene.has("act"):
		return int(phrase_scene.get("act", 0))
	if CANONICAL_ACTS.has(node_id):
		return int(CANONICAL_ACTS.get(node_id, 0))
	return 0


# ---------------- Safe Registry Queries ----------------

func _query_table(table_name: String) -> Dictionary:
	if _registry != null and _registry.has_method("get_table"):
		var res: Variant = _registry.call("get_table", table_name)
		if res is Dictionary:
			return (res as Dictionary).duplicate(true)
	return {}


func _query_level(node_id: String) -> Dictionary:
	if _registry != null and _registry.has_method("get_level"):
		var res: Variant = _registry.call("get_level", node_id)
		if res is Dictionary:
			return (res as Dictionary).duplicate(true)
	return {}


func _query_all_levels() -> Array:
	if _registry != null and _registry.has_method("get_all_levels"):
		var res: Variant = _registry.call("get_all_levels")
		if res is Array:
			return (res as Array).duplicate(true)
	return []


func _query_chapter(act: int) -> Dictionary:
	if _registry != null and _registry.has_method("get_chapter"):
		var res: Variant = _registry.call("get_chapter", act)
		if res is Dictionary:
			return (res as Dictionary).duplicate(true)
	return {}


func _query_phrase_scene(node_id: String) -> Dictionary:
	if _registry != null and _registry.has_method("get_phrase_scene"):
		var res: Variant = _registry.call("get_phrase_scene", node_id)
		if res is Dictionary:
			return (res as Dictionary).duplicate(true)
	return {}


func _query_life_pack(pack_id: String) -> Dictionary:
	if _registry != null and _registry.has_method("get_life_pack"):
		var res: Variant = _registry.call("get_life_pack", pack_id)
		if res is Dictionary:
			return (res as Dictionary).duplicate(true)
	return {}


func _query_conflict_arc(arc_id: String) -> Dictionary:
	if _registry != null and _registry.has_method("get_conflict_arc"):
		var res: Variant = _registry.call("get_conflict_arc", arc_id)
		if res is Dictionary:
			return (res as Dictionary).duplicate(true)
	return {}


# ---------------- Safe Autoload Access ----------------

func _safe_autoload(autoload_name: String) -> Node:
	var full_path: String = "/root/" + autoload_name
	if is_inside_tree():
		return get_node_or_null(full_path)
	var main_loop: MainLoop = Engine.get_main_loop()
	if main_loop is SceneTree:
		var root_vp: Window = (main_loop as SceneTree).root
		if root_vp != null:
			return root_vp.get_node_or_null(autoload_name)
	return null


func _read_ledger_settings_if_available() -> Dictionary:
	var ledger: Node = _safe_autoload("SoulLedger")
	if ledger != null:
		var settings_obj: Variant = ledger.get("settings")
		if settings_obj is Object and (settings_obj as Object).has_method("get_all"):
			var raw: Variant = (settings_obj as Object).call("get_all")
			if raw is Dictionary:
				return _sanitize_dict(raw as Dictionary)
	return {}


func _publish_node_entered_to_bus(
	node_id: String,
	day: int,
	act: int,
	light_phase: String,
	cursor_stage: int,
	quadrants: Array
) -> void:
	var bus: Node = _safe_autoload("EventBus")
	if bus == null:
		return
	if bus.has_signal("node_loaded"):
		bus.emit_signal("node_loaded", node_id, day)
	if not light_phase.is_empty():
		if bus.has_method("publish_light_phase"):
			bus.call("publish_light_phase", light_phase, 1.2, act)
		elif bus.has_signal("light_phase_changed"):
			bus.emit_signal("light_phase_changed", light_phase, 1.2)
	if cursor_stage > 0 and cursor_stage != _last_cursor_stage:
		if bus.has_method("publish_cursor_stage"):
			bus.call("publish_cursor_stage", cursor_stage)
		elif bus.has_signal("cursor_stage_changed"):
			bus.emit_signal("cursor_stage_changed", cursor_stage)
	if not quadrants.is_empty() and bus.has_signal("quadrant_changed"):
		bus.emit_signal("quadrant_changed", str(quadrants[0]), false)


func _publish_node_committed_to_bus(payload: Dictionary) -> void:
	var bus: Node = _safe_autoload("EventBus")
	if bus != null and bus.has_signal("node_committed"):
		bus.emit_signal("node_committed", payload.duplicate(true))


func _publish_crisis_gate_to_bus(source_node: String) -> void:
	var bus: Node = _safe_autoload("EventBus")
	if bus != null and bus.has_signal("crisis_gate_triggered"):
		bus.emit_signal("crisis_gate_triggered", source_node)


# ---------------- Sanitization & Deep Copy ----------------

func _sanitize_dict(src: Dictionary) -> Dictionary:
	var clean: Dictionary = {}
	for k: Variant in src.keys():
		var ks: String = str(k)
		if FORBIDDEN_SCORING_KEYS.has(ks):
			continue
		var val: Variant = src[k]
		if val is Dictionary:
			clean[k] = _sanitize_dict(val as Dictionary)
		elif val is Array:
			clean[k] = _sanitize_array(val as Array)
		else:
			clean[k] = val
	return clean


func _sanitize_array(src: Array) -> Array:
	var clean: Array = []
	for item: Variant in src:
		if item is Dictionary:
			clean.append(_sanitize_dict(item as Dictionary))
		elif item is Array:
			clean.append(_sanitize_array(item as Array))
		else:
			clean.append(item)
	return clean


func _dup_dict(raw: Variant) -> Dictionary:
	if raw is Dictionary:
		return (raw as Dictionary).duplicate(true)
	return {}


func _dup_array(raw: Variant) -> Array:
	if raw is Array:
		return (raw as Array).duplicate(true)
	return []
