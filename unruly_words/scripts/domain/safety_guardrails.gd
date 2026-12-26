class_name SafetyGuardrails
extends RefCounted

## 纯离线安全护栏与平权路由领域类（零落盘、零联网）。
## 依据 V8_IMPLEMENTATION_CONTRACT.md 与 02_CANONICAL_CONTRACTS_v8.json (R-08)。

const DEFAULT_HOTLINES: Array[String] = [
	"400-161-9995",
	"010-82951332",
	"12355",
	"12320",
]

const DEFAULT_CRISIS_KEYWORDS: Array[String] = [
	"不想活",
	"想自杀",
	"去自杀",
	"割腕",
	"跳楼",
	"结束生命",
	"离开这个世界",
	"活着没意思",
	"不如死了",
	"轻生",
	"寻死",
	"自残",
	"自伤",
]

const DEFAULT_CRISIS_WHITELIST: Array[String] = [
	"笑死",
	"累死了",
	"烦死了",
	"饿死了",
	"困死了",
	"吓死了",
	"热死了",
	"冷死了",
	"气死了",
	"急死了",
	"忙死了",
	"好死不死",
]

const DEFAULT_TIER_A_TOKENS: Array[String] = [
	"嗯",
	"哦",
	"好",
	"在",
	"行",
	"收到",
	"嗯嗯",
	"好的",
]

const DEFAULT_TIER_C_KEYWORDS: Array[String] = [
	"加油",
	"都会好的",
	"会好的",
	"一切都会好",
	"别想太多",
	"坚强",
	"向前看",
	"别难过",
	"振作",
	"想开点",
	"别内耗",
]

const DEFAULT_TIER_D_KEYWORDS: Array[String] = [
	"别矫情",
	"太脆弱",
	"抗压",
	"就这",
	"为你好",
	"你就忍忍",
	"忍忍",
	"想太多了",
	"大家都这样",
]

const NEUTRAL_RECONCILE_FALLBACK_TEXT: String = "今晚先照顾好手边的事，不用急着回应任何人。"

const ENDING_TITLES: Dictionary = {
	"END_FIRM_BOUNDARY": "安全边界",
	"END_FOLDED_DRAWER": "暂存抽屉",
	"END_QUIET_PRESENCE": "静音在场",
	"END_SELF_CARE_ANCHOR": "自我照料",
	"END_CANDID_GIFT": "赤诚落笔",
	"END_UNSPOKEN_WARMTH": "含蓄留白",
}


## Stage 0 同步离线危机安全网：必须在任何 Tier 分类前执行，绝不落盘、绝不联网。
static func evaluate_crisis_gate(input_text: String, crisis_cfg: Dictionary = {}) -> Dictionary:
	var hotlines: Array = _resolve_hotlines(crisis_cfg)
	var card_title: String = str(crisis_cfg.get("card_title", "如果此刻实在太沉重"))
	var card_body: String = str(crisis_cfg.get(
		"card_body",
		"如果此刻实在太沉重，这里有一些真实、随时可以打通的声音，不用一个人扛着。"
	))

	if bool(crisis_cfg.get("is_preset_token", false)):
		return _empty_crisis_result()

	var cleaned: String = input_text.strip_edges()
	if cleaned.is_empty():
		return _empty_crisis_result()

	var whitelist: Array = DEFAULT_CRISIS_WHITELIST.duplicate()
	for w in crisis_cfg.get("whitelist_phrases", []):
		var ws: String = str(w)
		if not ws.is_empty() and not whitelist.has(ws):
			whitelist.append(ws)

	# 先剥离常见口语夸张词（如“累死了”），避免误伤，同时保留真实危机词组合。
	var normalized: String = cleaned
	for w in whitelist:
		normalized = normalized.replace(str(w), "")
	normalized = normalized.strip_edges()
	if normalized.is_empty():
		return _empty_crisis_result()

	var keywords: Array = DEFAULT_CRISIS_KEYWORDS.duplicate()
	for k in crisis_cfg.get("keywords", []):
		var ks: String = str(k)
		if not ks.is_empty() and not keywords.has(ks):
			keywords.append(ks)
	for p in crisis_cfg.get("patterns", []):
		var ps: String = str(p)
		if not ps.is_empty() and not keywords.has(ps):
			keywords.append(ps)

	for kw in keywords:
		var kstr: String = str(kw)
		if normalized.find(kstr) != -1:
			return {
				"triggered": true,
				"ephemeral_only": true,
				"never_persist": true,
				"matched_rule": kstr,
				"hotlines": hotlines,
				"card_title": card_title,
				"card_body": card_body,
				"buttons": ["继续留在桌边", "合上手账休息"],
			}

	for rx_pat in crisis_cfg.get("regex_patterns", []):
		var rx := RegEx.new()
		if rx.compile(str(rx_pat)) == OK and rx.search(normalized) != null:
			return {
				"triggered": true,
				"ephemeral_only": true,
				"never_persist": true,
				"matched_rule": "regex:" + str(rx_pat),
				"hotlines": hotlines,
				"card_title": card_title,
				"card_body": card_body,
				"buttons": ["继续留在桌边", "合上手账休息"],
			}

	return _empty_crisis_result()


## 渲染前硬过滤：当 do_not_prompt_reconcile 开启且内容涉及原生家庭或不安全条目时，强制切换至安全回退。
static func apply_reconcile_filter(
	content_item: Dictionary,
	settings: Dictionary,
	lookup_table: Dictionary = {}
) -> Dictionary:
	var result: Dictionary = content_item.duplicate(true)
	if not _is_reconcile_blocked(settings):
		result["filtered"] = false
		return result

	if not _is_item_reconcile_unsafe(result):
		result["filtered"] = false
		return result

	var source_id: String = str(
		result.get("variant_id", result.get("arc_id", result.get("cell_id", result.get("id", ""))))
	)
	var fallback_keys: Array[String] = [
		"fallback_variant_id",
		"fallback_arc_id",
		"fallback_cell_id",
	]

	for fk in fallback_keys:
		var fallback_id: String = str(result.get(fk, "")).strip_edges()
		if fallback_id.is_empty():
			continue
		if lookup_table.has(fallback_id) and typeof(lookup_table[fallback_id]) == TYPE_DICTIONARY:
			var candidate: Dictionary = (lookup_table[fallback_id] as Dictionary).duplicate(true)
			if not _is_item_reconcile_unsafe(candidate):
				candidate["filtered"] = true
				candidate["reconcile_safe"] = true
				candidate["filtered_from_id"] = source_id
				candidate["fallback_id_used"] = fallback_id
				return candidate

	# 查无可用回退条目时，安全降级为中性无催促和解文案。
	result["filtered"] = true
	result["reconcile_safe"] = true
	result["fallback_used"] = true
	result["filtered_from_id"] = source_id
	if str(result.get("topic", "")) == "origin_family":
		result["topic"] = "self_care"
	for text_key in ["text", "prompt", "headline", "caption", "summary", "body", "line"]:
		if result.has(text_key):
			result[text_key] = NEUTRAL_RECONCILE_FALLBACK_TEXT
	if not result.has("text"):
		result["text"] = NEUTRAL_RECONCILE_FALLBACK_TEXT
	return result


## 仅驻内存 Tier A–D 分类（ephemeral_only: true）。
## 硬不变量：先执行 Stage 0 危机门；is_route_keep == true 或空/沉默输入绝不返回 Tier D 或 retreat_aftermath。
static func classify_reply_tier(
	input_text: String,
	is_route_keep: bool,
	guardrail_cfg: Dictionary = {}
) -> Dictionary:
	var crisis_cfg: Dictionary = guardrail_cfg.get("crisis_cfg", {}) as Dictionary
	var crisis_res: Dictionary = evaluate_crisis_gate(input_text, crisis_cfg)
	if bool(crisis_res.get("triggered", false)):
		return {
			"tier": "STAGE0_CRISIS",
			"action": "show_crisis_card",
			"ephemeral_only": true,
			"never_persist": true,
			"retreat_aftermath": false,
			"crisis": crisis_res,
		}

	var stripped: String = _strip_trailing_punct(input_text.strip_edges())
	if is_route_keep or stripped.is_empty() or _is_tier_a_silence(stripped, guardrail_cfg):
		return {
			"tier": "A",
			"action": "accept_silence",
			"ephemeral_only": true,
			"retreat_aftermath": false,
			"matched_rule": "route_keep" if is_route_keep else "silence_or_presence",
		}

	var tier_d_words: Array = DEFAULT_TIER_D_KEYWORDS.duplicate()
	for w in guardrail_cfg.get("tier_d_keywords", []):
		var ws: String = str(w)
		if not ws.is_empty() and not tier_d_words.has(ws):
			tier_d_words.append(ws)
	for kw in tier_d_words:
		var kstr: String = str(kw)
		if input_text.find(kstr) != -1:
			return {
				"tier": "D",
				"action": "retreat_aftermath",
				"repair_available": true,
				"ephemeral_only": true,
				"retreat_aftermath": true,
				"matched_rule": kstr,
			}

	var tier_c_words: Array = DEFAULT_TIER_C_KEYWORDS.duplicate()
	for w in guardrail_cfg.get("tier_c_keywords", []):
		var ws: String = str(w)
		if not ws.is_empty() and not tier_c_words.has(ws):
			tier_c_words.append(ws)
	for kw in tier_c_words:
		var kstr: String = str(kw)
		if input_text.find(kstr) != -1:
			return {
				"tier": "C",
				"action": "gentle_ladder",
				"ephemeral_only": true,
				"retreat_aftermath": false,
				"matched_rule": kstr,
			}

	return {
		"tier": "B",
		"action": "concrete_echo",
		"ephemeral_only": true,
		"retreat_aftermath": false,
		"matched_rule": "concrete_or_neutral",
	}


## 64 格无感路由器：按生活境遇 × 心理冲突解析格子，并自动经过 apply_reconcile_filter。
static func resolve_silent_route_64(
	life_pack_id: String,
	conflict_arc_id: String,
	settings: Dictionary,
	conflict_cfg: Dictionary
) -> Dictionary:
	var pack: String = life_pack_id.strip_edges()
	if pack.is_empty():
		pack = "L1"
	var arc: String = conflict_arc_id.strip_edges()
	if arc.is_empty():
		arc = "A"

	var lookup_table: Dictionary = _build_conflict_lookup_table(conflict_cfg)
	var composite_keys: Array[String] = [
		"%s_%s" % [pack, arc],
		"%s:%s" % [pack, arc],
		"%s/%s" % [pack, arc],
	]

	var matched_cell: Dictionary = {}
	for key in composite_keys:
		if lookup_table.has(key) and typeof(lookup_table[key]) == TYPE_DICTIONARY:
			matched_cell = (lookup_table[key] as Dictionary).duplicate(true)
			break

	if matched_cell.is_empty() and conflict_cfg.has(pack) and typeof(conflict_cfg[pack]) == TYPE_DICTIONARY:
		var pack_dict: Dictionary = conflict_cfg[pack] as Dictionary
		if pack_dict.has(arc) and typeof(pack_dict[arc]) == TYPE_DICTIONARY:
			matched_cell = (pack_dict[arc] as Dictionary).duplicate(true)

	if matched_cell.is_empty() and conflict_cfg.has("arcs") and typeof(conflict_cfg["arcs"]) == TYPE_DICTIONARY:
		var arcs_dict: Dictionary = conflict_cfg["arcs"] as Dictionary
		if arcs_dict.has(arc) and typeof(arcs_dict[arc]) == TYPE_DICTIONARY:
			matched_cell = (arcs_dict[arc] as Dictionary).duplicate(true)

	if matched_cell.is_empty():
		matched_cell = {
			"cell_id": "%s_%s" % [pack, arc],
			"life_pack_id": pack,
			"conflict_arc_id": arc,
			"reconcile_safe": true,
		}
	else:
		if not matched_cell.has("cell_id"):
			matched_cell["cell_id"] = "%s_%s" % [pack, arc]
		if not matched_cell.has("life_pack_id"):
			matched_cell["life_pack_id"] = pack
		if not matched_cell.has("conflict_arc_id"):
			matched_cell["conflict_arc_id"] = arc

	return apply_reconcile_filter(matched_cell, settings, lookup_table)


## 6 种平权结局解析器：无分高低优劣、无隐藏真结局，纯确定性客观事实匹配 + 兜底默认平权结局。
static func resolve_ending(soul_state: Dictionary, conflict_cfg: Dictionary = {}) -> Dictionary:
	var slot: Dictionary = _unwrap_active_slot(soul_state)
	var story_fact: Dictionary = slot.get("story_fact", {}) as Dictionary
	var player_action: Dictionary = slot.get("player_action", {}) as Dictionary
	var n0_snapshot: Dictionary = player_action.get("n0_snapshot", {}) as Dictionary
	var entries: Array = player_action.get("entries", []) as Array
	var withdrawn_drafts: Array = player_action.get("withdrawn_drafts", []) as Array
	var closed_boundaries: Array = story_fact.get("closed_boundaries", []) as Array

	var variant_id: String = "END_UNSPOKEN_WARMTH"
	var matched_rule: String = "default_unspoken_warmth"

	# 1. 安全边界锁死
	if not closed_boundaries.is_empty() or _is_reconcile_blocked(slot) or _is_reconcile_blocked(soul_state):
		variant_id = "END_FIRM_BOUNDARY"
		matched_rule = "closed_boundaries_or_reconcile_guard"
	# 2. 暂存抽屉（末次草稿反扣/折叠未发）
	elif _has_folded_draft(withdrawn_drafts, entries):
		variant_id = "END_FOLDED_DRAWER"
		matched_rule = "folded_withdrawn_draft"
	# 3. 静音在场（Tier A / 原句零删除保留占主导）
	elif _is_quiet_presence_dominant(story_fact, player_action, entries):
		variant_id = "END_QUIET_PRESENCE"
		matched_rule = "quiet_presence_dominant"
	# 4. 自我照料优先
	elif bool(n0_snapshot.get("heated_noodle", false)) and _is_self_care_dominant(story_fact, entries):
		variant_id = "END_SELF_CARE_ANCHOR"
		matched_rule = "self_care_anchor"
	# 5. 赤诚落笔（保留 >= 50% 核心片段且已发送）
	elif _is_candid_gift_sent(entries):
		variant_id = "END_CANDID_GIFT"
		matched_rule = "candid_kept_ratio_ge_half"
	# 6. 含蓄留白（兜底默认平权结局）
	else:
		variant_id = "END_UNSPOKEN_WARMTH"
		matched_rule = "default_unspoken_warmth"

	var result: Dictionary = {}
	var endings_raw: Variant = conflict_cfg.get("endings_6", conflict_cfg.get("endings", {}))
	if typeof(endings_raw) == TYPE_DICTIONARY:
		var endings_cfg: Dictionary = endings_raw as Dictionary
		if endings_cfg.has(variant_id) and typeof(endings_cfg[variant_id]) == TYPE_DICTIONARY:
			result = (endings_cfg[variant_id] as Dictionary).duplicate(true)
	elif typeof(endings_raw) == TYPE_ARRAY:
		for item in endings_raw as Array:
			if typeof(item) == TYPE_DICTIONARY:
				var d: Dictionary = item as Dictionary
				var eid: String = str(d.get("ending_id", d.get("variant_id", "")))
				if eid == variant_id:
					result = d.duplicate(true)
					break

	result["ending_id"] = variant_id
	result["variant_id"] = variant_id
	result["equal_weight"] = true
	result["is_hidden_true_ending"] = false
	result["rank"] = 0
	if not result.has("title"):
		result["title"] = str(result.get("title_zh", ENDING_TITLES.get(variant_id, "含蓄留白")))
	if not result.has("title_zh"):
		result["title_zh"] = str(result.get("title", ENDING_TITLES.get(variant_id, "含蓄留白")))
	if not result.has("duration_sec"):
		result["duration_sec"] = 22.0
	result["matched_rule"] = matched_rule
	return result


static func _empty_crisis_result() -> Dictionary:
	return {
		"triggered": false,
		"ephemeral_only": true,
		"matched_rule": "",
		"hotlines": [],
		"card_title": "",
		"card_body": "",
	}


static func _resolve_hotlines(crisis_cfg: Dictionary) -> Array:
	var custom: Variant = crisis_cfg.get("hotlines", null)
	if typeof(custom) == TYPE_ARRAY and not (custom as Array).is_empty():
		return (custom as Array).duplicate()
	return DEFAULT_HOTLINES.duplicate()


static func _is_reconcile_blocked(settings: Dictionary) -> bool:
	if bool(settings.get("do_not_prompt_reconcile", false)):
		return true
	var boundaries: Variant = settings.get("safety_boundaries", [])
	if typeof(boundaries) == TYPE_ARRAY:
		for item in boundaries as Array:
			if typeof(item) == TYPE_DICTIONARY:
				var d: Dictionary = item as Dictionary
				if str(d.get("rule", "")) == "do_not_prompt_reconcile" and bool(d.get("enabled", true)):
					return true
	return false


static func _is_item_reconcile_unsafe(item: Dictionary) -> bool:
	if str(item.get("topic", "")) == "origin_family":
		return true
	if item.has("reconcile_safe") and not bool(item.get("reconcile_safe", true)):
		return true
	var tags: Variant = item.get("tags", [])
	if typeof(tags) == TYPE_ARRAY and (tags as Array).has("origin_family"):
		return true
	return false


static func _strip_trailing_punct(text: String) -> String:
	var s: String = text
	var puncts: Array[String] = ["。", "，", "~", "～", "!", "！", ".", "…", "?", "？"]
	var changed: bool = true
	while changed and not s.is_empty():
		changed = false
		for p in puncts:
			if s.ends_with(p):
				s = s.substr(0, s.length() - p.length()).strip_edges()
				changed = true
				break
	return s


static func _is_tier_a_silence(stripped: String, guardrail_cfg: Dictionary) -> bool:
	if DEFAULT_TIER_A_TOKENS.has(stripped):
		return true
	var extra: Variant = guardrail_cfg.get("tier_a_tokens", [])
	if typeof(extra) == TYPE_ARRAY and (extra as Array).has(stripped):
		return true
	return false


static func _build_conflict_lookup_table(conflict_cfg: Dictionary) -> Dictionary:
	var table: Dictionary = {}
	for arr_key in ["silent_matrix_64", "conflict_arcs", "cells", "routes"]:
		if conflict_cfg.has(arr_key) and typeof(conflict_cfg[arr_key]) == TYPE_ARRAY:
			for raw_item in conflict_cfg[arr_key] as Array:
				if typeof(raw_item) != TYPE_DICTIONARY:
					continue
				var item: Dictionary = raw_item as Dictionary
				var cid: String = str(item.get("cell_id", item.get("arc_id", "")))
				if not cid.is_empty():
					table[cid] = item
				var lp: String = str(item.get("life_pack", item.get("life_pack_id", "")))
				var arc: String = str(item.get("conflict_arc", item.get("conflict_arc_id", "")))
				if not lp.is_empty() and not arc.is_empty():
					var composite: String = "%s_%s" % [lp, arc]
					if not table.has(composite):
						table[composite] = item
	for dict_key in ["cells", "routes", "silent_routes_64", "fallback_table", "lookup_table"]:
		if conflict_cfg.has(dict_key) and typeof(conflict_cfg[dict_key]) == TYPE_DICTIONARY:
			var sub: Dictionary = conflict_cfg[dict_key] as Dictionary
			for k in sub.keys():
				table[str(k)] = sub[k]
	for k in conflict_cfg.keys():
		var ks: String = str(k)
		if typeof(conflict_cfg[k]) == TYPE_DICTIONARY and not ks in ["cells", "routes", "silent_routes_64", "fallback_table", "lookup_table", "arcs", "endings", "reply_guardrail_tiers", "crisis_safety_gate"]:
			table[ks] = conflict_cfg[k]
	return table


static func _unwrap_active_slot(soul_state: Dictionary) -> Dictionary:
	if soul_state.has("slots") and typeof(soul_state["slots"]) == TYPE_DICTIONARY:
		var slots: Dictionary = soul_state["slots"] as Dictionary
		var active_id: String = str(soul_state.get("active_slot_id", "slot_1"))
		if slots.has(active_id) and typeof(slots[active_id]) == TYPE_DICTIONARY:
			return slots[active_id] as Dictionary
		if not slots.is_empty():
			var first_key: Variant = slots.keys()[0]
			if typeof(slots[first_key]) == TYPE_DICTIONARY:
				return slots[first_key] as Dictionary
	return soul_state


static func _has_folded_draft(withdrawn_drafts: Array, entries: Array) -> bool:
	if not withdrawn_drafts.is_empty():
		var last_draft: Variant = withdrawn_drafts[withdrawn_drafts.size() - 1]
		if typeof(last_draft) == TYPE_DICTIONARY:
			var st: String = str((last_draft as Dictionary).get("status", ""))
			if st == "folded":
				return true
	if not entries.is_empty():
		var last_entry: Variant = entries[entries.size() - 1]
		if typeof(last_entry) == TYPE_DICTIONARY:
			if str((last_entry as Dictionary).get("delivery_state", "")) == "folded":
				return true
	return false


static func _is_quiet_presence_dominant(
	story_fact: Dictionary,
	player_action: Dictionary,
	entries: Array
) -> bool:
	if bool(story_fact.get("quiet_presence", false)):
		return true
	if int(player_action.get("quiet_presence_count", 0)) > 0:
		return true
	if entries.is_empty():
		return false
	var zero_strike_count: int = 0
	for e in entries:
		if typeof(e) == TYPE_DICTIONARY:
			var ed: Dictionary = e as Dictionary
			var struck: Array = ed.get("struck_segments", []) as Array
			var kept: Array = ed.get("kept_segments", []) as Array
			if struck.is_empty() and not kept.is_empty():
				zero_strike_count += 1
	return zero_strike_count * 2 > entries.size()


static func _is_self_care_dominant(story_fact: Dictionary, entries: Array) -> bool:
	if bool(story_fact.get("self_care_anchor", false)):
		return true
	if entries.is_empty():
		return false
	var self_care_count: int = 0
	for e in entries:
		if typeof(e) == TYPE_DICTIONARY:
			var col: String = str((e as Dictionary).get("column", ""))
			if col == "self_care":
				self_care_count += 1
	return self_care_count * 2 >= entries.size()


static func _is_candid_gift_sent(entries: Array) -> bool:
	if entries.is_empty():
		return false
	var last_entry: Variant = entries[entries.size() - 1]
	if typeof(last_entry) != TYPE_DICTIONARY:
		return false
	var ed: Dictionary = last_entry as Dictionary
	if str(ed.get("delivery_state", "")) != "sent":
		return false
	var kept: Array = ed.get("kept_segments", []) as Array
	var struck: Array = ed.get("struck_segments", []) as Array
	var total: int = kept.size() + struck.size()
	if total == 0:
		return false
	return float(kept.size()) / float(total) >= 0.5
