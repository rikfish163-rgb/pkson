class_name TokenAlgebra
extends RefCounted
## 纯函数式词块代数引擎：确定性拼接、文本归一化、多解/保留原句判定与黑名单校验。


static func build(tokens: Array, keep_indices: Array, ins_pos: int, ins_text: String) -> String:
	## 根据保留词块索引有序列表与插入位置/文本，确定性构造输出句。
	var kept: PackedStringArray = PackedStringArray()
	var token_count: int = tokens.size()
	for raw_idx in keep_indices:
		var idx: int = int(raw_idx)
		if idx >= 0 and idx < token_count:
			kept.append(str(tokens[idx]))

	if ins_pos < 0 or ins_text == "":
		return "".join(kept)

	var clamped_pos: int = clampi(ins_pos, 0, kept.size())
	var parts: PackedStringArray = PackedStringArray()
	for i in range(clamped_pos):
		parts.append(kept[i])
	parts.append(ins_text)
	for i in range(clamped_pos, kept.size()):
		parts.append(kept[i])
	return "".join(parts)


static func normalize_text(text: String) -> String:
	## 规范化文本：去除首尾空白、统一换行并清理零宽字符，保留中文标点。
	var out: String = text.replace("\r\n", "\n").replace("\r", "\n")
	out = out.replace("\u200b", "").replace("\ufeff", "")
	return out.strip_edges()


static func evaluate_draft(
	node_id: String,
	tokens: Array,
	keep_indices: Array,
	ins_pos: int,
	ins_text: String,
	scene_data: Dictionary
) -> Dictionary:
	## 判定当前草稿是否命中多解或保留原句（Route_Keep），返回结构化判定结果。
	var built_text: String = build(tokens, keep_indices, ins_pos, ins_text)
	var norm_built: String = normalize_text(built_text)

	var all_indices: Array = []
	for i in range(tokens.size()):
		all_indices.append(i)
	var full_original: String = normalize_text(build(tokens, all_indices, -1, ""))
	var is_untouched_keep: bool = (
		full_original != ""
		and norm_built == full_original
		and ins_text == ""
		and keep_indices.size() == tokens.size()
	)

	var outcomes: Variant = scene_data.get("solutions", scene_data.get("valid_outcomes", scene_data.get("cases", [])))
	if outcomes is Array:
		for raw_outcome in outcomes:
			if not (raw_outcome is Dictionary):
				continue
			var outcome: Dictionary = raw_outcome
			var expected_raw: String = str(outcome.get("expected_text", outcome.get("expected", "")))
			var norm_expected: String = normalize_text(expected_raw)
			if norm_built == norm_expected:
				var solution_id: String = str(
					outcome.get("outcome_id", outcome.get("solution_id", outcome.get("name", outcome.get("mode", ""))))
				)
				var state_type: String = str(outcome.get("state_type", outcome.get("mode", "")))
				var is_route_keep: bool = (
					is_untouched_keep
					or state_type == "FULL_KEEP"
					or solution_id == "Route_Keep"
				)
				var echo_text: String = str(outcome.get("echo_text", outcome.get("echo", built_text)))
				return {
					"matched": true,
					"solution_id": solution_id,
					"is_route_keep": is_route_keep,
					"built_text": built_text,
					"echo_text": echo_text,
					"node_id": node_id,
					"state_type": state_type,
					"tag": str(outcome.get("tag", "")),
					"delivery": str(outcome.get("delivery", "sent")),
				}

	if is_untouched_keep:
		var keep_echo: String = str(scene_data.get("route_keep_echo", built_text))
		return {
			"matched": true,
			"solution_id": "Route_Keep",
			"is_route_keep": true,
			"built_text": built_text,
			"echo_text": keep_echo,
			"node_id": node_id,
			"state_type": "FULL_KEEP",
			"tag": "KEEP",
			"delivery": "sent",
		}

	return {
		"matched": false,
		"solution_id": "",
		"is_route_keep": false,
		"built_text": built_text,
		"echo_text": built_text,
		"node_id": node_id,
	}


static func check_blacklist(text: String, blacklist: Array) -> Array:
	## 检查文本中是否命中黑名单词条，返回命中的所有词条数组。
	var hits: Array = []
	var norm_text: String = normalize_text(text)
	if norm_text == "" and text == "":
		return hits

	for raw_term in blacklist:
		var term: String = str(raw_term)
		if term == "":
			continue
		if text.find(term) != -1 or norm_text.find(term) != -1:
			if not hits.has(term):
				hits.append(term)
	return hits
