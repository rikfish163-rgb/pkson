# res://tools/capture_live_gallery.gd
# RTX 3070 Vulkan live gallery capture runner for 《给明天留一份》.
# Boots REAL res://scenes/main.tscn and captures 12 live 1280x720 PNGs to:
# Default gallery output resolves dynamically from ProjectSettings.globalize_path("res://").
extends SceneTree

const MAIN_SCENE_PATH: String = "res://scenes/main.tscn"
const TARGET_WIDTH: int = 1280
const TARGET_HEIGHT: int = 720
const SETTLE_FRAMES: int = 6

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []
var _shots: Array[Dictionary] = []
var _ui_layout_frames: Dictionary = {}
var _out_dir: String = ""


func _initialize() -> void:
	_out_dir = _resolve_default_gallery_dir()
	_parse_args()
	call_deferred("_run_capture")


static func _resolve_default_gallery_dir() -> String:
	var game_dir: String = ProjectSettings.globalize_path("res://").simplify_path()
	if game_dir.ends_with("/"):
		game_dir = game_dir.left(game_dir.length() - 1)
	var repo_root: String = game_dir.get_base_dir()
	return repo_root.path_join("build/v9_swarm/gallery_latest")


static func _resolve_git_head_sha(repo_root: String) -> String:
	var output: Array = []
	var rc: int = OS.execute("git", PackedStringArray(["-C", repo_root, "rev-parse", "--short", "HEAD"]), output, true)
	if rc == 0 and not output.is_empty():
		return String(output[0]).strip_edges()
	return "UNKNOWN"


static func _sha256_file(path: String) -> String:
	var ctx: HashingContext = HashingContext.new()
	if ctx.start(HashingContext.HASH_SHA256) != OK:
		return ""
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	while not f.eof_reached():
		var chunk: PackedByteArray = f.get_buffer(65536)
		if chunk.is_empty():
			break
		ctx.update(chunk)
	f.close()
	return ctx.finish().hex_encode().to_lower()


func _parse_args() -> void:
	var args: PackedStringArray = OS.get_cmdline_args()
	args.append_array(OS.get_cmdline_user_args())
	var i: int = 0
	while i < args.size():
		if args[i] == "--out-dir" and i + 1 < args.size():
			_out_dir = args[i + 1]
			i += 1
		elif args[i].begins_with("--out-dir="):
			_out_dir = args[i].substr("--out-dir=".length())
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

	var packed_res: Resource = ResourceLoader.load(MAIN_SCENE_PATH)
	_assert_true(packed_res is PackedScene, "res://scenes/main.tscn loads as PackedScene")
	if not (packed_res is PackedScene):
		_finish_and_quit(display_name, adapter_name, adapter_vendor, api_version)
		return

	var main_node: Node = (packed_res as PackedScene).instantiate()
	_assert_true(main_node != null, "main.tscn instantiates cleanly")
	root.add_child(main_node)
	await _wait_frames(SETTLE_FRAMES)

	# Resolve widgets via MainSceneController Stage 3 getters first, with fallback node paths.
	var stage: SceneStage25D = (main_node.call("get_stage") as SceneStage25D) if main_node.has_method("get_stage") else (main_node.get_node_or_null("StageHost/SceneStage25D") as SceneStage25D)
	var hud_coord: CanvasLayer = (main_node.call("get_hud_coordinator") as CanvasLayer) if main_node.has_method("get_hud_coordinator") else (main_node.get_node_or_null("CinemaHUD") as CanvasLayer)
	var title_ui: TitleScreen = (main_node.call("get_title_screen") as TitleScreen) if main_node.has_method("get_title_screen") else (main_node.get_node_or_null("CinemaHUD/TitleScreen") as TitleScreen)
	var subtitle_ui: MinimalSubtitleBar = (main_node.call("get_subtitle_bar") as MinimalSubtitleBar) if main_node.has_method("get_subtitle_bar") else (main_node.get_node_or_null("CinemaHUD/MinimalSubtitleBar") as MinimalSubtitleBar)
	var choices_ui: ChoicePills = (main_node.call("get_choice_pills") as ChoicePills) if main_node.has_method("get_choice_pills") else (main_node.get_node_or_null("CinemaHUD/ChoicePills") as ChoicePills)
	var voice_ui: WeChatVoiceBar = (main_node.call("get_voice_bar") as WeChatVoiceBar) if main_node.has_method("get_voice_bar") else (main_node.get_node_or_null("CinemaHUD/WeChatVoiceBar") as WeChatVoiceBar)
	var journal_ui: WarmKeepsakeJournal = (main_node.call("get_keepsake_journal") as WarmKeepsakeJournal) if main_node.has_method("get_keepsake_journal") else (main_node.get_node_or_null("CinemaHUD/WarmKeepsakeJournal") as WarmKeepsakeJournal)
	var finale_ui: FinaleMontageView = (main_node.call("get_finale_view") as FinaleMontageView) if main_node.has_method("get_finale_view") else (main_node.get_node_or_null("CinemaHUD/FinaleMontageView") as FinaleMontageView)
	var pause_ui: QuietPauseMenu = (main_node.call("get_pause_menu") as QuietPauseMenu) if main_node.has_method("get_pause_menu") else (main_node.get_node_or_null("CinemaHUD/QuietPauseMenu") as QuietPauseMenu)

	_assert_true(stage != null, "main.tscn contains SceneStage25D")
	_assert_true(title_ui != null and subtitle_ui != null and choices_ui != null, "core HUD widgets present")
	_assert_true(voice_ui != null and journal_ui != null and finale_ui != null and pause_ui != null, "overlay widgets present")

	if stage == null or title_ui == null or subtitle_ui == null or choices_ui == null or voice_ui == null or journal_ui == null or finale_ui == null or pause_ui == null:
		if main_node.has_method("prepare_shutdown"):
			main_node.call("prepare_shutdown")
		main_node.queue_free()
		await _wait_frames(2)
		_finish_and_quit(display_name, adapter_name, adapter_vendor, api_version)
		return

	var base_settings: Dictionary = {
		"font_scale": 1.0,
		"captions_enabled": true,
		"reduced_motion": true,
		"tap_replace_drag": false,
		"mic_enabled": false,
		"mic_forced_unavailable": true,
	}
	_apply_settings_all(stage, hud_coord, title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui, base_settings)

	# 01: Title Screen (scene_00_title_warm_window + calibrated upper-right lockup)
	_reset_overlays(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	var empty_props: Dictionary[StringName, StringName] = {}
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_TITLE, empty_props, int(NarrativeTypes.LightingMood.WARM_LAMP))
	if title_ui.has_method("refresh_key_art"):
		title_ui.call("refresh_key_art")
	title_ui.render(true, "给明天留一份", "进入", "继续", "Save Some for Tomorrow")
	title_ui.show_screen(true, true)
	await _capture_shot("01_title_warm_window", "Title Screen — scene_00_title_warm_window", [title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui])

	# 02: Prologue — Rain Commute & 24h Convenience Store + Quiet ChoicePills
	_reset_overlays(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	var p0_props: Dictionary[StringName, StringName] = {&"prop_riceball": &"warm", &"prop_veggie_bag": &"resting"}
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_COMMUTE_STORE, p0_props, int(NarrativeTypes.LightingMood.CONVENIENCE_NEON))
	subtitle_ui.show_line("雨这么大，先拿杯热的暖暖手。", "便利店夜班", true)
	subtitle_ui.reveal_all_immediately()
	choices_ui.present_items(
		[&"p0_eat_warm", &"p0_warm_soymilk", &"p0_sit_window"],
		["先吃一口热的", "拿瓶温豆奶", "靠窗坐会儿"],
		true
	)
	await _capture_shot("02_prologue_rain_commute_store", "Prologue — scene_01_rain_commute_store", [title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui])

	# 03: Act I (爱自己) — Night Desk 2700K Warm Lamp + Real RGBA Props
	_reset_overlays(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	var a1_props: Dictionary[StringName, StringName] = {&"prop_desk_lamp": &"lit_2700k", &"prop_steaming_bowl": &"steaming", &"prop_tangerine_whole": &"whole"}
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_NIGHT_DESK, a1_props, int(NarrativeTypes.LightingMood.WARM_LAMP))
	subtitle_ui.show_line("先把手烤暖，剩下的明天再说。", "", true)
	subtitle_ui.reveal_all_immediately()
	await _capture_shot("03_act1_night_desk_self_love", "Act I (爱自己) — scene_02_apt_night_desk", [title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui])

	# 04: WeChat VoiceBar paused at 0:03 hesitation mark (strictly mutually exclusive from ChoicePills)
	_reset_overlays(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	var voice_props: Dictionary[StringName, StringName] = {&"prop_phone_idle": &"unread"}
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_NIGHT_DESK, voice_props, int(NarrativeTypes.LightingMood.WARM_LAMP))
	var voice_state: VoiceNoteViewState = _make_paused_voice_state(&"anchor_chen_apo", 3.0, 12.0)
	voice_ui.render(voice_state, true)
	voice_ui.pause_at_position(3.0)
	subtitle_ui.show_line("停在第三秒，外头雨声刚落下来。", "", true)
	subtitle_ui.reveal_all_immediately()
	await _capture_shot("04_wechat_voice_bar_003", "WeChat VoiceBar paused at 0:03", [title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui])

	# 05: Act II (理解爱) — Hallway Outage & Awning
	_reset_overlays(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	var a2_props: Dictionary[StringName, StringName] = {&"prop_red_stool": &"dry", &"prop_porridge_bag": &"warm"}
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_HALLWAY_AWNING, a2_props, int(NarrativeTypes.LightingMood.RAIN_NIGHT))
	subtitle_ui.show_line("停电二十分钟，楼道里反而能听见喘气声。", "陈阿婆", true)
	subtitle_ui.reveal_all_immediately()
	choices_ui.present_items(
		[&"a2_sit_step", &"a2_hold_light"],
		["坐台阶歇会儿", "把手电照低些"],
		true
	)
	await _capture_shot("05_act2_hallway_outage_awning", "Act II (理解爱) — scene_03_hallway_outage_awning", [title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui])

	# 06: Act III (被人爱) — Dusk Doorway & Steam Kitchen
	_reset_overlays(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	var a3_props: Dictionary[StringName, StringName] = {&"prop_porridge_bag": &"warm", &"prop_umbrella": &"dry"}
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_DUSK_KITCHEN, a3_props, int(NarrativeTypes.LightingMood.STEAM_DUSK))
	subtitle_ui.show_line("门把上挂着保温袋，里面还留着余温。", "", true)
	subtitle_ui.reveal_all_immediately()
	await _capture_shot("06_act3_dusk_doorway_kitchen", "Act III (被人爱) — scene_04_dusk_doorway_kitchen", [title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui])

	# 07: Act IV (爱别人) — Morning Open Window
	_reset_overlays(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	var a4_props: Dictionary[StringName, StringName] = {&"prop_hot_mug": &"warm", &"prop_envelope_stamp": &"stamped"}
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_MORNING_WINDOW, a4_props, int(NarrativeTypes.LightingMood.MORNING_SUN))
	subtitle_ui.show_line("清晨把窗推开，顺手给楼下留一份热的。", "", true)
	subtitle_ui.reveal_all_immediately()
	choices_ui.present_items(
		[&"a4_leave_soup", &"a4_open_window", &"a4_quiet_keep"],
		["留一碗热汤", "把窗再推开", "留给自己"],
		true
	)
	await _capture_shot("07_act4_morning_open_window", "Act IV (爱别人) — scene_05_morning_open_window", [title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui])

	# 08: Warm Keepsake Journal (prop thumbnails + Act I–IV watercolor vignettes, zero scores)
	_reset_overlays(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_MORNING_WINDOW, empty_props, int(NarrativeTypes.LightingMood.MORNING_SUN))
	var ledger: WarmthLedgerState = _build_sample_ledger()
	journal_ui.open_journal(ledger, [], null)
	await _capture_shot("08_keepsake_journal", "Warm Keepsake Journal — 3 lived moments", [title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui])

	# 09: Finale Montage (real 5-plate cosine crossfade + keepsake vignettes)
	_reset_overlays(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_MORNING_WINDOW, empty_props, int(NarrativeTypes.LightingMood.MORNING_SUN))
	if finale_ui.has_method("reload_scene_plates"):
		finale_ui.call("reload_scene_plates")
	var carryout_phrases: Array[String] = [
		"先把自己照顾暖和。",
		"慢一点也没关系。",
		"明天见。",
	]
	finale_ui.start_montage(ledger, carryout_phrases[0], carryout_phrases)
	finale_ui.advance_time(6.5)
	await _capture_shot("09_finale_montage", "Finale Montage — lived moments playback", [title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui])

	# 10: Finale Exits (equal-dignity exits + unwatermarked carryout phrase)
	finale_ui.skip_to_exits()
	await _capture_shot("10_finale_exits", "Finale Exits — equal-dignity endings & carryout phrase", [title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui])

	# 11: Quiet Pause & Settings Menu
	_reset_overlays(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_NIGHT_DESK, empty_props, int(NarrativeTypes.LightingMood.WARM_LAMP))
	pause_ui.open_menu(base_settings)
	await _capture_shot("11_quiet_pause_settings", "Quiet Pause & Accessibility Settings", [title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui])

	# 12: 1.35x Elder Font Scale (strictly <= 16 CJK chars single-line + ChoicePills, 85% pure picture respected)
	_reset_overlays(title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui)
	var elder_settings: Dictionary = base_settings.duplicate(true)
	elder_settings["font_scale"] = 1.35
	_apply_settings_all(stage, hud_coord, title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui, elder_settings)
	_load_stage_with_preset(stage, subtitle_ui, SceneStage25D.STAGE_DUSK_KITCHEN, empty_props, int(NarrativeTypes.LightingMood.STEAM_DUSK))
	subtitle_ui.show_line("热汤放桌上了，慢点喝。", "陈阿婆", true)
	subtitle_ui.reveal_all_immediately()
	choices_ui.present_items(
		[&"elder_ok", &"elder_sit"],
		["这就喝", "一起坐会"],
		true
	)
	await _capture_shot("12_elder_font_135x", "1.35x Elder Font Scale — single-line <=16 chars + scaled UI", [title_ui, subtitle_ui, choices_ui, voice_ui, journal_ui, finale_ui, pause_ui])

	_assert_true(_shots.size() >= 10, "captured >= 10 live 1280x720 gallery PNGs (count=%d)" % _shots.size())

	voice_state = null
	ledger = null
	if main_node.has_method("prepare_shutdown"):
		main_node.call("prepare_shutdown")
	main_node.queue_free()
	await _wait_frames(3)
	_finish_and_quit(display_name, adapter_name, adapter_vendor, api_version)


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


func _collect_hud_rects(widgets: Array) -> Array[Dictionary]:
	var rects: Array[Dictionary] = []
	for w_var: Variant in widgets:
		if not (w_var is Control):
			continue
		var ctrl: Control = w_var as Control
		if not ctrl.is_visible_in_tree() or ctrl.modulate.a <= 0.02:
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
			# Upper-right calibrated title lockup box
			var lockup: Control = ctrl.find_child("TitleLockup", true, false) as Control
			sub_rect = lockup.get_global_rect() if (lockup != null and lockup.is_visible_in_tree()) else Rect2(680.0, 72.0, 540.0, 240.0)
		else:
			continue
		if sub_rect.size.x > 1.0 and sub_rect.size.y > 1.0:
			rects.append({
				"node": String(ctrl.name),
				"x": snappedf(sub_rect.position.x, 0.1),
				"y": snappedf(sub_rect.position.y, 0.1),
				"w": snappedf(sub_rect.size.x, 0.1),
				"h": snappedf(sub_rect.size.y, 0.1),
			})
	return rects


func _capture_shot(shot_id: String, description: String, widgets: Array = []) -> void:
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
	_assert_true(
		w == TARGET_WIDTH and h == TARGET_HEIGHT,
		"%s resolution is 1280x720 (got=%dx%d)" % [shot_id, w, h]
	)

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
		"hud_rects": _collect_hud_rects(widgets),
	}

	var filename: String = shot_id + ".png"
	_shots.append({
		"id": shot_id,
		"filename": filename,
		"description": description,
		"path": file_path,
		"width": w,
		"height": h,
		"sha256": _sha256_file(file_path),
		"size_bytes": size_bytes,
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


func _reset_overlays(
	title_ui: TitleScreen,
	subtitle_ui: MinimalSubtitleBar,
	choices_ui: ChoicePills,
	voice_ui: WeChatVoiceBar,
	journal_ui: WarmKeepsakeJournal,
	finale_ui: FinaleMontageView,
	pause_ui: QuietPauseMenu
) -> void:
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


func _finish_and_quit(display_name: String, adapter_name: String, adapter_vendor: String, api_version: String) -> void:
	var game_dir: String = ProjectSettings.globalize_path("res://").simplify_path()
	if game_dir.ends_with("/"):
		game_dir = game_dir.left(game_dir.length() - 1)
	var repo_root: String = game_dir.get_base_dir()
	var git_sha: String = _resolve_git_head_sha(repo_root)
	var all_ok: bool = (_failed == 0 and _shots.size() == 12)
	var verdict: String = "PASS" if all_ok else "FAIL"
	var report: Dictionary = {
		"suite": "capture_live_gallery",
		"ok": all_ok,
		"verdict": verdict,
		"git_head_sha": git_sha,
		"captured_at_utc": Time.get_datetime_string_from_system(true) + "Z",
		"display_server": display_name,
		"gpu_adapter": adapter_name,
		"gpu_vendor": adapter_vendor,
		"gpu_api_version": api_version,
		"gallery_dir": _out_dir,
		"captured_count": _shots.size(),
		"assertions_passed": _passed,
		"assertions_failed": _failed,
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
			"display_server": display_name,
			"adapter": adapter_name,
			"vendor": adapter_vendor,
			"api": api_version,
			"captured_count": _shots.size(),
		}, "  ") + "\n")
		gmf.close()
	var layout_path: String = _out_dir.path_join("ui_layout_dump.json")
	var lf: FileAccess = FileAccess.open(layout_path, FileAccess.WRITE)
	if lf != null:
		lf.store_string(JSON.stringify({"frames": _ui_layout_frames}, "  ") + "\n")
		lf.close()
	print(JSON.stringify(report, "  "))
	quit(1 if _failed > 0 or _shots.size() < 10 else 0)
