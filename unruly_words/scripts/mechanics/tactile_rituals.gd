class_name TactileRituals
extends Node
## M08 四象限八大空间触感仪式控制器（v8.0.6）。
## 核心红线：提前松手温柔接住（零报错/零惩罚/保留进度）、6s/8s 静置等价推进完成。

signal ritual_progressed(ritual_id: String, progress: float)
signal ritual_gentle_caught(ritual_id: String, progress: float)
signal ritual_completed(ritual_id: String, payload: Dictionary)

const _COMPLETE_EPSILON := 0.0001

const RITUAL_ORDER: Array[String] = [
	"ritual_lamp",
	"ritual_window_wipe",
	"ritual_chopsticks",
	"ritual_phone_facedown",
	"ritual_fridge_fold",
	"ritual_polaroid",
	"ritual_journal_enter",
	"ritual_wax_seal",
]

const RITUAL_SPECS := {
	"ritual_lamp": {
		"ritual_id": "ritual_lamp", "quadrant": "QUAD_DESK", "label": "台灯呼吸",
		"cue_id": "FOLEY_LAMP_PULL_SWITCH", "foley_cue": "FOLEY_LAMP_PULL_SWITCH",
		"hold_sec": 0.6, "hold_duration_sec": 0.6, "idle_sec": 6.0, "idle_advance_sec": 6.0,
		"bound_prop_id": "prop_lamp_arm", "prop_state_on_complete": "warm_lit_echo",
		"gentle_catch": true, "idle_equivalent": true,
	},
	"ritual_window_wipe": {
		"ritual_id": "ritual_window_wipe", "quadrant": "QUAD_WINDOW", "label": "雨窗擦雾",
		"cue_id": "FOLEY_WINDOW_FOG_WIPE", "foley_cue": "FOLEY_WINDOW_FOG_WIPE",
		"hold_sec": 0.6, "hold_duration_sec": 0.6, "idle_sec": 6.0, "idle_advance_sec": 6.0,
		"bound_prop_id": "prop_rain_glass", "prop_state_on_complete": "wiped_clear",
		"gentle_catch": true, "idle_equivalent": true,
	},
	"ritual_chopsticks": {
		"ritual_id": "ritual_chopsticks", "quadrant": "QUAD_KITCHEN_CORNER", "label": "热面开筷",
		"cue_id": "FOLEY_CHOPSTICKS_SPLIT", "foley_cue": "FOLEY_CHOPSTICKS_SPLIT",
		"hold_sec": 0.65, "hold_duration_sec": 0.65, "idle_sec": 6.0, "idle_advance_sec": 6.0,
		"bound_prop_id": "prop_chopsticks", "prop_state_on_complete": "split_ready",
		"gentle_catch": true, "idle_equivalent": true,
	},
	"ritual_phone_facedown": {
		"ritual_id": "ritual_phone_facedown", "quadrant": "QUAD_DESK", "label": "反扣熄光",
		"cue_id": "FOLEY_PHONE_FACE_DOWN_THUD", "foley_cue": "FOLEY_PHONE_FACE_DOWN_THUD",
		"hold_sec": 0.6, "hold_duration_sec": 0.6, "idle_sec": 6.0, "idle_advance_sec": 6.0,
		"bound_prop_id": "prop_phone", "prop_state_on_complete": "facedown_resting",
		"gentle_catch": true, "idle_equivalent": true,
	},
	"ritual_fridge_fold": {
		"ritual_id": "ritual_fridge_fold", "quadrant": "QUAD_KITCHEN_CORNER", "label": "冰箱折纸回响",
		"cue_id": "FOLEY_PAPER_FOLD_CREASE", "foley_cue": "FOLEY_PAPER_FOLD_CREASE",
		"hold_sec": 0.6, "hold_duration_sec": 0.6, "idle_sec": 8.0, "idle_advance_sec": 8.0,
		"bound_prop_id": "prop_fridge_magnet", "prop_state_on_complete": "unfolded_echo",
		"gentle_catch": true, "idle_equivalent": true,
	},
	"ritual_polaroid": {
		"ritual_id": "ritual_polaroid", "quadrant": "QUAD_SHELF", "label": "拍立得微光",
		"cue_id": "FOLEY_POLAROID_SLIDE", "foley_cue": "FOLEY_POLAROID_SLIDE",
		"hold_sec": 0.8, "hold_duration_sec": 0.8, "idle_sec": 8.0, "idle_advance_sec": 8.0,
		"bound_prop_id": "prop_polaroid_frame", "prop_state_on_complete": "developed_glimmer",
		"gentle_catch": true, "idle_equivalent": true,
	},
	"ritual_journal_enter": {
		"ritual_id": "ritual_journal_enter", "quadrant": "QUAD_DESK", "label": "机械大回车分级下沉",
		"cue_id": "FOLEY_ENTER_KEY_SLAM", "foley_cue": "FOLEY_ENTER_KEY_SLAM",
		"hold_sec": 0.6, "hold_duration_sec": 0.6, "idle_sec": 6.0, "idle_advance_sec": 6.0,
		"bound_prop_id": "prop_book_stack", "prop_state_on_complete": "committed_settled",
		"gentle_catch": true, "idle_equivalent": true,
	},
	"ritual_wax_seal": {
		"ritual_id": "ritual_wax_seal", "quadrant": "QUAD_DESK", "label": "0.8s 琥珀蜡封按印",
		"cue_id": "FOLEY_WAX_MELT_SIZZLE", "foley_cue": "FOLEY_WAX_MELT_SIZZLE",
		"hold_sec": 0.8, "hold_duration_sec": 0.8, "idle_sec": 8.0, "idle_advance_sec": 8.0,
		"bound_prop_id": "prop_wax_letter", "prop_state_on_complete": "amber_sealed",
		"gentle_catch": true, "idle_equivalent": true,
	},
}

var _states: Dictionary = {}


func _ready() -> void:
	_init_all_states()


func _init_all_states() -> void:
	for rid: String in RITUAL_ORDER:
		if not _states.has(rid):
			_states[rid] = _make_fresh_state(rid)


func _make_fresh_state(ritual_id: String) -> Dictionary:
	return {
		"ritual_id": ritual_id,
		"state": "IDLE",
		"engaged": false,
		"progress": 0.0,
		"idle_elapsed_sec": 0.0,
		"completed": false,
		"gentle_caught": false,
		"idle_equivalent_advance": false,
	}


func _ensure_state(ritual_id: String) -> Dictionary:
	if not _states.has(ritual_id):
		_states[ritual_id] = _make_fresh_state(ritual_id)
	return _states[ritual_id] as Dictionary


func list_rituals() -> Array[String]:
	var out: Array[String] = []
	out.assign(RITUAL_ORDER)
	return out


func get_ritual_spec(ritual_id: String) -> Dictionary:
	if not RITUAL_SPECS.has(ritual_id):
		return {}
	return (RITUAL_SPECS[ritual_id] as Dictionary).duplicate(true)


func begin_ritual(ritual_id: String) -> Dictionary:
	if not RITUAL_SPECS.has(ritual_id):
		return {
			"ok": false,
			"error": "unknown_ritual",
			"ritual_id": ritual_id,
			"completed": false,
			"progress": 0.0,
		}
	var st: Dictionary = _ensure_state(ritual_id)
	if not bool(st.get("completed", false)):
		st["engaged"] = true
		st["state"] = "ACTIVE"
	return _build_status_payload(ritual_id, st)


func update_ritual(ritual_id: String, delta: float, active_input: bool, input_amount: float = 1.0) -> Dictionary:
	if not RITUAL_SPECS.has(ritual_id):
		return {
			"ok": false,
			"error": "unknown_ritual",
			"ritual_id": ritual_id,
			"completed": false,
			"progress": 0.0,
		}
	var spec: Dictionary = RITUAL_SPECS[ritual_id] as Dictionary
	var st: Dictionary = _ensure_state(ritual_id)
	if bool(st.get("completed", false)):
		return _build_status_payload(ritual_id, st)

	if not active_input:
		st["engaged"] = false
		if String(st.get("state", "IDLE")) == "ACTIVE":
			st["state"] = "PRIMED"
		return _build_status_payload(ritual_id, st)

	st["engaged"] = true
	st["state"] = "ACTIVE"
	var hold_sec: float = maxf(float(spec.get("hold_duration_sec", 0.6)), 0.001)
	var safe_amount: float = maxf(input_amount, 0.0)
	var step: float = 0.0
	if delta > 0.0:
		step = (delta / hold_sec) * safe_amount
	elif safe_amount > 0.0:
		step = safe_amount

	var prev_progress: float = float(st.get("progress", 0.0))
	var next_progress: float = clampf(prev_progress + step, 0.0, 1.0)
	if next_progress >= 1.0 - _COMPLETE_EPSILON:
		next_progress = 1.0
	st["progress"] = next_progress

	if next_progress > prev_progress or step > 0.0:
		ritual_progressed.emit(ritual_id, next_progress)

	if next_progress >= 1.0:
		return _complete_ritual(ritual_id, st, false)

	return _build_status_payload(ritual_id, st)


func release_ritual(ritual_id: String) -> Dictionary:
	if not RITUAL_SPECS.has(ritual_id):
		return {
			"ok": false,
			"ritual_id": ritual_id,
			"gentle_catch": true,
			"penalty": false,
			"retained_progress": 0.0,
			"progress": 0.0,
			"completed": false,
		}
	var st: Dictionary = _ensure_state(ritual_id)
	var retained: float = clampf(float(st.get("progress", 0.0)), 0.0, 1.0)
	var done: bool = bool(st.get("completed", false))
	st["engaged"] = false
	if not done:
		st["gentle_caught"] = true
		st["state"] = "GENTLE_CAUGHT"
	ritual_gentle_caught.emit(ritual_id, retained)
	return {
		"ok": true,
		"ritual_id": ritual_id,
		"state": String(st.get("state", "GENTLE_CAUGHT")),
		"gentle_catch": true,
		"penalty": false,
		"retained_progress": retained,
		"progress": retained,
		"completed": done,
	}


func tick_idle(ritual_id: String, delta: float) -> Dictionary:
	if not RITUAL_SPECS.has(ritual_id):
		return {
			"ok": false,
			"error": "unknown_ritual",
			"ritual_id": ritual_id,
			"completed": false,
			"progress": 0.0,
			"idle_elapsed_sec": 0.0,
			"idle_advance_sec": 0.0,
			"idle_equivalent_advance": false,
		}
	var spec: Dictionary = RITUAL_SPECS[ritual_id] as Dictionary
	var st: Dictionary = _ensure_state(ritual_id)
	if bool(st.get("completed", false)):
		return _build_status_payload(ritual_id, st)

	var idle_target: float = maxf(float(spec.get("idle_advance_sec", 6.0)), 0.001)
	var next_idle: float = float(st.get("idle_elapsed_sec", 0.0)) + maxf(delta, 0.0)
	st["idle_elapsed_sec"] = next_idle

	if next_idle >= idle_target - _COMPLETE_EPSILON:
		st["idle_elapsed_sec"] = maxf(next_idle, idle_target)
		st["progress"] = 1.0
		ritual_progressed.emit(ritual_id, 1.0)
		return _complete_ritual(ritual_id, st, true)

	return _build_status_payload(ritual_id, st)


func is_completed(ritual_id: String) -> bool:
	if not _states.has(ritual_id):
		return false
	var st: Dictionary = _states[ritual_id] as Dictionary
	return bool(st.get("completed", false))


func reset_ritual(ritual_id: String) -> void:
	if RITUAL_SPECS.has(ritual_id):
		_states[ritual_id] = _make_fresh_state(ritual_id)


func _complete_ritual(ritual_id: String, st: Dictionary, is_idle_equivalent: bool) -> Dictionary:
	st["progress"] = 1.0
	st["completed"] = true
	st["engaged"] = false
	st["idle_equivalent_advance"] = is_idle_equivalent
	st["state"] = "COMPLETED"

	var payload: Dictionary = _build_status_payload(ritual_id, st)
	payload["completion_mode"] = "idle_equivalent" if is_idle_equivalent else "active_input"

	var audio: Node = _get_autoload("AudioDirector")
	if audio != null and audio.has_method("play_ritual_cue"):
		audio.call("play_ritual_cue", ritual_id, "commit")

	ritual_completed.emit(ritual_id, payload.duplicate(true))

	var bus: Node = _get_autoload("EventBus")
	if bus != null and bus.has_signal("ritual_completed"):
		bus.emit_signal("ritual_completed", ritual_id, payload.duplicate(true))

	return payload


func _build_status_payload(ritual_id: String, st: Dictionary) -> Dictionary:
	var spec: Dictionary = RITUAL_SPECS.get(ritual_id, {}) as Dictionary
	return {
		"ok": true,
		"ritual_id": ritual_id,
		"quadrant": String(spec.get("quadrant", "QUAD_DESK")),
		"label": String(spec.get("label", "")),
		"cue_id": String(spec.get("cue_id", "")),
		"foley_cue": String(spec.get("foley_cue", "")),
		"state": String(st.get("state", "IDLE")),
		"progress": float(st.get("progress", 0.0)),
		"retained_progress": float(st.get("progress", 0.0)),
		"completed": bool(st.get("completed", false)),
		"hold_duration_sec": float(spec.get("hold_duration_sec", 0.6)),
		"idle_elapsed_sec": float(st.get("idle_elapsed_sec", 0.0)),
		"idle_advance_sec": float(spec.get("idle_advance_sec", 6.0)),
		"idle_equivalent_advance": bool(st.get("idle_equivalent_advance", false)),
		"gentle_catch": bool(st.get("gentle_caught", false)),
		"penalty": false,
		"bound_prop_id": String(spec.get("bound_prop_id", "")),
		"prop_state": String(spec.get("prop_state_on_complete", "")),
	}


func _get_autoload(node_name: String) -> Node:
	if is_inside_tree():
		return get_node_or_null("/root/" + node_name)
	var top: Node = get_parent()
	while top != null and top.get_parent() != null:
		top = top.get_parent()
	if top != null:
		var found: Node = top.get_node_or_null(node_name)
		if found != null:
			return found
	var loop: MainLoop = Engine.get_main_loop()
	if loop is SceneTree:
		var rt: Window = (loop as SceneTree).root
		if rt != null:
			return rt.get_node_or_null(node_name)
	return null
