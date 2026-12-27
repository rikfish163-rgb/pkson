# res://tools/record_v10_demo.gd
# Deterministic Godot 4.8 Movie Maker v10 Showcase Driver for 《给明天留一份》 (Save Some for Tomorrow).
# Boots REAL res://scenes/main.tscn and drives a curated ~104-second (90-120s) emotional showcase
# at fixed 30 FPS for RTX 3070 Vulkan --write-movie capture with synced real Chinese voices & SFX:
#   00.0s - 05.5s  Title Screen (给明天留一份 — scene_00_title_warm_window)
#   05.5s - 21.0s  Prologue: Rain Bus + Live Condensation Glass Wipe (recorded into GestureMemoryRibbon)
#   21.0s - 36.0s  Autonomous Free-Roam (DiegeticGuidanceOverlay beacons + whispers + FreeRoamCornerTray)
#   36.0s - 51.0s  WeChat Phone Drawer + Live Voice Note (0:03 hesitation pause + equal-dignity reply)
#   51.0s - 66.0s  6-Station Vintage FM Radio Drawer (live frequency tuning + broadcast captions)
#   66.0s - 82.0s  Real-Time 3D Blender GLB Keepsake Workbench (noodle_bowl_3d, desk_lamp_3d, vintage_radio_3d)
#   82.0s - 104.0s Act IV: Sunlit Morning Window + 3D Wax-Seal Ritual + Golden Gesture Ribbon + Epilogue Letter
extends SceneTree

const MAIN_SCENE_PATH: String = "res://scenes/main.tscn"
const TARGET_WIDTH: int = 1280
const TARGET_HEIGHT: int = 720
const DEFAULT_FPS: int = 30
const DEFAULT_CAST_SEED: int = 104729

const VOICE_P0_CLERK_HEAT: String = "res://assets/audio/voices/lines/p0_clerk_heat.ogg"
const VOICE_P0_CLERK_HOT: String = "res://assets/audio/voices/lines/p0_clerk_hot.ogg"
const VOICE_P0_GUNING: String = "res://assets/audio/voices/lines/p0_voice_guning.ogg"
const VOICE_A1_RADIO: String = "res://assets/audio/voices/lines/a1_night_radio_host.ogg"
const VOICE_A3_CHEN: String = "res://assets/audio/voices/lines/a3_vo_chen.ogg"

var _fps: int = DEFAULT_FPS
var _manifest_path: String = ""
var _frame_cursor: int = 0
var _main_node: MainSceneController = null
var _hud_layer: Node = null
var _stage: SceneStage25D = null
var _condensation_painter: CondensationPainter = null

# Canonical v9 HUD nodes
var _title_ui: TitleScreen = null
var _subtitle_ui: MinimalSubtitleBar = null
var _choices_ui: ChoicePills = null
var _voice_ui: WeChatVoiceBar = null
var _journal_ui: WarmKeepsakeJournal = null
var _finale_ui: FinaleMontageView = null
var _pause_ui: QuietPauseMenu = null

# v10 Expansion UI & 3D nodes (reused from main.tscn if mounted, else instantiated & freed cleanly)
var _guidance_ui: DiegeticGuidanceOverlay = null
var _corner_tray: FreeRoamCornerTray = null
var _phone_ui: WeChatPhonePanel = null
var _radio_ui: LateNightRadioPanel = null
var _workbench_3d: Keepsake3DWorkbench = null
var _gesture_ribbon: GestureMemoryRibbon = null
var _epilogue_composer: V10EpilogueLetterComposer = null
var _spawned_v10_nodes: Array[Node] = []
var _demo_guide_root: Control = null
var _demo_guide_label: Label = null

var _dialogue_player: AudioStreamPlayer = null
var _diegetic_player: AudioStreamPlayer = null
var _timeline_marks: Array[Dictionary] = []
var _errors: Array[String] = []


func _initialize() -> void:
	_parse_args()
	_configure_window()
	_mount_main_scene()
	call_deferred("_run_v10_demo")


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


func _run_v10_demo() -> void:
	if _main_node == null:
		_finish_and_quit(1)
		return

	await _step_frames(2)

	if not _bind_scene_nodes():
		_cleanup_and_quit(1)
		return

	_ensure_v10_nodes()
	_ensure_demo_guide()
	_setup_demo_audio_players()
	_configure_demo_settings()

	var ledger: WarmthLedgerState = _create_demo_ledger()

	await _sec_01_title()
	await _sec_02_rain_bus_and_glass_wipe()
	await _sec_03_active_story_choice()
	await _sec_03_autonomous_free_roam(ledger)
	await _sec_04_wechat_phone_and_voice_note(ledger)
	await _sec_05_late_night_radio_6_stations()
	await _sec_06_3d_glb_keepsake_workbench(ledger)
	await _sec_07_act4_wax_seal_ribbon_and_epilogue(ledger)

	_cleanup_and_quit(0 if _errors.is_empty() else 1)


func _bind_scene_nodes() -> bool:
	_stage = _main_node.get_node_or_null("StageHost/SceneStage25D") as SceneStage25D
	_condensation_painter = _main_node.get_node_or_null("TactilePropController/CondensationPainter") as CondensationPainter
	_hud_layer = _main_node.get_node_or_null("CinemaHUD")
	_title_ui = _main_node.get_node_or_null("CinemaHUD/TitleScreen") as TitleScreen
	_subtitle_ui = _main_node.get_node_or_null("CinemaHUD/MinimalSubtitleBar") as MinimalSubtitleBar
	_choices_ui = _main_node.get_node_or_null("CinemaHUD/ChoicePills") as ChoicePills
	_voice_ui = _main_node.get_node_or_null("CinemaHUD/WeChatVoiceBar") as WeChatVoiceBar
	_journal_ui = _main_node.get_node_or_null("CinemaHUD/WarmKeepsakeJournal") as WarmKeepsakeJournal
	_finale_ui = _main_node.get_node_or_null("CinemaHUD/FinaleMontageView") as FinaleMontageView
	_pause_ui = _main_node.get_node_or_null("CinemaHUD/QuietPauseMenu") as QuietPauseMenu

	if _stage == null or _hud_layer == null or _title_ui == null or _subtitle_ui == null \
			or _choices_ui == null or _voice_ui == null or _journal_ui == null \
			or _finale_ui == null or _pause_ui == null:
		_record_error("Missing required MainSceneController child nodes")
		return false
	return true


func _ensure_v10_nodes() -> void:
	_guidance_ui = _hud_layer.get_node_or_null("DiegeticGuidanceOverlay") as DiegeticGuidanceOverlay
	if _guidance_ui == null:
		_guidance_ui = DiegeticGuidanceOverlay.new()
		_guidance_ui.name = "DiegeticGuidanceOverlay"
		_hud_layer.add_child(_guidance_ui)
		_spawned_v10_nodes.append(_guidance_ui)

	_gesture_ribbon = _hud_layer.get_node_or_null("GestureMemoryRibbon") as GestureMemoryRibbon
	if _gesture_ribbon == null:
		_gesture_ribbon = GestureMemoryRibbon.new()
		_gesture_ribbon.name = "GestureMemoryRibbon"
		_hud_layer.add_child(_gesture_ribbon)
		_spawned_v10_nodes.append(_gesture_ribbon)

	_corner_tray = _hud_layer.get_node_or_null("FreeRoamCornerTray") as FreeRoamCornerTray
	if _corner_tray == null:
		_corner_tray = FreeRoamCornerTray.new()
		_corner_tray.name = "FreeRoamCornerTray"
		_hud_layer.add_child(_corner_tray)
		_spawned_v10_nodes.append(_corner_tray)

	_phone_ui = _hud_layer.get_node_or_null("WeChatPhonePanel") as WeChatPhonePanel
	if _phone_ui == null:
		_phone_ui = WeChatPhonePanel.new()
		_phone_ui.name = "WeChatPhonePanel"
		_hud_layer.add_child(_phone_ui)
		_spawned_v10_nodes.append(_phone_ui)

	_radio_ui = _hud_layer.get_node_or_null("LateNightRadioPanel") as LateNightRadioPanel
	if _radio_ui == null:
		_radio_ui = LateNightRadioPanel.new()
		_radio_ui.name = "LateNightRadioPanel"
		_hud_layer.add_child(_radio_ui)
		_spawned_v10_nodes.append(_radio_ui)

	_workbench_3d = _hud_layer.get_node_or_null("Keepsake3DWorkbench") as Keepsake3DWorkbench
	if _workbench_3d == null:
		_workbench_3d = Keepsake3DWorkbench.new()
		_workbench_3d.name = "Keepsake3DWorkbench"
		_hud_layer.add_child(_workbench_3d)
		_spawned_v10_nodes.append(_workbench_3d)

	_epilogue_composer = _hud_layer.get_node_or_null("V10EpilogueLetterComposer") as V10EpilogueLetterComposer
	if _epilogue_composer == null:
		_epilogue_composer = V10EpilogueLetterComposer.new()
		_epilogue_composer.name = "V10EpilogueLetterComposer"
		_hud_layer.add_child(_epilogue_composer)
		_spawned_v10_nodes.append(_epilogue_composer)


func _setup_demo_audio_players() -> void:
	_dialogue_player = AudioStreamPlayer.new()
	_dialogue_player.name = "V10DemoDialogueVoice"
	_dialogue_player.bus = AudioBusNames.VOICE_CLOSE
	_dialogue_player.volume_db = -1.5
	_main_node.add_child(_dialogue_player)

	_diegetic_player = AudioStreamPlayer.new()
	_diegetic_player.name = "V10DemoDiegeticVoice"
	_diegetic_player.bus = AudioBusNames.VOICE_DIEGETIC
	_diegetic_player.volume_db = -3.0
	_main_node.add_child(_diegetic_player)


func _configure_demo_settings() -> void:
	var settings_patch: Dictionary = {
		"font_scale": 1.0,
		"captions_enabled": true,
		"reduced_motion": false,
		"tap_replace_drag": false,
		"master_linear": 1.0,
		"music_linear": 0.78,
		"ambience_linear": 0.85,
		"voice_linear": 1.0,
		"sfx_linear": 0.92,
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

	_guidance_ui.apply_settings(settings_patch)
	_gesture_ribbon.apply_settings(settings_patch)
	_corner_tray.apply_settings(settings_patch)
	_phone_ui.apply_settings(settings_patch)
	_radio_ui.apply_settings(settings_patch)
	_workbench_3d.apply_settings(settings_patch)
	_epilogue_composer.apply_settings(settings_patch)

	_phone_ui.load_threads_from_disk("res://data/v10/phone")
	_radio_ui.load_channels_from_directory("res://data/v10/radio")


# ------------------------------------------------------------------------------
# Section 1 (00.0s - 05.5s): Title Screen — Warm Balcony Window
# ------------------------------------------------------------------------------
func _sec_01_title() -> void:
	_mark("v10_01_title_warm_window")
	_reset_all_overlays(true)
	_demo_guide("玩法展示", "12–18 分钟互动叙事 · 点选、划词、停留和倾听都会留下回应。")
	_stage.load_stage(SceneStage25D.STAGE_TITLE, {}, int(NarrativeTypes.LightingMood.WARM_LAMP))
	_set_ambience(&"amb_rain_night", 0)
	_title_ui.render(false, "给明天留一份", "进入", "继续", "Save Some for Tomorrow")
	_title_ui.show_screen(false, false)
	await _hold_sec(4.2, Vector2(-0.18, -0.05), Vector2(0.18, 0.05))
	_play_ui_sfx(&"sfx_paper_rustle")
	_title_ui.hide_screen(false)
	await _hold_sec(1.3, Vector2(0.18, 0.05), Vector2(0.0, 0.0))


# ------------------------------------------------------------------------------
# Section 2 (05.5s - 21.0s): Prologue — Rain Bus + Condensation Glass Wipe
# ------------------------------------------------------------------------------
func _sec_02_rain_bus_and_glass_wipe() -> void:
	_mark("v10_02_prologue_rain_bus_wipe")
	_reset_all_overlays(false)
	_demo_guide("序章 · 先看你会怎么照顾自己", "点选你的反应。这里没有标准答案，故事会记住你的选择。")
	_pause_ui.set_corner_icon_visible(true)
	_stage.transition_to(SceneStage25D.STAGE_COMMUTE_STORE, {}, false, int(NarrativeTypes.LightingMood.RAIN_NIGHT))
	_set_ambience(&"amb_rain_night", 0)
	await _hold_sec(1.2, Vector2(-0.22, 0.04), Vector2(-0.08, 0.02))

	_stage.set_camera_cue(&"cam_window", false)
	_subtitle_ui.show_line("下一站，巷口。", "", false)
	await _hold_sec(2.0, Vector2(-0.08, 0.02), Vector2(0.14, -0.04))

	_subtitle_ui.clear(false)
	_stage.apply_stage_cue(&"cue_mood_store")
	_stage.set_camera_cue(&"cam_wide", false)
	if _condensation_painter != null:
		_condensation_painter.reset_fog(true)
		_stage.set_condensation_wipe_mask(_condensation_painter.get_texture())

	# Trace condensation wipe and simultaneously record into GestureMemoryRibbon for Act IV replay
	_gesture_ribbon.begin_recording(&"prologue_glass_wipe", &"scene_01_rain_commute_store")
	await _animate_condensation_wipe_with_ribbon(3.2)
	_gesture_ribbon.finish_recording(true)
	_stage.set_prop_state(&"prop_fog_glass", &"cleared")

	_play_dialogue_clip(VOICE_P0_CLERK_HEAT, false)
	_subtitle_ui.show_line("饭团要加热吗", "店员", false)
	await _hold_sec(2.2, Vector2(-0.10, -0.03), Vector2(0.06, 0.02))

	_choices_ui.present_items(
		[&"P0_2_03_HEAT", &"P0_2_03_COLD", &"P0_2_03_DRINK"],
		["加热再吃", "拿冷的走", "多带热饮"],
		false
	)
	_choices_ui.focus_first_pill()
	await _hold_sec(2.4, Vector2(0.06, 0.02), Vector2(0.14, 0.03))

	_play_ui_sfx(&"sfx_paper_rustle")
	_choices_ui.dismiss(false)
	_stage.set_prop_state(&"prop_riceball", &"hot")
	_play_sfx(&"sfx_ceramic_tap")
	_play_dialogue_clip(VOICE_P0_CLERK_HOT, false)
	_subtitle_ui.show_line("好了，小心烫。", "店员", false)
	await _hold_sec(2.6, Vector2(0.14, 0.03), Vector2(0.0, -0.02))

	_subtitle_ui.clear(false)
	await _hold_sec(0.8, Vector2(0.0, -0.02), Vector2(0.0, 0.0))


# ------------------------------------------------------------------------------
# Section 3 (21.0s - 30.0s): Active story choice — Cross out the old habit
# ------------------------------------------------------------------------------
func _sec_03_active_story_choice() -> void:
	_mark("v10_03_active_story_choice")
	_demo_guide("第一幕 · 爱自己", "划掉“做完再吃”，或点下方等效按钮。选择后会出现专属回应。")
	_stage.transition_to(
		SceneStage25D.STAGE_NIGHT_DESK,
		{&"prop_desk_lamp": &"high", &"prop_noodle_bowl": &"hot", &"prop_phone": &"idle"},
		true,
		int(NarrativeTypes.LightingMood.WARM_LAMP)
	)
	_set_ambience(&"amb_room_warm", 1)
	_stage.set_camera_cue(&"cam_desk", true)
	_subtitle_ui.show_line("工作群又亮了。肚子也叫了。", "", true)
	_choices_ui.present_items(
		[&"A1_1_05_PHONE", &"A1_1_05_LAMP", &"A1_1_05_TV"],
		["扣下手机", "开台灯", "开小声电视"],
		true,
		{"choice_id": &"A1_1_05_PHONE", "phrase": "做完再吃"}
	)
	await _hold_sec(2.5, Vector2(-0.04, 0.02), Vector2(0.10, -0.01))
	await _stroke_phrase_choice()
	_choices_ui.dismiss(true)
	_stage.set_prop_state(&"prop_phone", &"face_down")
	_subtitle_ui.show_line("先吃饭。我去接壶水。", "", true)
	await _hold_sec(2.8, Vector2(0.10, -0.01), Vector2(0.0, 0.02))
	_subtitle_ui.clear(true)
	await _hold_sec(0.7, Vector2(0.0, 0.02), Vector2(0.0, 0.0))


# ------------------------------------------------------------------------------
# Section 3 (21.0s - 36.0s): Autonomous Free-Roam Exploration
# ------------------------------------------------------------------------------
func _sec_03_autonomous_free_roam(ledger: WarmthLedgerState) -> void:
	_mark("v10_03_autonomous_free_roam")
	_demo_guide("停留空间 · 在房间里听完回应", "点两个物件，听它们说完，再点“继续剧情”回到主线。")
	_stage.transition_to(
		SceneStage25D.STAGE_NIGHT_DESK,
		{&"prop_desk_lamp": &"high", &"prop_noodle_bowl": &"hot", &"prop_tangerine": &"peeled"},
		false,
		int(NarrativeTypes.LightingMood.WARM_LAMP)
	)
	_set_ambience(&"amb_room_warm", 1)
	_stage.apply_stage_cue(&"cue_mood_lamp")
	_stage.set_camera_cue(&"cam_desk", false)
	await _hold_sec(1.2, Vector2(-0.14, 0.04), Vector2(-0.04, 0.02))

	var roam_hotspots: Array[Dictionary] = [
		{"id": &"hs_desk_lamp", "label": "台灯", "anchor_norm": Vector2(0.62, 0.34), "tier": 0},
		{"id": &"hs_noodle_bowl", "label": "热汤面", "anchor_norm": Vector2(0.60, 0.62), "tier": 0},
		{"id": &"hs_phone", "label": "手机", "anchor_norm": Vector2(0.49, 0.65), "tier": 0},
		{"id": &"hs_rain_window", "label": "雨窗", "anchor_norm": Vector2(0.24, 0.42), "tier": 0},
	]
	_guidance_ui.set_hotspots(roam_hotspots)
	_guidance_ui.set_scene_location(SceneStage25D.STAGE_NIGHT_DESK, "23:47 · 出租屋书桌", false)
	_guidance_ui.set_free_roam_active(true, false)
	_corner_tray.set_phone_unread_count(1)
	_corner_tray.set_free_roam_active(true, false)
	await _hold_sec(2.0, Vector2(-0.04, 0.02), Vector2(0.08, -0.02))

	# Inspect hotspot 1: steaming noodle bowl
	_play_sfx(&"sfx_ceramic_tap")
	_guidance_ui.set_focused_hotspot(&"hs_noodle_bowl")
	_guidance_ui.mark_hotspot_inspected(&"hs_noodle_bowl", 1)
	_guidance_ui.show_whisper_at("热汤刚冒白气，先暖暖手。", Vector2(0.60, 0.56), &"hs_noodle_bowl")
	_subtitle_ui.show_line("先把手烤暖，剩下的明天再说。", "", false)
	await _hold_sec(3.8, Vector2(0.08, -0.02), Vector2(0.14, 0.02))

	# Inspect hotspot 2: rain window
	_play_ui_sfx(&"sfx_paper_rustle")
	_guidance_ui.set_focused_hotspot(&"hs_rain_window")
	_guidance_ui.mark_hotspot_inspected(&"hs_rain_window", 1)
	_guidance_ui.show_whisper_at("对面楼里还亮着两盏小灯。", Vector2(0.26, 0.40), &"hs_rain_window")
	_subtitle_ui.show_line("雨声敲在窗台，屋里很静。", "", false)
	await _hold_sec(3.8, Vector2(0.14, 0.02), Vector2(-0.10, 0.01))

	# Inspect hotspot 3: phone with unread message
	_guidance_ui.set_focused_hotspot(&"hs_phone")
	_guidance_ui.mark_hotspot_inspected(&"hs_phone", 1)
	_guidance_ui.show_whisper_at("手机屏幕亮了一下，有新语音。", Vector2(0.49, 0.59), &"hs_phone")
	_guidance_ui.set_advance_ready(true)
	_corner_tray.set_advance_ready(true)
	await _hold_sec(3.0, Vector2(-0.10, 0.01), Vector2(0.0, 0.0))

	_append_moment(
		ledger,
		&"mom_v10_free_roam",
		&"A1_FREE_ROAM",
		NarrativeTypes.EmotionalPillar.SELF_LOVE,
		SceneStage25D.STAGE_NIGHT_DESK,
		&"prop_noodle_bowl",
		"周五夜里拧亮台灯，慢慢看了一圈屋子，先吃一口热的。",
		&"anchor_night_radio_host"
	)
	_guidance_ui.clear_whisper(false)
	_subtitle_ui.clear(false)
	await _hold_sec(0.8, Vector2(0.0, 0.0), Vector2(0.04, 0.0))


# ------------------------------------------------------------------------------
# Section 4 (36.0s - 51.0s): WeChat Phone Drawer & Live Voice Note
# ------------------------------------------------------------------------------
func _sec_04_wechat_phone_and_voice_note(ledger: WarmthLedgerState) -> void:
	_mark("v10_04_wechat_voice_note")
	_demo_guide("第三幕 · 被人爱", "语音可以暂停，也可以安静放下手机。被照顾不需要立刻还回去。")
	_guidance_ui.set_modal_active(true, false)
	_corner_tray.set_modal_active(true, false)
	_corner_tray.clear_phone_unread()

	_play_ui_sfx(&"sfx_paper_rustle")
	_phone_ui.open_phone(&"", false)
	await _hold_sec(2.4, Vector2(0.04, 0.0), Vector2(0.10, -0.02))

	var visible_threads: Array[StringName] = _phone_ui.get_visible_thread_ids()
	if not visible_threads.is_empty():
		_phone_ui.select_thread(visible_threads[0])
	await _hold_sec(2.0, Vector2(0.10, -0.02), Vector2(0.04, 0.02))

	# Play real WeChat voice note with live animated waveform + 0:03 hesitation pause
	_play_wechat_voice_note(&"a3_vo_chen", &"chen_apo", VOICE_A3_CHEN)
	_subtitle_ui.show_line("保温桶先放你那儿。", "陈阿婆", false)
	await _hold_sec(3.0, Vector2(0.04, 0.02), Vector2(-0.06, 0.02))

	var audio: Node = _autoload("AudioStage")
	if audio != null and audio.has_method("pause_voice"):
		audio.call("pause_voice")
	await _hold_sec(1.4, Vector2(-0.06, 0.02), Vector2(-0.02, 0.01))

	if audio != null and audio.has_method("resume_voice"):
		audio.call("resume_voice")
	_subtitle_ui.show_line("别急着洗，楼道灯我叫人看了。", "陈阿婆", false)
	await _hold_sec(3.2, Vector2(-0.02, 0.01), Vector2(0.08, -0.01))

	# Equal-dignity quiet put-down of the phone
	_play_ui_sfx(&"sfx_paper_rustle")
	_phone_ui.choose_silent_reply()
	await _hold_sec(1.4, Vector2(0.08, -0.01), Vector2(0.0, 0.0))

	_stop_wechat_voice_note()
	_voice_ui.hide_bar(false)
	_phone_ui.close_phone(&"demo_next")
	_subtitle_ui.clear(false)
	_append_moment(
		ledger,
		&"mom_v10_wechat_voice",
		&"A3_DUSK_VOICE",
		NarrativeTypes.EmotionalPillar.BEING_LOVED,
		SceneStage25D.STAGE_DUSK_KITCHEN,
		&"prop_thermos",
		"听完陈阿婆那条语音，停在第三秒，安静扣下手机。",
		&"anchor_chen_apo"
	)
	await _hold_sec(1.2, Vector2(0.0, 0.0), Vector2(-0.04, 0.0))


# ------------------------------------------------------------------------------
# Section 5 (51.0s - 66.0s): 6-Station Vintage FM Radio Drawer
# ------------------------------------------------------------------------------
func _sec_05_late_night_radio_6_stations() -> void:
	_mark("v10_05_late_night_radio_6stations")
	_demo_guide("可选探索 · 旧收音机", "收音机、手机和手记是可选停留，不会替代主线。")
	_stage.transition_to(
		SceneStage25D.STAGE_DUSK_KITCHEN,
		{&"prop_thermos": &"hot", &"prop_warm_bag": &"hot"},
		false,
		int(NarrativeTypes.LightingMood.STEAM_DUSK)
	)
	_set_ambience(&"amb_room_warm", 2)
	await _hold_sec(1.2, Vector2(-0.04, 0.0), Vector2(0.04, 0.01))

	_play_sfx(&"sfx_lamp_click")
	_radio_ui.open_radio("")
	_radio_ui.set_powered(true)
	_radio_ui.set_playing(true)
	_corner_tray.set_radio_playing(true)
	_play_dialogue_clip(VOICE_A1_RADIO, true)
	await _hold_sec(3.4, Vector2(0.04, 0.01), Vector2(0.12, -0.02))

	# Tune across multiple FM stations so the glowing amber needle & captions visibly animate
	var station_count: int = _radio_ui.get_station_count()
	if station_count > 1:
		_play_ui_sfx(&"sfx_paper_rustle")
		_radio_ui.select_station(mini(2, station_count - 1), false)
		await _hold_sec(3.4, Vector2(0.12, -0.02), Vector2(-0.08, 0.02))
	if station_count > 3:
		_play_ui_sfx(&"sfx_paper_rustle")
		_radio_ui.select_station(mini(4, station_count - 1), false)
		_play_dialogue_clip(VOICE_P0_GUNING, true)
		await _hold_sec(3.8, Vector2(-0.08, 0.02), Vector2(0.06, 0.01))
	else:
		await _hold_sec(3.8, Vector2(-0.08, 0.02), Vector2(0.06, 0.01))

	_radio_ui.set_playing(false)
	_radio_ui.close_radio()
	_corner_tray.set_radio_playing(false)
	await _hold_sec(1.4, Vector2(0.06, 0.01), Vector2(0.0, 0.0))


# ------------------------------------------------------------------------------
# Section 6 (66.0s - 82.0s): Real-Time 3D Blender GLB Keepsake Workbench
# ------------------------------------------------------------------------------
func _sec_06_3d_glb_keepsake_workbench(ledger: WarmthLedgerState) -> void:
	_mark("v10_06_3d_glb_workbench")
	_demo_guide("留下具体的东西", "转一转物件，记住这次被照顾的细节。")
	_play_ui_sfx(&"sfx_paper_rustle")
	_workbench_3d.open_workbench("noodle_bowl_3d", false)
	_workbench_3d.set_inscription("热汤面碗", "周五夜里先吃一口热的。", "手作 3D 纪念物件")
	await _orbit_workbench_sec(4.8, 72.0, -6.0)

	_play_sfx(&"sfx_lamp_click")
	_workbench_3d.load_keepsake("desk_lamp_3d", "暖光小台灯", "2700K 的暖黄光，刚好照亮桌角。", "手作 3D 纪念物件")
	await _orbit_workbench_sec(4.8, 78.0, 5.0)

	_play_ui_sfx(&"sfx_paper_rustle")
	_workbench_3d.load_keepsake("vintage_radio_3d", "老式调频收音机", "雨夜六频道，轻轻陪着屋里。", "手作 3D 纪念物件")
	await _orbit_workbench_sec(4.8, 74.0, -4.0)

	_append_moment(
		ledger,
		&"mom_v10_workbench_3d",
		&"A3_WORKBENCH_3D",
		NarrativeTypes.EmotionalPillar.UNDERSTAND_LOVE,
		SceneStage25D.STAGE_DUSK_KITCHEN,
		&"prop_noodle_bowl",
		"在纪念工作台上慢慢转看留下的物件，每一件都带着余温。",
		&"anchor_chen_apo"
	)
	_workbench_3d.close_workbench()
	await _hold_sec(1.2, Vector2(0.0, 0.0), Vector2(0.0, 0.0))


# ------------------------------------------------------------------------------
# Section 7 (82.0s - 104.0s): Act IV Morning + 3D Wax-Seal + Golden Ribbon + Epilogue
# ------------------------------------------------------------------------------
func _sec_07_act4_wax_seal_ribbon_and_epilogue(ledger: WarmthLedgerState) -> void:
	_mark("v10_07_act4_wax_seal_ribbon_epilogue")
	_demo_guide("第四幕 · 爱别人", "最后留下你愿意说的一句话。故事从“先照顾自己”走到“把照顾递出去”。")
	_guidance_ui.set_free_roam_active(false, true)
	_corner_tray.set_free_roam_active(false, true)
	_pause_ui.set_corner_icon_visible(false)

	_stage.transition_to(
		SceneStage25D.STAGE_MORNING_WINDOW,
		{&"prop_hot_cup": &"hot", &"prop_tangerine": &"peeled"},
		false,
		int(NarrativeTypes.LightingMood.MORNING_SUN)
	)
	_set_ambience(&"amb_morning_breeze", 2)
	_stage.apply_stage_cue(&"cue_sunbeam_open")
	_stage.set_camera_cue(&"cam_window", false)
	await _hold_sec(2.0, Vector2(-0.18, 0.04), Vector2(0.06, -0.02))

	_subtitle_ui.show_line("雨停了。窗外亮起来了。", "", false)
	await _hold_sec(2.2, Vector2(0.06, -0.02), Vector2(0.18, -0.04))
	_subtitle_ui.clear(false)

	# 1) Act IV 3D Wax-Seal Stamp Ritual
	_mark("v10_07a_3d_wax_seal_ritual")
	_workbench_3d.open_workbench("heart_wax_seal_3d", true)
	_workbench_3d.enter_wax_seal_ritual("给明天留一份。")
	await _orbit_workbench_sec(2.0, 24.0, 0.0)
	_workbench_3d.begin_wax_seal_hold()
	await _hold_sec(1.8, Vector2(0.0, 0.0), Vector2(0.04, 0.0))
	_play_sfx(&"sfx_ceramic_tap")
	_workbench_3d.trigger_wax_seal_tap()
	await _hold_sec(2.2, Vector2(0.04, 0.0), Vector2(0.0, 0.0))
	_workbench_3d.close_workbench()

	# 2) Golden Gesture Memory Ribbon shimmering across the sunlit morning window
	_mark("v10_07b_golden_gesture_ribbon")
	_gesture_ribbon.start_morning_replay(true, true)
	var ribbon_frames: int = int(roundf(4.2 * float(_fps)))
	var dt: float = 1.0 / float(_fps)
	for i: int in range(ribbon_frames):
		_gesture_ribbon.step_replay(dt)
		var t: float = float(i) / float(maxi(ribbon_frames - 1, 1))
		_set_parallax_pointer(Vector2(lerpf(-0.14, 0.16, t), lerpf(0.02, -0.03, t)))
		await _step_frames(1)

	# 3) Epilogue Letter Composer (warm cotton paper + lived stickers + personal closing phrase)
	_mark("v10_07c_epilogue_letter_composer")
	_play_ui_sfx(&"sfx_paper_rustle")
	var phrase_options: Array[String] = [
		"明天见。",
		"今晚先睡，明早喝杯温水。",
		"我收到了。",
		"先吃口热的。",
		"我还在。",
	]
	_epilogue_composer.open_composer(ledger, "明天见。", phrase_options)
	await _hold_sec(2.2, Vector2(0.0, 0.0), Vector2(0.05, 0.0))
	_epilogue_composer.select_paper_tone(V10EpilogueLetterComposer.TONE_SUNLIT_RICE)
	_play_ui_sfx(&"sfx_paper_rustle")
	await _hold_sec(2.6, Vector2(0.05, 0.0), Vector2(-0.05, 0.0))
	_epilogue_composer.close_composer()
	await _hold_sec(0.8, Vector2(-0.05, 0.0), Vector2(0.0, 0.0))

	# 4) Equal-Dignity Sunlit Finale Exits
	_mark("v10_07d_finale_equal_exits")
	_finale_ui.start_montage(ledger, "明天见。", phrase_options)
	_finale_ui.skip_to_exits()
	_play_ui_sfx(&"sfx_paper_rustle")
	await _hold_sec(3.4, Vector2(0.10, -0.02), Vector2(-0.06, 0.02))


func _animate_condensation_wipe_with_ribbon(duration_sec: float) -> void:
	var total_frames: int = maxi(1, int(roundf(duration_sec * float(_fps))))
	var prev_uv: Vector2 = Vector2(0.22, 0.58)
	_gesture_ribbon.record_point_norm(prev_uv)
	for step_idx: int in range(total_frames):
		var progress: float = float(step_idx + 1) / float(total_frames)
		var next_uv: Vector2 = Vector2(
			lerpf(0.22, 0.78, progress),
			0.56 - 0.14 * sin(progress * PI) + 0.04 * sin(progress * TAU * 1.5)
		)
		if _condensation_painter != null:
			_condensation_painter.paint_stroke_uv(prev_uv, next_uv, 66.0, 0.92)
			_condensation_painter.flush_texture()
			_stage.set_condensation_wipe_mask(_condensation_painter.get_texture())
		if step_idx % 3 == 0:
			_gesture_ribbon.record_point_norm(next_uv)
		prev_uv = next_uv
		_set_parallax_pointer(Vector2(lerpf(-0.12, 0.14, progress), 0.02))
		await _step_frames(1)


func _stroke_phrase_choice() -> void:
	await _step_frames(2)
	var phrase: Control = _choices_ui.find_child("PhraseStroke", true, false) as Control
	if phrase == null or not phrase.is_visible_in_tree():
		return
	var rect: Rect2 = phrase.get_global_rect()
	var start_pos := Vector2(rect.position.x + 5.0, rect.get_center().y)
	var end_pos := Vector2(rect.end.x - 5.0, rect.get_center().y)
	_push_mouse_button(start_pos, true)
	var steps: int = 18
	for i: int in range(steps):
		var t: float = float(i + 1) / float(steps)
		var pos := start_pos.lerp(end_pos, t)
		var motion := InputEventMouseMotion.new()
		motion.position = pos
		motion.global_position = pos
		motion.relative = pos - (start_pos if i == 0 else start_pos.lerp(end_pos, float(i) / float(steps)))
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion, true)
		await _step_frames(1)
	_push_mouse_button(end_pos, false)


func _push_mouse_button(position: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	event.global_position = position
	event.pressed = pressed
	root.push_input(event, true)


func _orbit_workbench_sec(seconds: float, total_yaw_deg: float, total_pitch_deg: float) -> void:
	var frame_count: int = maxi(1, int(roundf(seconds * float(_fps))))
	var yaw_step: float = total_yaw_deg / float(frame_count)
	var pitch_step: float = total_pitch_deg / float(frame_count)
	for _i: int in range(frame_count):
		_workbench_3d.orbit_by(yaw_step, pitch_step)
		await _step_frames(1)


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


func _play_wechat_voice_note(cue_id: StringName, speaker_key: StringName, res_path: String) -> void:
	var audio: Node = _autoload("AudioStage")
	if audio == null or not audio.has_method("play_voice"):
		return
	var cue: VoiceCue = VoiceCue.new()
	cue.cue_id = cue_id
	cue.character_voice_key = speaker_key
	cue.role_pool = speaker_key
	cue.stream_path = res_path
	cue.bus_name = AudioBusNames.VOICE_CLOSE
	cue.volume_db = -1.5
	audio.call("play_voice", cue, NarrativeTypes.DialectAffinity.MANDARIN, DEFAULT_CAST_SEED)


func _stop_wechat_voice_note() -> void:
	var audio: Node = _autoload("AudioStage")
	if audio != null and audio.has_method("stop_voice"):
		audio.call("stop_voice")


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


func _load_audio_stream(res_path: String) -> AudioStream:
	if ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is AudioStream:
			return res as AudioStream
	if FileAccess.file_exists(res_path):
		if res_path.ends_with(".ogg"):
			return AudioStreamOggVorbis.load_from_file(res_path)
		if res_path.ends_with(".wav"):
			return AudioStreamWAV.load_from_file(res_path)
	return null


func _reset_all_overlays(immediate: bool) -> void:
	_title_ui.hide_screen(immediate)
	_subtitle_ui.clear(immediate)
	_choices_ui.dismiss(immediate)
	_voice_ui.hide_bar(immediate)
	_journal_ui.close_journal()
	_finale_ui.dismiss_montage()
	_pause_ui.close_menu()
	_guidance_ui.set_free_roam_active(false, immediate)
	_corner_tray.set_free_roam_active(false, immediate)
	_phone_ui.close_phone(&"reset")
	_radio_ui.close_radio()
	_workbench_3d.close_workbench()
	_gesture_ribbon.stop_morning_replay(immediate)
	_epilogue_composer.close_composer()
	if _demo_guide_root != null:
		_demo_guide_root.visible = true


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
	for _tick: int in range(frame_count):
		await process_frame
		_frame_cursor += 1


func _create_demo_ledger() -> WarmthLedgerState:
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


func _ensure_demo_guide() -> void:
	if _demo_guide_root != null and is_instance_valid(_demo_guide_root):
		return
	_demo_guide_root = Control.new()
	_demo_guide_root.name = "GameplayDemoGuide"
	_demo_guide_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_demo_guide_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_demo_guide_root.z_index = 200
	_hud_layer.add_child(_demo_guide_root)

	var panel := PanelContainer.new()
	panel.position = Vector2(30.0, 26.0)
	panel.size = Vector2(520.0, 92.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.11, 0.78)
	style.border_color = Color(0.95, 0.71, 0.43, 0.70)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	panel.add_theme_stylebox_override("panel", style)
	_demo_guide_root.add_child(panel)

	_demo_guide_label = Label.new()
	_demo_guide_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_demo_guide_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_demo_guide_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_demo_guide_label.add_theme_font_size_override("font_size", 17)
	_demo_guide_label.add_theme_color_override("font_color", Color("fff4df"))
	_demo_guide_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.04, 0.75))
	_demo_guide_label.add_theme_constant_override("shadow_offset_x", 1)
	_demo_guide_label.add_theme_constant_override("shadow_offset_y", 1)
	panel.add_child(_demo_guide_label)


func _demo_guide(chapter: String, instruction: String) -> void:
	if _demo_guide_label == null:
		return
	_demo_guide_label.text = "%s\n%s\n爱自己  →  理解爱  →  被人爱  →  爱别人" % [chapter, instruction]


func _record_error(message: String) -> void:
	_errors.append(message)
	push_error("V10 DEMO ERROR: " + message)


func _cleanup_and_quit(exit_code: int) -> void:
	if _dialogue_player != null and is_instance_valid(_dialogue_player):
		_dialogue_player.stop()
	if _diegetic_player != null and is_instance_valid(_diegetic_player):
		_diegetic_player.stop()

	for v10_node: Node in _spawned_v10_nodes:
		if v10_node != null and is_instance_valid(v10_node):
			if v10_node.has_method("prepare_shutdown"):
				v10_node.call("prepare_shutdown")
			v10_node.queue_free()
	_spawned_v10_nodes.clear()

	var audio: Node = _autoload("AudioStage")
	if audio != null and audio.has_method("prepare_shutdown"):
		audio.call("prepare_shutdown")
	var story: Node = _autoload("StoryRuntime")
	if story != null and story.has_method("prepare_shutdown"):
		story.call("prepare_shutdown")
	if _main_node != null and is_instance_valid(_main_node):
		_main_node.prepare_shutdown()
		_main_node.queue_free()
	await _step_frames(2)
	_finish_and_quit(exit_code)


func _finish_and_quit(exit_code: int) -> void:
	var report: Dictionary = {
		"script": "res://tools/record_v10_demo.gd",
		"verdict": "PASS" if (exit_code == 0 and _errors.is_empty()) else "FAIL",
		"fps": _fps,
		"total_frames": _frame_cursor,
		"duration_sec": snappedf(float(_frame_cursor) / float(_fps), 0.02),
		"display_server": DisplayServer.get_name(),
		"gpu_adapter": RenderingServer.get_video_adapter_name(),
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
