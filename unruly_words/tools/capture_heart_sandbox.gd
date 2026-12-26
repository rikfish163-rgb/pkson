extends SceneTree

const SANDBOX_SCENE: PackedScene = preload("res://scenes/heart_cursor_sandbox.tscn")
const VIEWPORT_SIZE: Vector2i = Vector2i(1280, 720)
var _root: Node
var _out_dir: String = "user://heart_sandbox_captures"
var _head_sha: String = "unknown"
var _shots: Array[Dictionary] = []
var _errors: Array[String] = []

func _initialize() -> void:
	_parse_arguments()
	call_deferred("_run")

func _run() -> void:
	get_root().size = VIEWPORT_SIZE
	_root = SANDBOX_SCENE.instantiate() as Node
	root.add_child(_root)
	await process_frame
	await process_frame
	_root.call("load_stage", 1)
	_root.call("fast_forward_animations", 0.35)
	await process_frame
	_capture("01_idle_cylinder.png")
	_root.call("load_stage", 1)
	_root.call("simulate_hover_target")
	_root.call("simulate_swipe", 0.05, 0.72, 16)
	_root.call("fast_forward_animations", 0.18)
	await process_frame
	_capture("02_pen_heart_trail.png")
	_root.call("load_stage", 2)
	_root.call("simulate_hover_target")
	_root.call("simulate_swipe", 0.0, 0.85, 16)
	_root.call("simulate_swipe_release")
	_root.call("fast_forward_animations", 0.12)
	await process_frame
	_capture("03_truth_revealed.png")
	_root.call("load_stage", 3)
	_root.call("simulate_hover_target")
	_root.call("simulate_wedge_drag", 0.75, true)
	_root.call("fast_forward_animations", 0.22)
	await process_frame
	_capture("04_wedge_unfold.png")
	var manifest: Dictionary = _build_manifest()
	_write_manifest(manifest)
	_root.call("cleanup")
	_root.queue_free()
	await process_frame
	await process_frame
	if _errors.is_empty():
		quit(0)
	else:
		quit(1)

func _parse_arguments() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out-dir="):
			_out_dir = arg.trim_prefix("--out-dir=")
		elif arg.begins_with("--head-sha="):
			_head_sha = arg.trim_prefix("--head-sha=")
	if _out_dir.begins_with("user://"):
		_out_dir = ProjectSettings.globalize_path(_out_dir)
	DirAccess.make_dir_recursive_absolute(_out_dir)

func _capture(filename: String) -> void:
	var path: String = _out_dir.path_join(filename)
	var image: Image = get_root().get_texture().get_image()
	if image == null or image.is_empty():
		_errors.append(filename + ": empty viewport image")
		return
	var save_error: Error = image.save_png(path)
	if save_error != OK:
		_errors.append(filename + ": save error " + str(save_error))
		return
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		_errors.append(filename + ": unreadable output")
		return
	var data: PackedByteArray = file.get_buffer(file.get_length())
	file.close()
	var digest: HashingContext = HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(data)
	var hash_hex: String = digest.finish().hex_encode()
	_shots.append({
		"filename": filename,
		"width": image.get_width(),
		"height": image.get_height(),
		"bytes": data.size(),
		"sha256": hash_hex,
	})

func _build_manifest() -> Dictionary:
	return {
		"schema": "heart.sandbox.manifest.v1",
		"ok": _errors.is_empty() and _shots.size() == 4,
		"git_head_sha": _head_sha,
		"count": _shots.size(),
		"viewport": [VIEWPORT_SIZE.x, VIEWPORT_SIZE.y],
		"captured_at_utc": Time.get_datetime_string_from_system(true, true),
		"shots": _shots,
		"errors": _errors,
	}

func _write_manifest(manifest: Dictionary) -> void:
	var path: String = _out_dir.path_join("sandbox_manifest.json")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_errors.append("manifest: unable to open")
		return
	file.store_string(JSON.stringify(manifest, "\t"))
	file.close()
