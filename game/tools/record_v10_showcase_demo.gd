# res://tools/record_v10_showcase_demo.gd
# Deterministic Godot 4.8 Movie Maker v10.0 Director's Cut showcase driver for 《给明天留一份》.
# Boots REAL res://scenes/main.tscn and drives a curated ~120-second emotional cinema slice
# at fixed 30 FPS (1280x720) for --write-movie capture on hardware RTX 3070 Vulkan:
#   00.0s - 05.0s  Act 0: Title Screen (scene_00_title_warm_window)
#   05.0s - 17.5s  Act 1: Prologue Rain Commute & Live Condensation Wipe (scene_01)
#   17.5s - 35.0s  Act 2: Autonomous Free-Roam Exploration (golden breath dots, hover whispers, tray)
#   35.0s - 52.5s  Act 3: Interactive WeChat Multi-Turn Phone Drawer (real voice + replies + 先不回)
#   52.5s - 70.0s  Act 4: Late-Night Vintage FM Radio Tuner (FM 98.2 Cantonese & FM 93.4 Stories)
#   70.0s - 87.5s  Act 5: New v10 Chinese Realism Spaces (scene_06..scene_09)
#   87.5s - 103.5s Act 6: Real-Time 3D Blender GLB Keepsake Workbench (4 hero 3D keepsakes)
#   103.5s - 121.0s Act 7: Golden Gesture Memory Ribbon + 3D Wax Seal Ritual + Keepsake Finale Exits
extends SceneTree

const MAIN_SCENE_PATH: String = "res://scenes/main.tscn"
const FONT_PATH: String = "res://assets/fonts/lxgw_wenkai.ttf"
const TARGET_WIDTH: int = 1280
const TARGET_HEIGHT: int = 720
const DEFAULT_FPS: int = 30
const DEFAULT_CAST_SEED: int = 104729

const SCRIPT_FREE_ROAM_DIRECTOR: String = "res://scripts/v10/free_roam_director.gd"
const SCRIPT_FREE_ROAM_TRAY: String = "res://scripts/v10/free_roam_corner_tray.gd"
const SCRIPT_GESTURE_RIBBON: String = "res://scripts/v10/gesture_memory_ribbon.gd"

const DATA_EXPLORE_02: String = "res://data/v10/explore/scene_02_free_roam.json"
const DATA_EXPLORE_06: String = "res://data/v10/explore/scene_06_free_roam.json"
const DATA_EXPLORE_07: String = "res://data/v10/explore/scene_07_free_roam.json"
const DATA_EXPLORE_08: String = "res://data/v10/explore/scene_08_free_roam.json"
const DATA_EXPLORE_09: String = "res://data/v10/explore/scene_09_free_roam.json"
const DATA_PHONE_NEIGHBORS: String = "res://data/v10/phone/wechat_neighbors_community.json"
const DATA_RADIO_CANTONESE: String = "res://data/v10/radio/channel_02_cantonese_old_street.json"
const DATA_RADIO_STORIES: String = "res://data/v10/radio/channel_01_late_night_stories.json"

const STAGE_BALCONY_POTHOS: StringName = &"scene_06_rainy_balcony_pothos"
const STAGE_ALLEY_PARCEL: StringName = &"scene_07_alley_parcel_bench"
const STAGE_MIDNIGHT_KITCHEN: StringName = &"scene_08_midnight_kitchen_corner"
const STAGE_KEEPSAKE_WORKBENCH: StringName = &"scene_09_keepsake_desk_workbench"

const GLB_NOODLE_BOWL: String = "res://assets/models/v10/noodle_bowl_3d.glb"
const GLB_FLORAL_THERMOS: String = "res://assets/models/v10/floral_thermos_3d.glb"
const GLB_TANGERINE_PEELED: String = "res://assets/models/v10/tangerine_peeled_3d.glb"
const GLB_HEART_WAX_SEAL: String = "res://assets/models/v10/heart_wax_seal_3d.glb"
const GLB_WOODEN_TRAY: String = "res://assets/models/v10/keepsake_wooden_tray_3d.glb"

const VOICE_P0_CLERK_HEAT: String = "res://assets/audio/voices/lines/p0_clerk_heat.ogg"
const VOICE_P0_CLERK_HOT: String = "res://assets/audio/voices/lines/p0_clerk_hot.ogg"
const VOICE_A1_RADIO_HOST: String = "res://assets/audio/voices/lines/a1_night_radio_host.ogg"
const VOICE_A2_CHEN_GARLIC: String = "res://assets/audio/voices/lines/a2_chen_garlic.ogg"
const VOICE_A2_ZHOU_BALCONY: String = "res://assets/audio/voices/lines/a2_zhou_balcony.ogg"
const VOICE_A2_XIAOGU_STAIR: String = "res://assets/audio/voices/lines/a2_xiaogu_stair.ogg"
const VOICE_A2_CANTONESE_UNCLE: String = "res://assets/audio/voices/lines/a2_cantonese_uncle.ogg"
const VOICE_A3_CHEN: String = "res://assets/audio/voices/lines/a3_vo_chen.ogg"
const VOICE_A3_ZHEN: String = "res://assets/audio/voices/lines/a3_vo_zhen.ogg"
const VOICE_A3_CANTONESE_AUNTIE: String = "res://assets/audio/voices/lines/a3_vo_cantonese_auntie.ogg"
const VOICE_BED_YUE_MALE: String = "res://assets/audio/voices/beds/07_cantonese/yue_male_015.ogg"
const VOICE_BED_YUE_FEMALE: String = "res://assets/audio/voices/beds/07_cantonese/yue_female_007.ogg"
const VOICE_BED_YOUNG_MALE: String = "res://assets/audio/voices/beds/03_young_adult/young_male_056.ogg"
const VOICE_BED_ELDER_FEMALE: String = "res://assets/audio/voices/beds/06_elderly/elderly_female_005.ogg"

const COLOR_SLATE_CARD: Color = Color(0.110, 0.133, 0.165, 0.90)
const COLOR_WARM_BORDER: Color = Color(0.910, 0.729, 0.467, 0.42)
const COLOR_AMBER_GOLD: Color = Color(0.957, 0.745, 0.424, 1.0)
const COLOR_PARCHMENT: Color = Color(0.961, 0.933, 0.878, 1.0)
const COLOR_PAPER_CARD: Color = Color(0.953, 0.925, 0.875, 0.96)
const COLOR_INK_DARK: Color = Color(0.165, 0.145, 0.125, 1.0)
const COLOR_MUTED_LIGHT: Color = Color(0.765, 0.745, 0.706, 0.92)
const COLOR_WECHAT_GREEN: Color = Color(0.494, 0.737, 0.486, 0.96)
const COLOR_WAX_TERRACOTTA: Color = Color(0.643, 0.251, 0.196, 1.0)

var _fps: int = DEFAULT_FPS
var _manifest_path: String = ""
var _frame_cursor: int = 0
var _elapsed_visual_sec: float = 0.0

var _main_node: MainSceneController = null
var _stage: SceneStage25D = null
var _condensation_painter: CondensationPainter = null
var _title_ui: TitleScreen = null
var _subtitle_ui: MinimalSubtitleBar = null
var _choices_ui: ChoicePills = null
var _voice_ui: WeChatVoiceBar = null
var _journal_ui: WarmKeepsakeJournal = null
var _finale_ui: FinaleMontageView = null
var _pause_ui: QuietPauseMenu = null

var _v10_director: Node = null
var _v10_tray: Control = null
var _v10_ribbon: Control = null

var _dialogue_player: AudioStreamPlayer = null
var _diegetic_player: AudioStreamPlayer = null
var _radio_player: AudioStreamPlayer = null

var _font: Font = null
var _backdrop_layer: CanvasLayer = null
var _backdrop_rect: TextureRect = null
var _overlay_layer: CanvasLayer = null
var _overlay_root: Control = null

var _scene_badge_panel: PanelContainer = null
var _scene_badge_label: Label = null
var _whisper_panel: PanelContainer = null
var _whisper_label: Label = null

var _dots_root: Control = null
var _dot_entries: Array[Dictionary] = []
var _hover_cursor: Control = null
var _hover_label_panel: PanelContainer = null
var _hover_label: Label = null

var _phone_drawer: PanelContainer = null
var _phone_title_label: Label = null
var _phone_sub_label: Label = null
var _phone_messages_box: VBoxContainer = null
var _phone_typing_label: Label = null
var _phone_choices_row: HBoxContainer = null
var _phone_wave_bars: Array[ColorRect] = []
var _phone_wave_active: bool = false

var _radio_drawer: PanelContainer = null
var _radio_freq_label: Label = null
var _radio_station_label: Label = null
var _radio_caption_label: Label = null
var _radio_host_label: Label = null
var _radio_needle: ColorRect = null
var _radio_vu_bars: Array[ColorRect] = []
var _radio_playing_audio: bool = false

var _workbench_panel: PanelContainer = null
var _workbench_viewport: SubViewport = null
var _workbench_camera: Camera3D = null
var _workbench_turntable: Node3D = null
var _workbench_model_holder: Node3D = null
var _workbench_tray_holder: Node3D = null
var _workbench_title_label: Label = null
var _workbench_note_label: Label = null
var _workbench_pill_label: Label = null

var _wax_panel: PanelContainer = null
var _wax_viewport: SubViewport = null
var _wax_seal_holder: Node3D = null
var _wax_puddle_mesh: MeshInstance3D = null
var _wax_phrase_label: Label = null
var _wax_status_label: Label = null

var _fallback_ribbon_line: Line2D = null
var _recorded_wipe_points: Array[Vector2] = []
var _v10_features_active: Array[String] = []
var _glb_models_loaded: Array[String] = []
var _timeline_marks: Array[Dictionary] = []
var _errors: Array[String] = []


func _initialize() -> void:
	_parse_args()
	_configure_window()
	_mount_main_scene()
	call_deferred("_run_v10_showcase")


func _parse_args() -> void:
	var args: PackedStringArray = OS.get_cmdline_args()
	args.append_array(OS.get_cmdline_user_args())
	var idx: int = 0
	while idx < args.size():
		var arg: String = args[idx]
		if arg == "--fps" and idx + 1 < args.size():
			_fps = clampi(int(args[idx + 1]), 15, 60)
			idx += 1
		elif arg.begins_with("--fps="):
			_fps = clampi(int(arg.substr("--fps=".length())), 15, 60)
		elif arg == "--manifest" and idx + 1 < args.size():
			_manifest_path = args[idx + 1]
			idx += 1
		elif arg.begins_with("--manifest="):
			_manifest_path = arg.substr("--manifest=".length())
		idx += 1


func _configure_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_size(Vector2i(TARGET_WIDTH, TARGET_HEIGHT))
	root.size = Vector2i(TARGET_WIDTH, TARGET_HEIGHT)
	root.content_scale_size = Vector2i(TARGET_WIDTH, TARGET_HEIGHT)


func _mount_main_scene() -> void:
	var packed_res: Resource = ResourceLoader.load(MAIN_SCENE_PATH)
	if not (packed_res is PackedScene):
		_record_error("Failed to load res://scenes/main.tscn as PackedScene")
		return
	var instantiated: Node = (packed_res as PackedScene).instantiate()
	if not (instantiated is MainSceneController):
		_record_error("Root of res://scenes/main.tscn is not MainSceneController")
		if instantiated != null:
			instantiated.free()
		return
	_main_node = instantiated as MainSceneController
	root.add_child(_main_node)


func _run_v10_showcase() -> void:
	if _main_node == null:
		_finish_and_quit(1)
		return

	await _step_frames(2)

	if not _bind_scene_nodes():
		_cleanup_and_quit(1)
		return

	_load_showcase_font()
	_setup_showcase_audio_players()
	_configure_showcase_settings()
	_mount_optional_v10_modules()
	_build_v10_overlay_rig()

	var ledger: WarmthLedgerState = _create_showcase_ledger()

	await _play_act0_title()
	await _play_act1_prologue_commute_and_wipe()
	await _play_act2_autonomous_free_roam(ledger)
	await _play_act3_wechat_phone_drawer(ledger)
	await _play_act4_vintage_fm_radio(ledger)
	await _play_act5_new_v10_spaces(ledger)
	await _play_act6_3d_keepsake_workbench(ledger)
	await _play_act7_ribbon_wax_seal_and_finale(ledger)

	_cleanup_and_quit(0 if _errors.is_empty() else 1)


func _bind_scene_nodes() -> bool:
	_stage = _main_node.get_node_or_null("StageHost/SceneStage25D") as SceneStage25D
	_condensation_painter = _main_node.get_node_or_null("TactilePropController/CondensationPainter") as CondensationPainter
	_title_ui = _main_node.get_node_or_null("CinemaHUD/TitleScreen") as TitleScreen
	_subtitle_ui = _main_node.get_node_or_null("CinemaHUD/MinimalSubtitleBar") as MinimalSubtitleBar
	_choices_ui = _main_node.get_node_or_null("CinemaHUD/ChoicePills") as ChoicePills
	_voice_ui = _main_node.get_node_or_null("CinemaHUD/WeChatVoiceBar") as WeChatVoiceBar
	_journal_ui = _main_node.get_node_or_null("CinemaHUD/WarmKeepsakeJournal") as WarmKeepsakeJournal
	_finale_ui = _main_node.get_node_or_null("CinemaHUD/FinaleMontageView") as FinaleMontageView
	_pause_ui = _main_node.get_node_or_null("CinemaHUD/QuietPauseMenu") as QuietPauseMenu

	if _stage == null or _title_ui == null or _subtitle_ui == null or _choices_ui == null \
			or _voice_ui == null or _journal_ui == null or _finale_ui == null or _pause_ui == null:
		_record_error("Missing required MainSceneController child nodes")
		return false
	return true


func _load_showcase_font() -> void:
	if ResourceLoader.exists(FONT_PATH):
		var res: Resource = ResourceLoader.load(FONT_PATH)
		if res is Font:
			_font = res as Font


func _setup_showcase_audio_players() -> void:
	_dialogue_player = AudioStreamPlayer.new()
	_dialogue_player.name = "V10ShowcaseDialogueVoice"
	_dialogue_player.bus = AudioBusNames.VOICE_CLOSE
	_dialogue_player.volume_db = -1.2
	_main_node.add_child(_dialogue_player)

	_diegetic_player = AudioStreamPlayer.new()
	_diegetic_player.name = "V10ShowcaseDiegeticVoice"
	_diegetic_player.bus = AudioBusNames.VOICE_DIEGETIC
	_diegetic_player.volume_db = -2.4
	_main_node.add_child(_diegetic_player)

	_radio_player = AudioStreamPlayer.new()
	_radio_player.name = "V10ShowcaseRadioVoice"
	_radio_player.bus = AudioBusNames.VOICE_DIEGETIC
	_radio_player.volume_db = -1.8
	_main_node.add_child(_radio_player)


func _configure_showcase_settings() -> void:
	var settings_patch: Dictionary = {
		"font_scale": 1.0,
		"captions_enabled": true,
		"reduced_motion": false,
		"tap_replace_drag": false,
		"master_linear": 1.0,
		"music_linear": 0.72,
		"ambience_linear": 0.82,
		"voice_linear": 1.0,
		"sfx_linear": 0.90,
		"mic_enabled": false,
		"mic_forced_unavailable": true,
	}
	var app_settings: Node = _autoload("AppSettings")
	if app_settings != null and app_settings.has_method("apply_patch"):
		app_settings.call("apply_patch", settings_patch)

	var audio: Node = _autoload("AudioStage")
	if audio != null:
		if audio.has_method("apply_settings"):
			audio.call("apply_settings", settings_patch)
		if audio.has_method("set_force_mic_unavailable"):
			audio.call("set_force_mic_unavailable", true)
		if audio.has_method("stop_scene_voice_bed"):
			audio.call("stop_scene_voice_bed")

	_stage.apply_settings(settings_patch)
	_title_ui.apply_settings(settings_patch)
	_subtitle_ui.apply_settings(settings_patch)
	_choices_ui.apply_settings(settings_patch)
	_voice_ui.apply_settings(settings_patch)
	_journal_ui.apply_settings(settings_patch)
	_finale_ui.apply_settings(settings_patch)
	_pause_ui.apply_settings(settings_patch)
	_pause_ui.set_corner_icon_visible(false)


func _mount_optional_v10_modules() -> void:
	var hud: Node = _main_node.get_node_or_null("CinemaHUD")

	_v10_director = _main_node.get_node_or_null("FreeRoamDirector")
	if _v10_director == null:
		_v10_director = _instantiate_script_node(SCRIPT_FREE_ROAM_DIRECTOR, "V10FreeRoamDirector", _main_node)
	if _v10_director != null:
		_v10_features_active.append("FreeRoamDirector")

	var existing_tray: Node = hud.get_node_or_null("FreeRoamCornerTray") if hud != null else null
	if existing_tray is Control:
		_v10_tray = existing_tray as Control
	elif hud != null:
		var spawned_tray: Node = _instantiate_script_node(SCRIPT_FREE_ROAM_TRAY, "V10FreeRoamCornerTray", hud)
		if spawned_tray is Control:
			_v10_tray = spawned_tray as Control
	if _v10_tray != null:
		_v10_features_active.append("FreeRoamCornerTray")
		if _v10_tray.has_method("hide_tray"):
			_v10_tray.call("hide_tray", true)

	var existing_ribbon: Node = hud.get_node_or_null("GestureMemoryRibbon") if hud != null else null
	if existing_ribbon is Control:
		_v10_ribbon = existing_ribbon as Control
	elif hud != null:
		var spawned_ribbon: Node = _instantiate_script_node(SCRIPT_GESTURE_RIBBON, "V10GestureMemoryRibbon", hud)
		if spawned_ribbon is Control:
			_v10_ribbon = spawned_ribbon as Control
	if _v10_ribbon != null:
		_v10_features_active.append("GestureMemoryRibbon")
		if _v10_ribbon.has_method("stop_morning_replay"):
			_v10_ribbon.call("stop_morning_replay", true)


func _instantiate_script_node(script_path: String, node_name: String, parent_node: Node) -> Node:
	if not ResourceLoader.exists(script_path):
		return null
	var res: Resource = ResourceLoader.load(script_path)
	if not (res is GDScript):
		return null
	var gd_script: GDScript = res as GDScript
	var instance: Variant = gd_script.new()
	if not (instance is Node):
		return null
	var node: Node = instance as Node
	node.name = node_name
	parent_node.add_child(node)
	return node


func _play_act0_title() -> void:
	_mark("act0_title_warm_window")
	_reset_all_overlays(true)
	_stage.load_stage(SceneStage25D.STAGE_TITLE, {}, int(NarrativeTypes.LightingMood.WARM_LAMP))
	_set_ambience(&"amb_rain_night", 0)
	_title_ui.render(false, "给明天留一份", "进入", "继续", "Save Some for Tomorrow")
	_title_ui.show_screen(false, false)
	await _hold_sec(3.8, Vector2(-0.18, -0.05), Vector2(0.18, 0.05))
	_play_ui_sfx(&"sfx_paper_rustle")
	_title_ui.hide_screen(false)
	await _hold_sec(1.2, Vector2(0.18, 0.05), Vector2(0.0, 0.0))


func _play_act1_prologue_commute_and_wipe() -> void:
	_mark("act1_prologue_rain_commute")
	_reset_all_overlays(false)
	_pause_ui.set_corner_icon_visible(true)
	_stage.transition_to(SceneStage25D.STAGE_COMMUTE_STORE, {}, false, int(NarrativeTypes.LightingMood.RAIN_NIGHT))
	_set_ambience(&"amb_rain_night", 0)
	_show_scene_badge("序曲 · 雨夜末班车与便利店")
	await _hold_sec(1.0, Vector2(-0.22, 0.04), Vector2(-0.08, 0.02))

	_stage.set_camera_cue(&"cam_window", false)
	_subtitle_ui.show_line("下一站，巷口。", "", false)
	await _hold_sec(1.4, Vector2(-0.08, 0.02), Vector2(0.14, -0.04))

	_choices_ui.present_items(
		[&"P0_1_04_SIT", &"P0_1_04_STAND", &"P0_1_04_BAG"],
		["垫纸坐下", "站到门边", "挪开菜袋"],
		false
	)
	_choices_ui.focus_first_pill()
	await _hold_sec(1.3, Vector2(0.14, -0.04), Vector2(0.20, 0.0))
	_play_ui_sfx(&"sfx_paper_rustle")
	_choices_ui.dismiss(false)
	_stage.set_camera_cue(&"cam_seat_settle", false)
	await _hold_sec(0.5, Vector2(0.20, 0.0), Vector2(0.05, 0.0))

	_mark("act1_condensation_wipe")
	_subtitle_ui.clear(false)
	_stage.apply_stage_cue(&"cue_mood_store")
	_stage.set_camera_cue(&"cam_wide", false)

	if _condensation_painter != null:
		_condensation_painter.reset_fog(true)
		_stage.set_condensation_wipe_mask(_condensation_painter.get_texture())

	await _animate_condensation_wipe(2.3)
	_stage.set_prop_state(&"prop_fog_glass", &"cleared")

	_play_dialogue_clip(VOICE_P0_CLERK_HEAT, false)
	_subtitle_ui.show_line("饭团要加热吗", "店员", false)
	await _hold_sec(1.4, Vector2(-0.10, -0.03), Vector2(0.06, 0.02))

	_choices_ui.present_items(
		[&"P0_2_03_HEAT", &"P0_2_03_COLD", &"P0_2_03_DRINK"],
		["加热再吃", "拿冷的走", "多带热饮"],
		false
	)
	_choices_ui.focus_first_pill()
	await _hold_sec(1.4, Vector2(0.06, 0.02), Vector2(0.14, 0.03))

	_play_ui_sfx(&"sfx_paper_rustle")
	_choices_ui.dismiss(false)
	_stage.set_prop_state(&"prop_riceball", &"hot")
	_play_sfx(&"sfx_ceramic_tap")
	_play_dialogue_clip(VOICE_P0_CLERK_HOT, false)
	_subtitle_ui.show_line("好了，小心烫。", "店员", false)
	await _hold_sec(2.4, Vector2(0.14, 0.03), Vector2(0.0, -0.02))

	_subtitle_ui.clear(false)
	await _hold_sec(0.8, Vector2(0.0, -0.02), Vector2(0.0, 0.0))


func _play_act2_autonomous_free_roam(ledger: WarmthLedgerState) -> void:
	_mark("act2_autonomous_free_roam")
	_stage.transition_to(
		SceneStage25D.STAGE_NIGHT_DESK,
		{&"prop_desk_lamp": &"low", &"prop_phone": &"idle"},
		false,
		int(NarrativeTypes.LightingMood.RAIN_NIGHT)
	)
	_set_ambience(&"amb_rain_night", 1)
	_show_scene_badge("自主探索 · 23:47 暖黄书桌")

	var explore_data: Dictionary = _load_json_dict(DATA_EXPLORE_02)
	if _v10_director != null and not explore_data.is_empty():
		if _v10_director.has_method("register_scene"):
			_v10_director.call("register_scene", explore_data)
		if _v10_director.has_method("enter_free_roam"):
			_v10_director.call("enter_free_roam", SceneStage25D.STAGE_NIGHT_DESK, explore_data)

	await _hold_sec(1.0, Vector2(-0.14, 0.04), Vector2(-0.04, 0.02))

	_play_sfx(&"sfx_lamp_click")
	_stage.set_prop_state(&"prop_desk_lamp", &"high")
	_stage.apply_stage_cue(&"cue_mood_lamp")
	_stage.set_camera_cue(&"cam_desk", false)

	_show_whisper(String(explore_data.get("entry_whisper", "外头还在下，屋里刚亮起一盏灯。")))
	_show_corner_tray_state(true, 2, false, false)

	var hotspots: Array[Dictionary] = _extract_hotspot_array(explore_data, 5)
	_spawn_golden_breath_dots(hotspots)
	await _hold_sec(2.0, Vector2(-0.04, 0.02), Vector2(0.06, -0.02))

	var lamp_pos: Vector2 = _find_hotspot_norm(hotspots, "hs_desk_lamp", Vector2(0.78, 0.53))
	await _glide_hover_to(lamp_pos, "暖黄台灯 · 灯罩边有点温热", 1.2)
	if _v10_director != null and _v10_director.has_method("inspect_hotspot"):
		_v10_director.call("inspect_hotspot", &"hs_desk_lamp", false)
	_play_sfx(&"sfx_lamp_click")
	_mark_dot_explored("hs_desk_lamp")
	_show_whisper("顶灯太白了，还是只开这盏舒服。")
	_subtitle_ui.show_line("2700K的灯泡，刚亮透桌面。", "", false)
	await _hold_sec(2.8, Vector2(0.06, -0.02), Vector2(0.14, 0.02))

	var bowl_pos: Vector2 = _find_hotspot_norm(hotspots, "hs_noodle_bowl", Vector2(0.47, 0.58))
	await _glide_hover_to(bowl_pos, "热汤面碗 · 白气还在往上冒", 1.3)
	if _v10_director != null and _v10_director.has_method("inspect_hotspot"):
		_v10_director.call("inspect_hotspot", &"hs_noodle_bowl", false)
	_play_sfx(&"sfx_ceramic_tap")
	_stage.set_prop_state(&"prop_noodle_bowl", &"hot")
	_stage.set_prop_state(&"prop_hot_cup", &"hot")
	_mark_dot_explored("hs_noodle_bowl")
	_show_whisper("楼下小馆打包的，汤底加了一勺猪油。")
	_subtitle_ui.show_line("面要坨了，先吃一口热的。", "", false)
	await _hold_sec(3.2, Vector2(0.14, 0.02), Vector2(-0.04, 0.03))

	var radio_pos: Vector2 = _find_hotspot_norm(hotspots, "hs_radio", Vector2(0.32, 0.52))
	await _glide_hover_to(radio_pos, "旧收音机 · 旋钮边有层薄灰", 1.2)
	_mark_dot_explored("hs_radio")
	_show_whisper("电池还有电，沙沙声很轻。")
	await _hold_sec(1.8, Vector2(-0.04, 0.03), Vector2(-0.10, -0.02))

	var phone_pos: Vector2 = _find_hotspot_norm(hotspots, "hs_phone", Vector2(0.64, 0.63))
	await _glide_hover_to(phone_pos, "扣着的手机 · 邻里有新语音", 1.2)
	_play_ui_sfx(&"sfx_paper_rustle")
	_subtitle_ui.clear(false)
	_hide_whisper()
	_clear_golden_breath_dots()
	_show_corner_tray_state(true, 2, false, true)

	_append_moment(
		ledger,
		&"mom_01_warm_bowl",
		&"A1_HOT_MEAL",
		NarrativeTypes.EmotionalPillar.SELF_LOVE,
		SceneStage25D.STAGE_NIGHT_DESK,
		&"prop_noodle_bowl",
		"周五夜里拧亮2700K台灯，先吃一口热汤面，把桌面留给自己。",
		&"anchor_night_radio_host"
	)
	await _hold_sec(1.8, Vector2(-0.10, -0.02), Vector2(0.0, 0.0))


func _play_act3_wechat_phone_drawer(ledger: WarmthLedgerState) -> void:
	_mark("act3_wechat_phone_drawer")
	_show_scene_badge("手机抽屉 · 微信多轮语音对话")
	if _v10_director != null and _v10_director.has_method("open_drawer"):
		_v10_director.call("open_drawer", &"phone", {"thread_id": "thread_chen_apo"})

	var phone_pack: Dictionary = _load_json_dict(DATA_PHONE_NEIGHBORS)
	var contact_name: String = "陈阿婆"
	var turn1_text: String = "楼下买菜顺手多拿了一头蒜。"
	var turn2_transcript: String = "帮我看看这袋蒜，坏了就扔。"
	var turn3_reply: String = "看着都挺干爽，没坏。"
	var threads_var: Variant = phone_pack.get("threads", [])
	if threads_var is Array and (threads_var as Array).size() > 0:
		var first_thread: Variant = (threads_var as Array)[0]
		if first_thread is Dictionary:
			var td: Dictionary = first_thread as Dictionary
			contact_name = String(td.get("contact_name", contact_name))
			var turns_var: Variant = td.get("turns", [])
			if turns_var is Array:
				var turns: Array = turns_var as Array
				if turns.size() >= 1 and turns[0] is Dictionary:
					turn1_text = String((turns[0] as Dictionary).get("text", turn1_text))
				if turns.size() >= 2 and turns[1] is Dictionary:
					turn2_transcript = String((turns[1] as Dictionary).get("transcript", turn2_transcript))
				if turns.size() >= 3 and turns[2] is Dictionary:
					turn3_reply = String((turns[2] as Dictionary).get("text", turn3_reply))

	_open_phone_drawer(contact_name, "老楼邻里 · 302")
	_add_phone_bubble(contact_name, turn1_text, false, false, 0.0)
	await _hold_sec(1.5, Vector2(0.0, 0.0), Vector2(-0.08, 0.02))

	_mark("act3_wechat_voice_note_1")
	_add_phone_bubble(contact_name, turn2_transcript, false, true, 3.6)
	_phone_wave_active = true
	_play_dialogue_clip(VOICE_A2_CHEN_GARLIC, false)
	_subtitle_ui.show_line(turn2_transcript, contact_name, false)
	await _hold_sec(3.8, Vector2(-0.08, 0.02), Vector2(0.04, -0.02))
	_phone_wave_active = false

	_set_phone_choices([turn3_reply, "先不回"], 0)
	await _hold_sec(1.6, Vector2(0.04, -0.02), Vector2(0.08, 0.0))
	_play_ui_sfx(&"sfx_paper_rustle")
	_clear_phone_choices()
	_add_phone_bubble("我", turn3_reply, true, false, 0.0)
	_subtitle_ui.clear(false)
	await _hold_sec(1.1, Vector2(0.08, 0.0), Vector2(0.02, 0.02))

	_set_phone_typing("陈阿婆正在输入…")
	await _hold_sec(1.3, Vector2(0.02, 0.02), Vector2(-0.04, 0.0))
	_set_phone_typing("")

	_mark("act3_wechat_voice_note_2")
	var turn4_transcript: String = "楼道灯我叫人看了，你慢慢走。"
	_add_phone_bubble(contact_name, turn4_transcript, false, true, 4.0)
	_phone_wave_active = true
	_play_dialogue_clip(VOICE_A3_CHEN, false)
	_subtitle_ui.show_line(turn4_transcript, contact_name, false)
	await _hold_sec(3.8, Vector2(-0.04, 0.0), Vector2(-0.10, -0.02))
	_phone_wave_active = false

	_mark("act3_wechat_equal_dignity_not_now")
	_set_phone_choices(["谢谢阿婆，我到了", "先不回"], 1)
	_show_whisper("不回也没关系，消息会安安静静停在这里。")
	await _hold_sec(2.4, Vector2(-0.10, -0.02), Vector2(0.0, 0.0))

	_play_ui_sfx(&"sfx_paper_rustle")
	_clear_phone_choices()
	_set_phone_typing("—— 刚才停在这里 · 扣下手机 ——")
	_subtitle_ui.clear(false)
	await _hold_sec(1.3, Vector2(0.0, 0.0), Vector2(0.06, 0.02))

	_close_phone_drawer()
	_hide_whisper()
	_stage.set_prop_state(&"prop_phone", &"face_down")
	if _v10_director != null and _v10_director.has_method("close_drawer"):
		_v10_director.call("close_drawer")
	_show_corner_tray_state(true, 0, false, true)

	_append_moment(
		ledger,
		&"mom_02_chen_wechat",
		&"A3_DUSK_RETURN",
		NarrativeTypes.EmotionalPillar.BEING_LOVED,
		SceneStage25D.STAGE_DUSK_KITCHEN,
		&"prop_thermos",
		"听完陈阿婆那条语音，点了先不回，外头的雨声刚好落下来。",
		&"anchor_chen_apo"
	)
	await _hold_sec(0.7, Vector2(0.06, 0.02), Vector2(0.0, 0.0))


func _play_act4_vintage_fm_radio(ledger: WarmthLedgerState) -> void:
	_mark("act4_vintage_fm_radio")
	_show_scene_badge("深夜收音机 · 粤语旧街与暖光台")
	if _v10_director != null and _v10_director.has_method("open_drawer"):
		_v10_director.call("open_drawer", &"radio", {"frequency": 98.2})
	_show_corner_tray_state(true, 0, true, true)

	var cantonese_data: Dictionary = _load_json_dict(DATA_RADIO_CANTONESE)
	var stories_data: Dictionary = _load_json_dict(DATA_RADIO_STORIES)

	_open_radio_drawer()
	_set_radio_display(88.6, "调频中…", "细微沙沙声扫过夜空", "")
	await _hold_sec(0.7, Vector2(0.0, 0.0), Vector2(-0.08, 0.01))

	_mark("act4_radio_fm98_2_cantonese")
	_play_ui_sfx(&"sfx_lamp_click")
	await _animate_radio_dial(88.6, 98.2, 1.3)

	var yue_seg0: Dictionary = _extract_radio_segment(cantonese_data, 0)
	var yue_seg1: Dictionary = _extract_radio_segment(cantonese_data, 1)
	var yue_host: String = String(yue_seg0.get("host_intro", "雨打骑楼，听位街坊讲旧花盆。"))
	var yue_cap0: String = String(yue_seg0.get("display_caption", "佢已经走咗，冇得返生同我一齐种过㗎喇。"))
	var yue_cap1: String = String(yue_seg1.get("display_caption", "得你未试过我手势，今晚一定要试啊。"))

	_set_radio_display(98.2, "FM 98.2 粤语旧街夜话", yue_host, yue_cap0)
	_radio_playing_audio = true
	var yue_clip_1: String = _resolve_first_existing_audio([
		String(yue_seg0.get("target_ogg_path", "")),
		VOICE_A2_CANTONESE_UNCLE,
		VOICE_BED_YUE_MALE,
	])
	_play_radio_clip(yue_clip_1)
	_subtitle_ui.show_line(yue_cap0, "粤语旧街", false)
	await _hold_sec(3.9, Vector2(-0.08, 0.01), Vector2(0.08, -0.02))

	_set_radio_display(98.2, "FM 98.2 粤语旧街夜话", String(yue_seg1.get("host_intro", "巷尾茶室仲亮灯，厨房留咗碗汤。")), yue_cap1)
	var yue_clip_2: String = _resolve_first_existing_audio([
		String(yue_seg1.get("target_ogg_path", "")),
		VOICE_A3_CANTONESE_AUNTIE,
		VOICE_BED_YUE_FEMALE,
	])
	_play_radio_clip(yue_clip_2)
	_subtitle_ui.show_line(yue_cap1, "旧街阿姐", false)
	await _hold_sec(3.6, Vector2(0.08, -0.02), Vector2(0.14, 0.02))

	_mark("act4_radio_fm93_4_late_night_stories")
	_play_ui_sfx(&"sfx_lamp_click")
	_radio_playing_audio = false
	_subtitle_ui.clear(false)
	await _animate_radio_dial(98.2, 93.4, 1.3)

	var story_seg0: Dictionary = _extract_radio_segment(stories_data, 0)
	var story_host: String = String(story_seg0.get("host_intro", "凌晨的雨声慢下来了，留一盏小灯给归人。"))
	var story_cap: String = "先把手烤暖，剩下的明天再说。"
	_set_radio_display(93.4, "FM 93.4 深夜暖光台", story_host, story_cap)
	_radio_playing_audio = true
	_play_radio_clip(VOICE_A1_RADIO_HOST)
	_subtitle_ui.show_line(story_cap, "深夜主播", false)
	await _hold_sec(3.3, Vector2(0.14, 0.02), Vector2(-0.06, -0.01))

	var caller_cap: String = String(story_seg0.get("display_caption", "每天带小女儿走路上学"))
	_set_radio_display(93.4, "FM 93.4 深夜暖光台", "听众来电 · 真实人声片段", caller_cap)
	var caller_clip: String = _resolve_first_existing_audio([
		String(story_seg0.get("target_ogg_path", "")),
		VOICE_BED_YOUNG_MALE,
		VOICE_BED_ELDER_FEMALE,
	])
	_play_radio_clip(caller_clip)
	_show_whisper("不同年纪的声音隔着电波，都在过普通的一天。")
	_subtitle_ui.show_line(caller_cap, "夜听来电", false)
	await _hold_sec(2.8, Vector2(-0.06, -0.01), Vector2(0.0, 0.0))

	_radio_playing_audio = false
	_stop_radio_clip()
	_close_radio_drawer()
	_subtitle_ui.clear(false)
	_hide_whisper()
	if _v10_director != null and _v10_director.has_method("close_drawer"):
		_v10_director.call("close_drawer")
	_show_corner_tray_state(false, 0, false, false)

	_append_moment(
		ledger,
		&"mom_03_night_radio",
		&"A2_OUTAGE_VOICE",
		NarrativeTypes.EmotionalPillar.UNDERSTAND_LOVE,
		SceneStage25D.STAGE_NIGHT_DESK,
		&"prop_radio",
		"在 FM 98.2 粤语旧街与 FM 93.4 暖光台之间，听见整座城慢慢睡下。",
		&"anchor_night_radio_host"
	)
	await _hold_sec(0.6, Vector2(0.0, 0.0), Vector2(0.0, 0.0))


func _play_act5_new_v10_spaces(ledger: WarmthLedgerState) -> void:
	_mark("act5_v10_spaces_showcase")

	_mark("act5_scene_06_rainy_balcony_pothos")
	var s06: Dictionary = _load_json_dict(DATA_EXPLORE_06)
	_transition_to_v10_space(
		STAGE_BALCONY_POTHOS,
		SceneStage25D.STAGE_TITLE,
		int(NarrativeTypes.LightingMood.RAIN_NIGHT)
	)
	_set_ambience(&"amb_rain_night", 1)
	_show_scene_badge("新空间 06 · " + String(s06.get("display_title", "雨后老阳台")))
	_spawn_golden_breath_dots(_extract_hotspot_array(s06, 4))
	_play_dialogue_clip(VOICE_A2_ZHOU_BALCONY, true)
	_show_whisper(String(s06.get("entry_whisper", "雨刚停，阳台地砖还留着一层水光。")))
	_subtitle_ui.show_line("淋过一场雨，绿萝比屋里那盆精神多了。", "", false)
	await _glide_hover_to(Vector2(0.16, 0.42), "垂盆绿萝 · 叶尖蓄着一粒水珠", 1.1)
	await _hold_sec(3.2, Vector2(-0.18, 0.04), Vector2(0.16, -0.03))
	_clear_golden_breath_dots()

	_mark("act5_scene_07_alley_parcel_bench")
	var s07: Dictionary = _load_json_dict(DATA_EXPLORE_07)
	_transition_to_v10_space(
		STAGE_ALLEY_PARCEL,
		SceneStage25D.STAGE_HALLWAY_AWNING,
		int(NarrativeTypes.LightingMood.WARM_LAMP)
	)
	_set_ambience(&"amb_room_warm", 1)
	_show_scene_badge("新空间 07 · " + String(s07.get("display_title", "巷口自提柜与长椅")))
	_spawn_golden_breath_dots(_extract_hotspot_array(s07, 4))
	_play_dialogue_clip(VOICE_A2_XIAOGU_STAIR, true)
	_show_whisper(String(s07.get("entry_whisper", "自提柜还亮着，风里有点面包味。")))
	_subtitle_ui.show_line("柜门缝里夹着半张圆珠笔写的取件码。", "", false)
	await _glide_hover_to(Vector2(0.25, 0.56), "取件纸条 · 墨水被潮气洇开", 1.1)
	await _hold_sec(3.2, Vector2(0.16, -0.03), Vector2(-0.14, 0.03))
	_clear_golden_breath_dots()

	_mark("act5_scene_08_midnight_kitchen_corner")
	var s08: Dictionary = _load_json_dict(DATA_EXPLORE_08)
	_transition_to_v10_space(
		STAGE_MIDNIGHT_KITCHEN,
		SceneStage25D.STAGE_DUSK_KITCHEN,
		int(NarrativeTypes.LightingMood.STEAM_DUSK)
	)
	_set_ambience(&"amb_room_warm", 2)
	_show_scene_badge("新空间 08 · " + String(s08.get("display_title", "深夜小厨房")))
	_spawn_golden_breath_dots(_extract_hotspot_array(s08, 4))
	_play_sfx(&"sfx_ceramic_tap")
	_play_dialogue_clip(VOICE_A3_ZHEN, true)
	_show_whisper(String(s08.get("entry_whisper", "水刚烧开，灶台还留着点热气。")))
	_subtitle_ui.show_line("白瓷杯沿浮着两片老姜，手心跟着暖了。", "", false)
	await _glide_hover_to(Vector2(0.58, 0.50), "电热水壶 · 壶嘴还冒着白气", 1.1)
	await _hold_sec(3.2, Vector2(-0.14, 0.03), Vector2(0.14, -0.02))
	_clear_golden_breath_dots()

	_mark("act5_scene_09_keepsake_desk_workbench")
	var s09: Dictionary = _load_json_dict(DATA_EXPLORE_09)
	_transition_to_v10_space(
		STAGE_KEEPSAKE_WORKBENCH,
		SceneStage25D.STAGE_NIGHT_DESK,
		int(NarrativeTypes.LightingMood.WARM_LAMP)
	)
	_show_scene_badge("新空间 09 · " + String(s09.get("display_title", "书桌工作台")))
	_spawn_golden_breath_dots(_extract_hotspot_array(s09, 4))
	_play_sfx(&"sfx_lamp_click")
	_show_whisper(String(s09.get("entry_whisper", "早上的太阳落到桌面，东西都还在。")))
	_subtitle_ui.show_line("胡桃木浅盘里，零碎放着这几天的旧物。", "", false)
	await _glide_hover_to(Vector2(0.76, 0.42), "木质纪念盘 · 进入 3D 检视工作台", 1.1)
	await _hold_sec(3.5, Vector2(0.14, -0.02), Vector2(0.0, 0.0))

	_clear_golden_breath_dots()
	_subtitle_ui.clear(false)
	_hide_whisper()
	_append_moment(
		ledger,
		&"mom_04_v10_spaces",
		&"A3_DUSK_RETURN",
		NarrativeTypes.EmotionalPillar.UNDERSTAND_LOVE,
		SceneStage25D.STAGE_DUSK_KITCHEN,
		&"prop_hot_cup",
		"从雨后阳台、巷口自提柜到深夜厨房，每个角落都留着生活的余温。",
		&"anchor_azhen"
	)


func _play_act6_3d_keepsake_workbench(ledger: WarmthLedgerState) -> void:
	_mark("act6_3d_keepsake_workbench")
	_show_scene_badge("3D 纪念物工作台 · 实时 Blender PBR 检视")
	_open_3d_workbench()
	_load_workbench_tray()

	var exhibits: Array[Dictionary] = [
		{
			"id": "noodle_bowl",
			"path": GLB_NOODLE_BOWL,
			"title": "热汤面碗 · Noodle Bowl 3D",
			"note": "周五 23:47，先吃一口热的，剩下的明天再说。",
			"subtitle": "瓷碗带着一点温热，青菜还浮在汤面。",
			"sfx": &"sfx_ceramic_tap",
			"orbit_start": -0.55,
			"orbit_end": 1.75,
			"cam_pitch": 0.42,
			"duration": 4.0,
		},
		{
			"id": "floral_thermos",
			"path": GLB_FLORAL_THERMOS,
			"title": "碎花保温桶 · Floral Thermos 3D",
			"note": "陈阿婆留下的老式保温桶，拎起来沉甸甸的。",
			"subtitle": "搪瓷碎花磨淡了一角，里头还留着热气。",
			"sfx": &"sfx_ceramic_tap",
			"orbit_start": -0.35,
			"orbit_end": 1.95,
			"cam_pitch": 0.34,
			"duration": 4.0,
		},
		{
			"id": "tangerine_peeled",
			"path": GLB_TANGERINE_PEELED,
			"title": "剥开的橘子 · Peeled Tangerine 3D",
			"note": "剥完一整颗橘子，特意给明天留一瓣。",
			"subtitle": "指尖沾着微甜橘皮香，灯光落在橘络上。",
			"sfx": &"sfx_paper_rustle",
			"orbit_start": -0.75,
			"orbit_end": 1.65,
			"cam_pitch": 0.48,
			"duration": 4.0,
		},
		{
			"id": "heart_wax_seal",
			"path": GLB_HEART_WAX_SEAL,
			"title": "哑光火漆印章 · Matte Wax Seal 3D",
			"note": "黄铜印头微凉，砖红色哑光封蜡正等着落印。",
			"subtitle": "把今天最轻的一句话，慢慢封进明天。",
			"sfx": &"sfx_lamp_click",
			"orbit_start": -0.45,
			"orbit_end": 2.15,
			"cam_pitch": 0.40,
			"duration": 4.0,
		},
	]

	for item: Dictionary in exhibits:
		_mark("act6_3d_glb_" + String(item["id"]))
		_play_sfx(item["sfx"] as StringName)
		_show_workbench_glb(
			String(item["path"]),
			String(item["title"]),
			String(item["note"])
		)
		_subtitle_ui.show_line(String(item["subtitle"]), "", false)
		await _orbit_workbench_camera(
			float(item["duration"]),
			float(item["orbit_start"]),
			float(item["orbit_end"]),
			float(item["cam_pitch"])
		)

	_close_3d_workbench()
	_subtitle_ui.clear(false)
	_append_moment(
		ledger,
		&"mom_05_3d_workbench",
		&"A4_FINALE_KEEPSAKE",
		NarrativeTypes.EmotionalPillar.LOVE_OTHERS,
		SceneStage25D.STAGE_MORNING_WINDOW,
		&"prop_fold_seal",
		"在工作台上把面碗、碎花保温桶、橘子与火漆印章一一翻看留存。",
		&"anchor_chen_apo"
	)


func _play_act7_ribbon_wax_seal_and_finale(ledger: WarmthLedgerState) -> void:
	_mark("act7_morning_golden_gesture_ribbon")
	_clear_v10_backdrop()
	_stage.transition_to(
		SceneStage25D.STAGE_MORNING_WINDOW,
		{&"prop_hot_cup": &"hot", &"prop_tangerine": &"peeled"},
		false,
		int(NarrativeTypes.LightingMood.MORNING_SUN)
	)
	_set_ambience(&"amb_morning_breeze", 2)
	_stage.apply_stage_cue(&"cue_sunbeam_open")
	_stage.set_camera_cue(&"cam_window", false)
	_show_scene_badge("Act IV · 清晨窗光与金色手势丝带")

	_start_golden_gesture_ribbon()
	_show_whisper("雨夜擦开水雾的那道弧线，在清晨日光里又浮了回来。")
	_subtitle_ui.show_line("雨停了。窗外亮起来了。", "", false)
	await _hold_sec(4.5, Vector2(-0.20, 0.05), Vector2(0.18, -0.04))

	_stop_golden_gesture_ribbon()
	_hide_whisper()
	_subtitle_ui.clear(false)

	_mark("act7_3d_wax_seal_ritual")
	_show_scene_badge("Act IV · 3D 哑光火漆封存仪式")
	_open_wax_seal_ritual("明天见。")
	await _animate_wax_seal_ritual(5.0)
	_close_wax_seal_ritual()

	_mark("act7_keepsake_finale_montage")
	_hide_scene_badge()
	_pause_ui.set_corner_icon_visible(false)

	var phrase_options: Array[String] = [
		"明天见。",
		"我还在。",
		"谢谢你。",
		"我收到了。",
		"先睡。",
	]
	_finale_ui.start_montage(ledger, "明天见。", phrase_options)

	var montage_frames: int = int(roundf(4.6 * float(_fps)))
	var extra_step_sec: float = 3.8 / float(_fps)
	for _frame_idx: int in range(montage_frames):
		if _finale_ui.is_montage_completed():
			break
		_finale_ui.advance_time(extra_step_sec)
		await _step_frames(1)

	if not _finale_ui.is_montage_completed():
		_finale_ui.skip_to_exits()

	_mark("act7_keepsake_equal_exits")
	_play_ui_sfx(&"sfx_paper_rustle")
	await _hold_sec(3.4, Vector2(0.12, -0.03), Vector2(-0.08, 0.02))


func _build_v10_overlay_rig() -> void:
	_backdrop_layer = CanvasLayer.new()
	_backdrop_layer.name = "V10SpaceBackdropLayer"
	_backdrop_layer.layer = 5
	_main_node.add_child(_backdrop_layer)

	_backdrop_rect = TextureRect.new()
	_backdrop_rect.name = "V10SpaceBackdropPlate"
	_backdrop_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop_rect.visible = false
	_backdrop_layer.add_child(_backdrop_rect)

	_overlay_layer = CanvasLayer.new()
	_overlay_layer.name = "V10ShowcaseOverlay"
	_overlay_layer.layer = 35
	_main_node.add_child(_overlay_layer)

	_overlay_root = Control.new()
	_overlay_root.name = "V10OverlayRoot"
	_overlay_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_layer.add_child(_overlay_root)

	_build_scene_badge_and_whisper()
	_build_free_roam_dot_layer()
	_build_phone_drawer()
	_build_radio_drawer()
	_build_3d_workbench_panel()
	_build_wax_seal_panel()
	_build_fallback_ribbon_line()


func _build_scene_badge_and_whisper() -> void:
	_scene_badge_panel = PanelContainer.new()
	_scene_badge_panel.position = Vector2(28.0, 22.0)
	_scene_badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene_badge_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_SLATE_CARD, COLOR_WARM_BORDER, 12, 14, 7))
	_scene_badge_panel.visible = false
	_overlay_root.add_child(_scene_badge_panel)

	_scene_badge_label = _make_label("", 15, COLOR_PARCHMENT)
	_scene_badge_panel.add_child(_scene_badge_label)

	_whisper_panel = PanelContainer.new()
	_whisper_panel.position = Vector2(240.0, 560.0)
	_whisper_panel.custom_minimum_size = Vector2(800.0, 36.0)
	_whisper_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_whisper_panel.add_theme_stylebox_override(
		"panel",
		_make_panel_style(Color(0.102, 0.125, 0.157, 0.62), Color(0.949, 0.745, 0.447, 0.22), 14, 18, 6)
	)
	_whisper_panel.visible = false
	_overlay_root.add_child(_whisper_panel)

	_whisper_label = _make_label("", 17, Color(0.961, 0.922, 0.847, 0.95))
	_whisper_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_whisper_panel.add_child(_whisper_label)


func _build_free_roam_dot_layer() -> void:
	_dots_root = Control.new()
	_dots_root.name = "GoldenBreathDots"
	_dots_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dots_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_root.add_child(_dots_root)

	_hover_cursor = Control.new()
	_hover_cursor.name = "DiegeticHoverReticle"
	_hover_cursor.custom_minimum_size = Vector2(28.0, 28.0)
	_hover_cursor.size = Vector2(28.0, 28.0)
	_hover_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_cursor.visible = false
	_overlay_root.add_child(_hover_cursor)

	var ring: Panel = Panel.new()
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring_style: StyleBoxFlat = StyleBoxFlat.new()
	ring_style.bg_color = Color(0.957, 0.745, 0.424, 0.16)
	ring_style.border_color = Color(0.976, 0.824, 0.545, 0.88)
	ring_style.set_border_width_all(2)
	ring_style.set_corner_radius_all(14)
	ring.add_theme_stylebox_override("panel", ring_style)
	_hover_cursor.add_child(ring)

	_hover_label_panel = PanelContainer.new()
	_hover_label_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_label_panel.add_theme_stylebox_override(
		"panel",
		_make_panel_style(Color(0.098, 0.122, 0.153, 0.84), Color(0.949, 0.745, 0.447, 0.45), 10, 12, 5)
	)
	_hover_label_panel.visible = false
	_overlay_root.add_child(_hover_label_panel)

	_hover_label = _make_label("", 15, COLOR_PARCHMENT)
	_hover_label_panel.add_child(_hover_label)


func _build_phone_drawer() -> void:
	_phone_drawer = PanelContainer.new()
	_phone_drawer.name = "V10PhoneDrawer"
	_phone_drawer.position = Vector2(818.0, 56.0)
	_phone_drawer.custom_minimum_size = Vector2(422.0, 520.0)
	_phone_drawer.size = Vector2(422.0, 520.0)
	_phone_drawer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phone_drawer.add_theme_stylebox_override(
		"panel",
		_make_panel_style(Color(0.114, 0.137, 0.169, 0.94), COLOR_WARM_BORDER, 20, 18, 16)
	)
	_phone_drawer.visible = false
	_overlay_root.add_child(_phone_drawer)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_phone_drawer.add_child(vbox)

	var header: VBoxContainer = VBoxContainer.new()
	header.add_theme_constant_override("separation", 2)
	vbox.add_child(header)

	_phone_title_label = _make_label("陈阿婆", 19, COLOR_PARCHMENT)
	header.add_child(_phone_title_label)
	_phone_sub_label = _make_label("老楼邻里 · 微信语音", 13, COLOR_MUTED_LIGHT)
	header.add_child(_phone_sub_label)

	var sep: ColorRect = ColorRect.new()
	sep.custom_minimum_size = Vector2(0.0, 1.0)
	sep.color = Color(0.910, 0.729, 0.467, 0.24)
	vbox.add_child(sep)

	_phone_messages_box = VBoxContainer.new()
	_phone_messages_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_phone_messages_box.add_theme_constant_override("separation", 9)
	vbox.add_child(_phone_messages_box)

	_phone_typing_label = _make_label("", 13, COLOR_AMBER_GOLD)
	_phone_typing_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_phone_typing_label)

	_phone_choices_row = HBoxContainer.new()
	_phone_choices_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_phone_choices_row.add_theme_constant_override("separation", 10)
	vbox.add_child(_phone_choices_row)


func _build_radio_drawer() -> void:
	_radio_drawer = PanelContainer.new()
	_radio_drawer.name = "V10VintageRadioDrawer"
	_radio_drawer.position = Vector2(46.0, 326.0)
	_radio_drawer.custom_minimum_size = Vector2(548.0, 214.0)
	_radio_drawer.size = Vector2(548.0, 214.0)
	_radio_drawer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radio_drawer.add_theme_stylebox_override(
		"panel",
		_make_panel_style(Color(0.169, 0.133, 0.106, 0.94), Color(0.847, 0.655, 0.369, 0.68), 16, 18, 14)
	)
	_radio_drawer.visible = false
	_overlay_root.add_child(_radio_drawer)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_radio_drawer.add_child(vbox)

	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 14)
	vbox.add_child(top_row)

	_radio_freq_label = _make_label("FM 98.2", 26, COLOR_AMBER_GOLD)
	top_row.add_child(_radio_freq_label)

	var meta_col: VBoxContainer = VBoxContainer.new()
	meta_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_col.add_theme_constant_override("separation", 2)
	top_row.add_child(meta_col)

	_radio_station_label = _make_label("粤语旧街夜话", 17, COLOR_PARCHMENT)
	meta_col.add_child(_radio_station_label)
	_radio_host_label = _make_label("复古电池调频收音机", 13, COLOR_MUTED_LIGHT)
	meta_col.add_child(_radio_host_label)

	var dial_panel: Panel = Panel.new()
	dial_panel.custom_minimum_size = Vector2(506.0, 34.0)
	dial_panel.add_theme_stylebox_override(
		"panel",
		_make_panel_style(Color(0.082, 0.071, 0.059, 0.96), Color(0.753, 0.569, 0.310, 0.42), 6, 4, 4)
	)
	vbox.add_child(dial_panel)

	var marks: PackedFloat32Array = PackedFloat32Array([88.6, 93.4, 98.2, 103.8])
	for mhz: float in marks:
		var norm_x: float = clampf((mhz - 88.0) / 20.0, 0.04, 0.96)
		var tick: ColorRect = ColorRect.new()
		tick.position = Vector2(norm_x * 498.0, 6.0)
		tick.size = Vector2(2.0, 22.0)
		tick.color = Color(0.945, 0.761, 0.459, 0.55)
		dial_panel.add_child(tick)

	_radio_needle = ColorRect.new()
	_radio_needle.position = Vector2(18.0, 3.0)
	_radio_needle.size = Vector2(4.0, 28.0)
	_radio_needle.color = Color(0.988, 0.561, 0.251, 1.0)
	dial_panel.add_child(_radio_needle)

	var vu_row: HBoxContainer = HBoxContainer.new()
	vu_row.custom_minimum_size = Vector2(0.0, 22.0)
	vu_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vu_row.add_theme_constant_override("separation", 5)
	vbox.add_child(vu_row)
	_radio_vu_bars.clear()
	for _idx: int in range(14):
		var bar: ColorRect = ColorRect.new()
		bar.custom_minimum_size = Vector2(10.0, 6.0)
		bar.size_flags_vertical = Control.SIZE_SHRINK_END
		bar.color = COLOR_AMBER_GOLD
		vu_row.add_child(bar)
		_radio_vu_bars.append(bar)

	_radio_caption_label = _make_label("", 15, COLOR_PARCHMENT)
	_radio_caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_radio_caption_label)


func _build_3d_workbench_panel() -> void:
	_workbench_panel = PanelContainer.new()
	_workbench_panel.name = "V10Keepsake3DWorkbench"
	_workbench_panel.position = Vector2(104.0, 66.0)
	_workbench_panel.custom_minimum_size = Vector2(1072.0, 514.0)
	_workbench_panel.size = Vector2(1072.0, 514.0)
	_workbench_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_workbench_panel.add_theme_stylebox_override(
		"panel",
		_make_panel_style(Color(0.106, 0.125, 0.153, 0.94), Color(0.922, 0.722, 0.435, 0.55), 18, 16, 14)
	)
	_workbench_panel.visible = false
	_overlay_root.add_child(_workbench_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_workbench_panel.add_child(vbox)

	var top_bar: HBoxContainer = HBoxContainer.new()
	vbox.add_child(top_bar)
	_workbench_title_label = _make_label("3D 纪念物检视工作台", 20, COLOR_PARCHMENT)
	_workbench_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(_workbench_title_label)
	_workbench_pill_label = _make_label("360° 实时 PBR 轨道检视", 14, COLOR_AMBER_GOLD)
	top_bar.add_child(_workbench_pill_label)

	var vp_container: SubViewportContainer = SubViewportContainer.new()
	vp_container.custom_minimum_size = Vector2(1040.0, 408.0)
	vp_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vp_container.stretch = true
	vp_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(vp_container)

	_workbench_viewport = SubViewport.new()
	_workbench_viewport.name = "WorkbenchSubViewport"
	_workbench_viewport.size = Vector2i(1040, 408)
	_workbench_viewport.own_world_3d = true
	_workbench_viewport.transparent_bg = false
	_workbench_viewport.msaa_3d = Viewport.MSAA_4X
	_workbench_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp_container.add_child(_workbench_viewport)

	_setup_3d_studio_world(_workbench_viewport, true)

	_workbench_note_label = _make_label("", 15, COLOR_MUTED_LIGHT)
	_workbench_note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_workbench_note_label)


func _setup_3d_studio_world(vp: SubViewport, is_workbench: bool) -> void:
	var root3d: Node3D = Node3D.new()
	root3d.name = "StudioRoot3D"
	vp.add_child(root3d)

	var world_env: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.118, 0.133, 0.161, 1.0) if is_workbench else Color(0.173, 0.153, 0.137, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.957, 0.855, 0.722, 1.0)
	env.ambient_light_energy = 0.58
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.12
	world_env.environment = env
	root3d.add_child(world_env)

	var key_light: DirectionalLight3D = DirectionalLight3D.new()
	key_light.light_color = Color(1.0, 0.847, 0.655, 1.0)
	key_light.light_energy = 2.35
	key_light.shadow_enabled = true
	key_light.rotation_degrees = Vector3(-42.0, 34.0, 0.0)
	root3d.add_child(key_light)

	var rim_light: DirectionalLight3D = DirectionalLight3D.new()
	rim_light.light_color = Color(0.659, 0.784, 0.941, 1.0)
	rim_light.light_energy = 1.05
	rim_light.rotation_degrees = Vector3(-22.0, -142.0, 0.0)
	root3d.add_child(rim_light)

	var fill_light: OmniLight3D = OmniLight3D.new()
	fill_light.position = Vector3(-1.4, 0.9, 1.8)
	fill_light.light_color = Color(0.988, 0.808, 0.580, 1.0)
	fill_light.light_energy = 1.15
	fill_light.omni_range = 7.0
	root3d.add_child(fill_light)

	var desk_mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var desk_plane: CylinderMesh = CylinderMesh.new()
	desk_plane.top_radius = 2.8
	desk_plane.bottom_radius = 2.8
	desk_plane.height = 0.06
	desk_mesh_inst.mesh = desk_plane
	desk_mesh_inst.position = Vector3(0.0, -0.06, 0.0)
	var desk_mat: StandardMaterial3D = StandardMaterial3D.new()
	desk_mat.albedo_color = Color(0.247, 0.184, 0.137, 1.0) if is_workbench else Color(0.922, 0.890, 0.824, 1.0)
	desk_mat.roughness = 0.78
	desk_mesh_inst.material_override = desk_mat
	root3d.add_child(desk_mesh_inst)

	if is_workbench:
		_workbench_turntable = Node3D.new()
		_workbench_turntable.name = "Turntable"
		root3d.add_child(_workbench_turntable)

		_workbench_tray_holder = Node3D.new()
		_workbench_tray_holder.name = "TrayHolder"
		_workbench_turntable.add_child(_workbench_tray_holder)

		_workbench_model_holder = Node3D.new()
		_workbench_model_holder.name = "HeroModelHolder"
		_workbench_turntable.add_child(_workbench_model_holder)

		_workbench_camera = Camera3D.new()
		_workbench_camera.fov = 34.0
		_workbench_camera.position = Vector3(0.0, 1.15, 2.55)
		root3d.add_child(_workbench_camera)
		_workbench_camera.look_at(Vector3(0.0, 0.42, 0.0), Vector3.UP)
	else:
		_wax_puddle_mesh = MeshInstance3D.new()
		var puddle: CylinderMesh = CylinderMesh.new()
		puddle.top_radius = 0.34
		puddle.bottom_radius = 0.38
		puddle.height = 0.06
		_wax_puddle_mesh.mesh = puddle
		_wax_puddle_mesh.position = Vector3(0.0, 0.01, 0.0)
		var wax_mat: StandardMaterial3D = StandardMaterial3D.new()
		wax_mat.albedo_color = COLOR_WAX_TERRACOTTA
		wax_mat.roughness = 0.72
		wax_mat.metallic = 0.04
		_wax_puddle_mesh.material_override = wax_mat
		_wax_puddle_mesh.scale = Vector3(0.1, 0.1, 0.1)
		root3d.add_child(_wax_puddle_mesh)

		_wax_seal_holder = Node3D.new()
		_wax_seal_holder.name = "WaxSealStampHolder"
		_wax_seal_holder.position = Vector3(0.0, 1.10, 0.0)
		root3d.add_child(_wax_seal_holder)

		var wax_cam: Camera3D = Camera3D.new()
		wax_cam.fov = 32.0
		wax_cam.position = Vector3(0.0, 1.15, 2.10)
		root3d.add_child(wax_cam)
		wax_cam.look_at(Vector3(0.0, 0.24, 0.0), Vector3.UP)


func _build_wax_seal_panel() -> void:
	_wax_panel = PanelContainer.new()
	_wax_panel.name = "V10WaxSealRitualPanel"
	_wax_panel.position = Vector2(210.0, 102.0)
	_wax_panel.custom_minimum_size = Vector2(860.0, 444.0)
	_wax_panel.size = Vector2(860.0, 444.0)
	_wax_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wax_panel.add_theme_stylebox_override(
		"panel",
		_make_panel_style(Color(0.953, 0.925, 0.875, 0.96), Color(0.745, 0.565, 0.322, 0.82), 18, 22, 18)
	)
	_wax_panel.visible = false
	_overlay_root.add_child(_wax_panel)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 20)
	_wax_panel.add_child(hbox)

	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(310.0, 0.0)
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	left_col.add_theme_constant_override("separation", 14)
	hbox.add_child(left_col)

	var card_tag: Label = _make_label("给明天的纪念信封", 14, Color(0.451, 0.369, 0.282, 1.0))
	left_col.add_child(card_tag)

	_wax_phrase_label = _make_label("明天见。", 34, COLOR_INK_DARK)
	left_col.add_child(_wax_phrase_label)

	var line_rule: ColorRect = ColorRect.new()
	line_rule.custom_minimum_size = Vector2(180.0, 2.0)
	line_rule.color = Color(0.753, 0.545, 0.286, 0.55)
	left_col.add_child(line_rule)

	_wax_status_label = _make_label("滴落砖红哑光封蜡…", 16, Color(0.353, 0.294, 0.243, 1.0))
	_wax_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left_col.add_child(_wax_status_label)

	var vp_box: SubViewportContainer = SubViewportContainer.new()
	vp_box.custom_minimum_size = Vector2(484.0, 396.0)
	vp_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vp_box.stretch = true
	vp_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(vp_box)

	_wax_viewport = SubViewport.new()
	_wax_viewport.name = "WaxSealSubViewport"
	_wax_viewport.size = Vector2i(484, 396)
	_wax_viewport.own_world_3d = true
	_wax_viewport.transparent_bg = false
	_wax_viewport.msaa_3d = Viewport.MSAA_4X
	_wax_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp_box.add_child(_wax_viewport)

	_setup_3d_studio_world(_wax_viewport, false)


func _build_fallback_ribbon_line() -> void:
	_fallback_ribbon_line = Line2D.new()
	_fallback_ribbon_line.name = "FallbackGoldenGestureRibbon"
	_fallback_ribbon_line.width = 7.0
	_fallback_ribbon_line.default_color = Color(0.988, 0.835, 0.494, 0.78)
	_fallback_ribbon_line.joint_mode = Line2D.LINE_JOINT_ROUND
	_fallback_ribbon_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_fallback_ribbon_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	_fallback_ribbon_line.visible = false
	_overlay_root.add_child(_fallback_ribbon_line)


func _animate_condensation_wipe(duration_sec: float) -> void:
	var total_frames: int = maxi(1, int(roundf(duration_sec * float(_fps))))
	var prev_uv: Vector2 = Vector2(0.24, 0.58)
	_recorded_wipe_points.clear()
	_recorded_wipe_points.append(prev_uv)

	if _v10_ribbon != null and _v10_ribbon.has_method("begin_recording"):
		_v10_ribbon.call("begin_recording", &"prologue_store_wipe", SceneStage25D.STAGE_COMMUTE_STORE, &"prop_fog_glass")
		if _v10_ribbon.has_method("record_point_norm"):
			_v10_ribbon.call("record_point_norm", prev_uv)

	for step_idx: int in range(total_frames):
		var progress: float = float(step_idx + 1) / float(total_frames)
		var next_uv: Vector2 = Vector2(
			lerpf(0.24, 0.76, progress),
			0.56 - 0.14 * sin(progress * PI) + 0.04 * sin(progress * TAU * 1.5)
		)
		if _condensation_painter != null:
			_condensation_painter.paint_stroke_uv(prev_uv, next_uv, 66.0, 0.92)
			_condensation_painter.flush_texture()
			_stage.set_condensation_wipe_mask(_condensation_painter.get_texture())
		_recorded_wipe_points.append(next_uv)
		if _v10_ribbon != null and _v10_ribbon.has_method("record_point_norm"):
			_v10_ribbon.call("record_point_norm", next_uv)
		prev_uv = next_uv
		_set_parallax_pointer(Vector2(lerpf(-0.12, 0.14, progress), 0.02))
		await _step_frames(1)

	if _v10_ribbon != null and _v10_ribbon.has_method("finish_recording"):
		_v10_ribbon.call("finish_recording", true)


func _spawn_golden_breath_dots(hotspots: Array[Dictionary]) -> void:
	_clear_golden_breath_dots()
	for idx: int in range(hotspots.size()):
		var hs: Dictionary = hotspots[idx]
		var norm: Vector2 = _parse_norm_vec2(hs.get("anchor_norm", [0.5, 0.5]))
		var px: Vector2 = Vector2(norm.x * float(TARGET_WIDTH), norm.y * float(TARGET_HEIGHT))

		var outer: Panel = Panel.new()
		outer.size = Vector2(22.0, 22.0)
		outer.position = px - Vector2(11.0, 11.0)
		outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var outer_style: StyleBoxFlat = StyleBoxFlat.new()
		outer_style.bg_color = Color(0.969, 0.784, 0.431, 0.28)
		outer_style.border_color = Color(0.992, 0.871, 0.588, 0.86)
		outer_style.set_border_width_all(2)
		outer_style.set_corner_radius_all(11)
		outer.add_theme_stylebox_override("panel", outer_style)
		_dots_root.add_child(outer)

		var core: Panel = Panel.new()
		core.size = Vector2(8.0, 8.0)
		core.position = Vector2(7.0, 7.0)
		core.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var core_style: StyleBoxFlat = StyleBoxFlat.new()
		core_style.bg_color = Color(1.0, 0.922, 0.710, 0.96)
		core_style.set_corner_radius_all(4)
		core.add_theme_stylebox_override("panel", core_style)
		outer.add_child(core)

		_dot_entries.append({
			"id": String(hs.get("hotspot_id", "hs_" + str(idx))),
			"node": outer,
			"phase": float(idx) * 1.15,
			"explored": false,
		})


func _mark_dot_explored(hotspot_id: String) -> void:
	for entry: Dictionary in _dot_entries:
		if String(entry.get("id", "")) == hotspot_id:
			entry["explored"] = true


func _clear_golden_breath_dots() -> void:
	for entry: Dictionary in _dot_entries:
		var node_var: Variant = entry.get("node", null)
		if node_var is Node and is_instance_valid(node_var as Node):
			(node_var as Node).queue_free()
	_dot_entries.clear()
	if _hover_cursor != null:
		_hover_cursor.visible = false
	if _hover_label_panel != null:
		_hover_label_panel.visible = false


func _glide_hover_to(target_norm: Vector2, micro_label: String, duration_sec: float) -> void:
	var target_px: Vector2 = Vector2(target_norm.x * float(TARGET_WIDTH), target_norm.y * float(TARGET_HEIGHT))
	var start_px: Vector2 = _hover_cursor.position + Vector2(14.0, 14.0) if _hover_cursor.visible else Vector2(640.0, 380.0)
	_hover_cursor.visible = true
	_hover_label.text = micro_label
	_hover_label_panel.visible = true

	var frames: int = maxi(1, int(roundf(duration_sec * float(_fps))))
	for step_idx: int in range(frames):
		var progress: float = float(step_idx + 1) / float(frames)
		var eased: float = progress * progress * (3.0 - 2.0 * progress)
		var cur_px: Vector2 = start_px.lerp(target_px, eased)
		_hover_cursor.position = cur_px - Vector2(14.0, 14.0)
		var label_x: float = clampf(cur_px.x + 18.0, 28.0, float(TARGET_WIDTH) - 310.0)
		var label_y: float = clampf(cur_px.y - 36.0, 68.0, 515.0)
		_hover_label_panel.position = Vector2(label_x, label_y)
		await _step_frames(1)


func _show_corner_tray_state(visible_state: bool, unread_count: int, radio_on: bool, advance_ready: bool) -> void:
	if _v10_tray == null:
		return
	if _v10_tray.has_method("set_phone_unread_count"):
		_v10_tray.call("set_phone_unread_count", unread_count)
	if _v10_tray.has_method("set_radio_playing"):
		_v10_tray.call("set_radio_playing", radio_on)
	if _v10_tray.has_method("set_advance_ready"):
		_v10_tray.call("set_advance_ready", advance_ready)
	if visible_state:
		if _v10_tray.has_method("set_free_roam_active"):
			_v10_tray.call("set_free_roam_active", true, false)
		if _v10_tray.has_method("show_tray"):
			_v10_tray.call("show_tray", false)
	else:
		if _v10_tray.has_method("hide_tray"):
			_v10_tray.call("hide_tray", false)


func _open_phone_drawer(contact_name: String, subtitle_text: String) -> void:
	_phone_title_label.text = contact_name
	_phone_sub_label.text = subtitle_text
	_phone_typing_label.text = ""
	for child: Node in _phone_messages_box.get_children():
		child.queue_free()
	_phone_wave_bars.clear()
	_clear_phone_choices()
	_phone_drawer.visible = true


func _close_phone_drawer() -> void:
	_phone_wave_active = false
	_phone_drawer.visible = false


func _add_phone_bubble(sender: String, body_text: String, is_player: bool, is_voice: bool, voice_sec: float) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END if is_player else BoxContainer.ALIGNMENT_BEGIN
	_phone_messages_box.add_child(row)

	var bubble: PanelContainer = PanelContainer.new()
	bubble.custom_minimum_size = Vector2(210.0, 0.0)
	var bg_col: Color = COLOR_WECHAT_GREEN if is_player else Color(0.180, 0.212, 0.255, 0.94)
	var txt_col: Color = COLOR_INK_DARK if is_player else COLOR_PARCHMENT
	bubble.add_theme_stylebox_override("panel", _make_panel_style(bg_col, Color(1.0, 1.0, 1.0, 0.08), 12, 12, 8))
	row.add_child(bubble)

	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	bubble.add_child(col)

	if is_voice:
		var voice_row: HBoxContainer = HBoxContainer.new()
		voice_row.add_theme_constant_override("separation", 4)
		col.add_child(voice_row)

		var badge: Label = _make_label("语音 " + str(int(roundf(voice_sec))) + "\"", 13, COLOR_AMBER_GOLD)
		voice_row.add_child(badge)

		for _bar_idx: int in range(10):
			var bar: ColorRect = ColorRect.new()
			bar.custom_minimum_size = Vector2(4.0, 10.0)
			bar.size_flags_vertical = Control.SIZE_SHRINK_END
			bar.color = Color(0.957, 0.788, 0.494, 0.92)
			voice_row.add_child(bar)
			_phone_wave_bars.append(bar)

		var transcript_lbl: Label = _make_label("转写：" + body_text, 14, txt_col)
		transcript_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		transcript_lbl.custom_minimum_size = Vector2(280.0, 0.0)
		col.add_child(transcript_lbl)
	else:
		var msg_lbl: Label = _make_label(sender + "：" + body_text if not is_player else body_text, 14, txt_col)
		msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		msg_lbl.custom_minimum_size = Vector2(260.0, 0.0)
		col.add_child(msg_lbl)


func _set_phone_typing(text: String) -> void:
	_phone_typing_label.text = text


func _set_phone_choices(labels: Array[String], highlighted_idx: int) -> void:
	_clear_phone_choices()
	for idx: int in range(labels.size()):
		var pill: PanelContainer = PanelContainer.new()
		var is_focus: bool = idx == highlighted_idx
		var bg: Color = COLOR_PAPER_CARD if is_focus else Color(0.180, 0.212, 0.251, 0.92)
		var border: Color = COLOR_AMBER_GOLD if is_focus else Color(0.847, 0.780, 0.682, 0.36)
		var fg: Color = COLOR_INK_DARK if is_focus else COLOR_PARCHMENT
		pill.add_theme_stylebox_override("panel", _make_panel_style(bg, border, 14, 14, 7))
		var lbl: Label = _make_label(labels[idx], 14, fg)
		pill.add_child(lbl)
		_phone_choices_row.add_child(pill)


func _clear_phone_choices() -> void:
	for child: Node in _phone_choices_row.get_children():
		child.queue_free()


func _open_radio_drawer() -> void:
	_radio_drawer.visible = true


func _close_radio_drawer() -> void:
	_radio_drawer.visible = false


func _set_radio_display(freq_mhz: float, station_name: String, host_line: String, caption_line: String) -> void:
	_radio_freq_label.text = "FM %.1f" % freq_mhz
	_radio_station_label.text = station_name
	_radio_host_label.text = host_line
	_radio_caption_label.text = caption_line
	var norm_x: float = clampf((freq_mhz - 88.0) / 20.0, 0.03, 0.97)
	_radio_needle.position.x = norm_x * 498.0


func _animate_radio_dial(from_mhz: float, to_mhz: float, duration_sec: float) -> void:
	var frames: int = maxi(1, int(roundf(duration_sec * float(_fps))))
	for step_idx: int in range(frames):
		var progress: float = float(step_idx + 1) / float(frames)
		var eased: float = progress * progress * (3.0 - 2.0 * progress)
		var cur_mhz: float = lerpf(from_mhz, to_mhz, eased)
		_set_radio_display(cur_mhz, "调频搜索…", "旋钮轻转 · 寻找清晰频段", "")
		await _step_frames(1)


func _transition_to_v10_space(stage_id: StringName, fallback_stage_id: StringName, mood: int) -> void:
	var canonical: StringName = SceneAtmospherePresets.canonical_stage_id(stage_id)
	if canonical == stage_id:
		_clear_v10_backdrop()
		_stage.transition_to(stage_id, {}, false, mood)
		return

	_stage.transition_to(fallback_stage_id, {}, false, mood)
	var plate_res_path: String = "res://assets/scenes/" + String(stage_id) + ".png"
	var tex: Texture2D = _load_texture_any(plate_res_path)
	if tex != null:
		_backdrop_rect.texture = tex
		_backdrop_rect.visible = true
	else:
		_clear_v10_backdrop()


func _clear_v10_backdrop() -> void:
	if _backdrop_rect != null:
		_backdrop_rect.visible = false
		_backdrop_rect.texture = null


func _open_3d_workbench() -> void:
	_workbench_panel.visible = true


func _close_3d_workbench() -> void:
	_workbench_panel.visible = false
	_clear_children(_workbench_model_holder)
	_clear_children(_workbench_tray_holder)


func _load_workbench_tray() -> void:
	_clear_children(_workbench_tray_holder)
	var tray_node: Node3D = _load_glb_scene(GLB_WOODEN_TRAY)
	if tray_node != null:
		_workbench_tray_holder.add_child(tray_node)
		_normalize_glb_node(tray_node, 1.85, -0.02)


func _show_workbench_glb(glb_res_path: String, title_text: String, note_text: String) -> void:
	_workbench_title_label.text = title_text
	_workbench_note_label.text = note_text
	_clear_children(_workbench_model_holder)

	var glb_node: Node3D = _load_glb_scene(glb_res_path)
	if glb_node != null:
		_workbench_model_holder.add_child(glb_node)
		_normalize_glb_node(glb_node, 0.92, 0.08)
		if not _glb_models_loaded.has(glb_res_path):
			_glb_models_loaded.append(glb_res_path)
	else:
		_record_error("Failed to instantiate 3D GLB model: " + glb_res_path)


func _orbit_workbench_camera(duration_sec: float, start_angle: float, end_angle: float, pitch_rad: float) -> void:
	var frames: int = maxi(1, int(roundf(duration_sec * float(_fps))))
	var radius: float = 2.18
	var target: Vector3 = Vector3(0.0, 0.38, 0.0)
	for step_idx: int in range(frames):
		var progress: float = float(step_idx) / float(maxi(frames - 1, 1))
		var eased: float = progress * progress * (3.0 - 2.0 * progress)
		var yaw: float = lerpf(start_angle, end_angle, eased)
		var cam_pos: Vector3 = Vector3(
			sin(yaw) * cos(pitch_rad) * radius,
			0.38 + sin(pitch_rad) * radius,
			cos(yaw) * cos(pitch_rad) * radius
		)
		_workbench_camera.position = cam_pos
		_workbench_camera.look_at(target, Vector3.UP)
		await _step_frames(1)


func _start_golden_gesture_ribbon() -> void:
	if _v10_ribbon != null and _v10_ribbon.has_method("start_morning_replay"):
		_v10_ribbon.call("start_morning_replay", true, true)
		return
	_fallback_ribbon_line.clear_points()
	var source_pts: Array[Vector2] = _recorded_wipe_points
	if source_pts.size() < 4:
		source_pts = [
			Vector2(0.24, 0.56),
			Vector2(0.40, 0.44),
			Vector2(0.56, 0.42),
			Vector2(0.74, 0.50),
		]
	for uv: Vector2 in source_pts:
		_fallback_ribbon_line.add_point(Vector2(uv.x * float(TARGET_WIDTH), uv.y * float(TARGET_HEIGHT)))
	_fallback_ribbon_line.visible = true


func _stop_golden_gesture_ribbon() -> void:
	if _v10_ribbon != null and _v10_ribbon.has_method("stop_morning_replay"):
		_v10_ribbon.call("stop_morning_replay", false)
	if _fallback_ribbon_line != null:
		_fallback_ribbon_line.visible = false


func _open_wax_seal_ritual(chosen_phrase: String) -> void:
	_wax_phrase_label.text = chosen_phrase
	_wax_status_label.text = "滴落砖红哑光封蜡…"
	_clear_children(_wax_seal_holder)

	var seal_node: Node3D = _load_glb_scene(GLB_HEART_WAX_SEAL)
	if seal_node != null:
		_wax_seal_holder.add_child(seal_node)
		_normalize_glb_node(seal_node, 0.82, 0.0)
		if not _glb_models_loaded.has(GLB_HEART_WAX_SEAL):
			_glb_models_loaded.append(GLB_HEART_WAX_SEAL)
	_wax_seal_holder.position = Vector3(0.0, 1.05, 0.0)
	_wax_seal_holder.rotation = Vector3.ZERO
	_wax_puddle_mesh.scale = Vector3(0.15, 0.15, 0.15)
	_wax_panel.visible = true


func _animate_wax_seal_ritual(duration_sec: float) -> void:
	var frames: int = maxi(1, int(roundf(duration_sec * float(_fps))))
	var stamp_sfx_played: bool = false
	for step_idx: int in range(frames):
		var t: float = float(step_idx) / float(maxi(frames - 1, 1))
		if t < 0.28:
			var p1: float = t / 0.28
			var s: float = lerpf(0.15, 1.0, p1 * p1 * (3.0 - 2.0 * p1))
			_wax_puddle_mesh.scale = Vector3(s, 1.0, s)
			_wax_seal_holder.position.y = lerpf(1.05, 0.82, p1)
			_wax_seal_holder.rotation.y = p1 * 0.6
		elif t < 0.56:
			var p2: float = (t - 0.28) / 0.28
			var eased: float = p2 * p2 * (3.0 - 2.0 * p2)
			_wax_status_label.text = "轻轻按下黄铜火漆印…"
			_wax_seal_holder.position.y = lerpf(0.82, 0.06, eased)
			_wax_seal_holder.rotation.y = lerpf(0.6, 0.0, eased)
		elif t < 0.76:
			if not stamp_sfx_played:
				stamp_sfx_played = true
				_play_sfx(&"sfx_paper_rustle")
				_subtitle_ui.show_line("把今天留给明天。", "", false)
			_wax_status_label.text = "停住两秒，等蜡面慢慢凉透…"
			_wax_seal_holder.position.y = 0.06
		else:
			var p4: float = (t - 0.76) / 0.24
			var eased4: float = p4 * p4 * (3.0 - 2.0 * p4)
			_wax_status_label.text = "封存完成 · 哑光印纹已落定"
			_wax_seal_holder.position.y = lerpf(0.06, 0.88, eased4)
			_wax_seal_holder.rotation.y = eased4 * 0.45
		await _step_frames(1)
	_subtitle_ui.clear(false)


func _close_wax_seal_ritual() -> void:
	_wax_panel.visible = false
	_clear_children(_wax_seal_holder)


func _load_glb_scene(glb_res_path: String) -> Node3D:
	if ResourceLoader.exists(glb_res_path):
		var res: Resource = ResourceLoader.load(glb_res_path)
		if res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			if inst is Node3D:
				return inst as Node3D
			if inst != null:
				inst.free()

	var abs_path: String = ProjectSettings.globalize_path(glb_res_path)
	if FileAccess.file_exists(abs_path):
		var doc: GLTFDocument = GLTFDocument.new()
		var state: GLTFState = GLTFState.new()
		var err: Error = doc.append_from_file(abs_path, state)
		if err == OK:
			var generated: Node = doc.generate_scene(state)
			if generated is Node3D:
				return generated as Node3D
			if generated != null:
				generated.free()
	return null


func _normalize_glb_node(model_root: Node3D, target_extent: float, base_y: float) -> void:
	var bounds: AABB = _compute_visual_aabb(model_root)
	if bounds.size.length() < 0.0001:
		model_root.position = Vector3(0.0, base_y, 0.0)
		return
	var max_dim: float = maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
	var scale_factor: float = target_extent / maxf(max_dim, 0.001)
	model_root.scale = Vector3(scale_factor, scale_factor, scale_factor)
	var center: Vector3 = bounds.position + bounds.size * 0.5
	var bottom_y: float = bounds.position.y
	model_root.position = Vector3(
		-center.x * scale_factor,
		base_y - bottom_y * scale_factor,
		-center.z * scale_factor
	)


func _compute_visual_aabb(root_node: Node3D) -> AABB:
	var has_bounds: bool = false
	var merged: AABB = AABB()
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var current: Node = stack.pop_back() as Node
		if current is MeshInstance3D:
			var mi: MeshInstance3D = current as MeshInstance3D
			if mi.mesh != null:
				var local_aabb: AABB = mi.mesh.get_aabb()
				var rel_xform: Transform3D = _relative_transform(root_node, mi)
				var transformed: AABB = rel_xform * local_aabb
				if not has_bounds:
					merged = transformed
					has_bounds = true
				else:
					merged = merged.merge(transformed)
		for child: Node in current.get_children():
			stack.append(child)
	return merged


func _relative_transform(ancestor: Node3D, descendant: Node3D) -> Transform3D:
	var xform: Transform3D = Transform3D.IDENTITY
	var cursor: Node = descendant
	while cursor != null and cursor != ancestor:
		if cursor is Node3D:
			xform = (cursor as Node3D).transform * xform
		cursor = cursor.get_parent()
	return xform


func _show_scene_badge(text: String) -> void:
	_scene_badge_label.text = text
	_scene_badge_panel.visible = not text.is_empty()


func _hide_scene_badge() -> void:
	_scene_badge_panel.visible = false


func _show_whisper(text: String) -> void:
	_whisper_label.text = text
	_whisper_panel.visible = not text.is_empty()


func _hide_whisper() -> void:
	_whisper_panel.visible = false


func _animate_frame_overlays(delta_sec: float) -> void:
	_elapsed_visual_sec += delta_sec

	for entry: Dictionary in _dot_entries:
		var node_var: Variant = entry.get("node", null)
		if node_var is Control and is_instance_valid(node_var as Control):
			var dot_ctrl: Control = node_var as Control
			var phase: float = float(entry.get("phase", 0.0))
			var explored: bool = bool(entry.get("explored", false))
			if explored:
				dot_ctrl.modulate.a = 0.28
				dot_ctrl.scale = Vector2(0.88, 0.88)
			else:
				var breath: float = 0.5 + 0.5 * sin(_elapsed_visual_sec * 2.4 + phase)
				dot_ctrl.modulate.a = lerpf(0.52, 0.96, breath)
				var sc: float = lerpf(0.92, 1.12, breath)
				dot_ctrl.scale = Vector2(sc, sc)

	if _phone_wave_active and not _phone_wave_bars.is_empty():
		for idx: int in range(_phone_wave_bars.size()):
			var bar: ColorRect = _phone_wave_bars[idx]
			if is_instance_valid(bar):
				var wave: float = 0.5 + 0.5 * sin(_elapsed_visual_sec * 11.5 + float(idx) * 0.85)
				bar.custom_minimum_size.y = lerpf(5.0, 20.0, wave)

	if _radio_drawer != null and _radio_drawer.visible:
		for idx: int in range(_radio_vu_bars.size()):
			var bar: ColorRect = _radio_vu_bars[idx]
			if is_instance_valid(bar):
				if _radio_playing_audio:
					var amp: float = 0.5 + 0.5 * sin(_elapsed_visual_sec * 13.0 + float(idx) * 0.65)
					var env_shape: float = 1.0 - absf(float(idx) - 6.5) / 8.0
					bar.custom_minimum_size.y = lerpf(4.0, 22.0, clampf(amp * env_shape + 0.18, 0.0, 1.0))
				else:
					bar.custom_minimum_size.y = 4.0


func _play_dialogue_clip(res_path: String, diegetic: bool) -> void:
	var stream: AudioStream = _load_audio_stream(res_path)
	if stream == null:
		return
	var target_player: AudioStreamPlayer = _diegetic_player if diegetic else _dialogue_player
	if target_player == null:
		return
	if target_player.playing:
		target_player.stop()
	target_player.stream = stream
	target_player.pitch_scale = 1.0
	target_player.play(0.0)


func _play_radio_clip(res_path: String) -> void:
	var stream: AudioStream = _load_audio_stream(res_path)
	if stream == null or _radio_player == null:
		return
	if _radio_player.playing:
		_radio_player.stop()
	_radio_player.stream = stream
	_radio_player.pitch_scale = 1.0
	_radio_player.play(0.0)


func _stop_radio_clip() -> void:
	if _radio_player != null and _radio_player.playing:
		_radio_player.stop()


func _resolve_first_existing_audio(candidates: Array[String]) -> String:
	for path: String in candidates:
		if path.is_empty():
			continue
		if ResourceLoader.exists(path):
			return path
		var abs_path: String = ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			return path
	return VOICE_A1_RADIO_HOST


func _load_audio_stream(res_path: String) -> AudioStream:
	if res_path.is_empty():
		return null
	if ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is AudioStream:
			return res as AudioStream
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		if abs_path.ends_with(".ogg"):
			return AudioStreamOggVorbis.load_from_file(abs_path)
		if abs_path.ends_with(".wav"):
			return AudioStreamWAV.load_from_file(abs_path)
	return null


func _load_texture_any(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is Texture2D:
			return res as Texture2D
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _load_json_dict(res_path: String) -> Dictionary:
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	var file: FileAccess = FileAccess.open(res_path, FileAccess.READ)
	if file == null and FileAccess.file_exists(abs_path):
		file = FileAccess.open(abs_path, FileAccess.READ)
	if file == null:
		return {}
	var raw: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


func _extract_hotspot_array(scene_dict: Dictionary, max_count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var hs_var: Variant = scene_dict.get("hotspots", [])
	if hs_var is Array:
		for item: Variant in hs_var as Array:
			if item is Dictionary:
				out.append(item as Dictionary)
				if out.size() >= max_count:
					break
	return out


func _find_hotspot_norm(hotspots: Array[Dictionary], hotspot_id: String, fallback: Vector2) -> Vector2:
	for hs: Dictionary in hotspots:
		if String(hs.get("hotspot_id", "")) == hotspot_id:
			return _parse_norm_vec2(hs.get("anchor_norm", [fallback.x, fallback.y]))
	return fallback


func _parse_norm_vec2(raw: Variant) -> Vector2:
	if raw is Array and (raw as Array).size() >= 2:
		var arr: Array = raw as Array
		return Vector2(clampf(float(arr[0]), 0.08, 0.92), clampf(float(arr[1]), 0.12, 0.80))
	return Vector2(0.5, 0.5)


func _extract_radio_segment(channel_dict: Dictionary, seg_index: int) -> Dictionary:
	var segs_var: Variant = channel_dict.get("segments", [])
	if segs_var is Array:
		var segs: Array = segs_var as Array
		if seg_index >= 0 and seg_index < segs.size() and segs[seg_index] is Dictionary:
			return segs[seg_index] as Dictionary
	return {}


func _set_ambience(ambience_id: StringName, stem_level: int) -> void:
	var audio: Node = _autoload("AudioStage")
	if audio != null and audio.has_method("set_scene_sound"):
		audio.call("set_scene_sound", ambience_id, stem_level)


func _play_sfx(sfx_id: StringName) -> void:
	var audio: Node = _autoload("AudioStage")
	if audio != null and audio.has_method("play_sfx"):
		audio.call("play_sfx", sfx_id)


func _play_ui_sfx(sfx_id: StringName) -> void:
	var audio: Node = _autoload("AudioStage")
	if audio != null and audio.has_method("play_ui"):
		audio.call("play_ui", sfx_id)


func _make_label(text_val: String, font_size: int, color_val: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text_val
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color_val)
	if _font != null:
		lbl.add_theme_font_override("font", _font)
	return lbl


func _make_panel_style(bg: Color, border: Color, radius: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = float(pad_x)
	sb.content_margin_right = float(pad_x)
	sb.content_margin_top = float(pad_y)
	sb.content_margin_bottom = float(pad_y)
	return sb


func _clear_children(parent_node: Node) -> void:
	if parent_node == null:
		return
	for child: Node in parent_node.get_children():
		child.queue_free()


func _reset_all_overlays(immediate: bool) -> void:
	_title_ui.hide_screen(immediate)
	_subtitle_ui.clear(immediate)
	_choices_ui.dismiss(immediate)
	_voice_ui.hide_bar(immediate)
	_journal_ui.close_journal()
	_finale_ui.dismiss_montage()
	_pause_ui.close_menu()
	_hide_scene_badge()
	_hide_whisper()
	_clear_golden_breath_dots()
	_close_phone_drawer()
	_close_radio_drawer()
	_close_3d_workbench()
	_close_wax_seal_ritual()
	_stop_golden_gesture_ribbon()
	_clear_v10_backdrop()
	_show_corner_tray_state(false, 0, false, false)


func _hold_sec(seconds: float, pointer_from: Vector2, pointer_to: Vector2) -> void:
	var frame_count: int = maxi(1, int(roundf(seconds * float(_fps))))
	for step_idx: int in range(frame_count):
		var progress: float = float(step_idx) / float(maxi(frame_count - 1, 1))
		var eased: float = progress * progress * (3.0 - 2.0 * progress)
		_set_parallax_pointer(pointer_from.lerp(pointer_to, eased))
		await _step_frames(1)


func _set_parallax_pointer(normalized_pos: Vector2) -> void:
	if _stage == null:
		return
	var cam: ParallaxCamera25D = _stage.get_parallax_camera()
	if cam != null:
		cam.set_pointer_normal(normalized_pos)


func _step_frames(frame_count: int) -> void:
	var dt: float = 1.0 / float(maxi(_fps, 1))
	for _tick: int in range(frame_count):
		_animate_frame_overlays(dt)
		await process_frame
		_frame_cursor += 1


func _create_showcase_ledger() -> WarmthLedgerState:
	var ledger: WarmthLedgerState = WarmthLedgerState.new()
	ledger.slot_id = &"slot_1"
	ledger.run_mode = NarrativeTypes.RunMode.SHOWCASE_SLICE
	ledger.current_day = 4
	ledger.current_event_id = &"A4_FINALE_KEEPSAKE"
	ledger.profile.cast_seed = DEFAULT_CAST_SEED
	ledger.profile.add_track_weight(NarrativeTypes.PrimaryTrack.WORKPLACE, 2.0)
	return ledger


func _append_moment(
	ledger: WarmthLedgerState,
	moment_id: StringName,
	event_id: StringName,
	pillar: NarrativeTypes.EmotionalPillar,
	stage_id: StringName,
	prop_id: StringName,
	detail: String,
	echo_cue_id: StringName
) -> void:
	var moment: LedgerMoment = LedgerMoment.new()
	moment.moment_id = moment_id
	moment.event_id = event_id
	moment.pillar = pillar
	moment.stage_id = stage_id
	moment.bound_prop_id = prop_id
	moment.concrete_detail = detail
	moment.voice_echo_cue_id = echo_cue_id
	moment.removable = true
	ledger.record_moment(moment)


func _mark(section_id: String) -> void:
	_timeline_marks.append({
		"section": section_id,
		"frame": _frame_cursor,
		"time_sec": snappedf(float(_frame_cursor) / float(_fps), 0.01),
	})


func _autoload(singleton_name: String) -> Node:
	return root.get_node_or_null(singleton_name)


func _record_error(message: String) -> void:
	_errors.append(message)
	push_error("V10 SHOWCASE ERROR: " + message)


func _cleanup_and_quit(exit_code: int) -> void:
	if _dialogue_player != null and is_instance_valid(_dialogue_player):
		_dialogue_player.stop()
	if _diegetic_player != null and is_instance_valid(_diegetic_player):
		_diegetic_player.stop()
	if _radio_player != null and is_instance_valid(_radio_player):
		_radio_player.stop()

	var audio: Node = _autoload("AudioStage")
	if audio != null and audio.has_method("prepare_shutdown"):
		audio.call("prepare_shutdown")
	var story: Node = _autoload("StoryRuntime")
	if story != null and story.has_method("prepare_shutdown"):
		story.call("prepare_shutdown")

	if _v10_director != null and is_instance_valid(_v10_director) and _v10_director.has_method("prepare_shutdown"):
		_v10_director.call("prepare_shutdown")
	if _v10_ribbon != null and is_instance_valid(_v10_ribbon) and _v10_ribbon.has_method("prepare_shutdown"):
		_v10_ribbon.call("prepare_shutdown")

	if _main_node != null and is_instance_valid(_main_node):
		_main_node.prepare_shutdown()
		_main_node.queue_free()

	await _step_frames(2)
	_finish_and_quit(exit_code)


func _finish_and_quit(exit_code: int) -> void:
	var report: Dictionary = {
		"script": "res://tools/record_v10_showcase_demo.gd",
		"verdict": "PASS" if (exit_code == 0 and _errors.is_empty()) else "FAIL",
		"fps": _fps,
		"total_frames": _frame_cursor,
		"duration_sec": snappedf(float(_frame_cursor) / float(_fps), 0.02),
		"display_server": DisplayServer.get_name(),
		"gpu_adapter": RenderingServer.get_video_adapter_name(),
		"v10_features_active": _v10_features_active,
		"glb_models_loaded": _glb_models_loaded,
		"sections": _timeline_marks,
		"errors": _errors,
	}
	var payload: String = JSON.stringify(report, "  ") + "\n"
	if not _manifest_path.is_empty():
		var parent_dir: String = _manifest_path.get_base_dir()
		if not parent_dir.is_empty():
			DirAccess.make_dir_recursive_absolute(parent_dir)
		var out_file: FileAccess = FileAccess.open(_manifest_path, FileAccess.WRITE)
		if out_file != null:
			out_file.store_string(payload)
			out_file.close()
	print(payload)
	quit(exit_code)
