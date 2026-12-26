class_name MainSceneController
extends Node

## Sole composition root on res://scenes/main.tscn.
## Wires AppSettings, AudioStage, and StoryRuntime autoloads to SceneStage25D,
## TactilePropController, CondensationPainter, the Minimal Cinema UI layer, and
## Stage 3 polish modules (SceneTransitionBridge, ImplicitSignalTracker,
## PropAnchorLayout, WindowWeatherRig, FoleyAndAmbienceDirector,
## CinemaHUDCoordinator, VoiceWhisperPrompt, KeepsakeCardExporter) following
## strict "Call Down, Signal Up" discipline with zero circular dependencies.
## Resolves autoload singletons via /root/<Name> so SceneTree builders and headless
## QA runners can load and instantiate res://scenes/main.tscn cleanly.

signal shutdown_completed()
signal stage_ready(stage_id: StringName)
signal keepsake_card_exported(output_path: String, err: Error)

const TITLE_STAGE_ID: StringName = &"scene_00_title_warm_window"
const FINALE_STAGE_ID: StringName = &"scene_05_morning_open_window"
const FINALE_EVENT_ID: StringName = &"A4_FINALE_KEEPSAKE"
const DESIGN_SIZE: Vector2 = Vector2(1280.0, 720.0)

const OPTIONAL_TRACKER_PATHS: PackedStringArray = [
	"res://scripts/core/implicit_signal_tracker.gd",
	"res://scripts/domain/implicit_signal_tracker.gd",
]
const OPTIONAL_ANCHOR_PATHS: PackedStringArray = [
	"res://scripts/stage/prop_anchor_layout.gd",
	"res://scripts/interaction/prop_anchor_layout.gd",
]
const OPTIONAL_EXPORTER_PATHS: PackedStringArray = [
	"res://scripts/ui/keepsake_card_exporter.gd",
]

var _stage_host: Node2D = null
var _stage: SceneStage25D = null
var _prop_controller: TactilePropController = null
var _condensation_painter: CondensationPainter = null
var _cinema_hud: CanvasLayer = null
var _title_screen: TitleScreen = null
var _subtitle_bar: MinimalSubtitleBar = null
var _choice_pills: ChoicePills = null
var _voice_bar: WeChatVoiceBar = null
var _journal: WarmKeepsakeJournal = null
var _finale_view: FinaleMontageView = null
var _pause_menu: QuietPauseMenu = null

## Stage 3 optional integration modules (Node or RefCounted, discovered dynamically).
var _transition_bridge: Node = null
var _foley_director: Node = null
var _window_weather_rig: Node = null
var _voice_whisper_prompt: Control = null
var _implicit_tracker: Variant = null
var _prop_anchor_layout: Variant = null
var _keepsake_exporter: Variant = null
var _fusion_enabled: bool = true
var _fusion_cursor_overlay: FusionCursorOverlay = null
var _fusion_director: FusionActDirector = null

var _bootstrapped: bool = false
var _shutting_down: bool = false
var _in_title: bool = true
var _in_finale_montage: bool = false
var _roaming_morning_room: bool = false
var _transitioning: bool = false
var _run_mode: NarrativeTypes.RunMode = NarrativeTypes.RunMode.FULL_RUN
var _cast_seed: int = 104729
var _smoke_shot_path: String = ""
var _qa_mode: NarrativeTypes.QAMode = NarrativeTypes.QAMode.NONE
var _mic_hold_key_down: bool = false


func _ready() -> void:
	get_tree().set_auto_accept_quit(false)
	bootstrap()


func _exit_tree() -> void:
	prepare_shutdown()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		prepare_shutdown()
		if get_tree() != null:
			get_tree().quit(0)


func _process(delta: float) -> void:
	if _shutting_down:
		return
	var in_title_now: bool = _is_in_title()
	var in_finale_now: bool = _is_in_finale()
	var transitioning_now: bool = _is_transitioning()
	if _prop_controller != null and not in_title_now and not in_finale_now and not transitioning_now:
		_prop_controller.step_idle(delta)
	if _mic_hold_key_down and not in_title_now and not in_finale_now:
		_drive_mic_hold_fallback(delta, true)


func _unhandled_input(event: InputEvent) -> void:
	if _shutting_down:
		return

	if _is_in_title() or _is_in_finale():
		return
	if _pause_menu != null and _pause_menu.is_menu_open():
		return
	if _journal != null and _journal.is_journal_open():
		return

	if _prop_controller != null and not _is_transitioning():
		if _prop_controller.handle_pointer_event(event):
			get_viewport().set_input_as_handled()
			return

	if _is_mic_hold_pressed(event):
		if _active_beat_accepts_mic_hold():
			_mic_hold_key_down = true
			get_viewport().set_input_as_handled()
			return
	elif _mic_hold_key_down and _is_mic_hold_released(event):
		_mic_hold_key_down = false
		_drive_mic_hold_fallback(0.0, false)
		get_viewport().set_input_as_handled()
		return

	if not _is_roaming_morning() and not _is_transitioning():
		var sr: Node = _story_runtime()
		var advance_pressed: bool = (InputMap.has_action(&"interact") and event.is_action_pressed(&"interact", false)) or event.is_action_pressed(&"ui_accept")
		if sr != null and advance_pressed:
			if _can_advance_story_from_input(sr):
				sr.call("advance_beat")
			get_viewport().set_input_as_handled()
		elif sr != null and event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
				if _can_advance_story_from_input(sr):
					sr.call("advance_beat")
				get_viewport().set_input_as_handled()


func _can_advance_story_from_input(sr: Node) -> bool:
	if sr == null:
		return false
	var beat_raw: Variant = sr.call("current_beat") if sr.has_method("current_beat") else null
	if beat_raw is DialogueBeat:
		var beat: DialogueBeat = beat_raw as DialogueBeat
		if not beat.choices.is_empty():
			return false
	if sr.has_method("has_uncompleted_required_actions") and bool(sr.call("has_uncompleted_required_actions")):
		return false
	return true


func bootstrap() -> void:
	if _bootstrapped:
		return
	_bootstrapped = true
	_resolve_scene_nodes()
	_resolve_stage3_modules()
	_parse_cmdline_args()
	_wire_transition_bridge_and_signals()
	_configure_localized_ui_strings()
	_ensure_voice_bindings_loaded()
	_setup_fusion_layers()
	_apply_settings_to_all(_get_settings_snapshot())
	_enter_title_screen()

	if _qa_mode == NarrativeTypes.QAMode.SMOKE:
		run_smoke_test(_smoke_shot_path)


func prepare_shutdown() -> void:
	if _shutting_down:
		return
	_shutting_down = true
	_mic_hold_key_down = false

	if _transition_bridge != null and is_instance_valid(_transition_bridge) and _transition_bridge.has_method("prepare_shutdown"):
		_transition_bridge.call("prepare_shutdown")
	if _foley_director != null and is_instance_valid(_foley_director) and _foley_director.has_method("prepare_shutdown"):
		_foley_director.call("prepare_shutdown")
	if _window_weather_rig != null and is_instance_valid(_window_weather_rig) and _window_weather_rig.has_method("prepare_shutdown"):
		_window_weather_rig.call("prepare_shutdown")
	if _voice_whisper_prompt != null and is_instance_valid(_voice_whisper_prompt):
		if _voice_whisper_prompt.has_method("unbind_sensor"):
			_voice_whisper_prompt.call("unbind_sensor")
		if _voice_whisper_prompt.has_method("prepare_shutdown"):
			_voice_whisper_prompt.call("prepare_shutdown")
	if _cinema_hud != null and is_instance_valid(_cinema_hud) and _cinema_hud.has_method("prepare_shutdown"):
		_cinema_hud.call("prepare_shutdown")

	if _prop_controller != null and is_instance_valid(_prop_controller):
		_prop_controller.prepare_shutdown()
	if _stage != null and is_instance_valid(_stage):
		_stage.prepare_shutdown()
	if _title_screen != null and is_instance_valid(_title_screen):
		_title_screen.prepare_shutdown()
	if _subtitle_bar != null and is_instance_valid(_subtitle_bar):
		_subtitle_bar.prepare_shutdown()
	if _choice_pills != null and is_instance_valid(_choice_pills):
		_choice_pills.prepare_shutdown()
	if _voice_bar != null and is_instance_valid(_voice_bar):
		_voice_bar.prepare_shutdown()
	if _journal != null and is_instance_valid(_journal):
		_journal.prepare_shutdown()
	if _finale_view != null and is_instance_valid(_finale_view):
		_finale_view.prepare_shutdown()
	if _pause_menu != null and is_instance_valid(_pause_menu):
		_pause_menu.prepare_shutdown()

	_implicit_tracker = null
	_prop_anchor_layout = null
	_keepsake_exporter = null
	if _fusion_director != null and is_instance_valid(_fusion_director):
		_fusion_director.prepare_shutdown()
	if _fusion_cursor_overlay != null and is_instance_valid(_fusion_cursor_overlay):
		_fusion_cursor_overlay.prepare_shutdown()

	var sr: Node = _story_runtime()
	if sr != null and sr.has_method("prepare_shutdown"):
		sr.call("prepare_shutdown")
	var audio: Node = _audio_stage()
	if audio != null and audio.has_method("prepare_shutdown"):
		audio.call("prepare_shutdown")
	var settings: Node = _app_settings()
	if settings != null and settings.has_method("prepare_shutdown"):
		settings.call("prepare_shutdown")
	shutdown_completed.emit()


func run_smoke_test(shot_path: String) -> void:
	_smoke_shot_path = shot_path
	_qa_mode = NarrativeTypes.QAMode.SMOKE
	_call_deferred_smoke.call_deferred()


func run_qa_mode(mode: NarrativeTypes.QAMode, options: Dictionary) -> void:
	_qa_mode = mode
	if options.has("run_mode"):
		_run_mode = int(options["run_mode"]) as NarrativeTypes.RunMode
	if options.has("cast_seed"):
		_cast_seed = int(options["cast_seed"])
	if options.has("shot_path"):
		_smoke_shot_path = String(options["shot_path"])
	if mode == NarrativeTypes.QAMode.SMOKE:
		run_smoke_test(_smoke_shot_path)


func export_keepsake_card(phrase: String, output_path: String = "") -> Error:
	if _keepsake_exporter == null or not (_keepsake_exporter is Object):
		return ERR_UNAVAILABLE
	var exp_obj: Object = _keepsake_exporter as Object
	if not exp_obj.has_method("export_phrase_card"):
		return ERR_UNAVAILABLE
	var err: Error = OK
	if output_path.is_empty():
		err = int(exp_obj.call("export_phrase_card", phrase)) as Error
	else:
		err = int(exp_obj.call("export_phrase_card", phrase, output_path)) as Error
	keepsake_card_exported.emit(output_path, err)
	return err


func get_stage() -> SceneStage25D:
	return _stage


func get_prop_controller() -> TactilePropController:
	return _prop_controller


func get_title_screen() -> TitleScreen:
	return _title_screen


func get_subtitle_bar() -> MinimalSubtitleBar:
	return _subtitle_bar


func get_choice_pills() -> ChoicePills:
	return _choice_pills


func get_voice_bar() -> WeChatVoiceBar:
	return _voice_bar


func get_keepsake_journal() -> WarmKeepsakeJournal:
	return _journal


func get_finale_view() -> FinaleMontageView:
	return _finale_view


func get_pause_menu() -> QuietPauseMenu:
	return _pause_menu


func get_transition_bridge() -> Node:
	return _transition_bridge


func get_foley_director() -> Node:
	return _foley_director


func get_hud_coordinator() -> CanvasLayer:
	return _cinema_hud


func get_voice_whisper_prompt() -> Control:
	return _voice_whisper_prompt


func get_window_weather_rig() -> Node:
	return _window_weather_rig


func get_implicit_tracker() -> Variant:
	return _implicit_tracker


func get_prop_anchor_layout() -> Variant:
	return _prop_anchor_layout


func get_keepsake_exporter() -> Variant:
	return _keepsake_exporter


func _app_settings() -> Node:
	return get_node_or_null("/root/AppSettings") if is_inside_tree() else null


func _audio_stage() -> Node:
	return get_node_or_null("/root/AudioStage") if is_inside_tree() else null


func _story_runtime() -> Node:
	return get_node_or_null("/root/StoryRuntime") if is_inside_tree() else null


func _resolve_scene_nodes() -> void:
	_stage_host = get_node_or_null("StageHost") as Node2D
	_stage = get_node_or_null("StageHost/SceneStage25D") as SceneStage25D
	_prop_controller = get_node_or_null("TactilePropController") as TactilePropController
	_condensation_painter = get_node_or_null("TactilePropController/CondensationPainter") as CondensationPainter
	_cinema_hud = get_node_or_null("CinemaHUD") as CanvasLayer
	_title_screen = get_node_or_null("CinemaHUD/TitleScreen") as TitleScreen
	_subtitle_bar = get_node_or_null("CinemaHUD/MinimalSubtitleBar") as MinimalSubtitleBar
	_choice_pills = get_node_or_null("CinemaHUD/ChoicePills") as ChoicePills
	_voice_bar = get_node_or_null("CinemaHUD/WeChatVoiceBar") as WeChatVoiceBar
	_journal = get_node_or_null("CinemaHUD/WarmKeepsakeJournal") as WarmKeepsakeJournal
	_finale_view = get_node_or_null("CinemaHUD/FinaleMontageView") as FinaleMontageView
	_pause_menu = get_node_or_null("CinemaHUD/QuietPauseMenu") as QuietPauseMenu


func _resolve_stage3_modules() -> void:
	_transition_bridge = get_node_or_null("SceneTransitionBridge")
	_foley_director = get_node_or_null("FoleyAndAmbienceDirector")
	_window_weather_rig = get_node_or_null("StageHost/SceneStage25D/WindowWeatherRig")
	_voice_whisper_prompt = get_node_or_null("CinemaHUD/VoiceWhisperPrompt") as Control

	var tracker_node: Node = get_node_or_null("ImplicitSignalTracker")
	_implicit_tracker = tracker_node if tracker_node != null else _try_instantiate_optional(OPTIONAL_TRACKER_PATHS)

	var anchor_node: Node = get_node_or_null("StageHost/SceneStage25D/PropAnchorLayout")
	_prop_anchor_layout = anchor_node if anchor_node != null else _try_instantiate_optional(OPTIONAL_ANCHOR_PATHS)

	var exporter_node: Node = get_node_or_null("CinemaHUD/KeepsakeCardExporter")
	_keepsake_exporter = exporter_node if exporter_node != null else _try_instantiate_optional(OPTIONAL_EXPORTER_PATHS)

	# Bind WindowWeatherRig to SceneStage25D cleanly when present.
	if _window_weather_rig != null and _stage != null and _window_weather_rig.has_method("bind_stage"):
		_window_weather_rig.call("bind_stage", _stage)

	# Bind VoiceWhisperPrompt to AudioStage's live MicPresenceSensor if both exist.
	var audio: Node = _audio_stage()
	if _voice_whisper_prompt != null and audio != null and audio.has_method("get_mic_presence_sensor"):
		var sensor_var: Variant = audio.call("get_mic_presence_sensor")
		if sensor_var is MicPresenceSensor and _voice_whisper_prompt.has_method("bind_sensor"):
			_voice_whisper_prompt.call("bind_sensor", sensor_var as MicPresenceSensor)

	# Bind CinemaHUDCoordinator (on CinemaHUD) to AppSettings & child widgets cleanly.
	if _cinema_hud != null and _cinema_hud.has_method("bind_widgets"):
		_cinema_hud.call("bind_widgets", _title_screen, _subtitle_bar, _choice_pills, _voice_bar)
	if _cinema_hud != null and _cinema_hud.has_method("bind_app_settings"):
		_cinema_hud.call("bind_app_settings", _app_settings())


func _try_instantiate_optional(candidate_paths: PackedStringArray) -> Variant:
	for path: String in candidate_paths:
		if not FileAccess.file_exists(path):
			continue
		var res: Resource = load(path)
		if res is Script:
			var scr: Script = res as Script
			if scr.can_instantiate():
				var base_type: StringName = scr.get_instance_base_type()
				if not ClassDB.is_parent_class(base_type, &"Node"):
					return scr.new()
	return null


func _ensure_voice_bindings_loaded() -> void:
	var sr: Node = _story_runtime()
	if sr != null and sr.has_method("load_voice_bindings"):
		if not sr.has_method("get_voice_binding_count") or int(sr.call("get_voice_binding_count")) == 0:
			sr.call("load_voice_bindings")
	if _foley_director != null and _foley_director.has_method("is_manifest_loaded") and _foley_director.has_method("load_manifest"):
		if not bool(_foley_director.call("is_manifest_loaded")):
			_foley_director.call("load_manifest")


func _wire_transition_bridge_and_signals() -> void:
	# Always connect TitleScreen entry/continue/toggles directly on MainSceneController.
	if _title_screen != null:
		if not _title_screen.start_requested.is_connected(_on_title_start_requested):
			_title_screen.start_requested.connect(_on_title_start_requested)
		if not _title_screen.continue_requested.is_connected(_on_title_continue_requested):
			_title_screen.continue_requested.connect(_on_title_continue_requested)
		if not _title_screen.settings_patch_requested.is_connected(_on_ui_settings_patch_requested):
			_title_screen.settings_patch_requested.connect(_on_ui_settings_patch_requested)
		if not _title_screen.subtitles_toggled.is_connected(_on_title_subtitles_toggled):
			_title_screen.subtitles_toggled.connect(_on_title_subtitles_toggled)
		if not _title_screen.audio_toggled.is_connected(_on_title_audio_toggled):
			_title_screen.audio_toggled.connect(_on_title_audio_toggled)

	# Connect VoiceWhisperPrompt confirmation -> StoryRuntime.submit_voice_response.
	if _voice_whisper_prompt != null:
		_connect_if_present(_voice_whisper_prompt, &"presence_confirmed", _on_whisper_presence_confirmed)

	# Connect FinaleMontageView phrase_copied -> optional KeepsakeCardExporter.
	if _finale_view != null:
		_connect_if_present(_finale_view, &"phrase_copied", _on_finale_phrase_copied)

	# If SceneTransitionBridge is mounted, delegate core cross-module signal routing to it
	# so every signal has a single authoritative owner with zero duplicate handlers.
	if _transition_bridge != null and _transition_bridge.has_method("bind_from_root"):
		_transition_bridge.call("set_services", _story_runtime(), _audio_stage(), _app_settings(), _foley_director)
		_transition_bridge.call("bind_from_root", self)
		_connect_if_present(_transition_bridge, &"transition_completed", _on_bridge_transition_completed)
		_connect_if_present(_transition_bridge, &"title_return_requested", _on_return_to_title_requested)
		_connect_stage3_observer_hooks()
		return

	# Fallback direct wiring when SceneTransitionBridge is absent.
	_wire_direct_stage2_bindings()


func _connect_stage3_observer_hooks() -> void:
	# Lightweight additive Stage 3 hooks (never duplicating bridge actions):
	# - Apply PropAnchorLayout + WindowWeatherRig on stage loads
	# - Show/dismiss VoiceWhisperPrompt on mic-capable beats
	# - Sync CinemaHUDCoordinator silence & modal states
	# - Play FoleyAndAmbienceDirector music crossfade on events & foley on tactile actions
	var sr: Node = _story_runtime()
	if sr != null:
		_connect_if_present(sr, &"beat_silence_started", _on_stage3_silence_started)
		_connect_if_present(sr, &"tactile_resolved", _on_stage3_tactile_resolved)


func _wire_direct_stage2_bindings() -> void:
	if _prop_controller != null and _stage != null:
		_prop_controller.bind_stage(_stage)
		if _condensation_painter != null:
			_condensation_painter.ensure_initialized()
			_prop_controller.register_condensation_painter(&"prop_store_glass", _condensation_painter)
			_prop_controller.register_condensation_painter(&"prop_fog_glass", _condensation_painter)
			_prop_controller.register_condensation_painter(&"prop_rain_window", _condensation_painter)

	var audio: Node = _audio_stage()
	if _voice_bar != null and audio != null and audio.has_method("get_voice_note_player"):
		var vnp_var: Variant = audio.call("get_voice_note_player")
		if vnp_var is Node:
			_voice_bar.bind_voice_note_player(vnp_var as Node, false)

	var settings: Node = _app_settings()
	if settings != null:
		_connect_if_present(settings, &"settings_updated", _on_settings_updated)

	var sr: Node = _story_runtime()
	if sr != null:
		_connect_if_present(sr, &"event_entered", _on_story_event_entered)
		_connect_if_present(sr, &"beat_started", _on_story_beat_started)
		_connect_if_present(sr, &"tactile_resolved", _on_story_tactile_resolved)
		_connect_if_present(sr, &"ledger_updated", _on_story_ledger_updated)
		_connect_if_present(sr, &"journey_ended", _on_story_journey_ended)
		_connect_if_present(sr, &"beat_silence_started", _on_story_silence_started)
		_connect_if_present(sr, &"prop_state_reverted", _on_story_prop_state_reverted)
		_connect_if_present(sr, &"voice_note_requested", _on_story_voice_note_requested)

	if audio != null:
		_connect_if_present(audio, &"voice_state_changed", _on_audio_voice_state_changed)
		_connect_if_present(audio, &"voice_finished", _on_audio_voice_finished)
		_connect_if_present(audio, &"mic_presence_updated", _on_audio_mic_presence_updated)
		_connect_if_present(audio, &"mic_presence_completed", _on_audio_mic_presence_completed)

	if _stage != null:
		_connect_if_present(_stage, &"prop_ready", _on_stage_prop_ready)
		_connect_if_present(_stage, &"transition_finished", _on_stage_transition_finished)
		_connect_if_present(_stage, &"stage_loaded", _on_stage_loaded)

	if _prop_controller != null:
		_connect_if_present(_prop_controller, &"action_completed", _on_prop_action_completed)
		_connect_if_present(_prop_controller, &"gesture_active_changed", _on_prop_gesture_active_changed)

	if _condensation_painter != null:
		_connect_if_present(_condensation_painter, &"mask_updated", _on_condensation_mask_updated)

	if _choice_pills != null:
		_connect_if_present(_choice_pills, &"choice_requested", _on_choice_requested)

	if _voice_bar != null:
		_connect_if_present(_voice_bar, &"play_requested", _on_voice_play_requested)
		_connect_if_present(_voice_bar, &"pause_requested", _on_voice_pause_requested)
		_connect_if_present(_voice_bar, &"resume_requested", _on_voice_resume_requested)
		_connect_if_present(_voice_bar, &"replay_requested", _on_voice_replay_requested)
		_connect_if_present(_voice_bar, &"hold_requested", _on_voice_hold_requested)

	if _journal != null:
		_connect_if_present(_journal, &"delete_requested", _on_journal_delete_requested)
		_connect_if_present(_journal, &"echo_requested", _on_journal_echo_requested)
		_connect_if_present(_journal, &"close_requested", _on_journal_close_requested)

	if _finale_view != null:
		_connect_if_present(_finale_view, &"stay_here_requested", _on_finale_stay_here_requested)
		_connect_if_present(_finale_view, &"exit_chosen", _on_finale_exit_chosen)
		_connect_if_present(_finale_view, &"journal_requested", _on_open_journal_requested)

	if _pause_menu != null:
		_connect_if_present(_pause_menu, &"patch_requested", _on_ui_settings_patch_requested)
		_connect_if_present(_pause_menu, &"pause_toggled", _on_pause_toggled)
		_connect_if_present(_pause_menu, &"journal_requested", _on_open_journal_requested)
		_connect_if_present(_pause_menu, &"family_boundary_lock_requested", _on_family_boundary_lock_requested)
		_connect_if_present(_pause_menu, &"return_to_title_requested", _on_return_to_title_requested)


func _connect_if_present(target: Node, sig_name: StringName, handler: Callable) -> void:
	if target.has_signal(sig_name) and not target.is_connected(sig_name, handler):
		target.connect(sig_name, handler)


func _configure_localized_ui_strings() -> void:
	var table: Dictionary = {}
	var sr: Node = _story_runtime()
	if sr != null and sr.has_method("get_strings_table"):
		var raw: Variant = sr.call("get_strings_table")
		if raw is Dictionary:
			table = raw as Dictionary
	if table.is_empty():
		return
	if _journal != null:
		_journal.configure_strings(table)
	if _finale_view != null:
		_finale_view.configure_strings(table)
	if _pause_menu != null:
		_pause_menu.configure_strings(table)


func _enter_title_screen() -> void:
	_in_title = true
	_in_finale_montage = false
	_roaming_morning_room = false
	_transitioning = false
	var reduced: bool = _is_reduced_motion()
	var sr: Node = _story_runtime()
	var can_cont: bool = sr != null and bool(sr.call("has_save", &"slot_1"))

	if _voice_whisper_prompt != null and _voice_whisper_prompt.has_method("dismiss"):
		_voice_whisper_prompt.call("dismiss", true)
	if _fusion_director != null:
		_fusion_director.deactivate_fusion()
	if _fusion_enabled and _voice_bar != null:
		_voice_bar.hide_bar(true)
		_voice_bar.visible = false

	if _title_screen != null:
		var title_zh: String = _resolve_story_text(&"title.game_name", "给明天留一份")
		var title_en: String = _resolve_story_text(&"title.subtitle_en", "Save Some for Tomorrow")
		var enter_zh: String = _resolve_story_text(&"title.btn.enter", "进入")
		var cont_zh: String = _resolve_story_text(&"title.btn.continue", "继续")
		_title_screen.render(can_cont, title_zh, enter_zh, cont_zh, title_en)

	if _transition_bridge != null and _transition_bridge.has_method("enter_title"):
		_transition_bridge.call("enter_title", can_cont, reduced)
		if _foley_director != null and _foley_director.has_method("crossfade_scene_music"):
			_foley_director.call("crossfade_scene_music", TITLE_STAGE_ID, 0.0, 0)
		return

	if _stage != null:
		_stage.load_stage(TITLE_STAGE_ID, {}, int(NarrativeTypes.LightingMood.WARM_LAMP))
		_stage.set_interaction_enabled(false)
	if _prop_controller != null:
		_prop_controller.set_enabled(false)
		_prop_controller.cancel_active()
	if _subtitle_bar != null:
		_subtitle_bar.clear(true)
	if _choice_pills != null:
		_choice_pills.dismiss(true)
	if _voice_bar != null:
		_voice_bar.hide_bar(true)
	if _journal != null:
		_journal.close_journal()
	if _finale_view != null:
		_finale_view.dismiss_montage()
	if _pause_menu != null:
		_pause_menu.close_menu()
		_pause_menu.set_corner_icon_visible(false)

	var audio: Node = _audio_stage()
	if audio != null:
		audio.call("stop_voice")
		audio.call("stop_mic")
		audio.call("set_scene_sound", &"AMB_RAIN", 0)

	if _title_screen != null:
		_title_screen.show_screen(can_cont, reduced)


func _apply_settings_to_all(settings: Dictionary) -> void:
	if _transition_bridge != null and _transition_bridge.has_method("sync_settings"):
		_transition_bridge.call("sync_settings", settings)

	var audio: Node = _audio_stage()
	if audio != null and audio.has_method("apply_settings"):
		audio.call("apply_settings", settings)
	var reduced: bool = bool(settings.get("reduced_motion", false))
	var tap_drag: bool = bool(settings.get("tap_replace_drag", false))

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
	if _fusion_director != null:
		_fusion_director.apply_settings(settings)
	_apply_stage3_settings(settings)


func _apply_stage3_settings(settings: Dictionary) -> void:
	var reduced: bool = bool(settings.get("reduced_motion", false))
	if _cinema_hud != null and _cinema_hud.has_method("apply_settings"):
		_cinema_hud.call("apply_settings", settings)
	if _voice_whisper_prompt != null and _voice_whisper_prompt.has_method("apply_settings"):
		_voice_whisper_prompt.call("apply_settings", settings)
	if _window_weather_rig != null:
		if _window_weather_rig.has_method("apply_settings"):
			_window_weather_rig.call("apply_settings", settings)
		elif _window_weather_rig.has_method("set_reduced_motion"):
			_window_weather_rig.call("set_reduced_motion", reduced)


func _apply_stage_anchors_and_weather(stage_id: StringName, lighting_mood: int = -1) -> void:
	if _stage != null and _prop_anchor_layout != null and _prop_anchor_layout is Object:
		var layout_obj: Object = _prop_anchor_layout as Object
		if layout_obj.has_method("get_anchors_for_scene") and _stage.has_method("set_prop_anchor_positions"):
			var anchors_var: Variant = layout_obj.call("get_anchors_for_scene", String(stage_id), DESIGN_SIZE)
			if anchors_var is Dictionary and not (anchors_var as Dictionary).is_empty():
				_stage.call("set_prop_anchor_positions", anchors_var as Dictionary)

	if _window_weather_rig != null:
		if _window_weather_rig.has_method("configure_for_stage"):
			_window_weather_rig.call("configure_for_stage", stage_id)
		elif _window_weather_rig.has_method("apply_scene_weather"):
			_window_weather_rig.call("apply_scene_weather", stage_id, lighting_mood)
		elif _window_weather_rig.has_method("set_scene"):
			_window_weather_rig.call("set_scene", stage_id)


func _on_stage3_settings_updated(settings: Dictionary) -> void:
	_apply_stage3_settings(settings)


func _on_stage3_stage_loaded(stage_id: StringName) -> void:
	_apply_stage_anchors_and_weather(stage_id, -1)
	stage_ready.emit(stage_id)


func _on_stage3_event_entered(event: SceneEventDef) -> void:
	if event == null:
		return
	if _voice_whisper_prompt != null and _voice_whisper_prompt.has_method("dismiss"):
		_voice_whisper_prompt.call("dismiss", _is_reduced_motion())
	_apply_stage_anchors_and_weather(event.stage_id, int(event.lighting_mood))
	if _foley_director != null and _foley_director.has_method("crossfade_scene_music"):
		var fade_sec: float = 0.0 if _is_reduced_motion() else 1.6
		_foley_director.call("crossfade_scene_music", event.stage_id, fade_sec, event.music_stem_level)


func _on_stage3_beat_started(beat: DialogueBeat) -> void:
	if beat == null:
		return
	if _voice_whisper_prompt != null:
		if beat.allow_mic_voice_response and _voice_whisper_prompt.has_method("present"):
			_voice_whisper_prompt.call("present", _is_reduced_motion(), beat.mic_fallback_label)
		elif not beat.allow_mic_voice_response and _voice_whisper_prompt.has_method("dismiss"):
			_voice_whisper_prompt.call("dismiss", _is_reduced_motion())


func _on_stage3_silence_started(_beat_id: StringName, _phase: StringName, duration_sec: float) -> void:
	if _voice_whisper_prompt != null and _voice_whisper_prompt.has_method("dismiss"):
		_voice_whisper_prompt.call("dismiss", _is_reduced_motion())
	if _cinema_hud != null and _cinema_hud.has_method("begin_silence_hold") and duration_sec >= 2.5:
		_cinema_hud.call("begin_silence_hold", clampf(duration_sec, 2.5, 5.0))


func _on_stage3_tactile_resolved(action: TactilePropAction) -> void:
	if action == null:
		return
	if _foley_director != null and _foley_director.has_method("play_foley_for_action"):
		_foley_director.call("play_foley_for_action", action)
	if _implicit_tracker != null and _implicit_tracker is Object:
		var tracker_obj: Object = _implicit_tracker as Object
		if tracker_obj.has_method("record_signal"):
			var sr: Node = _story_runtime()
			if sr != null and sr.has_method("mutable_profile"):
				var profile: Variant = sr.call("mutable_profile")
				if profile is ImplicitProfile:
					tracker_obj.call("record_signal", profile, action.action_id)


func _on_bridge_transition_completed(stage_id: StringName) -> void:
	_transitioning = false
	stage_ready.emit(stage_id)


func _on_whisper_presence_confirmed(_source: StringName) -> void:
	var sr: Node = _story_runtime()
	if sr != null and sr.has_method("current_beat"):
		var beat_var: Variant = sr.call("current_beat")
		if beat_var is DialogueBeat:
			sr.call("submit_voice_response", (beat_var as DialogueBeat).beat_id)


func _on_finale_phrase_copied(clean_phrase: String) -> void:
	if not clean_phrase.strip_edges().is_empty():
		export_keepsake_card(clean_phrase)


func _on_settings_updated(settings: Dictionary) -> void:
	_apply_settings_to_all(settings)


func _on_title_start_requested() -> void:
	_play_ui_sfx(&"sfx_paper_rustle")
	_leave_title_for_story()
	if _fusion_enabled and _fusion_director != null:
		if _subtitle_bar != null:
			_subtitle_bar.clear(true)
		if _choice_pills != null:
			_choice_pills.dismiss(true)
		if _voice_bar != null:
			_voice_bar.hide_bar(true)
		if _prop_controller != null:
			_prop_controller.set_enabled(false)
		if _stage != null:
			_stage.set_interaction_enabled(false)
		_fusion_director.begin_act_1()
		return
	var sr: Node = _story_runtime()
	if sr != null:
		sr.call("start_new", _run_mode, _cast_seed)


func _setup_fusion_layers() -> void:
	if not _fusion_enabled or _qa_mode != NarrativeTypes.QAMode.NONE:
		return
	if _fusion_cursor_overlay == null:
		_fusion_cursor_overlay = FusionCursorOverlay.new()
		add_child(_fusion_cursor_overlay)
	if _fusion_director == null and _cinema_hud != null:
		_fusion_director = FusionActDirector.new()
		_cinema_hud.add_child(_fusion_director)
		_fusion_director.bind_dependencies(_stage, _fusion_cursor_overlay, _audio_stage())
		_fusion_director.set_modal_blocker(func() -> bool:
			return _in_title or _transitioning or (_pause_menu != null and _pause_menu.is_menu_open()) or (_journal != null and _journal.is_journal_open())
		)


func get_fusion_director() -> FusionActDirector:
	return _fusion_director


func get_fusion_cursor_overlay() -> FusionCursorOverlay:
	return _fusion_cursor_overlay


func set_fusion_enabled(enabled: bool) -> void:
	_fusion_enabled = enabled


func _on_title_continue_requested() -> void:
	_play_ui_sfx(&"sfx_paper_rustle")
	if _fusion_director != null:
		_fusion_director.deactivate_fusion()
	_leave_title_for_story()
	var sr: Node = _story_runtime()
	if sr != null:
		if not bool(sr.call("continue_saved", &"slot_1")):
			sr.call("start_new", _run_mode, _cast_seed)


func _leave_title_for_story() -> void:
	_in_title = false
	_in_finale_montage = false
	_roaming_morning_room = false
	if _transition_bridge != null and _transition_bridge.has_method("leave_title"):
		_transition_bridge.call("leave_title", _is_reduced_motion())
		return
	if _title_screen != null:
		_title_screen.hide_screen(_is_reduced_motion())
	if _pause_menu != null:
		_pause_menu.set_corner_icon_visible(true)


func _on_title_subtitles_toggled(enabled: bool) -> void:
	_patch_settings({"captions_enabled": enabled})


func _on_title_audio_toggled(enabled: bool) -> void:
	_patch_settings({"master_linear": 1.0 if enabled else 0.0})


func _on_ui_settings_patch_requested(patch: Dictionary) -> void:
	_patch_settings(patch)


func _on_story_event_entered(event: SceneEventDef) -> void:
	if event == null:
		return
	var reduced: bool = _is_reduced_motion()
	var ledger: WarmthLedgerState = _get_ledger_snapshot()
	var prop_states: Dictionary[StringName, StringName] = _extract_stage_prop_states(ledger, event.stage_id)

	_transitioning = true
	if _prop_controller != null:
		_prop_controller.set_enabled(false)
		_prop_controller.cancel_active()
	if _stage != null:
		_stage.set_interaction_enabled(false)

	if _subtitle_bar != null:
		_subtitle_bar.clear(reduced)
	if _choice_pills != null:
		_choice_pills.dismiss(reduced)
	if _voice_bar != null:
		_voice_bar.hide_bar(reduced)
	if _voice_whisper_prompt != null and _voice_whisper_prompt.has_method("dismiss"):
		_voice_whisper_prompt.call("dismiss", reduced)

	var audio: Node = _audio_stage()
	if audio != null:
		audio.call("stop_mic")
		audio.call("set_scene_sound", event.ambience_track_id, event.music_stem_level)
		if audio.has_method("start_scene_voice_bed"):
			audio.call("start_scene_voice_bed", event.stage_id)
	if _foley_director != null and _foley_director.has_method("crossfade_scene_music"):
		var fade_sec: float = 0.0 if reduced else 1.6
		_foley_director.call("crossfade_scene_music", event.stage_id, fade_sec, event.music_stem_level)

	if _stage != null:
		if _stage.get_current_stage_id() == &"" or _stage.get_current_stage_id() == TITLE_STAGE_ID:
			_stage.load_event_stage(event, prop_states)
			_apply_stage_anchors_and_weather(event.stage_id, int(event.lighting_mood))
			_finish_event_binding(event)
		else:
			_stage.transition_to_event(event, prop_states, reduced)
			_apply_stage_anchors_and_weather(event.stage_id, int(event.lighting_mood))
			if _prop_controller != null:
				_prop_controller.configure_actions(event.tactile_actions)
	else:
		_finish_event_binding(event)


func _finish_event_binding(event: SceneEventDef) -> void:
	if _prop_controller != null and event != null:
		_prop_controller.configure_actions(event.tactile_actions)
	_transitioning = false
	var paused: bool = _pause_menu != null and _pause_menu.is_menu_open()
	var journal_open: bool = _journal != null and _journal.is_journal_open()
	var allow_input: bool = not _in_title and not _in_finale_montage and not paused and not journal_open
	if _stage != null:
		_stage.set_interaction_enabled(allow_input)
	if _prop_controller != null:
		_prop_controller.set_enabled(allow_input)


func _on_stage_transition_finished() -> void:
	var ev: SceneEventDef = null
	var sr: Node = _story_runtime()
	if sr != null and sr.has_method("current_event"):
		var raw: Variant = sr.call("current_event")
		if raw is SceneEventDef:
			ev = raw as SceneEventDef
	_finish_event_binding(ev)


func _on_stage_loaded(stage_id: StringName) -> void:
	if _condensation_painter != null and _stage != null:
		_condensation_painter.reset_fog(stage_id == &"scene_01_rain_commute_store")
		_stage.set_condensation_wipe_mask(_condensation_painter.get_texture())
	_apply_stage_anchors_and_weather(stage_id, -1)
	stage_ready.emit(stage_id)


func _on_stage_prop_ready(prop_id: StringName, hit_area: Area2D, visual: CanvasItem) -> void:
	if _prop_controller != null:
		_prop_controller.register_prop_binding(prop_id, hit_area, visual)


func _on_story_beat_started(beat: DialogueBeat) -> void:
	if beat == null:
		return
	var reduced: bool = _is_reduced_motion()
	var state: WarmthLedgerState = _get_ledger_snapshot()
	var dialect: NarrativeTypes.DialectAffinity = state.profile.dialect_affinity if state != null and state.profile != null else NarrativeTypes.DialectAffinity.MANDARIN
	var cast_seed: int = state.profile.cast_seed if state != null and state.profile != null else _cast_seed

	if _stage != null:
		if beat.camera_cue_id != &"":
			_stage.set_camera_cue(beat.camera_cue_id, reduced)
		if beat.stage_cue_id != &"":
			_stage.apply_stage_cue(beat.stage_cue_id)

	var audio: Node = _audio_stage()
	if audio != null:
		if beat.has_meta(&"sfx_ids"):
			var sfx_meta: Variant = beat.get_meta(&"sfx_ids")
			if sfx_meta is Array:
				for raw_sfx: Variant in (sfx_meta as Array):
					var sfx_id: StringName = StringName(String(raw_sfx))
					if sfx_id != &"":
						audio.call("play_sfx", sfx_id)
		if beat.voice_cue != null:
			audio.call("play_voice", beat.voice_cue, dialect, cast_seed)
		if beat.allow_mic_voice_response:
			audio.call("configure_mic_for_beat", beat)
		else:
			audio.call("stop_mic")

	_on_stage3_beat_started(beat)

	if _subtitle_bar != null:
		var line: String = beat.line_text.strip_edges()
		if line.is_empty():
			_subtitle_bar.clear(reduced)
		else:
			_subtitle_bar.show_line(line, beat.speaker_display, reduced)

	if _choice_pills != null:
		if beat.choices.is_empty():
			_choice_pills.dismiss(reduced)
		else:
			_choice_pills.present(beat.choices, [], reduced)


func _on_story_silence_started(beat_id: StringName, phase: StringName, duration_sec: float) -> void:
	var reduced: bool = _is_reduced_motion()
	if _subtitle_bar != null:
		_subtitle_bar.clear(reduced)
	if _choice_pills != null:
		_choice_pills.dismiss(reduced)
	_on_stage3_silence_started(beat_id, phase, duration_sec)
	var audio: Node = _audio_stage()
	if audio != null and phase == &"aftertaste" and duration_sec >= 2.5:
		audio.call("begin_silence_window", clampf(duration_sec, 2.5, 4.0))


func _on_story_voice_note_requested(voice_note: Dictionary) -> void:
	if _voice_bar == null or voice_note.is_empty() or _in_title or _fusion_enabled:
		return
	var duration_sec: float = maxf(1.0, float(voice_note.get("duration_sec", 12.0)))
	var cue_id: StringName = StringName(String(voice_note.get("voice_note_id", voice_note.get("cue_id", ""))))
	_voice_bar.show_bar(duration_sec, cue_id, _is_reduced_motion())


func _on_story_tactile_resolved(action: TactilePropAction) -> void:
	if action == null:
		return
	if _stage != null and action.prop_node_id != &"" and action.stage_state_after != &"":
		_stage.set_prop_state(action.prop_node_id, action.stage_state_after)
	var audio: Node = _audio_stage()
	if audio != null and action.foley_sfx_id != &"":
		audio.call("play_sfx", action.foley_sfx_id)
	_on_stage3_tactile_resolved(action)


func _on_story_ledger_updated(state: WarmthLedgerState) -> void:
	var locked: bool = state != null and state.profile != null and state.profile.family_boundary_locked
	var audio: Node = _audio_stage()
	if audio != null and audio.has_method("set_family_boundary_locked"):
		audio.call("set_family_boundary_locked", locked)
	if _pause_menu != null:
		_pause_menu.set_family_boundary_locked(locked)
	if _journal != null:
		_journal.set_family_boundary_locked(locked)
		if _journal.is_journal_open():
			_journal.render(state)
	if _finale_view != null:
		_finale_view.set_family_boundary_locked(locked)


func _on_story_prop_state_reverted(stage_id: StringName, prop_id: StringName) -> void:
	if _stage != null and _stage.get_current_stage_id() == stage_id:
		_stage.set_prop_state(prop_id, &"default")


func _on_story_journey_ended(state: WarmthLedgerState) -> void:
	if _in_finale_montage or _roaming_morning_room:
		return
	_in_finale_montage = true
	var reduced: bool = _is_reduced_motion()

	if _subtitle_bar != null:
		_subtitle_bar.clear(reduced)
	if _choice_pills != null:
		_choice_pills.dismiss(reduced)
	if _voice_bar != null:
		_voice_bar.hide_bar(reduced)
	if _voice_whisper_prompt != null and _voice_whisper_prompt.has_method("dismiss"):
		_voice_whisper_prompt.call("dismiss", reduced)
	if _prop_controller != null:
		_prop_controller.set_enabled(false)
	if _stage != null:
		_stage.transition_to(FINALE_STAGE_ID, {}, reduced, int(NarrativeTypes.LightingMood.MORNING_SUN))

	var audio: Node = _audio_stage()
	if audio != null:
		audio.call("stop_mic")
		audio.call("set_scene_sound", &"AMB_MORN", 2)
	if _foley_director != null and _foley_director.has_method("crossfade_scene_music"):
		var fade_sec: float = 0.0 if reduced else 1.6
		_foley_director.call("crossfade_scene_music", FINALE_STAGE_ID, fade_sec, 2)

	if _finale_view != null:
		var sr: Node = _story_runtime()
		var primary_phrase: String = ""
		var phrase_options: Array[String] = []
		if sr != null and sr.has_method("get_route_carryout_phrase"):
			primary_phrase = String(sr.call("get_route_carryout_phrase"))
		if sr != null and sr.has_method("get_carryout_phrase_options"):
			var raw_opts: Variant = sr.call("get_carryout_phrase_options")
			if raw_opts is Array:
				for item: Variant in (raw_opts as Array):
					phrase_options.append(String(item))
		_finale_view.start_montage(state, primary_phrase, phrase_options)


func _on_audio_voice_state_changed(view_state: VoiceNoteViewState) -> void:
	if _voice_bar == null:
		return
	if _in_title or _fusion_enabled or view_state == null or view_state.cue_id == &"":
		_voice_bar.hide_bar(true)
		return
	_voice_bar.render(view_state, _is_reduced_motion())


func _on_audio_voice_finished(cue_id: StringName) -> void:
	var sr: Node = _story_runtime()
	if sr == null:
		return
	if sr.has_method("submit_voice_note_completed"):
		sr.call("submit_voice_note_completed", cue_id, &"finished")
	else:
		sr.call("advance_beat")


func _on_audio_mic_presence_updated(level_db: float, active_sec: float) -> void:
	if _prop_controller != null:
		_prop_controller.submit_mic(level_db, active_sec)


func _on_audio_mic_presence_completed(_source: StringName) -> void:
	var sr: Node = _story_runtime()
	if sr != null and sr.has_method("current_beat"):
		var beat_var: Variant = sr.call("current_beat")
		if beat_var is DialogueBeat:
			var beat: DialogueBeat = beat_var as DialogueBeat
			if beat.allow_mic_voice_response:
				sr.call("submit_voice_response", beat.beat_id)


func _on_prop_action_completed(action_id: StringName) -> void:
	var sr: Node = _story_runtime()
	if sr != null:
		sr.call("submit_prop_action", action_id)


func _on_prop_gesture_active_changed(active: bool) -> void:
	if _stage != null:
		_stage.freeze_parallax_for_gesture(active)


func _on_condensation_mask_updated(mask_texture: ImageTexture) -> void:
	if _stage != null:
		_stage.set_condensation_wipe_mask(mask_texture)


func _on_choice_requested(choice_id: StringName) -> void:
	_play_ui_sfx(&"sfx_paper_rustle")
	var sr: Node = _story_runtime()
	if sr != null:
		sr.call("submit_choice", choice_id)


func _on_voice_play_requested() -> void:
	var audio: Node = _audio_stage()
	if audio == null:
		return
	if audio.has_method("press_hold_voice"):
		audio.call("press_hold_voice")
	else:
		audio.call("resume_voice")


func _on_voice_pause_requested() -> void:
	var audio: Node = _audio_stage()
	if audio != null:
		audio.call("pause_voice")


func _on_voice_resume_requested() -> void:
	var audio: Node = _audio_stage()
	if audio != null:
		audio.call("resume_voice")


func _on_voice_replay_requested() -> void:
	var audio: Node = _audio_stage()
	if audio != null:
		audio.call("replay_voice")


func _on_voice_hold_requested(position_sec: float) -> void:
	var audio: Node = _audio_stage()
	if audio != null:
		audio.call("hold_voice_at", position_sec)


func _on_open_journal_requested() -> void:
	if _journal == null:
		return
	_journal.open_journal(_get_ledger_snapshot())
	if _prop_controller != null:
		_prop_controller.set_enabled(false)


func _on_journal_delete_requested(moment_id: StringName) -> void:
	var sr: Node = _story_runtime()
	if sr != null:
		sr.call("delete_moment", moment_id)


func _on_journal_echo_requested(cue_id: StringName) -> void:
	var audio: Node = _audio_stage()
	if audio == null or not audio.has_method("play_voice_by_id"):
		return
	var state: WarmthLedgerState = _get_ledger_snapshot()
	var dialect: NarrativeTypes.DialectAffinity = state.profile.dialect_affinity if state != null and state.profile != null else NarrativeTypes.DialectAffinity.MANDARIN
	var seed_val: int = state.profile.cast_seed if state != null and state.profile != null else _cast_seed
	audio.call("play_voice_by_id", cue_id, dialect, seed_val)


func _on_journal_close_requested() -> void:
	var paused: bool = _pause_menu != null and _pause_menu.is_menu_open()
	if _prop_controller != null and not _is_in_title() and not _is_in_finale() and not paused:
		_prop_controller.set_enabled(true)


func _on_finale_stay_here_requested() -> void:
	_in_finale_montage = false
	_roaming_morning_room = true
	if _finale_view != null:
		_finale_view.dismiss_montage()
	if _stage != null:
		var prop_states: Dictionary[StringName, StringName] = _extract_stage_prop_states(_get_ledger_snapshot(), FINALE_STAGE_ID)
		_stage.load_stage(FINALE_STAGE_ID, prop_states, int(NarrativeTypes.LightingMood.MORNING_SUN))
		_stage.set_interaction_enabled(true)
	if _prop_controller != null:
		_prop_controller.set_enabled(true)


func _on_finale_exit_chosen(exit_id: StringName, _carried_phrase: String) -> void:
	var sr: Node = _story_runtime()
	if sr != null and sr.has_method("record_keepsake_exit"):
		sr.call("record_keepsake_exit", exit_id)


func _on_pause_toggled(paused: bool) -> void:
	if _prop_controller != null and not _is_in_title() and not _is_in_finale():
		_prop_controller.set_enabled(not paused)
	if _stage != null and not _is_in_title() and not _is_in_finale():
		_stage.set_interaction_enabled(not paused)


func _on_family_boundary_lock_requested() -> void:
	var sr: Node = _story_runtime()
	if sr != null and sr.has_method("lock_family_boundary"):
		sr.call("lock_family_boundary")


func _on_return_to_title_requested() -> void:
	_enter_title_screen()


func _parse_cmdline_args() -> void:
	var args: PackedStringArray = OS.get_cmdline_args()
	args.append_array(OS.get_cmdline_user_args())
	var i: int = 0
	while i < args.size():
		var arg: String = args[i]
		if arg == "--smoke-test":
			_qa_mode = NarrativeTypes.QAMode.SMOKE
		elif arg == "--showcase":
			_run_mode = NarrativeTypes.RunMode.SHOWCASE_SLICE
		elif arg == "--smoke-shot" and i + 1 < args.size():
			_smoke_shot_path = args[i + 1]
			_qa_mode = NarrativeTypes.QAMode.SMOKE
			i += 1
		elif arg.begins_with("--smoke-shot="):
			_smoke_shot_path = arg.substr("--smoke-shot=".length())
			_qa_mode = NarrativeTypes.QAMode.SMOKE
		i += 1


func _call_deferred_smoke() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	if not _smoke_shot_path.is_empty() and DisplayServer.get_name() != "headless":
		var img: Image = get_viewport().get_texture().get_image()
		if img != null:
			img.save_png(_smoke_shot_path)
	prepare_shutdown()
	get_tree().quit(0)


func _is_in_title() -> bool:
	if _transition_bridge != null and _transition_bridge.has_method("is_in_title"):
		return bool(_transition_bridge.call("is_in_title"))
	return _in_title


func _is_in_finale() -> bool:
	if _transition_bridge != null and _transition_bridge.has_method("is_in_finale"):
		return bool(_transition_bridge.call("is_in_finale"))
	return _in_finale_montage


func _is_roaming_morning() -> bool:
	if _transition_bridge != null and _transition_bridge.has_method("is_roaming_morning"):
		return bool(_transition_bridge.call("is_roaming_morning"))
	return _roaming_morning_room


func _is_transitioning() -> bool:
	if _transition_bridge != null and _transition_bridge.has_method("is_transitioning"):
		return bool(_transition_bridge.call("is_transitioning"))
	return _transitioning


func _extract_stage_prop_states(ledger: WarmthLedgerState, stage_id: StringName) -> Dictionary[StringName, StringName]:
	var out: Dictionary[StringName, StringName] = {}
	if ledger == null or stage_id == &"":
		return out
	var prefix: String = String(stage_id) + ":"
	for raw_k: StringName in ledger.stage_prop_states.keys():
		var ks: String = String(raw_k)
		if ks.begins_with(prefix):
			var prop_name: StringName = StringName(ks.substr(prefix.length()))
			out[prop_name] = ledger.stage_prop_states[raw_k]
	return out


func _is_mic_hold_pressed(event: InputEvent) -> bool:
	if InputMap.has_action(&"voice_hold") and event.is_action_pressed(&"voice_hold", false):
		return true
	if InputMap.has_action(&"interact") and event.is_action_pressed(&"interact", false):
		return true
	return event.is_action_pressed(&"ui_select", false)


func _is_mic_hold_released(event: InputEvent) -> bool:
	if InputMap.has_action(&"voice_hold") and event.is_action_released(&"voice_hold"):
		return true
	if InputMap.has_action(&"interact") and event.is_action_released(&"interact"):
		return true
	return event.is_action_released(&"ui_select")


func _active_beat_accepts_mic_hold() -> bool:
	var sr: Node = _story_runtime()
	if sr == null or not sr.has_method("current_beat"):
		return false
	var raw: Variant = sr.call("current_beat")
	if raw is DialogueBeat:
		return (raw as DialogueBeat).allow_mic_voice_response
	return false


func _drive_mic_hold_fallback(delta: float, held: bool) -> void:
	var audio: Node = _audio_stage()
	if audio != null and audio.has_method("submit_mic_hold_fallback"):
		audio.call("submit_mic_hold_fallback", delta, held)
	if _voice_whisper_prompt != null and _voice_whisper_prompt.has_method("step_hold"):
		_voice_whisper_prompt.call("step_hold", delta, held)


func _patch_settings(patch: Dictionary) -> void:
	var settings: Node = _app_settings()
	if settings != null and settings.has_method("apply_patch"):
		settings.call("apply_patch", patch)


func _get_settings_snapshot() -> Dictionary:
	var settings: Node = _app_settings()
	if settings != null and settings.has_method("snapshot"):
		var raw: Variant = settings.call("snapshot")
		if raw is Dictionary:
			return raw as Dictionary
	return {}


func _get_ledger_snapshot() -> WarmthLedgerState:
	var sr: Node = _story_runtime()
	if sr != null and sr.has_method("snapshot"):
		var raw: Variant = sr.call("snapshot")
		if raw is WarmthLedgerState:
			return raw as WarmthLedgerState
	return WarmthLedgerState.new()


func _is_reduced_motion() -> bool:
	var snap: Dictionary = _get_settings_snapshot()
	return bool(snap.get("reduced_motion", false))


func _resolve_story_text(key: StringName, fallback: String) -> String:
	var sr: Node = _story_runtime()
	if sr != null and sr.has_method("resolve_text"):
		return String(sr.call("resolve_text", key, fallback))
	return fallback


func _play_ui_sfx(sfx_id: StringName) -> void:
	var audio: Node = _audio_stage()
	if audio != null and audio.has_method("play_ui"):
		audio.call("play_ui", sfx_id)
