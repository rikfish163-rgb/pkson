class_name InputRouter
extends Node
## Unified mouse/touch/keyboard/gamepad input router + GestureArbiterFSM (M17 / M19).
## Enforces zero-WASD, zero-E-key binding, +16px touch hitbox expansion,
## 280ms long-press marquee, Android 24px edge guard, and tap_replace_drag mode.

signal intent_dispatched(intent: Dictionary)
signal quadrant_cycle_requested(delta: int)
signal journal_toggle_requested()
signal pause_toggle_requested()
signal commit_requested()
signal undo_requested()
signal focus_changed(index: int)

enum GestureState {
	IDLE,
	POINTER_DOWN,
	STRIKE_DRAG,
	REORDER_DRAG,
	WEDGE_HOLD,
	MARQUEE_SELECT,
	CORRAL_SWEEP,
	IMPRINT_HOLD,
	RITUAL_INTERACT,
}

const TOUCH_HITBOX_PAD_PX := 16.0
const MARQUEE_LONG_PRESS_MS := 280
const ANDROID_EDGE_GUARD_PX := 24.0
const REVERSIBLE_DRAG_BACK_RATIO := 0.45
const SLASH_MIN_SPEED := 0.0
const SLASH_MIN_SPAN_COVERAGE := 0.38

const _DRAG_DEADZONE_MOUSE_PX := 8.0
const _DRAG_DEADZONE_TOUCH_PX := 12.0
const _DWELL_TOLERANCE_PX := 14.0
const _STRIKE_CORRIDOR_RAD := deg_to_rad(28.0)
const _DEFAULT_TILE_WIDTH_PX := 100.0
const _DEFAULT_VIEWPORT_SIZE := Vector2(1280.0, 720.0)


class GestureArbiterFSM extends RefCounted:
	var state: int = GestureState.IDLE
	var press_pos: Vector2 = Vector2.ZERO
	var current_pos: Vector2 = Vector2.ZERO
	var hold_ms: float = 0.0
	var down_time_ms: float = -1.0
	var peak_progress: float = 0.0
	var current_progress: float = 0.0
	var drag_back_ratio: float = 0.0
	var retracted: bool = false
	var strike_axis: Vector2 = Vector2.RIGHT
	var active_verb_hint: String = ""
	var target_type: String = ""
	var target_id: String = ""
	var token_idx: int = -1
	var ritual_id: String = ""
	var tile_width_px: float = _DEFAULT_TILE_WIDTH_PX
	var slashable: bool = true
	var draggable: bool = false

	func reset() -> void:
		state = GestureState.IDLE
		press_pos = Vector2.ZERO
		current_pos = Vector2.ZERO
		hold_ms = 0.0
		down_time_ms = -1.0
		peak_progress = 0.0
		current_progress = 0.0
		drag_back_ratio = 0.0
		retracted = false
		strike_axis = Vector2.RIGHT
		active_verb_hint = ""
		target_type = ""
		target_id = ""
		token_idx = -1
		ritual_id = ""
		tile_width_px = _DEFAULT_TILE_WIDTH_PX
		slashable = true
		draggable = false


var fsm: GestureArbiterFSM = GestureArbiterFSM.new()
var enable_native_input: bool = false
var tap_replace_drag: bool = false: set = set_tap_replace_drag, get = is_tap_replace_drag
var _tap_replace_drag: bool = false
var _marquee_mode: bool = false
var _locked: bool = false
var _pointer_active: bool = false
var _active_source: String = "mouse"
var _primary_touch_id: int = -1
var _focus_index: int = -1
var _focus_count: int = 8
var _tap_reorder_armed: bool = false
var _tap_source_idx: int = -1
var _tap_source_pos: Vector2 = Vector2.ZERO


func set_tap_replace_drag(enabled: bool) -> void:
	_tap_replace_drag = enabled
	if not enabled:
		_tap_reorder_armed = false
		_tap_source_idx = -1


func is_tap_replace_drag() -> bool:
	return _tap_replace_drag


func set_focus_count(count: int) -> void:
	_focus_count = maxi(1, count)
	if _focus_index >= _focus_count:
		_focus_index = 0


func get_focus_index() -> int:
	return _focus_index


func is_marquee_mode() -> bool:
	return _marquee_mode


func get_fsm_state() -> int:
	return fsm.state


func reset_fsm() -> void:
	fsm.reset()
	_pointer_active = false
	_marquee_mode = false
	_primary_touch_id = -1
	_tap_reorder_armed = false
	_tap_source_idx = -1


func lock_and_cancel() -> void:
	_locked = true
	reset_fsm()


func unlock() -> void:
	_locked = false


func is_in_android_edge_guard(pos: Vector2, viewport_size: Vector2) -> bool:
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return false
	return (
		pos.x < ANDROID_EDGE_GUARD_PX
		or pos.x > viewport_size.x - ANDROID_EDGE_GUARD_PX
		or pos.y < ANDROID_EDGE_GUARD_PX
		or pos.y > viewport_size.y - ANDROID_EDGE_GUARD_PX
	)


func expand_touch_rect(rect: Rect2) -> Rect2:
	return rect.abs().grow(TOUCH_HITBOX_PAD_PX)


func process_key_action(key_name: String, shift: bool = false) -> Dictionary:
	if _locked:
		return {"handled": false}
	var norm: String = key_name.strip_edges().to_upper()
	if norm.begins_with("KEY_"):
		norm = norm.substr(4)
	var use_shift: bool = shift
	if norm == "SHIFT+TAB" or norm == "BACKTAB":
		norm = "TAB"
		use_shift = true
	# Strictly forbid E key and WASD movement bindings.
	if norm in ["", "E", "W", "A", "S", "D"]:
		return {"handled": false}

	var payload: Dictionary = {}
	match norm:
		"TAB", "DPAD_RIGHT", "DPAD_DOWN", "DPAD_LEFT", "DPAD_UP":
			var step: int = -1 if (use_shift or norm == "DPAD_LEFT" or norm == "DPAD_UP") else 1
			_focus_index = (0 if step > 0 else (_focus_count - 1)) if _focus_index < 0 else posmod(_focus_index + step, _focus_count)
			focus_changed.emit(_focus_index)
			payload = {"handled": true, "action": "focus_prev" if step < 0 else "focus_next", "intent": "FOCUS_STEP", "key": norm, "shift": use_shift, "delta": step, "focus_index": _focus_index, "fsm_state": fsm.state}
		"SPACE", " ", "JOY_A", "GAMEPAD_SOUTH":
			var verb_id: String = "VERB_MARQUEE" if _marquee_mode else "VERB_STRIKE"
			var focus_idx: int = maxi(0, _focus_index)
			payload = {"handled": true, "action": "primary_action", "intent": "PRIMARY_VERB", "verb": verb_id, "verb_id": verb_id, "key": "SPACE", "shift": use_shift, "focus_index": focus_idx, "token_idx": focus_idx, "span_coverage": 1.0, "fsm_state": fsm.state}
		"ENTER", "RETURN", "KP_ENTER", "JOY_Y", "GAMEPAD_NORTH":
			commit_requested.emit()
			payload = {"handled": true, "action": "commit", "intent": "COMMIT_DRAFT", "commit": true, "key": "ENTER", "shift": use_shift, "fsm_state": fsm.state}
		"BACKSPACE", "JOY_B", "GAMEPAD_EAST":
			if fsm.state == GestureState.STRIKE_DRAG:
				fsm.retracted = true
				fsm.state = GestureState.IDLE
				_pointer_active = false
			undo_requested.emit()
			payload = {"handled": true, "action": "undo", "intent": "UNDO_ACTION", "undo": true, "key": "BACKSPACE", "shift": use_shift, "fsm_state": fsm.state}
		"M", "JOY_X", "GAMEPAD_WEST":
			_marquee_mode = not _marquee_mode
			fsm.state = GestureState.MARQUEE_SELECT if _marquee_mode else GestureState.IDLE
			payload = {"handled": true, "action": "toggle_marquee", "intent": "MARQUEE_TOGGLE", "verb": "VERB_MARQUEE", "marquee_mode": _marquee_mode, "key": "M", "shift": use_shift, "fsm_state": fsm.state}
		"Q", "LB", "GAMEPAD_LB":
			quadrant_cycle_requested.emit(-1)
			payload = {"handled": true, "action": "quadrant_prev", "intent": "QUADRANT_CYCLE", "delta": -1, "quadrant_delta": -1, "key": "Q", "shift": use_shift, "fsm_state": fsm.state}
		"R", "RB", "GAMEPAD_RB":
			quadrant_cycle_requested.emit(1)
			payload = {"handled": true, "action": "quadrant_next", "intent": "QUADRANT_CYCLE", "delta": 1, "quadrant_delta": 1, "key": "R", "shift": use_shift, "fsm_state": fsm.state}
		"J", "VIEW", "GAMEPAD_SELECT":
			journal_toggle_requested.emit()
			payload = {"handled": true, "action": "toggle_journal", "intent": "JOURNAL_TOGGLE", "journal": true, "key": "J", "shift": use_shift, "fsm_state": fsm.state}
		"ESCAPE", "ESC", "MENU", "GAMEPAD_START":
			pause_toggle_requested.emit()
			payload = {"handled": true, "action": "toggle_pause", "intent": "PAUSE_TOGGLE", "pause": true, "key": "ESCAPE", "shift": use_shift, "fsm_state": fsm.state}
		_:
			return {"handled": false}

	_dispatch_intent(payload)
	return payload


func process_pointer_event(evt: Dictionary) -> Dictionary:
	if _locked:
		return {"handled": false, "fsm_state": fsm.state}
	if bool(evt.get("emulated", false)) and _active_source == "touch":
		return {"handled": false, "ignored_emulated": true, "fsm_state": fsm.state}

	var phase: String = _resolve_phase(evt)
	var src: String = String(evt.get("source", evt.get("input_source", _active_source))).to_lower()
	if bool(evt.get("is_touch", false)) or src == "android":
		src = "touch"
	if src in ["touch", "mouse", "trackpad"]:
		_active_source = src
	var pos: Vector2 = _extract_pos(evt, fsm.current_pos)

	match phase:
		"down":
			return _on_pointer_down(evt, pos, src)
		"move", "hold":
			return _on_pointer_move_or_hold(evt, pos, src)
		"up":
			return _on_pointer_up(evt, pos, src)
		"tap":
			_on_pointer_down(evt, pos, src)
			return _on_pointer_up(evt, pos, src)
		"cancel":
			fsm.reset()
			_pointer_active = false
			return {"handled": true, "intent": "CANCELED", "fsm_state": fsm.state}
		_:
			return {"handled": false, "fsm_state": fsm.state}


func _on_pointer_down(evt: Dictionary, pos: Vector2, src: String) -> Dictionary:
	if _should_enforce_edge_guard(evt) and is_in_android_edge_guard(pos, _extract_viewport_size(evt)):
		return {"handled": false, "blocked": true, "edge_guarded": true, "reason": "android_edge_guard", "fsm_state": fsm.state}

	var keep_marquee: bool = _marquee_mode
	fsm.reset()
	_marquee_mode = keep_marquee
	_pointer_active = true
	fsm.press_pos = pos
	fsm.current_pos = pos
	fsm.down_time_ms = float(evt.get("timestamp_ms", evt.get("time_ms", -1.0)))
	fsm.hold_ms = _extract_hold_ms(evt, 0.0)
	fsm.active_verb_hint = String(evt.get("verb_hint", evt.get("verb", ""))).to_upper()
	fsm.target_type = String(evt.get("target_type", "")).to_lower()
	fsm.target_id = String(evt.get("target_id", ""))
	fsm.token_idx = int(evt.get("token_idx", evt.get("from_idx", -1)))
	fsm.ritual_id = String(evt.get("ritual_id", ""))
	fsm.slashable = bool(evt.get("slashable", true))
	fsm.draggable = bool(evt.get("draggable", false))
	if evt.has("target_rect") and evt["target_rect"] is Rect2:
		fsm.tile_width_px = maxf((evt["target_rect"] as Rect2).size.x, 1.0)
	else:
		fsm.tile_width_px = maxf(float(evt.get("tile_width", _DEFAULT_TILE_WIDTH_PX)), 1.0)

	var is_right: bool = int(evt.get("button", 1)) == MOUSE_BUTTON_RIGHT or bool(evt.get("is_secondary", false))
	if is_right or bool(evt.get("shift", false)) or _marquee_mode or fsm.active_verb_hint == "VERB_MARQUEE":
		fsm.state = GestureState.MARQUEE_SELECT
	elif fsm.ritual_id != "" or fsm.target_type == "ritual" or fsm.active_verb_hint == "RITUAL":
		fsm.state = GestureState.RITUAL_INTERACT
	else:
		fsm.state = GestureState.POINTER_DOWN
		if fsm.hold_ms >= float(MARQUEE_LONG_PRESS_MS):
			_arbitrate_dwell()
	return _build_pointer_result("pointer_down", src, false)


func _on_pointer_move_or_hold(evt: Dictionary, pos: Vector2, src: String) -> Dictionary:
	if not _pointer_active and fsm.state == GestureState.IDLE:
		return {"handled": false, "fsm_state": fsm.state}
	fsm.current_pos = pos
	fsm.hold_ms = _extract_hold_ms(evt, fsm.hold_ms)
	if evt.has("verb_hint") and fsm.active_verb_hint == "":
		fsm.active_verb_hint = String(evt["verb_hint"]).to_upper()

	var delta_vec: Vector2 = pos - fsm.press_pos
	var travel: float = delta_vec.length()
	var deadzone: float = _DRAG_DEADZONE_TOUCH_PX if src == "touch" else _DRAG_DEADZONE_MOUSE_PX
	if fsm.state == GestureState.POINTER_DOWN:
		if travel <= _DWELL_TOLERANCE_PX and fsm.hold_ms >= float(MARQUEE_LONG_PRESS_MS):
			_arbitrate_dwell()
		elif travel >= deadzone:
			_arbitrate_drag_transition(delta_vec)
	if fsm.state == GestureState.STRIKE_DRAG:
		_update_strike_metrics(evt, delta_vec)

	var out: Dictionary = _build_pointer_result("pointer_move", src, false)
	if fsm.state == GestureState.MARQUEE_SELECT:
		_dispatch_intent(out)
	return out


func _on_pointer_up(evt: Dictionary, pos: Vector2, src: String) -> Dictionary:
	fsm.current_pos = pos
	fsm.hold_ms = _extract_hold_ms(evt, fsm.hold_ms)
	var delta_vec: Vector2 = pos - fsm.press_pos
	var travel: float = delta_vec.length()
	var deadzone: float = _DRAG_DEADZONE_TOUCH_PX if src == "touch" else _DRAG_DEADZONE_MOUSE_PX

	if fsm.state == GestureState.POINTER_DOWN and travel <= _DWELL_TOLERANCE_PX and fsm.hold_ms >= float(MARQUEE_LONG_PRESS_MS):
		_arbitrate_dwell()
	elif fsm.state == GestureState.POINTER_DOWN and travel >= deadzone:
		_arbitrate_drag_transition(delta_vec)

	if _tap_replace_drag and fsm.state == GestureState.POINTER_DOWN and travel < deadzone:
		var tap_res: Dictionary = _handle_tap_replace_drag_up(evt, pos, src)
		fsm.state = GestureState.IDLE
		_pointer_active = false
		_dispatch_intent(tap_res)
		return tap_res

	if fsm.state == GestureState.STRIKE_DRAG:
		_update_strike_metrics(evt, delta_vec)

	var completed_state: int = fsm.state
	var speed: float = float(evt.get("speed", travel / maxf(fsm.hold_ms / 1000.0, 0.016)))
	var committed: bool = false
	if completed_state == GestureState.STRIKE_DRAG:
		committed = (not fsm.retracted) and (fsm.current_progress >= SLASH_MIN_SPAN_COVERAGE) and (speed >= SLASH_MIN_SPEED)
	elif completed_state in [GestureState.REORDER_DRAG, GestureState.MARQUEE_SELECT, GestureState.CORRAL_SWEEP, GestureState.WEDGE_HOLD, GestureState.IMPRINT_HOLD, GestureState.RITUAL_INTERACT]:
		committed = true

	var res: Dictionary = _build_pointer_result("pointer_up", src, committed)
	res["completed_state"] = completed_state
	fsm.state = GestureState.IDLE
	_pointer_active = false
	res["fsm_state"] = fsm.state
	_dispatch_intent(res)
	return res


func _handle_tap_replace_drag_up(evt: Dictionary, pos: Vector2, src: String) -> Dictionary:
	var want_reorder: bool = fsm.active_verb_hint == "VERB_REORDER" or fsm.target_type in ["reorder", "slot"] or (fsm.draggable and not fsm.slashable) or evt.has("to_idx") or evt.has("slot_idx")
	if want_reorder:
		if not _tap_reorder_armed and not evt.has("to_idx"):
			_tap_reorder_armed = true
			_tap_source_idx = maxi(0, fsm.token_idx)
			_tap_source_pos = pos
			return {"handled": true, "phase": "pointer_up", "intent": "TAP_SELECT_SOURCE", "verb": "VERB_REORDER", "verb_id": "VERB_REORDER", "committed": false, "selected": true, "tap_replace_drag": true, "from_idx": _tap_source_idx, "screen_pos": pos, "input_source": src, "fsm_state": GestureState.IDLE}
		_tap_reorder_armed = false
		var to_idx: int = int(evt.get("to_idx", evt.get("slot_idx", fsm.token_idx)))
		return {"handled": true, "phase": "pointer_up", "intent": "TAP_REORDER_COMMIT", "verb": "VERB_REORDER", "verb_id": "VERB_REORDER", "committed": true, "tap_replace_drag": true, "from_idx": _tap_source_idx, "to_idx": to_idx, "from_pos": _tap_source_pos, "to_pos": pos, "screen_pos": pos, "input_source": src, "fsm_state": GestureState.IDLE}

	var verb_id: String = fsm.active_verb_hint if fsm.active_verb_hint != "" else "VERB_STRIKE"
	return {"handled": true, "phase": "pointer_up", "intent": "TAP_REPLACE_COMMIT", "verb": verb_id, "verb_id": verb_id, "committed": true, "retracted": false, "span_coverage": 1.0, "corralled": verb_id == "VERB_CORRAL", "tap_replace_drag": true, "token_idx": fsm.token_idx, "target_id": fsm.target_id, "screen_pos": pos, "input_source": src, "fsm_state": GestureState.IDLE}


func _arbitrate_dwell() -> void:
	if fsm.active_verb_hint == "VERB_IMPRINT" or fsm.target_type == "imprint":
		fsm.state = GestureState.IMPRINT_HOLD
	elif fsm.active_verb_hint == "VERB_WEDGE" or fsm.target_type in ["wedge", "seam"]:
		fsm.state = GestureState.WEDGE_HOLD
	else:
		fsm.state = GestureState.MARQUEE_SELECT


func _arbitrate_drag_transition(delta_vec: Vector2) -> void:
	var hint_map: Dictionary = {"VERB_REORDER": GestureState.REORDER_DRAG, "VERB_WEDGE": GestureState.WEDGE_HOLD, "VERB_MARQUEE": GestureState.MARQUEE_SELECT, "VERB_CORRAL": GestureState.CORRAL_SWEEP, "VERB_IMPRINT": GestureState.IMPRINT_HOLD, "RITUAL": GestureState.RITUAL_INTERACT}
	if hint_map.has(fsm.active_verb_hint):
		fsm.state = int(hint_map[fsm.active_verb_hint])
		return
	if fsm.target_type in ["corral", "shy"]:
		fsm.state = GestureState.CORRAL_SWEEP
	elif fsm.target_type in ["wedge", "seam"]:
		fsm.state = GestureState.WEDGE_HOLD
	elif fsm.draggable and not fsm.slashable:
		fsm.state = GestureState.REORDER_DRAG
	elif fsm.draggable and fsm.slashable:
		var angle: float = atan2(absf(delta_vec.y), maxf(absf(delta_vec.x), 0.001))
		fsm.state = GestureState.STRIKE_DRAG if angle <= _STRIKE_CORRIDOR_RAD else GestureState.REORDER_DRAG
	else:
		fsm.state = GestureState.STRIKE_DRAG
	if fsm.state == GestureState.STRIKE_DRAG and delta_vec.length_squared() > 0.001:
		fsm.strike_axis = delta_vec.normalized()


func _update_strike_metrics(evt: Dictionary, delta_vec: Vector2) -> void:
	var cov: float = maxf(0.0, delta_vec.dot(fsm.strike_axis)) / maxf(fsm.tile_width_px, 1.0)
	if evt.has("span_coverage"):
		cov = float(evt["span_coverage"])
	fsm.current_progress = clampf(cov, 0.0, 1.0)
	fsm.peak_progress = maxf(fsm.peak_progress, fsm.current_progress)
	fsm.drag_back_ratio = clampf((fsm.peak_progress - fsm.current_progress) / fsm.peak_progress, 0.0, 1.0) if fsm.peak_progress > 0.001 else 0.0
	if evt.has("drag_back_ratio"):
		fsm.drag_back_ratio = clampf(float(evt["drag_back_ratio"]), 0.0, 1.0)
	fsm.retracted = fsm.drag_back_ratio >= REVERSIBLE_DRAG_BACK_RATIO


func _build_pointer_result(phase: String, src: String, committed: bool) -> Dictionary:
	var box_pos: Vector2 = Vector2(minf(fsm.press_pos.x, fsm.current_pos.x), minf(fsm.press_pos.y, fsm.current_pos.y))
	var verb_id: String = _verb_for_state(fsm.state)
	return {
		"handled": true, "phase": phase, "fsm_state": fsm.state, "verb": verb_id, "verb_id": verb_id,
		"intent": _intent_for_state(fsm.state, committed), "committed": committed, "retracted": fsm.retracted,
		"span_coverage": fsm.current_progress, "drag_back_ratio": fsm.drag_back_ratio, "hold_ms": fsm.hold_ms,
		"box_rect": Rect2(box_pos, (fsm.current_pos - fsm.press_pos).abs()), "press_pos": fsm.press_pos,
		"screen_pos": fsm.current_pos, "token_idx": fsm.token_idx, "target_id": fsm.target_id,
		"ritual_id": fsm.ritual_id, "input_source": src, "tap_replace_drag": _tap_replace_drag,
	}


func _verb_for_state(st: int) -> String:
	var verbs: Dictionary = {GestureState.STRIKE_DRAG: "VERB_STRIKE", GestureState.REORDER_DRAG: "VERB_REORDER", GestureState.WEDGE_HOLD: "VERB_WEDGE", GestureState.MARQUEE_SELECT: "VERB_MARQUEE", GestureState.CORRAL_SWEEP: "VERB_CORRAL", GestureState.IMPRINT_HOLD: "VERB_IMPRINT", GestureState.RITUAL_INTERACT: "RITUAL"}
	return String(verbs.get(st, fsm.active_verb_hint))


func _intent_for_state(st: int, committed: bool) -> String:
	if st == GestureState.STRIKE_DRAG:
		return "STRIKE_RETREAT" if fsm.retracted else ("STRIKE_COMMIT" if committed else "STRIKE_PREVIEW")
	if st == GestureState.REORDER_DRAG:
		return "REORDER_COMMIT" if committed else "REORDER_DRAG"
	var names: Dictionary = {GestureState.MARQUEE_SELECT: "MARQUEE_SELECT", GestureState.WEDGE_HOLD: "WEDGE_HOLD", GestureState.CORRAL_SWEEP: "CORRAL_SWEEP", GestureState.IMPRINT_HOLD: "IMPRINT_HOLD", GestureState.RITUAL_INTERACT: "RITUAL_INTERACT"}
	if names.has(st):
		return String(names[st])
	if st == GestureState.POINTER_DOWN and not _pointer_active:
		return "INSPECT_EVIDENCE"
	return "POINTER_DOWN" if st == GestureState.POINTER_DOWN else "IDLE"


func _dispatch_intent(payload: Dictionary) -> void:
	var snap: Dictionary = payload.duplicate(true)
	intent_dispatched.emit(snap)
	var p: Node = get_parent()
	if is_inside_tree() and (p == null or not p.has_method("_on_input_intent_dispatched")):
		var eb: Node = get_tree().root.get_node_or_null("EventBus")
		if eb != null and "room" in eb and eb.room != null:
			eb.room.verb_intent_dispatched.emit(snap.duplicate(true))


static func _resolve_phase(evt: Dictionary) -> String:
	var raw: String = String(evt.get("type", evt.get("phase", evt.get("event", evt.get("action", evt.get("kind", "")))))).strip_edges().to_lower()
	if raw in ["down", "press", "pressed", "pointer_down", "touch_down", "begin", "start"]:
		return "down"
	if raw in ["move", "drag", "motion", "pointer_move", "update"]:
		return "move"
	if raw in ["hold", "dwell", "tick", "long_press"]:
		return "hold"
	if raw in ["up", "release", "released", "pointer_up", "touch_up", "end", "commit"]:
		return "up"
	if raw in ["tap", "click"]:
		return "tap"
	if raw in ["cancel", "canceled", "cancelled"]:
		return "cancel"
	if evt.has("pressed"):
		return "down" if bool(evt["pressed"]) else "up"
	return ""


static func _extract_pos(evt: Dictionary, fallback: Vector2) -> Vector2:
	for k: String in ["pos", "position", "screen_pos"]:
		if evt.has(k) and evt[k] is Vector2:
			return evt[k]
	if evt.has("x") or evt.has("y"):
		return Vector2(float(evt.get("x", fallback.x)), float(evt.get("y", fallback.y)))
	return fallback


static func _extract_viewport_size(evt: Dictionary) -> Vector2:
	return evt["viewport_size"] if (evt.has("viewport_size") and evt["viewport_size"] is Vector2) else _DEFAULT_VIEWPORT_SIZE


static func _should_enforce_edge_guard(evt: Dictionary) -> bool:
	if evt.has("viewport_size") or bool(evt.get("edge_guard", false)) or bool(evt.get("is_android", false)):
		return true
	return String(evt.get("platform", evt.get("source", ""))).to_lower() == "android"


func _extract_hold_ms(evt: Dictionary, current_ms: float) -> float:
	for k: String in ["hold_ms", "elapsed_ms", "duration_ms", "press_ms"]:
		if evt.has(k):
			return float(evt[k])
	if evt.has("hold_sec"):
		return float(evt["hold_sec"]) * 1000.0
	if evt.has("delta_ms"):
		return current_ms + float(evt["delta_ms"])
	if evt.has("delta"):
		return current_ms + float(evt["delta"]) * 1000.0
	if (evt.has("timestamp_ms") or evt.has("time_ms")) and fsm.down_time_ms >= 0.0:
		return maxf(0.0, float(evt.get("timestamp_ms", evt.get("time_ms", fsm.down_time_ms))) - fsm.down_time_ms)
	return current_ms


func _unhandled_input(event: InputEvent) -> void:
	if not enable_native_input or _locked:
		return
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.pressed and _primary_touch_id < 0:
			_primary_touch_id = st.index
			var vp_sz: Vector2 = get_viewport().get_visible_rect().size if get_viewport() != null else _DEFAULT_VIEWPORT_SIZE
			process_pointer_event({"type": "down", "pos": st.position, "source": "touch", "viewport_size": vp_sz, "timestamp_ms": Time.get_ticks_msec()})
		elif not st.pressed and st.index == _primary_touch_id:
			_primary_touch_id = -1
			process_pointer_event({"type": "cancel" if st.canceled else "up", "pos": st.position, "source": "touch", "timestamp_ms": Time.get_ticks_msec()})
	elif event is InputEventScreenDrag and (event as InputEventScreenDrag).index == _primary_touch_id:
		process_pointer_event({"type": "move", "pos": (event as InputEventScreenDrag).position, "source": "touch", "timestamp_ms": Time.get_ticks_msec()})
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		var mb: InputEventMouseButton = event
		process_pointer_event({"type": "down" if mb.pressed else "up", "pos": mb.position, "button": mb.button_index, "shift": mb.shift_pressed, "source": "mouse", "timestamp_ms": Time.get_ticks_msec()})
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and _pointer_active:
		process_pointer_event({"type": "move", "pos": (event as InputEventMouseMotion).position, "source": "mouse", "timestamp_ms": Time.get_ticks_msec()})
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var ke: InputEventKey = event
		process_key_action(OS.get_keycode_string(ke.keycode), ke.shift_pressed)
