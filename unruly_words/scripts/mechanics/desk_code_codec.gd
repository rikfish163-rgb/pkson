class_name DeskCodeCodec
extends RefCounted

## 零服务器 20-bit Crockford Base32 + CRC-8 书桌口令（DESK-XXXX）编解码器
## 与双人同机递手机横划拆蜡封防窥状态机（纯离线、零落盘、零联网）。

const CODE_PREFIX: String = "DESK"
const CODE_BODY_LEN: int = 4
const CROCKFORD_ALPHABET: String = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const CRC8_POLY: int = 0x07

const STATE_IDLE: String = "IDLE"
const STATE_LOCKED_FOR_HANDOFF: String = "LOCKED_FOR_HANDOFF"
const STATE_SWIPING: String = "SWIPING"
const STATE_UNSEALED: String = "UNSEALED"
const UNSEAL_THRESHOLD: float = 0.99999

const ENDING_IDS: Array[String] = _Core._ENDINGS
const ENDING_TITLES_ZH: Array[String] = _Core._TITLES
const LIFE_PACK_IDS: Array[String] = _Core._PACKS
const ARC_IDS: Array[String] = _Core._ARCS
const LIGHT_PHASE_IDS: Array[String] = _Core._PHASES


class _Core extends RefCounted:
	const _PREFIX: String = "DESK"
	const _BODY_LEN: int = 4
	const _ALPHABET: String = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
	const _POLY: int = 0x07
	const _ENDINGS: Array[String] = [
		"END_FIRM_BOUNDARY", "END_FOLDED_DRAWER", "END_QUIET_PRESENCE", "END_SELF_CARE_ANCHOR",
		"END_CANDID_GIFT", "END_UNSPOKEN_WARMTH", "END_QUIET_DESK_6", "END_QUIET_DESK_7",
	]
	const _TITLES: Array[String] = [
		"安全边界", "暂存抽屉", "静音在场", "自我照料", "赤诚落笔", "含蓄留白", "留白书桌", "静夜余温",
	]
	const _PACKS: Array[String] = ["L1", "L2", "L3", "L4", "L5", "L6", "L7", "L8"]
	const _ARCS: Array[String] = ["A", "B", "C", "D", "E", "F", "G", "M"]
	const _PHASES: Array[String] = [
		"night", "lamp", "overcast", "dusk", "morning", "night", "lamp", "morning",
	]

	static func compute_crc8(data: PackedByteArray) -> int:
		var crc: int = 0
		for b in data:
			crc ^= (int(b) & 0xFF)
			for _bit in range(8):
				if (crc & 0x80) != 0:
					crc = ((crc << 1) ^ _POLY) & 0xFF
				else:
					crc = (crc << 1) & 0xFF
		return crc & 0xFF

	static func normalize_crockford(raw: String) -> String:
		if raw.is_empty():
			return ""
		var upper: String = raw.to_upper()
		var out: String = ""
		for i in range(upper.length()):
			var ch: String = upper.substr(i, 1)
			if ch == " " or ch == "\t" or ch == "\n" or ch == "\r" or ch == "\u3000":
				continue
			if ch == "-" or ch == "\u2013" or ch == "\u2014":
				continue
			if ch == "O":
				out += "0"
			elif ch == "I" or ch == "L":
				out += "1"
			else:
				out += ch
		return out

	static func extract_3bit(
		src: Dictionary, idx_key: String, str_keys: Array[String], id_table: Array[String]
	) -> int:
		if src.has(idx_key):
			var raw: Variant = src.get(idx_key, 0)
			if typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT:
				return clampi(int(raw), 0, 7)
			var parsed: String = str(raw).strip_edges()
			if parsed.is_valid_int():
				return clampi(parsed.to_int(), 0, 7)
		for sk in str_keys:
			if src.has(sk):
				var found: int = id_table.find(str(src.get(sk, "")).strip_edges())
				if found >= 0:
					return clampi(found, 0, 7)
		return 0

	static func encode(payload: Dictionary) -> String:
		var src: Dictionary = payload
		if not src.has("ending_idx") and src.has("payload") and src["payload"] is Dictionary:
			src = src["payload"] as Dictionary
		var ending_idx: int = extract_3bit(src, "ending_idx", ["ending_id", "ending"], _ENDINGS)
		var life_pack_idx: int = extract_3bit(src, "life_pack_idx", ["life_pack_id", "life_pack"], _PACKS)
		var arc_idx: int = extract_3bit(src, "arc_idx", ["arc_id", "conflict_arc_id", "conflict_arc"], _ARCS)
		var light_phase_idx: int = extract_3bit(src, "light_phase_idx", ["light_phase", "phase"], _PHASES)

		var payload_12: int = ((ending_idx & 0x07) << 9) | ((life_pack_idx & 0x07) << 6) \
			| ((arc_idx & 0x07) << 3) | (light_phase_idx & 0x07)
		var crc_bytes := PackedByteArray()
		crc_bytes.resize(2)
		crc_bytes[0] = (payload_12 >> 8) & 0x0F
		crc_bytes[1] = payload_12 & 0xFF
		var crc8: int = compute_crc8(crc_bytes)
		var codeword_20: int = ((payload_12 & 0xFFF) << 8) | (crc8 & 0xFF)
		var body: String = ""
		for shift in [15, 10, 5, 0]:
			body += _ALPHABET.substr((codeword_20 >> shift) & 0x1F, 1)
		return "%s-%s" % [_PREFIX, body]

	static func decode(code: String) -> Dictionary:
		var trimmed_upper: String = code.strip_edges().to_upper()
		if trimmed_upper.is_empty():
			return {"ok": false, "error": "invalid_format"}
		var first_hyph: int = trimmed_upper.find("-")
		if first_hyph != -1 and normalize_crockford(trimmed_upper.substr(0, first_hyph)) != _PREFIX:
			return {"ok": false, "error": "invalid_format"}

		var norm: String = normalize_crockford(code)
		if norm.length() != _PREFIX.length() + _BODY_LEN or not norm.begins_with(_PREFIX):
			return {"ok": false, "error": "invalid_format"}

		var body: String = norm.substr(_PREFIX.length(), _BODY_LEN)
		var codeword_20: int = 0
		for i in range(_BODY_LEN):
			var val: int = _ALPHABET.find(body.substr(i, 1))
			if val < 0:
				return {"ok": false, "error": "invalid_format"}
			codeword_20 = (codeword_20 << 5) | val

		var payload_12: int = (codeword_20 >> 8) & 0xFFF
		var actual_crc: int = codeword_20 & 0xFF
		var crc_bytes := PackedByteArray()
		crc_bytes.resize(2)
		crc_bytes[0] = (payload_12 >> 8) & 0x0F
		crc_bytes[1] = payload_12 & 0xFF
		if actual_crc != compute_crc8(crc_bytes):
			return {"ok": false, "error": "crc_mismatch"}

		var ending_idx: int = (payload_12 >> 9) & 0x07
		var life_pack_idx: int = (payload_12 >> 6) & 0x07
		var arc_idx: int = (payload_12 >> 3) & 0x07
		var light_phase_idx: int = payload_12 & 0x07
		var payload_dict: Dictionary = {
			"ending_idx": ending_idx,
			"life_pack_idx": life_pack_idx,
			"arc_idx": arc_idx,
			"light_phase_idx": light_phase_idx,
		}
		return {
			"ok": true,
			"error": "",
			"code": "%s-%s" % [_PREFIX, body],
			"ending_idx": ending_idx,
			"life_pack_idx": life_pack_idx,
			"arc_idx": arc_idx,
			"light_phase_idx": light_phase_idx,
			"payload": payload_dict,
			"crc8": actual_crc,
			"ending_id": _ENDINGS[ending_idx],
			"ending_title_zh": _TITLES[ending_idx],
			"life_pack_id": _PACKS[life_pack_idx],
			"arc_id": _ARCS[arc_idx],
			"light_phase": _PHASES[light_phase_idx],
		}

	static func build_postcard(decoded: Dictionary) -> Dictionary:
		var e: int = clampi(int(decoded.get("ending_idx", 0)), 0, 7)
		var lp: int = clampi(int(decoded.get("life_pack_idx", 0)), 0, 7)
		var a: int = clampi(int(decoded.get("arc_idx", 0)), 0, 7)
		var ph: int = clampi(int(decoded.get("light_phase_idx", 0)), 0, 7)
		return {
			"code": str(decoded.get("code", "")),
			"ending_idx": e,
			"life_pack_idx": lp,
			"arc_idx": a,
			"light_phase_idx": ph,
			"ending_id": _ENDINGS[e],
			"ending_title_zh": _TITLES[e],
			"life_pack_id": _PACKS[lp],
			"arc_id": _ARCS[a],
			"light_phase": _PHASES[ph],
		}


class PassPhoneSealFSM extends RefCounted:
	const STATE_IDLE: String = "IDLE"
	const STATE_LOCKED_FOR_HANDOFF: String = "LOCKED_FOR_HANDOFF"
	const STATE_SWIPING: String = "SWIPING"
	const STATE_UNSEALED: String = "UNSEALED"
	const _UNSEAL_EPS: float = 0.99999

	var _state: String = STATE_IDLE
	var _journal_locked: bool = false
	var _swipe_progress: float = 0.0
	var _active_code: String = ""
	var _decoded_payload: Dictionary = {}
	var _postcard: Dictionary = {}

	func begin_handoff(desk_code: String) -> Dictionary:
		var decoded: Dictionary = _Core.decode(desk_code)
		if not bool(decoded.get("ok", false)):
			return {
				"ok": false,
				"error": str(decoded.get("error", "invalid_format")),
				"state": _state,
				"journal_locked": _journal_locked,
				"progress": _swipe_progress,
				"swipe_progress": _swipe_progress,
				"unsealed": _state == STATE_UNSEALED,
			}
		_state = STATE_LOCKED_FOR_HANDOFF
		_journal_locked = true
		_swipe_progress = 0.0
		_active_code = str(decoded.get("code", ""))
		var p_var: Variant = decoded.get("payload", {})
		_decoded_payload = (p_var as Dictionary).duplicate(true) if p_var is Dictionary else {}
		_postcard = _Core.build_postcard(decoded)
		return {
			"ok": true,
			"error": "",
			"state": _state,
			"journal_locked": _journal_locked,
			"progress": 0.0,
			"swipe_progress": 0.0,
			"unsealed": false,
			"code": _active_code,
			"payload": _decoded_payload.duplicate(true),
		}

	func update_horizontal_swipe(dx_ratio: float) -> Dictionary:
		if _state == STATE_IDLE:
			return {
				"ok": false,
				"error": "not_in_handoff",
				"state": _state,
				"journal_locked": _journal_locked,
				"progress": 0.0,
				"swipe_progress": 0.0,
				"unsealed": false,
			}
		if _state == STATE_UNSEALED:
			return {
				"ok": true,
				"error": "",
				"state": _state,
				"journal_locked": _journal_locked,
				"progress": 1.0,
				"swipe_progress": 1.0,
				"unsealed": true,
				"code": _active_code,
				"payload": _decoded_payload.duplicate(true),
				"postcard": _postcard.duplicate(true),
			}

		var clean_dx: float = 0.0 if (is_nan(dx_ratio) or is_inf(dx_ratio)) else dx_ratio
		_swipe_progress = clampf(_swipe_progress + clean_dx, 0.0, 1.0)
		if _swipe_progress >= _UNSEAL_EPS:
			_swipe_progress = 1.0
			_state = STATE_UNSEALED
		elif _swipe_progress > 0.0 or _state == STATE_SWIPING:
			_state = STATE_SWIPING

		var is_unsealed: bool = (_state == STATE_UNSEALED)
		var res: Dictionary = {
			"ok": true,
			"error": "",
			"state": _state,
			"journal_locked": _journal_locked,
			"progress": _swipe_progress,
			"swipe_progress": _swipe_progress,
			"unsealed": is_unsealed,
			"code": _active_code,
		}
		if is_unsealed:
			res["payload"] = _decoded_payload.duplicate(true)
			res["postcard"] = _postcard.duplicate(true)
		return res

	func is_journal_locked() -> bool:
		return _journal_locked

	func get_handoff_state() -> String:
		return _state

	func get_swipe_progress() -> float:
		return _swipe_progress

	func get_postcard() -> Dictionary:
		return _postcard.duplicate(true) if _state == STATE_UNSEALED else {}

	func exit_handoff() -> Dictionary:
		var prev_state: String = _state
		_state = STATE_IDLE
		_journal_locked = false
		_swipe_progress = 0.0
		_active_code = ""
		_decoded_payload.clear()
		_postcard.clear()
		return {
			"ok": true,
			"error": "",
			"previous_state": prev_state,
			"state": _state,
			"journal_locked": false,
			"progress": 0.0,
			"swipe_progress": 0.0,
			"unsealed": false,
		}


var _fsm: PassPhoneSealFSM = PassPhoneSealFSM.new()

static func compute_crc8(data: PackedByteArray) -> int:
	return _Core.compute_crc8(data)

static func normalize_crockford(raw: String) -> String:
	return _Core.normalize_crockford(raw)

static func encode(payload: Dictionary) -> String:
	return _Core.encode(payload)

static func decode(code: String) -> Dictionary:
	return _Core.decode(code)

func begin_handoff(desk_code: String) -> Dictionary:
	return _fsm.begin_handoff(desk_code)

func update_horizontal_swipe(dx_ratio: float) -> Dictionary:
	return _fsm.update_horizontal_swipe(dx_ratio)

func is_journal_locked() -> bool:
	return _fsm.is_journal_locked()

func get_handoff_state() -> String:
	return _fsm.get_handoff_state()

func get_swipe_progress() -> float:
	return _fsm.get_swipe_progress()

func get_postcard() -> Dictionary:
	return _fsm.get_postcard()

func exit_handoff() -> Dictionary:
	return _fsm.exit_handoff()
