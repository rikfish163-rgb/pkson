# res://tools/capture_v10_gallery.gd
# RTX 3070 Vulkan 24-frame live GPU gallery capture driver for 《给明天留一份》 v10.0.
# Boots REAL res://scenes/main.tscn and captures 24 live 1280x720 PNGs to:
#   /home/dianrobot/pkson/build/v10/gallery/
# along with:
#   - gpu_capture_manifest.json
#   - ui_layout_dump.json
#   - gallery_manifest.json
#
# Run (RTX 3070 Vulkan via Xvfb):
#   VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/nvidia_icd.json \
#     xvfb-run -a -s "-screen 0 1280x720x24" \
#     timeout 120 /home/dianrobot/.local/bin/godot \
#     --audio-driver Dummy --rendering-driver vulkan \
#     --path /home/dianrobot/pkson/game \
#     --script res://tools/capture_v10_gallery.gd -- --memory-only
extends SceneTree

const MAIN_SCENE_PATH: String = "res://scenes/main.tscn"
const DEFAULT_GALLERY_DIR: String = "/home/dianrobot/pkson/build/v10/gallery"
const TARGET_WIDTH: int = 1280
const TARGET_HEIGHT: int = 720
const SETTLE_FRAMES: int = 5
const TARGET_SHOT_COUNT: int = 24

const V10_SCENE_IDS: Array[String] = [
	"scene_00_title_warm_window",
	"scene_01_rain_commute_store",
	"scene_02_apt_night_desk",
	"scene_03_hallway_outage_awning",
	"scene_04_dusk_doorway_kitchen",
	"scene_05_morning_open_window",
	"scene_06_rainy_balcony_pothos",
	"scene_07_alley_parcel_bench",
	"scene_08_midnight_kitchen_corner",
	"scene_09_keepsake_desk_workbench",
]

const V10_SCRIPT_PATHS: Dictionary = {
	"v10_content_registry": "res://scripts/v10/v10_content_registry.gd",
	"free_roam_director": "res://scripts/v10/free_roam_director.gd",
	"diegetic_guidance_overlay": "res://scripts/v10/diegetic_guidance_overlay.gd",
	"wechat_phone_panel": "res://scripts/v10/wechat_phone_panel.gd",
	"late_night_radio_panel": "res://scripts/v10/late_night_radio_panel.gd",
	"keepsake_3d_workbench": "res://scripts/v10/keepsake_3d_workbench.gd",
	"gesture_memory_ribbon": "res://scripts/v10/gesture_memory_ribbon.gd",
	"free_roam_corner_tray": "res://scripts/v10/free_roam_corner_tray.gd",
	"rich_dialogue_presenter": "res://scripts/v10/rich_dialogue_presenter.gd",
	"ambient_micro_events": "res://scripts/v10/ambient_micro_events.gd",
	"v10_scene_map_drawer": "res://scripts/v10/v10_scene_map_drawer.gd",
	"v10_epilogue_letter_composer": "res://scripts/v10/v10_epilogue_letter_composer.gd",
}

var _passed: int = 0
var _failed: int = 0
var _pending: int = 0
var _failures: Array[String] = []
var _pending_items: Array[String] = []
var _shots: Array[Dictionary] = []
var _ui_layout_frames: Dictionary = {}
var _out_dir: String = DEFAULT_GALLERY_DIR
var _strict_v10: bool = false

var _v10_inventory: Dictionary = {}
var _v10_widgets: Dictionary = {}
var _spawned_v10_nodes: Array[Node] = []
var _plate_override_layer: CanvasLayer = null
var _plate_override_rect: TextureRect = null


func _initialize() -> void:
	_parse_args()
	call_deferred("_run_capture")


func _parse_args() -> void:
	var args: PackedStringArray = OS.get_cmdline_args()
	args.append_array(OS.get_cmdline_user_args())
	var i: int = 0
	while i < args.size():
		var arg: String = args[i]
		if arg == "--out-dir" and i + 1 < args.size():
			_out_dir = args[i + 1]
			i += 1
		elif arg.begins_with("--out-dir="):
			_out_dir = arg.substr("--out-dir=".length())
		elif arg == "--strict-v10":
			_strict_v10 = true
		i += 1


func _run_capture() -> void:
	var display_name: String = DisplayServer.get_name()
	var adapter_name: String = RenderingServer.get_video_adapter_name()
	var adapter_vendor: String = RenderingServer.get_video_adapter_vendor()
	var api_version: String = RenderingServer.get_video_adapter_api_version()

	_assert_true(display_name != "headless", "live GPU capture must not run headless (display=%s)" % display_name)
	_assert_true(not adapter_name.is_empty(), "GPU video adapter detected: " + adapter_name)

	if display_name != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_size(Vector2i(TARGET_WIDTH, TARGET_HEIGHT))
		root.size = Vector2i(TARGET_WIDTH, TARGET_HEIGHT)
		root.content_scale_size = Vector2i(TARGET_WIDTH, TARGET_HEIGHT)

	var dir_err: Error = DirAccess.make_dir_recursive_absolute(_out_dir)
	_assert_true(dir_err == OK or dir_err == ERR_ALREADY_EXISTS, "gallery output directory ready: " + _out_dir)

	_v10_inventory = _discover_v10_inventory()

	var packed_res: Resource = ResourceLoader.load(MAIN_SCENE_PATH)
	_assert_true(packed_res is PackedScene, "res://scenes/main.tscn loads as PackedScene")
	if not (packed_res is PackedScene):
		_finish_and_quit(display_name, adapter_name, adapter_vendor, api_version)
		return

	var main_node: Node = (packed_res as PackedScene).instantiate()
	_assert_true(main_node != null, "main.tscn instantiates cleanly")
	root.add_child(main_node)
	await _wait_frames(SETTLE_FRAMES)

	var stage: SceneStage25D = _resolve_stage(main_node)
	var hud_coord: CanvasLayer = _resolve_hud(main_node)
	var title_ui: TitleScreen = _resolve_title(main_node)
	var subtitle_ui: MinimalSubtitleBar = _resolve_subtitle(main_node)
	var choices_ui: ChoicePills = _resolve_choices(main_node)
	var voice_ui: WeChatVoiceBar = _resolve_voice(main_node)
	var journal_ui: WarmKeepsakeJournal = _resolve_journal(main_node)
	var finale_ui: FinaleMontageView = _resolve_finale(main_node)
	var pause_ui: QuietPauseMenu = _resolve_pause(main_node)

	_assert_true(stage != null, "main.tscn contains SceneStage25D")
	_assert_true(title_ui != null and subtitle_ui != null and choices_ui != null, "core HUD widgets present")
	_assert_true(voice_ui != null and journal_ui != null and finale_ui != null and pause_ui != null, "overlay widgets present")

	if stage == null or title_ui == null or subtitle_ui == null or choices_ui == null or voice_ui == null or journal_ui == null or finale_ui == null or pause_ui == null:
		await _teardown_main(main_node)
		_finish_and_quit(display_name, adapter_name, adapter_vendor, api_version)
		return

	_setup_plate_override_layer(main_node)
	_mount_v10_widgets(main_node, hud_coord)

	var base_settings: Dictionary = {
		"font_scale": 1.0,
		"captions_enabled": true,
		"reduced_motion": true,
		"tap_replace_drag": false,
		"mic_enabled": false,
		"mic_forced_unavailable": true,
		"family_boundary_locked": false,
	}
	_apply_settings_all(stage, hud_coord, title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui, base_settings)

	var all_widgets: Array[Control] = _build_widget_list(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	var empty_props: Dictionary[StringName, StringName] = {}

	# --- SHOTS 01..10: ALL 10 SCENES (scene_00 .. scene_09) ---

	# 01: scene_00_title_warm_window
	_reset_all(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_TITLE, empty_props, int(NarrativeTypes.LightingMood.WARM_LAMP))
	if title_ui.has_method("refresh_key_art"):
		title_ui.call("refresh_key_art")
	title_ui.render(true, "给明天留一份", "进入", "继续", "Save Some for Tomorrow")
	title_ui.show_screen(true, true)
	await _capture_shot("01_scene_00_title_warm_window", "Scene 00 — Title Warm Window", "live", all_widgets)

	# 02: scene_01_rain_commute_store
	_reset_all(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	var p0_props: Dictionary[StringName, StringName] = {&"prop_riceball": &"warm", &"prop_veggie_bag": &"resting"}
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_COMMUTE_STORE, p0_props, int(NarrativeTypes.LightingMood.CONVENIENCE_NEON))
	subtitle_ui.show_line("雨这么大，先拿杯热的暖暖手。", "便利店夜班", true)
	subtitle_ui.reveal_all_immediately()
	choices_ui.present_items([&"p0_eat_warm", &"p0_warm_soymilk", &"p0_sit_window"], ["先吃一口热的", "拿瓶温豆奶", "靠窗坐会儿"], true)
	await _capture_shot("02_scene_01_rain_commute_store", "Scene 01 — Rain Commute & 24h Convenience Store", "live", all_widgets)

	# 03: scene_02_apt_night_desk
	_reset_all(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	var a1_props: Dictionary[StringName, StringName] = {&"prop_desk_lamp": &"lit_2700k", &"prop_steaming_bowl": &"steaming", &"prop_tangerine_whole": &"whole"}
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_NIGHT_DESK, a1_props, int(NarrativeTypes.LightingMood.WARM_LAMP))
	subtitle_ui.show_line("先把手烤暖，剩下的明天再说。", "", true)
	subtitle_ui.reveal_all_immediately()
	await _capture_shot("03_scene_02_apt_night_desk", "Scene 02 — Act I Night Desk 2700K Lamp", "live", all_widgets)

	# 04: scene_03_hallway_outage_awning
	_reset_all(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	var a2_props: Dictionary[StringName, StringName] = {&"prop_red_stool": &"dry", &"prop_porridge_bag": &"warm"}
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_HALLWAY_AWNING, a2_props, int(NarrativeTypes.LightingMood.RAIN_NIGHT))
	subtitle_ui.show_line("停电二十分钟，楼道里反而能听见喘气声。", "陈阿婆", true)
	subtitle_ui.reveal_all_immediately()
	choices_ui.present_items([&"a2_sit_step", &"a2_hold_light"], ["坐台阶歇会儿", "把手电照低些"], true)
	await _capture_shot("04_scene_03_hallway_outage_awning", "Scene 03 — Act II Hallway Outage & Awning", "live", all_widgets)

	# 05: scene_04_dusk_doorway_kitchen
	_reset_all(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	var a3_props: Dictionary[StringName, StringName] = {&"prop_porridge_bag": &"warm", &"prop_umbrella": &"dry"}
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_DUSK_KITCHEN, a3_props, int(NarrativeTypes.LightingMood.STEAM_DUSK))
	subtitle_ui.show_line("门把上挂着保温袋，里面还留着余温。", "", true)
	subtitle_ui.reveal_all_immediately()
	await _capture_shot("05_scene_04_dusk_doorway_kitchen", "Scene 04 — Act III Dusk Doorway & Steam Kitchen", "live", all_widgets)

	# 06: scene_05_morning_open_window
	_reset_all(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	var a4_props: Dictionary[StringName, StringName] = {&"prop_hot_mug": &"warm", &"prop_envelope_stamp": &"stamped"}
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_MORNING_WINDOW, a4_props, int(NarrativeTypes.LightingMood.MORNING_SUN))
	subtitle_ui.show_line("清晨把窗推开，顺手给楼下留一份热的。", "", true)
	subtitle_ui.reveal_all_immediately()
	choices_ui.present_items([&"a4_leave_soup", &"a4_open_window", &"a4_quiet_keep"], ["留一碗热汤", "把窗再推开", "留给自己"], true)
	await _capture_shot("06_scene_05_morning_open_window", "Scene 05 — Act IV Morning Open Window", "live", all_widgets)

	# 07: scene_06_rainy_balcony_pothos (NEW v10 Scene 06)
	_reset_all(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	var s06_status: String = _load_v10_scene_with_fallback(
		stage, subtitle_ui, "scene_06_rainy_balcony_pothos",
		SceneStage25D.STAGE_HALLWAY_AWNING, int(NarrativeTypes.LightingMood.RAIN_NIGHT)
	)
	subtitle_ui.show_line("雨后阳台有点凉，绿萝叶子还滴着水。", "", true)
	subtitle_ui.reveal_all_immediately()
	await _capture_shot("07_scene_06_rainy_balcony_pothos", "Scene 06 (v10) — Rainy Balcony & Pothos", s06_status, all_widgets)

	# 08: scene_07_alley_parcel_bench (NEW v10 Scene 07)
	_reset_all(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	var s07_status: String = _load_v10_scene_with_fallback(
		stage, subtitle_ui, "scene_07_alley_parcel_bench",
		SceneStage25D.STAGE_COMMUTE_STORE, int(NarrativeTypes.LightingMood.RAIN_NIGHT)
	)
	subtitle_ui.show_line("巷口自提柜亮着暖灯，雨刚停在石阶上。", "", true)
	subtitle_ui.reveal_all_immediately()
	await _capture_shot("08_scene_07_alley_parcel_bench", "Scene 07 (v10) — Alley Parcel Locker & Bench", s07_status, all_widgets)

	# 09: scene_08_midnight_kitchen_corner (NEW v10 Scene 08)
	_reset_all(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	var s08_status: String = _load_v10_scene_with_fallback(
		stage, subtitle_ui, "scene_08_midnight_kitchen_corner",
		SceneStage25D.STAGE_DUSK_KITCHEN, int(NarrativeTypes.LightingMood.WARM_LAMP)
	)
	subtitle_ui.show_line("电水壶刚跳闸，姜片在杯底慢慢散开。", "", true)
	subtitle_ui.reveal_all_immediately()
	await _capture_shot("09_scene_08_midnight_kitchen_corner", "Scene 08 (v10) — Midnight Kitchen Corner", s08_status, all_widgets)

	# 10: scene_09_keepsake_desk_workbench (NEW v10 Scene 09)
	_reset_all(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	var s09_status: String = _load_v10_scene_with_fallback(
		stage, subtitle_ui, "scene_09_keepsake_desk_workbench",
		SceneStage25D.STAGE_MORNING_WINDOW, int(NarrativeTypes.LightingMood.MORNING_SUN)
	)
	subtitle_ui.show_line("周一清晨的书桌，把留给明天的物件摆齐。", "", true)
	subtitle_ui.reveal_all_immediately()
	await _capture_shot("10_scene_09_keepsake_desk_workbench", "Scene 09 (v10) — Keepsake Desk Workbench", s09_status, all_widgets)

	# --- SHOTS 11..12: FREE-ROAM HOTSPOTS, WHISPERS & RICH MONOLOGUE ---

	# 11: Free-Roam hotspots + diegetic whispers + corner pocket tray on scene_02
	_reset_all(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_NIGHT_DESK, a1_props, int(NarrativeTypes.LightingMood.WARM_LAMP))
	var roam_status: String = _activate_free_roam_guidance("scene_02_apt_night_desk", "雨夜 · 书桌", true)
	_activate_corner_tray(true, true)
	await _capture_shot("11_freeroam_hotspots_whispers_desk", "Free-Roam — Diegetic Hotspots, Hover Whisper & Corner Tray", roam_status, all_widgets)

	# 12: RichDialoguePresenter inner-monologue whisper + subtitle gap check
	_reset_all(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_NIGHT_DESK, a1_props, int(NarrativeTypes.LightingMood.WARM_LAMP))
	subtitle_ui.show_line("热汤先趁温喝两口，别等凉透了。", "陈阿婆", true)
	subtitle_ui.reveal_all_immediately()
	var rich_status: String = _activate_rich_dialogue(
		"其实刚到家那会儿，连鞋带都没力气解。",
		"陈阿婆 · 隔壁",
		"FM 93.4 · 外头雨声慢慢收小了。"
	)
	await _capture_shot("12_freeroam_rich_dialogue_monologue", "Rich Dialogue — Inner Monologue Whisper + Subtitle Gap", rich_status, all_widgets)

	# --- SHOTS 13..14: WECHAT PHONE DRAWER ---

	# 13: WeChat Phone Drawer (normal multi-turn threads)
	_reset_all(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_NIGHT_DESK, {&"prop_phone_idle": &"unread"}, int(NarrativeTypes.LightingMood.WARM_LAMP))
	var phone_status: String = _activate_wechat_phone(false)
	await _capture_shot("13_wechat_phone_drawer_threads", "WeChat Phone Drawer — Multi-Turn Chats & Silent Dignity", phone_status, all_widgets)

	# 14: WeChat Phone Drawer (family_boundary_locked == true)
	_reset_all(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_NIGHT_DESK, {&"prop_phone_idle": &"unread"}, int(NarrativeTypes.LightingMood.WARM_LAMP))
	var phone_safe_status: String = _activate_wechat_phone(true)
	await _capture_shot("14_wechat_phone_boundary_safe", "WeChat Phone Drawer — Family Boundary Protected", phone_safe_status, all_widgets)

	# --- SHOT 15: 6-STATION LATE-NIGHT RADIO DRAWER ---

	# 15: 6-Station Late-Night Radio Drawer (FM 88.6..106.5 incl. special broadcasts)
	_reset_all(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_NIGHT_DESK, a1_props, int(NarrativeTypes.LightingMood.WARM_LAMP))
	var radio_6_status: String = _activate_radio_panel(0, 93.4, "深夜暖光台")
	await _capture_shot("15_radio_6station_tuner_drawer", "6-Station Late-Night Radio Drawer — FM Tuner & Captions", radio_6_status, all_widgets)

	# --- SHOT 16: 10-SCENE MAP DRAWER ---

	# 16: 10-Scene Map Drawer (all 10 rooms unlocked)
	_reset_all(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_NIGHT_DESK, a1_props, int(NarrativeTypes.LightingMood.WARM_LAMP))
	var map_status: String = _activate_scene_map_drawer(&"scene_02_apt_night_desk")
	await _capture_shot("16_scene_map_10_rooms_drawer", "10-Scene Map Drawer — Autonomous Room Navigation", map_status, all_widgets)

	# --- SHOTS 17..19: REAL-TIME 3D KEEPSAKE WORKBENCH (desk_lamp_3d, noodle_bowl_3d, vintage_radio_3d) ---

	# 17: 3D Keepsake Workbench — desk_lamp_3d
	_reset_all(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	_load_v10_scene_with_fallback(stage, subtitle_ui, "scene_09_keepsake_desk_workbench", SceneStage25D.STAGE_MORNING_WINDOW, int(NarrativeTypes.LightingMood.MORNING_SUN))
	var wb_lamp_status: String = _activate_workbench_3d("desk_lamp_3d", false)
	await _capture_shot("17_workbench_3d_desk_lamp", "3D Keepsake Workbench — desk_lamp_3d Real-Time SubViewport", wb_lamp_status, all_widgets)

	# 18: 3D Keepsake Workbench — noodle_bowl_3d
	_reset_all(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	_load_v10_scene_with_fallback(stage, subtitle_ui, "scene_09_keepsake_desk_workbench", SceneStage25D.STAGE_MORNING_WINDOW, int(NarrativeTypes.LightingMood.MORNING_SUN))
	var wb_bowl_status: String = _activate_workbench_3d("noodle_bowl_3d", false)
	await _capture_shot("18_workbench_3d_noodle_bowl", "3D Keepsake Workbench — noodle_bowl_3d Real-Time SubViewport", wb_bowl_status, all_widgets)

	# 19: 3D Keepsake Workbench — vintage_radio_3d
	_reset_all(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	_load_v10_scene_with_fallback(stage, subtitle_ui, "scene_09_keepsake_desk_workbench", SceneStage25D.STAGE_MORNING_WINDOW, int(NarrativeTypes.LightingMood.MORNING_SUN))
	var wb_radio_status: String = _activate_workbench_3d("vintage_radio_3d", false)
	await _capture_shot("19_workbench_3d_vintage_radio", "3D Keepsake Workbench — vintage_radio_3d Real-Time SubViewport", wb_radio_status, all_widgets)

	# --- SHOTS 20..21: ACT IV 3D WAX-SEAL & GOLDEN GESTURE RIBBON ---

	# 20: Act IV 3D Wax-Seal Ritual
	_reset_all(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	_load_v10_scene_with_fallback(stage, subtitle_ui, "scene_09_keepsake_desk_workbench", SceneStage25D.STAGE_MORNING_WINDOW, int(NarrativeTypes.LightingMood.MORNING_SUN))
	var wax_status: String = _activate_workbench_3d("heart_wax_seal_3d", true)
	await _capture_shot("20_act4_wax_seal_ritual_3d", "Act IV Wax-Seal Ritual — 3D Heart Wax Seal & Envelope", wax_status, all_widgets)

	# 21: Golden Gesture Ribbon Morning Replay
	_reset_all(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_MORNING_WINDOW, a4_props, int(NarrativeTypes.LightingMood.MORNING_SUN))
	var ribbon_status: String = _activate_gesture_ribbon()
	subtitle_ui.show_line("昨晚擦过的雾气，清晨变成了窗边一道暖光。", "", true)
	subtitle_ui.reveal_all_immediately()
	await _capture_shot("21_morning_golden_gesture_ribbon", "Golden Gesture Ribbon — Morning Sunlit Replay", ribbon_status, all_widgets)

	# --- SHOTS 22..24: EPILOGUE LETTER COMPOSER, FINALE & 1.35x ELDER MODE ---

	var ledger: WarmthLedgerState = _build_sample_ledger()
	var carryout_phrases: Array[String] = ["先把自己照顾暖和。", "慢一点也没关系。", "明天见。"]

	# 22: Epilogue Letter Composer
	_reset_all(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	_load_v10_scene_with_fallback(stage, subtitle_ui, "scene_09_keepsake_desk_workbench", SceneStage25D.STAGE_MORNING_WINDOW, int(NarrativeTypes.LightingMood.MORNING_SUN))
	var epilogue_status: String = _activate_epilogue_composer(ledger, carryout_phrases)
	await _capture_shot("22_epilogue_letter_composer", "Epilogue Letter Composer — Paper Tone, Keepsakes & Carryout Phrase", epilogue_status, all_widgets)

	# 23: Finale Montage & Equal-Dignity Exits
	_reset_all(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_MORNING_WINDOW, empty_props, int(NarrativeTypes.LightingMood.MORNING_SUN))
	if finale_ui.has_method("reload_scene_plates"):
		finale_ui.call("reload_scene_plates")
	finale_ui.start_montage(ledger, carryout_phrases[0], carryout_phrases)
	finale_ui.skip_to_exits()
	await _capture_shot("23_finale_exits_carryout", "Finale Exits — Equal-Dignity Endings & Carryout Phrase", "live", all_widgets)

	# 24: 1.35x Elder Font Scale Accessibility
	_reset_all(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	var elder_settings: Dictionary = base_settings.duplicate(true)
	elder_settings["font_scale"] = 1.35
	_apply_settings_all(stage, hud_coord, title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui, elder_settings)
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_DUSK_KITCHEN, empty_props, int(NarrativeTypes.LightingMood.STEAM_DUSK))
	subtitle_ui.show_line("热汤放桌上了，慢点喝。", "陈阿婆", true)
	subtitle_ui.reveal_all_immediately()
	choices_ui.present_items([&"elder_ok", &"elder_sit"], ["这就喝", "一起坐会"], true)
	_activate_corner_tray(true, true)
	await _capture_shot("24_elder_font_135x", "1.35x Elder Font Scale — Single-Line Subtitle & Scaled UI", "live", all_widgets)

	_assert_true(_shots.size() == TARGET_SHOT_COUNT, "captured all %d live 1280x720 gallery PNGs (got=%d)" % [TARGET_SHOT_COUNT, _shots.size()])
	if _strict_v10:
		_assert_true(_pending == 0, "--strict-v10 requires 0 pending v10 artifacts (pending=%d)" % _pending)

	ledger = null
	await _teardown_main(main_node)
	_finish_and_quit(display_name, adapter_name, adapter_vendor, api_version)


func _discover_v10_inventory() -> Dictionary:
	var landed_scenes: Array[String] = []
	var pending_scenes: Array[String] = []
	for scene_id: String in V10_SCENE_IDS:
		var plate_path: String = "res://assets/scenes/%s.png" % scene_id
		if ResourceLoader.exists(plate_path):
			landed_scenes.append(scene_id)
		else:
			pending_scenes.append(scene_id)

	var landed_scripts: Array[String] = []
	var pending_scripts: Array[String] = []
	for key_var: Variant in V10_SCRIPT_PATHS.keys():
		var key: String = String(key_var)
		var path: String = String(V10_SCRIPT_PATHS[key])
		if ResourceLoader.exists(path):
			landed_scripts.append(key)
		else:
			pending_scripts.append(key)

	var landed_glbs: Array[String] = _list_files_with_ext("res://assets/models/v10", ".glb")
	var data_counts: Dictionary = {
		"routes": _list_files_with_ext("res://data/v10/routes", ".json").size(),
		"explore": _list_files_with_ext("res://data/v10/explore", ".json").size(),
		"phone": _list_files_with_ext("res://data/v10/phone", ".json").size(),
		"radio": _list_files_with_ext("res://data/v10/radio", ".json").size(),
		"callbacks": _list_files_with_ext("res://data/v10/callbacks", ".json").size(),
		"vignettes": _list_files_with_ext("res://data/v10/vignettes", ".json").size(),
	}

	return {
		"scenes_landed": landed_scenes,
		"scenes_pending": pending_scenes,
		"scripts_landed": landed_scripts,
		"scripts_pending": pending_scripts,
		"glbs_landed": landed_glbs,
		"data_json_counts": data_counts,
	}


func _list_files_with_ext(res_dir: String, ext: String) -> Array[String]:
	var found: Array[String] = []
	var dir: DirAccess = DirAccess.open(res_dir)
	if dir == null:
		return found
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and fname.ends_with(ext):
			found.append(fname)
		fname = dir.get_next()
	dir.list_dir_end()
	found.sort()
	return found


func _setup_plate_override_layer(main_node: Node) -> void:
	_plate_override_layer = CanvasLayer.new()
	_plate_override_layer.name = "V10PlateOverrideLayer"
	_plate_override_layer.layer = 5
	_plate_override_rect = TextureRect.new()
	_plate_override_rect.name = "V10PlateOverrideRect"
	_plate_override_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_plate_override_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_plate_override_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_plate_override_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate_override_rect.visible = false
	_plate_override_layer.add_child(_plate_override_rect)
	main_node.add_child(_plate_override_layer)


func _clear_plate_override() -> void:
	if _plate_override_rect != null:
		_plate_override_rect.visible = false
		_plate_override_rect.texture = null


func _load_v10_scene_with_fallback(
	stage: SceneStage25D,
	subtitle_ui: MinimalSubtitleBar,
	scene_id: String,
	fallback_stage: StringName,
	lighting_mood: int
) -> String:
	_clear_plate_override()
	var empty_props: Dictionary[StringName, StringName] = {}
	var plate_path: String = "res://assets/scenes/%s.png" % scene_id
	var has_plate: bool = ResourceLoader.exists(plate_path)
	var native_supported: bool = SceneAtmospherePresets.canonical_stage_id(StringName(scene_id)) == StringName(scene_id)

	if native_supported and has_plate:
		_load_stage_with_preset(stage, subtitle_ui, StringName(scene_id), empty_props, lighting_mood)
		return "live"

	_load_stage_with_preset(stage, subtitle_ui, fallback_stage, empty_props, lighting_mood)
	if has_plate and _plate_override_rect != null:
		var tex_res: Resource = ResourceLoader.load(plate_path)
		if tex_res is Texture2D:
			_plate_override_rect.texture = tex_res as Texture2D
			_plate_override_rect.visible = true
			return "live_plate_override"

	_record_pending("scene_plate:%s" % scene_id)
	return "pending_plate_fallback"


func _mount_v10_widgets(main_node: Node, hud_coord: CanvasLayer) -> void:
	var parent_layer: Node = hud_coord if hud_coord != null else main_node
	var widget_keys: Array[String] = [
		"gesture_memory_ribbon",
		"diegetic_guidance_overlay",
		"rich_dialogue_presenter",
		"free_roam_corner_tray",
		"wechat_phone_panel",
		"late_night_radio_panel",
		"v10_scene_map_drawer",
		"keepsake_3d_workbench",
		"v10_epilogue_letter_composer",
	]
	var node_names: Dictionary = {
		"gesture_memory_ribbon": "GestureMemoryRibbon",
		"diegetic_guidance_overlay": "DiegeticGuidanceOverlay",
		"rich_dialogue_presenter": "RichDialoguePresenter",
		"free_roam_corner_tray": "FreeRoamCornerTray",
		"wechat_phone_panel": "WeChatPhonePanel",
		"late_night_radio_panel": "LateNightRadioPanel",
		"v10_scene_map_drawer": "V10SceneMapDrawer",
		"keepsake_3d_workbench": "Keepsake3DWorkbench",
		"v10_epilogue_letter_composer": "V10EpilogueLetterComposer",
	}

	for key: String in widget_keys:
		var expected_name: String = String(node_names[key])
		var existing: Node = main_node.find_child(expected_name, true, false)
		if existing is Control:
			_v10_widgets[key] = existing as Control
			continue
		var script_path: String = String(V10_SCRIPT_PATHS[key])
		if not ResourceLoader.exists(script_path):
			continue
		var res: Resource = ResourceLoader.load(script_path)
		if not (res is Script):
			continue
		var inst: Variant = (res as Script).call("new")
		if inst is Control:
			var ctrl: Control = inst as Control
			ctrl.name = expected_name
			ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
			ctrl.visible = false
			parent_layer.add_child(ctrl)
			_spawned_v10_nodes.append(ctrl)
			_v10_widgets[key] = ctrl
		elif inst is Node:
			(inst as Node).free()


func _get_v10_widget(key: String) -> Control:
	if _v10_widgets.has(key) and _v10_widgets[key] is Control:
		return _v10_widgets[key] as Control
	return null


func _hide_all_v10_widgets() -> void:
	for key_var: Variant in _v10_widgets.keys():
		var ctrl: Control = _get_v10_widget(String(key_var))
		if ctrl == null:
			continue
		if ctrl.has_method("close_composer"):
			ctrl.call("close_composer")
		elif ctrl.has_method("close_phone"):
			ctrl.call("close_phone")
		elif ctrl.has_method("close_drawer"):
			ctrl.call("close_drawer", true)
		elif ctrl.has_method("close_workbench"):
			ctrl.call("close_workbench")
		elif ctrl.has_method("close_radio"):
			ctrl.call("close_radio")
		elif ctrl.has_method("stop_morning_replay"):
			ctrl.call("stop_morning_replay", true)
		elif ctrl.has_method("hide_tray"):
			ctrl.call("hide_tray", true)
		elif ctrl.has_method("set_free_roam_active"):
			ctrl.call("set_free_roam_active", false, true)
		elif ctrl.has_method("close_panel"):
			ctrl.call("close_panel")
		elif ctrl.has_method("hide_overlay"):
			ctrl.call("hide_overlay")
		elif ctrl.has_method("clear"):
			ctrl.call("clear")
		ctrl.visible = false


func _activate_free_roam_guidance(scene_id: String, location_title: String, show_hover_and_doorway: bool) -> String:
	var ctrl: Control = _get_v10_widget("diegetic_guidance_overlay")
	if ctrl == null:
		_record_pending("module:diegetic_guidance_overlay")
		return "pending_module_fallback"
	ctrl.visible = true
	ctrl.modulate.a = 1.0
	if ctrl.has_method("set_free_roam_active"):
		ctrl.call("set_free_roam_active", true, true)
	var sample_hotspots: Array[Dictionary] = [
		{"hotspot_id": "hs_lamp", "label": "暖黄台灯", "hover_whisper": "开着灯屋里暖些", "anchor_norm": [0.28, 0.42], "inspected": false},
		{"hotspot_id": "hs_bowl", "label": "热汤碗", "hover_whisper": "还冒着一点热气", "anchor_norm": [0.54, 0.58], "inspected": true},
		{"hotspot_id": "hs_window", "label": "雨窗玻璃", "hover_whisper": "外头雨声刚收小", "anchor_norm": [0.74, 0.34], "inspected": false},
	]
	if ctrl.has_method("set_hotspots"):
		ctrl.call("set_hotspots", sample_hotspots)
	elif ctrl.has_method("load_hotspots"):
		ctrl.call("load_hotspots", sample_hotspots)
	elif ctrl.has_method("show_scene_guidance"):
		ctrl.call("show_scene_guidance", scene_id, sample_hotspots)
	if ctrl.has_method("set_location_whisper"):
		ctrl.call("set_location_whisper", location_title)
	if show_hover_and_doorway:
		if ctrl.has_method("show_whisper_at"):
			ctrl.call("show_whisper_at", "还冒着一点热气", Vector2(0.54, 0.52), &"hs_bowl")
		elif ctrl.has_method("show_hover_whisper"):
			ctrl.call("show_hover_whisper", "还冒着一点热气", Vector2(0.54, 0.52))
		elif ctrl.has_method("set_hovered_hotspot"):
			ctrl.call("set_hovered_hotspot", &"hs_bowl")
		if ctrl.has_method("set_advance_ready"):
			ctrl.call("set_advance_ready", true, "去下一处")
	return "live"


func _activate_corner_tray(has_unread_phone: bool, advance_ready: bool) -> void:
	var ctrl: Control = _get_v10_widget("free_roam_corner_tray")
	if ctrl == null:
		return
	ctrl.visible = true
	ctrl.modulate.a = 1.0
	if ctrl.has_method("set_free_roam_active"):
		ctrl.call("set_free_roam_active", true, true)
	if ctrl.has_method("set_phone_unread"):
		ctrl.call("set_phone_unread", has_unread_phone)
	elif ctrl.has_method("set_unread_phone"):
		ctrl.call("set_unread_phone", has_unread_phone)
	if ctrl.has_method("set_advance_ready"):
		ctrl.call("set_advance_ready", advance_ready)
	if ctrl.has_method("show_tray"):
		ctrl.call("show_tray", true)


func _activate_rich_dialogue(thought_text: String, role_badge: String, radio_whisper: String) -> String:
	var ctrl: Control = _get_v10_widget("rich_dialogue_presenter")
	if ctrl == null:
		_record_pending("module:rich_dialogue_presenter")
		return "pending_module_fallback"
	ctrl.visible = true
	ctrl.modulate.a = 1.0
	if ctrl.has_method("show_thought"):
		ctrl.call("show_thought", thought_text)
	elif ctrl.has_method("show_inner_thought"):
		ctrl.call("show_inner_thought", thought_text)
	if ctrl.has_method("show_speaker_role"):
		ctrl.call("show_speaker_role", role_badge)
	elif ctrl.has_method("set_speaker_role"):
		ctrl.call("set_speaker_role", role_badge)
	if ctrl.has_method("show_radio_whisper"):
		ctrl.call("show_radio_whisper", radio_whisper)
	return "live"


func _activate_wechat_phone(family_boundary_locked: bool) -> String:
	var ctrl: Control = _get_v10_widget("wechat_phone_panel")
	if ctrl == null:
		_record_pending("module:wechat_phone_panel")
		return "pending_module_fallback"
	ctrl.visible = true
	ctrl.modulate.a = 1.0
	if ctrl.has_method("load_threads_from_disk"):
		ctrl.call("load_threads_from_disk")
	if ctrl.has_method("set_family_boundary_locked"):
		ctrl.call("set_family_boundary_locked", family_boundary_locked)
	if ctrl.has_method("open_phone"):
		ctrl.call("open_phone", &"", false)
	elif ctrl.has_method("open_panel"):
		ctrl.call("open_panel")
	elif ctrl.has_method("open_drawer"):
		ctrl.call("open_drawer")
	return "live"


func _activate_radio_panel(station_index: int, freq_mhz: float, station_name: String) -> String:
	var ctrl: Control = _get_v10_widget("late_night_radio_panel")
	if ctrl == null:
		_record_pending("module:late_night_radio_panel")
		return "pending_module_fallback"
	ctrl.visible = true
	ctrl.modulate.a = 1.0
	if ctrl.has_method("load_channels_from_directory"):
		ctrl.call("load_channels_from_directory")
	if ctrl.has_method("open_radio"):
		ctrl.call("open_radio")
	elif ctrl.has_method("open_panel"):
		ctrl.call("open_panel")
	if ctrl.has_method("select_station"):
		ctrl.call("select_station", station_index, false)
	elif ctrl.has_method("tune_frequency"):
		ctrl.call("tune_frequency", freq_mhz, false)
	elif ctrl.has_method("set_station_preview"):
		ctrl.call("set_station_preview", freq_mhz, station_name)
	return "live"


func _activate_scene_map_drawer(current_scene_id: StringName) -> String:
	var ctrl: Control = _get_v10_widget("v10_scene_map_drawer")
	if ctrl == null:
		_record_pending("module:v10_scene_map_drawer")
		return "pending_module_fallback"
	ctrl.visible = true
	ctrl.modulate.a = 1.0
	if ctrl.has_method("load_map_config"):
		ctrl.call("load_map_config")
	var unlocked: Array[StringName] = []
	for sid: String in V10_SCENE_IDS:
		unlocked.append(StringName(sid))
	if ctrl.has_method("open_drawer"):
		ctrl.call("open_drawer", current_scene_id, unlocked, true)
	return "live"


func _activate_workbench_3d(model_id: String, wax_seal_mode: bool) -> String:
	var ctrl: Control = _get_v10_widget("keepsake_3d_workbench")
	if ctrl == null:
		_record_pending("module:keepsake_3d_workbench")
		return "pending_module_fallback"
	ctrl.visible = true
	ctrl.modulate.a = 1.0
	var target_model: String = model_id
	if target_model.is_empty():
		target_model = "heart_wax_seal_3d" if wax_seal_mode else "desk_lamp_3d"
	if ctrl.has_method("open_workbench"):
		ctrl.call("open_workbench", target_model, wax_seal_mode)
	elif ctrl.has_method("open_panel"):
		ctrl.call("open_panel")
	if wax_seal_mode and ctrl.has_method("enter_wax_seal_ritual"):
		ctrl.call("enter_wax_seal_ritual", "给明天留一份暖光")
	elif ctrl.has_method("load_model"):
		ctrl.call("load_model", target_model)
	var has_target_glb: bool = ResourceLoader.exists("res://assets/models/v10/%s.glb" % target_model)
	if not has_target_glb:
		_record_pending("glb:%s.glb" % target_model)
		return "live_workbench_primitive_fallback"
	return "live"


func _activate_gesture_ribbon() -> String:
	var ctrl: Control = _get_v10_widget("gesture_memory_ribbon")
	if ctrl == null:
		_record_pending("module:gesture_memory_ribbon")
		return "pending_module_fallback"
	ctrl.visible = true
	ctrl.modulate.a = 1.0
	var sample_trace: PackedVector2Array = PackedVector2Array([
		Vector2(0.22, 0.56),
		Vector2(0.36, 0.44),
		Vector2(0.52, 0.48),
		Vector2(0.68, 0.36),
		Vector2(0.79, 0.32),
	])
	if ctrl.has_method("record_trace_points"):
		ctrl.call("record_trace_points", sample_trace)
	elif ctrl.has_method("record_trace"):
		ctrl.call("record_trace", sample_trace)
	elif ctrl.has_method("add_trace"):
		ctrl.call("add_trace", sample_trace)
	if ctrl.has_method("start_morning_replay"):
		ctrl.call("start_morning_replay", true, true)
	elif ctrl.has_method("replay_traces"):
		ctrl.call("replay_traces")
	return "live"


func _activate_epilogue_composer(ledger: WarmthLedgerState, phrases: Array[String]) -> String:
	var ctrl: Control = _get_v10_widget("v10_epilogue_letter_composer")
	if ctrl == null:
		_record_pending("module:v10_epilogue_letter_composer")
		return "pending_module_fallback"
	ctrl.visible = true
	ctrl.modulate.a = 1.0
	var init_phrase: String = phrases[0] if not phrases.is_empty() else "给明天留一份暖光。"
	if ctrl.has_method("open_composer"):
		ctrl.call("open_composer", ledger, init_phrase, phrases)
	if ctrl.has_method("set_closing_phrase"):
		ctrl.call("set_closing_phrase", init_phrase)
	return "live"


func _load_stage_with_preset(
	stage: SceneStage25D,
	subtitle_ui: MinimalSubtitleBar,
	stage_id: StringName,
	prop_states: Dictionary[StringName, StringName],
	lighting_mood: int
) -> void:
	stage.load_stage(stage_id, prop_states, lighting_mood)
	if stage.has_method("apply_scene_preset"):
		stage.call("apply_scene_preset", stage_id, lighting_mood, 0.0)
	if subtitle_ui.has_method("apply_scene_preset_luminance"):
		subtitle_ui.call("apply_scene_preset_luminance", stage_id)


func _build_widget_list(
	title_ui: TitleScreen,
	subtitle_ui: MinimalSubtitleBar,
	choices_ui: ChoicePills,
	voice_ui: WeChatVoiceBar,
	journal_ui: WarmKeepsakeJournal,
	finale_ui: FinaleMontageView,
	pause_ui: QuietPauseMenu
) -> Array[Control]:
	var list: Array[Control] = [title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui]
	for key_var: Variant in _v10_widgets.keys():
		var ctrl: Control = _get_v10_widget(String(key_var))
		if ctrl != null:
			list.append(ctrl)
	return list


func _collect_hud_rects(widgets: Array[Control]) -> Array[Dictionary]:
	var rects: Array[Dictionary] = []
	for ctrl: Control in widgets:
		if ctrl == null or not ctrl.is_visible_in_tree() or ctrl.modulate.a <= 0.02:
			continue
		var sub_rect: Rect2 = Rect2()
		if ctrl is MinimalSubtitleBar:
			if ctrl.has_method("is_subtitle_visible") and not bool(ctrl.call("is_subtitle_visible")):
				continue
			if ctrl.has_method("get_scrim_rect"):
				sub_rect = ctrl.call("get_scrim_rect") as Rect2
		elif ctrl is ChoicePills:
			if ctrl.has_method("get_cluster_rect"):
				sub_rect = ctrl.call("get_cluster_rect") as Rect2
		elif ctrl is WeChatVoiceBar:
			if ctrl.has_method("get_card_rect"):
				sub_rect = ctrl.call("get_card_rect") as Rect2
		elif ctrl is QuietPauseMenu:
			if ctrl.has_method("is_menu_open") and not bool(ctrl.call("is_menu_open")):
				continue
			var panel: Control = ctrl.find_child("*Panel*", true, false) as Control
			sub_rect = panel.get_global_rect() if (panel != null and panel.is_visible_in_tree()) else Rect2(380.0, 120.0, 520.0, 480.0)
		elif ctrl is WarmKeepsakeJournal:
			if ctrl.has_method("is_journal_open") and not bool(ctrl.call("is_journal_open")):
				continue
			var sheet: Control = ctrl.find_child("*Panel*", true, false) as Control
			sub_rect = sheet.get_global_rect() if (sheet != null and sheet.is_visible_in_tree()) else Rect2(260.0, 80.0, 760.0, 560.0)
		elif ctrl is FinaleMontageView:
			var playing: bool = ctrl.has_method("is_playing") and bool(ctrl.call("is_playing"))
			var done: bool = ctrl.has_method("is_montage_completed") and bool(ctrl.call("is_montage_completed"))
			if not playing and not done:
				continue
			sub_rect = Rect2(280.0, 480.0, 720.0, 180.0)
		elif ctrl is TitleScreen:
			var lockup: Control = ctrl.find_child("TitleLockup", true, false) as Control
			sub_rect = lockup.get_global_rect() if (lockup != null and lockup.is_visible_in_tree()) else Rect2(680.0, 72.0, 540.0, 240.0)
		else:
			if ctrl.has_method("get_occupied_rect"):
				sub_rect = ctrl.call("get_occupied_rect") as Rect2
			elif ctrl.has_method("get_drawer_rect"):
				sub_rect = ctrl.call("get_drawer_rect") as Rect2
			elif ctrl.has_method("get_phone_frame_rect"):
				sub_rect = ctrl.call("get_phone_frame_rect") as Rect2
			elif ctrl.has_method("get_panel_rect"):
				sub_rect = ctrl.call("get_panel_rect") as Rect2
			else:
				var child_panel: Control = ctrl.find_child("*Panel*", true, false) as Control
				if child_panel != null and child_panel.is_visible_in_tree():
					sub_rect = child_panel.get_global_rect()
		if sub_rect.size.x > 1.0 and sub_rect.size.y > 1.0:
			rects.append({
				"node": String(ctrl.name),
				"x": snappedf(sub_rect.position.x, 0.1),
				"y": snappedf(sub_rect.position.y, 0.1),
				"w": snappedf(sub_rect.size.x, 0.1),
				"h": snappedf(sub_rect.size.y, 0.1),
			})
	return rects


func _capture_shot(shot_id: String, description: String, v10_status: String, widgets: Array[Control]) -> void:
	await _wait_frames(SETTLE_FRAMES)
	await RenderingServer.frame_post_draw

	var tex: ViewportTexture = root.get_texture()
	if tex == null:
		_record_fail("%s: viewport texture is null" % shot_id)
		return
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		_record_fail("%s: viewport image readback failed" % shot_id)
		return

	var w: int = img.get_width()
	var h: int = img.get_height()
	_assert_true(w == TARGET_WIDTH and h == TARGET_HEIGHT, "%s resolution is 1280x720 (got=%dx%d)" % [shot_id, w, h])

	var stats: Dictionary = _sample_image_stats(img)
	var std_luma: float = float(stats["std_luma"])
	var mean_luma: float = float(stats["mean_luma"])
	_assert_true(
		std_luma > 0.005 and mean_luma > 0.01,
		"%s rendered non-blank hardware pixels (mean_luma=%.4f std=%.4f)" % [shot_id, mean_luma, std_luma]
	)

	var file_path: String = _out_dir.path_join(shot_id + ".png")
	var save_err: Error = img.save_png(file_path)
	_assert_true(save_err == OK, "%s saved PNG cleanly" % shot_id)

	var f: FileAccess = FileAccess.open(file_path, FileAccess.READ)
	var size_bytes: int = int(f.get_length()) if f != null else 0
	if f != null:
		f.close()
	_assert_true(size_bytes > 4096, "%s PNG file non-trivial (%d bytes)" % [shot_id, size_bytes])

	_ui_layout_frames[shot_id + ".png"] = {
		"v10_status": v10_status,
		"hud_rects": _collect_hud_rects(widgets),
	}

	_shots.append({
		"id": shot_id,
		"description": description,
		"v10_status": v10_status,
		"path": file_path,
		"width": w,
		"height": h,
		"size_bytes": size_bytes,
		"sha256": FileAccess.get_sha256(file_path),
		"mean_rgb": stats["mean_rgb"],
		"mean_luma": mean_luma,
		"std_luma": std_luma,
	})


func _sample_image_stats(img: Image) -> Dictionary:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var step_x: int = maxi(1, w / 64)
	var step_y: int = maxi(1, h / 36)
	var sum_r: float = 0.0
	var sum_g: float = 0.0
	var sum_b: float = 0.0
	var sum_luma: float = 0.0
	var sum_luma_sq: float = 0.0
	var count: int = 0
	var y: int = 0
	while y < h:
		var x: int = 0
		while x < w:
			var c: Color = img.get_pixel(x, y)
			var luma: float = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			sum_r += c.r
			sum_g += c.g
			sum_b += c.b
			sum_luma += luma
			sum_luma_sq += luma * luma
			count += 1
			x += step_x
		y += step_y
	var n: float = float(maxi(count, 1))
	var mean_luma: float = sum_luma / n
	var variance: float = maxf(0.0, (sum_luma_sq / n) - (mean_luma * mean_luma))
	return {
		"mean_rgb": [
			snappedf(sum_r / n, 0.0001),
			snappedf(sum_g / n, 0.0001),
			snappedf(sum_b / n, 0.0001),
		],
		"mean_luma": snappedf(mean_luma, 0.0001),
		"std_luma": snappedf(sqrt(variance), 0.0001),
	}


func _reset_all(
	title_ui: TitleScreen,
	subtitle_ui: MinimalSubtitleBar,
	choices_ui: ChoicePills,
	voice_ui: WeChatVoiceBar,
	journal_ui: WarmKeepsakeJournal,
	finale_ui: FinaleMontageView,
	pause_ui: QuietPauseMenu
) -> void:
	_clear_plate_override()
	_hide_all_v10_widgets()
	title_ui.hide_screen(true)
	subtitle_ui.clear(true)
	choices_ui.dismiss(true)
	voice_ui.hide_bar(true)
	journal_ui.close_journal()
	finale_ui.dismiss_montage()
	pause_ui.close_menu()


func _apply_settings_all(
	stage: SceneStage25D,
	hud_coord: CanvasLayer,
	title_ui: TitleScreen,
	subtitle_ui: MinimalSubtitleBar,
	choices_ui: ChoicePills,
	voice_ui: WeChatVoiceBar,
	journal_ui: WarmKeepsakeJournal,
	finale_ui: FinaleMontageView,
	pause_ui: QuietPauseMenu,
	settings: Dictionary
) -> void:
	stage.apply_settings(settings)
	if hud_coord != null and hud_coord.has_method("apply_settings"):
		hud_coord.call("apply_settings", settings)
	title_ui.apply_settings(settings)
	subtitle_ui.apply_settings(settings)
	choices_ui.apply_settings(settings)
	voice_ui.apply_settings(settings)
	journal_ui.apply_settings(settings)
	finale_ui.apply_settings(settings)
	pause_ui.apply_settings(settings)
	for key_var: Variant in _v10_widgets.keys():
		var ctrl: Control = _get_v10_widget(String(key_var))
		if ctrl != null and ctrl.has_method("apply_settings"):
			ctrl.call("apply_settings", settings)


func _teardown_main(main_node: Node) -> void:
	_clear_plate_override()
	for n: Node in _spawned_v10_nodes:
		if is_instance_valid(n):
			if n.has_method("prepare_shutdown"):
				n.call("prepare_shutdown")
			n.queue_free()
	_spawned_v10_nodes.clear()
	_v10_widgets.clear()
	if _plate_override_layer != null and is_instance_valid(_plate_override_layer):
		_plate_override_layer.queue_free()
	_plate_override_layer = null
	_plate_override_rect = null
	if main_node != null and is_instance_valid(main_node):
		if main_node.has_method("prepare_shutdown"):
			main_node.call("prepare_shutdown")
		main_node.queue_free()
	await _wait_frames(3)


func _resolve_stage(main_node: Node) -> SceneStage25D:
	if main_node.has_method("get_stage"):
		return main_node.call("get_stage") as SceneStage25D
	return main_node.get_node_or_null("StageHost/SceneStage25D") as SceneStage25D


func _resolve_hud(main_node: Node) -> CanvasLayer:
	if main_node.has_method("get_hud_coordinator"):
		return main_node.call("get_hud_coordinator") as CanvasLayer
	return main_node.get_node_or_null("CinemaHUD") as CanvasLayer


func _resolve_title(main_node: Node) -> TitleScreen:
	if main_node.has_method("get_title_screen"):
		return main_node.call("get_title_screen") as TitleScreen
	return main_node.get_node_or_null("CinemaHUD/TitleScreen") as TitleScreen


func _resolve_subtitle(main_node: Node) -> MinimalSubtitleBar:
	if main_node.has_method("get_subtitle_bar"):
		return main_node.call("get_subtitle_bar") as MinimalSubtitleBar
	return main_node.get_node_or_null("CinemaHUD/MinimalSubtitleBar") as MinimalSubtitleBar


func _resolve_choices(main_node: Node) -> ChoicePills:
	if main_node.has_method("get_choice_pills"):
		return main_node.call("get_choice_pills") as ChoicePills
	return main_node.get_node_or_null("CinemaHUD/ChoicePills") as ChoicePills


func _resolve_voice(main_node: Node) -> WeChatVoiceBar:
	if main_node.has_method("get_voice_bar"):
		return main_node.call("get_voice_bar") as WeChatVoiceBar
	return main_node.get_node_or_null("CinemaHUD/WeChatVoiceBar") as WeChatVoiceBar


func _resolve_journal(main_node: Node) -> WarmKeepsakeJournal:
	if main_node.has_method("get_keepsake_journal"):
		return main_node.call("get_keepsake_journal") as WarmKeepsakeJournal
	return main_node.get_node_or_null("CinemaHUD/WarmKeepsakeJournal") as WarmKeepsakeJournal


func _resolve_finale(main_node: Node) -> FinaleMontageView:
	if main_node.has_method("get_finale_view"):
		return main_node.call("get_finale_view") as FinaleMontageView
	return main_node.get_node_or_null("CinemaHUD/FinaleMontageView") as FinaleMontageView


func _resolve_pause(main_node: Node) -> QuietPauseMenu:
	if main_node.has_method("get_pause_menu"):
		return main_node.call("get_pause_menu") as QuietPauseMenu
	return main_node.get_node_or_null("CinemaHUD/QuietPauseMenu") as QuietPauseMenu


func _make_paused_voice_state(cue_id: StringName, pos_sec: float, dur_sec: float) -> VoiceNoteViewState:
	var vs: VoiceNoteViewState = VoiceNoteViewState.new()
	vs.cue_id = cue_id
	vs.transport = NarrativeTypes.VoiceTransport.PAUSED
	vs.position_sec = pos_sec
	vs.duration_sec = dur_sec
	var bars: PackedFloat32Array = PackedFloat32Array()
	bars.resize(24)
	for i: int in range(24):
		var t: float = float(i) / 23.0
		bars[i] = clampf(0.22 + 0.65 * sin(t * PI) * (0.65 + 0.35 * sin(float(i) * 1.4)), 0.16, 0.95)
	vs.waveform = bars
	vs.elapsed_label_key = &"voice_elapsed"
	return vs


func _build_sample_ledger() -> WarmthLedgerState:
	var ledger: WarmthLedgerState = WarmthLedgerState.new()
	ledger.slot_id = &"slot_1"
	ledger.current_day = 4
	ledger.current_event_id = &"A4_FINALE_KEEPSAKE"
	ledger.profile.add_track_weight(NarrativeTypes.PrimaryTrack.WORKPLACE, 2.0)

	var entries: Array[Dictionary] = [
		{
			"id": &"mom_01_bowl",
			"event": &"A1_HOT_MEAL",
			"pillar": NarrativeTypes.EmotionalPillar.SELF_LOVE,
			"stage": &"scene_02_apt_night_desk",
			"prop": &"prop_steaming_bowl",
			"detail": "周五夜里先盛了一碗热汤，把手烤暖。",
			"echo": &"anchor_chen_apo",
		},
		{
			"id": &"mom_02_outage",
			"event": &"A2_R1_CHEN",
			"pillar": NarrativeTypes.EmotionalPillar.UNDERSTAND_LOVE,
			"stage": &"scene_03_hallway_outage_awning",
			"prop": &"prop_red_stool",
			"detail": "停电二十分钟，在楼道台阶上听陈阿婆慢慢说话。",
			"echo": &"anchor_chen_apo",
		},
		{
			"id": &"mom_03_doorstep",
			"event": &"A3_DOORSTEP",
			"pillar": NarrativeTypes.EmotionalPillar.BEING_LOVED,
			"stage": &"scene_04_dusk_doorway_kitchen",
			"prop": &"prop_porridge_bag",
			"detail": "傍晚门把上的保温盒，还留着一点温热。",
			"echo": &"anchor_azhen",
		},
	]
	for item: Dictionary in entries:
		var m: LedgerMoment = LedgerMoment.new()
		m.moment_id = item["id"] as StringName
		m.event_id = item["event"] as StringName
		m.pillar = int(item["pillar"]) as NarrativeTypes.EmotionalPillar
		m.stage_id = item["stage"] as StringName
		m.bound_prop_id = item["prop"] as StringName
		m.concrete_detail = String(item["detail"])
		m.voice_echo_cue_id = item["echo"] as StringName
		m.removable = true
		ledger.record_moment(m)
	return ledger


func _wait_frames(frame_count: int) -> void:
	for _i: int in range(frame_count):
		await process_frame


func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_record_fail(label)


func _record_fail(message: String) -> void:
	_failed += 1
	_failures.append(message)
	push_error("FAIL: " + message)


func _record_pending(item: String) -> void:
	_pending += 1
	if not _pending_items.has(item):
		_pending_items.append(item)


func _finish_and_quit(display_name: String, adapter_name: String, adapter_vendor: String, api_version: String) -> void:
	var live_shots: int = 0
	var fallback_shots: int = 0
	for shot: Dictionary in _shots:
		var st: String = String(shot.get("v10_status", "live"))
		if st.begins_with("live"):
			live_shots += 1
		else:
			fallback_shots += 1

	var ok_run: bool = (_failed == 0 and _shots.size() == TARGET_SHOT_COUNT)
	var verdict: String = "PASS" if ok_run else "FAIL"
	var report: Dictionary = {
		"suite": "capture_v10_gallery",
		"verdict": verdict,
		"display_server": display_name,
		"gpu_adapter": adapter_name,
		"gpu_vendor": adapter_vendor,
		"gpu_api_version": api_version,
		"gallery_dir": _out_dir,
		"target_shot_count": TARGET_SHOT_COUNT,
		"captured_count": _shots.size(),
		"live_v10_shots": live_shots,
		"fallback_pending_shots": fallback_shots,
		"assertions_passed": _passed,
		"assertions_failed": _failed,
		"pending_artifacts_count": _pending_items.size(),
		"pending_artifacts": _pending_items,
		"v10_inventory": _v10_inventory,
		"shots": _shots,
		"failures": _failures,
	}

	var manifest_path: String = _out_dir.path_join("gallery_manifest.json")
	var mf: FileAccess = FileAccess.open(manifest_path, FileAccess.WRITE)
	if mf != null:
		mf.store_string(JSON.stringify(report, "  ") + "\n")
		mf.close()

	var gpu_manifest_path: String = _out_dir.path_join("gpu_capture_manifest.json")
	var gmf: FileAccess = FileAccess.open(gpu_manifest_path, FileAccess.WRITE)
	if gmf != null:
		gmf.store_string(JSON.stringify({
			"suite": "capture_v10_gallery",
			"verdict": verdict,
			"display_server": display_name,
			"adapter": adapter_name,
			"vendor": adapter_vendor,
			"api": api_version,
			"renderer": RenderingServer.get_current_rendering_driver_name(),
			"timestamp_utc": Time.get_datetime_string_from_system(true) + "Z",
			"captured_count": _shots.size(),
			"target_shot_count": TARGET_SHOT_COUNT,
			"live_v10_shots": live_shots,
			"fallback_pending_shots": fallback_shots,
			"pending_artifacts_count": _pending_items.size(),
		}, "  ") + "\n")
		gmf.close()

	var layout_path: String = _out_dir.path_join("ui_layout_dump.json")
	var lf: FileAccess = FileAccess.open(layout_path, FileAccess.WRITE)
	if lf != null:
		lf.store_string(JSON.stringify({"frames": _ui_layout_frames}, "  ") + "\n")
		lf.close()

	print(JSON.stringify(report, "  "))
	quit(0 if ok_run else 1)
