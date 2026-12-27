class_name AmbientMicroEvents
extends Node

## Module 10: Living-World Chinese Neighborhood Micro-Event Scheduler during FREE_ROAM.
## Gently triggers subtle, non-intrusive environmental moments every 18-35 seconds ONLY
## while the player is peacefully lingering in FREE_ROAM (NEVER during active dialogue,
## silence holds, modals/drawers, or pause).
##
## Guarantees:
## - Idle-gated set_process(false) / set_physics_process(false) whenever inactive or blocked.
## - Strict canonical AUD-4 9-bus routing (Ambience / SFX / UI only; ZERO players on Master).
## - _can_emit_hardware_audio() guard + clean prepare_shutdown() / _exit_tree() (0 leaks).
## - Irreversible family_boundary_locked filtering (zero family leaks once locked).
## - reduced_motion, font_scale (1.0x/1.2x/1.35x), tap_replace_drag, captions_enabled aware.
## - Every atmospheric whisper strictly <= 18 chars (grounded contemporary Chinese realism).

signal micro_event_triggered(event_data: Dictionary)
signal whisper_requested(whisper_text: String, duration_sec: float, category: StringName)
signal whisper_cleared()
signal wechat_unread_pinged(thread_id: StringName, whisper_text: String)
signal scheduler_state_changed(active: bool, reason: StringName)

const MIN_INTERVAL_SEC: float = 18.0
const MAX_INTERVAL_SEC: float = 35.0
const REDUCED_MOTION_MIN_INTERVAL_SEC: float = 24.0
const RESUME_BREATHING_SEC: float = 6.0
const MAX_WHISPER_CHARS: int = 18
const ELDER_WHISPER_CHARS: int = 16
const LARGE_FONT_THRESHOLD: float = 1.25
const DEFAULT_WHISPER_DURATION_SEC: float = 3.8
const RECENT_HISTORY_LIMIT: int = 4
const DEFAULT_RNG_SEED: int = 20261010

## Scene aliases mapping short/AUD-4 keys to canonical v10 scene_00..scene_09 IDs.
const SCENE_ALIASES: Dictionary[String, StringName] = {
	"scene_00": &"scene_00_title_warm_window",
	"scene_00_title_warm_window": &"scene_00_title_warm_window",
	"scene_01": &"scene_01_rain_commute_store",
	"scene_01_rain_commute_store": &"scene_01_rain_commute_store",
	"prologue_bus": &"scene_01_rain_commute_store",
	"convenience_store": &"scene_01_rain_commute_store",
	"scene_02": &"scene_02_apt_night_desk",
	"scene_02_apt_night_desk": &"scene_02_apt_night_desk",
	"scene_03": &"scene_03_hallway_outage_awning",
	"scene_03_hallway_outage_awning": &"scene_03_hallway_outage_awning",
	"hallway": &"scene_03_hallway_outage_awning",
	"awning": &"scene_03_hallway_outage_awning",
	"scene_04": &"scene_04_dusk_doorway_kitchen",
	"scene_04_dusk_doorway_kitchen": &"scene_04_dusk_doorway_kitchen",
	"dining_table": &"scene_04_dusk_doorway_kitchen",
	"scene_05": &"scene_05_morning_open_window",
	"scene_05_morning_open_window": &"scene_05_morning_open_window",
	"morning": &"scene_05_morning_open_window",
	"breakfast_street": &"scene_05_morning_open_window",
	"scene_06": &"scene_06_rainy_balcony_pothos",
	"scene_06_rainy_balcony_pothos": &"scene_06_rainy_balcony_pothos",
	"balcony": &"scene_06_rainy_balcony_pothos",
	"scene_07": &"scene_07_alley_parcel_bench",
	"scene_07_alley_parcel_bench": &"scene_07_alley_parcel_bench",
	"alley": &"scene_07_alley_parcel_bench",
	"parcel_bench": &"scene_07_alley_parcel_bench",
	"scene_08": &"scene_08_midnight_kitchen_corner",
	"scene_08_midnight_kitchen_corner": &"scene_08_midnight_kitchen_corner",
	"kitchen": &"scene_08_midnight_kitchen_corner",
	"scene_09": &"scene_09_keepsake_desk_workbench",
	"scene_09_keepsake_desk_workbench": &"scene_09_keepsake_desk_workbench",
	"workbench": &"scene_09_keepsake_desk_workbench",
}

const MODAL_DIRECTOR_MODES: Array[StringName] = [
	&"PHONE_OPEN",
	&"RADIO_OPEN",
	&"WORKBENCH_3D",
	&"JOURNAL_OPEN",
	&"PAUSE_OPEN",
]

const FAMILY_BLOCKED_TOKENS: PackedStringArray = [
	"home_voice_f",
	"home_voice_m",
	"family_group",
	"family_chat",
	"vo_p0_voice_home",
	"p0_voice_home",
]

## Scheduler gating state
var _current_scene_id: StringName = &"scene_02_apt_night_desk"
var _director_mode: StringName = &"STORY_BEAT"
var _free_roam_active: bool = false
var _dialogue_active: bool = false
var _silence_hold_active: bool = false
var _modal_open: bool = false
var _active_modals: Array[StringName] = []
var _paused: bool = false
var _scheduler_enabled: bool = true
var _shutting_down: bool = false
var _last_emitted_active: bool = false
var _last_emitted_reason: StringName = &"not_free_roam"

## Accessibility & boundary settings
var _reduced_motion: bool = false
var _font_scale: float = 1.0
var _captions_enabled: bool = true
var _tap_replace_drag: bool = false
var _family_boundary_locked: bool = false

## Timing & selection state
var _min_interval_sec: float = MIN_INTERVAL_SEC
var _max_interval_sec: float = MAX_INTERVAL_SEC
var _countdown_sec: float = 0.0
var _active_whisper_text: String = ""
var _whisper_remaining_sec: float = 0.0
var _elapsed_free_roam_sec: float = 0.0
var _triggered_count: int = 0
var _last_category: StringName = &""
var _recent_event_ids: Array[StringName] = []
var _last_event: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

## Event catalogs
var _builtin_catalog: Array[Dictionary] = []
var _custom_scene_events: Array[Dictionary] = []

## Audio players (ZERO players on Master; canonical AUD-4 buses only)
var _ambience_player: AudioStreamPlayer = null
var _sfx_player: AudioStreamPlayer = null
var _ui_player: AudioStreamPlayer = null
var _audio_tween: Tween = null


func _init() -> void:
	_rng.seed = DEFAULT_RNG_SEED
	_builtin_catalog = _build_default_catalog()
	_countdown_sec = _roll_next_interval_sec()
	set_process(false)
	set_physics_process(false)


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	_build_audio_players()
	_sync_process_state()


func _exit_tree() -> void:
	prepare_shutdown()


func _process(delta: float) -> void:
	if not can_schedule():
		set_process(false)
		return
	step_timer(delta)


## Configures the active scene (supports short or full scene_00..scene_09 IDs) and optional extra events.
func configure_scene(scene_id: StringName, custom_events: Array[Dictionary] = []) -> void:
	var normalized: StringName = _normalize_scene_id(scene_id)
	var changed_scene: bool = normalized != _current_scene_id
	_current_scene_id = normalized
	_custom_scene_events.clear()
	for raw_ev: Dictionary in custom_events:
		var sanitized: Dictionary = _sanitize_event_definition(raw_ev)
		if not sanitized.is_empty():
			_custom_scene_events.append(sanitized)
	if changed_scene:
		_recent_event_ids.clear()
		_last_category = &""
		dismiss_active_whisper()
		_stop_non_ui_audio()
	_countdown_sec = _roll_next_interval_sec()
	_sync_process_state()


func set_scene(scene_id: StringName) -> void:
	configure_scene(scene_id)


func set_free_roam_active(active: bool) -> void:
	if _free_roam_active == active:
		return
	_free_roam_active = active
	if active:
		_director_mode = &"FREE_ROAM"
		if _countdown_sec < RESUME_BREATHING_SEC:
			_countdown_sec = _roll_next_interval_sec()
	else:
		if _director_mode == &"FREE_ROAM":
			_director_mode = &"STORY_BEAT"
		_on_interrupted()
	_sync_process_state()


## Convenience bridge matching FreeRoamDirector mode names:
## STORY_BEAT, FREE_ROAM, PHONE_OPEN, RADIO_OPEN, WORKBENCH_3D, JOURNAL_OPEN.
func set_director_mode(mode_name: StringName) -> void:
	_director_mode = mode_name
	if mode_name == &"FREE_ROAM":
		_free_roam_active = true
		_modal_open = false
		_active_modals.clear()
		if _countdown_sec < RESUME_BREATHING_SEC:
			_countdown_sec = maxf(_countdown_sec, RESUME_BREATHING_SEC)
	elif MODAL_DIRECTOR_MODES.has(mode_name):
		_modal_open = true
		if not _active_modals.has(mode_name):
			_active_modals.append(mode_name)
		_on_interrupted()
	else:
		_free_roam_active = false
		_on_interrupted()
	_sync_process_state()


func set_dialogue_active(active: bool) -> void:
	if _dialogue_active == active:
		return
	_dialogue_active = active
	if active:
		_on_interrupted()
	else:
		_ensure_resume_breathing_room()
	_sync_process_state()


func set_silence_hold_active(active: bool) -> void:
	if _silence_hold_active == active:
		return
	_silence_hold_active = active
	if active:
		_on_interrupted()
	else:
		_ensure_resume_breathing_room()
	_sync_process_state()


func set_modal_open(open: bool) -> void:
	if _modal_open == open:
		return
	_modal_open = open
	if open:
		_on_interrupted()
	else:
		if _active_modals.is_empty():
			_ensure_resume_breathing_room()
	_sync_process_state()


func push_modal(modal_id: StringName) -> void:
	if modal_id == &"":
		set_modal_open(true)
		return
	if not _active_modals.has(modal_id):
		_active_modals.append(modal_id)
	_modal_open = true
	_on_interrupted()
	_sync_process_state()


func pop_modal(modal_id: StringName) -> void:
	if modal_id != &"":
		_active_modals.erase(modal_id)
	if _active_modals.is_empty():
		_modal_open = false
		_ensure_resume_breathing_room()
	_sync_process_state()


func clear_modals() -> void:
	_active_modals.clear()
	_modal_open = false
	_ensure_resume_breathing_room()
	_sync_process_state()


func set_paused(paused: bool) -> void:
	if _paused == paused:
		return
	_paused = paused
	if paused:
		_on_interrupted()
	else:
		_ensure_resume_breathing_room()
	_sync_process_state()


func set_scheduler_enabled(enabled: bool) -> void:
	if _scheduler_enabled == enabled:
		return
	_scheduler_enabled = enabled
	if not enabled:
		_on_interrupted()
	else:
		_ensure_resume_breathing_room()
	_sync_process_state()


func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled
	if _reduced_motion:
		var floor_sec: float = maxf(_min_interval_sec, REDUCED_MOTION_MIN_INTERVAL_SEC)
		if _countdown_sec > 0.0 and _countdown_sec < floor_sec and _countdown_sec > RESUME_BREATHING_SEC:
			_countdown_sec = minf(_max_interval_sec, floor_sec)


func is_reduced_motion() -> bool:
	return _reduced_motion


func set_font_scale(scale: float) -> void:
	if is_nan(scale) or is_inf(scale):
		_font_scale = 1.0
		return
	_font_scale = clampf(scale, 1.0, 1.35)


func get_font_scale() -> float:
	return _font_scale


func set_captions_enabled(enabled: bool) -> void:
	_captions_enabled = enabled
	if not enabled and not _active_whisper_text.is_empty():
		dismiss_active_whisper()


func is_captions_enabled() -> bool:
	return _captions_enabled


func set_tap_replace_drag(enabled: bool) -> void:
	_tap_replace_drag = enabled


func is_tap_replace_drag() -> bool:
	return _tap_replace_drag


## Irreversible family boundary lock (mirrors ImplicitProfile & AudioStage).
func set_family_boundary_locked(locked: bool) -> void:
	if _family_boundary_locked:
		return
	if locked:
		_family_boundary_locked = true


func lock_family_boundary() -> void:
	set_family_boundary_locked(true)


func is_family_boundary_locked() -> bool:
	return _family_boundary_locked


func apply_settings(snapshot: Dictionary) -> void:
	if snapshot.has("reduced_motion"):
		set_reduced_motion(bool(snapshot.get("reduced_motion", false)))
	if snapshot.has("font_scale"):
		set_font_scale(float(snapshot.get("font_scale", 1.0)))
	if snapshot.has("captions_enabled"):
		set_captions_enabled(bool(snapshot.get("captions_enabled", true)))
	if snapshot.has("tap_replace_drag"):
		set_tap_replace_drag(bool(snapshot.get("tap_replace_drag", false)))
	if snapshot.has("family_boundary_locked") and bool(snapshot.get("family_boundary_locked", false)):
		set_family_boundary_locked(true)


## Sets the scheduling interval range (defaults strictly to 18.0-35.0 seconds).
func set_interval_range(min_sec: float, max_sec: float) -> void:
	var safe_min: float = clampf(min_sec, 1.0, 120.0)
	var safe_max: float = clampf(maxf(safe_min, max_sec), safe_min, 180.0)
	_min_interval_sec = safe_min
	_max_interval_sec = safe_max
	if _countdown_sec > _max_interval_sec or _countdown_sec <= 0.0:
		_countdown_sec = _roll_next_interval_sec()


func get_interval_range() -> Vector2:
	return Vector2(_min_interval_sec, _max_interval_sec)


func set_rng_seed(seed_value: int) -> void:
	_rng.seed = seed_value
	_countdown_sec = _roll_next_interval_sec()


## Single source of truth: ONLY true when peacefully lingering in FREE_ROAM.
func can_schedule() -> bool:
	if _shutting_down or not _scheduler_enabled or _paused:
		return false
	if not _free_roam_active:
		return false
	if _dialogue_active or _silence_hold_active or _modal_open or not _active_modals.is_empty():
		return false
	return true


func is_scheduler_active() -> bool:
	return can_schedule()


func get_block_reason() -> StringName:
	if _shutting_down:
		return &"shutting_down"
	if not _scheduler_enabled:
		return &"disabled"
	if _paused:
		return &"paused"
	if _silence_hold_active:
		return &"silence_hold"
	if _dialogue_active:
		return &"dialogue_active"
	if _modal_open or not _active_modals.is_empty():
		return &"modal_open"
	if not _free_roam_active:
		return &"not_free_roam"
	return &"active"


func get_current_scene_id() -> StringName:
	return _current_scene_id


func get_time_until_next_sec() -> float:
	return _countdown_sec


func get_active_whisper() -> String:
	return _active_whisper_text


func get_whisper_char_budget() -> int:
	return ELDER_WHISPER_CHARS if _font_scale >= LARGE_FONT_THRESHOLD else MAX_WHISPER_CHARS


func get_triggered_count() -> int:
	return _triggered_count


func get_last_event() -> Dictionary:
	return _last_event.duplicate(true)


## Returns all currently eligible micro-events for the given (or active) scene, respecting family_boundary_locked.
func get_eligible_events(scene_id: StringName = &"") -> Array[Dictionary]:
	var target_scene: StringName = _normalize_scene_id(scene_id) if scene_id != &"" else _current_scene_id
	var scene_specific: Array[Dictionary] = []
	var universal: Array[Dictionary] = []

	var combined: Array[Dictionary] = []
	for ev_custom: Dictionary in _custom_scene_events:
		combined.append(ev_custom)
	for ev_builtin: Dictionary in _builtin_catalog:
		combined.append(ev_builtin)

	for ev: Dictionary in combined:
		if _is_event_blocked_by_family_boundary(ev):
			continue
		var scenes_raw: Variant = ev.get("scenes", [])
		var matches_scene: bool = false
		var is_universal: bool = false
		if scenes_raw is Array:
			var scenes_arr: Array = scenes_raw as Array
			if scenes_arr.is_empty():
				is_universal = true
			else:
				for s_v: Variant in scenes_arr:
					var s_str: String = String(s_v)
					if s_str == "*" or s_str == "all":
						is_universal = true
					elif _normalize_scene_id(StringName(s_str)) == target_scene:
						matches_scene = true
		else:
			is_universal = true

		if matches_scene:
			scene_specific.append(ev.duplicate(true))
		elif is_universal:
			universal.append(ev.duplicate(true))

	var out: Array[Dictionary] = []
	for item_s: Dictionary in scene_specific:
		out.append(item_s)
	for item_u: Dictionary in universal:
		out.append(item_u)
	return out


## Deterministic scheduler tick (driven by _process and directly callable by headless QA tests).
## Returns the triggered event payload dictionary if an event fired during this step, or {}.
func step_timer(delta_sec: float) -> Dictionary:
	if delta_sec <= 0.0:
		return {}
	if not can_schedule():
		return {}

	_elapsed_free_roam_sec += delta_sec

	if _whisper_remaining_sec > 0.0:
		_whisper_remaining_sec -= delta_sec
		if _whisper_remaining_sec <= 0.0:
			_whisper_remaining_sec = 0.0
			if not _active_whisper_text.is_empty():
				_active_whisper_text = ""
				whisper_cleared.emit()

	_countdown_sec -= delta_sec
	if _countdown_sec > 0.0:
		return {}

	return trigger_next_event_now(true)


## Picks and emits the next subtle neighborhood micro-event if currently eligible in FREE_ROAM.
func trigger_next_event_now(force_ignore_timer: bool = false) -> Dictionary:
	if not can_schedule():
		return {}
	if not force_ignore_timer and _countdown_sec > 0.0:
		return {}

	var chosen: Dictionary = _pick_next_event()
	if chosen.is_empty():
		_countdown_sec = _roll_next_interval_sec()
		return {}

	return _execute_event(chosen)


## Explicitly triggers a specific catalog event by ID (still strictly gated by FREE_ROAM & family_boundary_locked).
func trigger_event_by_id(event_id: StringName) -> Dictionary:
	if not can_schedule() or event_id == &"":
		return {}
	var target_str: String = String(event_id)
	for ev: Dictionary in _custom_scene_events:
		if String(ev.get("event_id", "")) == target_str:
			if _is_event_blocked_by_family_boundary(ev):
				return {}
			return _execute_event(ev)
	for ev: Dictionary in _builtin_catalog:
		if String(ev.get("event_id", "")) == target_str:
			if _is_event_blocked_by_family_boundary(ev):
				return {}
			return _execute_event(ev)
	return {}


func dismiss_active_whisper() -> void:
	_whisper_remaining_sec = 0.0
	if not _active_whisper_text.is_empty():
		_active_whisper_text = ""
		whisper_cleared.emit()


## Runtime audio & idle-gating audit matching AudioStage / FoleyAndAmbienceDirector QA contracts.
func audit_audio_buses() -> Dictionary:
	_ensure_audio_players()
	var players: Array[AudioStreamPlayer] = []
	_collect_players_recursive(self, players)
	var master_players: Array[String] = []
	var bus_map: Dictionary[String, String] = {}
	for p: AudioStreamPlayer in players:
		var bname: String = String(p.bus)
		bus_map[p.name] = bname
		if p.bus == AudioBusNames.MASTER or not AudioBusNames.is_known_bus(p.bus):
			master_players.append(p.name)
	return {
		"player_count": players.size(),
		"master_player_count": master_players.size(),
		"master_players": master_players,
		"player_buses": bus_map,
		"idle_process_enabled": is_processing(),
		"idle_physics_process_enabled": is_physics_processing(),
	}


func get_status_snapshot() -> Dictionary:
	return {
		"scene_id": _current_scene_id,
		"director_mode": _director_mode,
		"can_schedule": can_schedule(),
		"block_reason": get_block_reason(),
		"is_processing": is_processing(),
		"is_physics_processing": is_physics_processing(),
		"countdown_sec": _countdown_sec,
		"interval_min_sec": _min_interval_sec,
		"interval_max_sec": _max_interval_sec,
		"triggered_count": _triggered_count,
		"active_whisper": _active_whisper_text,
		"reduced_motion": _reduced_motion,
		"font_scale": _font_scale,
		"captions_enabled": _captions_enabled,
		"tap_replace_drag": _tap_replace_drag,
		"family_boundary_locked": _family_boundary_locked,
		"eligible_event_count": get_eligible_events().size(),
	}


func prepare_shutdown() -> void:
	if _shutting_down:
		return
	_shutting_down = true
	set_process(false)
	set_physics_process(false)
	_kill_audio_tween()
	_whisper_remaining_sec = 0.0
	_active_whisper_text = ""
	for p: AudioStreamPlayer in [_ambience_player, _sfx_player, _ui_player]:
		if p != null and is_instance_valid(p):
			if p.playing:
				p.stop()
			p.stream = null
	_custom_scene_events.clear()
	_recent_event_ids.clear()
	_active_modals.clear()
	_last_event.clear()


func _execute_event(raw_ev: Dictionary) -> Dictionary:
	if _is_event_blocked_by_family_boundary(raw_ev):
		return {}

	var ev_id: StringName = StringName(String(raw_ev.get("event_id", "")))
	var category: StringName = StringName(String(raw_ev.get("category", "ambient")))
	var whisper_raw: String = String(raw_ev.get("whisper_text", ""))
	var whisper_text: String = _sanitize_whisper(whisper_raw)
	var bus_name: StringName = _canonicalize_micro_bus(StringName(String(raw_ev.get("audio_bus", "Ambience"))))
	var audio_path: String = String(raw_ev.get("audio_path", ""))
	var volume_db: float = clampf(float(raw_ev.get("volume_db", -12.0)), -32.0, -4.0)
	var pitch_base: float = clampf(float(raw_ev.get("pitch_scale", 1.0)), 0.72, 1.35)
	var pitch_jitter: float = 0.0 if _reduced_motion else _rng.randf_range(-0.025, 0.025)
	var pitch_final: float = clampf(pitch_base + pitch_jitter, 0.70, 1.38)
	var visual_cue: StringName = StringName(String(raw_ev.get("visual_cue", "none")))
	var motion_intensity: float = clampf(float(raw_ev.get("motion_intensity", 0.30)), 0.0, 0.50)
	var thread_id: StringName = StringName(String(raw_ev.get("wechat_thread_id", "")))
	var duration_sec: float = clampf(float(raw_ev.get("display_duration_sec", DEFAULT_WHISPER_DURATION_SEC)), 2.2, 6.0)

	if _reduced_motion:
		visual_cue = _reduced_motion_visual_cue(visual_cue)
		motion_intensity = 0.0

	var payload: Dictionary = {
		"event_id": ev_id,
		"category": category,
		"scene_id": _current_scene_id,
		"whisper_text": whisper_text,
		"audio_bus": bus_name,
		"audio_path": audio_path,
		"volume_db": volume_db,
		"pitch_scale": pitch_final,
		"visual_cue": visual_cue,
		"motion_intensity": motion_intensity,
		"reduced_motion": _reduced_motion,
		"family_boundary_safe": bool(raw_ev.get("family_boundary_safe", true)),
		"wechat_thread_id": thread_id,
		"display_duration_sec": duration_sec,
		"captions_enabled": _captions_enabled,
		"timestamp_sec": _elapsed_free_roam_sec,
	}

	_record_history(ev_id, category)
	_triggered_count += 1
	_last_event = payload.duplicate(true)
	_countdown_sec = _roll_next_interval_sec()

	_play_event_audio(bus_name, audio_path, volume_db, pitch_final)

	if not whisper_text.is_empty() and _captions_enabled:
		_active_whisper_text = whisper_text
		_whisper_remaining_sec = duration_sec
		whisper_requested.emit(whisper_text, duration_sec, category)

	if category == &"wechat_unread_chime" and thread_id != &"":
		wechat_unread_pinged.emit(thread_id, whisper_text)

	micro_event_triggered.emit(payload)
	return payload


func _pick_next_event() -> Dictionary:
	var eligible: Array[Dictionary] = get_eligible_events(_current_scene_id)
	if eligible.is_empty():
		return {}

	var fresh_and_varied: Array[Dictionary] = []
	var fresh_only: Array[Dictionary] = []
	for ev: Dictionary in eligible:
		var ev_id: StringName = StringName(String(ev.get("event_id", "")))
		var cat: StringName = StringName(String(ev.get("category", "ambient")))
		var is_recent: bool = _recent_event_ids.has(ev_id)
		if not is_recent:
			fresh_only.append(ev)
			if cat != _last_category:
				fresh_and_varied.append(ev)

	var pool: Array[Dictionary] = fresh_and_varied
	if pool.is_empty():
		pool = fresh_only
	if pool.is_empty():
		pool = eligible

	var total_weight: float = 0.0
	for ev_w: Dictionary in pool:
		total_weight += maxf(0.1, float(ev_w.get("weight", 1.0)))

	var pick: float = _rng.randf_range(0.0, total_weight)
	var accum: float = 0.0
	for ev_p: Dictionary in pool:
		accum += maxf(0.1, float(ev_p.get("weight", 1.0)))
		if pick <= accum:
			return ev_p
	return pool[pool.size() - 1]


func _record_history(event_id: StringName, category: StringName) -> void:
	_last_category = category
	if event_id == &"":
		return
	_recent_event_ids.append(event_id)
	while _recent_event_ids.size() > RECENT_HISTORY_LIMIT:
		_recent_event_ids.remove_at(0)


func _roll_next_interval_sec() -> float:
	var low: float = _min_interval_sec
	if _reduced_motion and _max_interval_sec >= REDUCED_MOTION_MIN_INTERVAL_SEC:
		low = maxf(low, REDUCED_MOTION_MIN_INTERVAL_SEC)
	var high: float = maxf(low, _max_interval_sec)
	return _rng.randf_range(low, high)


func _ensure_resume_breathing_room() -> void:
	var min_breath: float = minf(RESUME_BREATHING_SEC, _max_interval_sec)
	if _countdown_sec < min_breath:
		_countdown_sec = min_breath


func _on_interrupted() -> void:
	dismiss_active_whisper()
	_stop_non_ui_audio()
	_ensure_resume_breathing_room()


func _sync_process_state() -> void:
	var eligible_now: bool = can_schedule()
	var should_tick: bool = eligible_now and not _shutting_down
	set_process(should_tick)
	set_physics_process(false)
	var reason_now: StringName = get_block_reason()
	if eligible_now != _last_emitted_active or reason_now != _last_emitted_reason:
		_last_emitted_active = eligible_now
		_last_emitted_reason = reason_now
		scheduler_state_changed.emit(eligible_now, reason_now)


func _ensure_audio_players() -> void:
	if _ambience_player == null or _sfx_player == null or _ui_player == null:
		_build_audio_players()


func _build_audio_players() -> void:
	if _ambience_player == null:
		_ambience_player = AudioStreamPlayer.new()
		_ambience_player.name = "MicroEventAmbiencePlayer"
		_ambience_player.bus = AudioBusNames.AMBIENCE
		add_child(_ambience_player)
	if _sfx_player == null:
		_sfx_player = AudioStreamPlayer.new()
		_sfx_player.name = "MicroEventSfxPlayer"
		_sfx_player.bus = AudioBusNames.SFX
		add_child(_sfx_player)
	if _ui_player == null:
		_ui_player = AudioStreamPlayer.new()
		_ui_player.name = "MicroEventUiPlayer"
		_ui_player.bus = AudioBusNames.UI
		add_child(_ui_player)


func _play_event_audio(bus_name: StringName, res_path: String, volume_db: float, pitch_scale: float) -> void:
	if res_path.is_empty() or _shutting_down:
		return
	if not _can_emit_hardware_audio():
		return
	_ensure_audio_players()

	var player: AudioStreamPlayer = _select_player_for_bus(bus_name)
	if player == null:
		return
	var stream: AudioStream = _load_stream_unlooped(res_path)
	if stream == null:
		return
	player.bus = bus_name
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	player.play()


func _select_player_for_bus(bus_name: StringName) -> AudioStreamPlayer:
	if bus_name == AudioBusNames.UI:
		return _ui_player
	if bus_name == AudioBusNames.SFX:
		return _sfx_player
	return _ambience_player


func _stop_non_ui_audio() -> void:
	_kill_audio_tween()
	if _ambience_player != null and is_instance_valid(_ambience_player) and _ambience_player.playing:
		_ambience_player.stop()
	if _sfx_player != null and is_instance_valid(_sfx_player) and _sfx_player.playing:
		_sfx_player.stop()


func _kill_audio_tween() -> void:
	if _audio_tween != null and _audio_tween.is_valid():
		_audio_tween.kill()
	_audio_tween = null


func _load_stream_unlooped(res_path: String) -> AudioStream:
	if res_path.is_empty():
		return null
	var stream: AudioStream = null
	if ResourceLoader.exists(res_path):
		var loaded: Resource = ResourceLoader.load(res_path)
		if loaded is AudioStream:
			stream = loaded as AudioStream
	if stream == null and FileAccess.file_exists(res_path):
		if res_path.ends_with(".ogg"):
			stream = AudioStreamOggVorbis.load_from_file(res_path)
		elif res_path.ends_with(".wav"):
			stream = AudioStreamWAV.load_from_file(res_path)
	return stream


func _sanitize_whisper(raw: String) -> String:
	var cleaned: String = raw.replace("\r\n", " ").replace("\n", " ").replace("\r", " ").strip_edges()
	var cap: int = mini(MAX_WHISPER_CHARS, get_whisper_char_budget())
	if cleaned.length() > cap:
		cleaned = cleaned.substr(0, cap)
	return cleaned


func _sanitize_event_definition(raw: Dictionary) -> Dictionary:
	var ev_id: String = String(raw.get("event_id", "")).strip_edges()
	if ev_id.is_empty():
		return {}
	var out: Dictionary = raw.duplicate(true)
	out["event_id"] = ev_id
	out["category"] = String(raw.get("category", "ambient")).strip_edges()
	out["whisper_text"] = _sanitize_whisper(String(raw.get("whisper_text", "")))
	out["audio_bus"] = String(_canonicalize_micro_bus(StringName(String(raw.get("audio_bus", "Ambience")))))
	out["family_boundary_safe"] = bool(raw.get("family_boundary_safe", true))
	out["weight"] = maxf(0.1, float(raw.get("weight", 1.0)))
	return out


func _canonicalize_micro_bus(requested: StringName) -> StringName:
	if requested == AudioBusNames.AMBIENCE:
		return AudioBusNames.AMBIENCE
	if requested == AudioBusNames.SFX:
		return AudioBusNames.SFX
	if requested == AudioBusNames.UI:
		return AudioBusNames.UI
	if requested == AudioBusNames.VOICE_DIEGETIC:
		return AudioBusNames.VOICE_DIEGETIC
	return AudioBusNames.AMBIENCE


func _normalize_scene_id(scene_id: StringName) -> StringName:
	var key: String = String(scene_id).strip_edges()
	if key.is_empty():
		return _current_scene_id
	if SCENE_ALIASES.has(key):
		return SCENE_ALIASES[key]
	return StringName(key)


func _is_event_blocked_by_family_boundary(ev: Dictionary) -> bool:
	if not _family_boundary_locked:
		return false
	if not bool(ev.get("family_boundary_safe", true)):
		return true
	var fields: PackedStringArray = PackedStringArray([
		String(ev.get("event_id", "")),
		String(ev.get("wechat_thread_id", "")),
		String(ev.get("speaker_id", "")),
		String(ev.get("audio_path", "")),
	])
	for f: String in fields:
		if _contains_family_token(f):
			return true
	return false


func _contains_family_token(raw: String) -> bool:
	if raw.is_empty():
		return false
	var low: String = raw.to_lower()
	for tok: String in FAMILY_BLOCKED_TOKENS:
		if low.contains(tok):
			return true
	return false


func _reduced_motion_visual_cue(cue: StringName) -> StringName:
	if cue == &"" or cue == &"none":
		return &"none"
	if cue == &"phone_amber_dot":
		return &"phone_amber_dot"
	return &"static_warm_hint"


func _collect_players_recursive(node: Node, out: Array[AudioStreamPlayer]) -> void:
	if node is AudioStreamPlayer:
		out.append(node as AudioStreamPlayer)
	for child: Node in node.get_children():
		_collect_players_recursive(child, out)


static func _can_emit_hardware_audio() -> bool:
	return AudioServer.get_driver_name() != "Dummy" or not Engine.get_write_movie_path().is_empty()


## Grounded 2026 contemporary Chinese neighborhood living-world micro-event catalog.
## Every whisper_text is strictly <= 16 chars (well within <= 18 char hard ceiling).
func _build_default_catalog() -> Array[Dictionary]:
	return [
		{
			"event_id": "rain_bus_rumble",
			"category": "rain_bus_rumble",
			"scenes": [
				"scene_00_title_warm_window",
				"scene_01_rain_commute_store",
				"scene_02_apt_night_desk",
				"scene_06_rainy_balcony_pothos",
				"scene_07_alley_parcel_bench",
			],
			"whisper_text": "末班公交碾过积水。",
			"audio_bus": "Ambience",
			"audio_path": "res://assets/audio/sfx/sfx_water_pour.ogg",
			"volume_db": -16.0,
			"pitch_scale": 0.74,
			"visual_cue": "window_headlight_sweep",
			"motion_intensity": 0.30,
			"family_boundary_safe": true,
			"wechat_thread_id": "",
			"display_duration_sec": 3.6,
			"weight": 1.4,
		},
		{
			"event_id": "rain_bus_distant",
			"category": "rain_bus_rumble",
			"scenes": [
				"scene_01_rain_commute_store",
				"scene_03_hallway_outage_awning",
				"scene_07_alley_parcel_bench",
			],
			"whisper_text": "街口夜班车缓缓驶过。",
			"audio_bus": "Ambience",
			"audio_path": "res://assets/audio/sfx/sfx_water_pour.ogg",
			"volume_db": -18.0,
			"pitch_scale": 0.72,
			"visual_cue": "window_headlight_sweep",
			"motion_intensity": 0.25,
			"family_boundary_safe": true,
			"wechat_thread_id": "",
			"display_duration_sec": 3.6,
			"weight": 1.0,
		},
		{
			"event_id": "hallway_footsteps",
			"category": "hallway_footsteps",
			"scenes": [
				"scene_02_apt_night_desk",
				"scene_03_hallway_outage_awning",
				"scene_04_dusk_doorway_kitchen",
				"scene_08_midnight_kitchen_corner",
			],
			"whisper_text": "楼上有人轻手关了门。",
			"audio_bus": "SFX",
			"audio_path": "res://assets/audio/sfx/sfx_phone_flip_wood.ogg",
			"volume_db": -15.0,
			"pitch_scale": 0.84,
			"visual_cue": "door_gap_shadow",
			"motion_intensity": 0.22,
			"family_boundary_safe": true,
			"wechat_thread_id": "",
			"display_duration_sec": 3.6,
			"weight": 1.3,
		},
		{
			"event_id": "hallway_sensor_light",
			"category": "hallway_footsteps",
			"scenes": [
				"scene_03_hallway_outage_awning",
				"scene_04_dusk_doorway_kitchen",
				"scene_07_alley_parcel_bench",
			],
			"whisper_text": "楼道感应灯咔嗒亮了。",
			"audio_bus": "SFX",
			"audio_path": "res://assets/audio/sfx/sfx_switch_click.ogg",
			"volume_db": -14.0,
			"pitch_scale": 0.94,
			"visual_cue": "corridor_warm_flicker",
			"motion_intensity": 0.24,
			"family_boundary_safe": true,
			"wechat_thread_id": "",
			"display_duration_sec": 3.5,
			"weight": 1.2,
		},
		{
			"event_id": "kettle_whistle",
			"category": "kettle_whistle",
			"scenes": [
				"scene_02_apt_night_desk",
				"scene_04_dusk_doorway_kitchen",
				"scene_05_morning_open_window",
				"scene_08_midnight_kitchen_corner",
				"scene_09_keepsake_desk_workbench",
			],
			"whisper_text": "热水壶咕嘟响了一声。",
			"audio_bus": "SFX",
			"audio_path": "res://assets/audio/sfx/sfx_water_pour.ogg",
			"volume_db": -13.5,
			"pitch_scale": 1.12,
			"visual_cue": "kettle_steam_puff",
			"motion_intensity": 0.34,
			"family_boundary_safe": true,
			"wechat_thread_id": "",
			"display_duration_sec": 3.8,
			"weight": 1.4,
		},
		{
			"event_id": "kitchen_simmer_lid",
			"category": "kettle_whistle",
			"scenes": [
				"scene_04_dusk_doorway_kitchen",
				"scene_08_midnight_kitchen_corner",
			],
			"whisper_text": "小砂锅盖被热气顶轻响。",
			"audio_bus": "SFX",
			"audio_path": "res://assets/audio/sfx/sfx_ceramic_tap.ogg",
			"volume_db": -15.0,
			"pitch_scale": 0.92,
			"visual_cue": "kettle_steam_puff",
			"motion_intensity": 0.28,
			"family_boundary_safe": true,
			"wechat_thread_id": "",
			"display_duration_sec": 3.8,
			"weight": 1.1,
		},
		{
			"event_id": "balcony_wind_chime",
			"category": "balcony_wind_chime",
			"scenes": [
				"scene_00_title_warm_window",
				"scene_02_apt_night_desk",
				"scene_05_morning_open_window",
				"scene_06_rainy_balcony_pothos",
				"scene_09_keepsake_desk_workbench",
			],
			"whisper_text": "阳台风铃被晚风碰响。",
			"audio_bus": "Ambience",
			"audio_path": "res://assets/audio/sfx/sfx_ceramic_tap.ogg",
			"volume_db": -14.5,
			"pitch_scale": 1.28,
			"visual_cue": "curtain_breeze_sway",
			"motion_intensity": 0.32,
			"family_boundary_safe": true,
			"wechat_thread_id": "",
			"display_duration_sec": 3.8,
			"weight": 1.4,
		},
		{
			"event_id": "balcony_rain_drip",
			"category": "balcony_wind_chime",
			"scenes": [
				"scene_03_hallway_outage_awning",
				"scene_06_rainy_balcony_pothos",
			],
			"whisper_text": "雨檐水珠落进绿萝盆。",
			"audio_bus": "Ambience",
			"audio_path": "res://assets/audio/sfx/sfx_water_pour.ogg",
			"volume_db": -17.0,
			"pitch_scale": 1.18,
			"visual_cue": "leaf_raindrop_shimmer",
			"motion_intensity": 0.24,
			"family_boundary_safe": true,
			"wechat_thread_id": "",
			"display_duration_sec": 3.6,
			"weight": 1.2,
		},
		{
			"event_id": "stray_cat_meow",
			"category": "stray_cat_meow",
			"scenes": [
				"scene_03_hallway_outage_awning",
				"scene_06_rainy_balcony_pothos",
				"scene_07_alley_parcel_bench",
				"scene_08_midnight_kitchen_corner",
			],
			"whisper_text": "雨棚下橘猫轻叫了声。",
			"audio_bus": "Ambience",
			"audio_path": "res://assets/audio/sfx/sfx_paper_rustle.ogg",
			"volume_db": -16.5,
			"pitch_scale": 1.24,
			"visual_cue": "sill_cat_glance",
			"motion_intensity": 0.26,
			"family_boundary_safe": true,
			"wechat_thread_id": "",
			"display_duration_sec": 3.8,
			"weight": 1.3,
		},
		{
			"event_id": "alley_cat_curb",
			"category": "stray_cat_meow",
			"scenes": [
				"scene_01_rain_commute_store",
				"scene_05_morning_open_window",
				"scene_07_alley_parcel_bench",
			],
			"whisper_text": "楼下有只猫蹭过墙角。",
			"audio_bus": "Ambience",
			"audio_path": "res://assets/audio/sfx/sfx_bag_crinkle.ogg",
			"volume_db": -18.5,
			"pitch_scale": 1.12,
			"visual_cue": "sill_cat_glance",
			"motion_intensity": 0.22,
			"family_boundary_safe": true,
			"wechat_thread_id": "",
			"display_duration_sec": 3.6,
			"weight": 1.0,
		},
		{
			"event_id": "store_door_chime",
			"category": "neighborhood_foley",
			"scenes": [
				"scene_01_rain_commute_store",
			],
			"whisper_text": "便利店门叮咚响了声。",
			"audio_bus": "Ambience",
			"audio_path": "res://assets/audio/sfx/sfx_ceramic_tap.ogg",
			"volume_db": -14.0,
			"pitch_scale": 1.22,
			"visual_cue": "store_warm_spill",
			"motion_intensity": 0.22,
			"family_boundary_safe": true,
			"wechat_thread_id": "",
			"display_duration_sec": 3.5,
			"weight": 1.2,
		},
		{
			"event_id": "parcel_locker_click",
			"category": "neighborhood_foley",
			"scenes": [
				"scene_07_alley_parcel_bench",
			],
			"whisper_text": "快递柜啪嗒弹开一格。",
			"audio_bus": "SFX",
			"audio_path": "res://assets/audio/sfx/sfx_switch_click.ogg",
			"volume_db": -14.0,
			"pitch_scale": 1.05,
			"visual_cue": "locker_amber_blink",
			"motion_intensity": 0.24,
			"family_boundary_safe": true,
			"wechat_thread_id": "",
			"display_duration_sec": 3.6,
			"weight": 1.3,
		},
		{
			"event_id": "morning_page_rustle",
			"category": "neighborhood_foley",
			"scenes": [
				"scene_05_morning_open_window",
				"scene_09_keepsake_desk_workbench",
			],
			"whisper_text": "晨风翻过桌角日历页。",
			"audio_bus": "SFX",
			"audio_path": "res://assets/audio/sfx/sfx_paper_rustle.ogg",
			"volume_db": -13.0,
			"pitch_scale": 1.02,
			"visual_cue": "curtain_breeze_sway",
			"motion_intensity": 0.26,
			"family_boundary_safe": true,
			"wechat_thread_id": "",
			"display_duration_sec": 3.6,
			"weight": 1.3,
		},
		{
			"event_id": "morning_bowl_clink",
			"category": "neighborhood_foley",
			"scenes": [
				"scene_05_morning_open_window",
				"scene_09_keepsake_desk_workbench",
			],
			"whisper_text": "楼下粥摊勺子磕碗边。",
			"audio_bus": "Ambience",
			"audio_path": "res://assets/audio/sfx/sfx_ceramic_tap.ogg",
			"volume_db": -15.5,
			"pitch_scale": 1.06,
			"visual_cue": "sunbeam_dust_drift",
			"motion_intensity": 0.24,
			"family_boundary_safe": true,
			"wechat_thread_id": "",
			"display_duration_sec": 3.6,
			"weight": 1.2,
		},
		{
			"event_id": "wechat_chime_gu",
			"category": "wechat_unread_chime",
			"scenes": ["*"],
			"whisper_text": "手机亮了下，顾宁发消息。",
			"audio_bus": "UI",
			"audio_path": "res://assets/audio/sfx/sfx_lamp_click.ogg",
			"volume_db": -13.0,
			"pitch_scale": 1.26,
			"visual_cue": "phone_amber_dot",
			"motion_intensity": 0.20,
			"family_boundary_safe": true,
			"wechat_thread_id": "gu_ning",
			"display_duration_sec": 3.8,
			"weight": 0.9,
		},
		{
			"event_id": "wechat_chime_zhen",
			"category": "wechat_unread_chime",
			"scenes": [
				"scene_01_rain_commute_store",
				"scene_02_apt_night_desk",
				"scene_05_morning_open_window",
				"scene_07_alley_parcel_bench",
			],
			"whisper_text": "手机轻震，阿珍发来消息。",
			"audio_bus": "UI",
			"audio_path": "res://assets/audio/sfx/sfx_lamp_click.ogg",
			"volume_db": -13.0,
			"pitch_scale": 1.24,
			"visual_cue": "phone_amber_dot",
			"motion_intensity": 0.20,
			"family_boundary_safe": true,
			"wechat_thread_id": "azhen",
			"display_duration_sec": 3.8,
			"weight": 0.85,
		},
		{
			"event_id": "wechat_chime_chen",
			"category": "wechat_unread_chime",
			"scenes": [
				"scene_02_apt_night_desk",
				"scene_03_hallway_outage_awning",
				"scene_04_dusk_doorway_kitchen",
				"scene_08_midnight_kitchen_corner",
			],
			"whisper_text": "手机轻响，陈阿婆发语音。",
			"audio_bus": "UI",
			"audio_path": "res://assets/audio/sfx/sfx_lamp_click.ogg",
			"volume_db": -13.0,
			"pitch_scale": 1.22,
			"visual_cue": "phone_amber_dot",
			"motion_intensity": 0.20,
			"family_boundary_safe": true,
			"wechat_thread_id": "chen_apo",
			"display_duration_sec": 3.8,
			"weight": 0.85,
		},
		{
			"event_id": "wechat_chime_zhou",
			"category": "wechat_unread_chime",
			"scenes": [
				"scene_03_hallway_outage_awning",
				"scene_06_rainy_balcony_pothos",
				"scene_07_alley_parcel_bench",
			],
			"whisper_text": "手机微亮，周叔发来消息。",
			"audio_bus": "UI",
			"audio_path": "res://assets/audio/sfx/sfx_lamp_click.ogg",
			"volume_db": -13.0,
			"pitch_scale": 1.20,
			"visual_cue": "phone_amber_dot",
			"motion_intensity": 0.20,
			"family_boundary_safe": true,
			"wechat_thread_id": "zhoushu",
			"display_duration_sec": 3.8,
			"weight": 0.8,
		},
		{
			"event_id": "wechat_chime_qiao",
			"category": "wechat_unread_chime",
			"scenes": [
				"scene_04_dusk_doorway_kitchen",
				"scene_08_midnight_kitchen_corner",
				"scene_09_keepsake_desk_workbench",
			],
			"whisper_text": "手机微亮，乔乔发来一条。",
			"audio_bus": "UI",
			"audio_path": "res://assets/audio/sfx/sfx_lamp_click.ogg",
			"volume_db": -13.0,
			"pitch_scale": 1.28,
			"visual_cue": "phone_amber_dot",
			"motion_intensity": 0.20,
			"family_boundary_safe": true,
			"wechat_thread_id": "qiaoqiao",
			"display_duration_sec": 3.8,
			"weight": 0.8,
		},
		{
			"event_id": "wechat_chime_self",
			"category": "wechat_unread_chime",
			"scenes": ["*"],
			"whisper_text": "传输助手留着昨晚备忘。",
			"audio_bus": "UI",
			"audio_path": "res://assets/audio/sfx/sfx_lamp_click.ogg",
			"volume_db": -14.0,
			"pitch_scale": 1.18,
			"visual_cue": "phone_amber_dot",
			"motion_intensity": 0.18,
			"family_boundary_safe": true,
			"wechat_thread_id": "file_helper",
			"display_duration_sec": 3.8,
			"weight": 0.75,
		},
		{
			"event_id": "wechat_chime_family",
			"category": "wechat_unread_chime",
			"scenes": [
				"scene_02_apt_night_desk",
				"scene_04_dusk_doorway_kitchen",
			],
			"whisper_text": "家里群消息亮了一下。",
			"audio_bus": "UI",
			"audio_path": "res://assets/audio/sfx/sfx_lamp_click.ogg",
			"volume_db": -14.0,
			"pitch_scale": 1.16,
			"visual_cue": "phone_amber_dot",
			"motion_intensity": 0.18,
			"family_boundary_safe": false,
			"wechat_thread_id": "home_voice_f",
			"display_duration_sec": 3.6,
			"weight": 0.6,
		},
	]
