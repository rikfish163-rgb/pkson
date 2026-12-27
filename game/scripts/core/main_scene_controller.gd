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
signal v10_free_roam_changed(active: bool, scene_id: StringName)
signal v10_drawer_state_changed(drawer_id: StringName, is_open: bool)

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
const V10_REGISTRY_PATHS: PackedStringArray = [
	"res://scripts/v10/v10_content_registry.gd",
]
const V10_PROP_CATALOG_PATHS: PackedStringArray = [
	"res://scripts/v10/v10_prop_workbench_catalog.gd",
]
const V10_EXTRA_STAGE_PREFIXES: PackedStringArray = [
	"scene_06",
	"scene_07",
	"scene_08",
	"scene_09",
]
const V10_MAINLINE_DIRECTOR_PATH: String = "res://scripts/v10/v10_mainline_director.gd"
const V10_GATE_DEFAULT_STAGE: Dictionary = {
	&"prologue_extension": &"scene_01_rain_commute_store",
	&"act1_deep_evening": &"scene_02_apt_night_desk",
	&"act2_blackout_encounter": &"scene_03_hallway_outage_awning",
	&"act3_dusk_care": &"scene_04_dusk_doorway_kitchen",
	&"act4_morning_gesture": &"scene_05_morning_open_window",
	&"epilogue_afterglow": &"scene_05_morning_open_window",
}
const V10_STORY_FOCUS_HOTSPOTS: Dictionary[StringName, PackedStringArray] = {
	&"scene_01_rain_commute_store": [&"red_stool", &"hot_paper_cup"],
	&"scene_02_apt_night_desk": [&"hs_noodle_bowl", &"hs_phone"],
	&"scene_03_hallway_outage_awning": [&"chen_apo_door", &"terrazzo_steps"],
	&"scene_04_dusk_doorway_kitchen": [&"hs_wooden_doorframe", &"hs_shelf_phone"],
	&"scene_05_morning_open_window": [&"hs_05_window_latch", &"hs_05_photo_frame"],
	&"scene_06_rainy_balcony_pothos": [&"hs_dripping_pothos_vine", &"hs_bamboo_clothes_pole"],
	&"scene_07_alley_parcel_bench": [&"parcel_slip", &"wooden_alley_bench"],
	&"scene_08_midnight_kitchen_corner": [&"hs_ginger_mug", &"hs_frozen_wonton"],
	&"scene_09_keepsake_desk_workbench": [&"hs_linen_journal", &"hs_wax_seal"],
}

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

## v10 Interactive Narrative & Tactile Expansion Modules (all 15 mounted cleanly).
var _v10_content_registry: Variant = null
var _v10_prop_catalog: Variant = null
var _v10_free_roam_director: Node = null
var _v10_guidance_overlay: Control = null
var _v10_corner_tray: Control = null
var _v10_wechat_phone: Control = null
var _v10_radio_panel: Control = null
var _v10_workbench_3d: Control = null
var _v10_gesture_ribbon: Control = null
var _v10_rich_dialogue: Control = null
var _v10_audio_bridge: Node = null
var _v10_scene_map_drawer: Control = null
var _v10_epilogue_composer: Control = null
var _v10_camera_rig: Node = null
var _v10_ambient_events: Node = null
var _v10_mainline_director: Node = null

var _v10_in_free_roam: bool = false
var _v10_active_drawer: StringName = &""
var _v10_unlocked_scenes: Array[StringName] = []
var _v10_family_boundary_locked: bool = false
var _v10_pending_epilogue_wax_phrase: String = ""
var _v10_hovered_hotspot_id: StringName = &""
var _v10_mainline_active: bool = false
var _v10_mainline_wait_sec: float = -1.0
var _v10_mainline_elapsed_sec: float = 0.0
var _v10_mainline_waiting_choice: bool = false
var _v10_mainline_waiting_reply: bool = false
var _v10_mainline_current_beat: Dictionary = {}
var _v10_mainline_audio_chunk_sec: float = 0.0
var _v10_afterglow_started: bool = false
var _v10_skip_mainline_cmdline: bool = false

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
	if _v10_in_free_roam and not in_title_now and not transitioning_now:
		if _v10_free_roam_director != null and _v10_free_roam_director.has_method("step_timers"):
			_v10_free_roam_director.call("step_timers", delta)
		if _v10_ambient_events != null and _v10_ambient_events.has_method("step_timer"):
			_v10_ambient_events.call("step_timer", delta)
		if _v10_camera_rig != null and _v10_camera_rig.has_method("step_camera"):
			_v10_camera_rig.call("step_camera", delta)
	var pause_menu_open: bool = _pause_menu != null and _pause_menu.is_menu_open()
	if _is_v10_mainline_active() and not in_title_now and not pause_menu_open:
		_step_v10_mainline(delta)


func _unhandled_input(event: InputEvent) -> void:
	if _shutting_down:
		return

	if _is_in_title():
		return
	if _pause_menu != null and _pause_menu.is_menu_open():
		return
	if is_any_v10_drawer_open():
		return
	if _is_in_finale():
		return

	if _is_v10_mainline_active():
		if _handle_v10_mainline_input(event):
			get_viewport().set_input_as_handled()
		return

	if _v10_in_free_roam and not _is_transitioning():
		if _handle_v10_free_roam_input(event):
			get_viewport().set_input_as_handled()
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

	if not _is_roaming_morning() and not _v10_in_free_roam and not _is_transitioning():
		var sr: Node = _story_runtime()
		var advance_pressed: bool = (InputMap.has_action(&"interact") and event.is_action_pressed(&"interact", false)) or event.is_action_pressed(&"ui_accept")
		if sr != null and advance_pressed:
			sr.call("advance_beat")
			get_viewport().set_input_as_handled()
		elif sr != null and event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
				sr.call("advance_beat")


func bootstrap() -> void:
	if _bootstrapped:
		return
	_bootstrapped = true
	_resolve_scene_nodes()
	_resolve_stage3_modules()
	_resolve_v10_modules()
	_parse_cmdline_args()
	_wire_transition_bridge_and_signals()
	_wire_v10_signals()
	_configure_localized_ui_strings()
	_ensure_voice_bindings_loaded()
	_apply_settings_to_all(_get_settings_snapshot())
	_enter_title_screen()

	if _qa_mode == NarrativeTypes.QAMode.SMOKE:
		run_smoke_test(_smoke_shot_path)


func prepare_shutdown() -> void:
	if _shutting_down:
		return
	_shutting_down = true
	_mic_hold_key_down = false
	_v10_in_free_roam = false
	_v10_active_drawer = &""
	_v10_hovered_hotspot_id = &""

	_shutdown_v10_modules()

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


func get_v10_content_registry() -> Variant:
	return _v10_content_registry


func get_v10_prop_workbench_catalog() -> Variant:
	return _v10_prop_catalog


func get_free_roam_director() -> Node:
	return _v10_free_roam_director


func get_diegetic_guidance_overlay() -> Control:
	return _v10_guidance_overlay


func get_free_roam_corner_tray() -> Control:
	return _v10_corner_tray


func get_wechat_phone_panel() -> Control:
	return _v10_wechat_phone


func get_late_night_radio_panel() -> Control:
	return _v10_radio_panel


func get_keepsake_3d_workbench() -> Control:
	return _v10_workbench_3d


func get_gesture_memory_ribbon() -> Control:
	return _v10_gesture_ribbon


func get_rich_dialogue_presenter() -> Control:
	return _v10_rich_dialogue


func get_v10_audio_bridge() -> Node:
	return _v10_audio_bridge


func get_v10_scene_map_drawer() -> Control:
	return _v10_scene_map_drawer


func get_v10_epilogue_letter_composer() -> Control:
	return _v10_epilogue_composer


func get_v10_free_roam_camera_rig() -> Node:
	return _v10_camera_rig


func get_ambient_micro_events() -> Node:
	return _v10_ambient_events


func get_v10_mainline_director() -> Node:
	return _v10_mainline_director


func get_v10_module_audit() -> Dictionary:
	return {
		"V10ContentRegistry": _v10_content_registry != null,
		"FreeRoamDirector": _v10_free_roam_director != null,
		"DiegeticGuidanceOverlay": _v10_guidance_overlay != null,
		"FreeRoamCornerTray": _v10_corner_tray != null,
		"WeChatPhonePanel": _v10_wechat_phone != null,
		"LateNightRadioPanel": _v10_radio_panel != null,
		"Keepsake3DWorkbench": _v10_workbench_3d != null,
		"GestureMemoryRibbon": _v10_gesture_ribbon != null,
		"RichDialoguePresenter": _v10_rich_dialogue != null,
		"V10AudioBridge": _v10_audio_bridge != null,
		"V10SceneMapDrawer": _v10_scene_map_drawer != null,
		"V10EpilogueLetterComposer": _v10_epilogue_composer != null,
		"V10FreeRoamCameraRig": _v10_camera_rig != null,
		"AmbientMicroEvents": _v10_ambient_events != null,
		"V10PropWorkbenchCatalog": _v10_prop_catalog != null,
		"V10MainlineDirector": _v10_mainline_director != null,
	}


func is_in_v10_free_roam() -> bool:
	return _v10_in_free_roam


func is_any_v10_drawer_open() -> bool:
	if _v10_wechat_phone != null and _v10_wechat_phone.has_method("is_phone_open") and bool(_v10_wechat_phone.call("is_phone_open")):
		return true
	if _v10_radio_panel != null and _v10_radio_panel.has_method("is_radio_open") and bool(_v10_radio_panel.call("is_radio_open")):
		return true
	if _v10_workbench_3d != null and _v10_workbench_3d.has_method("is_workbench_open") and bool(_v10_workbench_3d.call("is_workbench_open")):
		return true
	if _v10_scene_map_drawer != null and _v10_scene_map_drawer.has_method("is_drawer_open") and bool(_v10_scene_map_drawer.call("is_drawer_open")):
		return true
	if _v10_epilogue_composer != null and _v10_epilogue_composer.has_method("is_composer_open") and bool(_v10_epilogue_composer.call("is_composer_open")):
		return true
	return _journal != null and _journal.is_journal_open()


func enter_v10_free_roam(scene_id: StringName = &"") -> bool:
	if _shutting_down or _is_in_title():
		return false
	var target_stage: StringName = scene_id
	if target_stage == &"" and _stage != null:
		target_stage = _stage.get_current_stage_id()
	if target_stage == &"":
		target_stage = &"scene_02_apt_night_desk"

	close_all_v10_drawers(true)
	_v10_in_free_roam = true
	_v10_hovered_hotspot_id = &""
	_v10_unlock_scene(target_stage)

	var reduced: bool = _is_reduced_motion()
	var scene_data: Dictionary = _v10_fetch_free_roam_scene(target_stage)
	var sr: Node = _story_runtime()
	if sr != null and sr.has_method("enter_free_roam_window"):
		sr.call("enter_free_roam_window", String(target_stage))

	_v10_sync_route_context_and_callbacks()

	if _v10_free_roam_director != null and _v10_free_roam_director.has_method("enter_free_roam"):
		_v10_free_roam_director.call("enter_free_roam", target_stage, scene_data)
	var advance_ready: bool = false
	if _v10_free_roam_director != null and _v10_free_roam_director.has_method("is_advance_ready"):
		advance_ready = bool(_v10_free_roam_director.call("is_advance_ready", target_stage))
	if _v10_guidance_overlay != null:
		if not scene_data.is_empty() and _v10_guidance_overlay.has_method("load_free_roam_scene"):
			_v10_guidance_overlay.call("load_free_roam_scene", scene_data, reduced)
		elif _v10_guidance_overlay.has_method("set_scene_location"):
			_v10_guidance_overlay.call("set_scene_location", target_stage, "", reduced)
		if _v10_guidance_overlay.has_method("set_free_roam_active"):
			_v10_guidance_overlay.call("set_free_roam_active", true, reduced)
		_v10_guidance_overlay.visible = true
		if _v10_guidance_overlay.has_method("set_advance_ready"):
			_v10_guidance_overlay.call("set_advance_ready", advance_ready)
		_v10_guidance_overlay.call("show_guidance_whisper_for_state", "entry", "", reduced)
	if _v10_corner_tray != null:
		_v10_corner_tray.call("set_advance_ready", advance_ready)
		if _v10_corner_tray.has_method("set_story_beat_active"):
			_v10_corner_tray.call("set_story_beat_active", false, reduced)
		if _v10_corner_tray.has_method("set_silence_hold_active"):
			_v10_corner_tray.call("set_silence_hold_active", false, reduced)
		if _v10_corner_tray.has_method("set_modal_active"):
			_v10_corner_tray.call("set_modal_active", false, reduced)
		if _v10_corner_tray.has_method("set_free_roam_active"):
			_v10_corner_tray.call("set_free_roam_active", true, reduced)
		if _v10_corner_tray.has_method("show_tray"):
			_v10_corner_tray.call("show_tray", reduced)
	if _v10_camera_rig != null:
		if _v10_camera_rig.has_method("load_atmosphere_preset"):
			_v10_camera_rig.call("load_atmosphere_preset", String(target_stage))
		if _v10_camera_rig.has_method("set_free_roam_active"):
			_v10_camera_rig.call("set_free_roam_active", true, reduced)
	if _v10_ambient_events != null:
		if _v10_ambient_events.has_method("configure_scene"):
			_v10_ambient_events.call("configure_scene", target_stage)
		if _v10_ambient_events.has_method("set_dialogue_active"):
			_v10_ambient_events.call("set_dialogue_active", false)
		if _v10_ambient_events.has_method("set_silence_hold_active"):
			_v10_ambient_events.call("set_silence_hold_active", false)
		if _v10_ambient_events.has_method("clear_modals"):
			_v10_ambient_events.call("clear_modals")
		if _v10_ambient_events.has_method("set_free_roam_active"):
			_v10_ambient_events.call("set_free_roam_active", true)
	if _v10_scene_map_drawer != null and _v10_scene_map_drawer.has_method("set_current_scene"):
		_v10_scene_map_drawer.call("set_current_scene", target_stage)
	if _v10_rich_dialogue != null and _v10_rich_dialogue.has_method("apply_scene_preset_luminance"):
		_v10_rich_dialogue.call("apply_scene_preset_luminance", target_stage)
	if _stage != null:
		_stage.set_interaction_enabled(true)
	if _prop_controller != null:
		_prop_controller.set_enabled(false)

	v10_free_roam_changed.emit(true, target_stage)
	return true


func exit_v10_free_roam(resume_story: bool = false) -> void:
	var was_active: bool = _v10_in_free_roam
	_v10_in_free_roam = false
	_v10_hovered_hotspot_id = &""
	var reduced: bool = _is_reduced_motion()
	close_all_v10_drawers(true)

	if _v10_free_roam_director != null and _v10_free_roam_director.has_method("enter_story_beat"):
		_v10_free_roam_director.call("enter_story_beat")
	if _v10_guidance_overlay != null:
		if _v10_guidance_overlay.has_method("clear_whisper"):
			_v10_guidance_overlay.call("clear_whisper", true)
		if _v10_guidance_overlay.has_method("set_free_roam_active"):
			_v10_guidance_overlay.call("set_free_roam_active", false, true)
		_v10_guidance_overlay.visible = false
	if _v10_corner_tray != null:
		if _v10_corner_tray.has_method("set_free_roam_active"):
			_v10_corner_tray.call("set_free_roam_active", false, true)
		if _v10_corner_tray.has_method("hide_tray"):
			_v10_corner_tray.call("hide_tray", true)
	if _v10_camera_rig != null:
		if _v10_camera_rig.has_method("return_to_resting_frame"):
			_v10_camera_rig.call("return_to_resting_frame", reduced)
		if _v10_camera_rig.has_method("set_free_roam_active"):
			_v10_camera_rig.call("set_free_roam_active", false, reduced)
	if _v10_ambient_events != null and _v10_ambient_events.has_method("set_free_roam_active"):
		_v10_ambient_events.call("set_free_roam_active", false)

	var sr: Node = _story_runtime()
	if sr != null and sr.has_method("exit_free_roam_window"):
		sr.call("exit_free_roam_window")
	if was_active:
		var stage_now: StringName = _stage.get_current_stage_id() if _stage != null else &""
		v10_free_roam_changed.emit(false, stage_now)
	if resume_story and sr != null and not _is_roaming_morning() and not _is_in_title() and not _is_in_finale():
		sr.call("advance_beat")


func open_v10_drawer(drawer_id: StringName, context: Dictionary = {}) -> bool:
	if _shutting_down or _is_in_title():
		return false
	var canonical_drawer: StringName = StringName(String(drawer_id).to_lower().strip_edges())
	if canonical_drawer == &"continue" or canonical_drawer == &"advance":
		if _v10_free_roam_director != null and _v10_free_roam_director.has_method("request_advance"):
			_v10_free_roam_director.call("request_advance", true)
		else:
			exit_v10_free_roam(true)
		return true

	close_all_v10_drawers(true)
	var opened: bool = false
	var reduced: bool = _is_reduced_motion()

	match canonical_drawer:
		&"phone", &"wechat", &"wechat_phone":
			if _v10_wechat_phone != null and _v10_wechat_phone.has_method("open_phone"):
				var tid: StringName = StringName(String(context.get("thread_id", "")))
				var centered: bool = bool(context.get("centered", false))
				_v10_wechat_phone.call("open_phone", tid, centered)
				opened = true
				canonical_drawer = &"phone"
		&"radio", &"late_night_radio":
			if _v10_radio_panel != null and _v10_radio_panel.has_method("open_radio"):
				var sid: String = String(context.get("station_id", ""))
				_v10_radio_panel.call("open_radio", sid)
				opened = true
				canonical_drawer = &"radio"
		&"workbench_3d", &"workbench", &"keepsake_3d", &"wax_seal":
			if _v10_workbench_3d != null and _v10_workbench_3d.has_method("open_workbench"):
				var wax_mode: bool = (canonical_drawer == &"wax_seal") or bool(context.get("wax_seal_mode", false))
				var mid: String = String(context.get("model_id", "heart_wax_seal_3d" if wax_mode else ""))
				_v10_workbench_3d.call("open_workbench", mid, wax_mode)
				if wax_mode and _v10_workbench_3d.has_method("enter_wax_seal_ritual"):
					var phrase: String = String(context.get("inscription", _v10_pending_epilogue_wax_phrase))
					_v10_workbench_3d.call("enter_wax_seal_ritual", phrase)
				opened = true
				canonical_drawer = &"workbench_3d"
		&"map", &"scene_map":
			if _v10_scene_map_drawer != null and _v10_scene_map_drawer.has_method("open_drawer"):
				var cur_stage: StringName = _stage.get_current_stage_id() if _stage != null else &"scene_02_apt_night_desk"
				_v10_unlock_scene(cur_stage)
				_v10_scene_map_drawer.call("open_drawer", cur_stage, _v10_unlocked_scenes, reduced)
				opened = true
				canonical_drawer = &"map"
		&"journal", &"warm_journal":
			if _journal != null:
				_journal.open_journal(_get_ledger_snapshot())
				opened = true
				canonical_drawer = &"journal"
		&"epilogue", &"epilogue_composer", &"letter":
			if _v10_epilogue_composer != null and _v10_epilogue_composer.has_method("open_composer"):
				var ledger: WarmthLedgerState = _get_ledger_snapshot()
				var primary_phrase: String = String(context.get("primary_phrase", ""))
				var phrase_options: Array[String] = []
				var sr: Node = _story_runtime()
				if primary_phrase.is_empty() and sr != null and sr.has_method("get_route_carryout_phrase"):
					primary_phrase = String(sr.call("get_route_carryout_phrase"))
				if sr != null and sr.has_method("get_carryout_phrase_options"):
					var raw_opts: Variant = sr.call("get_carryout_phrase_options")
					if raw_opts is Array:
						for item: Variant in (raw_opts as Array):
							phrase_options.append(String(item))
				_v10_epilogue_composer.call("open_composer", ledger, primary_phrase, phrase_options)
				opened = true
				canonical_drawer = &"epilogue"

	if opened:
		_v10_active_drawer = canonical_drawer
		_v10_sync_modal_suppression(true, canonical_drawer)
		if _v10_free_roam_director != null and _v10_free_roam_director.has_method("enter_drawer"):
			_v10_free_roam_director.call("enter_drawer", canonical_drawer)
		v10_drawer_state_changed.emit(canonical_drawer, true)
	return opened


func close_all_v10_drawers(immediate: bool = false) -> void:
	var previous_drawer: StringName = _v10_active_drawer
	var reduced: bool = immediate or _is_reduced_motion()
	if _v10_wechat_phone != null and _v10_wechat_phone.has_method("is_phone_open") and bool(_v10_wechat_phone.call("is_phone_open")):
		_v10_wechat_phone.call("close_phone", &"host_close")
	if _v10_radio_panel != null and _v10_radio_panel.has_method("is_radio_open") and bool(_v10_radio_panel.call("is_radio_open")):
		_v10_radio_panel.call("close_radio")
	if _v10_workbench_3d != null and _v10_workbench_3d.has_method("is_workbench_open") and bool(_v10_workbench_3d.call("is_workbench_open")):
		_v10_workbench_3d.call("close_workbench")
	if _v10_scene_map_drawer != null and _v10_scene_map_drawer.has_method("is_drawer_open") and bool(_v10_scene_map_drawer.call("is_drawer_open")):
		_v10_scene_map_drawer.call("close_drawer", reduced)
	if _v10_epilogue_composer != null and _v10_epilogue_composer.has_method("is_composer_open") and bool(_v10_epilogue_composer.call("is_composer_open")):
		_v10_epilogue_composer.call("close_composer")
	if _journal != null and _journal.is_journal_open():
		_journal.close_journal()
	_v10_handle_drawer_closed(previous_drawer)


func open_v10_epilogue_ritual() -> void:
	open_v10_drawer(&"epilogue", {})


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
		_connect_if_present(sr, &"event_entered", _on_stage3_event_entered)
		_connect_if_present(sr, &"beat_started", _on_stage3_beat_started)
		_connect_if_present(sr, &"beat_silence_started", _on_stage3_silence_started)
		_connect_if_present(sr, &"tactile_resolved", _on_stage3_tactile_resolved)
		_connect_if_present(sr, &"ledger_updated", _on_v10_ledger_updated)
		_connect_if_present(sr, &"journey_ended", _on_v10_journey_ended)
		_connect_if_present(sr, &"free_roam_window_requested", _on_v10_story_free_roam_requested)
	if _stage != null:
		_connect_if_present(_stage, &"stage_loaded", _on_stage3_stage_loaded)
	var settings: Node = _app_settings()
	if settings != null:
		_connect_if_present(settings, &"settings_updated", _on_stage3_settings_updated)
	if _finale_view != null:
		_connect_if_present(_finale_view, &"stay_here_requested", _on_v10_finale_stay_here_observer)


func _wire_direct_stage2_bindings() -> void:
	if _prop_controller != null and _stage != null:
		_prop_controller.bind_stage(_stage)
		if _condensation_painter != null:
			_condensation_painter.ensure_initialized()
			_prop_controller.register_condensation_painter(&"prop_store_glass", _condensation_painter)
			_prop_controller.register_condensation_painter(&"prop_fog_glass", _condensation_painter)
			_prop_controller.register_condensation_painter(&"prop_rain_window", _condensation_painter)

	var audio: Node = _audio_stage()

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
	_v10_reset_for_title_screen()

	if _title_screen != null:
		var title_zh: String = _resolve_story_text(&"title.game_name", "给明天留一份")
		var play_hint: String = _resolve_story_text(&"title.play_hint", TitleScreen.DEFAULT_SUBTITLE)
		var enter_zh: String = _resolve_story_text(&"title.btn.enter", TitleScreen.DEFAULT_ENTER)
		var cont_zh: String = _resolve_story_text(&"title.btn.continue", TitleScreen.DEFAULT_CONTINUE)
		_title_screen.render(can_cont, title_zh, enter_zh, cont_zh, play_hint)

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
		_apply_stage3_settings(settings)
		return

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
	_apply_v10_settings(settings)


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
	_v10_on_event_entered(event)


func _on_stage3_beat_started(beat: DialogueBeat) -> void:
	if beat == null:
		return
	if _voice_whisper_prompt != null:
		if beat.allow_mic_voice_response and _voice_whisper_prompt.has_method("present"):
			_voice_whisper_prompt.call("present", _is_reduced_motion(), beat.mic_fallback_label)
		elif not beat.allow_mic_voice_response and _voice_whisper_prompt.has_method("dismiss"):
			_voice_whisper_prompt.call("dismiss", _is_reduced_motion())
	_v10_on_beat_started(beat)


func _on_stage3_silence_started(_beat_id: StringName, phase: StringName, duration_sec: float) -> void:
	if _voice_whisper_prompt != null and _voice_whisper_prompt.has_method("dismiss"):
		_voice_whisper_prompt.call("dismiss", _is_reduced_motion())
	if phase == &"post_hold":
		return
	if _cinema_hud != null and _cinema_hud.has_method("begin_silence_hold") and duration_sec >= 2.5:
		_cinema_hud.call("begin_silence_hold", clampf(duration_sec, 2.5, 5.0))
	_v10_on_silence_started(duration_sec)


func _on_stage3_tactile_resolved(action: TactilePropAction) -> void:
	if action == null:
		return
	if _foley_director != null and _foley_director.has_method("play_foley_for_action"):
		_foley_director.call("play_foley_for_action", action)
	if _implicit_tracker != null and _implicit_tracker is Object:
		var tracker_obj: Object = _implicit_tracker as Object
		if tracker_obj.has_method("record_signal"):
			var state: WarmthLedgerState = _get_ledger_snapshot()
			if state != null and state.profile != null:
				tracker_obj.call("record_signal", state.profile, action.action_id)
	_v10_on_tactile_resolved(action)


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
	var sr: Node = _story_runtime()
	if sr != null:
		sr.call("start_new", _run_mode, _cast_seed)


func _on_title_continue_requested() -> void:
	_play_ui_sfx(&"sfx_paper_rustle")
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
	if _voice_bar != null:
		_voice_bar.hide_bar(true)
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
		_choice_pills.present_story_beat(beat, reduced)


func _on_story_silence_started(beat_id: StringName, phase: StringName, duration_sec: float) -> void:
	var reduced: bool = _is_reduced_motion()
	if _subtitle_bar != null and phase != &"post_hold":
		_subtitle_bar.clear(reduced)
	if _choice_pills != null:
		_choice_pills.dismiss(reduced)
	_on_stage3_silence_started(beat_id, phase, duration_sec)
	var audio: Node = _audio_stage()
	if audio != null and phase == &"aftertaste" and duration_sec >= 2.5:
		audio.call("begin_silence_window", clampf(duration_sec, 2.5, 4.0))


func _on_story_voice_note_requested(voice_note: Dictionary) -> void:
	if _in_title or _voice_bar == null or voice_note.is_empty():
		return
	if _choice_pills != null and _choice_pills.get_active_pill_count() > 0:
		return
	var audio: Node = _audio_stage()
	if audio != null and audio.has_method("get_voice_note_player"):
		_voice_bar.present_story_note(voice_note, audio.call("get_voice_note_player"), _is_reduced_motion())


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
	_v10_propagate_family_boundary_locked(locked)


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
	_on_v10_journey_ended(state)


func _on_audio_voice_state_changed(view_state: VoiceNoteViewState) -> void:
	if _voice_bar != null:
		_voice_bar.sync_story_note(view_state)


func _on_audio_voice_finished(cue_id: StringName) -> void:
	if _in_title:
		return
	if _is_v10_mainline_active():
		_on_v10_audio_voice_finished(cue_id)
		return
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
	if _is_v10_mainline_active():
		return
	var sr: Node = _story_runtime()
	if sr != null:
		if choice_id == ChoicePills.STORY_ADVANCE_ID:
			sr.call("advance_beat")
		else:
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
	open_v10_drawer(&"journal")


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
	_v10_handle_drawer_closed(&"journal")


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
	enter_v10_free_roam(FINALE_STAGE_ID)


func _on_finale_exit_chosen(exit_id: StringName, _carried_phrase: String) -> void:
	var sr: Node = _story_runtime()
	if sr != null and sr.has_method("record_keepsake_exit"):
		sr.call("record_keepsake_exit", exit_id)


func _on_pause_toggled(paused: bool) -> void:
	var allow_interaction: bool = not paused and not _is_in_title() and not _is_in_finale() and not _is_v10_mainline_active()
	if _prop_controller != null and not _is_in_title() and not _is_in_finale():
		_prop_controller.set_enabled(allow_interaction)
	if _stage != null and not _is_in_title() and not _is_in_finale():
		_stage.set_interaction_enabled(allow_interaction)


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
		elif arg == "--skip-v10-mainline":
			_v10_skip_mainline_cmdline = true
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


# ------------------------------------------------------------------------------
# v10 Module Resolution, Wiring, Free-Roam Loop & Clean Shutdown
# ------------------------------------------------------------------------------

func _resolve_v10_modules() -> void:
	_v10_free_roam_director = get_node_or_null("FreeRoamDirector")
	_v10_audio_bridge = get_node_or_null("V10AudioBridge")
	_v10_ambient_events = get_node_or_null("AmbientMicroEvents")
	_v10_camera_rig = get_node_or_null("StageHost/SceneStage25D/V10FreeRoamCameraRig")
	_v10_guidance_overlay = get_node_or_null("CinemaHUD/DiegeticGuidanceOverlay") as Control
	_v10_corner_tray = get_node_or_null("CinemaHUD/FreeRoamCornerTray") as Control
	_v10_wechat_phone = get_node_or_null("CinemaHUD/WeChatPhonePanel") as Control
	_v10_radio_panel = get_node_or_null("CinemaHUD/LateNightRadioPanel") as Control
	_v10_workbench_3d = get_node_or_null("CinemaHUD/Keepsake3DWorkbench") as Control
	_v10_gesture_ribbon = get_node_or_null("CinemaHUD/GestureMemoryRibbon") as Control
	_v10_rich_dialogue = get_node_or_null("CinemaHUD/RichDialoguePresenter") as Control
	_v10_scene_map_drawer = get_node_or_null("CinemaHUD/V10SceneMapDrawer") as Control
	_v10_epilogue_composer = get_node_or_null("CinemaHUD/V10EpilogueLetterComposer") as Control

	var sr: Node = _story_runtime()
	if sr != null and sr.has_method("get_v10_registry"):
		var shared_reg: Variant = sr.call("get_v10_registry")
		if shared_reg != null:
			_v10_content_registry = shared_reg
	if _v10_content_registry == null:
		_v10_content_registry = _try_instantiate_optional(V10_REGISTRY_PATHS)
	if _v10_content_registry is Object:
		var reg_obj: Object = _v10_content_registry as Object
		if reg_obj.has_method("is_loaded") and not bool(reg_obj.call("is_loaded")) and reg_obj.has_method("load_all"):
			reg_obj.call("load_all")

	_v10_prop_catalog = _try_instantiate_optional(V10_PROP_CATALOG_PATHS)

	if _v10_free_roam_director != null and _v10_content_registry is Object and _v10_free_roam_director.has_method("set_content_provider"):
		_v10_free_roam_director.call("set_content_provider", _v10_content_registry as Object)

	if _v10_camera_rig != null and _stage != null:
		if _v10_camera_rig.has_method("bind_stage"):
			_v10_camera_rig.call("bind_stage", _stage)
		if _v10_camera_rig.has_method("bind_camera") and _stage.has_method("get_parallax_camera"):
			var cam: ParallaxCamera25D = _stage.get_parallax_camera()
			if cam != null:
				_v10_camera_rig.call("bind_camera", cam)

	var settings: Node = _app_settings()
	if _v10_rich_dialogue != null:
		if _v10_rich_dialogue.has_method("bind_hud_anchors"):
			_v10_rich_dialogue.call("bind_hud_anchors", _subtitle_bar, _choice_pills, _voice_bar)
		if _v10_rich_dialogue.has_method("bind_app_settings"):
			_v10_rich_dialogue.call("bind_app_settings", settings)
	if _v10_mainline_director == null:
		var director_script: Script = load(V10_MAINLINE_DIRECTOR_PATH) as Script
		if director_script != null and director_script.can_instantiate():
			_v10_mainline_director = director_script.new() as Node
			if _v10_mainline_director != null:
				_v10_mainline_director.name = "V10MainlineDirector"
				add_child(_v10_mainline_director)
	if _v10_mainline_director != null and _v10_mainline_director.has_method("configure"):
		_v10_mainline_director.call("configure", _v10_content_registry, _v10_rich_dialogue, sr)
	if _v10_guidance_overlay != null and _v10_guidance_overlay.has_method("bind_app_settings"):
		_v10_guidance_overlay.call("bind_app_settings", settings)
	if _v10_corner_tray != null and _v10_corner_tray.has_method("bind_app_settings"):
		_v10_corner_tray.call("bind_app_settings", settings)
	if _v10_gesture_ribbon != null and _v10_gesture_ribbon.has_method("bind_app_settings"):
		_v10_gesture_ribbon.call("bind_app_settings", settings)
	if _v10_scene_map_drawer != null:
		if _v10_scene_map_drawer.has_method("bind_app_settings"):
			_v10_scene_map_drawer.call("bind_app_settings", settings)
		if _v10_scene_map_drawer.has_method("load_map_config"):
			_v10_scene_map_drawer.call("load_map_config")

	if _v10_audio_bridge != null:
		if _v10_audio_bridge.has_method("load_all_manifests"):
			_v10_audio_bridge.call("load_all_manifests")
		if _v10_radio_panel != null and _v10_audio_bridge.has_method("bind_radio_panel"):
			_v10_audio_bridge.call("bind_radio_panel", _v10_radio_panel)
		if _v10_wechat_phone != null and _v10_audio_bridge.has_method("bind_wechat_panel"):
			_v10_audio_bridge.call("bind_wechat_panel", _v10_wechat_phone)
		if _v10_ambient_events != null and _v10_audio_bridge.has_method("bind_ambient_micro_events"):
			_v10_audio_bridge.call("bind_ambient_micro_events", _v10_ambient_events)

	if _v10_wechat_phone != null and _v10_wechat_phone.has_method("load_threads_from_disk"):
		_v10_wechat_phone.call("load_threads_from_disk")
	if _v10_radio_panel != null and _v10_radio_panel.has_method("get_station_count") and int(_v10_radio_panel.call("get_station_count")) == 0:
		if _v10_radio_panel.has_method("load_channels_from_directory"):
			_v10_radio_panel.call("load_channels_from_directory")
	if _v10_workbench_3d != null and _v10_prop_catalog is Object:
		var cat_obj: Object = _v10_prop_catalog as Object
		if cat_obj.has_method("get_all_3d_keepsakes") and _v10_workbench_3d.has_method("set_keepsakes"):
			var raw_keepsakes: Variant = cat_obj.call("get_all_3d_keepsakes")
			if raw_keepsakes is Array and not (raw_keepsakes as Array).is_empty():
				var typed_keepsakes: Array[Dictionary] = []
				for item: Variant in (raw_keepsakes as Array):
					if item is Dictionary:
						typed_keepsakes.append(item as Dictionary)
				if not typed_keepsakes.is_empty():
					_v10_workbench_3d.call("set_keepsakes", typed_keepsakes)

	if _v10_wechat_phone != null and _v10_corner_tray != null and _v10_wechat_phone.has_method("get_total_unread_count") and _v10_corner_tray.has_method("set_phone_unread_count"):
		_v10_corner_tray.call("set_phone_unread_count", int(_v10_wechat_phone.call("get_total_unread_count")))


func _wire_v10_signals() -> void:
	var runtime: Node = _story_runtime()
	if runtime != null and runtime.has_method("set_v10_mainline_bridge_enabled"):
		runtime.call("set_v10_mainline_bridge_enabled", not _v10_skip_mainline_cmdline)
	if runtime != null:
		_connect_if_present(runtime, &"v10_mainline_gate_requested", _on_v10_mainline_gate_requested)
	if _v10_mainline_director != null:
		_connect_if_present(_v10_mainline_director, &"gate_finished", _on_v10_mainline_gate_finished)
		_connect_if_present(_v10_mainline_director, &"chapter_started", _on_v10_mainline_chapter_started)
		_connect_if_present(_v10_mainline_director, &"easter_egg_finished", _on_v10_easter_egg_finished)
	if _v10_rich_dialogue != null:
		_connect_if_present(_v10_rich_dialogue, &"sequence_beat_presented", _on_v10_mainline_beat_presented)
		_connect_if_present(_v10_rich_dialogue, &"sequence_choice_selected", _on_v10_mainline_choice_selected)
		_connect_if_present(_v10_rich_dialogue, &"sequence_reply_presented", _on_v10_mainline_reply_presented)
		_connect_if_present(_v10_rich_dialogue, &"sequence_advance_requested", _on_v10_mainline_advance_requested)
	var audio: Node = _audio_stage()
	if audio != null and _transition_bridge != null:
		_connect_if_present(audio, &"voice_finished", _on_v10_audio_voice_finished)

	if _v10_free_roam_director != null:
		_connect_if_present(_v10_free_roam_director, &"hotspot_inspected", _on_v10_hotspot_inspected)
		_connect_if_present(_v10_free_roam_director, &"whisper_requested", _on_v10_roam_whisper_requested)
		_connect_if_present(_v10_free_roam_director, &"drawer_requested", _on_v10_drawer_requested)
		_connect_if_present(_v10_free_roam_director, &"advance_ready_changed", _on_v10_advance_ready_changed)
		_connect_if_present(_v10_free_roam_director, &"advance_requested", _on_v10_director_advance_requested)

	if _v10_guidance_overlay != null:
		_connect_if_present(_v10_guidance_overlay, &"advance_requested", _on_v10_doorway_advance_requested)

	if _v10_corner_tray != null:
		_connect_if_present(_v10_corner_tray, &"action_requested", _on_v10_tray_action_requested)

	if _journal != null:
		_connect_if_present(_journal, &"close_requested", _on_journal_close_requested)

	if _v10_wechat_phone != null:
		_connect_if_present(_v10_wechat_phone, &"phone_closed", _on_v10_phone_closed)
		_connect_if_present(_v10_wechat_phone, &"unread_count_changed", _on_v10_phone_unread_changed)
		_connect_if_present(_v10_wechat_phone, &"voice_note_clicked", _on_v10_phone_voice_note_clicked)

	if _v10_radio_panel != null:
		_connect_if_present(_v10_radio_panel, &"radio_closed", _on_v10_radio_closed)
		_connect_if_present(_v10_radio_panel, &"playback_toggled", _on_v10_radio_playback_toggled)
		_connect_if_present(_v10_radio_panel, &"segment_playback_requested", _on_v10_radio_segment_requested)

	if _v10_workbench_3d != null:
		_connect_if_present(_v10_workbench_3d, &"close_requested", _on_v10_workbench_closed)
		_connect_if_present(_v10_workbench_3d, &"wax_seal_ritual_completed", _on_v10_wax_seal_completed)

	if _v10_scene_map_drawer != null:
		_connect_if_present(_v10_scene_map_drawer, &"drawer_closed", _on_v10_map_closed)
		_connect_if_present(_v10_scene_map_drawer, &"scene_hop_requested", _on_v10_scene_hop_requested)

	if _v10_epilogue_composer != null:
		_connect_if_present(_v10_epilogue_composer, &"close_requested", _on_v10_epilogue_closed)
		_connect_if_present(_v10_epilogue_composer, &"seal_requested", _on_v10_epilogue_seal_requested)
		_connect_if_present(_v10_epilogue_composer, &"phrase_copied", _on_finale_phrase_copied)
		_connect_if_present(_v10_epilogue_composer, &"card_exported", _on_v10_epilogue_card_exported)

	if _v10_ambient_events != null:
		_connect_if_present(_v10_ambient_events, &"whisper_requested", _on_v10_ambient_whisper_requested)
		_connect_if_present(_v10_ambient_events, &"wechat_unread_pinged", _on_v10_ambient_wechat_pinged)


func _shutdown_v10_modules() -> void:
	if _v10_mainline_director != null and is_instance_valid(_v10_mainline_director):
		if _v10_mainline_director.has_method("prepare_shutdown"):
			_v10_mainline_director.call("prepare_shutdown")
		_v10_mainline_director.queue_free()
		_v10_mainline_director = null
	_v10_mainline_active = false
	_v10_mainline_wait_sec = -1.0
	_v10_mainline_elapsed_sec = 0.0
	_v10_mainline_waiting_choice = false
	_v10_mainline_waiting_reply = false
	_v10_mainline_current_beat = {}
	if _v10_audio_bridge != null and is_instance_valid(_v10_audio_bridge):
		if _v10_audio_bridge.has_method("unbind_all"):
			_v10_audio_bridge.call("unbind_all")
		if _v10_audio_bridge.has_method("prepare_shutdown"):
			_v10_audio_bridge.call("prepare_shutdown")
	if _v10_rich_dialogue != null and is_instance_valid(_v10_rich_dialogue):
		if _v10_rich_dialogue.has_method("unbind_hud_anchors"):
			_v10_rich_dialogue.call("unbind_hud_anchors")
		if _v10_rich_dialogue.has_method("unbind_app_settings"):
			_v10_rich_dialogue.call("unbind_app_settings")
		if _v10_rich_dialogue.has_method("prepare_shutdown"):
			_v10_rich_dialogue.call("prepare_shutdown")
	var nodes_to_close: Array[Node] = [
		_v10_guidance_overlay,
		_v10_corner_tray,
		_v10_wechat_phone,
		_v10_radio_panel,
		_v10_workbench_3d,
		_v10_gesture_ribbon,
		_v10_scene_map_drawer,
		_v10_epilogue_composer,
		_v10_camera_rig,
		_v10_free_roam_director,
		_v10_ambient_events,
	]
	for mod: Node in nodes_to_close:
		if mod != null and is_instance_valid(mod):
			if mod.has_method("unbind_app_settings"):
				mod.call("unbind_app_settings")
			if mod.has_method("prepare_shutdown"):
				mod.call("prepare_shutdown")
	_v10_content_registry = null
	_v10_prop_catalog = null


func _v10_reset_for_title_screen() -> void:
	if _v10_mainline_director != null and _v10_mainline_director.has_method("cancel"):
		_v10_mainline_director.call("cancel", true)
	_v10_mainline_active = false
	_v10_mainline_wait_sec = -1.0
	_v10_mainline_elapsed_sec = 0.0
	_v10_mainline_waiting_choice = false
	_v10_mainline_waiting_reply = false
	_v10_mainline_current_beat = {}
	_v10_mainline_audio_chunk_sec = 0.0
	_v10_afterglow_started = false
	exit_v10_free_roam(false)
	if _v10_gesture_ribbon != null:
		if _v10_gesture_ribbon.has_method("stop_morning_replay"):
			_v10_gesture_ribbon.call("stop_morning_replay", true)
		_v10_gesture_ribbon.visible = false
	if _v10_rich_dialogue != null and _v10_rich_dialogue.has_method("clear_all"):
		_v10_rich_dialogue.call("clear_all", true)
	if _v10_audio_bridge != null:
		if _v10_audio_bridge.has_method("stop_radio"):
			_v10_audio_bridge.call("stop_radio")
		if _v10_audio_bridge.has_method("stop_wechat_voice"):
			_v10_audio_bridge.call("stop_wechat_voice")
	if _v10_ambient_events != null:
		if _v10_ambient_events.has_method("set_dialogue_active"):
			_v10_ambient_events.call("set_dialogue_active", false)
		if _v10_ambient_events.has_method("set_free_roam_active"):
			_v10_ambient_events.call("set_free_roam_active", false)


func _apply_v10_settings(settings: Dictionary) -> void:
	var targets: Array[Node] = [
		_v10_guidance_overlay,
		_v10_corner_tray,
		_v10_wechat_phone,
		_v10_radio_panel,
		_v10_workbench_3d,
		_v10_gesture_ribbon,
		_v10_rich_dialogue,
		_v10_scene_map_drawer,
		_v10_epilogue_composer,
		_v10_camera_rig,
		_v10_ambient_events,
	]
	for mod: Node in targets:
		if mod != null and is_instance_valid(mod) and mod.has_method("apply_settings"):
			mod.call("apply_settings", settings)
	if _v10_free_roam_director != null and _v10_free_roam_director.has_method("apply_settings_snapshot"):
		_v10_free_roam_director.call("apply_settings_snapshot", settings)


func _v10_propagate_family_boundary_locked(locked: bool) -> void:
	if not locked:
		return
	_v10_family_boundary_locked = true
	var targets: Array[Node] = [
		_v10_free_roam_director,
		_v10_guidance_overlay,
		_v10_corner_tray,
		_v10_wechat_phone,
		_v10_radio_panel,
		_v10_workbench_3d,
		_v10_gesture_ribbon,
		_v10_rich_dialogue,
		_v10_audio_bridge,
		_v10_epilogue_composer,
		_v10_ambient_events,
	]
	for mod: Node in targets:
		if mod != null and is_instance_valid(mod) and mod.has_method("set_family_boundary_locked"):
			mod.call("set_family_boundary_locked", true)


func _v10_on_event_entered(event: SceneEventDef) -> void:
	if event == null:
		return
	var reduced: bool = _is_reduced_motion()
	if _v10_in_free_roam:
		exit_v10_free_roam(false)
	else:
		close_all_v10_drawers(true)
	_v10_unlock_scene(event.stage_id)
	if _v10_scene_map_drawer != null and _v10_scene_map_drawer.has_method("set_current_scene"):
		_v10_scene_map_drawer.call("set_current_scene", event.stage_id)
	if _v10_corner_tray != null and _v10_corner_tray.has_method("set_story_beat_active"):
		_v10_corner_tray.call("set_story_beat_active", true, reduced)
	if _v10_ambient_events != null:
		if _v10_ambient_events.has_method("configure_scene"):
			_v10_ambient_events.call("configure_scene", event.stage_id)
		if _v10_ambient_events.has_method("set_dialogue_active"):
			_v10_ambient_events.call("set_dialogue_active", true)
	if _v10_camera_rig != null:
		if _v10_camera_rig.has_method("load_atmosphere_preset"):
			_v10_camera_rig.call("load_atmosphere_preset", String(event.stage_id))
		if _v10_camera_rig.has_method("set_free_roam_active"):
			_v10_camera_rig.call("set_free_roam_active", false, reduced)
	if _v10_rich_dialogue != null:
		if _v10_rich_dialogue.has_method("apply_scene_preset_luminance"):
			_v10_rich_dialogue.call("apply_scene_preset_luminance", event.stage_id)
		if _v10_rich_dialogue.has_method("clear_thought"):
			_v10_rich_dialogue.call("clear_thought", reduced)
		if _v10_rich_dialogue.has_method("clear_speaker_role"):
			_v10_rich_dialogue.call("clear_speaker_role", reduced)
	if _v10_audio_bridge != null and _v10_is_extra_stage(event.stage_id) and _v10_audio_bridge.has_method("set_scene_ambience"):
		_v10_audio_bridge.call("set_scene_ambience", event.stage_id)
	_v10_sync_route_context_and_callbacks()


func _v10_on_beat_started(beat: DialogueBeat) -> void:
	if beat == null or _v10_rich_dialogue == null:
		return
	var reduced: bool = _is_reduced_motion()
	if _v10_ambient_events != null and _v10_ambient_events.has_method("set_silence_hold_active"):
		_v10_ambient_events.call("set_silence_hold_active", false)
	if beat.has_meta(&"thought_text"):
		var thought: String = String(beat.get_meta(&"thought_text")).strip_edges()
		if not thought.is_empty() and _v10_rich_dialogue.has_method("show_thought"):
			_v10_rich_dialogue.call("show_thought", thought, 0.0, reduced, true)
	elif _v10_rich_dialogue.has_method("clear_thought"):
		_v10_rich_dialogue.call("clear_thought", reduced)
	var speaker: String = beat.speaker_display.strip_edges()
	if not speaker.is_empty() and _v10_rich_dialogue.has_method("show_speaker_role_preset"):
		_v10_rich_dialogue.call("show_speaker_role_preset", speaker, reduced, not _v10_family_boundary_locked)
	elif _v10_rich_dialogue.has_method("clear_speaker_role"):
		_v10_rich_dialogue.call("clear_speaker_role", reduced)


func _v10_on_silence_started(_duration_sec: float) -> void:
	var reduced: bool = _is_reduced_motion()
	if _v10_rich_dialogue != null and _v10_rich_dialogue.has_method("enter_silence_hold"):
		_v10_rich_dialogue.call("enter_silence_hold", reduced)
	if _v10_corner_tray != null and _v10_corner_tray.has_method("set_silence_hold_active"):
		_v10_corner_tray.call("set_silence_hold_active", true, reduced)
	if _v10_ambient_events != null and _v10_ambient_events.has_method("set_silence_hold_active"):
		_v10_ambient_events.call("set_silence_hold_active", true)


func _v10_on_tactile_resolved(action: TactilePropAction) -> void:
	if action == null or _v10_gesture_ribbon == null:
		return
	var norm_anchor: Vector2 = Vector2(0.5, 0.52)
	if _stage != null and _stage.has_method("get_prop_anchor_positions"):
		var anchors: Dictionary = _stage.call("get_prop_anchor_positions", true)
		if anchors.has(action.prop_node_id) and anchors[action.prop_node_id] is Vector2:
			norm_anchor = anchors[action.prop_node_id] as Vector2
	if _v10_gesture_ribbon.has_method("record_tap_gesture"):
		_v10_gesture_ribbon.call("record_tap_gesture", norm_anchor, &"tactile_prop", action.prop_node_id)


func _on_v10_ledger_updated(state: WarmthLedgerState) -> void:
	var locked: bool = state != null and state.profile != null and state.profile.family_boundary_locked
	_v10_propagate_family_boundary_locked(locked)


func _on_v10_journey_ended(state: WarmthLedgerState) -> void:
	exit_v10_free_roam(false)
	var locked: bool = state != null and state.profile != null and state.profile.family_boundary_locked
	_v10_propagate_family_boundary_locked(locked)
	if _v10_gesture_ribbon != null:
		var sr: Node = _story_runtime()
		if sr != null and sr.has_method("get_v10_epilogue_bundle") and _v10_gesture_ribbon.has_method("load_epilogue_ribbon_lines"):
			var bundle_var: Variant = sr.call("get_v10_epilogue_bundle")
			if bundle_var is Dictionary:
				var eid: String = String((bundle_var as Dictionary).get("ending_id", ""))
				if not eid.is_empty():
					_v10_gesture_ribbon.call("load_epilogue_ribbon_lines", eid)
		_v10_gesture_ribbon.visible = true
		if _v10_gesture_ribbon.has_method("start_morning_replay"):
			_v10_gesture_ribbon.call("start_morning_replay", true)


func _is_v10_mainline_active() -> bool:
	return _v10_mainline_active and _v10_mainline_director != null and is_instance_valid(_v10_mainline_director)


func _on_v10_mainline_gate_requested(gate_id: StringName) -> void:
	if _shutting_down or _v10_mainline_active:
		return
	if _v10_in_free_roam:
		exit_v10_free_roam(false)
	var reduced: bool = _is_reduced_motion()
	if _choice_pills != null:
		_choice_pills.dismiss(reduced)
	if _subtitle_bar != null:
		_subtitle_bar.clear(reduced)
	if _voice_bar != null:
		_voice_bar.hide_bar(reduced)
	if _prop_controller != null:
		_prop_controller.set_enabled(false)
		_prop_controller.cancel_active()
	if _stage != null:
		_stage.set_interaction_enabled(false)
	if _v10_mainline_director == null or not _v10_mainline_director.has_method("start_gate"):
		var sr_fallback: Node = _story_runtime()
		if sr_fallback != null:
			sr_fallback.call("resume_v10_mainline_gate", gate_id)
		return

	var default_stage: StringName = StringName(V10_GATE_DEFAULT_STAGE.get(gate_id, &""))
	if default_stage != &"":
		_load_v10_mainline_stage(default_stage)

	_v10_mainline_active = true
	_v10_mainline_wait_sec = -1.0
	_v10_mainline_elapsed_sec = 0.0
	_v10_mainline_waiting_choice = false
	_v10_mainline_waiting_reply = false
	_v10_mainline_current_beat = {}
	_v10_mainline_audio_chunk_sec = 0.0
	var started: bool = bool(_v10_mainline_director.call("start_gate", gate_id, reduced))
	if not started:
		_v10_mainline_active = false
		_v10_mainline_wait_sec = -1.0
		_v10_mainline_elapsed_sec = 0.0
		_v10_mainline_waiting_choice = false
		_v10_mainline_waiting_reply = false
		_v10_mainline_current_beat = {}
		_v10_mainline_audio_chunk_sec = 0.0
		var sr: Node = _story_runtime()
		if sr != null and sr.has_method("resume_v10_mainline_gate"):
			sr.call("resume_v10_mainline_gate", gate_id)


func _on_v10_mainline_chapter_started(chapter: Dictionary) -> void:
	if not _v10_mainline_active:
		return
	_stop_v10_mainline_audio()
	_v10_mainline_wait_sec = -1.0
	_v10_mainline_elapsed_sec = 0.0
	_v10_mainline_waiting_choice = false
	_v10_mainline_waiting_reply = false
	_v10_mainline_current_beat = {}
	if _prop_controller != null:
		_prop_controller.set_enabled(false)
	if _stage != null:
		_stage.set_interaction_enabled(false)
	if _v10_rich_dialogue != null and _v10_rich_dialogue.has_method("clear_radio_whisper"):
		_v10_rich_dialogue.call("clear_radio_whisper", _is_reduced_motion())
	var scene_id_str: String = String(chapter.get("scene_id", "")).strip_edges()
	if not scene_id_str.is_empty():
		_load_v10_mainline_stage(StringName(scene_id_str))
	elif _stage != null and _stage.get_current_stage_id() == TITLE_STAGE_ID:
		var gate_stage: StringName = StringName(V10_GATE_DEFAULT_STAGE.get(
			StringName(String(_v10_mainline_director.call("get_active_gate_id"))),
			&"scene_01_rain_commute_store"
		))
		_load_v10_mainline_stage(gate_stage)
	if _v10_in_free_roam:
		if _v10_guidance_overlay != null:
			if _v10_guidance_overlay.has_method("set_free_roam_active"):
				_v10_guidance_overlay.call("set_free_roam_active", false, true)
			_v10_guidance_overlay.visible = false
		if _v10_corner_tray != null:
			if _v10_corner_tray.has_method("set_free_roam_active"):
				_v10_corner_tray.call("set_free_roam_active", false, true)
			if _v10_corner_tray.has_method("hide_tray"):
				_v10_corner_tray.call("hide_tray", true)


func _on_v10_mainline_beat_presented(
	sequence_kind: StringName,
	_beat_index: int,
	beat: Dictionary
) -> void:
	if not _v10_mainline_active or sequence_kind != &"mainline" or beat.is_empty():
		return
	var reduced: bool = _is_reduced_motion()
	_v10_mainline_elapsed_sec = 0.0
	_v10_mainline_waiting_choice = false
	_v10_mainline_waiting_reply = false
	_v10_mainline_current_beat = beat.duplicate(true)
	var kind_str: String = String(beat.get("kind", "dialogue"))
	var choices_raw: Variant = beat.get("choices", [])
	var has_choices: bool = choices_raw is Array and not (choices_raw as Array).is_empty()
	var has_new_voice: bool = _beat_has_voice(beat)
	var should_stop_audio: bool = (
		has_new_voice
		or has_choices
		or kind_str == "chapter_open"
		or kind_str == "silence"
		or bool(beat.get("silence_beat", false))
	)
	if should_stop_audio:
		_stop_v10_mainline_audio()

	var sfx_lists: Array[String] = []
	var single_sfx: String = String(beat.get("sfx_id", "")).strip_edges()
	if not single_sfx.is_empty():
		sfx_lists.append(single_sfx)
	var extra_sfx: Variant = beat.get("sfx_ids", [])
	if extra_sfx is Array:
		for item: Variant in (extra_sfx as Array):
			var sid: String = String(item).strip_edges()
			if not sid.is_empty() and not sfx_lists.has(sid):
				sfx_lists.append(sid)
	for sid: String in sfx_lists:
		_play_v10_mainline_sfx(sid)

	var voice_started: bool = false
	if has_new_voice:
		voice_started = _play_v10_mainline_voice(beat)
		var actual_audio_sec: float = _get_v10_mainline_audio_duration_sec(beat)
		var chunk_total: int = maxi(1, int(beat.get("voice_chunk_count", 1)))
		if actual_audio_sec > 0.05:
			_v10_mainline_audio_chunk_sec = actual_audio_sec / float(chunk_total)
		else:
			_v10_mainline_audio_chunk_sec = 0.0

	if _v10_rich_dialogue != null:
		var radio_text: String = String(beat.get("radio_whisper_text", "")).strip_edges()
		var station_label: String = String(beat.get("station_label", "")).strip_edges()
		if not radio_text.is_empty() and _v10_rich_dialogue.has_method("show_radio_whisper"):
			var radio_hold: float = maxf(2.4, float(beat.get("duration_sec", 2.4)) + 0.6)
			_v10_rich_dialogue.call(
				"show_radio_whisper",
				radio_text,
				station_label,
				radio_hold,
				reduced,
				bool(beat.get("family_boundary_safe", true))
			)
		elif kind_str == "chapter_open" and _v10_rich_dialogue.has_method("clear_radio_whisper"):
			_v10_rich_dialogue.call("clear_radio_whisper", reduced)

	if has_choices:
		_v10_mainline_waiting_choice = true
		_v10_mainline_wait_sec = -1.0
		return

	var subtitle_text: String = String(beat.get("subtitle", "")).strip_edges()
	var thought_text: String = String(beat.get("thought_text", "")).strip_edges()
	var text_len: int = subtitle_text.length() + thought_text.length()
	var base_duration: float = maxf(0.85, float(beat.get("duration_sec", 1.5)))
	var read_min: float = clampf(0.95 + float(text_len) * 0.052, 1.15, 3.8)
	var wait_sec: float = base_duration
	var voice_chunk_index: int = int(beat.get("voice_chunk_index", 0))
	if not beat.has("audio_channel"):
		wait_sec = maxf(base_duration, read_min)
	if voice_started and _v10_mainline_audio_chunk_sec > 0.0:
		wait_sec = maxf(wait_sec, _v10_mainline_audio_chunk_sec + 0.12)
	elif voice_chunk_index > 1 and _v10_mainline_audio_chunk_sec > 0.0:
		wait_sec = maxf(wait_sec, _v10_mainline_audio_chunk_sec + 0.08)
	if kind_str == "chapter_open":
		wait_sec = maxf(wait_sec, 1.55)
	elif kind_str == "silence" or bool(beat.get("silence_beat", false)):
		wait_sec = maxf(base_duration, 1.45)
	elif voice_started and base_duration <= 0.85:
		wait_sec = maxf(wait_sec, 1.05)
	_v10_mainline_wait_sec = clampf(wait_sec, 0.95, 12.0)


func _on_v10_mainline_choice_selected(_choice_id: StringName, _choice_data: Dictionary) -> void:
	if not _v10_mainline_active:
		return
	_v10_mainline_waiting_choice = false
	_v10_mainline_waiting_reply = true
	_v10_mainline_wait_sec = -1.0
	_v10_mainline_elapsed_sec = 0.0
	_stop_v10_mainline_audio()


func _on_v10_mainline_reply_presented(choice_data: Dictionary) -> void:
	if not _v10_mainline_active:
		return
	var reduced: bool = _is_reduced_motion()
	_v10_mainline_waiting_choice = false
	_v10_mainline_waiting_reply = true
	_v10_mainline_elapsed_sec = 0.0
	var reply_beat: Dictionary = {
		"beat_id": "reply_%s" % String(choice_data.get("choice_id", "choice")),
		"voice_meta": choice_data.get("voice_meta", {}),
		"v10_voice_line_id": choice_data.get("reply_voice_line_id", ""),
		"voice_key": choice_data.get("reply_voice_key", ""),
		"voice_res_path": choice_data.get("reply_voice_res_path", ""),
		"bus": choice_data.get("reply_voice_bus", "Voice_Close"),
		"family_boundary_safe": bool(choice_data.get("family_boundary_safe", true)),
		"_is_reply": true,
	}
	var reply_audio_sec: float = 0.0
	if _beat_has_voice(reply_beat):
		_stop_v10_mainline_audio()
		if _play_v10_mainline_voice(reply_beat):
			reply_audio_sec = _get_v10_mainline_audio_duration_sec(reply_beat)
	_v10_mainline_current_beat = reply_beat
	var hold_sec: float = 1.05
	if _v10_rich_dialogue != null and _v10_rich_dialogue.has_method("get_sequence_reply_hold_sec"):
		hold_sec = float(_v10_rich_dialogue.call("get_sequence_reply_hold_sec"))
	if hold_sec <= 0.0:
		hold_sec = 1.05
	var reply_duration: float = float(choice_data.get("reply_duration_sec", 0.0))
	if reply_duration > 0.0:
		hold_sec = maxf(hold_sec, reply_duration + 0.35)
	if reply_audio_sec > 0.05:
		hold_sec = maxf(hold_sec, reply_audio_sec + 0.3)
	var radio_text: String = String(choice_data.get("radio_whisper_text", "")).strip_edges()
	if not radio_text.is_empty() and _v10_rich_dialogue != null and _v10_rich_dialogue.has_method("show_radio_whisper"):
		_v10_rich_dialogue.call("show_radio_whisper", radio_text, String(choice_data.get("station_label", "")), hold_sec, reduced, true)
	_v10_mainline_wait_sec = clampf(hold_sec, 0.9, 9.0)


func _on_v10_mainline_advance_requested() -> void:
	if not _v10_mainline_active or _v10_rich_dialogue == null:
		return
	if _v10_rich_dialogue.has_method("is_waiting_for_sequence_choice") and bool(_v10_rich_dialogue.call("is_waiting_for_sequence_choice")):
		return
	if _v10_rich_dialogue.has_method("is_showing_sequence_reply") and bool(_v10_rich_dialogue.call("is_showing_sequence_reply")):
		return
	if _v10_mainline_wait_sec > 0.16:
		_v10_mainline_wait_sec = 0.16
		_v10_mainline_elapsed_sec = 0.0


func _step_v10_mainline(delta: float) -> void:
	if not _v10_mainline_active or delta <= 0.0:
		return
	if _v10_mainline_wait_sec < 0.0:
		return
	_v10_mainline_elapsed_sec += delta
	_v10_mainline_wait_sec -= delta
	if _v10_mainline_wait_sec <= 0.0:
		_perform_v10_mainline_advance(false)


func _handle_v10_mainline_input(event: InputEvent) -> bool:
	if not _v10_mainline_active or _v10_rich_dialogue == null:
		return false
	if _v10_rich_dialogue.has_method("is_waiting_for_sequence_choice") and bool(_v10_rich_dialogue.call("is_waiting_for_sequence_choice")):
		return false
	var advance_pressed: bool = (
		event.is_action_pressed(&"ui_accept")
		or (InputMap.has_action(&"interact") and event.is_action_pressed(&"interact", false))
		or (event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and (event as InputEventMouseButton).pressed)
	)
	if not advance_pressed:
		return false
	if _v10_mainline_elapsed_sec < 0.24:
		return true
	_perform_v10_mainline_advance(true)
	return true


func _perform_v10_mainline_advance(manual: bool) -> void:
	if _v10_rich_dialogue == null or not _v10_mainline_active:
		return
	if _v10_rich_dialogue.has_method("is_waiting_for_sequence_choice") and bool(_v10_rich_dialogue.call("is_waiting_for_sequence_choice")):
		return
	_v10_mainline_wait_sec = -1.0
	_v10_mainline_elapsed_sec = 0.0
	var showing_reply: bool = (
		_v10_rich_dialogue.has_method("is_showing_sequence_reply")
		and bool(_v10_rich_dialogue.call("is_showing_sequence_reply"))
	)
	if showing_reply:
		_v10_mainline_waiting_reply = false
		_v10_rich_dialogue.call("complete_sequence_reply", _is_reduced_motion())
		return
	if manual:
		_stop_v10_mainline_audio()
	_v10_rich_dialogue.call("advance_sequence", _is_reduced_motion())


func _on_v10_mainline_gate_finished(gate_id: StringName) -> void:
	_v10_mainline_active = false
	_v10_mainline_wait_sec = -1.0
	_v10_mainline_elapsed_sec = 0.0
	_v10_mainline_waiting_choice = false
	_v10_mainline_waiting_reply = false
	_v10_mainline_current_beat = {}
	_v10_mainline_audio_chunk_sec = 0.0
	_stop_v10_mainline_audio()
	_clear_v10_mainline_hud()
	var sr: Node = _story_runtime()
	if sr != null and sr.has_method("resume_v10_mainline_gate"):
		sr.call("resume_v10_mainline_gate", gate_id)


func _on_v10_audio_voice_finished(_cue_id: StringName) -> void:
	if not _v10_mainline_active:
		return
	if _v10_mainline_waiting_choice:
		return
	if _v10_mainline_waiting_reply:
		_v10_mainline_wait_sec = minf(_v10_mainline_wait_sec, 0.72) if _v10_mainline_wait_sec > 0.0 else 0.72
		return
	if _beat_has_voice(_v10_mainline_current_beat) and _v10_mainline_wait_sec > 0.25:
		_v10_mainline_wait_sec = 0.25


func _on_v10_easter_egg_finished(action_id: StringName, payload: Dictionary) -> void:
	_v10_mainline_active = false
	_v10_mainline_wait_sec = -1.0
	_v10_mainline_elapsed_sec = 0.0
	_v10_mainline_waiting_choice = false
	_v10_mainline_waiting_reply = false
	_v10_mainline_current_beat = {}
	_v10_mainline_audio_chunk_sec = 0.0
	_stop_v10_mainline_audio()
	_clear_v10_mainline_hud()
	_finish_v10_afterglow_action.call_deferred(action_id, payload)


func _finish_v10_afterglow_action(action_id: StringName, payload: Dictionary) -> void:
	if _shutting_down or _is_in_title() or _is_in_finale():
		return
	if _v10_in_free_roam:
		enter_v10_free_roam(FINALE_STAGE_ID)
	var phrase: String = ""
	var postcard: Dictionary = {}
	if payload.get("postcard") is Dictionary:
		postcard = payload.get("postcard") as Dictionary
	if not postcard.is_empty():
		phrase = String(postcard.get("voice_caption", "")).strip_edges()
	if phrase.is_empty():
		var sr: Node = _story_runtime()
		if sr != null and sr.has_method("get_route_carryout_phrase"):
			phrase = String(sr.call("get_route_carryout_phrase")).strip_edges()
	_v10_pending_epilogue_wax_phrase = phrase
	if action_id == &"open_composer":
		open_v10_epilogue_ritual()
	elif action_id == &"open_wax":
		open_v10_drawer(&"wax_seal", {
			"model_id": "heart_wax_seal_3d",
			"wax_seal_mode": true,
			"inscription": phrase,
		})


func _start_v10_afterglow_easter_egg() -> void:
	if _shutting_down or _is_in_title() or _v10_mainline_active:
		return
	if _v10_mainline_director == null or not _v10_mainline_director.has_method("start_afterglow"):
		return
	var sr: Node = _story_runtime()
	if sr != null and sr.has_method("is_v10_mainline_bridge_enabled") and not bool(sr.call("is_v10_mainline_bridge_enabled")):
		return
	_v10_mainline_active = true
	_v10_mainline_wait_sec = -1.0
	_v10_mainline_elapsed_sec = 0.0
	_v10_mainline_waiting_choice = false
	_v10_mainline_waiting_reply = false
	_v10_mainline_current_beat = {}
	_v10_mainline_audio_chunk_sec = 0.0
	var started: bool = bool(_v10_mainline_director.call("start_afterglow", _is_reduced_motion()))
	if not started:
		_v10_mainline_active = false


func _load_v10_mainline_stage(stage_id: StringName) -> void:
	if _stage == null or stage_id == &"":
		return
	var mood: int = int(_v10_mood_for_stage(stage_id))
	if _stage.get_current_stage_id() != stage_id:
		var prop_states: Dictionary[StringName, StringName] = _extract_stage_prop_states(_get_ledger_snapshot(), stage_id)
		_stage.load_stage(stage_id, prop_states, mood)
	_stage.set_interaction_enabled(false)
	_apply_stage_anchors_and_weather(stage_id, mood)
	_v10_unlock_scene(stage_id)
	if _v10_scene_map_drawer != null and _v10_scene_map_drawer.has_method("set_current_scene"):
		_v10_scene_map_drawer.call("set_current_scene", stage_id)
	if _v10_camera_rig != null and _v10_camera_rig.has_method("load_atmosphere_preset"):
		_v10_camera_rig.call("load_atmosphere_preset", String(stage_id))
	if _v10_ambient_events != null and _v10_ambient_events.has_method("configure_scene"):
		_v10_ambient_events.call("configure_scene", stage_id)
	if _v10_audio_bridge != null and _v10_audio_bridge.has_method("set_scene_ambience"):
		_v10_audio_bridge.call("set_scene_ambience", stage_id)
	if _v10_rich_dialogue != null and _v10_rich_dialogue.has_method("apply_scene_preset_luminance"):
		_v10_rich_dialogue.call("apply_scene_preset_luminance", stage_id)


func _v10_mood_for_stage(stage_id: StringName) -> NarrativeTypes.LightingMood:
	match stage_id:
		&"scene_00_title_warm_window", &"scene_02_apt_night_desk", &"scene_08_midnight_kitchen_corner":
			return NarrativeTypes.LightingMood.WARM_LAMP
		&"scene_01_rain_commute_store", &"scene_03_hallway_outage_awning", &"scene_06_rainy_balcony_pothos":
			return NarrativeTypes.LightingMood.RAIN_NIGHT
		&"scene_04_dusk_doorway_kitchen":
			return NarrativeTypes.LightingMood.STEAM_DUSK
		&"scene_05_morning_open_window", &"scene_09_keepsake_desk_workbench":
			return NarrativeTypes.LightingMood.MORNING_SUN
		&"scene_07_alley_parcel_bench":
			return NarrativeTypes.LightingMood.CONVENIENCE_NEON
	return NarrativeTypes.LightingMood.WARM_LAMP


func _beat_has_voice(beat: Dictionary) -> bool:
	for key: String in ["v10_voice_line_id", "voice_id", "voice_key", "voice_res_path", "stream_path"]:
		if not String(beat.get(key, "")).strip_edges().is_empty():
			return true
	var payload: Variant = beat.get("audio_payload", {})
	if payload is Dictionary:
		for key: String in ["v10_voice_line_id", "voice_id", "voice_res_path", "target_ogg_path", "ogg_path", "transcript"]:
			if not String((payload as Dictionary).get(key, "")).strip_edges().is_empty():
				return true
	return false


func _play_v10_mainline_voice(beat: Dictionary) -> bool:
	if beat.is_empty():
		return false
	var family_safe: bool = bool(beat.get("family_boundary_safe", true))
	if _v10_family_boundary_locked and not family_safe:
		return false
	var payload: Dictionary = {}
	if beat.get("audio_payload") is Dictionary:
		payload = (beat.get("audio_payload") as Dictionary).duplicate(true)
	elif beat.get("voice_meta") is Dictionary:
		payload = (beat.get("voice_meta") as Dictionary).duplicate(true)
	for key: String in ["family_boundary_safe", "family_boundary_locked", "thread_id", "contact_name"]:
		if beat.has(key) and not payload.has(key):
			payload[key] = beat.get(key)
	if _v10_family_boundary_locked and payload.has("family_boundary_safe") and not bool(payload.get("family_boundary_safe", true)):
		return false

	var audio_channel: String = String(beat.get("audio_channel", "")).strip_edges().to_lower()
	if audio_channel == "radio" and _v10_audio_bridge != null and not payload.is_empty() and _v10_audio_bridge.has_method("play_radio_segment"):
		if bool(_v10_audio_bridge.call("play_radio_segment", payload, StringName(String(beat.get("station_label", ""))))):
			return true
	if audio_channel == "wechat" and _v10_audio_bridge != null and not payload.is_empty() and _v10_audio_bridge.has_method("play_wechat_voice"):
		if bool(_v10_audio_bridge.call("play_wechat_voice", payload, payload)):
			return true

	var res_path: String = _resolve_v10_mainline_voice_path(beat, payload)
	var audio: Node = _audio_stage()
	if res_path.is_empty() or audio == null:
		if audio != null and audio.has_method("play_voice_for_beat"):
			var beat_id: String = String(beat.get("beat_id", "")).strip_edges()
			if not beat_id.is_empty():
				var state: WarmthLedgerState = _get_ledger_snapshot()
				var dialect: NarrativeTypes.DialectAffinity = state.profile.dialect_affinity if state != null and state.profile != null else NarrativeTypes.DialectAffinity.MANDARIN
				var cast_seed: int = state.profile.cast_seed if state != null and state.profile != null else _cast_seed
				return bool(audio.call("play_voice_for_beat", StringName(beat_id), dialect, cast_seed))
		return false

	var cue: VoiceCue = VoiceCue.new()
	var cue_id_str: String = String(beat.get("v10_voice_line_id", beat.get("voice_id", beat.get("beat_id", "v10_line")))).strip_edges()
	cue.cue_id = StringName(cue_id_str if not cue_id_str.is_empty() else "v10_line")
	cue.stream_path = res_path
	cue.character_voice_key = StringName(String(beat.get("voice_key", beat.get("character_voice_key", ""))))
	var bus_name: String = String(beat.get("bus", beat.get("voice_bus", ""))).strip_edges()
	if audio_channel == "radio" or bus_name == "Voice_Diegetic":
		cue.bus_name = AudioBusNames.VOICE_DIEGETIC
	else:
		cue.bus_name = AudioBusNames.VOICE_CLOSE
	var state_now: WarmthLedgerState = _get_ledger_snapshot()
	var dialect_now: NarrativeTypes.DialectAffinity = state_now.profile.dialect_affinity if state_now != null and state_now.profile != null else NarrativeTypes.DialectAffinity.MANDARIN
	var seed_now: int = state_now.profile.cast_seed if state_now != null and state_now.profile != null else _cast_seed
	audio.call("play_voice", cue, dialect_now, seed_now)
	return true


func _resolve_v10_mainline_voice_path(beat: Dictionary, payload: Dictionary) -> String:
	var voice_key: String = String(beat.get("v10_voice_line_id", beat.get("voice_id", beat.get("voice_key", "")))).strip_edges()
	if _v10_family_boundary_locked and (voice_key.to_lower().contains("home_voice") or voice_key.to_lower().contains("parent")):
		return ""
	for dict_obj: Dictionary in [beat, payload]:
		for key: String in ["res_path", "stream_path", "voice_res_path", "ogg_path", "target_ogg_path", "voice_ref_ogg"]:
			var path: String = String(dict_obj.get(key, "")).strip_edges()
			if path.begins_with("res://") and (FileAccess.file_exists(path) or ResourceLoader.exists(path)):
				return path
	var hint: Dictionary = beat.duplicate(true)
	for k: Variant in payload.keys():
		if not hint.has(k):
			hint[k] = payload[k]
	var lookup_key: String = String(beat.get("v10_voice_line_id", beat.get("voice_id", beat.get("voice_key", beat.get("beat_id", ""))))).strip_edges()
	if _v10_audio_bridge != null and _v10_audio_bridge.has_method("resolve_v10_voice_path"):
		var resolved: String = String(_v10_audio_bridge.call("resolve_v10_voice_path", StringName(lookup_key), hint)).strip_edges()
		if not resolved.is_empty():
			return resolved
	var audio: Node = _audio_stage()
	if audio != null and audio.has_method("resolve_voice_ogg"):
		var from_audio: String = String(audio.call("resolve_voice_ogg", StringName(String(beat.get("beat_id", ""))), StringName(String(beat.get("voice_key", ""))))).strip_edges()
		if not from_audio.is_empty():
			return from_audio
	return ""


func _play_v10_mainline_sfx(sfx_id: String) -> void:
	var clean: String = sfx_id.strip_edges()
	if clean.is_empty() or clean.to_lower().begins_with("amb_"):
		return
	if _v10_audio_bridge != null and _v10_audio_bridge.has_method("resolve_v10_foley_path") and _v10_audio_bridge.has_method("play_v10_foley"):
		var resolved: String = String(_v10_audio_bridge.call("resolve_v10_foley_path", StringName(clean))).strip_edges()
		if not resolved.is_empty():
			_v10_audio_bridge.call("play_v10_foley", StringName(clean), 0.0)
			return
	var audio: Node = _audio_stage()
	if audio != null and audio.has_method("play_sfx"):
		audio.call("play_sfx", StringName(clean))


func _stop_v10_mainline_audio() -> void:
	_v10_mainline_audio_chunk_sec = 0.0
	var audio: Node = _audio_stage()
	if audio != null:
		audio.call("stop_voice")
		audio.call("stop_mic")
	if _v10_audio_bridge != null:
		if _v10_audio_bridge.has_method("stop_radio"):
			_v10_audio_bridge.call("stop_radio")
		if _v10_audio_bridge.has_method("stop_wechat_voice"):
			_v10_audio_bridge.call("stop_wechat_voice")


func _get_v10_mainline_audio_duration_sec(beat: Dictionary) -> float:
	var channel: String = String(beat.get("audio_channel", "")).strip_edges().to_lower()
	if (channel == "radio" or channel == "wechat") and _v10_audio_bridge != null and _v10_audio_bridge.has_method("get_active_audio_duration_sec"):
		var bridge_duration: float = float(_v10_audio_bridge.call("get_active_audio_duration_sec"))
		if bridge_duration > 0.05:
			return bridge_duration
	var audio: Node = _audio_stage()
	if audio != null and audio.has_method("get_active_voice_duration_sec"):
		return float(audio.call("get_active_voice_duration_sec"))
	return 0.0


func _clear_v10_mainline_hud() -> void:
	var reduced: bool = _is_reduced_motion()
	if _subtitle_bar != null:
		_subtitle_bar.clear(reduced)
	if _choice_pills != null:
		_choice_pills.dismiss(reduced)
	if _voice_bar != null:
		_voice_bar.hide_bar(reduced)
	if _voice_whisper_prompt != null and _voice_whisper_prompt.has_method("dismiss"):
		_voice_whisper_prompt.call("dismiss", reduced)
	if _v10_rich_dialogue != null:
		if _v10_rich_dialogue.has_method("clear_all"):
			_v10_rich_dialogue.call("clear_all", reduced)
		if _v10_rich_dialogue.has_method("clear_radio_whisper"):
			_v10_rich_dialogue.call("clear_radio_whisper", reduced)


func _on_v10_story_free_roam_requested(scene_id: StringName) -> void:
	var reduced: bool = _is_reduced_motion()
	if _choice_pills != null:
		_choice_pills.dismiss(reduced)
	if _voice_bar != null:
		_voice_bar.hide_bar(reduced)
	var audio: Node = _audio_stage()
	if audio != null:
		audio.call("stop_voice")
		audio.call("stop_mic")
	match scene_id:
		&"scene_02_apt_night_desk":
			_v10_unlock_scene(&"scene_06_rainy_balcony_pothos")
			_v10_unlock_scene(&"scene_08_midnight_kitchen_corner")
		&"scene_03_hallway_outage_awning":
			_v10_unlock_scene(&"scene_07_alley_parcel_bench")
		&"scene_05_morning_open_window":
			_v10_unlock_scene(&"scene_09_keepsake_desk_workbench")
	if not enter_v10_free_roam(scene_id):
		_story_runtime().call("advance_beat")


func _on_v10_finale_stay_here_observer() -> void:
	enter_v10_free_roam(FINALE_STAGE_ID)
	if _v10_afterglow_started or _v10_skip_mainline_cmdline:
		return
	var sr: Node = _story_runtime()
	if sr != null and sr.has_method("is_v10_mainline_bridge_enabled") and not bool(sr.call("is_v10_mainline_bridge_enabled")):
		return
	_v10_afterglow_started = true
	_start_v10_afterglow_easter_egg.call_deferred()


func _handle_v10_free_roam_input(event: InputEvent) -> bool:
	if _v10_guidance_overlay == null:
		return false
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if _v10_guidance_overlay.has_method("find_hotspot_at_screen_pos"):
			var hit_id: StringName = _v10_guidance_overlay.call("find_hotspot_at_screen_pos", mm.position)
			if hit_id != _v10_hovered_hotspot_id:
				_v10_hovered_hotspot_id = hit_id
				if _v10_guidance_overlay.has_method("set_hovered_hotspot"):
					_v10_guidance_overlay.call("set_hovered_hotspot", hit_id)
				if hit_id != &"" and _v10_free_roam_director != null and _v10_free_roam_director.has_method("preview_hotspot_hover"):
					var preview: Dictionary = _v10_free_roam_director.call("preview_hotspot_hover", hit_id)
					var whisper_txt: String = String(preview.get("whisper", "")).strip_edges()
					if not whisper_txt.is_empty() and _v10_guidance_overlay.has_method("show_whisper_at"):
						var anchor: Vector2 = _v10_hotspot_anchor_norm(preview)
						_v10_guidance_overlay.call("show_whisper_at", whisper_txt, anchor, hit_id)
				elif hit_id == &"" and _v10_guidance_overlay.has_method("clear_whisper"):
					_v10_guidance_overlay.call("clear_whisper", _is_reduced_motion())
		return false
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if _v10_guidance_overlay.has_method("find_hotspot_at_screen_pos"):
				var clicked_id: StringName = _v10_guidance_overlay.call("find_hotspot_at_screen_pos", mb.position)
				if clicked_id != &"" and _v10_free_roam_director != null and _v10_free_roam_director.has_method("inspect_hotspot"):
					_v10_free_roam_director.call("inspect_hotspot", clicked_id, true)
					return true
	return false


func _on_v10_hotspot_inspected(_scene_id: StringName, hotspot_id: StringName, tier: int, payload: Dictionary) -> void:
	if _v10_guidance_overlay != null and _v10_guidance_overlay.has_method("mark_hotspot_inspected"):
		_v10_guidance_overlay.call("mark_hotspot_inspected", hotspot_id, tier)
		if tier == 1:
			_v10_guidance_overlay.call("show_guidance_whisper_for_state", "post_inspect", "", _is_reduced_motion())
	if _v10_camera_rig != null and _v10_camera_rig.has_method("focus_on_hotspot") and not payload.is_empty():
		_v10_camera_rig.call("focus_on_hotspot", payload, _is_reduced_motion())
	if _v10_gesture_ribbon != null and _v10_gesture_ribbon.has_method("record_tap_gesture"):
		_v10_gesture_ribbon.call("record_tap_gesture", _v10_hotspot_anchor_norm(payload), &"free_roam", hotspot_id)


func _on_v10_roam_whisper_requested(text: String, inner_thought: String, _source_id: StringName, duration_sec: float) -> void:
	var reduced: bool = _is_reduced_motion()
	if _subtitle_bar != null and not text.strip_edges().is_empty():
		_subtitle_bar.show_line(text.strip_edges(), "", reduced)
	if _v10_rich_dialogue != null and not inner_thought.strip_edges().is_empty() and _v10_rich_dialogue.has_method("show_thought"):
		_v10_rich_dialogue.call("show_thought", inner_thought.strip_edges(), maxf(duration_sec, 3.0), reduced, not _v10_family_boundary_locked)


func _on_v10_drawer_requested(drawer_id: StringName, context: Dictionary) -> void:
	if not open_v10_drawer(drawer_id, context):
		_v10_free_roam_director.call("close_drawer")


func _on_v10_advance_ready_changed(_scene_id: StringName, is_ready: bool, _inspected_count: int, _min_inspected: int) -> void:
	if _v10_corner_tray != null and _v10_corner_tray.has_method("set_advance_ready"):
		_v10_corner_tray.call("set_advance_ready", is_ready)
	if _v10_guidance_overlay != null and _v10_guidance_overlay.has_method("set_advance_ready"):
		_v10_guidance_overlay.call("set_advance_ready", is_ready)


func _on_v10_director_advance_requested(_scene_id: StringName, _summary: Dictionary) -> void:
	exit_v10_free_roam(true)


func _on_v10_doorway_advance_requested() -> void:
	open_v10_drawer(&"continue")


func _on_v10_tray_action_requested(action_id: StringName) -> void:
	open_v10_drawer(action_id, {})


func _on_v10_phone_closed(_reason: StringName) -> void:
	_v10_handle_drawer_closed(&"phone")


func _on_v10_phone_unread_changed(total_unread: int) -> void:
	if _v10_corner_tray != null and _v10_corner_tray.has_method("set_phone_unread_count"):
		_v10_corner_tray.call("set_phone_unread_count", total_unread)


func _on_v10_phone_voice_note_clicked(_ogg_path: String, transcript: String, _duration: float) -> void:
	if _subtitle_bar != null and not transcript.strip_edges().is_empty():
		_subtitle_bar.show_line(transcript.strip_edges(), "", _is_reduced_motion())


func _on_v10_radio_closed() -> void:
	_v10_handle_drawer_closed(&"radio")


func _on_v10_radio_playback_toggled(playing: bool) -> void:
	if _v10_corner_tray != null and _v10_corner_tray.has_method("set_radio_playing"):
		_v10_corner_tray.call("set_radio_playing", playing)
	if not playing and _v10_rich_dialogue != null and _v10_rich_dialogue.has_method("clear_radio_whisper"):
		_v10_rich_dialogue.call("clear_radio_whisper", _is_reduced_motion())


func _on_v10_radio_segment_requested(_ogg_path: String, caption: String, station_id: String) -> void:
	if _v10_rich_dialogue != null and not caption.strip_edges().is_empty() and _v10_rich_dialogue.has_method("show_radio_whisper"):
		var station_label: String = station_id
		if _v10_radio_panel != null and _v10_radio_panel.has_method("get_current_station_name"):
			var nm: String = String(_v10_radio_panel.call("get_current_station_name")).strip_edges()
			if not nm.is_empty():
				station_label = nm
		_v10_rich_dialogue.call("show_radio_whisper", caption.strip_edges(), station_label, 5.5, _is_reduced_motion(), not _v10_family_boundary_locked)


func _on_v10_workbench_closed() -> void:
	_v10_handle_drawer_closed(&"workbench_3d")


func _on_v10_wax_seal_completed(_model_id: String, inscription: String) -> void:
	_play_ui_sfx(&"sfx_paper_rustle")
	if _v10_epilogue_composer != null and _v10_epilogue_composer.has_method("mark_sealed"):
		_v10_epilogue_composer.call("mark_sealed", true)
	if not inscription.strip_edges().is_empty() and _v10_rich_dialogue != null and _v10_rich_dialogue.has_method("show_thought"):
		_v10_rich_dialogue.call("show_thought", inscription.strip_edges(), 4.5, _is_reduced_motion(), not _v10_family_boundary_locked)


func _on_v10_map_closed() -> void:
	_v10_handle_drawer_closed(&"map")


func _on_v10_scene_hop_requested(target_scene_id: StringName) -> void:
	close_all_v10_drawers(true)
	if target_scene_id == &"":
		return
	var reduced: bool = _is_reduced_motion()
	if _stage != null:
		var states: Dictionary[StringName, StringName] = _extract_stage_prop_states(_get_ledger_snapshot(), target_scene_id)
		_stage.transition_to(target_scene_id, states, reduced)
	if _v10_audio_bridge != null and _v10_is_extra_stage(target_scene_id) and _v10_audio_bridge.has_method("set_scene_ambience"):
		_v10_audio_bridge.call("set_scene_ambience", target_scene_id)
	enter_v10_free_roam(target_scene_id)


func _on_v10_epilogue_closed() -> void:
	_v10_handle_drawer_closed(&"epilogue")


func _on_v10_epilogue_seal_requested(payload: Dictionary) -> void:
	_v10_pending_epilogue_wax_phrase = String(payload.get("closing_phrase", "")).strip_edges()
	open_v10_drawer(&"wax_seal", {
		"model_id": "heart_wax_seal_3d",
		"wax_seal_mode": true,
		"inscription": _v10_pending_epilogue_wax_phrase,
	})


func _on_v10_epilogue_card_exported(output_path: String, _payload: Dictionary) -> void:
	keepsake_card_exported.emit(output_path, OK)


func _on_v10_ambient_whisper_requested(whisper_text: String, duration_sec: float, _category: StringName) -> void:
	if _v10_rich_dialogue != null and not whisper_text.strip_edges().is_empty() and _v10_rich_dialogue.has_method("show_thought"):
		_v10_rich_dialogue.call("show_thought", whisper_text.strip_edges(), maxf(duration_sec, 3.0), _is_reduced_motion(), not _v10_family_boundary_locked)


func _on_v10_ambient_wechat_pinged(_thread_id: StringName, _whisper_text: String) -> void:
	if _v10_corner_tray != null and _v10_corner_tray.has_method("notify_phone_message"):
		_v10_corner_tray.call("notify_phone_message", not _v10_family_boundary_locked)


func _v10_handle_drawer_closed(drawer_id: StringName) -> void:
	# A drawer can finish its close animation after the host has replaced it.
	if _v10_active_drawer != drawer_id:
		return
	_v10_active_drawer = &""
	_v10_sync_modal_suppression(false, drawer_id)
	if drawer_id != &"":
		if _v10_free_roam_director != null and _v10_free_roam_director.has_method("close_drawer"):
			_v10_free_roam_director.call("close_drawer")
		v10_drawer_state_changed.emit(drawer_id, false)


func _v10_sync_modal_suppression(modal_open: bool, modal_id: StringName) -> void:
	var reduced: bool = _is_reduced_motion()
	if _v10_corner_tray != null and _v10_corner_tray.has_method("set_modal_active"):
		_v10_corner_tray.call("set_modal_active", modal_open, reduced)
	if _v10_rich_dialogue != null and _v10_rich_dialogue.has_method("set_modal_suppressed"):
		_v10_rich_dialogue.call("set_modal_suppressed", modal_open, reduced)
	if _v10_ambient_events != null:
		if modal_open and _v10_ambient_events.has_method("push_modal"):
			_v10_ambient_events.call("push_modal", modal_id)
		elif not modal_open and _v10_ambient_events.has_method("clear_modals"):
			_v10_ambient_events.call("clear_modals")
	var allow_stage: bool = not modal_open and not _is_in_title() and not _is_in_finale()
	if _pause_menu != null and _pause_menu.is_menu_open():
		allow_stage = false
	if _journal != null and _journal.is_journal_open():
		allow_stage = false
	if _stage != null:
		_stage.set_interaction_enabled(allow_stage)
	if _prop_controller != null:
		_prop_controller.set_enabled(allow_stage and not _v10_in_free_roam)


func _v10_fetch_free_roam_scene(stage_id: StringName) -> Dictionary:
	if not (_v10_content_registry is Object) or not _v10_content_registry.has_method("get_free_roam_scene"):
		return {}
	var scene_data: Dictionary = _v10_content_registry.call("get_free_roam_scene", String(stage_id))
	if not V10_STORY_FOCUS_HOTSPOTS.has(stage_id) or scene_data.is_empty():
		return scene_data
	var focus_ids: PackedStringArray = V10_STORY_FOCUS_HOTSPOTS[stage_id]
	var hotspots: Array = scene_data["hotspots"]
	scene_data["hotspots"] = hotspots.filter(func(hotspot: Dictionary) -> bool:
		return focus_ids.has(String(hotspot["hotspot_id"]))
	)
	scene_data["advance_doorway"] = {"label": "继续剧情", "min_inspected": 0}
	return scene_data


func _v10_sync_route_context_and_callbacks() -> void:
	var runtime: Node = _story_runtime()
	if _v10_free_roam_director == null or runtime == null:
		return
	var route_id: StringName = runtime.call("active_route")
	var event: SceneEventDef = runtime.call("current_event")
	var act_idx: int = 0
	if event != null and not String(event.event_id).begins_with("P0_"):
		act_idx = int(event.pillar) + 1
	_v10_free_roam_director.call("set_route_context", route_id, act_idx)
	_v10_free_roam_director.call("set_route_callbacks", runtime.call("get_v10_route_callbacks"))


func _v10_unlock_scene(stage_id: StringName) -> void:
	if stage_id == &"":
		return
	if not _v10_unlocked_scenes.has(stage_id):
		_v10_unlocked_scenes.append(stage_id)
	if _v10_scene_map_drawer != null and _v10_scene_map_drawer.has_method("unlock_scene"):
		_v10_scene_map_drawer.call("unlock_scene", stage_id, true)


func _v10_is_extra_stage(stage_id: StringName) -> bool:
	var s: String = String(stage_id)
	for pref: String in V10_EXTRA_STAGE_PREFIXES:
		if s.begins_with(pref):
			return true
	return false


func _v10_hotspot_anchor_norm(payload: Dictionary) -> Vector2:
	var anchor_var: Variant = payload.get("anchor_norm", payload.get("anchor", Vector2(0.5, 0.5)))
	if anchor_var is Vector2:
		return anchor_var as Vector2
	if anchor_var is Array and (anchor_var as Array).size() >= 2:
		var arr: Array = anchor_var as Array
		return Vector2(float(arr[0]), float(arr[1]))
	if anchor_var is Dictionary:
		var ad: Dictionary = anchor_var as Dictionary
		return Vector2(float(ad.get("x", 0.5)), float(ad.get("y", 0.5)))
	return Vector2(0.5, 0.5)
