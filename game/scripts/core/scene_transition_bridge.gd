class_name SceneTransitionBridge
extends Node

## Master Stage 3 integration bridge connecting:
##   - SceneStage25D
##   - TactilePropController (+ optional CondensationPainter)
##   - AudioStage (autoload or injected service Node)
##   - MinimalSubtitleBar
##   - ChoicePills
##   - WeChatVoiceBar
##   - WarmKeepsakeJournal
##   - FinaleMontageView
##   - QuietPauseMenu
##   (plus optional TitleScreen, StoryRuntime, AppSettings, FoleyAndAmbienceDirector)
##
## Architectural invariant: ZERO circular dependencies.
## None of the connected stage/interaction/audio/UI modules import SceneTransitionBridge;
## all cross-module coordination flows downward by explicit calls and upward by tracked signals.

signal transition_started(from_stage_id: StringName, to_stage_id: StringName)
signal transition_completed(stage_id: StringName)
signal interaction_gate_changed(enabled: bool)
signal finale_entered()
signal morning_roam_entered()
signal title_return_requested()

const TITLE_STAGE_ID: StringName = &"scene_00_title_warm_window"
const FINALE_STAGE_ID: StringName = &"scene_05_morning_open_window"
const CONDENSATION_PROP_IDS: Array[StringName] = [
	&"prop_store_glass",
	&"prop_rain_window",
	&"prop_fog_glass",
]
const MOOD_LUMINANCE_HINTS: Dictionary[int, float] = {
	NarrativeTypes.LightingMood.RAIN_NIGHT: 0.24,
	NarrativeTypes.LightingMood.CONVENIENCE_NEON: 0.30,
	NarrativeTypes.LightingMood.WARM_LAMP: 0.36,
	NarrativeTypes.LightingMood.STEAM_DUSK: 0.46,
	NarrativeTypes.LightingMood.MORNING_SUN: 0.58,
}

var _stage: SceneStage25D = null
var _prop_controller: TactilePropController = null
var _condensation_painter: CondensationPainter = null
var _title_screen: TitleScreen = null
var _subtitle_bar: MinimalSubtitleBar = null
var _choice_pills: ChoicePills = null
var _voice_bar: WeChatVoiceBar = null
var _journal: WarmKeepsakeJournal = null
var _finale_view: FinaleMontageView = null
var _pause_menu: QuietPauseMenu = null

var _story_runtime_ref: Node = null
var _audio_stage_ref: Node = null
var _app_settings_ref: Node = null
var _foley_director_ref: Node = null

var _tracked_connections: Array[Dictionary] = []
var _bound: bool = false
var _shutting_down: bool = false
var _in_title: bool = true
var _in_finale: bool = false
var _roaming_morning: bool = false
var _transitioning: bool = false
var _pending_event: SceneEventDef = null
var _active_event_id: StringName = &""
var _active_stage_id: StringName = &""
var _paused_voice_on_modal: bool = false


func bind_components(
	stage: SceneStage25D,
	prop_controller: TactilePropController,
	subtitle_bar: MinimalSubtitleBar,
	choice_pills: ChoicePills,
	voice_bar: WeChatVoiceBar,
	journal: WarmKeepsakeJournal,
	finale_view: FinaleMontageView,
	pause_menu: QuietPauseMenu,
	title_screen: TitleScreen = null,
	condensation_painter: CondensationPainter = null
) -> void:
	detach()
	_shutting_down = false
	_stage = stage
	_prop_controller = prop_controller
	_condensation_painter = condensation_painter
	_title_screen = title_screen
	_subtitle_bar = subtitle_bar
	_choice_pills = choice_pills
	_voice_bar = voice_bar
	_journal = journal
	_finale_view = finale_view
	_pause_menu = pause_menu
	_wire_internal_bindings()
	_connect_all_signals()
	_bound = true


func bind_from_root(root_node: Node) -> void:
	if root_node == null:
		return
	var stage: SceneStage25D = root_node.get_node_or_null("StageHost/SceneStage25D") as SceneStage25D
	var props: TactilePropController = root_node.get_node_or_null("TactilePropController") as TactilePropController
	var painter: CondensationPainter = root_node.get_node_or_null("TactilePropController/CondensationPainter") as CondensationPainter
	var title: TitleScreen = root_node.get_node_or_null("CinemaHUD/TitleScreen") as TitleScreen
	var subtitle: MinimalSubtitleBar = root_node.get_node_or_null("CinemaHUD/MinimalSubtitleBar") as MinimalSubtitleBar
	var choices: ChoicePills = root_node.get_node_or_null("CinemaHUD/ChoicePills") as ChoicePills
	var voice: WeChatVoiceBar = root_node.get_node_or_null("CinemaHUD/WeChatVoiceBar") as WeChatVoiceBar
	var journal: WarmKeepsakeJournal = root_node.get_node_or_null("CinemaHUD/WarmKeepsakeJournal") as WarmKeepsakeJournal
	var finale: FinaleMontageView = root_node.get_node_or_null("CinemaHUD/FinaleMontageView") as FinaleMontageView
	var pause: QuietPauseMenu = root_node.get_node_or_null("CinemaHUD/QuietPauseMenu") as QuietPauseMenu
	bind_components(stage, props, subtitle, choices, voice, journal, finale, pause, title, painter)


func set_services(
	story_runtime: Node = null,
	audio_stage: Node = null,
	app_settings: Node = null,
	foley_director: Node = null
) -> void:
	var was_bound: bool = _bound
	if was_bound:
		_disconnect_all_signals()
	_story_runtime_ref = story_runtime
	_audio_stage_ref = audio_stage
	_app_settings_ref = app_settings
	_foley_director_ref = foley_director
	if was_bound:
		_connect_all_signals()


func is_bound() -> bool:
	return _bound


func is_transitioning() -> bool:
	return _transitioning


func is_in_title() -> bool:
	return _in_title


func is_in_finale() -> bool:
	return _in_finale


func is_roaming_morning() -> bool:
	return _roaming_morning


func active_stage_id() -> StringName:
	return _active_stage_id


func tracked_connection_count() -> int:
	return _tracked_connections.size()


func enter_title(can_continue: bool = false, reduced_motion: bool = false) -> void:
	_in_title = true
	_in_finale = false
	_roaming_morning = false
	_transitioning = false
	_pending_event = null
	_active_event_id = &""
	_set_interaction_gate(false)

	_clear_transient_hud(true)
	if _journal != null:
		_journal.close_journal()
	if _finale_view != null:
		_finale_view.dismiss_montage()
	if _pause_menu != null:
		_pause_menu.close_menu()
		_pause_menu.set_corner_icon_visible(false)

	if _stage != null:
		_stage.load_stage(TITLE_STAGE_ID, {}, int(NarrativeTypes.LightingMood.WARM_LAMP))
		_apply_stage_preset_if_available(TITLE_STAGE_ID, int(NarrativeTypes.LightingMood.WARM_LAMP))
	_active_stage_id = TITLE_STAGE_ID

	var audio: Node = _audio_stage()
	if audio != null:
		_call_if_present(audio, &"stop_voice")
		_call_if_present(audio, &"stop_mic")
		_call_if_present(audio, &"set_scene_sound", [&"AMB_RAIN", 0])

	if _title_screen != null:
		_title_screen.show_screen(can_continue, reduced_motion)


func leave_title(reduced_motion: bool = false) -> void:
	_in_title = false
	_in_finale = false
	_roaming_morning = false
	if _title_screen != null:
		_title_screen.hide_screen(reduced_motion)
	if _pause_menu != null:
		_pause_menu.set_corner_icon_visible(true)


func transition_to_event(
	event: SceneEventDef,
	ledger_state: WarmthLedgerState = null,
	reduced_motion: bool = false
) -> void:
	if event == null or _shutting_down:
		return
	var from_stage: StringName = _active_stage_id
	_pending_event = event
	_active_event_id = event.event_id
	_in_title = false
	_in_finale = false
	_roaming_morning = false
	_transitioning = true

	_set_interaction_gate(false)
	_clear_transient_hud(reduced_motion)
	transition_started.emit(from_stage, event.stage_id)

	var prop_states: Dictionary[StringName, StringName] = extract_stage_prop_states(ledger_state, event.stage_id)

	var audio: Node = _audio_stage()
	if audio != null:
		_call_if_present(audio, &"stop_mic")
		_call_if_present(audio, &"set_scene_sound", [event.ambience_track_id, event.music_stem_level])
		_call_if_present(audio, &"start_scene_voice_bed", [event.stage_id])
	if _foley_director_ref != null:
		_call_if_present(_foley_director_ref, &"apply_scene_soundscape", [event.stage_id, int(event.lighting_mood)])

	if _subtitle_bar != null:
		var lum_hint: float = float(MOOD_LUMINANCE_HINTS.get(int(event.lighting_mood), 0.35))
		_subtitle_bar.set_scene_luminance(lum_hint)

	if _stage != null:
		var current_stage: StringName = _stage.get_current_stage_id()
		if current_stage == &"" or current_stage == TITLE_STAGE_ID or current_stage == event.stage_id:
			_stage.load_event_stage(event, prop_states)
			_apply_stage_preset_if_available(event.stage_id, int(event.lighting_mood))
			_complete_event_transition(event)
		else:
			_stage.transition_to_event(event, prop_states, reduced_motion)
			_apply_stage_preset_if_available(event.stage_id, int(event.lighting_mood))
			if _prop_controller != null:
				_prop_controller.configure_actions(event.tactile_actions)
	else:
		_complete_event_transition(event)


func present_beat(
	beat: DialogueBeat,
	ledger_state: WarmthLedgerState = null,
	reduced_motion: bool = false
) -> void:
	if beat == null or _shutting_down:
		return
	if _voice_bar != null:
		_voice_bar.hide_bar(true)
	var dialect: NarrativeTypes.DialectAffinity = NarrativeTypes.DialectAffinity.MANDARIN
	var cast_seed: int = 104729
	if ledger_state != null and ledger_state.profile != null:
		dialect = ledger_state.profile.dialect_affinity
		cast_seed = ledger_state.profile.cast_seed

	if _stage != null:
		if beat.camera_cue_id != &"":
			_stage.set_camera_cue(beat.camera_cue_id, reduced_motion)
		if beat.stage_cue_id != &"":
			_stage.apply_stage_cue(beat.stage_cue_id)

	var audio: Node = _audio_stage()
	if audio != null:
		if beat.has_meta(&"sfx_ids"):
			var raw_sfx: Variant = beat.get_meta(&"sfx_ids")
			if raw_sfx is Array:
				for item: Variant in (raw_sfx as Array):
					var sfx_id: StringName = StringName(str(item))
					if sfx_id != &"":
						_call_if_present(audio, &"play_sfx", [sfx_id])
		if beat.voice_cue != null:
			_call_if_present(audio, &"play_voice", [beat.voice_cue, dialect, cast_seed])
		if beat.allow_mic_voice_response:
			_call_if_present(audio, &"configure_mic_for_beat", [beat])
		else:
			_call_if_present(audio, &"stop_mic")

	if _subtitle_bar != null:
		var line: String = beat.line_text.strip_edges()
		if line.is_empty():
			_subtitle_bar.clear(reduced_motion)
		else:
			_subtitle_bar.show_line(line, beat.speaker_display, reduced_motion)

	if _choice_pills != null:
		_choice_pills.present_story_beat(beat, reduced_motion)


func enter_silence_hold(phase: StringName, duration_sec: float, reduced_motion: bool = false) -> void:
	if _subtitle_bar != null and phase != &"post_hold":
		_subtitle_bar.clear(reduced_motion)
	if _choice_pills != null:
		_choice_pills.dismiss(reduced_motion)
	var audio: Node = _audio_stage()
	if audio != null and phase == &"aftertaste" and duration_sec >= 2.5:
		_call_if_present(audio, &"begin_silence_window", [clampf(duration_sec, 2.5, 4.0)])


func present_voice_note(voice_note: Dictionary, reduced_motion: bool = false) -> void:
	if _in_title or _voice_bar == null or voice_note.is_empty():
		return
	if _choice_pills != null and _choice_pills.get_active_pill_count() > 0:
		return
	var audio: Node = _audio_stage()
	if audio != null and audio.has_method("get_voice_note_player"):
		_voice_bar.present_story_note(voice_note, audio.call("get_voice_note_player"), reduced_motion)


func apply_tactile_resolution(action: TactilePropAction) -> void:
	if action == null:
		return
	if _stage != null and action.prop_node_id != &"" and action.stage_state_after != &"":
		_stage.set_prop_state(action.prop_node_id, action.stage_state_after)
	var audio: Node = _audio_stage()
	if audio != null and action.foley_sfx_id != &"":
		_call_if_present(audio, &"play_sfx", [action.foley_sfx_id])
	if _foley_director_ref != null and action.foley_sfx_id != &"":
		_call_if_present(_foley_director_ref, &"play_gesture_foley", [action.foley_sfx_id])


func enter_finale(
	ledger_state: WarmthLedgerState,
	primary_phrase: String = "",
	phrase_options: Array[String] = [],
	reduced_motion: bool = false
) -> void:
	if _in_finale:
		return
	_in_title = false
	_in_finale = true
	_roaming_morning = false
	_transitioning = false
	_set_interaction_gate(false)
	_clear_transient_hud(reduced_motion)

	if _stage != null:
		var prop_states: Dictionary[StringName, StringName] = extract_stage_prop_states(ledger_state, FINALE_STAGE_ID)
		# The montage starts on the same frame as the stage change and supplies its own
		# visual transition. Bound the underlying stage crossfade to the reduced-motion
		# duration so the outgoing stage cannot remain visible over the opening montage.
		_stage.transition_to(FINALE_STAGE_ID, prop_states, true, int(NarrativeTypes.LightingMood.MORNING_SUN))
		_apply_stage_preset_if_available(FINALE_STAGE_ID, int(NarrativeTypes.LightingMood.MORNING_SUN))
	_active_stage_id = FINALE_STAGE_ID

	var audio: Node = _audio_stage()
	if audio != null:
		_call_if_present(audio, &"stop_mic")
		_call_if_present(audio, &"set_scene_sound", [&"AMB_MORN", 2])

	if _finale_view != null:
		_finale_view.start_montage(ledger_state, primary_phrase, phrase_options)
	finale_entered.emit()


func enter_morning_roam(ledger_state: WarmthLedgerState = null, reduced_motion: bool = false) -> void:
	_in_finale = false
	_roaming_morning = true
	_transitioning = false
	if _finale_view != null:
		_finale_view.dismiss_montage()
	if _pause_menu != null:
		_pause_menu.set_corner_icon_visible(true)
	if _stage != null:
		var prop_states: Dictionary[StringName, StringName] = extract_stage_prop_states(ledger_state, FINALE_STAGE_ID)
		if _stage.get_current_stage_id() != FINALE_STAGE_ID:
			_stage.transition_to(FINALE_STAGE_ID, prop_states, reduced_motion, int(NarrativeTypes.LightingMood.MORNING_SUN))
	_refresh_interaction_gate()
	morning_roam_entered.emit()


func sync_settings(settings: Dictionary) -> void:
	if settings.is_empty():
		return
	var reduced: bool = bool(settings.get("reduced_motion", false))
	var tap_drag: bool = bool(settings.get("tap_replace_drag", false))
	var audio: Node = _audio_stage()
	if audio != null:
		_call_if_present(audio, &"apply_settings", [settings])
	if _stage != null:
		_stage.apply_settings(settings)
	if _prop_controller != null:
		_prop_controller.set_accessibility(tap_drag, reduced)
	if _condensation_painter != null:
		_condensation_painter.set_reduced_motion(reduced)
	if _title_screen != null:
		_title_screen.apply_settings(settings)
	if _subtitle_bar != null:
		_subtitle_bar.apply_settings(settings)
	if _choice_pills != null:
		_choice_pills.apply_settings(settings)
	if _voice_bar != null:
		_voice_bar.apply_settings(settings)
	if _journal != null:
		_journal.apply_settings(settings)
	if _finale_view != null:
		_finale_view.apply_settings(settings)
	if _pause_menu != null:
		_pause_menu.apply_settings(settings)


func sync_ledger(state: WarmthLedgerState) -> void:
	var locked: bool = state != null and state.profile != null and state.profile.family_boundary_locked
	var audio: Node = _audio_stage()
	if audio != null:
		_call_if_present(audio, &"set_family_boundary_locked", [locked])
	if _pause_menu != null:
		_pause_menu.set_family_boundary_locked(locked)
	if _journal != null:
		_journal.set_family_boundary_locked(locked)
		if _journal.is_journal_open():
			_journal.render(state)
	if _finale_view != null:
		_finale_view.set_family_boundary_locked(locked)


func revert_prop_visual(stage_id: StringName, prop_id: StringName) -> void:
	if _stage != null and prop_id != &"" and _stage.get_current_stage_id() == stage_id:
		_stage.set_prop_state(prop_id, &"default")


func detach() -> void:
	_disconnect_all_signals()
	_bound = false
	_pending_event = null
	_transitioning = false
	_paused_voice_on_modal = false


func prepare_shutdown() -> void:
	if _shutting_down:
		return
	_shutting_down = true
	_set_interaction_gate(false)
	detach()


func _exit_tree() -> void:
	detach()


static func extract_stage_prop_states(
	ledger_state: WarmthLedgerState,
	stage_id: StringName
) -> Dictionary[StringName, StringName]:
	var out: Dictionary[StringName, StringName] = {}
	if ledger_state == null or stage_id == &"":
		return out
	var prefix: String = String(stage_id) + ":"
	for key: StringName in ledger_state.stage_prop_states.keys():
		var ks: String = String(key)
		if ks.begins_with(prefix):
			var prop_id: StringName = StringName(ks.substr(prefix.length()))
			out[prop_id] = ledger_state.stage_prop_states[key]
	return out


func _wire_internal_bindings() -> void:
	if _prop_controller != null and _stage != null:
		_prop_controller.bind_stage(_stage)
		if _condensation_painter != null:
			_condensation_painter.ensure_initialized()
			for prop_id: StringName in CONDENSATION_PROP_IDS:
				_prop_controller.register_condensation_painter(prop_id, _condensation_painter)


func _connect_all_signals() -> void:
	var settings: Node = _app_settings()
	if settings != null:
		_track_connect(settings, &"settings_updated", _on_settings_updated)

	var sr: Node = _story_runtime()
	if sr != null:
		_track_connect(sr, &"event_entered", _on_story_event_entered)
		_track_connect(sr, &"beat_started", _on_story_beat_started)
		_track_connect(sr, &"tactile_resolved", _on_story_tactile_resolved)
		_track_connect(sr, &"ledger_updated", _on_story_ledger_updated)
		_track_connect(sr, &"journey_ended", _on_story_journey_ended)
		_track_connect(sr, &"beat_silence_started", _on_story_silence_started)
		_track_connect(sr, &"prop_state_reverted", _on_story_prop_state_reverted)
		_track_connect(sr, &"voice_note_requested", _on_story_voice_note_requested)

	var audio: Node = _audio_stage()
	if audio != null:
		_track_connect(audio, &"voice_state_changed", _on_audio_voice_state_changed)
		_track_connect(audio, &"voice_finished", _on_audio_voice_finished)
		_track_connect(audio, &"mic_presence_updated", _on_audio_mic_presence_updated)
		_track_connect(audio, &"mic_presence_completed", _on_audio_mic_presence_completed)

	if _stage != null:
		_track_connect(_stage, &"prop_ready", _on_stage_prop_ready)
		_track_connect(_stage, &"transition_finished", _on_stage_transition_finished)
		_track_connect(_stage, &"stage_loaded", _on_stage_loaded)

	if _prop_controller != null:
		_track_connect(_prop_controller, &"action_completed", _on_prop_action_completed)
		_track_connect(_prop_controller, &"gesture_active_changed", _on_prop_gesture_active_changed)

	if _condensation_painter != null:
		_track_connect(_condensation_painter, &"mask_updated", _on_condensation_mask_updated)

	if _choice_pills != null:
		_track_connect(_choice_pills, &"choice_requested", _on_choice_requested)

	if _voice_bar != null:
		_track_connect(_voice_bar, &"play_requested", _on_voice_play_requested)
		_track_connect(_voice_bar, &"pause_requested", _on_voice_pause_requested)
		_track_connect(_voice_bar, &"resume_requested", _on_voice_resume_requested)
		_track_connect(_voice_bar, &"replay_requested", _on_voice_replay_requested)
		_track_connect(_voice_bar, &"hold_requested", _on_voice_hold_requested)

	if _journal != null:
		_track_connect(_journal, &"delete_requested", _on_journal_delete_requested)
		_track_connect(_journal, &"prop_rollback_requested", _on_journal_prop_rollback_requested)
		_track_connect(_journal, &"echo_requested", _on_journal_echo_requested)
		_track_connect(_journal, &"close_requested", _on_journal_close_requested)

	if _finale_view != null:
		_track_connect(_finale_view, &"stay_here_requested", _on_finale_stay_here_requested)
		_track_connect(_finale_view, &"exit_chosen", _on_finale_exit_chosen)
		_track_connect(_finale_view, &"journal_requested", _on_open_journal_requested)

	if _pause_menu != null:
		_track_connect(_pause_menu, &"patch_requested", _on_settings_patch_requested)
		_track_connect(_pause_menu, &"pause_toggled", _on_pause_toggled)
		_track_connect(_pause_menu, &"journal_requested", _on_open_journal_requested)
		_track_connect(_pause_menu, &"family_boundary_lock_requested", _on_family_boundary_lock_requested)
		_track_connect(_pause_menu, &"return_to_title_requested", _on_return_to_title_requested)


func _track_connect(target: Object, sig_name: StringName, handler: Callable) -> void:
	if target == null or not is_instance_valid(target):
		return
	if not target.has_signal(sig_name):
		return
	if target.is_connected(sig_name, handler):
		return
	if target.connect(sig_name, handler) == OK:
		_tracked_connections.append({
			"target": target,
			"signal": sig_name,
			"callable": handler,
		})


func _disconnect_all_signals() -> void:
	for entry: Dictionary in _tracked_connections:
		var target: Variant = entry.get("target")
		var sig_name: StringName = entry.get("signal", &"") as StringName
		var cb: Callable = entry.get("callable", Callable()) as Callable
		if target is Object and is_instance_valid(target as Object):
			var obj: Object = target as Object
			if obj.is_connected(sig_name, cb):
				obj.disconnect(sig_name, cb)
	_tracked_connections.clear()


func _complete_event_transition(event: SceneEventDef) -> void:
	_transitioning = false
	if event != null:
		_active_stage_id = event.stage_id
		if _prop_controller != null:
			_prop_controller.configure_actions(event.tactile_actions)
	_pending_event = null
	_refresh_interaction_gate()
	transition_completed.emit(_active_stage_id)


func _clear_transient_hud(immediate: bool) -> void:
	if _subtitle_bar != null:
		_subtitle_bar.clear(immediate)
	if _choice_pills != null:
		_choice_pills.dismiss(immediate)
	if _voice_bar != null:
		_voice_bar.hide_bar(immediate)


func _set_interaction_gate(enabled: bool) -> void:
	if _stage != null:
		_stage.set_interaction_enabled(enabled)
	if _prop_controller != null:
		if not enabled:
			_prop_controller.cancel_active()
		_prop_controller.set_enabled(enabled)
	interaction_gate_changed.emit(enabled)


func _refresh_interaction_gate() -> void:
	var pause_open: bool = _pause_menu != null and _pause_menu.is_menu_open()
	var journal_open: bool = _journal != null and _journal.is_journal_open()
	var allow: bool = (
		not _shutting_down
		and not _in_title
		and not _in_finale
		and not _transitioning
		and not pause_open
		and not journal_open
		and not _is_v10_mainline_gate_active()
	)
	_set_interaction_gate(allow)


func _is_v10_mainline_gate_active() -> bool:
	var sr: Node = _story_runtime()
	return (
		sr != null
		and sr.has_method("is_waiting_v10_mainline_gate")
		and bool(sr.call("is_waiting_v10_mainline_gate"))
	)


func _pause_voice_for_modal() -> void:
	var audio: Node = _audio_stage()
	if audio == null or not audio.has_method("get_voice_state"):
		return
	var st_var: Variant = audio.call("get_voice_state")
	if st_var is VoiceNoteViewState and (st_var as VoiceNoteViewState).transport == NarrativeTypes.VoiceTransport.PLAYING:
		_paused_voice_on_modal = true
		_call_if_present(audio, &"pause_voice")


func _resume_voice_after_modal() -> void:
	if not _paused_voice_on_modal:
		return
	_paused_voice_on_modal = false
	var audio: Node = _audio_stage()
	if audio != null:
		_call_if_present(audio, &"resume_voice")


func _apply_stage_preset_if_available(stage_id: StringName, light_mood: int) -> void:
	if _stage != null and _stage.has_method("apply_scene_preset"):
		_stage.call("apply_scene_preset", stage_id, light_mood)


func _story_runtime() -> Node:
	if _story_runtime_ref != null and is_instance_valid(_story_runtime_ref):
		return _story_runtime_ref
	return get_node_or_null("/root/StoryRuntime") if is_inside_tree() else null


func _audio_stage() -> Node:
	if _audio_stage_ref != null and is_instance_valid(_audio_stage_ref):
		return _audio_stage_ref
	return get_node_or_null("/root/AudioStage") if is_inside_tree() else null


func _app_settings() -> Node:
	if _app_settings_ref != null and is_instance_valid(_app_settings_ref):
		return _app_settings_ref
	return get_node_or_null("/root/AppSettings") if is_inside_tree() else null


func _is_reduced_motion() -> bool:
	var settings: Node = _app_settings()
	if settings != null and settings.has_method("snapshot"):
		var raw: Variant = settings.call("snapshot")
		if raw is Dictionary:
			return bool((raw as Dictionary).get("reduced_motion", false))
	return false


func _get_ledger_snapshot() -> WarmthLedgerState:
	var sr: Node = _story_runtime()
	if sr != null and sr.has_method("snapshot"):
		var raw: Variant = sr.call("snapshot")
		if raw is WarmthLedgerState:
			return raw as WarmthLedgerState
	return null


func _call_if_present(target: Node, method_name: StringName, args: Array = []) -> void:
	if target == null or not is_instance_valid(target):
		return
	if target.has_method(method_name):
		target.callv(method_name, args)


func _on_settings_updated(snapshot: Dictionary) -> void:
	sync_settings(snapshot)


func _on_settings_patch_requested(patch: Dictionary) -> void:
	var settings: Node = _app_settings()
	if settings != null:
		_call_if_present(settings, &"apply_patch", [patch])


func _on_story_event_entered(event: SceneEventDef) -> void:
	transition_to_event(event, _get_ledger_snapshot(), _is_reduced_motion())


func _on_story_beat_started(beat: DialogueBeat) -> void:
	present_beat(beat, _get_ledger_snapshot(), _is_reduced_motion())


func _on_story_tactile_resolved(action: TactilePropAction) -> void:
	apply_tactile_resolution(action)


func _on_story_ledger_updated(state: WarmthLedgerState) -> void:
	sync_ledger(state)


func _on_story_journey_ended(state: WarmthLedgerState) -> void:
	var sr: Node = _story_runtime()
	var primary_phrase: String = ""
	var phrase_options: Array[String] = []
	if sr != null and sr.has_method("get_route_carryout_phrase"):
		primary_phrase = str(sr.call("get_route_carryout_phrase"))
	if sr != null and sr.has_method("get_carryout_phrase_options"):
		var raw_opts: Variant = sr.call("get_carryout_phrase_options")
		if raw_opts is Array:
			for item: Variant in (raw_opts as Array):
				phrase_options.append(str(item))
	enter_finale(state, primary_phrase, phrase_options, _is_reduced_motion())


func _on_story_silence_started(_beat_id: StringName, phase: StringName, duration_sec: float) -> void:
	enter_silence_hold(phase, duration_sec, _is_reduced_motion())


func _on_story_prop_state_reverted(stage_id: StringName, prop_id: StringName) -> void:
	revert_prop_visual(stage_id, prop_id)


func _on_story_voice_note_requested(voice_note: Dictionary) -> void:
	present_voice_note(voice_note, _is_reduced_motion())


func _on_audio_voice_state_changed(view_state: VoiceNoteViewState) -> void:
	if _voice_bar != null:
		_voice_bar.sync_story_note(view_state)


func _on_audio_voice_finished(cue_id: StringName) -> void:
	if _in_title:
		return
	var sr: Node = _story_runtime()
	if sr == null:
		return
	if sr.has_method("is_waiting_v10_mainline_gate") and bool(sr.call("is_waiting_v10_mainline_gate")):
		return
	if sr.has_method("submit_voice_note_completed"):
		sr.call("submit_voice_note_completed", cue_id, &"finished")
	elif sr.has_method("advance_beat"):
		sr.call("advance_beat")


func _on_audio_mic_presence_updated(level_db: float, active_sec: float) -> void:
	if _prop_controller != null:
		_prop_controller.submit_mic(level_db, active_sec)


func _on_audio_mic_presence_completed(_source: StringName) -> void:
	var sr: Node = _story_runtime()
	if sr != null and sr.has_method("current_beat"):
		var raw: Variant = sr.call("current_beat")
		if raw is DialogueBeat and (raw as DialogueBeat).allow_mic_voice_response:
			_call_if_present(sr, &"submit_voice_response", [(raw as DialogueBeat).beat_id])


func _on_stage_prop_ready(prop_id: StringName, hit_area: Area2D, visual: CanvasItem) -> void:
	if _prop_controller != null:
		_prop_controller.register_prop_binding(prop_id, hit_area, visual)


func _on_stage_transition_finished() -> void:
	var ev: SceneEventDef = _pending_event
	if ev == null:
		var sr: Node = _story_runtime()
		if sr != null and sr.has_method("current_event"):
			var raw: Variant = sr.call("current_event")
			if raw is SceneEventDef:
				ev = raw as SceneEventDef
	_complete_event_transition(ev)


func _on_stage_loaded(stage_id: StringName) -> void:
	_active_stage_id = stage_id
	if _condensation_painter != null and _stage != null:
		_condensation_painter.reset_fog(stage_id == &"scene_01_rain_commute_store" or stage_id == &"scene_02_apt_night_desk")
		_stage.set_condensation_wipe_mask(_condensation_painter.get_texture())


func _on_prop_action_completed(action_id: StringName) -> void:
	var sr: Node = _story_runtime()
	if sr != null:
		_call_if_present(sr, &"submit_prop_action", [action_id])


func _on_prop_gesture_active_changed(active: bool) -> void:
	if _stage != null:
		_stage.freeze_parallax_for_gesture(active)


func _on_condensation_mask_updated(mask_texture: ImageTexture) -> void:
	if _stage != null:
		_stage.set_condensation_wipe_mask(mask_texture)


func _on_choice_requested(choice_id: StringName) -> void:
	var audio: Node = _audio_stage()
	if audio != null:
		_call_if_present(audio, &"play_ui", [&"sfx_paper_rustle"])
	var sr: Node = _story_runtime()
	if sr != null:
		if sr.has_method("is_waiting_v10_mainline_gate") and bool(sr.call("is_waiting_v10_mainline_gate")):
			return
		if choice_id == ChoicePills.STORY_ADVANCE_ID:
			_call_if_present(sr, &"advance_beat")
		else:
			_call_if_present(sr, &"submit_choice", [choice_id])


func _on_voice_play_requested() -> void:
	var audio: Node = _audio_stage()
	if audio == null:
		return
	if audio.has_method("press_hold_voice"):
		audio.call("press_hold_voice")
	else:
		_call_if_present(audio, &"resume_voice")


func _on_voice_pause_requested() -> void:
	_call_if_present(_audio_stage(), &"pause_voice")


func _on_voice_resume_requested() -> void:
	_call_if_present(_audio_stage(), &"resume_voice")


func _on_voice_replay_requested() -> void:
	_call_if_present(_audio_stage(), &"replay_voice")


func _on_voice_hold_requested(position_sec: float) -> void:
	_call_if_present(_audio_stage(), &"hold_voice_at", [position_sec])


func _on_journal_delete_requested(moment_id: StringName) -> void:
	var sr: Node = _story_runtime()
	if sr != null:
		_call_if_present(sr, &"delete_moment", [moment_id])


func _on_journal_prop_rollback_requested(stage_id: StringName, prop_id: StringName, _prop_key: StringName) -> void:
	revert_prop_visual(stage_id, prop_id)


func _on_journal_echo_requested(cue_id: StringName) -> void:
	if cue_id == &"":
		return
	var audio: Node = _audio_stage()
	if audio != null:
		_call_if_present(audio, &"play_voice_by_id", [cue_id])


func _on_journal_close_requested() -> void:
	_refresh_interaction_gate()
	_resume_voice_after_modal()


func _on_open_journal_requested() -> void:
	if _journal == null:
		return
	if _pause_menu != null and _pause_menu.is_menu_open():
		_pause_menu.close_menu()
	_pause_voice_for_modal()
	_set_interaction_gate(false)
	_journal.open_journal(_get_ledger_snapshot())


func _on_pause_toggled(paused: bool) -> void:
	if paused:
		_pause_voice_for_modal()
		_set_interaction_gate(false)
	else:
		_refresh_interaction_gate()
		_resume_voice_after_modal()


func _on_family_boundary_lock_requested() -> void:
	var sr: Node = _story_runtime()
	if sr != null:
		_call_if_present(sr, &"lock_family_boundary")


func _on_return_to_title_requested() -> void:
	var sr: Node = _story_runtime()
	var can_continue: bool = sr != null and sr.has_method("has_save") and bool(sr.call("has_save", &"slot_1"))
	enter_title(can_continue, _is_reduced_motion())
	title_return_requested.emit()


func _on_finale_stay_here_requested() -> void:
	enter_morning_roam(_get_ledger_snapshot(), _is_reduced_motion())


func _on_finale_exit_chosen(exit_id: StringName, _carried_phrase: String) -> void:
	var sr: Node = _story_runtime()
	if sr != null:
		_call_if_present(sr, &"record_keepsake_exit", [exit_id])
