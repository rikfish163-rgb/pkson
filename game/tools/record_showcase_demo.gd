# res://tools/record_showcase_demo.gd
# Deterministic Godot 4.8 Movie Maker showcase driver for 《给明天留一份》 (Save Some for Tomorrow).
# Boots REAL res://scenes/main.tscn and drives a curated ~69-second emotional showcase slice
# at fixed 30 FPS for --write-movie capture with synced real Chinese voices, ambience, and SFX:
#   00.0s - 05.0s  Title Screen (给明天留一份 — scene_00_title_warm_window)
#   05.0s - 24.5s  Prologue (rain bus -> convenience store glass wipe -> WeChat voice note -> hallway porridge)
#   24.5s - 36.0s  Act I: Self-Love (2700K warm lamp, hot meal, night radio, peeling tangerine)
#   36.0s - 46.0s  Act II: Understanding Love (hallway outage warm encounter & lights returning)
#   46.0s - 57.0s  Act III: Being Loved (dusk doorway & Chen Apo live-waveform WeChat voice note with 0:03 pause)
#   57.0s - 69.5s  Act IV: Loving Others (open morning window sunbeam & keepsake finale montage + equal exits)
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
const VOICE_A2_CHILD: String = "res://assets/audio/voices/lines/a2_child_corridor.ogg"
const VOICE_A2_CHEN: String = "res://assets/audio/voices/lines/a2_chen_garlic.ogg"
const VOICE_A2_TEEN: String = "res://assets/audio/voices/lines/a2_teen_corridor.ogg"
const VOICE_A3_CHEN: String = "res://assets/audio/voices/lines/a3_vo_chen.ogg"

var _fps: int = DEFAULT_FPS
var _manifest_path: String = ""
var _frame_cursor: int = 0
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
var _dialogue_player: AudioStreamPlayer = null
var _diegetic_player: AudioStreamPlayer = null
var _timeline_marks: Array[Dictionary] = []
var _errors: Array[String] = []


func _initialize() -> void:
	_parse_args()
	_configure_window()
	_mount_main_scene()
	call_deferred("_run_showcase")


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


func _run_showcase() -> void:
	if _main_node == null:
		_finish_and_quit(1)
		return

	await _step_frames(2)

	if not _bind_scene_nodes():
		_cleanup_and_quit(1)
		return

	_setup_showcase_audio_players()
	_configure_showcase_settings()

	var ledger: WarmthLedgerState = _create_showcase_ledger()

	await _play_act0_title()
	await _play_prologue_rain_bus()
	await _play_prologue_store_wipe()
	await _play_prologue_wechat_voice_note()
	await _play_prologue_hallway_porridge(ledger)
	await _play_act1_warm_meal_and_tangerine(ledger)
	await _play_act2_hallway_outage(ledger)
	await _play_act3_dusk_voice_note(ledger)
	await _play_act4_morning_window_and_finale(ledger)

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


func _setup_showcase_audio_players() -> void:
	_dialogue_player = AudioStreamPlayer.new()
	_dialogue_player.name = "ShowcaseDialogueVoice"
	_dialogue_player.bus = AudioBusNames.VOICE_CLOSE
	_dialogue_player.volume_db = -1.5
	_main_node.add_child(_dialogue_player)

	_diegetic_player = AudioStreamPlayer.new()
	_diegetic_player.name = "ShowcaseDiegeticVoice"
	_diegetic_player.bus = AudioBusNames.VOICE_DIEGETIC
	_diegetic_player.volume_db = -3.0
	_main_node.add_child(_diegetic_player)


func _configure_showcase_settings() -> void:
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


func _play_act0_title() -> void:
	_mark("act0_title_warm_window")
	_reset_overlays(true)
	_stage.load_stage(SceneStage25D.STAGE_TITLE, {}, int(NarrativeTypes.LightingMood.WARM_LAMP))
	_set_ambience(&"amb_rain_night", 0)
	_title_ui.render(false, "给明天留一份", "进入", "继续", "Save Some for Tomorrow")
	_title_ui.show_screen(false, false)
	await _hold_sec(3.8, Vector2(-0.18, -0.05), Vector2(0.18, 0.05))
	_play_ui_sfx(&"sfx_paper_rustle")
	_title_ui.hide_screen(false)
	await _hold_sec(1.2, Vector2(0.18, 0.05), Vector2(0.0, 0.0))


func _play_prologue_rain_bus() -> void:
	_mark("prologue_rain_bus")
	_reset_overlays(false)
	_pause_ui.set_corner_icon_visible(true)
	_stage.transition_to(SceneStage25D.STAGE_COMMUTE_STORE, {}, false, int(NarrativeTypes.LightingMood.RAIN_NIGHT))
	_set_ambience(&"amb_rain_night", 0)
	await _hold_sec(1.0, Vector2(-0.22, 0.04), Vector2(-0.08, 0.02))

	_stage.set_camera_cue(&"cam_window", false)
	_subtitle_ui.show_line("下一站，巷口。", "", false)
	await _hold_sec(1.5, Vector2(-0.08, 0.02), Vector2(0.14, -0.04))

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


func _play_prologue_store_wipe() -> void:
	_mark("prologue_store_condensation_wipe")
	_subtitle_ui.clear(false)
	_stage.apply_stage_cue(&"cue_mood_store")
	_stage.set_camera_cue(&"cam_wide", false)

	if _condensation_painter != null:
		_condensation_painter.reset_fog(true)
		_stage.set_condensation_wipe_mask(_condensation_painter.get_texture())

	await _animate_condensation_wipe(2.1)
	_stage.set_prop_state(&"prop_fog_glass", &"cleared")

	_play_dialogue_clip(VOICE_P0_CLERK_HEAT, false)
	_subtitle_ui.show_line("饭团要加热吗", "店员", false)
	await _hold_sec(1.2, Vector2(-0.10, -0.03), Vector2(0.06, 0.02))

	_choices_ui.present_items(
		[&"P0_2_03_HEAT", &"P0_2_03_COLD", &"P0_2_03_DRINK"],
		["加热再吃", "拿冷的走", "多带热饮"],
		false
	)
	_choices_ui.focus_first_pill()
	await _hold_sec(1.2, Vector2(0.06, 0.02), Vector2(0.14, 0.03))

	_play_ui_sfx(&"sfx_paper_rustle")
	_choices_ui.dismiss(false)
	_stage.set_prop_state(&"prop_riceball", &"hot")
	_play_sfx(&"sfx_ceramic_tap")
	_play_dialogue_clip(VOICE_P0_CLERK_HOT, false)
	_subtitle_ui.show_line("好了，小心烫。", "店员", false)
	await _hold_sec(1.8, Vector2(0.14, 0.03), Vector2(0.0, -0.02))


func _play_prologue_wechat_voice_note() -> void:
	_mark("prologue_wechat_voice_note")
	_subtitle_ui.clear(false)
	_stage.apply_stage_cue(&"cue_mood_rain")
	_stage.set_camera_cue(&"cam_closeup", false)
	await _hold_sec(0.4, Vector2(0.0, -0.02), Vector2(-0.08, 0.0))

	_play_wechat_voice_note(&"p0_voice_guning", &"xiaogu", VOICE_P0_GUNING)
	_subtitle_ui.show_line("到了回我一声。", "顾宁", false)
	await _hold_sec(1.9, Vector2(-0.08, 0.0), Vector2(0.08, 0.03))

	_subtitle_ui.show_line("不急。我先去热个饭。", "顾宁", false)
	await _hold_sec(2.4, Vector2(0.08, 0.03), Vector2(0.16, -0.02))

	_stop_wechat_voice_note()
	_voice_ui.hide_bar(false)
	_subtitle_ui.clear(false)
	await _hold_sec(0.5, Vector2(0.16, -0.02), Vector2(0.0, 0.0))


func _play_prologue_hallway_porridge(ledger: WarmthLedgerState) -> void:
	_mark("prologue_hallway_porridge")
	_stage.transition_to(
		SceneStage25D.STAGE_HALLWAY_AWNING,
		{&"prop_warm_bag": &"hot"},
		false,
		int(NarrativeTypes.LightingMood.RAIN_NIGHT)
	)
	_set_ambience(&"amb_room_warm", 1)
	_stage.set_camera_cue(&"cam_door", false)
	await _hold_sec(0.8, Vector2(-0.15, 0.04), Vector2(-0.04, 0.02))

	_play_sfx(&"sfx_ceramic_tap")
	_stage.set_prop_state(&"prop_warm_bag", &"hot")
	_subtitle_ui.show_line("阿珍多盛了一盒。不饿就明早再喝。", "", false)
	await _hold_sec(2.7, Vector2(-0.04, 0.02), Vector2(0.12, -0.04))

	_append_moment(
		ledger,
		&"mom_00_porridge",
		&"P0_DOOR",
		NarrativeTypes.EmotionalPillar.BEING_LOVED,
		SceneStage25D.STAGE_HALLWAY_AWNING,
		&"prop_warm_bag",
		"楼道门把上的姜粥还热着，阿珍留了纸条。",
		&"anchor_azhen"
	)
	_subtitle_ui.clear(false)
	await _hold_sec(0.5, Vector2(0.12, -0.04), Vector2(0.0, 0.0))


func _play_act1_warm_meal_and_tangerine(ledger: WarmthLedgerState) -> void:
	_mark("act1_warm_meal_and_tangerine")
	_stage.transition_to(
		SceneStage25D.STAGE_NIGHT_DESK,
		{&"prop_desk_lamp": &"low", &"prop_phone": &"idle"},
		false,
		int(NarrativeTypes.LightingMood.RAIN_NIGHT)
	)
	_set_ambience(&"amb_rain_night", 1)
	await _hold_sec(0.9, Vector2(-0.14, 0.05), Vector2(-0.06, 0.02))

	_subtitle_ui.show_line("23:47。", "", false)
	await _hold_sec(1.1, Vector2(-0.06, 0.02), Vector2(0.0, 0.0))

	_play_sfx(&"sfx_lamp_click")
	_stage.set_prop_state(&"prop_desk_lamp", &"high")
	_stage.set_prop_state(&"prop_phone", &"face_down")
	_stage.apply_stage_cue(&"cue_mood_lamp")
	_stage.set_camera_cue(&"cam_desk", false)
	await _hold_sec(1.1, Vector2(0.0, 0.0), Vector2(0.10, -0.03))

	_play_sfx(&"sfx_ceramic_tap")
	_stage.set_prop_state(&"prop_noodle_bowl", &"hot")
	_stage.set_prop_state(&"prop_hot_cup", &"hot")
	_play_dialogue_clip(VOICE_A1_RADIO, true)
	_subtitle_ui.show_line("先把手烤暖，剩下的明天再说。", "", false)
	await _hold_sec(3.4, Vector2(0.10, -0.03), Vector2(-0.10, 0.02))

	_stage.set_prop_state(&"prop_tangerine", &"peeled")
	_choices_ui.present_items(
		[&"A1_3_04_WEDGE", &"A1_3_04_BOWL", &"A1_3_04_REST"],
		["留一瓣", "放回碗里", "先搁着"],
		false
	)
	_choices_ui.focus_first_pill()
	await _hold_sec(1.7, Vector2(-0.10, 0.02), Vector2(0.08, 0.03))

	_play_ui_sfx(&"sfx_paper_rustle")
	_choices_ui.dismiss(false)
	_subtitle_ui.show_line("剥完橘子，给明天留一瓣。", "", false)
	await _hold_sec(2.4, Vector2(0.08, 0.03), Vector2(0.18, -0.02))

	_append_moment(
		ledger,
		&"mom_01_warm_bowl",
		&"A1_HOT_MEAL",
		NarrativeTypes.EmotionalPillar.SELF_LOVE,
		SceneStage25D.STAGE_NIGHT_DESK,
		&"prop_noodle_bowl",
		"周五夜里拧亮台灯，先吃一口热的，给明天留一瓣橘子。",
		&"anchor_night_radio_host"
	)
	_subtitle_ui.clear(false)
	await _hold_sec(0.5, Vector2(0.18, -0.02), Vector2(0.0, 0.0))


func _play_act2_hallway_outage(ledger: WarmthLedgerState) -> void:
	_mark("act2_hallway_outage_warm_scene")
	_stage.transition_to(
		SceneStage25D.STAGE_HALLWAY_AWNING,
		{&"prop_warm_bag": &"hot"},
		false,
		int(NarrativeTypes.LightingMood.RAIN_NIGHT)
	)
	_set_ambience(&"amb_room_warm", 1)
	_stage.set_camera_cue(&"cam_stool", false)
	await _hold_sec(0.8, Vector2(-0.18, 0.04), Vector2(-0.08, 0.01))

	_play_dialogue_clip(VOICE_A2_CHILD, true)
	_subtitle_ui.show_line("停电了，应急灯亮了。", "", false)
	await _hold_sec(2.4, Vector2(-0.08, 0.01), Vector2(0.06, -0.03))

	_play_dialogue_clip(VOICE_A2_CHEN, false)
	_subtitle_ui.show_line("帮我看看这袋蒜，坏了就扔。蒜你拿两瓣。", "陈阿婆", false)
	await _hold_sec(3.7, Vector2(0.06, -0.03), Vector2(0.16, 0.02))

	_choices_ui.present_items(
		[&"A2_3_07_LEAVE", &"A2_3_07_BAG"],
		["留下两瓣", "装进袋里"],
		false
	)
	_choices_ui.focus_first_pill()
	await _hold_sec(1.2, Vector2(0.16, 0.02), Vector2(0.04, 0.01))

	_play_ui_sfx(&"sfx_paper_rustle")
	_choices_ui.dismiss(false)
	_play_sfx(&"sfx_lamp_click")
	_stage.apply_stage_cue(&"cue_mood_lamp")
	_play_dialogue_clip(VOICE_A2_TEEN, true)
	_subtitle_ui.show_line("二十分钟，来电了。", "", false)
	await _hold_sec(1.8, Vector2(0.04, 0.01), Vector2(-0.06, -0.02))

	_append_moment(
		ledger,
		&"mom_02_outage_chen",
		&"A2_R1_CHEN",
		NarrativeTypes.EmotionalPillar.UNDERSTAND_LOVE,
		SceneStage25D.STAGE_HALLWAY_AWNING,
		&"prop_warm_bag",
		"停电二十分钟，在楼道台阶上陪陈阿婆分完蒜瓣。",
		&"anchor_chen_apo"
	)
	_subtitle_ui.clear(false)
	await _hold_sec(0.4, Vector2(-0.06, -0.02), Vector2(0.0, 0.0))


func _play_act3_dusk_voice_note(ledger: WarmthLedgerState) -> void:
	_mark("act3_dusk_voice_note_live_waveform")
	_stage.transition_to(
		SceneStage25D.STAGE_DUSK_KITCHEN,
		{&"prop_thermos": &"hot", &"prop_warm_bag": &"hot"},
		false,
		int(NarrativeTypes.LightingMood.STEAM_DUSK)
	)
	_set_ambience(&"amb_room_warm", 2)
	_stage.set_camera_cue(&"cam_table", false)
	await _hold_sec(1.0, Vector2(-0.16, -0.04), Vector2(-0.04, 0.0))

	_subtitle_ui.show_line("傍晚门把上的保温桶，还留着余温。", "", false)
	await _hold_sec(1.5, Vector2(-0.04, 0.0), Vector2(0.04, 0.02))

	_stage.set_camera_cue(&"cam_closeup", false)
	_play_wechat_voice_note(&"a3_vo_chen", &"chen_apo", VOICE_A3_CHEN)
	_subtitle_ui.show_line("保温桶先放你那儿。", "陈阿婆", false)
	await _hold_sec(2.6, Vector2(0.04, 0.02), Vector2(0.14, 0.03))

	# Authentic 0:03 WeChat voice-note hesitation pause beat.
	var audio: Node = _autoload("AudioStage")
	if audio != null and audio.has_method("pause_voice"):
		audio.call("pause_voice")
	await _hold_sec(1.0, Vector2(0.14, 0.03), Vector2(0.10, 0.02))

	if audio != null and audio.has_method("resume_voice"):
		audio.call("resume_voice")
	_subtitle_ui.show_line("别急着洗。", "陈阿婆", false)
	await _hold_sec(1.4, Vector2(0.10, 0.02), Vector2(-0.04, -0.01))

	_subtitle_ui.show_line("楼道灯我叫人看了，你慢慢走。", "陈阿婆", false)
	await _hold_sec(2.4, Vector2(-0.04, -0.01), Vector2(-0.14, -0.03))

	_stop_wechat_voice_note()
	_voice_ui.hide_bar(false)
	if audio != null and audio.has_method("begin_silence_window"):
		audio.call("begin_silence_window", 2.6)
	_subtitle_ui.clear(false)

	_append_moment(
		ledger,
		&"mom_03_dusk_voice",
		&"A3_DUSK_RETURN",
		NarrativeTypes.EmotionalPillar.BEING_LOVED,
		SceneStage25D.STAGE_DUSK_KITCHEN,
		&"prop_thermos",
		"傍晚听完陈阿婆那条语音，停在第三秒，外头雨声刚落下来。",
		&"anchor_chen_apo"
	)
	await _hold_sec(1.0, Vector2(-0.14, -0.03), Vector2(0.0, 0.0))


func _play_act4_morning_window_and_finale(ledger: WarmthLedgerState) -> void:
	_mark("act4_morning_open_window")
	_stage.transition_to(
		SceneStage25D.STAGE_MORNING_WINDOW,
		{&"prop_hot_cup": &"hot", &"prop_tangerine": &"peeled"},
		false,
		int(NarrativeTypes.LightingMood.MORNING_SUN)
	)
	_set_ambience(&"amb_morning_breeze", 2)
	_stage.apply_stage_cue(&"cue_sunbeam_open")
	_stage.set_camera_cue(&"cam_window", false)
	await _hold_sec(1.0, Vector2(-0.20, 0.05), Vector2(0.0, 0.0))

	_subtitle_ui.show_line("雨停了。窗外亮起来了。", "", false)
	await _hold_sec(2.4, Vector2(0.0, 0.0), Vector2(0.22, -0.05))

	_subtitle_ui.clear(false)
	_pause_ui.set_corner_icon_visible(false)
	_mark("act4_keepsake_finale_montage")

	var phrase_options: Array[String] = [
		"明天见。",
		"我还在。",
		"谢谢你。",
		"我收到了。",
		"先睡。",
	]
	_finale_ui.start_montage(ledger, "明天见。", phrase_options)

	# Drive the 22s 3-beat visual match-cut montage smoothly over ~5.5s (4x cadence: 1x _process + 3x advance_time).
	var montage_frames: int = int(roundf(5.5 * float(_fps)))
	var extra_step_sec: float = 3.0 / float(_fps)
	for frame_idx: int in range(montage_frames):
		if _finale_ui.is_montage_completed():
			break
		_finale_ui.advance_time(extra_step_sec)
		await _step_frames(1)

	if not _finale_ui.is_montage_completed():
		_finale_ui.skip_to_exits()

	_mark("act4_keepsake_equal_exits")
	_play_ui_sfx(&"sfx_paper_rustle")
	await _hold_sec(3.6, Vector2(0.12, -0.03), Vector2(-0.08, 0.02))


func _animate_condensation_wipe(duration_sec: float) -> void:
	var total_frames: int = maxi(1, int(roundf(duration_sec * float(_fps))))
	var prev_uv: Vector2 = Vector2(0.24, 0.58)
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
		prev_uv = next_uv
		_set_parallax_pointer(Vector2(lerpf(-0.12, 0.14, progress), 0.02))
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


func _reset_overlays(immediate: bool) -> void:
	_title_ui.hide_screen(immediate)
	_subtitle_ui.clear(immediate)
	_choices_ui.dismiss(immediate)
	_voice_ui.hide_bar(immediate)
	_journal_ui.close_journal()
	_finale_ui.dismiss_montage()
	_pause_ui.close_menu()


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
	push_error("SHOWCASE ERROR: " + message)


func _cleanup_and_quit(exit_code: int) -> void:
	if _dialogue_player != null and is_instance_valid(_dialogue_player):
		_dialogue_player.stop()
	if _diegetic_player != null and is_instance_valid(_diegetic_player):
		_diegetic_player.stop()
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
		"script": "res://tools/record_showcase_demo.gd",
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
