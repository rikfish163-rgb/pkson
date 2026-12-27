extends Node

## Autoload #3: StoryRuntime (no class_name to avoid colliding with the autoload singleton).
## Authoritative owner of WarmthLedgerState, JSON story bundle loading, deterministic
## BranchRouter progression, silence holds (pre_hold_sec / post_hold_sec / establish / aftertaste),
## tactile prop & voice-note completions, and Commit-Before-Publish WarmthLedger persistence.

signal event_entered(event: SceneEventDef)
signal beat_started(beat: DialogueBeat)
signal tactile_resolved(action: TactilePropAction)
signal ledger_updated(state: WarmthLedgerState)
signal journey_ended(state: WarmthLedgerState)
signal beat_silence_started(beat_id: StringName, phase: StringName, duration_sec: float)
signal beat_silence_finished(beat_id: StringName, phase: StringName)
signal prop_state_reverted(stage_id: StringName, prop_id: StringName)
signal voice_note_requested(voice_note: Dictionary)
signal free_roam_window_requested(scene_id: StringName)
signal free_roam_window_entered(scene_id: String)
signal free_roam_window_exited(scene_id: String)
signal v10_mainline_gate_requested(gate_id: StringName)

enum HoldPhase {
	IDLE = 0,
	ESTABLISH_HOLD = 1,
	PRE_HOLD = 2,
	ACTIVE_BEAT = 3,
	POST_HOLD = 4,
	AFTERTASTE_HOLD = 5,
	FREE_ROAM = 6,
	V10_GATE = 7,
}

const STORY_DATA_DIR: String = "res://data/story"
const V10_DATA_DIR: String = "res://data/v10"
const VOICE_BINDINGS_PATH: String = "res://data/audio/story_voice_bindings.json"
const HERO_LINES_MANIFEST_PATH: String = "res://data/audio/hero_lines_manifest.json"
const V10_HERO_LINES_MANIFEST_PATH: String = "res://data/audio/v10_hero_lines_manifest.json"
const V10_ROUTE_TO_ENDING_ID: Dictionary[String, String] = {
	"chen": "ending_01_chen_warm_thermos",
	"zhen": "ending_02_zhen_morning_bun",
	"zhou": "ending_03_zhou_dry_umbrella",
	"qiao": "ending_04_qiao_shared_bowl",
	"gu": "ending_05_gu_quiet_walk",
	"self": "ending_06_self_frozen_wontons",
}
const V10_BOUNDARY_ENDING_ID: String = "ending_07_boundary_protected_dawn"
const V10_SILENCE_ENDING_ID: String = "ending_08_pure_silence_keepsake"
const V10_FREE_ROAM_EVENTS: Array[StringName] = [
	&"P0_STORE", &"A1_HOT_MEAL", &"A2_HANDS", &"act3_being_loved", &"act4_love_others",
]
const V10_MAINLINE_GATES_AFTER_EVENT: Dictionary[StringName, Array] = {
	&"P0_DOOR": [&"prologue_extension"],
	&"A1_SAVE_TOMORROW": [&"act1_deep_evening"],
	&"A2_RETURN": [&"act2_blackout_encounter"],
	&"act3_being_loved": [&"act3_dusk_care"],
	&"act4_love_others": [&"act4_morning_gesture", &"epilogue_afterglow"],
}
const BEAT_FILES: PackedStringArray = [
	"beats_prologue.json",
	"beats_act1.json",
	"beats_act2.json",
	"beats_act3.json",
	"beats_act4.json",
]

var _router: BranchRouter = BranchRouter.new()
var _store: WarmthLedger = WarmthLedger.new()
var _manifest: StoryManifest = StoryManifest.new()
var _state: WarmthLedgerState = WarmthLedgerState.new()

var _events_by_id: Dictionary[StringName, SceneEventDef] = {}
var _event_dicts_by_id: Dictionary[StringName, Dictionary] = {}
var _event_order: Array[StringName] = []
var _event_aliases: Dictionary[StringName, StringName] = {}
var _chapters: Array[Dictionary] = []
var _scenes_meta: Dictionary[StringName, Dictionary] = {}
var _routes_meta: Dictionary[StringName, Dictionary] = {}
var _strings: Dictionary[StringName, String] = {}
var _voice_notes: Dictionary[StringName, Dictionary] = {}
var _voice_bindings: Dictionary[String, Dictionary] = {}
var _v10_registry: V10ContentRegistry = null
var _v10_epilogues: Dictionary[String, Dictionary] = {}
var _v10_interludes: Dictionary[String, Dictionary] = {}
var _v10_loaded: bool = false
var _in_free_roam_window: bool = false
var _free_roam_scene_id: String = ""
var _paused_hold_was_processing: bool = false
var _v10_mainline_bridge_enabled: bool = true
var _v10_waiting_gate_id: StringName = &""

var _current_event: SceneEventDef = null
var _playable_beats: Array[DialogueBeat] = []
var _beat_dicts_by_id: Dictionary[StringName, Dictionary] = {}
var _current_beat_index: int = -1
var _current_beat: DialogueBeat = null
var _pending_jump_beat_id: StringName = &""

var _completed_event_actions: Array[StringName] = []
var _resolved_choice_beats: Array[StringName] = []
var _resolved_voice_beats: Array[StringName] = []

var _phase: HoldPhase = HoldPhase.IDLE
var _hold_remaining_sec: float = 0.0
var _active_hold_phase_name: StringName = &""
var _instant_holds_for_tests: bool = false
var _bundle_loaded: bool = false
var _configured_externally: bool = false


func _ready() -> void:
	set_process(false)
	var args: PackedStringArray = OS.get_cmdline_args()
	args.append_array(OS.get_cmdline_user_args())
	var mem_only: bool = ("--memory-only" in args) or ("--smoke-test" in args)
	_store.configure(WarmthLedger.DEFAULT_BASE_DIR, mem_only)
	if not _configured_externally:
		load_voice_bindings()
		load_story_bundle(STORY_DATA_DIR)
		load_v10_content(V10_DATA_DIR)


func _exit_tree() -> void:
	prepare_shutdown()
	_release_cached_resources()


func _process(delta: float) -> void:
	if _phase == HoldPhase.IDLE or _phase == HoldPhase.ACTIVE_BEAT:
		return
	step_holds(delta)


## Deterministic hold advancement (called by _process and directly by headless tests).
func step_holds(delta_sec: float) -> void:
	if not is_in_silence_hold():
		return
	if delta_sec < 0.0:
		return
	_hold_remaining_sec -= delta_sec
	if _hold_remaining_sec > 0.0:
		return
	_hold_remaining_sec = 0.0
	var finished_phase: HoldPhase = _phase
	set_process(false)
	var beat_id: StringName = _current_beat.beat_id if _current_beat != null else (&"" if _current_event == null else _current_event.event_id)
	var phase_tag: StringName = _active_hold_phase_name
	_active_hold_phase_name = &""
	beat_silence_finished.emit(beat_id, phase_tag)

	match finished_phase:
		HoldPhase.ESTABLISH_HOLD:
			_begin_beat_at_index(0)
		HoldPhase.PRE_HOLD:
			_activate_current_beat()
		HoldPhase.POST_HOLD:
			_advance_after_post_hold()
		HoldPhase.AFTERTASTE_HOLD:
			_open_free_roam_or_transition()


func configure(manifest: StoryManifest, store: WarmthLedger) -> void:
	_configured_externally = true
	_manifest = manifest if manifest != null else StoryManifest.new()
	if store != null:
		_store = store
	_rebuild_manifest_indices()


func set_instant_holds_for_tests(enabled: bool) -> void:
	_instant_holds_for_tests = enabled


func load_story_bundle(base_dir: String = STORY_DATA_DIR) -> bool:
	_events_by_id.clear()
	_event_dicts_by_id.clear()
	_event_order.clear()
	_event_aliases.clear()
	_chapters.clear()
	_scenes_meta.clear()
	_routes_meta.clear()
	_strings.clear()
	_voice_notes.clear()
	if _voice_bindings.is_empty():
		load_voice_bindings()
	_manifest = StoryManifest.new()

	var loaded_any: bool = false

	# 1. Load master string table first.
	var strings_path: String = base_dir.path_join("strings_zh.json")
	var strings_data: Variant = _read_json_file(strings_path)
	if strings_data is Dictionary:
		_ingest_strings_recursive(strings_data as Dictionary, "")
		loaded_any = true

	# 2. Load chapters registry.
	var chapters_path: String = base_dir.path_join("chapters.json")
	var chapters_data: Variant = _read_json_file(chapters_path)
	if chapters_data is Dictionary:
		_ingest_chapters(chapters_data as Dictionary)
		loaded_any = true

	# 3. Load all act beat JSONs (supporting both multi-event and single-event schemas).
	for filename: String in BEAT_FILES:
		var file_path: String = base_dir.path_join(filename)
		var parsed: Variant = _read_json_file(file_path)
		if parsed is Dictionary:
			_ingest_story_file(parsed as Dictionary)
			loaded_any = true

	if _manifest.start_event_id == &"" and not _event_order.is_empty():
		_manifest.start_event_id = _event_order[0]
	if _manifest.finale_event_id == &"" and not _event_order.is_empty():
		_manifest.finale_event_id = _event_order[_event_order.size() - 1]

	_router.configure_events(_events_by_id)
	_bundle_loaded = loaded_any
	return loaded_any


func start_new(
	run_mode: NarrativeTypes.RunMode = NarrativeTypes.RunMode.FULL_RUN,
	cast_seed: int = 104729,
	slot_id: StringName = &"slot_1"
) -> void:
	_reset_runtime_cursors()
	_state = WarmthLedgerState.new()
	_state.slot_id = slot_id
	_state.run_mode = run_mode
	_state.profile.cast_seed = cast_seed
	var start_id: StringName = _resolve_start_event_id(run_mode)
	_state.current_event_id = start_id
	_commit_and_publish()
	if start_id != &"":
		_enter_event(start_id)


func continue_saved(slot_id: StringName = &"slot_1") -> bool:
	if not _store.has_save(slot_id):
		return false
	_reset_runtime_cursors()
	_state = _store.load_state(slot_id)
	ledger_updated.emit(snapshot())
	var resume_id: StringName = _state.current_event_id
	if resume_id == &"" or not _has_event(resume_id):
		resume_id = _resolve_start_event_id(_state.run_mode)
	var pending_gate: StringName = _pending_started_v10_gate_for_event(resume_id)
	if _can_run_v10_mainline() and pending_gate != &"":
		_restore_v10_gate_context(resume_id, pending_gate)
		v10_mainline_gate_requested.emit(pending_gate)
		return true
	if resume_id != &"":
		_enter_event(resume_id)
	return true


func has_save(slot_id: StringName = &"slot_1") -> bool:
	return _store.has_save(slot_id)


func snapshot() -> WarmthLedgerState:
	return _state.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as WarmthLedgerState


func submit_choice(choice_id: StringName) -> void:
	if _current_event == null or _current_beat == null or choice_id == &"":
		return
	if _phase != HoldPhase.ACTIVE_BEAT:
		return
	if _resolved_choice_beats.has(_current_beat.beat_id):
		return

	var chosen: BeatChoice = _find_choice(_current_beat, choice_id)
	if chosen == null:
		return

	_resolved_choice_beats.append(_current_beat.beat_id)
	_apply_choice_consequences(chosen)
	_commit_and_publish()

	_pending_jump_beat_id = chosen.jump_to_beat_id
	_enter_post_hold()


func submit_prop_action(action_id: StringName) -> void:
	if _current_event == null or action_id == &"" or _phase == HoldPhase.FREE_ROAM:
		return
	if _completed_event_actions.has(action_id):
		return

	var action: TactilePropAction = _find_action(_current_event, action_id)
	if action == null:
		return

	_completed_event_actions.append(action_id)
	_apply_prop_action_consequences(action)
	_commit_and_publish()
	tactile_resolved.emit(action)

	if action.reaction_beat_id != &"" and _find_beat_index(action.reaction_beat_id) >= 0:
		if _phase == HoldPhase.ACTIVE_BEAT:
			_pending_jump_beat_id = action.reaction_beat_id
			_enter_post_hold()
		else:
			_pending_jump_beat_id = action.reaction_beat_id


func submit_voice_response(beat_id: StringName) -> void:
	if _current_event == null or _current_beat == null:
		return
	var target_id: StringName = beat_id if beat_id != &"" else _current_beat.beat_id
	if _current_beat.beat_id != target_id:
		return
	if _resolved_voice_beats.has(target_id):
		return

	_resolved_voice_beats.append(target_id)
	_state.profile.set_flag(StringName("voice_responded_" + String(target_id)))
	_state.state_epoch += 1
	_commit_and_publish()

	if _phase == HoldPhase.ACTIVE_BEAT and _current_beat.choices.is_empty():
		_enter_post_hold()


func submit_voice_note_completed(cue_id: StringName, listen_state: StringName = &"finished") -> void:
	if _current_beat == null or _current_beat.voice_cue == null or _phase != HoldPhase.ACTIVE_BEAT:
		return
	if cue_id != &"" and _current_beat.voice_cue.cue_id != cue_id:
		return
	if _current_beat.has_meta(&"voice_note"):
		match listen_state:
			&"finished":
				_state.profile.set_flag(&"voice_listened")
			&"paused_at_3s", &"partial":
				_state.profile.set_flag(&"voice_paused_at_3s")
			&"replayed":
				_state.profile.set_flag(&"voice_listened")
				_state.profile.set_flag(&"voice_replayed")
	if cue_id != &"":
		_state.profile.set_flag(StringName("heard_" + String(cue_id)))
	_state.state_epoch += 1
	_commit_and_publish()

	# Per §5.3: voice_finished advances ONLY a linear voice-backed beat; never skips choices or silence.
	if _current_beat.choices.is_empty() and listen_state == &"finished":
		_enter_post_hold()


func advance_beat() -> void:
	if _current_event == null:
		return
	if _phase == HoldPhase.FREE_ROAM and not _in_free_roam_window:
		_transition_after_event()
		return
	if _phase != HoldPhase.ACTIVE_BEAT:
		return
	if _current_beat == null:
		finish_current_event()
		return
	# Never auto-skip a beat that requires a player choice.
	if not _current_beat.choices.is_empty() and not _resolved_choice_beats.has(_current_beat.beat_id):
		return
	_enter_post_hold()


func finish_current_event() -> void:
	if _current_event == null:
		return
	if not _can_finish_event(_current_event):
		return
	if _phase == HoldPhase.AFTERTASTE_HOLD or _phase == HoldPhase.FREE_ROAM:
		return
	var hold: float = 0.0 if _instant_holds_for_tests else maxf(0.0, _current_event.aftertaste_hold_sec)
	if hold > 0.0:
		_begin_hold(HoldPhase.AFTERTASTE_HOLD, &"aftertaste", hold, _current_event.event_id)
	else:
		_open_free_roam_or_transition()


func delete_moment(moment_id: StringName) -> void:
	if moment_id == &"":
		return
	var res: Dictionary[String, Variant] = _store.remove_moment_and_save(_state, moment_id)
	if bool(res.get("ok", false)):
		ledger_updated.emit(snapshot())
		var reverted_key: String = String(res.get("reverted_prop_key", ""))
		if not reverted_key.is_empty() and reverted_key.contains(":"):
			var parts: PackedStringArray = reverted_key.split(":", false, 1)
			if parts.size() == 2:
				prop_state_reverted.emit(StringName(parts[0]), StringName(parts[1]))


func lock_family_boundary() -> void:
	if _state.profile == null:
		_state.profile = ImplicitProfile.new()
	if _state.profile.family_boundary_locked:
		return
	_state.profile.lock_family_boundary()
	_state.state_epoch += 1
	_commit_and_publish()


func record_keepsake_exit(exit_id: StringName) -> void:
	if exit_id == &"":
		return
	_state.completed_exit_id = exit_id
	_state.journey_completed = true
	_state.state_epoch += 1
	_commit_and_publish()
	journey_ended.emit(snapshot())


func prepare_shutdown() -> void:
	_phase = HoldPhase.IDLE
	_hold_remaining_sec = 0.0
	_active_hold_phase_name = &""
	_in_free_roam_window = false
	_free_roam_scene_id = ""
	_v10_waiting_gate_id = &""
	_paused_hold_was_processing = false
	set_process(false)
	if _state != null and _state.current_event_id != &"":
		_store.save_state(_state)


func _release_cached_resources() -> void:
	_current_beat = null
	_current_event = null
	_playable_beats.clear()
	_events_by_id.clear()
	_event_dicts_by_id.clear()
	_event_order.clear()
	_event_aliases.clear()
	_beat_dicts_by_id.clear()
	_chapters.clear()
	_scenes_meta.clear()
	_routes_meta.clear()
	_strings.clear()
	_voice_notes.clear()
	_voice_bindings.clear()
	_v10_epilogues.clear()
	_v10_interludes.clear()
	_v10_loaded = false
	if _v10_registry != null:
		_v10_registry.clear()
		_v10_registry = null
	_in_free_roam_window = false
	_free_roam_scene_id = ""
	_v10_waiting_gate_id = &""
	_paused_hold_was_processing = false
	_completed_event_actions.clear()
	_resolved_choice_beats.clear()
	_resolved_voice_beats.clear()
	_manifest = null
	_router = null
	_store = null
	_state = null


## Loads v10 modular content via V10ContentRegistry plus 8 epilogue bundles and quiet interludes.
func load_v10_content(base_dir: String = V10_DATA_DIR) -> Dictionary:
	var target_dir: String = base_dir.strip_edges()
	if target_dir.is_empty():
		target_dir = V10_DATA_DIR
	if _v10_registry == null:
		_v10_registry = V10ContentRegistry.new(target_dir)
	else:
		_v10_registry.set_base_dir(target_dir)
	var summary: Dictionary = _v10_registry.load_all()
	_load_v10_epilogues_from_dir(target_dir.path_join("epilogue"))
	_load_v10_interludes_from_dir(target_dir.path_join("interludes"))
	_v10_loaded = true
	summary["epilogues_count"] = _v10_epilogues.size()
	summary["interludes_count"] = _v10_interludes.size()
	return summary


func get_v10_registry() -> V10ContentRegistry:
	_ensure_v10_loaded()
	return _v10_registry


func set_v10_mainline_bridge_enabled(enabled: bool) -> void:
	_v10_mainline_bridge_enabled = enabled


func is_v10_mainline_bridge_enabled() -> bool:
	return _v10_mainline_bridge_enabled


func is_waiting_v10_mainline_gate() -> bool:
	return _phase == HoldPhase.V10_GATE and _v10_waiting_gate_id != &""


func get_waiting_v10_mainline_gate_id() -> StringName:
	return _v10_waiting_gate_id


func has_v10_gate_completed(gate_id: StringName) -> bool:
	if _state == null or _state.profile == null or gate_id == &"":
		return false
	return _state.profile.has_flag(StringName("v10_gate_done_" + String(gate_id)))


func has_v10_chapter_completed(chapter_id: String) -> bool:
	if _state == null or _state.profile == null:
		return false
	var clean_id: String = chapter_id.strip_edges()
	if clean_id.is_empty():
		return false
	return _state.profile.has_flag(StringName("v10_chapter_done_" + clean_id))


func apply_v10_mainline_beat_effects(beat_data: Dictionary, chapter_id: String = "") -> void:
	if _state == null or _state.profile == null or beat_data.is_empty():
		return
	var profile: ImplicitProfile = _state.profile
	var changed: bool = false
	if bool(beat_data.get("locks_family_boundary", false)) and not profile.family_boundary_locked:
		profile.lock_family_boundary()
		changed = true
	var raw_flags: Variant = beat_data.get("sets_flags", [])
	if raw_flags is Array:
		for flag_var: Variant in (raw_flags as Array):
			var flag_name: String = String(flag_var).strip_edges()
			if flag_name.is_empty():
				continue
			var sn: StringName = StringName(flag_name)
			if not profile.has_flag(sn):
				profile.set_flag(sn)
				changed = true
	var raw_boundaries: Variant = beat_data.get("sets_boundaries", [])
	if raw_boundaries is Array:
		for boundary_var: Variant in (raw_boundaries as Array):
			var boundary_name: String = String(boundary_var).strip_edges()
			if boundary_name.is_empty():
				continue
			var bsn: StringName = StringName(boundary_name)
			if not profile.has_boundary(bsn):
				profile.set_boundary(bsn)
				changed = true
	var deltas_raw: Variant = beat_data.get("pillar_deltas", {})
	if deltas_raw is Dictionary and not (deltas_raw as Dictionary).is_empty():
		var deltas: Dictionary = deltas_raw as Dictionary
		for raw_key: Variant in deltas.keys():
			var delta: float = float(deltas[raw_key])
			if not is_zero_approx(delta):
				profile.apply_pillar_delta(_parse_pillar_enum(raw_key), delta)
				changed = true
	if changed:
		_state.state_epoch += 1
		_commit_and_publish()


func apply_v10_mainline_choice(
	choice_id: StringName,
	choice_data: Dictionary,
	chapter_id: String = ""
) -> void:
	if _state == null or _state.profile == null or choice_id == &"" or choice_data.is_empty():
		return
	var profile: ImplicitProfile = _state.profile
	if bool(choice_data.get("locks_family_boundary", false)):
		profile.lock_family_boundary()

	var raw_flags: Variant = choice_data.get("sets_flags", [])
	if raw_flags is Array:
		for flag_var: Variant in (raw_flags as Array):
			var flag_name: String = String(flag_var).strip_edges()
			if not flag_name.is_empty():
				profile.set_flag(StringName(flag_name))
	var raw_boundaries: Variant = choice_data.get("sets_boundaries", [])
	if raw_boundaries is Array:
		for boundary_var: Variant in (raw_boundaries as Array):
			var boundary_name: String = String(boundary_var).strip_edges()
			if not boundary_name.is_empty():
				profile.set_boundary(StringName(boundary_name))

	var deltas_raw: Variant = choice_data.get("pillar_deltas", {})
	if deltas_raw is Dictionary:
		var deltas: Dictionary = deltas_raw as Dictionary
		for raw_key: Variant in deltas.keys():
			var pillar: NarrativeTypes.EmotionalPillar = _parse_pillar_enum(raw_key)
			profile.apply_pillar_delta(pillar, float(deltas[raw_key]))

	var sets_state_raw: Variant = choice_data.get("sets_state", {})
	if sets_state_raw is Dictionary:
		_apply_qualitative_state_map(sets_state_raw as Dictionary)

	if not chapter_id.strip_edges().is_empty():
		profile.set_flag(StringName("v10_choice_" + chapter_id.strip_edges()))
	_state.state_epoch += 1
	_commit_and_publish()


func mark_v10_mainline_chapter_complete(chapter_id: String) -> void:
	if _state == null or _state.profile == null:
		return
	var clean_id: String = chapter_id.strip_edges()
	if clean_id.is_empty():
		return
	var flag_name: StringName = StringName("v10_chapter_done_" + clean_id)
	if _state.profile.has_flag(flag_name):
		return
	_state.profile.set_flag(flag_name)
	_state.state_epoch += 1
	_commit_and_publish()


func resume_v10_mainline_gate(gate_id: StringName) -> void:
	if _phase != HoldPhase.V10_GATE or gate_id == &"" or gate_id != _v10_waiting_gate_id:
		return
	if _state == null or _state.profile == null:
		return
	_v10_waiting_gate_id = &""
	var done_flag: StringName = StringName("v10_gate_done_" + String(gate_id))
	if not _state.profile.has_flag(done_flag):
		_state.profile.set_flag(done_flag)
		_state.state_epoch += 1
		_commit_and_publish()
	_phase = HoldPhase.IDLE
	_transition_after_event()


func enter_free_roam_window(scene_id: String) -> void:
	var target_scene: String = scene_id.strip_edges()
	if target_scene.is_empty() and _current_event != null:
		target_scene = String(_current_event.stage_id)
	if not _in_free_roam_window:
		_paused_hold_was_processing = is_processing()
		set_process(false)
	_in_free_roam_window = true
	_free_roam_scene_id = target_scene
	free_roam_window_entered.emit(_free_roam_scene_id)


func exit_free_roam_window() -> void:
	if not _in_free_roam_window:
		return
	var exited_scene: String = _free_roam_scene_id
	_in_free_roam_window = false
	_free_roam_scene_id = ""
	var resume_hold: bool = _paused_hold_was_processing and is_in_silence_hold() and _hold_remaining_sec > 0.0
	_paused_hold_was_processing = false
	if resume_hold:
		set_process(true)
	free_roam_window_exited.emit(exited_scene)


func is_in_free_roam_window() -> bool:
	return _in_free_roam_window


func get_free_roam_scene_id() -> String:
	return _free_roam_scene_id


func get_v10_route_callbacks(prop_id: String = "") -> Array[Dictionary]:
	_ensure_v10_loaded()
	if _v10_registry == null:
		return []
	var route_str: String = String(active_route())
	var locked: bool = is_family_boundary_locked()
	var raw_list: Array[Dictionary] = _v10_registry.get_callbacks_for(route_str, prop_id, locked)
	if not locked:
		return raw_list
	var filtered: Array[Dictionary] = []
	for entry: Dictionary in raw_list:
		if _is_v10_entry_allowed_under_lock(entry):
			filtered.append(entry)
	return filtered


func get_v10_vignettes(scene_id: String = "") -> Array[Dictionary]:
	_ensure_v10_loaded()
	if _v10_registry == null:
		return []
	var locked: bool = is_family_boundary_locked()
	var target_scene: String = scene_id.strip_edges()
	var raw_list: Array[Dictionary] = (
		_v10_registry.get_vignettes(locked)
		if target_scene.is_empty()
		else _v10_registry.get_vignettes_for_scene(target_scene, locked)
	)
	if not locked:
		return raw_list
	var filtered: Array[Dictionary] = []
	for entry: Dictionary in raw_list:
		if _is_v10_entry_allowed_under_lock(entry):
			filtered.append(entry)
	return filtered


func get_v10_interlude(route_id: String = "") -> Dictionary:
	_ensure_v10_loaded()
	var target_route: String = route_id.strip_edges().to_lower()
	if target_route.is_empty():
		target_route = String(active_route()).to_lower()
	var locked: bool = is_family_boundary_locked()
	var chosen: Dictionary = {}
	if _v10_interludes.has(target_route):
		chosen = _v10_interludes[target_route]
	elif _v10_registry != null and _v10_registry.has_method("get_interlude"):
		var reg_raw: Variant = _v10_registry.call("get_interlude", target_route, locked)
		if reg_raw is Dictionary:
			chosen = reg_raw as Dictionary
	if chosen.is_empty():
		return {}
	if locked and not _is_v10_entry_allowed_under_lock(chosen):
		if _v10_interludes.has("self"):
			chosen = _v10_interludes["self"]
		else:
			return {}
	return _sanitize_v10_bundle_for_lock(chosen.duplicate(true), locked)


func get_v10_expanded_route(route_id: String = "") -> Dictionary:
	_ensure_v10_loaded()
	if _v10_registry == null:
		return {}
	var target_route: String = route_id.strip_edges().to_lower()
	if target_route.is_empty():
		target_route = String(active_route()).to_lower()
	var doc: Dictionary = _v10_registry.get_expanded_route(target_route)
	if doc.is_empty():
		return {}
	return _sanitize_v10_bundle_for_lock(doc, is_family_boundary_locked())


func get_v10_epilogue_bundle(ending_id: String = "") -> Dictionary:
	_ensure_v10_loaded()
	var locked: bool = is_family_boundary_locked()
	var requested: String = ending_id.strip_edges()
	var chosen: Dictionary = {}

	if not requested.is_empty() and _v10_epilogues.has(requested):
		var direct: Dictionary = _v10_epilogues[requested]
		if not locked or _is_v10_entry_allowed_under_lock(direct):
			chosen = direct

	if chosen.is_empty():
		var target_id: String = _resolve_v10_ending_id(locked)
		if _v10_epilogues.has(target_id):
			chosen = _v10_epilogues[target_id]

	if chosen.is_empty():
		var route_str: String = String(active_route()).to_lower()
		for k: String in _v10_epilogues.keys():
			var cand: Dictionary = _v10_epilogues[k]
			if locked and not _is_v10_entry_allowed_under_lock(cand):
				continue
			if String(cand.get("route_id", "")).to_lower() == route_str:
				chosen = cand
				break

	if chosen.is_empty():
		for k: String in _v10_epilogues.keys():
			var fallback_cand: Dictionary = _v10_epilogues[k]
			if not locked or _is_v10_entry_allowed_under_lock(fallback_cand):
				chosen = fallback_cand
				break

	if chosen.is_empty():
		return {}
	return _sanitize_v10_bundle_for_lock(chosen.duplicate(true), locked)


func get_v10_all_epilogue_bundles() -> Array[Dictionary]:
	_ensure_v10_loaded()
	var locked: bool = is_family_boundary_locked()
	var keys: PackedStringArray = PackedStringArray()
	for k: String in _v10_epilogues.keys():
		keys.append(k)
	keys.sort()
	var out: Array[Dictionary] = []
	for k: String in keys:
		var cand: Dictionary = _v10_epilogues[k]
		if locked and not _is_v10_entry_allowed_under_lock(cand):
			continue
		out.append(_sanitize_v10_bundle_for_lock(cand.duplicate(true), locked))
	return out


func get_v10_postcard_for_route(route_id: String = "") -> Dictionary:
	_ensure_v10_loaded()
	var target_route: String = route_id.strip_edges().to_lower()
	if target_route.is_empty():
		target_route = String(active_route()).to_lower()
	var locked: bool = is_family_boundary_locked()
	for key: String in _v10_epilogues.keys():
		var doc: Dictionary = _v10_epilogues[key]
		if not doc.has("postcard_id"):
			continue
		if String(doc.get("route_id", "")).strip_edges().to_lower() != target_route:
			continue
		if locked and not _is_v10_entry_allowed_under_lock(doc):
			return {}
		return _sanitize_v10_bundle_for_lock(doc.duplicate(true), locked)
	return {}


func _ensure_v10_loaded() -> void:
	if _v10_loaded and _v10_registry != null:
		return
	load_v10_content(V10_DATA_DIR)


func _resolve_v10_ending_id(locked: bool) -> String:
	if locked:
		return V10_BOUNDARY_ENDING_ID
	if _state != null and _state.profile != null:
		if _state.profile.has_flag(&"pure_silence_run") or _state.completed_exit_id == &"EXIT_QUIET_KEEP":
			return V10_SILENCE_ENDING_ID
	var route_str: String = String(active_route()).to_lower()
	if V10_ROUTE_TO_ENDING_ID.has(route_str):
		return V10_ROUTE_TO_ENDING_ID[route_str]
	return V10_ROUTE_TO_ENDING_ID["self"]


func _load_v10_epilogues_from_dir(dir_path: String) -> void:
	_v10_epilogues.clear()
	for path: String in _list_dir_json_paths(dir_path):
		var raw: Variant = _read_json_file(path)
		if raw is Dictionary:
			var doc: Dictionary = raw as Dictionary
			var eid: String = String(doc.get("ending_id", path.get_file().get_basename())).strip_edges()
			if not eid.is_empty():
				_v10_epilogues[eid] = doc


func _load_v10_interludes_from_dir(dir_path: String) -> void:
	_v10_interludes.clear()
	for path: String in _list_dir_json_paths(dir_path):
		var raw: Variant = _read_json_file(path)
		if raw is Dictionary:
			var doc: Dictionary = raw as Dictionary
			var rid: String = String(doc.get("route_id", "")).strip_edges().to_lower()
			var iid: String = String(doc.get("interlude_id", path.get_file().get_basename())).strip_edges().to_lower()
			if not rid.is_empty():
				_v10_interludes[rid] = doc
			if not iid.is_empty():
				_v10_interludes[iid] = doc


func _list_dir_json_paths(dir_path: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if dir_path.is_empty() or not DirAccess.dir_exists_absolute(dir_path):
		return out
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return out
	if dir.list_dir_begin() != OK:
		return out
	while true:
		var fname: String = dir.get_next()
		if fname.is_empty():
			break
		if fname.begins_with(".") or dir.current_is_dir():
			continue
		if fname.ends_with(".json"):
			out.append(dir_path.path_join(fname))
	dir.list_dir_end()
	out.sort()
	return out


func _is_v10_entry_allowed_under_lock(entry: Dictionary) -> bool:
	if entry.has("family_boundary_safe") and entry["family_boundary_safe"] is bool:
		if not bool(entry["family_boundary_safe"]):
			return false
	if entry.has("boundary_safe") and entry["boundary_safe"] is bool:
		if not bool(entry["boundary_safe"]):
			return false
	if bool(entry.get("is_family_reconcile_prompt", false)):
		return false
	if _router != null and _state != null and _state.profile != null:
		for key_name: String in ["speaker_voice_key", "character_voice_key", "voice_key"]:
			var raw_v: Variant = entry.get(key_name, null)
			if raw_v is String and not (raw_v as String).is_empty():
				if not _router.is_voice_key_allowed(StringName(raw_v as String), _state.profile):
					return false
	return true


func _sanitize_v10_bundle_for_lock(doc: Dictionary, locked: bool) -> Dictionary:
	if not locked:
		return doc
	for arr_key: String in ["beats", "letter_templates", "gesture_ribbon_reflections", "golden_ribbon_reflections"]:
		var raw_arr: Variant = doc.get(arr_key, null)
		if raw_arr is Array:
			var kept: Array = []
			for item: Variant in (raw_arr as Array):
				if item is Dictionary:
					var item_d: Dictionary = item as Dictionary
					if not _is_v10_entry_allowed_under_lock(item_d):
						continue
					if item_d.has("boundary_alt_text") and not String(item_d["boundary_alt_text"]).is_empty():
						item_d["subtitle"] = String(item_d["boundary_alt_text"])
						if item_d.has("line_text"):
							item_d["line_text"] = String(item_d["boundary_alt_text"])
				kept.append(item)
			doc[arr_key] = kept
	return doc


## Loads real multi-age voice OGG bindings from hero_lines_manifest.json and
## story_voice_bindings.json (when present) so every beat resolves a real packaged OGG.
func load_voice_bindings(
	bindings_path: String = VOICE_BINDINGS_PATH,
	hero_manifest_path: String = HERO_LINES_MANIFEST_PATH,
	replacement_manifest_path: String = V10_HERO_LINES_MANIFEST_PATH
) -> int:
	_voice_bindings.clear()
	var count: int = 0
	var hero_raw: Variant = _read_json_file(hero_manifest_path)
	if hero_raw is Dictionary:
		count += _ingest_voice_binding_doc(hero_raw as Dictionary)
	var bind_raw: Variant = _read_json_file(bindings_path)
	if bind_raw is Dictionary:
		count += _ingest_voice_binding_doc(bind_raw as Dictionary)
	var replacements: Variant = _read_json_file(replacement_manifest_path)
	if replacements is Dictionary:
		for entry: Dictionary in replacements.get("voices", []):
			if entry.get("category") == "secondary_beat_replacement":
				var cue_key: String = String(entry["script_cue_id"]).to_lower()
				if _voice_bindings.has(cue_key):
					_voice_bindings[cue_key] = entry
					var beat_key: String = String(entry["target_beat_id"]).to_lower()
					_voice_bindings[beat_key] = entry
	return count


func resolve_voice_binding(cue_id: StringName, beat_id: StringName = &"") -> Dictionary:
	var candidates: Array[String] = []
	if cue_id != &"":
		var c_low: String = String(cue_id).strip_edges().to_lower()
		candidates.append(c_low)
		if c_low.begins_with("vc_"):
			candidates.append(c_low.substr(3))
		elif c_low.begins_with("vo_"):
			candidates.append(c_low.substr(3))
	if beat_id != &"":
		candidates.append(String(beat_id).strip_edges().to_lower())

	var locked: bool = is_family_boundary_locked()
	for key: String in candidates:
		if not _voice_bindings.has(key):
			continue
		var entry: Dictionary = _voice_bindings[key]
		if locked:
			if bool(entry.get("family_boundary_excluded", false)):
				continue
			var speaker: StringName = StringName(String(entry.get("speaker_branch_id", entry.get("character_voice_key", ""))))
			if _router != null and not _router.is_voice_key_allowed(speaker, _state.profile):
				continue
		return entry.duplicate(true)
	return {}


func get_voice_binding_count() -> int:
	return _voice_bindings.size()


func current_event() -> SceneEventDef:
	return _current_event


func current_beat() -> DialogueBeat:
	return _current_beat


func active_route() -> StringName:
	return _router.resolve_relational_route(_state.profile)


func active_six_track() -> StringName:
	return _router.resolve_six_track(_state.profile)


func is_family_boundary_locked() -> bool:
	return _state.profile != null and _state.profile.family_boundary_locked


func is_in_silence_hold() -> bool:
	return _phase == HoldPhase.ESTABLISH_HOLD \
		or _phase == HoldPhase.PRE_HOLD \
		or _phase == HoldPhase.POST_HOLD \
		or _phase == HoldPhase.AFTERTASTE_HOLD


func get_router() -> BranchRouter:
	return _router


func get_manifest() -> StoryManifest:
	return _manifest


func get_chapters() -> Array[Dictionary]:
	return _chapters.duplicate(true)


func get_strings_table() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	for k: StringName in _strings.keys():
		out[String(k)] = _strings[k]
	return out


func get_scene_info(scene_id: StringName) -> Dictionary:
	if _scenes_meta.has(scene_id):
		return (_scenes_meta[scene_id] as Dictionary).duplicate(true)
	return {}


func get_route_carryout_phrase(route_id: StringName = &"") -> String:
	var route: StringName = route_id if route_id != &"" else active_route()
	if _routes_meta.has(route):
		var meta: Dictionary = _routes_meta[route]
		var key_str: String = String(meta.get("default_carryout_key", ""))
		if not key_str.is_empty():
			var resolved: String = resolve_text(StringName(key_str), "")
			if not resolved.is_empty():
				return resolved
	var fallback_key: StringName = StringName("carryout.route." + String(route))
	return resolve_text(fallback_key, "今晚先睡，给明早留杯温水。")


func get_carryout_phrase_options() -> Array[String]:
	var out: Array[String] = []
	var primary_phrase: String = get_route_carryout_phrase(active_route())
	if not primary_phrase.is_empty():
		out.append(primary_phrase)
	var short_keys: Array[StringName] = [
		&"carryout.short.received",
		&"carryout.short.still_here",
		&"carryout.short.thanks",
		&"carryout.short.tomorrow",
		&"carryout.short.sleep",
	]
	for k: StringName in short_keys:
		var line: String = resolve_text(k, "")
		if not line.is_empty() and not out.has(line):
			out.append(line)
	return out


func get_voice_note_def(voice_note_id: StringName) -> Dictionary:
	if _voice_notes.has(voice_note_id):
		return (_voice_notes[voice_note_id] as Dictionary).duplicate(true)
	return {}


func is_bundle_loaded() -> bool:
	return _bundle_loaded


func resolve_text(key: StringName, fallback: String = "") -> String:
	if key != &"" and _strings.has(key):
		return _strings[key]
	return fallback


func _enter_event(event_id: StringName) -> void:
	var resolved_id: StringName = _resolve_event_id(event_id)
	if resolved_id == &"" or not _events_by_id.has(resolved_id):
		_complete_journey()
		return

	var ev: SceneEventDef = _events_by_id[resolved_id]
	if not _router.is_event_allowed(ev, _state.profile):
		var skipped_next: StringName = _select_next_event_id(ev)
		if skipped_next != &"" and skipped_next != resolved_id:
			_enter_event(skipped_next)
		else:
			_complete_journey()
		return

	_current_event = ev
	_completed_event_actions.clear()
	_resolved_choice_beats.clear()
	_resolved_voice_beats.clear()
	_pending_jump_beat_id = &""
	_v10_waiting_gate_id = &""
	_current_beat = null
	_current_beat_index = -1

	_state.current_event_id = ev.event_id
	_state.current_day = clampi(ev.day_index, 1, 30)
	if not _state.visited_events.has(ev.event_id):
		_state.visited_events.append(ev.event_id)
	_state.state_epoch += 1
	_commit_and_publish()

	# Choices and tactile actions can unlock later beats in this same event.
	_playable_beats.assign(ev.beats)
	if _state.run_mode == NarrativeTypes.RunMode.SHOWCASE_SLICE:
		_playable_beats = _filter_showcase_beats(_playable_beats)

	event_entered.emit(ev)

	if _playable_beats.is_empty():
		finish_current_event()
		return

	var establish_sec: float = 0.0 if _instant_holds_for_tests else maxf(0.0, ev.establish_hold_sec)
	if establish_sec > 0.0:
		_begin_hold(HoldPhase.ESTABLISH_HOLD, &"establish", establish_sec, ev.event_id)
	else:
		_begin_beat_at_index(0)


func _begin_beat_at_index(idx: int) -> void:
	if _current_event == null:
		return
	while idx < _playable_beats.size():
		var candidate: DialogueBeat = _playable_beats[idx]
		if _router.is_beat_allowed(candidate, _state.profile):
			_current_beat_index = idx
			_current_beat = candidate
			var pre_sec: float = 0.0 if _instant_holds_for_tests else maxf(0.0, candidate.pre_hold_sec)
			if pre_sec > 0.0:
				_begin_hold(HoldPhase.PRE_HOLD, &"pre_hold", pre_sec, candidate.beat_id)
			else:
				_activate_current_beat()
			return
		idx += 1
	finish_current_event()


func _activate_current_beat() -> void:
	if _current_beat == null:
		finish_current_event()
		return
	_enrich_beat_voice_cue(_current_beat)
	_phase = HoldPhase.ACTIVE_BEAT
	_hold_remaining_sec = 0.0
	set_process(false)
	beat_started.emit(_current_beat)

	if _current_beat.has_meta(&"voice_note"):
		var vn_raw: Variant = _current_beat.get_meta(&"voice_note")
		if vn_raw is Dictionary and not (vn_raw as Dictionary).is_empty():
			var note: Dictionary = vn_raw.duplicate(true)
			var replacement: Dictionary = resolve_voice_binding(StringName(note.get("cue_id", "")), _current_beat.beat_id)
			if replacement.get("category") == "secondary_beat_replacement":
				note["duration_sec"] = replacement["duration_sec"]
			voice_note_requested.emit(note)
		elif vn_raw is String and not (vn_raw as String).is_empty():
			var vn_def: Dictionary = get_voice_note_def(StringName(vn_raw as String))
			if not vn_def.is_empty():
				voice_note_requested.emit(vn_def)

	# Pure silence beats with no choices and no voice cue auto-flow into post_hold_sec.
	var is_silence_beat: bool = _current_beat.has_meta(&"silence_beat") and bool(_current_beat.get_meta(&"silence_beat"))
	if is_silence_beat and _current_beat.choices.is_empty() and _current_beat.voice_cue == null:
		_enter_post_hold()


func _enter_post_hold() -> void:
	if _current_beat == null:
		finish_current_event()
		return
	var post_sec: float = 0.0 if _instant_holds_for_tests else maxf(0.0, _current_beat.post_hold_sec)
	if post_sec > 0.0:
		_begin_hold(HoldPhase.POST_HOLD, &"post_hold", post_sec, _current_beat.beat_id)
	else:
		_advance_after_post_hold()


func _advance_after_post_hold() -> void:
	if _current_event == null:
		return
	var explicit_jump: StringName = _pending_jump_beat_id
	_pending_jump_beat_id = &""

	var cur_dict: Dictionary = {}
	if _current_beat != null and _beat_dicts_by_id.has(_current_beat.beat_id):
		cur_dict = _beat_dicts_by_id[_current_beat.beat_id]

	var target_beat_id: StringName = _router.select_next_beat_id(cur_dict, _state.profile, explicit_jump)
	if target_beat_id != &"":
		var jump_idx: int = _find_beat_index(target_beat_id)
		if jump_idx >= 0:
			_begin_beat_at_index(jump_idx)
			return
		# Jump target may reference another event_id directly.
		if _has_event(target_beat_id):
			_enter_event(target_beat_id)
			return

	_begin_beat_at_index(_current_beat_index + 1)


func _open_free_roam_or_transition() -> void:
	if _state.run_mode == NarrativeTypes.RunMode.FULL_RUN \
			and _current_event.event_id in V10_FREE_ROAM_EVENTS \
			and free_roam_window_requested.has_connections():
		_phase = HoldPhase.FREE_ROAM
		free_roam_window_requested.emit(_current_event.stage_id)
		return
	_transition_after_event()


func _can_run_v10_mainline() -> bool:
	return (
		_v10_mainline_bridge_enabled
		and _state != null
		and _state.run_mode == NarrativeTypes.RunMode.FULL_RUN
		and v10_mainline_gate_requested.has_connections()
	)


func _v10_gates_for_event(event_id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	if not V10_MAINLINE_GATES_AFTER_EVENT.has(event_id):
		return out
	var raw_gates: Array = V10_MAINLINE_GATES_AFTER_EVENT[event_id]
	for raw_gate: Variant in raw_gates:
		var gate_id: StringName = StringName(String(raw_gate))
		if gate_id != &"":
			out.append(gate_id)
	return out


func _next_pending_v10_gate_for_event(event_id: StringName) -> StringName:
	if _state == null or _state.profile == null:
		return &""
	for gate_id: StringName in _v10_gates_for_event(event_id):
		if not _state.profile.has_flag(StringName("v10_gate_done_" + String(gate_id))):
			return gate_id
	return &""


func _pending_started_v10_gate_for_event(event_id: StringName) -> StringName:
	if _state == null or _state.profile == null:
		return &""
	for gate_id: StringName in _v10_gates_for_event(event_id):
		var started: bool = _state.profile.has_flag(StringName("v10_gate_started_" + String(gate_id)))
		var done: bool = _state.profile.has_flag(StringName("v10_gate_done_" + String(gate_id)))
		if started and not done:
			return gate_id
	return &""


func _begin_v10_gate_wait(gate_id: StringName) -> void:
	if gate_id == &"" or _state == null or _state.profile == null:
		return
	var started_flag: StringName = StringName("v10_gate_started_" + String(gate_id))
	if not _state.profile.has_flag(started_flag):
		_state.profile.set_flag(started_flag)
		_state.state_epoch += 1
		_commit_and_publish()
	_phase = HoldPhase.V10_GATE
	_v10_waiting_gate_id = gate_id
	_hold_remaining_sec = 0.0
	_active_hold_phase_name = &""
	set_process(false)
	v10_mainline_gate_requested.emit(gate_id)


func _restore_v10_gate_context(event_id: StringName, gate_id: StringName) -> void:
	var resolved: StringName = _resolve_event_id(event_id)
	_current_event = _events_by_id.get(resolved, null) as SceneEventDef
	_playable_beats.clear()
	_current_beat_index = -1
	_current_beat = null
	_pending_jump_beat_id = &""
	_completed_event_actions.clear()
	_resolved_choice_beats.clear()
	_resolved_voice_beats.clear()
	_phase = HoldPhase.V10_GATE
	_v10_waiting_gate_id = gate_id
	_hold_remaining_sec = 0.0
	_active_hold_phase_name = &""
	set_process(false)


func _transition_after_event() -> void:
	if _current_event == null:
		return
	if _current_event.event_id == &"P0_DOOR" or String(_current_event.event_id).to_lower() == "p0_door":
		if _router.evaluate_prologue_family_lock(_state.profile):
			_state.state_epoch += 1
			_commit_and_publish()

	var finished_event: SceneEventDef = _current_event
	if _can_run_v10_mainline():
		var pending_gate: StringName = _next_pending_v10_gate_for_event(finished_event.event_id)
		if pending_gate != &"":
			_begin_v10_gate_wait(pending_gate)
			return
	var next_id: StringName = _select_next_event_id(finished_event)
	if next_id != &"" and next_id != finished_event.event_id and _has_event(next_id):
		_enter_event(next_id)
		return
	_complete_journey()


func _select_next_event_id(event: SceneEventDef) -> StringName:
	if event == null:
		return &""
	var next_id: StringName = _router.select_next(event, _state)
	if next_id != &"":
		var resolved: StringName = _resolve_event_id(next_id)
		if resolved != &"":
			return resolved

	if _event_dicts_by_id.has(event.event_id):
		var ev_dict: Dictionary = _event_dicts_by_id[event.event_id]
		var rules_raw: Variant = ev_dict.get("next_rules", [])
		if rules_raw is Array and not (rules_raw as Array).is_empty():
			var dict_next: StringName = _router.select_next_from_dict_rules(
				rules_raw as Array,
				_state,
				_event_dicts_by_id
			)
			if dict_next != &"":
				var resolved_dict: StringName = _resolve_event_id(dict_next)
				if resolved_dict != &"":
					return resolved_dict
		var fallback_act_next: StringName = StringName(String(ev_dict.get("_next_act_event_id", "")))
		if fallback_act_next != &"":
			var resolved_act: StringName = _resolve_event_id(fallback_act_next)
			if resolved_act != &"":
				return resolved_act

	# Fallback to sequential order if event is not the finale.
	if event.event_id == _manifest.finale_event_id:
		return &""
	var pos: int = _event_order.find(event.event_id)
	if pos >= 0 and pos + 1 < _event_order.size():
		return _event_order[pos + 1]
	return &""


func _complete_journey() -> void:
	_phase = HoldPhase.IDLE
	_hold_remaining_sec = 0.0
	set_process(false)
	_state.journey_completed = true
	if _state.completed_exit_id == &"":
		var exits: Array[StringName] = _router.allowed_exits(_state.profile)
		if not exits.is_empty():
			_state.completed_exit_id = exits[0]
	_state.state_epoch += 1
	_commit_and_publish()
	journey_ended.emit(snapshot())


func _begin_hold(phase: HoldPhase, phase_name: StringName, duration_sec: float, beat_id: StringName) -> void:
	_phase = phase
	_active_hold_phase_name = phase_name
	_hold_remaining_sec = maxf(0.0, duration_sec)
	set_process(_hold_remaining_sec > 0.0)
	beat_silence_started.emit(beat_id, phase_name, _hold_remaining_sec)


func _apply_choice_consequences(choice: BeatChoice) -> void:
	var profile: ImplicitProfile = _state.profile
	if choice.track_nudge != NarrativeTypes.PrimaryTrack.UNSET and choice.track_weight > 0.0:
		profile.add_track_weight(choice.track_nudge, choice.track_weight)
	if choice.dialect_nudge >= 0:
		profile.dialect_affinity = choice.dialect_nudge as NarrativeTypes.DialectAffinity
	if choice.erasure_pattern_nudge != NarrativeTypes.SelfErasurePattern.UNSET:
		profile.self_erasure_pattern = choice.erasure_pattern_nudge
	if choice.sets_lens_intimacy:
		profile.lens_intimacy = true
	if choice.sets_lens_ai_fatigue:
		profile.lens_ai_fatigue = true
	if choice.sets_low_social_battery:
		profile.low_social_battery = true
	if choice.locks_family_boundary:
		profile.lock_family_boundary()
	for p_key: int in choice.pillar_deltas.keys():
		profile.apply_pillar_delta(p_key as NarrativeTypes.EmotionalPillar, float(choice.pillar_deltas[p_key]))
	for flag_name: StringName in choice.sets_flags:
		profile.set_flag(flag_name)
	for bound_name: StringName in choice.sets_boundaries:
		profile.set_boundary(bound_name)

	# Persist JSON sets_state / sets_evidence metadata cleanly as qualitative flags/prop states.
	if choice.has_meta(&"sets_state"):
		var sets_state_raw: Variant = choice.get_meta(&"sets_state")
		if sets_state_raw is Dictionary:
			_apply_qualitative_state_map(sets_state_raw as Dictionary)
	if choice.has_meta(&"sets_evidence"):
		var sets_evidence_raw: Variant = choice.get_meta(&"sets_evidence")
		if sets_evidence_raw is Dictionary:
			_apply_qualitative_state_map(sets_evidence_raw as Dictionary)

	_state.state_epoch += 1


func _apply_prop_action_consequences(action: TactilePropAction) -> void:
	var profile: ImplicitProfile = _state.profile
	if action.track_nudge != NarrativeTypes.PrimaryTrack.UNSET and action.track_weight > 0.0:
		profile.add_track_weight(action.track_nudge, action.track_weight)
	if action.locks_family_boundary:
		profile.lock_family_boundary()
	for p_key: int in action.pillar_deltas.keys():
		profile.apply_pillar_delta(p_key as NarrativeTypes.EmotionalPillar, float(action.pillar_deltas[p_key]))
	for flag_name: StringName in action.sets_flags:
		profile.set_flag(flag_name)

	if _current_event != null and action.prop_node_id != &"" and action.stage_state_after != &"":
		_state.set_prop_state(_current_event.stage_id, action.prop_node_id, action.stage_state_after)
	if action.has_meta(&"sets_state"):
		_apply_qualitative_state_map(action.get_meta(&"sets_state"))

	if action.ledger_pillar >= 0 and _current_event != null:
		var moment: LedgerMoment = LedgerMoment.new()
		moment.moment_id = StringName("%s_%s" % [String(_current_event.event_id), String(action.action_id)])
		moment.event_id = _current_event.event_id
		moment.pillar = clampi(action.ledger_pillar, 0, 3) as NarrativeTypes.EmotionalPillar
		moment.day_index = _current_event.day_index
		moment.scene_title = _current_event.display_title
		moment.memory_key = action.ledger_memory_key
		moment.concrete_detail = resolve_text(action.ledger_memory_key, action.ledger_memory_text)
		moment.stage_id = _current_event.stage_id
		moment.bound_prop_id = action.prop_node_id
		moment.voice_echo_cue_id = action.ledger_voice_echo_cue_id
		moment.removable = true
		_state.record_moment(moment)

	_state.state_epoch += 1


func _apply_qualitative_state_map(state_map: Dictionary) -> void:
	for raw_k: Variant in state_map.keys():
		var k: String = String(raw_k)
		var v: String = String(state_map[raw_k])
		if k == "family_boundary_locked" and bool(state_map[raw_k]):
			_state.profile.lock_family_boundary()
			continue
		if not k.is_empty() and not v.is_empty():
			_state.profile.set_flag(StringName("%s_%s" % [k, v]))
			if _current_event != null and _current_event.stage_id != &"":
				_state.set_prop_state(_current_event.stage_id, StringName(k), StringName(v))


func _commit_and_publish() -> void:
	# Commit-Before-Publish invariant: save via WarmthLedger BEFORE emitting ledger_updated.
	_store.save_state(_state)
	ledger_updated.emit(snapshot())


func _can_finish_event(event: SceneEventDef) -> bool:
	for req_action: StringName in event.required_action_ids:
		if not _completed_event_actions.has(req_action):
			return false
	return true


func _find_choice(beat: DialogueBeat, choice_id: StringName) -> BeatChoice:
	for c: BeatChoice in beat.choices:
		if c != null and c.choice_id == choice_id:
			return c
	return null


func _find_action(event: SceneEventDef, action_id: StringName) -> TactilePropAction:
	for a: TactilePropAction in event.tactile_actions:
		if a != null and a.action_id == action_id:
			return a
	return null


func _find_beat_index(beat_id: StringName) -> int:
	for i: int in range(_playable_beats.size()):
		var beat: DialogueBeat = _playable_beats[i]
		if beat.beat_id == beat_id and _router.is_beat_allowed(beat, _state.profile):
			return i
	return -1


func _filter_showcase_beats(beats: Array[DialogueBeat]) -> Array[DialogueBeat]:
	var out: Array[DialogueBeat] = []
	for b: DialogueBeat in beats:
		var include_flag: bool = true if not b.has_meta(&"included_in_showcase") else bool(b.get_meta(&"included_in_showcase"))
		if include_flag:
			out.append(b)
	return out if not out.is_empty() else beats


func _reset_runtime_cursors() -> void:
	_current_event = null
	_playable_beats.clear()
	_current_beat_index = -1
	_current_beat = null
	_pending_jump_beat_id = &""
	_completed_event_actions.clear()
	_resolved_choice_beats.clear()
	_resolved_voice_beats.clear()
	_phase = HoldPhase.IDLE
	_hold_remaining_sec = 0.0
	_active_hold_phase_name = &""
	_in_free_roam_window = false
	_free_roam_scene_id = ""
	_v10_waiting_gate_id = &""
	_paused_hold_was_processing = false
	set_process(false)


func _rebuild_manifest_indices() -> void:
	_events_by_id.clear()
	_event_order.clear()
	for ev: SceneEventDef in _manifest.events:
		if ev != null and ev.event_id != &"":
			_events_by_id[ev.event_id] = ev
			_event_order.append(ev.event_id)
	_router.configure_events(_events_by_id)


func _resolve_start_event_id(run_mode: NarrativeTypes.RunMode) -> StringName:
	if _manifest.start_event_id != &"" and _has_event(_manifest.start_event_id):
		return _manifest.start_event_id
	if run_mode == NarrativeTypes.RunMode.SHOWCASE_SLICE:
		for eid: StringName in _event_order:
			if _events_by_id[eid].included_in_showcase:
				return eid
	if not _event_order.is_empty():
		return _event_order[0]
	return &""


func _has_event(event_id: StringName) -> bool:
	return _resolve_event_id(event_id) != &""


func _resolve_event_id(raw_id: StringName) -> StringName:
	if raw_id == &"":
		return &""
	if _events_by_id.has(raw_id):
		return raw_id
	if _event_aliases.has(raw_id):
		var target: StringName = _event_aliases[raw_id]
		if _events_by_id.has(target):
			return target
	var lower_id: String = String(raw_id).to_lower()
	for key: StringName in _events_by_id.keys():
		if String(key).to_lower() == lower_id:
			return key
	return &""


func _read_json_file(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var txt: String = FileAccess.get_file_as_string(path)
	if txt.is_empty():
		return null
	var parser: JSON = JSON.new()
	if parser.parse(txt) != OK:
		push_error("StoryRuntime: JSON parse failed for %s: %s" % [path, parser.get_error_message()])
		return null
	return parser.data


func _ingest_strings_recursive(dict: Dictionary, prefix: String) -> void:
	for raw_k: Variant in dict.keys():
		var k: String = String(raw_k)
		var val: Variant = dict[raw_k]
		if val is String:
			_strings[StringName(k)] = val as String
			if not prefix.is_empty():
				_strings[StringName(prefix + "." + k)] = val as String
		elif val is Dictionary:
			var next_prefix: String = k if prefix.is_empty() else (prefix + "." + k)
			_ingest_strings_recursive(val as Dictionary, next_prefix)


func _ingest_chapters(data: Dictionary) -> void:
	var game_raw: Variant = data.get("game", null)
	if game_raw is Dictionary:
		var game_dict: Dictionary = game_raw as Dictionary
		var g_start: String = String(game_dict.get("start_event_id", ""))
		if not g_start.is_empty():
			_manifest.start_event_id = StringName(g_start)
		var g_finale: String = String(game_dict.get("finale_event_id", ""))
		if not g_finale.is_empty():
			_manifest.finale_event_id = StringName(g_finale)

	var start_raw: String = String(data.get("start_event_id", ""))
	if not start_raw.is_empty():
		_manifest.start_event_id = StringName(start_raw)
	var finale_raw: String = String(data.get("finale_event_id", ""))
	if not finale_raw.is_empty():
		_manifest.finale_event_id = StringName(finale_raw)

	var scenes_raw: Variant = data.get("scenes", null)
	if scenes_raw is Dictionary:
		var sd: Dictionary = scenes_raw as Dictionary
		for raw_k: Variant in sd.keys():
			if sd[raw_k] is Dictionary:
				var info: Dictionary = (sd[raw_k] as Dictionary).duplicate(true)
				_scenes_meta[StringName(String(raw_k))] = info
				var full_id: StringName = StringName(String(info.get("scene_id", "")))
				if full_id != &"":
					_scenes_meta[full_id] = info

	var routes_raw: Variant = data.get("routes", null)
	if routes_raw is Array:
		for item: Variant in (routes_raw as Array):
			if item is Dictionary:
				var rd: Dictionary = (item as Dictionary).duplicate(true)
				var rid: StringName = StringName(String(rd.get("route_id", "")))
				if rid != &"":
					_routes_meta[rid] = rd

	var ch_raw: Variant = data.get("chapters", [])
	if ch_raw is Array:
		for item: Variant in (ch_raw as Array):
			if item is Dictionary:
				var ch: Dictionary = item as Dictionary
				_chapters.append(ch)
				var ch_id: StringName = StringName(String(ch.get("chapter_id", ch.get("id", ""))))
				var ch_start: StringName = StringName(String(ch.get("entry_event_id", ch.get("start_event_id", ch.get("event_id", "")))))
				if ch_id != &"" and ch_start != &"":
					_event_aliases[ch_id] = ch_start


func _ingest_story_file(data: Dictionary) -> void:
	var local_strings: Variant = data.get("strings", null)
	if local_strings is Dictionary:
		_ingest_strings_recursive(local_strings as Dictionary, "")

	var vn_map: Variant = data.get("voice_notes", null)
	if vn_map is Dictionary:
		var vnd: Dictionary = vn_map as Dictionary
		for raw_k: Variant in vnd.keys():
			if vnd[raw_k] is Dictionary:
				_voice_notes[StringName(String(raw_k))] = (vnd[raw_k] as Dictionary).duplicate(true)

	var next_act_id: String = String(data.get("next_act_event_id", ""))
	var events_raw: Variant = data.get("events", null)
	if events_raw is Array and not (events_raw as Array).is_empty():
		var ev_list: Array = events_raw as Array
		var act_id: StringName = StringName(String(data.get("act_id", "")))
		var act_start: StringName = StringName(String(data.get("start_event_id", "")))
		if act_id != &"" and act_start != &"":
			_event_aliases[act_id] = act_start
		for i: int in range(ev_list.size()):
			var item: Variant = ev_list[i]
			if item is Dictionary:
				var ev_dict: Dictionary = (item as Dictionary).duplicate(true)
				if i == ev_list.size() - 1 and not next_act_id.is_empty():
					ev_dict["_next_act_event_id"] = next_act_id
				_register_event_from_dict(ev_dict)
	elif data.has("event_id") or data.has("beats"):
		var single_dict: Dictionary = data.duplicate(true)
		if not next_act_id.is_empty():
			single_dict["_next_act_event_id"] = next_act_id
		_register_event_from_dict(single_dict)


func _register_event_from_dict(ev_dict: Dictionary) -> void:
	var ev: SceneEventDef = _build_scene_event_from_dict(ev_dict)
	if ev.event_id == &"":
		return
	_events_by_id[ev.event_id] = ev
	_event_dicts_by_id[ev.event_id] = ev_dict
	if not _event_order.has(ev.event_id):
		_event_order.append(ev.event_id)
		_manifest.events.append(ev)

	# Register beat-level act_scene aliases (e.g. A3_DOORSTEP -> act3_being_loved).
	var beats_raw: Variant = ev_dict.get("beats", [])
	if beats_raw is Array:
		for item: Variant in (beats_raw as Array):
			if item is Dictionary:
				var b: Dictionary = item as Dictionary
				var act_scene: StringName = StringName(String(b.get("act_scene", "")))
				if act_scene != &"" and not _event_aliases.has(act_scene):
					_event_aliases[act_scene] = ev.event_id


func _build_scene_event_from_dict(d: Dictionary) -> SceneEventDef:
	var ev: SceneEventDef = SceneEventDef.new()
	ev.event_id = StringName(String(d.get("event_id", d.get("act_id", ""))))
	ev.display_title = String(d.get("display_title", ""))
	ev.pillar = _parse_pillar_enum(d.get("pillar", d.get("pillar_id", 0)))
	ev.day_index = clampi(int(d.get("day_index", 1)), 1, 30)
	ev.time_label = String(d.get("time_label", d.get("time_span", "")))
	ev.stage_id = StringName(String(d.get("stage_id", d.get("scene_id", ""))))
	ev.entry_camera_cue_id = StringName(String(d.get("entry_camera_cue_id", "cam_wide")))
	ev.lighting_mood = _parse_lighting_mood(d.get("lighting_mood", "RAIN_NIGHT"))
	ev.ambience_track_id = StringName(String(d.get("ambience_track_id", "")))
	ev.music_stem_level = clampi(int(d.get("music_stem_level", 0)), 0, 3)
	ev.included_in_showcase = bool(d.get("included_in_showcase", true))
	ev.is_family_reconcile_prompt = bool(d.get("is_family_reconcile_prompt", false))
	ev.establish_hold_sec = maxf(0.0, float(d.get("establish_hold_sec", 0.0)))
	ev.aftertaste_hold_sec = maxf(0.0, float(d.get("aftertaste_hold_sec", 0.0)))

	_append_string_names(ev.required_flags, d.get("required_flags", []))
	_append_string_names(ev.blocked_by_boundaries, d.get("blocked_by_boundaries", []))
	_append_string_names(ev.required_action_ids, d.get("required_action_ids", []))

	var beats_raw: Variant = d.get("beats", [])
	if beats_raw is Array:
		for item: Variant in (beats_raw as Array):
			if item is Dictionary:
				var b_dict: Dictionary = item as Dictionary
				var beat: DialogueBeat = _build_beat_from_dict(b_dict)
				ev.beats.append(beat)
				if beat.beat_id != &"":
					_beat_dicts_by_id[beat.beat_id] = b_dict

	var actions_raw: Variant = d.get("tactile_actions", [])
	if actions_raw is Array:
		for item: Variant in (actions_raw as Array):
			if item is Dictionary:
				ev.tactile_actions.append(_build_action_from_dict(item as Dictionary))

	var rules_raw: Variant = d.get("next_rules", [])
	if rules_raw is Array:
		for item: Variant in (rules_raw as Array):
			if item is Dictionary:
				ev.next_rules.append(_build_rule_from_dict(item as Dictionary))

	return ev


func _build_beat_from_dict(d: Dictionary) -> DialogueBeat:
	var b: DialogueBeat = DialogueBeat.new()
	b.beat_id = StringName(String(d.get("beat_id", "")))
	b.line_key = StringName(String(d.get("line_key", "")))
	b.delivery_mode = _parse_delivery_mode(d.get("delivery_mode", "SPOKEN_VOICE"))
	b.speaker_display = String(d.get("speaker_display", ""))
	var raw_text: String = String(d.get("line_text", ""))
	b.line_text = resolve_text(b.line_key, raw_text)
	b.pre_hold_sec = maxf(0.0, float(d.get("pre_hold_sec", 0.0)))
	b.post_hold_sec = maxf(0.0, float(d.get("post_hold_sec", 0.0)))
	b.camera_cue_id = StringName(String(d.get("camera_cue_id", "")))
	b.stage_cue_id = StringName(String(d.get("stage_cue_id", "")))
	b.allow_mic_voice_response = bool(d.get("allow_mic_voice_response", false))
	b.mic_fallback_label = String(d.get("mic_fallback_label", ""))

	_append_string_names(b.required_flags, d.get("required_flags", []))
	_append_string_names(b.blocked_by_boundaries, d.get("blocked_by_boundaries", []))

	var vc_raw: Variant = d.get("voice_cue", null)
	if vc_raw is Dictionary:
		b.voice_cue = _build_voice_cue_from_dict(vc_raw as Dictionary)

	var choices_raw: Variant = d.get("choices", [])
	if choices_raw is Array:
		for item: Variant in (choices_raw as Array):
			if item is Dictionary:
				b.choices.append(_build_choice_from_dict(item as Dictionary))
	if d.has("phrase_turn"):
		var turn: Dictionary = d["phrase_turn"]
		var choice_id := StringName(turn["choice_id"])
		var phrase := String(turn["phrase"]).strip_edges()
		if _find_choice(b, choice_id) == null or phrase.is_empty():
			push_error("Invalid phrase_turn on story beat %s" % b.beat_id)
		else:
			b.set_meta(&"phrase_turn", {"choice_id": String(choice_id), "phrase": phrase})

	# Preserve rich safety, routing, voice-note, and silence metadata for BranchRouter & runtime.
	b.set_meta(&"is_family_reconcile_prompt", bool(d.get("is_family_reconcile_prompt", false)))
	b.set_meta(&"silence_beat", bool(d.get("silence_beat", d.get("silence", false))))
	b.set_meta(&"included_in_showcase", bool(d.get("included_in_showcase", true)))
	if d.has("require_family_boundary_locked") and d["require_family_boundary_locked"] != null:
		b.set_meta(&"require_family_boundary_locked", bool(d["require_family_boundary_locked"]))
	if d.has("required_routes"):
		b.set_meta(&"required_routes", d["required_routes"])
	if d.has("forbidden_routes"):
		b.set_meta(&"forbidden_routes", d["forbidden_routes"])
	if d.has("route_filter") and d["route_filter"] is Dictionary:
		var rf: Dictionary = d["route_filter"] as Dictionary
		if rf.has("match_routes") and rf["match_routes"] is Array and not (rf["match_routes"] as Array).is_empty():
			b.set_meta(&"required_routes", rf["match_routes"])
		_append_string_names(b.required_flags, rf.get("required_flags", []))
	if d.has("voice_note") and d["voice_note"] != null:
		b.set_meta(&"voice_note", d["voice_note"])
	elif d.has("voice_note_id") and not String(d["voice_note_id"]).is_empty():
		b.set_meta(&"voice_note", String(d["voice_note_id"]))
	if d.has("scene_id") and not String(d["scene_id"]).is_empty():
		b.set_meta(&"scene_id", StringName(String(d["scene_id"])))
	if d.has("sfx_ids") and d["sfx_ids"] is Array:
		b.set_meta(&"sfx_ids", d["sfx_ids"])
	if d.has("ambience_ids") and d["ambience_ids"] is Array:
		b.set_meta(&"ambience_ids", d["ambience_ids"])
	if d.has("thought_text") and not String(d["thought_text"]).strip_edges().is_empty():
		b.set_meta(&"thought_text", String(d["thought_text"]))

	return b


func _build_voice_cue_from_dict(d: Dictionary) -> VoiceCue:
	var vc: VoiceCue = VoiceCue.new()
	vc.cue_id = StringName(String(d.get("cue_id", "")))
	vc.role_pool = StringName(String(d.get("role_pool", "")))
	vc.stream_path = String(d.get("stream_path", ""))
	vc.character_voice_key = StringName(String(d.get("character_voice_key", "")))
	vc.bus_name = StringName(String(d.get("bus_name", d.get("intended_bus", "Voice_Close"))))
	vc.volume_db = clampf(float(d.get("volume_db", -1.5)), -24.0, 6.0)
	vc.pitch_scale = clampf(float(d.get("pitch_scale", 1.0)), 0.97, 1.03)
	vc.duck_music_db = clampf(float(d.get("duck_music_db", -7.0)), -18.0, 0.0)
	vc.duck_ambience_db = clampf(float(d.get("duck_ambience_db", -4.5)), -18.0, 0.0)
	vc.accessibility_caption = String(d.get("accessibility_caption", ""))
	_apply_voice_binding_to_cue(vc, &"")
	return vc


func _enrich_beat_voice_cue(beat: DialogueBeat) -> void:
	if beat == null:
		return
	if beat.voice_cue != null:
		_apply_voice_binding_to_cue(beat.voice_cue, beat.beat_id)
		return
	var bound: Dictionary = resolve_voice_binding(&"", beat.beat_id)
	if not bound.is_empty():
		var res_path: String = String(bound.get("res_path", bound.get("ogg_path", bound.get("stream_path", ""))))
		if _is_existing_res_audio(res_path):
			var vc: VoiceCue = VoiceCue.new()
			vc.cue_id = StringName(String(bound.get("cue_id", bound.get("id", String(beat.beat_id)))))
			vc.character_voice_key = StringName(String(bound.get("speaker_branch_id", "")))
			vc.bus_name = StringName(String(bound.get("bus", bound.get("intended_bus", "Voice_Close"))))
			vc.stream_path = res_path
			beat.voice_cue = vc


func _apply_voice_binding_to_cue(vc: VoiceCue, beat_id: StringName) -> void:
	if vc == null:
		return
	var current_ok: bool = _is_existing_res_audio(vc.stream_path)
	var bound: Dictionary = resolve_voice_binding(vc.cue_id, beat_id)
	if bound.is_empty():
		if not current_ok:
			vc.stream_path = ""
		return
	var bound_path: String = String(bound.get("res_path", bound.get("ogg_path", bound.get("stream_path", ""))))
	if _is_existing_res_audio(bound_path):
		vc.stream_path = bound_path
		if vc.character_voice_key == &"":
			var spk: String = String(bound.get("speaker_branch_id", ""))
			if not spk.is_empty():
				vc.character_voice_key = StringName(spk)
		var bus_str: String = String(bound.get("bus", bound.get("intended_bus", "")))
		if not bus_str.is_empty():
			vc.bus_name = StringName(bus_str)
	elif not current_ok:
		vc.stream_path = ""


func _is_existing_res_audio(path: String) -> bool:
	if path.is_empty() or not path.begins_with("res://"):
		return false
	return FileAccess.file_exists(path) or ResourceLoader.exists(path)


func _ingest_voice_binding_doc(doc: Dictionary) -> int:
	var added: int = 0
	for list_key: String in ["voices", "bindings", "extra_hero_lines", "by_cue_id", "by_beat_id", "entries", "lines"]:
		var raw: Variant = doc.get(list_key, null)
		if raw is Array:
			for item: Variant in (raw as Array):
				if item is Dictionary:
					added += _index_voice_binding_entry(item as Dictionary)
		elif raw is Dictionary:
			var sub: Dictionary = raw as Dictionary
			for raw_k: Variant in sub.keys():
				if sub[raw_k] is Dictionary:
					var d: Dictionary = (sub[raw_k] as Dictionary).duplicate(true)
					if list_key == "by_beat_id" and not d.has("beat_id"):
						d["beat_id"] = String(raw_k)
					elif not d.has("cue_id"):
						d["cue_id"] = String(raw_k)
					added += _index_voice_binding_entry(d)
	return added


func _index_voice_binding_entry(entry: Dictionary) -> int:
	var path: String = String(entry.get("res_path", entry.get("ogg_path", entry.get("stream_path", ""))))
	if path.is_empty():
		return 0
	var keys: Array[String] = []
	for field: String in ["cue_id", "script_cue_id", "id", "beat_id", "voice_note_id"]:
		var raw_v: String = String(entry.get(field, "")).strip_edges().to_lower()
		if not raw_v.is_empty() and not keys.has(raw_v):
			keys.append(raw_v)
			if raw_v.begins_with("vc_") or raw_v.begins_with("vo_"):
				var trimmed: String = raw_v.substr(3)
				if not trimmed.is_empty() and not keys.has(trimmed):
					keys.append(trimmed)
	for k: String in keys:
		_voice_bindings[k] = entry.duplicate(true)
	return 1 if not keys.is_empty() else 0


func _build_choice_from_dict(d: Dictionary) -> BeatChoice:
	var c: BeatChoice = BeatChoice.new()
	c.choice_id = StringName(String(d.get("choice_id", "")))
	c.choice_key = StringName(String(d.get("choice_key", "")))
	c.label_text = resolve_text(c.choice_key, String(d.get("label_text", "")))
	c.is_quiet_option = bool(d.get("is_quiet_option", false))
	c.track_nudge = _parse_track_enum(d.get("track_nudge", 0))
	c.track_weight = maxf(0.0, float(d.get("track_weight", 0.0)))
	c.dialect_nudge = int(d.get("dialect_nudge", -1))
	c.erasure_pattern_nudge = _parse_erasure_enum(d.get("erasure_pattern_nudge", 0))
	c.sets_lens_intimacy = bool(d.get("sets_lens_intimacy", false))
	c.sets_lens_ai_fatigue = bool(d.get("sets_lens_ai_fatigue", false))
	c.sets_low_social_battery = bool(d.get("sets_low_social_battery", false))
	c.locks_family_boundary = bool(d.get("locks_family_boundary", false))
	c.jump_to_beat_id = StringName(String(d.get("jump_to_beat_id", "")))

	_append_string_names(c.sets_flags, d.get("sets_flags", []))
	_append_string_names(c.sets_boundaries, d.get("sets_boundaries", []))

	var pd_raw: Variant = d.get("pillar_deltas", {})
	if pd_raw is Dictionary:
		var pd: Dictionary = pd_raw as Dictionary
		for raw_k: Variant in pd.keys():
			c.pillar_deltas[int(_parse_pillar_enum(raw_k))] = float(pd[raw_k])

	if d.has("sets_state") and d["sets_state"] is Dictionary:
		c.set_meta(&"sets_state", d["sets_state"])
	if d.has("sets_evidence") and d["sets_evidence"] is Dictionary:
		c.set_meta(&"sets_evidence", d["sets_evidence"])
	return c


func _build_action_from_dict(d: Dictionary) -> TactilePropAction:
	var a: TactilePropAction = TactilePropAction.new()
	a.action_id = StringName(String(d.get("action_id", "")))
	var canonical_pid: String = String(d.get("canonical_prop_id", ""))
	var raw_pid: String = String(d.get("prop_node_id", canonical_pid))
	a.prop_node_id = StringName(raw_pid if not raw_pid.is_empty() else canonical_pid)
	if not canonical_pid.is_empty():
		a.set_meta(&"canonical_prop_id", StringName(canonical_pid))
	a.gesture_kind = _parse_gesture_kind(d.get("gesture_kind", "TAP_TOUCH"))
	a.gesture_verb = _parse_gesture_verb(d.get("gesture_verb", ""), a.gesture_kind)
	a.prompt_icon_id = StringName(String(d.get("prompt_icon_id", "warm_ring")))
	a.prompt_short_hint = String(d.get("prompt_short_hint", ""))
	a.idle_hint_delay_sec = clampf(float(d.get("idle_hint_delay_sec", 12.0)), 4.0, 20.0)
	a.hold_fallback_sec = clampf(float(d.get("hold_fallback_sec", 1.2)), 0.0, 5.0)
	a.drag_distance_px = clampf(float(d.get("drag_distance_px", 96.0)), 0.0, 400.0)
	a.mic_optional = bool(d.get("mic_optional", false))
	a.mic_energy_threshold_db = clampf(float(d.get("mic_energy_threshold_db", -34.0)), -55.0, -10.0)
	a.mic_sustain_sec = clampf(float(d.get("mic_sustain_sec", 0.9)), 0.2, 4.0)
	a.foley_sfx_id = StringName(String(d.get("foley_sfx_id", "")))
	a.stage_state_after = StringName(String(d.get("stage_state_after", "")))
	a.reaction_beat_id = StringName(String(d.get("reaction_beat_id", "")))
	a.track_nudge = _parse_track_enum(d.get("track_nudge", 0))
	a.track_weight = maxf(0.0, float(d.get("track_weight", 0.0)))
	a.locks_family_boundary = bool(d.get("locks_family_boundary", false))
	a.ledger_pillar = int(d.get("ledger_pillar", -1))
	a.ledger_memory_key = StringName(String(d.get("ledger_memory_key", "")))
	a.ledger_memory_text = resolve_text(a.ledger_memory_key, String(d.get("ledger_memory_text", "")))
	a.ledger_voice_echo_cue_id = StringName(String(d.get("ledger_voice_echo_cue_id", "")))
	if d.get("sets_state") is Dictionary:
		a.set_meta(&"sets_state", d["sets_state"])

	_append_string_names(a.sets_flags, d.get("sets_flags", []))
	var pd_raw: Variant = d.get("pillar_deltas", {})
	if pd_raw is Dictionary:
		var pd: Dictionary = pd_raw as Dictionary
		for raw_k: Variant in pd.keys():
			a.pillar_deltas[int(_parse_pillar_enum(raw_k))] = float(pd[raw_k])
	return a


func _build_rule_from_dict(d: Dictionary) -> BranchRule:
	var r: BranchRule = BranchRule.new()
	r.next_event_id = StringName(String(d.get("next_event_id", d.get("next_id", ""))))
	r.priority = int(d.get("priority", 0))
	r.require_family_boundary_locked = bool(d.get("require_family_boundary_locked", false))
	_append_string_names(r.required_flags, d.get("required_flags", []))
	_append_string_names(r.forbidden_flags, d.get("forbidden_flags", []))
	_append_string_names(r.forbidden_boundaries, d.get("forbidden_boundaries", []))

	var mt_raw: Variant = d.get("match_tracks", [])
	if mt_raw is Array:
		for item: Variant in (mt_raw as Array):
			var parsed_track: NarrativeTypes.PrimaryTrack = _parse_track_enum(item)
			if parsed_track != NarrativeTypes.PrimaryTrack.UNSET:
				r.match_tracks.append(parsed_track)

	var mr_raw: Variant = d.get("match_routes", d.get("routes", []))
	if mr_raw is Array and not (mr_raw as Array).is_empty():
		r.set_meta(&"match_routes", mr_raw)

	var min_res_raw: Variant = d.get("min_pillar_resonance", {})
	if min_res_raw is Dictionary:
		var min_res: Dictionary = min_res_raw as Dictionary
		for raw_k: Variant in min_res.keys():
			r.min_pillar_resonance[int(_parse_pillar_enum(raw_k))] = float(min_res[raw_k])
	return r


static func _append_string_names(target: Array[StringName], raw_list: Variant) -> void:
	if not (raw_list is Array):
		return
	for item: Variant in (raw_list as Array):
		var sn: StringName = StringName(String(item))
		if sn != &"" and not target.has(sn):
			target.append(sn)


static func _parse_pillar_enum(raw: Variant) -> NarrativeTypes.EmotionalPillar:
	if raw is int:
		return clampi(int(raw), 0, 3) as NarrativeTypes.EmotionalPillar
	match String(raw).strip_edges().to_upper():
		"SELF_LOVE", "0":
			return NarrativeTypes.EmotionalPillar.SELF_LOVE
		"UNDERSTAND_LOVE", "1":
			return NarrativeTypes.EmotionalPillar.UNDERSTAND_LOVE
		"BEING_LOVED", "2":
			return NarrativeTypes.EmotionalPillar.BEING_LOVED
		"LOVE_OTHERS", "3":
			return NarrativeTypes.EmotionalPillar.LOVE_OTHERS
		_:
			return NarrativeTypes.EmotionalPillar.SELF_LOVE


static func _parse_track_enum(raw: Variant) -> NarrativeTypes.PrimaryTrack:
	if raw is int:
		return clampi(int(raw), 0, 4) as NarrativeTypes.PrimaryTrack
	match String(raw).strip_edges().to_upper():
		"CAMPUS", "U", "TRACK_U":
			return NarrativeTypes.PrimaryTrack.CAMPUS
		"WORKPLACE", "W", "TRACK_W":
			return NarrativeTypes.PrimaryTrack.WORKPLACE
		"SOLO_URBAN", "S", "TRACK_S":
			return NarrativeTypes.PrimaryTrack.SOLO_URBAN
		"FAMILY_INTIMATE", "F", "TRACK_F":
			return NarrativeTypes.PrimaryTrack.FAMILY_INTIMATE
		_:
			return NarrativeTypes.PrimaryTrack.UNSET


static func _parse_erasure_enum(raw: Variant) -> NarrativeTypes.SelfErasurePattern:
	if raw is int:
		return clampi(int(raw), 0, 3) as NarrativeTypes.SelfErasurePattern
	match String(raw).strip_edges().to_upper():
		"OVER_FUNCTIONING":
			return NarrativeTypes.SelfErasurePattern.OVER_FUNCTIONING
		"SHUTDOWN":
			return NarrativeTypes.SelfErasurePattern.SHUTDOWN
		"SILENCE_ACHE":
			return NarrativeTypes.SelfErasurePattern.SILENCE_ACHE
		_:
			return NarrativeTypes.SelfErasurePattern.UNSET


static func _parse_lighting_mood(raw: Variant) -> NarrativeTypes.LightingMood:
	if raw is int:
		return clampi(int(raw), 0, 4) as NarrativeTypes.LightingMood
	match String(raw).strip_edges().to_upper():
		"RAIN_NIGHT":
			return NarrativeTypes.LightingMood.RAIN_NIGHT
		"CONVENIENCE_NEON":
			return NarrativeTypes.LightingMood.CONVENIENCE_NEON
		"WARM_LAMP":
			return NarrativeTypes.LightingMood.WARM_LAMP
		"STEAM_DUSK":
			return NarrativeTypes.LightingMood.STEAM_DUSK
		"MORNING_SUN":
			return NarrativeTypes.LightingMood.MORNING_SUN
		_:
			return NarrativeTypes.LightingMood.RAIN_NIGHT


static func _parse_delivery_mode(raw: Variant) -> NarrativeTypes.DeliveryMode:
	if raw is int:
		return clampi(int(raw), 0, 3) as NarrativeTypes.DeliveryMode
	match String(raw).strip_edges().to_upper():
		"SPOKEN_VOICE":
			return NarrativeTypes.DeliveryMode.SPOKEN_VOICE
		"AMBIENT_OVERHEARD":
			return NarrativeTypes.DeliveryMode.AMBIENT_OVERHEARD
		"QUIET_THOUGHT":
			return NarrativeTypes.DeliveryMode.QUIET_THOUGHT
		"PROP_NOTE":
			return NarrativeTypes.DeliveryMode.PROP_NOTE
		_:
			return NarrativeTypes.DeliveryMode.SPOKEN_VOICE


static func _parse_gesture_kind(raw: Variant) -> NarrativeTypes.GestureKind:
	if raw is int:
		return clampi(int(raw), 0, 9) as NarrativeTypes.GestureKind
	match String(raw).strip_edges().to_upper():
		"TAP_TOUCH":
			return NarrativeTypes.GestureKind.TAP_TOUCH
		"HOLD_WARMTH":
			return NarrativeTypes.GestureKind.HOLD_WARMTH
		"DRAG_WIPE":
			return NarrativeTypes.GestureKind.DRAG_WIPE
		"SLIDE_OPEN":
			return NarrativeTypes.GestureKind.SLIDE_OPEN
		"VOICE_OR_HOLD":
			return NarrativeTypes.GestureKind.VOICE_OR_HOLD
		"DRAG_MOVE":
			return NarrativeTypes.GestureKind.DRAG_MOVE
		"PEEL_DRAG":
			return NarrativeTypes.GestureKind.PEEL_DRAG
		"ROTATE_DIAL":
			return NarrativeTypes.GestureKind.ROTATE_DIAL
		"FLIP_FACE":
			return NarrativeTypes.GestureKind.FLIP_FACE
		"STAMP_PRESS":
			return NarrativeTypes.GestureKind.STAMP_PRESS
		_:
			push_warning("StoryRuntime: unknown gesture_kind '%s'; defaulting to TAP_TOUCH" % String(raw))
			return NarrativeTypes.GestureKind.TAP_TOUCH


static func _parse_gesture_verb(
	raw: Variant,
	fallback_kind: NarrativeTypes.GestureKind = NarrativeTypes.GestureKind.HOLD_WARMTH
) -> NarrativeTypes.GestureVerb:
	if raw is int:
		return clampi(int(raw), 0, 6) as NarrativeTypes.GestureVerb
	match String(raw).strip_edges().to_upper():
		"WIPE":
			return NarrativeTypes.GestureVerb.WIPE
		"POUR":
			return NarrativeTypes.GestureVerb.POUR
		"PEEL":
			return NarrativeTypes.GestureVerb.PEEL
		"HOLD":
			return NarrativeTypes.GestureVerb.HOLD
		"PLACE":
			return NarrativeTypes.GestureVerb.PLACE
		"FLIP", "FLIP_FACE":
			return NarrativeTypes.GestureVerb.FLIP
		"STAMP", "STAMP_PRESS":
			return NarrativeTypes.GestureVerb.STAMP
		_:
			return _default_verb_for_gesture_kind(fallback_kind)


static func _default_verb_for_gesture_kind(kind: NarrativeTypes.GestureKind) -> NarrativeTypes.GestureVerb:
	match kind:
		NarrativeTypes.GestureKind.DRAG_WIPE:
			return NarrativeTypes.GestureVerb.WIPE
		NarrativeTypes.GestureKind.PEEL_DRAG, NarrativeTypes.GestureKind.SLIDE_OPEN, NarrativeTypes.GestureKind.ROTATE_DIAL:
			return NarrativeTypes.GestureVerb.PEEL
		NarrativeTypes.GestureKind.FLIP_FACE:
			return NarrativeTypes.GestureVerb.FLIP
		NarrativeTypes.GestureKind.STAMP_PRESS:
			return NarrativeTypes.GestureVerb.STAMP
		NarrativeTypes.GestureKind.DRAG_MOVE:
			return NarrativeTypes.GestureVerb.PLACE
		_:
			return NarrativeTypes.GestureVerb.HOLD
