extends SceneTree

## Non-headless real-GPU 5-shot gallery capture for 《留一颗给明早》（Prototype D）.
## Supports --out-dir=<path>; defaults to <repo>/build/v9_swarm/proto_d_gallery.

const SCENE_PATH: String = "res://scenes/prototype_d/save_heart_for_tomorrow.tscn"
const MAIN_SCRIPT: GDScript = preload("res://scripts/prototype_d/prototype_d_main.gd")
const MORPH_CYLINDER: int = 0
const MORPH_SEAL: int = 3
const TARGET_WIDTH: int = 1280
const TARGET_HEIGHT: int = 720
const SETTLE_FRAMES: int = 8

var _out_dir: String = ""
var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []
var _shots: Array[Dictionary] = []


func _initialize() -> void:
	_out_dir = _resolve_default_out_dir()
	_parse_args()
	call_deferred("_run_capture")


static func _resolve_default_out_dir() -> String:
	var game_dir: String = ProjectSettings.globalize_path("res://").simplify_path()
	if game_dir.ends_with("/"):
		game_dir = game_dir.left(game_dir.length() - 1)
	var repo_root: String = game_dir.get_base_dir()
	return repo_root.path_join("build/v9_swarm/proto_d_gallery")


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


func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		_failures.append(label)
		push_error("FAIL: " + label)


func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await process_frame


func _capture_shot(filename: String, main: Node3D, settle: int = SETTLE_FRAMES) -> void:
	await _wait_frames(settle)
	var tex: ViewportTexture = root.get_texture()
	_assert_true(tex != null, "viewport texture valid for " + filename)
	if tex == null:
		return
	var img: Image = tex.get_image()
	_assert_true(img != null and not img.is_empty(), "image non-empty for " + filename)
	if img == null or img.is_empty():
		return
	var save_path: String = _out_dir.path_join(filename)
	var err: Error = img.save_png(save_path)
	_assert_true(err == OK, "saved PNG " + filename)
	if err == OK:
		_shots.append({
			"filename": filename,
			"width": img.get_width(),
			"height": img.get_height(),
			"sha256": _sha256_file(save_path),
			"state_summary": main.call("get_state_summary") as Dictionary,
		})


func _run_capture() -> void:
	var display_name: String = DisplayServer.get_name()
	var adapter_name: String = RenderingServer.get_video_adapter_name()
	var adapter_vendor: String = RenderingServer.get_video_adapter_vendor()
	var api_version: String = RenderingServer.get_video_adapter_api_version()

	_assert_true(display_name != "headless", "GPU capture must not run headless (display=%s)" % display_name)
	if display_name != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_size(Vector2i(TARGET_WIDTH, TARGET_HEIGHT))
		root.size = Vector2i(TARGET_WIDTH, TARGET_HEIGHT)
		root.content_scale_size = Vector2i(TARGET_WIDTH, TARGET_HEIGHT)

	var dir_err: Error = DirAccess.make_dir_recursive_absolute(_out_dir)
	_assert_true(dir_err == OK or dir_err == ERR_ALREADY_EXISTS, "output directory ready: " + _out_dir)

	var packed_res: Resource = ResourceLoader.load(SCENE_PATH)
	_assert_true(packed_res is PackedScene, "save_heart_for_tomorrow.tscn loads as PackedScene")
	if not (packed_res is PackedScene):
		_finish_and_quit(display_name, adapter_name, adapter_vendor, api_version)
		return

	var main: Node3D = (packed_res as PackedScene).instantiate() as Node3D
	_assert_true(main != null and main.get_script() == MAIN_SCRIPT, "PrototypeDMain instantiates cleanly")
	if main == null or main.get_script() != MAIN_SCRIPT:
		_finish_and_quit(display_name, adapter_name, adapter_vendor, api_version)
		return

	root.add_child(main)
	await _wait_frames(SETTLE_FRAMES)

	# 01: 雨夜 3D 书桌开局 + 纤细红笔悬停在发光箭头起点 + 冷灰明早盒
	main.call("reset_run")
	main.call("set_cursor_visual_mode", 1, Vector3(-2.35, 0.24, -0.58))
	await _capture_shot("01_opening_rain_desk.png", main, 10)

	# 02: 光标变形为红笔，正在划掉 strike_food「随便应付」留下红爱心印记
	main.call("preview_strike_progress", &"strike_food", 0.58)
	await _capture_shot("02_pen_striking_word.png", main, 10)

	# 03: 已完成 strike_food + strike_lamp（暖灯铺满、热杯冒蒸汽、光标长大到 1.04）+ 红楔子撑开「今晚 | 明天」
	main.call("force_complete_strike", &"strike_food")
	main.call("force_complete_strike", &"strike_lamp")
	main.call("preview_wedge_progress", 0.62)
	main.call("set_cursor_visual_mode", 2, Vector3(-0.72, 0.28, 1.06))
	await _capture_shot("03_warmed_lamp_mug_wedge.png", main, 14)

	# 04: 已展开「留一份」，光标变形为火漆印封存剩余 16 余力进右侧发金光的明日保温盒
	main.call("force_complete_wedge")
	main.call("preview_seal_pose", 0.75)
	await _capture_shot("04_seal_tomorrow_box.png", main, 14)

	# 05: 跨夜大翻转晴朗晨光 + 昨晚真话纸条压在保温盒/热茶旁 + 最饱满发光长大的红光标（54♥ / 1.32）+ 简洁结局卡
	main.call("force_seal_tomorrow")
	main.call("set_cursor_visual_mode", MORPH_CYLINDER, Vector3(1.66, 0.56, -0.45))
	await _capture_shot("05_morning_payoff.png", main, 22)

	main.call("prepare_shutdown")
	main.queue_free()
	await _wait_frames(3)
	_finish_and_quit(display_name, adapter_name, adapter_vendor, api_version)


func _finish_and_quit(display_name: String, adapter_name: String, adapter_vendor: String, api_version: String) -> void:
	var game_dir: String = ProjectSettings.globalize_path("res://").simplify_path()
	if game_dir.ends_with("/"):
		game_dir = game_dir.left(game_dir.length() - 1)
	var repo_root: String = game_dir.get_base_dir()
	var git_sha: String = _resolve_git_head_sha(repo_root)
	var all_ok: bool = (_failed == 0 and _shots.size() == 5)
	var report: Dictionary = {
		"suite": "capture_prototype_d",
		"ok": all_ok,
		"verdict": "PASS" if all_ok else "FAIL",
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
	var manifest_path: String = _out_dir.path_join("proto_d_manifest.json")
	var mf: FileAccess = FileAccess.open(manifest_path, FileAccess.WRITE)
	if mf != null:
		mf.store_string(JSON.stringify(report, "  ") + "\n")
		mf.close()
	print(JSON.stringify(report, "  "))
	quit(1 if not all_ok else 0)
