class_name FreeRoamDirector
extends Node

## Module 2: Autonomous Room Exploration State Machine for 《给明天留一份》 v10.0.
## Manages per-scene hotspot inspection tiers (0 -> 1 -> 2 -> 3), unlocks optional
## micro-memories and dynamic memory callbacks, tracks inspected count vs min_inspected
## to gently unlock the "ready to move on" doorway (never rushing the player),
## coordinates diegetic drawers, enforces
## irreversible family_boundary_locked filtering, and keeps _process(false) when idle.

enum RoamState {
	STORY_BEAT = 0,
	FREE_ROAM = 1,
	PHONE_OPEN = 2,
	RADIO_OPEN = 3,
	WORKBENCH_3D = 4,
	JOURNAL_OPEN = 5,
	MAP_OPEN = 6,
	EPILOGUE_OPEN = 7,
}

signal roam_entered(scene_id: StringName, scene_summary: Dictionary)
signal hotspot_inspected(scene_id: StringName, hotspot_id: StringName, tier: int, payload: Dictionary)
signal whisper_requested(text: String, inner_thought: String, source_id: StringName, duration_sec: float)
signal drawer_requested(drawer_id: StringName, context: Dictionary)
signal advance_ready_changed(scene_id: StringName, is_ready: bool, inspected_count: int, min_inspected: int)
signal advance_requested(scene_id: StringName, summary: Dictionary)
signal state_changed(previous_state: RoamState, new_state: RoamState)
signal micro_memory_unlocked(memory_id: StringName, payload: Dictionary)
signal callback_triggered(callback_id: StringName, payload: Dictionary)
signal hotspot_choice_resolved(scene_id: StringName, hotspot_id: StringName, choice_id: StringName, result: Dictionary)
signal ritual_started(scene_id: StringName, ritual_id: StringName, ritual_summary: Dictionary)
signal ritual_step_completed(scene_id: StringName, ritual_id: StringName, step_index: int, total_steps: int, step_payload: Dictionary)
signal ritual_completed(scene_id: StringName, ritual_id: StringName, summary: Dictionary)
signal ritual_cancelled(scene_id: StringName, ritual_id: StringName, step_index: int)
signal linger_thought_surfaced(scene_id: StringName, thought_id: StringName, payload: Dictionary)

const MIN_INSPECTION_TIER: int = 0
const MAX_INSPECTION_TIER: int = 3
const DEFAULT_MIN_INSPECTED: int = 2
const DEFAULT_WHISPER_DURATION_SEC: float = 3.8
const REDUCED_MOTION_WHISPER_DURATION_SEC: float = 4.6
const MIN_FONT_SCALE: float = 1.0
const MAX_FONT_SCALE: float = 1.35
const INTERACTIONS_DATA_DIR: String = "res://data/v10/interactions"
const LINGER_DATA_DIR: String = "res://data/v10/linger"

const DRAWER_PHONE: StringName = &"phone"
const DRAWER_RADIO: StringName = &"radio"
const DRAWER_WORKBENCH_3D: StringName = &"workbench_3d"
const DRAWER_JOURNAL: StringName = &"journal"
const DRAWER_MAP: StringName = &"map"
const DRAWER_EPILOGUE: StringName = &"epilogue"

const TIER_KEYS: PackedStringArray = [
	"tier_1_first_look",
	"tier_2_linger_memory",
	"tier_3_warm_afterglow",
]

var _state: RoamState = RoamState.STORY_BEAT
var _current_scene_id: StringName = &""
var _current_route_id: StringName = &""
var _current_act: int = 0

var _content_provider: Object = null
var _scenes: Dictionary[StringName, Dictionary] = {}
var _hotspot_tiers_by_scene: Dictionary[StringName, Dictionary] = {}
var _advance_ready_by_scene: Dictionary[StringName, bool] = {}

var _unlocked_memories: Dictionary[StringName, Dictionary] = {}
var _unlocked_memory_order: Array[StringName] = []
var _story_flags: Dictionary[StringName, bool] = {}
var _resolved_choices: Dictionary[StringName, StringName] = {}

var _registered_callbacks: Array[Dictionary] = []
var _triggered_callback_ids: Dictionary[StringName, bool] = {}
var _triggered_callbacks: Array[Dictionary] = []

## Multi-step domestic ritual runner state (interactions/scene_*_rituals.json).
var _rituals_by_scene: Dictionary[StringName, Array] = {}
var _completed_rituals: Dictionary[StringName, bool] = {}
var _active_ritual_scene_id: StringName = &""
var _active_ritual_id: StringName = &""
var _active_ritual_step_index: int = -1

## Peaceful linger thought cycling state (linger/linger_scene_*.json).
var _linger_thoughts_by_scene: Dictionary[StringName, Array] = {}
var _linger_elapsed_sec: float = 0.0
var _linger_cycle_index: int = 0
var _linger_loop_count: int = 0
var _linger_auto_tick: bool = false

var _reduced_motion: bool = false
var _tap_replace_drag: bool = false
var _font_scale: float = 1.0
var _family_boundary_locked: bool = false

var _whisper_remaining_sec: float = 0.0
var _shutting_down: bool = false


func _init() -> void:
	set_process(false)
	set_physics_process(false)


func _ready() -> void:
	set_process(false)
	set_physics_process(false)


func _exit_tree() -> void:
	prepare_shutdown()


func _process(delta: float) -> void:
	if _shutting_down:
		set_process(false)
		return
	var need_whisper: bool = _whisper_remaining_sec > 0.0
	var need_linger: bool = _can_auto_tick_linger()
	if not need_whisper and not need_linger:
		set_process(false)
		return
	if need_whisper:
		step_timers(delta)
	if need_linger:
		step_linger(delta)


## Deterministic timer step (used by _process when active and directly by headless tests).
func step_timers(delta_sec: float) -> void:
	if _whisper_remaining_sec <= 0.0:
		_update_process_gate()
		return
	if delta_sec < 0.0:
		return
	_whisper_remaining_sec -= delta_sec
	if _whisper_remaining_sec <= 0.0:
		_whisper_remaining_sec = 0.0
	_update_process_gate()


## Starts an optional bounded whisper display timer; auto-gates _process(false) on expiry.
func begin_whisper_window(duration_sec: float) -> void:
	if _shutting_down or duration_sec <= 0.0:
		_whisper_remaining_sec = 0.0
		_update_process_gate()
		return
	_whisper_remaining_sec = duration_sec
	_update_process_gate()


func is_whisper_window_active() -> bool:
	return _whisper_remaining_sec > 0.0


## Optional hook to an external registry (e.g. V10ContentRegistry) without hard coupling.
func set_content_provider(provider: Object) -> void:
	_content_provider = provider


func apply_settings_snapshot(snapshot: Dictionary) -> void:
	if snapshot.has("reduced_motion"):
		_reduced_motion = bool(snapshot.get("reduced_motion", false))
	if snapshot.has("tap_replace_drag"):
		_tap_replace_drag = bool(snapshot.get("tap_replace_drag", false))
	if snapshot.has("font_scale"):
		var raw_scale: float = float(snapshot.get("font_scale", 1.0))
		if is_nan(raw_scale) or is_inf(raw_scale):
			raw_scale = 1.0
		_font_scale = clampf(raw_scale, MIN_FONT_SCALE, MAX_FONT_SCALE)
	if bool(snapshot.get("family_boundary_locked", false)):
		lock_family_boundary()


func set_route_context(route_id: StringName, current_act: int = 0) -> void:
	_current_route_id = route_id
	_current_act = maxi(0, current_act)


## Irreversible ethical boundary lock: once locked, cannot be unlocked.
func lock_family_boundary() -> void:
	_family_boundary_locked = true


func set_family_boundary_locked(locked: bool) -> void:
	if locked:
		_family_boundary_locked = true


func is_family_boundary_locked() -> bool:
	return _family_boundary_locked


func is_reduced_motion() -> bool:
	return _reduced_motion


func is_tap_replace_drag() -> bool:
	return _tap_replace_drag


func get_font_scale() -> float:
	return _font_scale


func get_state() -> RoamState:
	return _state


func get_state_name() -> StringName:
	match _state:
		RoamState.STORY_BEAT:
			return &"STORY_BEAT"
		RoamState.FREE_ROAM:
			return &"FREE_ROAM"
		RoamState.PHONE_OPEN:
			return &"PHONE_OPEN"
		RoamState.RADIO_OPEN:
			return &"RADIO_OPEN"
		RoamState.WORKBENCH_3D:
			return &"WORKBENCH_3D"
		RoamState.JOURNAL_OPEN:
			return &"JOURNAL_OPEN"
		RoamState.MAP_OPEN:
			return &"MAP_OPEN"
		RoamState.EPILOGUE_OPEN:
			return &"EPILOGUE_OPEN"
	return &"STORY_BEAT"


func get_current_scene_id() -> StringName:
	return _current_scene_id


func is_in_free_roam() -> bool:
	return _state == RoamState.FREE_ROAM


func is_drawer_open() -> bool:
	return _state != RoamState.STORY_BEAT and _state != RoamState.FREE_ROAM


## Registers a pkson.v10.free_roam_scene.v1 dictionary and initializes per-hotspot tiers.
func register_scene(scene_data: Dictionary) -> StringName:
	var raw_id: String = _dict_str(scene_data, "scene_id", "")
	if raw_id.is_empty():
		return &""
	var scene_id: StringName = StringName(raw_id)
	_scenes[scene_id] = scene_data.duplicate(true)
	_ensure_scene_progress_initialized(scene_id)
	return scene_id


func has_scene(scene_id: StringName) -> bool:
	return _scenes.has(scene_id)


## Registers callback definitions from pkson.v10.memory_callbacks.v1 dict or array.
func set_route_callbacks(callbacks: Array[Dictionary]) -> void:
	_registered_callbacks = callbacks


func set_story_flag(flag_id: StringName) -> void:
	if flag_id == &"":
		return
	if flag_id == &"family_boundary_locked":
		lock_family_boundary()
	_story_flags[flag_id] = true
	if _current_scene_id != &"":
		_evaluate_callbacks(_current_scene_id, &"", &"", 0)


func has_story_flag(flag_id: StringName) -> bool:
	if flag_id == &"family_boundary_locked" and _family_boundary_locked:
		return true
	return bool(_story_flags.get(flag_id, false))


## Transitions back to cinema STORY_BEAT and guarantees idle _process(false).
func enter_story_beat() -> void:
	if is_ritual_active():
		cancel_active_ritual()
	_whisper_remaining_sec = 0.0
	_transition_state(RoamState.STORY_BEAT)
	_update_process_gate()


## Enters autonomous FREE_ROAM for the target scene. Keeps _process(false) while idle.
func enter_free_roam(scene_id: StringName, scene_data: Dictionary = {}) -> bool:
	if _shutting_down:
		return false
	var target_id: StringName = scene_id
	if not scene_data.is_empty():
		var registered_id: StringName = register_scene(scene_data)
		if target_id == &"":
			target_id = registered_id
		elif registered_id == &"":
			var copy_data: Dictionary = scene_data.duplicate(true)
			copy_data["scene_id"] = String(target_id)
			register_scene(copy_data)
	elif target_id != &"" and not _scenes.has(target_id):
		_try_fetch_scene_from_provider(target_id)

	if target_id == &"":
		return false

	if not _scenes.has(target_id):
		_scenes[target_id] = {
			"schema": "pkson.v10.free_roam_scene.v1",
			"scene_id": String(target_id),
			"display_title": String(target_id),
			"entry_whisper": "",
			"guidance_breadcrumb": "",
			"advance_doorway": {
				"label": "继续",
				"min_inspected": DEFAULT_MIN_INSPECTED,
				"ready_whisper": "",
			},
			"hotspots": [],
		}
	if is_ritual_active() and _active_ritual_scene_id != target_id:
		cancel_active_ritual()
	_ensure_scene_progress_initialized(target_id)
	if not _rituals_by_scene.has(target_id):
		load_rituals_for_scene(target_id)
	if not _linger_thoughts_by_scene.has(target_id):
		load_linger_thoughts_for_scene(target_id)
	if _current_scene_id != target_id:
		_linger_elapsed_sec = 0.0
		_linger_cycle_index = 0
		_linger_loop_count = 0
	_current_scene_id = target_id
	_whisper_remaining_sec = 0.0
	_transition_state(RoamState.FREE_ROAM)
	_update_process_gate()

	var summary: Dictionary = get_scene_summary(target_id)
	roam_entered.emit(target_id, summary)

	var scene_dict: Dictionary = _scenes[target_id]
	var entry_whisper: String = _dict_str(scene_dict, "entry_whisper", "")
	if not entry_whisper.is_empty():
		whisper_requested.emit(entry_whisper, "", target_id, _default_whisper_duration())

	_refresh_advance_ready(target_id, false)
	return true


## Opens a drawer in the director and requests its presentation.
func open_drawer(drawer_id: StringName, context: Dictionary = {}) -> bool:
	var normalized: StringName = _normalize_drawer_id(drawer_id)
	if not enter_drawer(normalized):
		return false
	_request_drawer(normalized, context)
	return true


## Sets the exploration mode for an open drawer.
func enter_drawer(drawer_id: StringName) -> bool:
	if _shutting_down or _state == RoamState.STORY_BEAT:
		return false
	var target_state: RoamState = _drawer_to_state(drawer_id)
	if target_state == RoamState.STORY_BEAT:
		return false

	if is_ritual_active():
		cancel_active_ritual()
	_whisper_remaining_sec = 0.0
	_transition_state(target_state)
	_update_process_gate()
	return true


func _request_drawer(drawer_id: StringName, context: Dictionary) -> void:
	var enriched_context: Dictionary = context.duplicate(true)
	enriched_context["scene_id"] = String(_current_scene_id)
	enriched_context["drawer_id"] = String(drawer_id)
	enriched_context["family_boundary_locked"] = _family_boundary_locked
	enriched_context["reduced_motion"] = _reduced_motion
	enriched_context["tap_replace_drag"] = _tap_replace_drag
	enriched_context["font_scale"] = _font_scale
	drawer_requested.emit(drawer_id, enriched_context)


## Closes an open drawer and returns cleanly to FREE_ROAM.
func close_drawer() -> bool:
	if not is_drawer_open():
		return false
	_whisper_remaining_sec = 0.0
	_transition_state(RoamState.FREE_ROAM)
	_update_process_gate()
	return true


## Inspects a hotspot in the active FREE_ROAM scene, advancing its tier 0 -> 1 -> 2 -> 3.
## At tier 3, subsequent inspections linger gently at tier 3 without overflowing.
func inspect_hotspot(hotspot_id: StringName, open_associated_drawer: bool = true) -> Dictionary:
	if _shutting_down or _state != RoamState.FREE_ROAM or _current_scene_id == &"":
		return {"accepted": false, "reason": "not_in_free_roam"}

	var hotspot: Dictionary = _find_hotspot_dict(_current_scene_id, hotspot_id)
	if hotspot.is_empty():
		return {"accepted": false, "reason": "hotspot_not_found"}

	var resolved_hotspot: Dictionary = _resolve_boundary_hotspot(hotspot)
	var progress_map: Dictionary = _ensure_scene_progress_initialized(_current_scene_id)
	var prev_tier: int = clampi(int(progress_map.get(hotspot_id, MIN_INSPECTION_TIER)), MIN_INSPECTION_TIER, MAX_INSPECTION_TIER)
	var next_tier: int = clampi(prev_tier + 1, 1, MAX_INSPECTION_TIER)
	var tier_advanced: bool = next_tier > prev_tier
	progress_map[hotspot_id] = next_tier

	var tier_data: Dictionary = _extract_tier_data(resolved_hotspot, next_tier)
	var subtitle: String = _dict_str(tier_data, "subtitle", _dict_str(resolved_hotspot, "hover_whisper", ""))
	var inner_thought: String = _dict_str(tier_data, "inner_thought", _dict_str(tier_data, "thought_text", ""))
	var state_change: String = _dict_str(tier_data, "state_change", "")
	var raw_gesture: String = _dict_str(resolved_hotspot, "gesture", "TAP_TOUCH")
	var effective_gesture: String = _resolve_effective_gesture(raw_gesture)
	var canonical_prop_id: StringName = StringName(_dict_str(resolved_hotspot, "canonical_prop_id", String(hotspot_id)))
	var opens_drawer_str: String = _dict_str(resolved_hotspot, "opens_drawer", "")
	var opens_drawer_id: StringName = _normalize_drawer_id(StringName(opens_drawer_str))

	var payload: Dictionary = {
		"accepted": true,
		"scene_id": String(_current_scene_id),
		"hotspot_id": String(hotspot_id),
		"canonical_prop_id": String(canonical_prop_id),
		"label": _dict_str(resolved_hotspot, "label", ""),
		"previous_tier": prev_tier,
		"tier": next_tier,
		"tier_advanced": tier_advanced,
		"is_first_visit": prev_tier == 0,
		"max_tier_reached": next_tier >= MAX_INSPECTION_TIER,
		"subtitle": subtitle,
		"inner_thought": inner_thought,
		"state_change": state_change,
		"profile_signal": _as_dict(tier_data.get("profile_signal", {})).duplicate(true),
		"optional_choices": _as_array(tier_data.get("optional_choices", [])).duplicate(true),
		"raw_gesture": raw_gesture,
		"effective_gesture": effective_gesture,
		"sfx_id": _dict_str(resolved_hotspot, "sfx_id", ""),
		"glb_model_id": _dict_str(resolved_hotspot, "glb_model_id", ""),
		"opens_drawer": String(opens_drawer_id),
		"family_boundary_locked": _family_boundary_locked,
	}

	hotspot_inspected.emit(_current_scene_id, hotspot_id, next_tier, payload)

	if not subtitle.is_empty() or not inner_thought.is_empty():
		whisper_requested.emit(subtitle, inner_thought, hotspot_id, _default_whisper_duration())

	_maybe_unlock_tier_memory(_current_scene_id, hotspot_id, resolved_hotspot, tier_data, next_tier)
	_evaluate_callbacks(_current_scene_id, hotspot_id, canonical_prop_id, next_tier)
	_refresh_advance_ready(_current_scene_id, true)

	if open_associated_drawer and opens_drawer_id != &"":
		var drawer_ctx: Dictionary = {
			"source_hotspot_id": String(hotspot_id),
			"canonical_prop_id": String(canonical_prop_id),
			"glb_model_id": _dict_str(resolved_hotspot, "glb_model_id", ""),
			"tier": next_tier,
		}
		_request_drawer(opens_drawer_id, drawer_ctx)

	return payload


## Returns boundary-safe hover preview metadata without advancing inspection tier.
func preview_hotspot_hover(hotspot_id: StringName) -> Dictionary:
	if _current_scene_id == &"":
		return {}
	var hotspot: Dictionary = _find_hotspot_dict(_current_scene_id, hotspot_id)
	if hotspot.is_empty():
		return {}
	var resolved: Dictionary = _resolve_boundary_hotspot(hotspot)
	var tier: int = get_hotspot_tier(hotspot_id, _current_scene_id)
	var raw_gesture: String = _dict_str(resolved, "gesture", "TAP_TOUCH")
	return {
		"scene_id": String(_current_scene_id),
		"hotspot_id": String(hotspot_id),
		"label": _dict_str(resolved, "label", ""),
		"hover_whisper": _dict_str(resolved, "hover_whisper", ""),
		"tier": tier,
		"inspected": tier > 0,
		"anchor_norm": _as_array(resolved.get("anchor_norm", [0.5, 0.5])).duplicate(),
		"raw_gesture": raw_gesture,
		"effective_gesture": _resolve_effective_gesture(raw_gesture),
		"opens_drawer": String(_normalize_drawer_id(StringName(_dict_str(resolved, "opens_drawer", "")))),
		"glb_model_id": _dict_str(resolved, "glb_model_id", ""),
	}


## Resolves an optional choice presented by a hotspot tier (unlocks keepsakes/flags).
func resolve_hotspot_choice(hotspot_id: StringName, choice_id: StringName) -> Dictionary:
	if _shutting_down or _current_scene_id == &"" or choice_id == &"":
		return {"accepted": false, "reason": "invalid_context"}
	var hotspot: Dictionary = _find_hotspot_dict(_current_scene_id, hotspot_id)
	if hotspot.is_empty():
		return {"accepted": false, "reason": "hotspot_not_found"}

	var resolved_hotspot: Dictionary = _resolve_boundary_hotspot(hotspot)
	var current_tier: int = maxi(1, get_hotspot_tier(hotspot_id, _current_scene_id))
	var matched_choice: Dictionary = _find_choice_in_hotspot(resolved_hotspot, current_tier, choice_id)
	if matched_choice.is_empty():
		return {"accepted": false, "reason": "choice_not_found"}

	var composite_key: StringName = StringName("%s:%s" % [String(_current_scene_id), String(hotspot_id)])
	_resolved_choices[composite_key] = choice_id

	var response_text: String = _dict_str(
		matched_choice,
		"response_subtitle",
		_dict_str(
			matched_choice,
			"response",
			_dict_str(matched_choice, "response_line", _dict_str(matched_choice, "subtitle", ""))
		)
	)
	var inner_thought: String = _dict_str(
		matched_choice,
		"response_thought",
		_dict_str(matched_choice, "inner_thought", _dict_str(matched_choice, "thought_text", ""))
	)
	var state_change: String = _dict_str(matched_choice, "state_change", "")

	var flag_str: String = _dict_str(matched_choice, "sets_flag", _dict_str(matched_choice, "flag", ""))
	if not flag_str.is_empty():
		set_story_flag(StringName(flag_str))

	var keepsake_str: String = _dict_str(
		matched_choice,
		"keepsake_id",
		_dict_str(matched_choice, "unlocks_keepsake", _dict_str(matched_choice, "memory_id", ""))
	)
	if not keepsake_str.is_empty():
		unlock_micro_memory(
			StringName(keepsake_str),
			{
				"source": "hotspot_choice",
				"scene_id": String(_current_scene_id),
				"hotspot_id": String(hotspot_id),
				"choice_id": String(choice_id),
				"label": _dict_str(matched_choice, "label", _dict_str(matched_choice, "text", "")),
				"response": response_text,
			}
		)

	if not response_text.is_empty() or not inner_thought.is_empty():
		whisper_requested.emit(response_text, inner_thought, hotspot_id, _default_whisper_duration())

	var result: Dictionary = {
		"accepted": true,
		"scene_id": String(_current_scene_id),
		"hotspot_id": String(hotspot_id),
		"choice_id": String(choice_id),
		"response": response_text,
		"inner_thought": inner_thought,
		"state_change": state_change,
		"sets_flag": flag_str,
		"keepsake_id": keepsake_str,
	}
	hotspot_choice_resolved.emit(_current_scene_id, hotspot_id, choice_id, result)
	return result


## Player-initiated doorway advance. Never auto-triggered: player may linger forever.
func request_advance(force: bool = false) -> bool:
	if _shutting_down or _current_scene_id == &"":
		return false
	if _state != RoamState.FREE_ROAM and not force:
		return false
	var ready: bool = is_advance_ready(_current_scene_id)
	if not ready and not force:
		var scene_dict: Dictionary = _scenes.get(_current_scene_id, {})
		var breadcrumb: String = _dict_str(scene_dict, "guidance_breadcrumb", "")
		if not breadcrumb.is_empty():
			whisper_requested.emit(breadcrumb, "", _current_scene_id, _default_whisper_duration())
		return false

	var departing_scene: StringName = _current_scene_id
	var summary: Dictionary = get_scene_summary(departing_scene)
	summary["forced"] = force
	_whisper_remaining_sec = 0.0
	set_process(false)
	_transition_state(RoamState.STORY_BEAT)
	advance_requested.emit(departing_scene, summary)
	return true


func get_hotspot_tier(hotspot_id: StringName, scene_id: StringName = &"") -> int:
	var target_scene: StringName = _resolve_scene_id(scene_id)
	if target_scene == &"" or not _hotspot_tiers_by_scene.has(target_scene):
		return MIN_INSPECTION_TIER
	var progress_map: Dictionary = _as_dict(_hotspot_tiers_by_scene[target_scene])
	return clampi(int(progress_map.get(hotspot_id, MIN_INSPECTION_TIER)), MIN_INSPECTION_TIER, MAX_INSPECTION_TIER)


func get_hotspot_tiers_for_scene(scene_id: StringName = &"") -> Dictionary:
	var target_scene: StringName = _resolve_scene_id(scene_id)
	if target_scene == &"" or not _hotspot_tiers_by_scene.has(target_scene):
		return {}
	return _as_dict(_hotspot_tiers_by_scene[target_scene]).duplicate(true)


## Returns boundary-safe hotspot descriptors with live tier and accessibility metadata.
func get_scene_hotspots(scene_id: StringName = &"") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var target_scene: StringName = _resolve_scene_id(scene_id)
	if target_scene == &"" or not _scenes.has(target_scene):
		return out
	var scene_dict: Dictionary = _scenes[target_scene]
	var raw_list: Array = _as_array(scene_dict.get("hotspots", []))
	for item: Variant in raw_list:
		if not (item is Dictionary):
			continue
		var hs: Dictionary = _resolve_boundary_hotspot(_as_dict(item))
		var hid_str: String = _dict_str(hs, "hotspot_id", "")
		if hid_str.is_empty():
			continue
		var hid: StringName = StringName(hid_str)
		var tier: int = get_hotspot_tier(hid, target_scene)
		var raw_gesture: String = _dict_str(hs, "gesture", "TAP_TOUCH")
		out.append({
			"hotspot_id": hid_str,
			"canonical_prop_id": _dict_str(hs, "canonical_prop_id", hid_str),
			"label": _dict_str(hs, "label", ""),
			"hover_whisper": _dict_str(hs, "hover_whisper", ""),
			"anchor_norm": _as_array(hs.get("anchor_norm", [0.5, 0.5])).duplicate(),
			"tier": tier,
			"inspected": tier > 0,
			"raw_gesture": raw_gesture,
			"effective_gesture": _resolve_effective_gesture(raw_gesture),
			"opens_drawer": String(_normalize_drawer_id(StringName(_dict_str(hs, "opens_drawer", "")))),
			"glb_model_id": _dict_str(hs, "glb_model_id", ""),
			"sfx_id": _dict_str(hs, "sfx_id", ""),
		})
	return out


func get_inspected_count(scene_id: StringName = &"") -> int:
	var target_scene: StringName = _resolve_scene_id(scene_id)
	if target_scene == &"" or not _hotspot_tiers_by_scene.has(target_scene):
		return 0
	var progress_map: Dictionary = _as_dict(_hotspot_tiers_by_scene[target_scene])
	var count: int = 0
	for raw_key: Variant in progress_map.keys():
		if int(progress_map.get(raw_key, 0)) >= 1:
			count += 1
	return count


func get_min_inspected(scene_id: StringName = &"") -> int:
	var target_scene: StringName = _resolve_scene_id(scene_id)
	if target_scene == &"" or not _scenes.has(target_scene):
		return DEFAULT_MIN_INSPECTED
	var doorway: Dictionary = get_advance_doorway(target_scene)
	return maxi(0, int(doorway.get("min_inspected", DEFAULT_MIN_INSPECTED)))


func is_advance_ready(scene_id: StringName = &"") -> bool:
	var target_scene: StringName = _resolve_scene_id(scene_id)
	if target_scene == &"":
		return false
	return get_inspected_count(target_scene) >= get_min_inspected(target_scene)


func get_advance_doorway(scene_id: StringName = &"") -> Dictionary:
	var target_scene: StringName = _resolve_scene_id(scene_id)
	if target_scene == &"" or not _scenes.has(target_scene):
		return {
			"label": "继续",
			"min_inspected": DEFAULT_MIN_INSPECTED,
			"ready_whisper": "",
		}
	var scene_dict: Dictionary = _scenes[target_scene]
	var doorway: Dictionary = _as_dict(scene_dict.get("advance_doorway", {}))
	return {
		"label": _dict_str(doorway, "label", "继续"),
		"min_inspected": maxi(0, int(doorway.get("min_inspected", DEFAULT_MIN_INSPECTED))),
		"ready_whisper": _dict_str(doorway, "ready_whisper", ""),
	}


func get_scene_summary(scene_id: StringName = &"") -> Dictionary:
	var target_scene: StringName = _resolve_scene_id(scene_id)
	var scene_dict: Dictionary = _scenes.get(target_scene, {})
	var hotspots: Array = _as_array(scene_dict.get("hotspots", []))
	var inspected: int = get_inspected_count(target_scene)
	var min_req: int = get_min_inspected(target_scene)
	var doorway: Dictionary = get_advance_doorway(target_scene)
	return {
		"scene_id": String(target_scene),
		"display_title": _dict_str(scene_dict, "display_title", String(target_scene)),
		"ambient_mood": _dict_str(scene_dict, "ambient_mood", ""),
		"guidance_breadcrumb": _dict_str(scene_dict, "guidance_breadcrumb", ""),
		"total_hotspots": hotspots.size(),
		"inspected_count": inspected,
		"min_inspected": min_req,
		"advance_ready": inspected >= min_req,
		"advance_doorway": doorway,
		"state": String(get_state_name()),
		"unlocked_memory_count": _unlocked_memory_order.size(),
		"triggered_callback_count": _triggered_callbacks.size(),
	}


func unlock_micro_memory(memory_id: StringName, payload: Dictionary = {}) -> bool:
	if memory_id == &"" or _unlocked_memories.has(memory_id):
		return false
	var record: Dictionary = payload.duplicate(true)
	record["memory_id"] = String(memory_id)
	_unlocked_memories[memory_id] = record
	_unlocked_memory_order.append(memory_id)
	micro_memory_unlocked.emit(memory_id, record)
	return true


func has_micro_memory(memory_id: StringName) -> bool:
	return _unlocked_memories.has(memory_id)


func get_unlocked_memories() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for mem_id: StringName in _unlocked_memory_order:
		if _unlocked_memories.has(mem_id):
			out.append(_unlocked_memories[mem_id].duplicate(true))
	return out


func get_triggered_callbacks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for cb: Dictionary in _triggered_callbacks:
		out.append(cb.duplicate(true))
	return out


func export_state_snapshot() -> Dictionary:
	var tiers_out: Dictionary = {}
	for scene_id: StringName in _hotspot_tiers_by_scene.keys():
		var scene_tiers: Dictionary = _as_dict(_hotspot_tiers_by_scene[scene_id])
		var str_map: Dictionary = {}
		for hid: Variant in scene_tiers.keys():
			str_map[String(hid)] = int(scene_tiers.get(hid, 0))
		tiers_out[String(scene_id)] = str_map

	var flags_out: Array[String] = []
	for flag_id: StringName in _story_flags.keys():
		if bool(_story_flags.get(flag_id, false)):
			flags_out.append(String(flag_id))

	var choices_out: Dictionary = {}
	for key: StringName in _resolved_choices.keys():
		choices_out[String(key)] = String(_resolved_choices[key])

	var cb_ids_out: Array[String] = []
	for cb_id: StringName in _triggered_callback_ids.keys():
		cb_ids_out.append(String(cb_id))

	var completed_rituals_out: Array[String] = []
	for rit_id: StringName in _completed_rituals.keys():
		if bool(_completed_rituals.get(rit_id, false)):
			completed_rituals_out.append(String(rit_id))

	return {
		"schema": "pkson.v10.free_roam_state.v1",
		"state": int(_state),
		"current_scene_id": String(_current_scene_id),
		"current_route_id": String(_current_route_id),
		"current_act": _current_act,
		"family_boundary_locked": _family_boundary_locked,
		"hotspot_tiers_by_scene": tiers_out,
		"unlocked_memories": get_unlocked_memories(),
		"story_flags": flags_out,
		"resolved_choices": choices_out,
		"triggered_callback_ids": cb_ids_out,
		"completed_ritual_ids": completed_rituals_out,
		"linger_elapsed_sec": _linger_elapsed_sec,
		"linger_cycle_index": _linger_cycle_index,
		"linger_loop_count": _linger_loop_count,
	}


func import_state_snapshot(snapshot: Dictionary) -> void:
	if snapshot.is_empty():
		return
	if bool(snapshot.get("family_boundary_locked", false)):
		lock_family_boundary()

	var route_str: String = _dict_str(snapshot, "current_route_id", "")
	if not route_str.is_empty():
		_current_route_id = StringName(route_str)
	_current_act = maxi(0, int(snapshot.get("current_act", _current_act)))

	var tiers_in: Dictionary = _as_dict(snapshot.get("hotspot_tiers_by_scene", {}))
	for raw_scene: Variant in tiers_in.keys():
		var sid: StringName = StringName(str(raw_scene))
		var progress_map: Dictionary = _ensure_scene_progress_initialized(sid)
		var scene_tiers: Dictionary = _as_dict(tiers_in.get(raw_scene, {}))
		for raw_hid: Variant in scene_tiers.keys():
			var hid: StringName = StringName(str(raw_hid))
			progress_map[hid] = clampi(int(scene_tiers.get(raw_hid, 0)), MIN_INSPECTION_TIER, MAX_INSPECTION_TIER)
		_advance_ready_by_scene[sid] = is_advance_ready(sid)

	var memories_in: Array = _as_array(snapshot.get("unlocked_memories", []))
	for item: Variant in memories_in:
		if not (item is Dictionary):
			continue
		var mem: Dictionary = _as_dict(item)
		var mid: StringName = StringName(_dict_str(mem, "memory_id", ""))
		if mid != &"" and not _unlocked_memories.has(mid):
			_unlocked_memories[mid] = mem.duplicate(true)
			_unlocked_memory_order.append(mid)

	var flags_in: Array = _as_array(snapshot.get("story_flags", []))
	for raw_flag: Variant in flags_in:
		var fid: StringName = StringName(str(raw_flag))
		if fid != &"":
			if fid == &"family_boundary_locked":
				lock_family_boundary()
			_story_flags[fid] = true

	var choices_in: Dictionary = _as_dict(snapshot.get("resolved_choices", {}))
	for raw_ckey: Variant in choices_in.keys():
		_resolved_choices[StringName(str(raw_ckey))] = StringName(str(choices_in.get(raw_ckey, "")))

	var cb_ids_in: Array = _as_array(snapshot.get("triggered_callback_ids", []))
	for raw_cb: Variant in cb_ids_in:
		var cb_id: StringName = StringName(str(raw_cb))
		if cb_id != &"":
			_triggered_callback_ids[cb_id] = true

	var rituals_in: Array = _as_array(snapshot.get("completed_ritual_ids", []))
	for raw_rit: Variant in rituals_in:
		var rit_id: StringName = StringName(str(raw_rit))
		if rit_id != &"":
			_completed_rituals[rit_id] = true

	if snapshot.has("linger_elapsed_sec"):
		_linger_elapsed_sec = maxf(0.0, float(snapshot.get("linger_elapsed_sec", 0.0)))
	if snapshot.has("linger_cycle_index"):
		_linger_cycle_index = maxi(0, int(snapshot.get("linger_cycle_index", 0)))
	if snapshot.has("linger_loop_count"):
		_linger_loop_count = maxi(0, int(snapshot.get("linger_loop_count", 0)))


## ============================================================================
## Multi-Step Domestic Ritual Runner (interactions/scene_*_rituals.json)
## ============================================================================

## Registers a pkson.v10.domestic_rituals.v1 dictionary for its scene_id.
func register_scene_rituals(rituals_payload: Dictionary) -> int:
	var raw_sid: String = _dict_str(rituals_payload, "scene_id", "")
	if raw_sid.is_empty():
		return 0
	var sid: StringName = StringName(raw_sid)
	var raw_list: Array = _as_array(rituals_payload.get("rituals", []))
	var clean_list: Array = []
	for item: Variant in raw_list:
		if item is Dictionary:
			clean_list.append(_as_dict(item).duplicate(true))
	_rituals_by_scene[sid] = clean_list
	return clean_list.size()


## Loads domestic rituals for scene_id from content provider or res://data/v10/interactions/.
func load_rituals_for_scene(scene_id: StringName, force_reload: bool = false) -> int:
	if scene_id == &"":
		return 0
	if not force_reload and _rituals_by_scene.has(scene_id):
		return _as_array(_rituals_by_scene[scene_id]).size()

	# 1. Try optional V10ContentRegistry provider first.
	if _content_provider != null and is_instance_valid(_content_provider):
		var provider_methods: PackedStringArray = ["get_rituals_for_scene", "get_scene_rituals", "get_interactions_for_scene"]
		for mname: String in provider_methods:
			if not _content_provider.has_method(StringName(mname)):
				continue
			var fetched: Variant = _content_provider.call(StringName(mname), String(scene_id))
			if fetched is Dictionary:
				var fetched_dict: Dictionary = _as_dict(fetched)
				if not fetched_dict.is_empty():
					if _dict_str(fetched_dict, "scene_id", "").is_empty():
						fetched_dict = fetched_dict.duplicate(true)
						fetched_dict["scene_id"] = String(scene_id)
					return register_scene_rituals(fetched_dict)
			elif fetched is Array:
				var fetched_arr: Array = _as_array(fetched)
				if not fetched_arr.is_empty():
					return register_scene_rituals({"scene_id": String(scene_id), "rituals": fetched_arr})

	# 2. Direct disk lookup via scene_XX prefix, then fallback scan of INTERACTIONS_DATA_DIR.
	var prefix: String = _extract_scene_prefix(scene_id)
	if not prefix.is_empty():
		var direct_path: String = "%s/%s_rituals.json" % [INTERACTIONS_DATA_DIR, prefix]
		var direct_dict: Dictionary = _load_json_dict(direct_path)
		if not direct_dict.is_empty():
			if _dict_str(direct_dict, "scene_id", "").is_empty():
				direct_dict["scene_id"] = String(scene_id)
			var count: int = register_scene_rituals(direct_dict)
			if StringName(_dict_str(direct_dict, "scene_id", "")) != scene_id:
				_rituals_by_scene[scene_id] = _as_array(_rituals_by_scene.get(StringName(_dict_str(direct_dict, "scene_id", "")), [])).duplicate(true)
			return count

	var scanned: Dictionary = _scan_dir_for_scene_json(INTERACTIONS_DATA_DIR, "_rituals.json", scene_id)
	if not scanned.is_empty():
		return register_scene_rituals(scanned)
	_rituals_by_scene[scene_id] = []
	return 0


## Returns boundary-safe ritual summaries for a scene with live completion & active status.
func get_rituals_for_scene(scene_id: StringName = &"") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var target_scene: StringName = _resolve_scene_id(scene_id)
	if target_scene == &"":
		return out
	if not _rituals_by_scene.has(target_scene):
		load_rituals_for_scene(target_scene)
	var raw_list: Array = _as_array(_rituals_by_scene.get(target_scene, []))
	for item: Variant in raw_list:
		if not (item is Dictionary):
			continue
		var rit: Dictionary = _as_dict(item)
		if _family_boundary_locked and not bool(rit.get("boundary_safe", true)):
			continue
		var rit_id_str: String = _dict_str(rit, "ritual_id", "")
		if rit_id_str.is_empty():
			continue
		var rit_id: StringName = StringName(rit_id_str)
		var steps: Array[Dictionary] = _collect_safe_ritual_steps(rit)
		if steps.is_empty():
			continue
		var is_active_now: bool = (_active_ritual_id == rit_id and _active_ritual_scene_id == target_scene)
		out.append({
			"scene_id": String(target_scene),
			"ritual_id": rit_id_str,
			"title": _dict_str(rit, "title", rit_id_str),
			"target_id": _resolve_ritual_target_id(rit),
			"glb_model_id": _dict_str(rit, "glb_model_id", ""),
			"step_count": steps.size(),
			"completed": bool(_completed_rituals.get(rit_id, false)),
			"active": is_active_now,
			"current_step_index": _active_ritual_step_index if is_active_now else -1,
		})
	return out


## Finds the first boundary-safe ritual bound to a hotspot_id or canonical_prop_id.
func find_ritual_for_hotspot(
	hotspot_id: StringName,
	canonical_prop_id: StringName = &"",
	scene_id: StringName = &""
) -> Dictionary:
	var target_scene: StringName = _resolve_scene_id(scene_id)
	if target_scene == &"":
		return {}
	if not _rituals_by_scene.has(target_scene):
		load_rituals_for_scene(target_scene)
	var hs_str: String = String(hotspot_id)
	var prop_str: String = String(canonical_prop_id)
	var raw_list: Array = _as_array(_rituals_by_scene.get(target_scene, []))
	for item: Variant in raw_list:
		if not (item is Dictionary):
			continue
		var rit: Dictionary = _as_dict(item)
		if _family_boundary_locked and not bool(rit.get("boundary_safe", true)):
			continue
		var target_id: String = _resolve_ritual_target_id(rit)
		if target_id.is_empty():
			continue
		if target_id == hs_str or (not prop_str.is_empty() and target_id == prop_str):
			return rit.duplicate(true)
	return {}


func is_ritual_active() -> bool:
	return _active_ritual_id != &"" and _active_ritual_step_index >= 0


func is_ritual_completed(ritual_id: StringName) -> bool:
	return bool(_completed_rituals.get(ritual_id, false))


func get_completed_ritual_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for rit_id: StringName in _completed_rituals.keys():
		if bool(_completed_rituals.get(rit_id, false)):
			out.append(rit_id)
	return out


## Starts a multi-step domestic ritual in the current FREE_ROAM scene.
func start_ritual(ritual_id: StringName) -> Dictionary:
	if _shutting_down or _state != RoamState.FREE_ROAM or _current_scene_id == &"":
		return {"accepted": false, "reason": "not_in_free_roam"}
	if ritual_id == &"":
		return {"accepted": false, "reason": "empty_ritual_id"}
	if not _rituals_by_scene.has(_current_scene_id):
		load_rituals_for_scene(_current_scene_id)

	var rit: Dictionary = _find_ritual_dict(_current_scene_id, ritual_id)
	if rit.is_empty():
		return {"accepted": false, "reason": "ritual_not_found"}
	if _family_boundary_locked and not bool(rit.get("boundary_safe", true)):
		return {"accepted": false, "reason": "blocked_by_family_boundary"}

	var steps: Array[Dictionary] = _collect_safe_ritual_steps(rit)
	if steps.is_empty():
		return {"accepted": false, "reason": "no_safe_steps"}

	if is_ritual_active() and _active_ritual_id != ritual_id:
		cancel_active_ritual()

	_active_ritual_scene_id = _current_scene_id
	_active_ritual_id = ritual_id
	_active_ritual_step_index = 0
	_update_process_gate()

	var summary: Dictionary = get_active_ritual_state()
	summary["accepted"] = true
	ritual_started.emit(_current_scene_id, ritual_id, summary.duplicate(true))
	return summary


## Returns live state of the active domestic ritual (ideal for DiegeticGuidanceOverlay dots).
func get_active_ritual_state() -> Dictionary:
	if not is_ritual_active():
		return {
			"active": false,
			"scene_id": String(_current_scene_id),
			"ritual_id": "",
			"title": "",
			"step_index": -1,
			"total_steps": 0,
			"completed_steps": 0,
			"progress_ratio": 0.0,
			"current_step": {},
		}
	var rit: Dictionary = _find_ritual_dict(_active_ritual_scene_id, _active_ritual_id)
	var steps: Array[Dictionary] = _collect_safe_ritual_steps(rit)
	var total: int = steps.size()
	var idx: int = clampi(_active_ritual_step_index, 0, maxi(0, total - 1))
	var cur_step: Dictionary = _enrich_ritual_step(steps[idx], idx, total) if total > 0 else {}
	return {
		"active": true,
		"scene_id": String(_active_ritual_scene_id),
		"ritual_id": String(_active_ritual_id),
		"title": _dict_str(rit, "title", String(_active_ritual_id)),
		"target_id": _resolve_ritual_target_id(rit),
		"step_index": idx,
		"total_steps": total,
		"completed_steps": idx,
		"progress_ratio": float(idx) / float(maxi(1, total)),
		"current_step": cur_step,
	}


## Completes the current step of the active domestic ritual and advances or finishes it.
func advance_ritual_step(gesture_used: String = "") -> Dictionary:
	if _shutting_down or not is_ritual_active():
		return {"accepted": false, "reason": "no_active_ritual"}
	if _state != RoamState.FREE_ROAM:
		return {"accepted": false, "reason": "not_in_free_roam"}

	var scene_id: StringName = _active_ritual_scene_id
	var ritual_id: StringName = _active_ritual_id
	var rit: Dictionary = _find_ritual_dict(scene_id, ritual_id)
	var steps: Array[Dictionary] = _collect_safe_ritual_steps(rit)
	var total: int = steps.size()
	if total == 0 or _active_ritual_step_index < 0 or _active_ritual_step_index >= total:
		cancel_active_ritual()
		return {"accepted": false, "reason": "invalid_step_index"}

	var step_idx: int = _active_ritual_step_index
	var step_dict: Dictionary = _enrich_ritual_step(steps[step_idx], step_idx, total)
	if not gesture_used.is_empty():
		step_dict["gesture_used"] = gesture_used

	var subtitle: String = _dict_str(step_dict, "subtitle", "")
	var thought_text: String = _dict_str(step_dict, "thought_text", "")
	var step_id: StringName = StringName(_dict_str(step_dict, "step_id", "%s_s%d" % [String(ritual_id), step_idx]))

	ritual_step_completed.emit(scene_id, ritual_id, step_idx, total, step_dict.duplicate(true))
	if not subtitle.is_empty() or not thought_text.is_empty():
		whisper_requested.emit(subtitle, thought_text, step_id, _default_whisper_duration())

	var next_idx: int = step_idx + 1
	if next_idx >= total:
		_completed_rituals[ritual_id] = true
		_active_ritual_scene_id = &""
		_active_ritual_id = &""
		_active_ritual_step_index = -1
		_update_process_gate()

		var target_id: String = _resolve_ritual_target_id(rit)
		var mem_id: StringName = StringName("mem_ritual_%s" % String(ritual_id))
		unlock_micro_memory(
			mem_id,
			{
				"source": "domestic_ritual",
				"scene_id": String(scene_id),
				"ritual_id": String(ritual_id),
				"title": _dict_str(rit, "title", String(ritual_id)),
				"target_id": target_id,
				"subtitle": subtitle,
				"inner_thought": thought_text,
			}
		)
		if not target_id.is_empty():
			_evaluate_callbacks(scene_id, StringName(target_id), StringName(target_id), MAX_INSPECTION_TIER)

		var done_summary: Dictionary = {
			"accepted": true,
			"completed": true,
			"scene_id": String(scene_id),
			"ritual_id": String(ritual_id),
			"title": _dict_str(rit, "title", String(ritual_id)),
			"target_id": target_id,
			"completed_step_index": step_idx,
			"total_steps": total,
			"step_payload": step_dict,
			"memory_id": String(mem_id),
		}
		ritual_completed.emit(scene_id, ritual_id, done_summary.duplicate(true))
		return done_summary

	_active_ritual_step_index = next_idx
	var next_step: Dictionary = _enrich_ritual_step(steps[next_idx], next_idx, total)
	return {
		"accepted": true,
		"completed": false,
		"scene_id": String(scene_id),
		"ritual_id": String(ritual_id),
		"title": _dict_str(rit, "title", String(ritual_id)),
		"completed_step_index": step_idx,
		"step_index": next_idx,
		"total_steps": total,
		"step_payload": step_dict,
		"next_step": next_step,
	}


## Gently cancels an in-progress ritual without penalty and keeps the player in FREE_ROAM.
func cancel_active_ritual() -> bool:
	if not is_ritual_active():
		return false
	var scene_id: StringName = _active_ritual_scene_id
	var ritual_id: StringName = _active_ritual_id
	var step_idx: int = _active_ritual_step_index
	_active_ritual_scene_id = &""
	_active_ritual_id = &""
	_active_ritual_step_index = -1
	_update_process_gate()
	ritual_cancelled.emit(scene_id, ritual_id, step_idx)
	return true


## ============================================================================
## Peaceful Linger Thought Cycling (linger/linger_scene_*.json)
## ============================================================================

## Registers a pkson.v10.linger_thoughts.v1 dictionary for its scene_id.
func register_linger_thoughts(linger_payload: Dictionary) -> int:
	var raw_sid: String = _dict_str(linger_payload, "scene_id", "")
	if raw_sid.is_empty():
		return 0
	var sid: StringName = StringName(raw_sid)
	var raw_list: Array = _as_array(linger_payload.get("thoughts", []))
	var clean_list: Array = []
	for item: Variant in raw_list:
		if item is Dictionary:
			clean_list.append(_as_dict(item).duplicate(true))
	clean_list.sort_custom(_sort_linger_thoughts_by_time)
	_linger_thoughts_by_scene[sid] = clean_list
	return clean_list.size()


## Loads peaceful linger thoughts for scene_id from provider or res://data/v10/linger/.
func load_linger_thoughts_for_scene(scene_id: StringName, force_reload: bool = false) -> int:
	if scene_id == &"":
		return 0
	if not force_reload and _linger_thoughts_by_scene.has(scene_id):
		return _as_array(_linger_thoughts_by_scene[scene_id]).size()

	# 1. Try optional V10ContentRegistry provider first.
	if _content_provider != null and is_instance_valid(_content_provider):
		var provider_methods: PackedStringArray = ["get_linger_thoughts", "get_linger_for_scene", "get_linger_thoughts_for_scene"]
		for mname: String in provider_methods:
			if not _content_provider.has_method(StringName(mname)):
				continue
			var fetched: Variant = _content_provider.call(StringName(mname), String(scene_id))
			if fetched is Dictionary:
				var fetched_dict: Dictionary = _as_dict(fetched)
				if not fetched_dict.is_empty():
					if _dict_str(fetched_dict, "scene_id", "").is_empty():
						fetched_dict = fetched_dict.duplicate(true)
						fetched_dict["scene_id"] = String(scene_id)
					return register_linger_thoughts(fetched_dict)
			elif fetched is Array:
				var fetched_arr: Array = _as_array(fetched)
				if not fetched_arr.is_empty():
					return register_linger_thoughts({"scene_id": String(scene_id), "thoughts": fetched_arr})

	# 2. Direct disk lookup via linger_scene_XX.json, then fallback scan of LINGER_DATA_DIR.
	var prefix: String = _extract_scene_prefix(scene_id)
	if not prefix.is_empty():
		var direct_path: String = "%s/linger_%s.json" % [LINGER_DATA_DIR, prefix]
		var direct_dict: Dictionary = _load_json_dict(direct_path)
		if not direct_dict.is_empty():
			if _dict_str(direct_dict, "scene_id", "").is_empty():
				direct_dict["scene_id"] = String(scene_id)
			var count: int = register_linger_thoughts(direct_dict)
			if StringName(_dict_str(direct_dict, "scene_id", "")) != scene_id:
				_linger_thoughts_by_scene[scene_id] = _as_array(_linger_thoughts_by_scene.get(StringName(_dict_str(direct_dict, "scene_id", "")), [])).duplicate(true)
			return count

	var scanned: Dictionary = _scan_dir_for_scene_json(LINGER_DATA_DIR, ".json", scene_id)
	if not scanned.is_empty():
		return register_linger_thoughts(scanned)
	_linger_thoughts_by_scene[scene_id] = []
	return 0


## Returns boundary-safe linger thoughts for a scene in chronological trigger_after_sec order.
func get_linger_thoughts_for_scene(scene_id: StringName = &"") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var target_scene: StringName = _resolve_scene_id(scene_id)
	if target_scene == &"":
		return out
	if not _linger_thoughts_by_scene.has(target_scene):
		load_linger_thoughts_for_scene(target_scene)
	var raw_list: Array = _as_array(_linger_thoughts_by_scene.get(target_scene, []))
	for item: Variant in raw_list:
		if not (item is Dictionary):
			continue
		var thought: Dictionary = _as_dict(item)
		if _family_boundary_locked and not bool(thought.get("boundary_safe", true)):
			continue
		out.append(thought.duplicate(true))
	return out


func get_linger_elapsed_sec() -> float:
	return _linger_elapsed_sec


func get_linger_cycle_index() -> int:
	return _linger_cycle_index


func get_linger_loop_count() -> int:
	return _linger_loop_count


## Resets the linger cycle timer and cursor for peaceful exploration.
func reset_linger_cycle() -> void:
	_linger_elapsed_sec = 0.0
	_linger_cycle_index = 0
	_linger_loop_count = 0


## Opt-in auto-ticking for linger thoughts during idle FREE_ROAM (defaults to false so idle _process stays false).
func set_linger_auto_tick(enabled: bool) -> void:
	_linger_auto_tick = enabled
	_update_process_gate()


func is_linger_auto_tick_enabled() -> bool:
	return _linger_auto_tick


## Deterministically advances peaceful linger time in FREE_ROAM and surfaces the next due thought.
## Automatically wraps at end of list so players can linger calmly for as long as they wish.
func step_linger(delta_sec: float) -> Dictionary:
	if _shutting_down or _state != RoamState.FREE_ROAM or _current_scene_id == &"" or is_ritual_active():
		return {}
	if delta_sec < 0.0:
		return {}
	var thoughts: Array[Dictionary] = get_linger_thoughts_for_scene(_current_scene_id)
	if thoughts.is_empty():
		return {}

	_linger_elapsed_sec += delta_sec
	if _linger_cycle_index >= thoughts.size():
		_linger_cycle_index = 0
		_linger_elapsed_sec = 0.0
		_linger_loop_count += 1
		return {}

	var next_thought: Dictionary = thoughts[_linger_cycle_index]
	var threshold_sec: float = maxf(0.0, float(next_thought.get("trigger_after_sec", 0.0)))
	if _linger_elapsed_sec < threshold_sec:
		return {}

	return _emit_linger_thought(_current_scene_id, next_thought, thoughts.size())


## Immediately surfaces the next peaceful linger thought in sequence (wrapping at end).
func cycle_next_linger_thought() -> Dictionary:
	if _shutting_down or _state != RoamState.FREE_ROAM or _current_scene_id == &"" or is_ritual_active():
		return {}
	var thoughts: Array[Dictionary] = get_linger_thoughts_for_scene(_current_scene_id)
	if thoughts.is_empty():
		return {}
	if _linger_cycle_index >= thoughts.size():
		_linger_cycle_index = 0
		_linger_loop_count += 1
	var thought: Dictionary = thoughts[_linger_cycle_index]
	var threshold_sec: float = maxf(0.0, float(thought.get("trigger_after_sec", 0.0)))
	if _linger_elapsed_sec < threshold_sec:
		_linger_elapsed_sec = threshold_sec
	return _emit_linger_thought(_current_scene_id, thought, thoughts.size())


## Resets per-run exploration progress while preserving irreversible family_boundary_locked.
func reset_runtime() -> void:
	_whisper_remaining_sec = 0.0
	_active_ritual_scene_id = &""
	_active_ritual_id = &""
	_active_ritual_step_index = -1
	_completed_rituals.clear()
	_linger_elapsed_sec = 0.0
	_linger_cycle_index = 0
	_linger_loop_count = 0
	_linger_auto_tick = false
	set_process(false)
	_hotspot_tiers_by_scene.clear()
	_advance_ready_by_scene.clear()
	_unlocked_memories.clear()
	_unlocked_memory_order.clear()
	_story_flags.clear()
	_resolved_choices.clear()
	_triggered_callback_ids.clear()
	_triggered_callbacks.clear()
	_current_scene_id = &""
	_transition_state(RoamState.STORY_BEAT)
	for scene_id: StringName in _scenes.keys():
		_ensure_scene_progress_initialized(scene_id)


## Deterministic zero-leak teardown hook (safe to call multiple times).
func prepare_shutdown() -> void:
	if _shutting_down:
		return
	_shutting_down = true
	_whisper_remaining_sec = 0.0
	_linger_auto_tick = false
	_active_ritual_scene_id = &""
	_active_ritual_id = &""
	_active_ritual_step_index = -1
	set_process(false)
	set_physics_process(false)
	_content_provider = null
	_scenes.clear()
	_hotspot_tiers_by_scene.clear()
	_advance_ready_by_scene.clear()
	_unlocked_memories.clear()
	_unlocked_memory_order.clear()
	_story_flags.clear()
	_resolved_choices.clear()
	_registered_callbacks.clear()
	_triggered_callback_ids.clear()
	_triggered_callbacks.clear()
	_rituals_by_scene.clear()
	_completed_rituals.clear()
	_linger_thoughts_by_scene.clear()
	_linger_elapsed_sec = 0.0
	_linger_cycle_index = 0
	_linger_loop_count = 0
	_current_scene_id = &""
	_state = RoamState.STORY_BEAT


func _transition_state(next_state: RoamState) -> void:
	if _state == next_state:
		return
	var prev: RoamState = _state
	_state = next_state
	state_changed.emit(prev, next_state)


func _ensure_scene_progress_initialized(scene_id: StringName) -> Dictionary:
	if not _hotspot_tiers_by_scene.has(scene_id):
		var initial_map: Dictionary = {}
		if _scenes.has(scene_id):
			var hotspots: Array = _as_array(_scenes[scene_id].get("hotspots", []))
			for item: Variant in hotspots:
				if not (item is Dictionary):
					continue
				var hid_str: String = _dict_str(_as_dict(item), "hotspot_id", "")
				if not hid_str.is_empty():
					initial_map[StringName(hid_str)] = MIN_INSPECTION_TIER
		_hotspot_tiers_by_scene[scene_id] = initial_map
	return _as_dict(_hotspot_tiers_by_scene[scene_id])


func _try_fetch_scene_from_provider(scene_id: StringName) -> void:
	if _content_provider == null or not is_instance_valid(_content_provider):
		return
	if not _content_provider.has_method(&"get_free_roam_scene"):
		return
	var fetched: Variant = _content_provider.call(&"get_free_roam_scene", String(scene_id))
	if fetched is Dictionary:
		var fetched_dict: Dictionary = _as_dict(fetched)
		if not fetched_dict.is_empty():
			if _dict_str(fetched_dict, "scene_id", "").is_empty():
				fetched_dict = fetched_dict.duplicate(true)
				fetched_dict["scene_id"] = String(scene_id)
			register_scene(fetched_dict)


func _find_hotspot_dict(scene_id: StringName, hotspot_id: StringName) -> Dictionary:
	if not _scenes.has(scene_id):
		return {}
	var hotspots: Array = _as_array(_scenes[scene_id].get("hotspots", []))
	var target: String = String(hotspot_id)
	for item: Variant in hotspots:
		if not (item is Dictionary):
			continue
		var hs: Dictionary = _as_dict(item)
		if _dict_str(hs, "hotspot_id", "") == target:
			return hs
	return {}


func _resolve_boundary_hotspot(hotspot: Dictionary) -> Dictionary:
	if not _family_boundary_locked:
		return hotspot
	var boundary_safe: bool = bool(hotspot.get("boundary_safe", true))
	var alt_raw: Variant = hotspot.get("boundary_alt", null)
	if boundary_safe and not (alt_raw is Dictionary):
		return hotspot
	var merged: Dictionary = hotspot.duplicate(true)
	if alt_raw is Dictionary:
		var alt: Dictionary = _as_dict(alt_raw)
		for raw_key: Variant in alt.keys():
			merged[raw_key] = alt[raw_key]
		merged["boundary_safe"] = true
	return merged


func _extract_tier_data(hotspot: Dictionary, tier: int) -> Dictionary:
	var clamped_tier: int = clampi(tier, 1, MAX_INSPECTION_TIER)
	var raw_tiers: Variant = hotspot.get("tiers", null)
	if raw_tiers is Dictionary:
		var tiers_dict: Dictionary = _as_dict(raw_tiers)
		var named_key: String = TIER_KEYS[clamped_tier - 1]
		if tiers_dict.has(named_key) and tiers_dict[named_key] is Dictionary:
			return _as_dict(tiers_dict[named_key])
		var num_key: String = str(clamped_tier)
		if tiers_dict.has(num_key) and tiers_dict[num_key] is Dictionary:
			return _as_dict(tiers_dict[num_key])
		if tiers_dict.has(clamped_tier) and tiers_dict[clamped_tier] is Dictionary:
			return _as_dict(tiers_dict[clamped_tier])
	elif raw_tiers is Array:
		var tiers_arr: Array = _as_array(raw_tiers)
		var idx: int = clamped_tier - 1
		if idx >= 0 and idx < tiers_arr.size() and tiers_arr[idx] is Dictionary:
			return _as_dict(tiers_arr[idx])
	return {}


func _maybe_unlock_tier_memory(
	scene_id: StringName,
	hotspot_id: StringName,
	hotspot: Dictionary,
	tier_data: Dictionary,
	tier: int
) -> void:
	var explicit_mem: String = _dict_str(
		tier_data,
		"memory_id",
		_dict_str(tier_data, "unlock_memory_id", _dict_str(tier_data, "keepsake_id", ""))
	)
	if not explicit_mem.is_empty():
		unlock_micro_memory(
			StringName(explicit_mem),
			{
				"source": "hotspot_tier",
				"scene_id": String(scene_id),
				"hotspot_id": String(hotspot_id),
				"tier": tier,
				"label": _dict_str(hotspot, "label", ""),
				"subtitle": _dict_str(tier_data, "subtitle", ""),
				"inner_thought": _dict_str(tier_data, "inner_thought", ""),
			}
		)
	elif tier >= 2:
		var auto_mem_id: StringName = StringName("mem_%s_%s_t%d" % [String(scene_id), String(hotspot_id), tier])
		unlock_micro_memory(
			auto_mem_id,
			{
				"source": "hotspot_linger",
				"scene_id": String(scene_id),
				"hotspot_id": String(hotspot_id),
				"tier": tier,
				"label": _dict_str(hotspot, "label", ""),
				"subtitle": _dict_str(tier_data, "subtitle", ""),
				"inner_thought": _dict_str(tier_data, "inner_thought", ""),
			}
		)


func _evaluate_callbacks(
	scene_id: StringName,
	hotspot_id: StringName,
	canonical_prop_id: StringName,
	tier: int
) -> void:
	var candidates: Array[Dictionary] = []
	for cb: Dictionary in _registered_callbacks:
		candidates.append(cb)

	if (
		_content_provider != null
		and is_instance_valid(_content_provider)
		and _content_provider.has_method(&"get_callbacks_for")
		and canonical_prop_id != &""
	):
		var fetched: Variant = _content_provider.call(
			&"get_callbacks_for",
			String(_current_route_id),
			String(canonical_prop_id)
		)
		if fetched is Array:
			for item: Variant in _as_array(fetched):
				if item is Dictionary:
					candidates.append(_as_dict(item))

	var idx: int = 0
	for cb: Dictionary in candidates:
		idx += 1
		if _family_boundary_locked and not bool(cb.get("family_boundary_safe", true)):
			continue
		var target_scene_str: String = _dict_str(cb, "target_scene_id", "")
		if not target_scene_str.is_empty() and target_scene_str != String(scene_id):
			continue
		var after_act: int = _parse_act_order(cb.get("after_act", 0))
		if after_act > _current_act:
			continue
		var min_tier: int = int(cb.get("min_tier", 1))
		if tier > 0 and tier < min_tier:
			continue

		var trigger_prop: String = _dict_str(cb, "trigger_prop_id", "")
		var trigger_hs: String = _dict_str(cb, "trigger_hotspot_id", "")
		var trigger_flag: String = _dict_str(cb, "trigger_flag", "")

		var matched: bool = false
		if not trigger_prop.is_empty() and (
			trigger_prop == String(canonical_prop_id) or trigger_prop == String(hotspot_id)
		):
			matched = true
		elif not trigger_hs.is_empty() and trigger_hs == String(hotspot_id):
			matched = true
		elif not trigger_flag.is_empty() and has_story_flag(StringName(trigger_flag)):
			matched = true

		if not matched:
			continue

		var raw_cb_id: String = _dict_str(cb, "callback_id", _dict_str(cb, "id", ""))
		if raw_cb_id.is_empty():
			raw_cb_id = "cb_%s_%s_%d" % [String(scene_id), String(canonical_prop_id), idx]
		var cb_id: StringName = StringName(raw_cb_id)
		if _triggered_callback_ids.has(cb_id):
			continue

		_triggered_callback_ids[cb_id] = true
		var emitted: Dictionary = cb.duplicate(true)
		emitted["callback_id"] = String(cb_id)
		emitted["scene_id"] = String(scene_id)
		emitted["hotspot_id"] = String(hotspot_id)
		emitted["canonical_prop_id"] = String(canonical_prop_id)
		_triggered_callbacks.append(emitted)
		callback_triggered.emit(cb_id, emitted)


func _refresh_advance_ready(scene_id: StringName, emit_ready_whisper: bool) -> void:
	var inspected: int = get_inspected_count(scene_id)
	var min_req: int = get_min_inspected(scene_id)
	var now_ready: bool = inspected >= min_req
	var prev_ready: bool = bool(_advance_ready_by_scene.get(scene_id, false))
	if now_ready == prev_ready and _advance_ready_by_scene.has(scene_id):
		return
	_advance_ready_by_scene[scene_id] = now_ready
	advance_ready_changed.emit(scene_id, now_ready, inspected, min_req)
	if now_ready and not prev_ready and emit_ready_whisper:
		var doorway: Dictionary = get_advance_doorway(scene_id)
		var ready_whisper: String = _dict_str(doorway, "ready_whisper", "")
		if not ready_whisper.is_empty():
			whisper_requested.emit(ready_whisper, "", &"advance_doorway", _default_whisper_duration())


func _find_choice_in_hotspot(hotspot: Dictionary, current_tier: int, choice_id: StringName) -> Dictionary:
	var target: String = String(choice_id)
	var tier_order: Array[int] = [current_tier]
	for t: int in range(1, MAX_INSPECTION_TIER + 1):
		if t != current_tier:
			tier_order.append(t)
	for t: int in tier_order:
		var tier_data: Dictionary = _extract_tier_data(hotspot, t)
		var choices: Array = _as_array(tier_data.get("optional_choices", []))
		for item: Variant in choices:
			if not (item is Dictionary):
				continue
			var c: Dictionary = _as_dict(item)
			var cid: String = _dict_str(c, "choice_id", _dict_str(c, "id", _dict_str(c, "label", "")))
			if cid == target:
				return c
	return {}


func _resolve_effective_gesture(raw_gesture: String) -> String:
	if not _tap_replace_drag:
		return raw_gesture
	match raw_gesture:
		"WIPE", "PEEL", "POUR", "ROTATE_DIAL", "DRAG_WIPE", "DRAG_MOVE", "PEEL_DRAG":
			return "TAP_TOUCH"
		_:
			return raw_gesture


func _normalize_drawer_id(raw_id: StringName) -> StringName:
	var lowered: String = String(raw_id).strip_edges().to_lower()
	match lowered:
		"phone", "wechat", "wechat_phone":
			return DRAWER_PHONE
		"radio", "late_night_radio":
			return DRAWER_RADIO
		"workbench_3d", "workbench", "keepsake_3d":
			return DRAWER_WORKBENCH_3D
		"journal", "warm_journal":
			return DRAWER_JOURNAL
		"map", "scene_map":
			return DRAWER_MAP
		"epilogue", "epilogue_composer", "letter":
			return DRAWER_EPILOGUE
		_:
			return &""


func _drawer_to_state(drawer_id: StringName) -> RoamState:
	match drawer_id:
		DRAWER_PHONE:
			return RoamState.PHONE_OPEN
		DRAWER_RADIO:
			return RoamState.RADIO_OPEN
		DRAWER_WORKBENCH_3D:
			return RoamState.WORKBENCH_3D
		DRAWER_JOURNAL:
			return RoamState.JOURNAL_OPEN
		DRAWER_MAP:
			return RoamState.MAP_OPEN
		DRAWER_EPILOGUE:
			return RoamState.EPILOGUE_OPEN
		_:
			return RoamState.STORY_BEAT


func _parse_act_order(raw: Variant) -> int:
	if raw is int:
		return int(raw)
	if raw is float:
		return int(raw)
	var text: String = str(raw).strip_edges().to_lower()
	match text:
		"", "prologue", "0":
			return 0
		"act1", "act_1", "1":
			return 1
		"act2", "act_2", "2":
			return 2
		"act3", "act_3", "3":
			return 3
		"act4", "act_4", "4":
			return 4
		"epilogue", "5":
			return 5
		_:
			return int(text) if text.is_valid_int() else 0


func _resolve_scene_id(scene_id: StringName) -> StringName:
	return scene_id if scene_id != &"" else _current_scene_id


func _default_whisper_duration() -> float:
	return REDUCED_MOTION_WHISPER_DURATION_SEC if _reduced_motion else DEFAULT_WHISPER_DURATION_SEC


func _as_dict(raw: Variant) -> Dictionary:
	if raw is Dictionary:
		var result: Dictionary = raw
		return result
	return {}


func _as_array(raw: Variant) -> Array:
	if raw is Array:
		var result: Array = raw
		return result
	return []


func _dict_str(dict: Dictionary, key: String, fallback: String = "") -> String:
	if not dict.has(key):
		return fallback
	var raw: Variant = dict[key]
	if raw == null:
		return fallback
	return str(raw)


func _update_process_gate() -> void:
	if _shutting_down:
		set_process(false)
		return
	var should_run: bool = _whisper_remaining_sec > 0.0 or _can_auto_tick_linger()
	set_process(should_run)


func _can_auto_tick_linger() -> bool:
	return (
		not _shutting_down
		and _linger_auto_tick
		and _state == RoamState.FREE_ROAM
		and _current_scene_id != &""
		and not is_ritual_active()
	)


func _find_ritual_dict(scene_id: StringName, ritual_id: StringName) -> Dictionary:
	var target: String = String(ritual_id)
	var raw_list: Array = _as_array(_rituals_by_scene.get(scene_id, []))
	for item: Variant in raw_list:
		if not (item is Dictionary):
			continue
		var rit: Dictionary = _as_dict(item)
		if _dict_str(rit, "ritual_id", "") == target:
			return rit
	return {}


func _collect_safe_ritual_steps(rit: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var raw_steps: Array = _as_array(rit.get("steps", []))
	for item: Variant in raw_steps:
		if not (item is Dictionary):
			continue
		var step: Dictionary = _as_dict(item)
		if _family_boundary_locked and not bool(step.get("boundary_safe", true)):
			continue
		out.append(step.duplicate(true))
	return out


func _resolve_ritual_target_id(rit: Dictionary) -> String:
	var tid: String = _dict_str(rit, "hotspot_id", "")
	if tid.is_empty():
		tid = _dict_str(rit, "target_id", "")
	if tid.is_empty():
		tid = _dict_str(rit, "canonical_prop_id", "")
	return tid


func _enrich_ritual_step(step: Dictionary, step_idx: int, total_steps: int) -> Dictionary:
	var copy: Dictionary = step.duplicate(true)
	copy["step_index"] = step_idx
	copy["total_steps"] = total_steps
	var raw_gesture: String = _dict_str(copy, "gesture", "TAP_TOUCH")
	copy["effective_gesture"] = _resolve_effective_gesture(raw_gesture)
	return copy


func _emit_linger_thought(scene_id: StringName, thought: Dictionary, total_count: int) -> Dictionary:
	var tid_str: String = _dict_str(thought, "thought_id", "linger_%s_%d" % [String(scene_id), _linger_cycle_index])
	var tid: StringName = StringName(tid_str)
	var line: String = _dict_str(thought, "line_text", _dict_str(thought, "subtitle", ""))
	var inner: String = _dict_str(thought, "thought_text", _dict_str(thought, "inner_thought", ""))
	var payload: Dictionary = thought.duplicate(true)
	payload["scene_id"] = String(scene_id)
	payload["thought_id"] = tid_str
	payload["cycle_index"] = _linger_cycle_index
	payload["total_thoughts"] = total_count
	payload["loop_count"] = _linger_loop_count
	_linger_cycle_index += 1
	linger_thought_surfaced.emit(scene_id, tid, payload.duplicate(true))
	if not line.is_empty() or not inner.is_empty():
		whisper_requested.emit(line, inner, tid, _default_whisper_duration())
	return payload


func _sort_linger_thoughts_by_time(a: Variant, b: Variant) -> bool:
	var da: Dictionary = _as_dict(a)
	var db: Dictionary = _as_dict(b)
	return float(da.get("trigger_after_sec", 0.0)) < float(db.get("trigger_after_sec", 0.0))


func _extract_scene_prefix(scene_id: StringName) -> String:
	var raw: String = String(scene_id).strip_edges()
	var parts: PackedStringArray = raw.split("_")
	if parts.size() >= 2 and parts[0] == "scene":
		return "%s_%s" % [parts[0], parts[1]]
	return ""


func _load_json_dict(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {}
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return _as_dict(parsed)
	return {}


func _scan_dir_for_scene_json(dir_path: String, suffix: String, scene_id: StringName) -> Dictionary:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return {}
	var target: String = String(scene_id)
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and fname.ends_with(suffix):
			var data: Dictionary = _load_json_dict("%s/%s" % [dir_path, fname])
			if _dict_str(data, "scene_id", "") == target:
				dir.list_dir_end()
				return data
		fname = dir.get_next()
	dir.list_dir_end()
	return {}
