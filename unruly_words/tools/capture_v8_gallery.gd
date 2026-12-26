extends SceneTree
## RTX 3070 真机 GPU 画廊截屏脚本（v8.0.6 · 14 张 1280x720 标准验收画廊）
## 用法：
##   1) 语法校验：godot --headless --path /home/dianrobot/pkson/unruly_words --check-only --script res://tools/capture_v8_gallery.gd
##   2) 无头演练：godot --headless --path /home/dianrobot/pkson/unruly_words --script res://tools/capture_v8_gallery.gd -- --dry-run
##   3) 真机截屏：DISPLAY=:0 XAUTHORITY=/run/user/1000/gdm/Xauthority godot --audio-driver Dummy --path /home/dianrobot/pkson/unruly_words --script res://tools/capture_v8_gallery.gd

const VIEWPORT_SIZE := Vector2i(1280, 720)
const DEFAULT_OUT_DIR := "/home/dianrobot/pkson/build/v8_gallery"

const LIGHT_PHASES: Array[String] = ["night", "lamp", "overcast", "dusk", "morning"]
const QUADRANTS: Array[String] = ["QUAD_DESK", "QUAD_WINDOW", "QUAD_KITCHEN_CORNER", "QUAD_SHELF"]

const FALLBACK_PHASE_TOKENS: Dictionary = {
	"night": {
		"bg": Color("142436"), "wall": Color("213245"),
		"sun_color": Color("8AB4E1"), "sun_energy": 0.46,
		"lamp_color": Color("FFB870"), "lamp_energy": 0.92,
		"amb_color": Color("6B84A0"), "amb_energy": 0.46,
		"exposure": 0.94, "day": 0.0, "rain": 0.90, "fog": 0.12,
		"hdri": "dikhololo_night_1k.hdr",
	},
	"lamp": {
		"bg": Color("221B16"), "wall": Color("443327"),
		"sun_color": Color("A9BCD4"), "sun_energy": 0.36,
		"lamp_color": Color("FFB978"), "lamp_energy": 1.28,
		"amb_color": Color("9E826B"), "amb_energy": 0.48,
		"exposure": 0.92, "day": 0.17, "rain": 0.25, "fog": 0.06,
		"hdri": "cayley_interior_1k.hdr",
	},
	"overcast": {
		"bg": Color("6E7378"), "wall": Color("A5A29A"),
		"sun_color": Color("D4DAE0"), "sun_energy": 0.72,
		"lamp_color": Color("FFD099"), "lamp_energy": 0.56,
		"amb_color": Color("B5BAC0"), "amb_energy": 0.55,
		"exposure": 0.88, "day": 0.38, "rain": 0.15, "fog": 0.42,
		"hdri": "cayley_interior_1k.hdr",
	},
	"dusk": {
		"bg": Color("8E6254"), "wall": Color("B3876B"),
		"sun_color": Color("FFBA7A"), "sun_energy": 0.88,
		"lamp_color": Color("FFC478"), "lamp_energy": 0.58,
		"amb_color": Color("CFA38A"), "amb_energy": 0.52,
		"exposure": 0.90, "day": 0.57, "rain": 0.0, "fog": 0.14,
		"hdri": "belfast_sunset_puresky_1k.hdr",
	},
	"morning": {
		"bg": Color("9FB4BA"), "wall": Color("D4D8CD"),
		"sun_color": Color("FFE4B8"), "sun_energy": 1.06,
		"lamp_color": Color("FFD89B"), "lamp_energy": 0.30,
		"amb_color": Color("C6D2D4"), "amb_energy": 0.56,
		"exposure": 0.84, "day": 1.0, "rain": 0.0, "fog": 0.08,
		"hdri": "kloofendal_misty_morning_puresky_1k.hdr",
	},
}

const CAMERA_POSES: Dictionary = {
	"TITLE": {"pos": Vector3(0.18, 0.98, 1.92), "target": Vector3(0.0, 0.22, -0.04), "fov": 40.0},
	"LETTER": {"pos": Vector3(0.0, 1.48, 1.36), "target": Vector3(0.0, 0.04, 0.0), "fov": 39.0},
	"QUAD_DESK": {"pos": Vector3(0.0, 1.72, 1.46), "target": Vector3(0.0, 0.03, 0.04), "fov": 40.0},
	"QUAD_WINDOW": {"pos": Vector3(0.18, 0.92, 0.68), "target": Vector3(0.04, 0.62, -0.88), "fov": 43.0},
	"QUAD_KITCHEN_CORNER": {"pos": Vector3(-1.18, 1.02, 0.95), "target": Vector3(-2.22, 0.45, -0.35), "fov": 43.0},
	"QUAD_SHELF": {"pos": Vector3(1.18, 1.04, 0.92), "target": Vector3(2.15, 0.52, -0.48), "fov": 43.0},
	"JOURNAL_FOCUS": {"pos": Vector3(-0.32, 1.56, 1.34), "target": Vector3(-0.28, 0.03, 0.02), "fov": 39.0},
	"END": {"pos": Vector3(0.0, 0.78, 1.56), "target": Vector3(0.0, 0.22, -0.02), "fov": 38.0},
}

var _dry_run: bool = false
var _out_dir: String = DEFAULT_OUT_DIR
var _initial_children: Array[Node] = []
var _spawned_autoloads: Array[Node] = []

var _stage_root: Node = null
var _app_root_v8: Node = null
var _desk_world: Node3D = null
var _room_quadrants: Node3D = null
var _lighting_director: Node = null
var _camera_rig: Node = null
var _vfx_coordinator: Node = null
var _word_board: Node3D = null
var _cursor_node: Node3D = null

var _fallback_quads_root: Node3D = null
var _fallback_board_root: Node3D = null
var _active_camera: Camera3D = null
var _studio_bounce_light: DirectionalLight3D = null

var _ui_layer: CanvasLayer = null
var _ui_root: Control = null
var _v8_title_ui: Control = null
var _v8_hud_ui: Node = null
var _v8_journal_ui: Control = null
var _v8_finale_ui: Control = null
var _fallback_overlay: Control = null

var _font_main: Font = null
var _model_slots_script: Script = null
var _palette_script: Script = null
var _editorial_theme_script: Script = null
var _captured_files: Array[String] = []
var _shot_records: Array[Dictionary] = []
var _head_sha: String = "UNKNOWN"
var _errors: Array[String] = []


func _initialize() -> void:
	_parse_cli_args()
	for ch: Node in root.get_children():
		_initial_children.append(ch)
	call_deferred("_run_gallery_pipeline")


func _parse_cli_args() -> void:
	var all_args: PackedStringArray = OS.get_cmdline_args()
	all_args.append_array(OS.get_cmdline_user_args())
	var idx: int = 0
	while idx < all_args.size():
		var arg: String = String(all_args[idx])
		if arg == "--dry-run":
			_dry_run = true
		elif arg.begins_with("--out-dir="):
			_out_dir = arg.substr("--out-dir=".length()).strip_edges()
		elif arg == "--out-dir" and idx + 1 < all_args.size():
			_out_dir = String(all_args[idx + 1]).strip_edges()
			idx += 1
		elif arg.begins_with("--head-sha="):
			_head_sha = arg.substr("--head-sha=".length()).strip_edges()
		elif arg == "--head-sha" and idx + 1 < all_args.size():
			_head_sha = String(all_args[idx + 1]).strip_edges()
			idx += 1
		idx += 1
	if _head_sha.is_empty():
		_head_sha = "UNKNOWN"
	if _out_dir.is_empty():
		_out_dir = DEFAULT_OUT_DIR
	if DisplayServer.get_name() == "headless" and not _dry_run:
		# Headless uses Dummy rasterizer where viewport textures cannot be read back as real GPU frames.
		_dry_run = true


func _soft_load_script(path: String) -> Script:
	if not ResourceLoader.exists(path):
		return null
	var res: Variant = load(path)
	if res is Script and (res as Script).can_instantiate():
		return res as Script
	return null


func _soft_load_texture(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	var res: Variant = load(path)
	if res is Texture2D:
		return res as Texture2D
	return null


func _soft_load_font(path: String) -> Font:
	if not ResourceLoader.exists(path):
		return null
	var res: Variant = load(path)
	if res is Font:
		return res as Font
	return null


func _configure_viewport() -> void:
	root.content_scale_size = VIEWPORT_SIZE
	root.size = VIEWPORT_SIZE
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(VIEWPORT_SIZE)


func _ensure_autoloads() -> void:
	# Silence any existing legacy Sfx autoload so missing keys (like "overcast") never touch audio streams.
	var existing_sfx: Node = root.get_node_or_null("Sfx")
	if existing_sfx != null:
		existing_sfx.set("has_output", false)

	if root.get_node_or_null("EventBus") == null:
		var eb_scr: Script = _soft_load_script("res://scripts/core/event_bus.gd")
		if eb_scr != null:
			var eb: Node = eb_scr.new() as Node
			eb.name = "EventBus"
			root.add_child(eb)
			_spawned_autoloads.append(eb)

	if root.get_node_or_null("AudioDirector") == null:
		var ad_scr: Script = _soft_load_script("res://scripts/audio/audio_director.gd")
		if ad_scr != null:
			var ad: Node = ad_scr.new() as Node
			ad.name = "AudioDirector"
			ad.set("has_output", false)
			root.add_child(ad)
			_spawned_autoloads.append(ad)
			if root.get_node_or_null("Sfx") == null:
				var sfx_alias: Node = ad_scr.new() as Node
				sfx_alias.name = "Sfx"
				sfx_alias.set("has_output", false)
				root.add_child(sfx_alias)
				_spawned_autoloads.append(sfx_alias)

	if root.get_node_or_null("SoulLedger") == null:
		var sl_scr: Script = _soft_load_script("res://scripts/core/soul_ledger.gd")
		if sl_scr != null:
			var sl: Node = sl_scr.new() as Node
			sl.name = "SoulLedger"
			sl.set("memory_only", true)
			sl.set("preview", true)
			root.add_child(sl)
			_spawned_autoloads.append(sl)
			_seed_demo_ledger_entries(sl)

	if root.get_node_or_null("SoulJournal") == null:
		var sj_scr: Script = _soft_load_script("res://scripts/soul_journal.gd")
		if sj_scr != null:
			var sj: Node = sj_scr.new() as Node
			sj.name = "SoulJournal"
			sj.set("preview", true)
			root.add_child(sj)
			_spawned_autoloads.append(sj)
			if sj.has_method("record_act"):
				sj.call("record_act", 1, "改完第七版，再先吃饭。", "先吃饭。", "一 · 没有把自己丢下")
				sj.call("record_act", 2, "怕打扰你，算了。", "我给你留了热面。", "二 · 有人为我留过位置")
				sj.call("record_act", 3, "等以后不忙再说。", "今晚我在。", "三 · 我也想留一点位置")


func _seed_demo_ledger_entries(sl: Node) -> void:
	# Replace domains with memory_only instances so zero disk files in user:// are touched.
	var state_scr: Script = _soft_load_script("res://scripts/domain/state_ledger_domain.gd")
	if state_scr != null:
		var mem_state: Object = state_scr.new("user://gallery_sandbox/", true) as Object
		if mem_state != null and mem_state.has_method("load_or_recover"):
			mem_state.call("load_or_recover")
		sl.set("state", mem_state)
	var codex_scr: Script = _soft_load_script("res://scripts/domain/meta_codex_domain.gd")
	if codex_scr != null:
		var mem_codex: Object = codex_scr.new("user://gallery_sandbox/", true) as Object
		if mem_codex != null and mem_codex.has_method("load"):
			mem_codex.call("load")
		sl.set("codex", mem_codex)
	var settings_scr: Script = _soft_load_script("res://scripts/domain/settings_domain.gd")
	if settings_scr != null:
		var mem_settings: Object = settings_scr.new("user://gallery_sandbox/", true) as Object
		if mem_settings != null and mem_settings.has_method("load"):
			mem_settings.call("load")
		if mem_settings != null and mem_settings.has_method("set_setting"):
			mem_settings.call("set_setting", "reduced_motion", true)
		sl.set("settings", mem_settings)
	sl.set("memory_only", true)
	sl.set("preview", true)

	if sl.has_method("record_act"):
		sl.call("record_act", 1, "改完第七版，再先吃饭。", "先吃饭。", "一 · 没有把自己丢下")
		sl.call("record_act", 2, "怕麻烦别人，自己扛着。", "谢谢你替我留了灯。", "二 · 有人为我留过位置")
		sl.call("record_act", 3, "等完全准备好再开口。", "我在，慢慢说就好。", "三 · 我也想留一点位置")

	if sl.has_method("commit_entry"):
		sl.call("commit_entry", {
			"entry_id": "e_day01_noodles",
			"node_id": "LVL_01",
			"act": 0,
			"day": 1,
			"column": "self_care",
			"quadrant": "QUAD_DESK",
			"verb": "VERB_STRIKE",
			"kept_segments": ["先", "吃饭。"],
			"struck_segments": ["改完第七版，再"],
			"bound_prop_id": "prop_noodle_bowl",
			"delivery_state": "acted",
			"opt_in_reality": true,
		})
		sl.call("commit_entry", {
			"entry_id": "e_day09_lamp",
			"node_id": "LVL_07",
			"act": 2,
			"day": 9,
			"column": "received_warmth",
			"quadrant": "QUAD_KITCHEN_CORNER",
			"verb": "VERB_WEDGE",
			"kept_segments": ["冰箱里", "留了热汤。"],
			"struck_segments": ["别等我了，"],
			"bound_prop_id": "prop_mug_warm",
			"delivery_state": "kept_warm",
			"opt_in_reality": true,
		})
		sl.call("commit_entry", {
			"entry_id": "e_day21_imprint",
			"node_id": "LVL_16",
			"act": 4,
			"day": 21,
			"column": "shared_space",
			"quadrant": "QUAD_SHELF",
			"verb": "VERB_IMPRINT",
			"kept_segments": ["我", "在。"],
			"struck_segments": ["也许不该打扰，"],
			"bound_prop_id": "prop_soul_journal",
			"delivery_state": "sealed",
			"opt_in_reality": true,
		})


func _build_gallery_stage() -> void:
	_font_main = _soft_load_font("res://assets/fonts/PaperDesk.ttf")
	_model_slots_script = _soft_load_script("res://scripts/model_slots.gd")
	_palette_script = _soft_load_script("res://scripts/ui/art_palette_tokens.gd")
	_editorial_theme_script = _soft_load_script("res://scripts/ui/editorial_theme.gd")

	_stage_root = Node3D.new()
	_stage_root.name = "GalleryStage"
	root.add_child(_stage_root)

	# 1. Soft-probe AppRootV8 (if qa-1 has landed and is self-contained without triggering quit).
	var app_scr: Script = _soft_load_script("res://scripts/core/app_root_v8.gd")
	if app_scr != null:
		var candidate: Variant = app_scr.new()
		if candidate is Node:
			_app_root_v8 = candidate as Node
			_app_root_v8.name = "AppRootV8"
			if "auto_parse_cli" in _app_root_v8:
				_app_root_v8.set("auto_parse_cli", false)
			if "gallery_mode" in _app_root_v8:
				_app_root_v8.set("gallery_mode", true)
			_stage_root.add_child(_app_root_v8)

	# 2. Discover or build DeskWorld / RoomQuadrants / LightingDirector / CameraRig / VfxCoordinator.
	if _app_root_v8 != null:
		_desk_world = _find_typed_3d(_app_root_v8, ["desk_world", "DeskWorld"])
		_room_quadrants = _find_typed_3d(_app_root_v8, ["room_quadrants", "quadrants", "RoomQuadrants"])
		_lighting_director = _find_member_or_child(_app_root_v8, ["lighting_director", "LightingDirector"])
		_camera_rig = _find_member_or_child(_app_root_v8, ["camera_rig", "CameraRig"])
		_vfx_coordinator = _find_member_or_child(_app_root_v8, ["vfx_coordinator", "VfxCoordinator"])
		_word_board = _find_typed_3d(_app_root_v8, ["word_board", "WordBoard"])

	if _desk_world == null and _room_quadrants == null:
		var dw_scr: Script = _soft_load_script("res://scripts/desk_world.gd")
		if dw_scr != null:
			var dw_inst: Variant = dw_scr.new()
			if dw_inst is Node3D:
				_desk_world = dw_inst as Node3D
				_desk_world.name = "DeskWorld"
				_stage_root.add_child(_desk_world)

	if _desk_world != null:
		if _room_quadrants == null:
			_room_quadrants = _find_typed_3d(_desk_world, ["quadrants", "RoomQuadrants"])
		if _lighting_director == null:
			_lighting_director = _find_member_or_child(_desk_world, ["lighting_director", "LightingDirector"])
		if _camera_rig == null:
			_camera_rig = _find_member_or_child(_desk_world, ["camera_rig", "CameraRig"])
		if _vfx_coordinator == null:
			_vfx_coordinator = _find_member_or_child(_desk_world, ["vfx_coordinator", "VfxCoordinator"])

	if _room_quadrants == null:
		var rq_scr: Script = _soft_load_script("res://scripts/world/room_quadrants.gd")
		if rq_scr != null:
			var rq_inst: Variant = rq_scr.new()
			if rq_inst is Node3D:
				_room_quadrants = rq_inst as Node3D
				_room_quadrants.name = "RoomQuadrants"
				_stage_root.add_child(_room_quadrants)

	if _lighting_director == null:
		var ld_scr: Script = _soft_load_script("res://scripts/world/lighting_director.gd")
		if ld_scr != null:
			var ld_inst: Variant = ld_scr.new()
			if ld_inst is Node:
				_lighting_director = ld_inst as Node
				_lighting_director.name = "LightingDirector"
				_stage_root.add_child(_lighting_director)
				if _desk_world != null and _lighting_director.has_method("bind_scene_nodes"):
					_lighting_director.call(
						"bind_scene_nodes",
						_desk_world.get("world_env"),
						_desk_world.get("sun_light"),
						_desk_world.get("lamp_spot"),
						_desk_world.get("cursor_light")
					)

	if _vfx_coordinator == null:
		var vfx_scr: Script = _soft_load_script("res://scripts/world/vfx_coordinator.gd")
		if vfx_scr != null:
			var vfx_inst: Variant = vfx_scr.new()
			if vfx_inst is Node:
				_vfx_coordinator = vfx_inst as Node
				_vfx_coordinator.name = "VfxCoordinator"
				_stage_root.add_child(_vfx_coordinator)

	# Ensure we have an active Camera3D and optional CameraRig.
	_resolve_or_create_camera()

	# If RoomQuadrants has not landed yet, populate authentic 4-quadrant .glb props fallback.
	if _room_quadrants == null:
		_build_fallback_quadrant_props()

	# Add subtle warm fill lights for side quadrants (Kitchen Corner & Keepsake Shelf) so they render clearly.
	_build_side_quadrant_fills()

	# Soft-load WordBoard + Cursor + Fallback 3D Tiles.
	_setup_board_and_cursor()

	# Soft-load v8 UI suite + fallback editorial overlay layer.
	_setup_ui_layers()


func _find_member_or_child(host: Node, names: Array) -> Node:
	if host == null:
		return null
	for raw_name: Variant in names:
		var key: String = String(raw_name)
		var prop_val: Variant = host.get(key)
		if prop_val is Node:
			return prop_val as Node
		var child: Node = host.find_child(key, true, false)
		if child != null:
			return child
	return null


func _find_typed_3d(host: Node, names: Array) -> Node3D:
	var n: Node = _find_member_or_child(host, names)
	if n is Node3D:
		return n as Node3D
	return null


func _resolve_or_create_camera() -> void:
	if _desk_world != null:
		var dw_cam: Variant = _desk_world.get("cam")
		if dw_cam is Camera3D:
			_active_camera = dw_cam as Camera3D

	if _camera_rig == null:
		var cr_scr: Script = _soft_load_script("res://scripts/world/camera_rig.gd")
		if cr_scr != null:
			var cr_inst: Variant = cr_scr.new()
			if cr_inst is Node:
				_camera_rig = cr_inst as Node
				_camera_rig.name = "CameraRig"
				_stage_root.add_child(_camera_rig)

	if _camera_rig != null:
		if _active_camera != null and _camera_rig.has_method("attach_camera"):
			_camera_rig.call("attach_camera", _active_camera)
		elif _active_camera == null and _camera_rig.has_method("get_camera"):
			var rig_cam: Variant = _camera_rig.call("get_camera")
			if rig_cam is Camera3D:
				_active_camera = rig_cam as Camera3D

	if _active_camera == null:
		_active_camera = Camera3D.new()
		_active_camera.name = "GalleryCamera3D"
		_active_camera.fov = 40.0
		_active_camera.near = 0.05
		_active_camera.far = 35.0
		_active_camera.current = true
		_stage_root.add_child(_active_camera)
		if _camera_rig != null and _camera_rig.has_method("attach_camera"):
			_camera_rig.call("attach_camera", _active_camera)
	else:
		_active_camera.current = true


func _make_slot_model(slot_name: String, target_size: Vector3) -> Node3D:
	if _model_slots_script != null and _model_slots_script.has_method("make"):
		var made: Variant = _model_slots_script.call("make", slot_name, target_size)
		if made is Node3D:
			return made as Node3D
	var glb_path: String = "res://assets/models/%s.glb" % slot_name
	if ResourceLoader.exists(glb_path):
		var packed: Variant = load(glb_path)
		if packed is PackedScene:
			var inst: Variant = (packed as PackedScene).instantiate()
			if inst is Node3D:
				return inst as Node3D
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = target_size
	box.mesh = bm
	box.position.y = target_size.y * 0.5
	var holder := Node3D.new()
	holder.add_child(box)
	return holder


func _make_std_mat(col: Color, rough: float = 0.65, metal: float = 0.0, tex: Texture2D = null) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	mat.metallic = metal
	if tex != null:
		mat.albedo_texture = tex
	return mat


func _build_fallback_quadrant_props() -> void:
	_fallback_quads_root = Node3D.new()
	_fallback_quads_root.name = "FallbackQuadrantProps"
	_stage_root.add_child(_fallback_quads_root)

	var walnut_mat: StandardMaterial3D = _make_std_mat(Color("4E3828"), 0.52, 0.04)
	var wall_mat: StandardMaterial3D = _make_std_mat(Color("3A2C22"), 0.92, 0.0)
	var floor_mat: StandardMaterial3D = _make_std_mat(Color("2E221A"), 0.72, 0.02)

	# Room floor & subtle side walls so kitchen and shelf quadrants have rich miniature study enclosure.
	var floor_mi := MeshInstance3D.new()
	var floor_bm := BoxMesh.new()
	floor_bm.size = Vector3(7.2, 0.04, 4.2)
	floor_mi.mesh = floor_bm
	floor_mi.material_override = floor_mat
	floor_mi.position = Vector3(0.0, -0.78, -0.2)
	_fallback_quads_root.add_child(floor_mi)

	var back_wall := MeshInstance3D.new()
	var bw_bm := BoxMesh.new()
	bw_bm.size = Vector3(7.2, 2.8, 0.06)
	back_wall.mesh = bw_bm
	back_wall.material_override = wall_mat
	back_wall.position = Vector3(0.0, 0.62, -1.05)
	_fallback_quads_root.add_child(back_wall)

	# QUAD_WINDOW props: ornate_mirror + window_frame + windowsill potted_plant + paper_note.
	var win_node: Node3D = _make_slot_model("window_frame", Vector3(1.80, 1.38, 0.22))
	win_node.position = Vector3(0.0, 0.04, -0.88)
	_fallback_quads_root.add_child(win_node)

	var mirror_node: Node3D = _make_slot_model("ornate_mirror", Vector3(0.42, 0.58, 0.06))
	mirror_node.position = Vector3(-1.22, 0.26, -0.86)
	mirror_node.rotation_degrees = Vector3(0.0, 14.0, 0.0)
	_fallback_quads_root.add_child(mirror_node)

	var plant_node: Node3D = _make_slot_model("potted_plant", Vector3(0.24, 0.34, 0.24))
	plant_node.position = Vector3(0.68, 0.02, -0.76)
	_fallback_quads_root.add_child(plant_node)

	var alarm_node: Node3D = _make_slot_model("alarm_clock", Vector3(0.11, 0.13, 0.07))
	alarm_node.position = Vector3(-0.62, 0.0, -0.72)
	alarm_node.rotation_degrees = Vector3(0.0, 16.0, 0.0)
	_fallback_quads_root.add_child(alarm_node)

	# QUAD_KITCHEN_CORNER (left X ≈ -2.30, Z ≈ -0.35): side counter + mini_fridge + noodle_bowl + mug_warm + takeout_bag + doodle notes.
	var k_counter := MeshInstance3D.new()
	var kc_bm := BoxMesh.new()
	kc_bm.size = Vector3(0.92, 0.76, 0.68)
	k_counter.mesh = kc_bm
	k_counter.material_override = walnut_mat
	k_counter.position = Vector3(-2.05, -0.38, -0.25)
	_fallback_quads_root.add_child(k_counter)

	var fridge: Node3D = _make_slot_model("mini_fridge", Vector3(0.54, 0.88, 0.52))
	fridge.position = Vector3(-2.62, -0.32, -0.46)
	fridge.rotation_degrees = Vector3(0.0, 22.0, 0.0)
	_fallback_quads_root.add_child(fridge)

	var bowl: Node3D = _make_slot_model("noodle_bowl", Vector3(0.20, 0.11, 0.20))
	bowl.position = Vector3(-1.98, 0.0, -0.18)
	_set_polymorphic_variant(bowl, "State_hot_eggs")
	_fallback_quads_root.add_child(bowl)

	var mug: Node3D = _make_slot_model("mug_warm", Vector3(0.11, 0.12, 0.11))
	mug.position = Vector3(-1.76, 0.0, -0.12)
	_fallback_quads_root.add_child(mug)

	var bag: Node3D = _make_slot_model("takeout_bag", Vector3(0.22, 0.24, 0.16))
	bag.position = Vector3(-2.22, 0.0, -0.36)
	bag.rotation_degrees = Vector3(0.0, -14.0, 0.0)
	_fallback_quads_root.add_child(bag)

	_add_3d_photo_card(_fallback_quads_root, "res://assets/textures/editorial_2d/note_doodle_noodles.png", Vector3(-2.45, 0.34, -0.19), Vector2(0.13, 0.13), Vector3(0.0, 22.0, -4.0))
	_add_3d_photo_card(_fallback_quads_root, "res://assets/textures/editorial_2d/note_doodle_soup.png", Vector3(-2.55, 0.18, -0.14), Vector2(0.12, 0.12), Vector3(0.0, 22.0, 5.0))

	# QUAD_SHELF (right X ≈ 2.20, Z ≈ -0.48): keepsake_shelf + book_stack + cat_figurine + soul_journal + cardboard_box + polaroids.
	var shelf_pedestal := MeshInstance3D.new()
	var sp_bm := BoxMesh.new()
	sp_bm.size = Vector3(1.02, 0.42, 0.56)
	shelf_pedestal.mesh = sp_bm
	shelf_pedestal.material_override = walnut_mat
	shelf_pedestal.position = Vector3(2.22, -0.21, -0.50)
	_fallback_quads_root.add_child(shelf_pedestal)

	var shelf: Node3D = _make_slot_model("keepsake_shelf", Vector3(0.82, 1.12, 0.30))
	shelf.position = Vector3(2.24, 0.0, -0.52)
	shelf.rotation_degrees = Vector3(0.0, -18.0, 0.0)
	_fallback_quads_root.add_child(shelf)

	var books: Node3D = _make_slot_model("book_stack", Vector3(0.36, 0.20, 0.24))
	books.position = Vector3(2.14, 0.30, -0.48)
	books.rotation_degrees = Vector3(0.0, -18.0, 0.0)
	_fallback_quads_root.add_child(books)

	var cat: Node3D = _make_slot_model("cat_figurine", Vector3(0.15, 0.15, 0.15))
	cat.position = Vector3(2.38, 0.58, -0.44)
	cat.rotation_degrees = Vector3(0.0, -28.0, 0.0)
	_fallback_quads_root.add_child(cat)

	var journal_3d: Node3D = _make_slot_model("soul_journal", Vector3(0.24, 0.05, 0.30))
	journal_3d.position = Vector3(1.98, 0.02, -0.30)
	journal_3d.rotation_degrees = Vector3(0.0, -12.0, 0.0)
	_fallback_quads_root.add_child(journal_3d)

	var cbox: Node3D = _make_slot_model("cardboard_box", Vector3(0.42, 0.28, 0.34))
	cbox.position = Vector3(2.52, 0.0, -0.22)
	cbox.rotation_degrees = Vector3(0.0, -32.0, 0.0)
	_fallback_quads_root.add_child(cbox)

	_add_3d_photo_card(_fallback_quads_root, "res://assets/textures/editorial_2d/polaroid_02_cat_framed.png", Vector3(2.05, 0.64, -0.38), Vector2(0.15, 0.17), Vector3(-6.0, -18.0, 3.0))
	_add_3d_photo_card(_fallback_quads_root, "res://assets/textures/editorial_2d/polaroid_03_sunset_tea_framed.png", Vector3(2.24, 0.64, -0.36), Vector2(0.15, 0.17), Vector3(-6.0, -18.0, -4.0))

	# Desk keepsakes for richness on QUAD_DESK:
	var phone: Node3D = _make_slot_model("phone_facedown", Vector3(0.08, 0.015, 0.16))
	phone.position = Vector3(-0.92, 0.0, 0.34)
	phone.rotation_degrees = Vector3(0.0, 18.0, 0.0)
	_fallback_quads_root.add_child(phone)

	var rail: Node3D = _make_slot_model("sentence_rail", Vector3(1.36, 0.05, 0.16))
	rail.position = Vector3(0.0, 0.008, -0.32)
	_fallback_quads_root.add_child(rail)


func _add_3d_photo_card(parent: Node3D, tex_path: String, pos: Vector3, sz: Vector2, rot_deg: Vector3) -> void:
	var tex: Texture2D = _soft_load_texture(tex_path)
	var card := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = sz
	card.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("F7F1E5") if tex == null else Color.WHITE
	mat.roughness = 0.78
	if tex != null:
		mat.albedo_texture = tex
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	card.material_override = mat
	card.position = pos
	card.rotation_degrees = rot_deg
	parent.add_child(card)


func _set_polymorphic_variant(node: Node, target_state: String) -> void:
	if node == null:
		return
	if _model_slots_script != null and _model_slots_script.has_method("set_variant"):
		_model_slots_script.call("set_variant", node, target_state, false)
		return
	for ch: Node in node.find_children("State_*", "Node3D", true, false):
		if ch is Node3D:
			(ch as Node3D).visible = (ch.name == target_state)


func _build_side_quadrant_fills() -> void:
	# Soft neutral sky/plaster bounce fill prevents HSV saturation clipping (>0.85) in deep walnut wood shadows.
	_studio_bounce_light = DirectionalLight3D.new()
	_studio_bounce_light.name = "StudioNeutralBounceFill"
	_studio_bounce_light.rotation_degrees = Vector3(-48.0, -145.0, 0.0)
	_studio_bounce_light.light_color = Color("DCE6F2")
	_studio_bounce_light.light_energy = 0.30
	_studio_bounce_light.shadow_enabled = false
	_stage_root.add_child(_studio_bounce_light)


func _setup_board_and_cursor() -> void:
	if _word_board == null:
		var wb_scr: Script = _soft_load_script("res://scripts/mechanics/word_board.gd")
		if wb_scr != null:
			var wb_inst: Variant = wb_scr.new()
			if wb_inst is Node3D:
				_word_board = wb_inst as Node3D
				_word_board.name = "WordBoard"
				_stage_root.add_child(_word_board)
				if _vfx_coordinator != null and _word_board.has_method("set_vfx_coordinator"):
					_word_board.call("set_vfx_coordinator", _vfx_coordinator)

	_fallback_board_root = Node3D.new()
	_fallback_board_root.name = "FallbackBoardTiles"
	_stage_root.add_child(_fallback_board_root)

	if _app_root_v8 != null:
		_cursor_node = _find_typed_3d(_app_root_v8, ["cursor_controller", "CursorController"])

	if _cursor_node == null:
		var cc_scr: Script = _soft_load_script("res://scripts/mechanics/cursor_controller.gd")
		if cc_scr != null:
			var cc_inst: Variant = cc_scr.new()
			if cc_inst is Node3D:
				_cursor_node = cc_inst as Node3D
				_cursor_node.name = "CursorController"
				_cursor_node.position = Vector3(0.46, 0.012, 0.24)
				_stage_root.add_child(_cursor_node)
	if _cursor_node != null and _cursor_node.has_method("set_stage"):
		_cursor_node.call("set_stage", 3)

	if _cursor_node == null:
		_cursor_node = _make_slot_model("cursor_red", Vector3(0.052, 0.165, 0.052))
		_cursor_node.name = "FallbackRedCursor"
		_cursor_node.position = Vector3(0.46, 0.012, 0.24)
		_stage_root.add_child(_cursor_node)


func _populate_board_tokens(tokens: Array[String], font_scale: float, struck_idx: int = -1) -> void:
	# Clear previous fallback 3D tiles synchronously so no stray meshes linger between shots.
	for ch: Node in _fallback_board_root.get_children():
		_fallback_board_root.remove_child(ch)
		ch.free()

	var used_v8_visual_meshes: bool = false
	if _word_board != null and _word_board.has_method("load_scene"):
		var scene_data: Dictionary = {
			"node_id": "LVL_01" if font_scale < 1.3 else "LVL_04",
			"tokens": tokens,
			"solutions": [{"keep_indices": [2, 3, 4], "expected_text": "先吃饭。"}],
		}
		_word_board.call("load_scene", String(scene_data["node_id"]), scene_data, {"font_scale": font_scale})
		if _word_board.has_method("compute_token_layout"):
			_word_board.call("compute_token_layout", font_scale)
		var wb_meshes: Array[Node] = _word_board.find_children("*", "MeshInstance3D", true, false)
		used_v8_visual_meshes = wb_meshes.size() >= tokens.size()

	if used_v8_visual_meshes:
		_fallback_board_root.visible = false
		return

	_fallback_board_root.visible = true
	var total_chars: int = 0
	for t: String in tokens:
		total_chars += t.length()
	var two_rows: bool = (font_scale >= 1.34 and total_chars > 7) or tokens.size() > 6
	var row_split: int = int(ceil(float(tokens.size()) * 0.5)) if two_rows else tokens.size()

	for r: int in range(2 if two_rows else 1):
		var start_i: int = 0 if r == 0 else row_split
		var end_i: int = mini(row_split, tokens.size()) if r == 0 else tokens.size()
		if start_i >= end_i:
			continue
		var widths: Array[float] = []
		var row_w: float = 0.0
		var gap: float = 0.045 * font_scale
		for i: int in range(start_i, end_i):
			var char_n: int = maxi(1, tokens[i].length())
			var w: float = clampf((0.115 * float(char_n) + 0.075) * font_scale, 0.16, 0.68)
			widths.append(w)
			row_w += w
		row_w += gap * float(maxi(0, end_i - start_i - 1))
		var cur_x: float = -row_w * 0.5
		var row_z: float = (-0.06 if r == 0 else 0.20) if two_rows else 0.10
		var tile_h: float = 0.052
		var tile_d: float = 0.155 * font_scale

		for local_idx: int in range(widths.size()):
			var tok_idx: int = start_i + local_idx
			var tok_text: String = tokens[tok_idx]
			var w: float = widths[local_idx]
			var cx: float = cur_x + w * 0.5
			cur_x += w + gap

			var tile_holder := Node3D.new()
			tile_holder.position = Vector3(cx, 0.009, row_z)
			_fallback_board_root.add_child(tile_holder)

			var block: Node3D = _make_slot_model("type_block", Vector3(w, tile_h, tile_d))
			tile_holder.add_child(block)

			# High-contrast warm cotton face plate (#DFD6C5) + crisp deep ink (#2C2723, 10.24:1 WCAG AAA).
			var face := MeshInstance3D.new()
			var fbm := BoxMesh.new()
			fbm.size = Vector3(w * 0.92, 0.004, tile_d * 0.84)
			face.mesh = fbm
			var is_struck: bool = (tok_idx == struck_idx)
			var plate_col: Color = Color("D6CBB8") if is_struck else Color("DFD6C5")
			face.material_override = _make_std_mat(plate_col, 0.86, 0.0)
			face.position = Vector3(0.0, tile_h + 0.002, 0.0)
			tile_holder.add_child(face)

			var lbl := Label3D.new()
			lbl.text = tok_text
			if _font_main != null:
				lbl.font = _font_main
			lbl.font_size = int(round(62.0 * font_scale))
			lbl.pixel_size = 0.00084
			lbl.modulate = Color("5C524B") if is_struck else Color("231E1A")
			lbl.outline_size = 0
			lbl.shaded = false
			lbl.double_sided = true
			lbl.position = Vector3(0.0, tile_h + 0.0055, 0.0)
			lbl.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
			tile_holder.add_child(lbl)

			if is_struck:
				var slash_bar := MeshInstance3D.new()
				var sbm := BoxMesh.new()
				sbm.size = Vector3(w * 0.82, 0.0025, 0.014 * font_scale)
				slash_bar.mesh = sbm
				slash_bar.material_override = _make_std_mat(Color("B33727"), 0.45, 0.0)
				slash_bar.position = Vector3(0.0, tile_h + 0.007, 0.0)
				slash_bar.rotation_degrees = Vector3(0.0, -3.5, 0.0)
				tile_holder.add_child(slash_bar)


func _setup_ui_layers() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "GalleryUILayer"
	_ui_layer.layer = 10
	_stage_root.add_child(_ui_layer)

	_ui_root = Control.new()
	_ui_root.name = "GalleryUIRoot"
	_ui_root.position = Vector2.ZERO
	_ui_root.size = Vector2(VIEWPORT_SIZE)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_editorial_theme(_ui_root, 1.0)
	_ui_layer.add_child(_ui_root)

	# Discover or soft-instantiate v8 UI components.
	if _app_root_v8 != null:
		var found_title: Node = _find_member_or_child(_app_root_v8, ["title_slots_ui", "title_ui", "TitleAndSlotsUI"])
		if found_title is Control:
			_v8_title_ui = found_title as Control
		_v8_hud_ui = _find_member_or_child(_app_root_v8, ["hud_shell", "HudShell"])
		var found_journal: Node = _find_member_or_child(_app_root_v8, ["journal_drawer_ui", "journal_drawer", "JournalDrawerUI"])
		if found_journal is Control:
			_v8_journal_ui = found_journal as Control
		var found_finale: Node = _find_member_or_child(_app_root_v8, ["finale_receipt_ui", "FinaleReceiptUI"])
		if found_finale is Control:
			_v8_finale_ui = found_finale as Control

	if _v8_title_ui == null:
		var t_scr: Script = _soft_load_script("res://scripts/ui/title_and_slots_ui.gd")
		if t_scr != null:
			var t_inst: Variant = t_scr.new()
			if t_inst is Control:
				_v8_title_ui = t_inst as Control
				_v8_title_ui.size = Vector2(VIEWPORT_SIZE)
				_ui_root.add_child(_v8_title_ui)

	if _v8_hud_ui == null:
		var h_scr: Script = _soft_load_script("res://scripts/ui/hud_shell.gd")
		if h_scr != null:
			var h_inst: Variant = h_scr.new()
			if h_inst is Node:
				_v8_hud_ui = h_inst as Node
				if _v8_hud_ui is Control:
					(_v8_hud_ui as Control).size = Vector2(VIEWPORT_SIZE)
					_ui_root.add_child(_v8_hud_ui)
				else:
					_stage_root.add_child(_v8_hud_ui)

	if _v8_journal_ui == null:
		var j_scr: Script = _soft_load_script("res://scripts/ui/journal_drawer_ui.gd")
		if j_scr != null:
			var j_inst: Variant = j_scr.new()
			if j_inst is Control:
				_v8_journal_ui = j_inst as Control
				_v8_journal_ui.size = Vector2(VIEWPORT_SIZE)
				_ui_root.add_child(_v8_journal_ui)

	if _v8_finale_ui == null:
		var f_scr: Script = _soft_load_script("res://scripts/ui/finale_receipt_ui.gd")
		if f_scr != null:
			var f_inst: Variant = f_scr.new()
			if f_inst is Control:
				_v8_finale_ui = f_inst as Control
				_v8_finale_ui.size = Vector2(VIEWPORT_SIZE)
				_ui_root.add_child(_v8_finale_ui)

	_fallback_overlay = Control.new()
	_fallback_overlay.name = "FallbackEditorialOverlay"
	_fallback_overlay.size = Vector2(VIEWPORT_SIZE)
	_fallback_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_fallback_overlay)


func _apply_editorial_theme(ctrl: Control, font_scale: float) -> void:
	if ctrl == null:
		return
	if _editorial_theme_script != null and _editorial_theme_script.has_method("build_theme"):
		var built: Variant = _editorial_theme_script.call("build_theme", font_scale, false, "lamp")
		if built is Theme:
			ctrl.theme = built as Theme
			return
	var th := Theme.new()
	if _font_main != null:
		th.default_font = _font_main
	th.default_font_size = int(round(20.0 * font_scale))
	ctrl.theme = th


func _hide_all_ui() -> void:
	for ch: Node in _fallback_overlay.get_children():
		_fallback_overlay.remove_child(ch)
		ch.free()
	if _v8_title_ui != null:
		_v8_title_ui.visible = false
	if _v8_hud_ui != null:
		if _v8_hud_ui.has_method("set_hud_visible"):
			_v8_hud_ui.call("set_hud_visible", false)
		elif _v8_hud_ui is CanvasItem:
			(_v8_hud_ui as CanvasItem).visible = false
		elif _v8_hud_ui is CanvasLayer:
			(_v8_hud_ui as CanvasLayer).visible = false
	if _v8_journal_ui != null:
		if _v8_journal_ui.has_method("close_drawer"):
			_v8_journal_ui.call("close_drawer")
		_v8_journal_ui.visible = false
	if _v8_finale_ui != null:
		_v8_finale_ui.visible = false


func _set_light_phase_instant(phase_id: String) -> void:
	var safe_phase: String = phase_id if LIGHT_PHASES.has(phase_id) else "lamp"
	var bus: Node = root.get_node_or_null("EventBus")
	if bus != null and bus.has_method("publish_light_phase"):
		bus.call("publish_light_phase", safe_phase, 0.0)

	if _lighting_director != null and _lighting_director.has_method("set_phase"):
		_lighting_director.call("set_phase", safe_phase, 0.0)

	if _room_quadrants != null and _room_quadrants.has_method("apply_palette"):
		_room_quadrants.call("apply_palette", safe_phase)

	if _vfx_coordinator != null and _vfx_coordinator.has_method("set_lighting_mood"):
		_vfx_coordinator.call("set_lighting_mood", safe_phase, 0.0)

	if _desk_world != null:
		var has_v8_ld: bool = (_desk_world.get("lighting_director") != null)
		if has_v8_ld and _desk_world.has_method("set_light_phase"):
			_desk_world.call("set_light_phase", safe_phase, 0.0)
		else:
			# Legacy DeskWorld/StillLife crashes on "overcast" bare dict index; route safely and apply ArtPaletteTokens.
			var legacy_phase: String = "lamp" if safe_phase == "overcast" else safe_phase
			if _desk_world.has_method("set_light_phase"):
				_desk_world.call("set_light_phase", legacy_phase, 0.0)
			_apply_tokens_to_desk_world(_desk_world, safe_phase)

	if _studio_bounce_light != null:
		_studio_bounce_light.light_energy = 0.24 if safe_phase == "night" else (0.34 if safe_phase == "dusk" else 0.30)


func _apply_tokens_to_desk_world(dw: Node3D, phase_id: String) -> void:
	var tok: Dictionary = (FALLBACK_PHASE_TOKENS.get(phase_id, FALLBACK_PHASE_TOKENS["lamp"]) as Dictionary).duplicate()
	if _palette_script != null and _palette_script.has_method("phase"):
		var p_tok: Variant = _palette_script.call("phase", phase_id)
		if p_tok is Dictionary:
			var pd: Dictionary = p_tok as Dictionary
			for k: Variant in pd.keys():
				tok[String(k)] = pd[k]

	var w_env_v: Variant = dw.get("world_env")
	if w_env_v is WorldEnvironment:
		var env: Environment = (w_env_v as WorldEnvironment).environment
		if env != null:
			var hdri_name: String = String(tok.get("hdri", ""))
			var hdri_tex: Texture2D = _soft_load_texture("res://assets/hdris/" + hdri_name) if not hdri_name.is_empty() else null
			if hdri_tex != null:
				var sky_mat := PanoramaSkyMaterial.new()
				sky_mat.panorama = hdri_tex
				var sky := Sky.new()
				sky.sky_material = sky_mat
				env.sky = sky
				env.background_mode = Environment.BG_SKY
				env.background_energy_multiplier = 0.55 if phase_id == "night" else (0.72 if phase_id == "lamp" else 0.86)
			else:
				env.background_mode = Environment.BG_COLOR
				env.background_color = tok.get("bg", Color("1B1613")) as Color
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			var base_bg: Color = tok.get("bg", Color("221B16")) as Color
			env.ambient_light_color = base_bg.lerp(Color("F7F1E5"), 0.45)
			env.ambient_light_energy = 0.52 if phase_id == "night" else 0.56
			env.tonemap_mode = Environment.TONE_MAPPER_ACES
			env.tonemap_exposure = 0.96 if phase_id == "night" else (0.86 if phase_id == "morning" else 0.90)

	var sun_v: Variant = dw.get("sun_light")
	if sun_v is DirectionalLight3D:
		var sun: DirectionalLight3D = sun_v as DirectionalLight3D
		sun.light_color = tok.get("sun_color", Color("D2D8DE")) as Color
		sun.light_energy = maxf(0.45 if phase_id == "night" else 0.35, float(tok.get("sun_energy", 0.5)))

	var spot_v: Variant = dw.get("lamp_spot")
	if spot_v is SpotLight3D:
		var spot: SpotLight3D = spot_v as SpotLight3D
		spot.light_color = tok.get("lamp_color", Color("FFB978")) as Color
		var spot_e: float = maxf(0.85 if phase_id == "night" else 0.32, float(tok.get("lamp_energy", 0.85)))
		spot.light_energy = spot_e
		dw.set("_lamp_base_energy", spot_e)

	var wall_v: Variant = dw.get("_wall_mat")
	if wall_v is StandardMaterial3D:
		(wall_v as StandardMaterial3D).albedo_color = tok.get("wall", Color("3A2C22")) as Color

	# Remove legacy love_bar_fill visual clutter in v8 gallery captures.
	var lb_v: Variant = dw.get("love_bar_fill")
	if lb_v is Node3D:
		(lb_v as Node3D).visible = false

	var room_v: Variant = dw.get("room")
	if room_v is Node:
		var room_node: Node = room_v as Node
		var day_val: float = float((FALLBACK_PHASE_TOKENS.get(phase_id, FALLBACK_PHASE_TOKENS["lamp"]) as Dictionary).get("day", 0.38))
		if _palette_script != null and _palette_script.has_method("courtyard_day"):
			day_val = float(_palette_script.call("courtyard_day", phase_id))
		room_node.set("daylight", day_val)
		var phase_idx: int = maxi(0, LIGHT_PHASES.find(phase_id))
		var sky_sm: Variant = room_node.get("sky")
		if sky_sm is ShaderMaterial:
			(sky_sm as ShaderMaterial).set_shader_parameter("light_phase", phase_idx)
			(sky_sm as ShaderMaterial).set_shader_parameter("day", day_val)
		var pane_sm: Variant = room_node.get("pane")
		if pane_sm is ShaderMaterial:
			(pane_sm as ShaderMaterial).set_shader_parameter("light_phase", phase_idx)
			(pane_sm as ShaderMaterial).set_shader_parameter("rain_amount", float(tok.get("rain_amount", tok.get("rain", 0.0))))
			(pane_sm as ShaderMaterial).set_shader_parameter("fog_amount", float(tok.get("fog_amount", tok.get("fog", 0.1))))


func _set_camera_pose_instant(preset_id: String) -> void:
	var bus: Node = root.get_node_or_null("EventBus")
	if QUADRANTS.has(preset_id) and bus != null and bus.has_signal("quadrant_changed"):
		bus.emit_signal("quadrant_changed", preset_id, true)

	if _camera_rig != null and _camera_rig.has_method("set_preset"):
		_camera_rig.call("set_preset", preset_id, true)
		return

	var pose: Dictionary = CAMERA_POSES.get(preset_id, CAMERA_POSES["QUAD_DESK"]) as Dictionary
	var pos: Vector3 = pose["pos"] as Vector3
	var target: Vector3 = pose["target"] as Vector3
	var fov: float = float(pose["fov"])

	if _desk_world != null:
		_desk_world.set("_cam_target_pos", pos)
		_desk_world.set("_cam_target_look", target)
		_desk_world.set("_cam_cur_look", target)
		_desk_world.set("_cam_target_fov", fov)

	if _active_camera != null:
		_active_camera.position = pos
		_active_camera.look_at(target, Vector3.UP)
		_active_camera.fov = fov


func _make_style_box(bg: Color, border: Color, radius: int = 7, border_w: int = 1, shadow_a: float = 0.22) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	if border_w > 0:
		sb.set_border_width_all(border_w)
		sb.border_color = border
	if shadow_a > 0.0:
		sb.shadow_color = Color(0.05, 0.04, 0.03, shadow_a)
		sb.shadow_size = 8
		sb.shadow_offset = Vector2(0.0, 3.0)
	return sb


func _add_styled_panel(parent: Control, rect: Rect2, sb: StyleBoxFlat) -> Panel:
	var p := Panel.new()
	p.position = rect.position
	p.size = rect.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p


func _add_label(parent: Control, text: String, rect: Rect2, px: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.position = rect.position
	lbl.size = rect.size
	lbl.horizontal_alignment = align
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _font_main != null:
		lbl.add_theme_font_override("font", _font_main)
	lbl.add_theme_font_size_override("font_size", px)
	lbl.add_theme_color_override("font_color", col)
	parent.add_child(lbl)
	return lbl


func _show_minimal_hud(day_num: int, subtitle: String, active_quad: String, font_scale: float = 1.0) -> void:
	if _v8_hud_ui != null:
		if _v8_hud_ui.has_method("set_hud_visible"):
			_v8_hud_ui.call("set_hud_visible", true)
		elif _v8_hud_ui is CanvasItem:
			(_v8_hud_ui as CanvasItem).visible = true
		elif _v8_hud_ui is CanvasLayer:
			(_v8_hud_ui as CanvasLayer).visible = true
		if _v8_hud_ui.has_method("set_day"):
			_v8_hud_ui.call("set_day", day_num, subtitle)
		return

	# SafeArea <= 6% compact HUD pills (WCAG AAA 15.10:1 #F7F1E5 on #141D28).
	var pill_sb: StyleBoxFlat = _make_style_box(Color(0.078, 0.114, 0.157, 0.92), Color("B89B6A"), 8, 1, 0.18)
	var badge_w: float = 290.0 * font_scale
	var badge_h: float = 42.0 * font_scale
	var top_pill: Panel = _add_styled_panel(_fallback_overlay, Rect2(28.0, 22.0, badge_w, badge_h), pill_sb)
	_add_label(
		top_pill,
		"Day %d · %s" % [day_num, subtitle],
		Rect2(14.0, 0.0, badge_w - 28.0, badge_h),
		int(round(18.0 * font_scale)),
		Color("F7F1E5"),
		HORIZONTAL_ALIGNMENT_LEFT
	)

	var tools_w: float = 256.0 * font_scale
	var right_pill: Panel = _add_styled_panel(_fallback_overlay, Rect2(1280.0 - tools_w - 28.0, 22.0, tools_w, badge_h), pill_sb)
	_add_label(
		right_pill,
		"手账 (J)   提示   设置",
		Rect2(12.0, 0.0, tools_w - 24.0, badge_h),
		int(round(16.0 * font_scale)),
		Color("F7F1E5"),
		HORIZONTAL_ALIGNMENT_CENTER
	)

	var q_bar_w: float = 420.0 * font_scale
	var q_bar_h: float = 40.0 * font_scale
	var q_bar: Panel = _add_styled_panel(_fallback_overlay, Rect2((1280.0 - q_bar_w) * 0.5, 720.0 - q_bar_h - 18.0, q_bar_w, q_bar_h), pill_sb)
	var q_labels: Array[Array] = [
		["QUAD_DESK", "书桌"],
		["QUAD_WINDOW", "雨窗"],
		["QUAD_KITCHEN_CORNER", "餐角"],
		["QUAD_SHELF", "陈列架"],
	]
	var cell_w: float = q_bar_w / 4.0
	for idx: int in range(q_labels.size()):
		var pair: Array = q_labels[idx]
		var q_id: String = String(pair[0])
		var q_name: String = String(pair[1])
		var is_cur: bool = (q_id == active_quad)
		var fg: Color = Color("F2BE5A") if is_cur else Color("F7F1E5")
		_add_label(
			q_bar,
			("· " + q_name + " ·") if is_cur else q_name,
			Rect2(float(idx) * cell_w, 0.0, cell_w, q_bar_h),
			int(round(16.0 * font_scale)),
			fg,
			HORIZONTAL_ALIGNMENT_CENTER
		)


func _show_title_ui() -> void:
	if _v8_title_ui != null:
		_v8_title_ui.visible = true
		if _v8_title_ui.has_method("refresh_from_ledger"):
			_v8_title_ui.call("refresh_from_ledger")
		return

	# Editorial title card on left third leaving the illuminated 3D walnut desk & rain window breathing on right.
	var card_sb: StyleBoxFlat = _make_style_box(Color(0.969, 0.945, 0.898, 0.96), Color("8C7355"), 10, 2, 0.30)
	var card: Panel = _add_styled_panel(_fallback_overlay, Rect2(54.0, 74.0, 448.0, 566.0), card_sb)

	var hero_tex: Texture2D = _soft_load_texture("res://assets/textures/editorial_2d/title_hero_art.png")
	if hero_tex != null:
		var art_rect := TextureRect.new()
		art_rect.texture = hero_tex
		art_rect.position = Vector2(22.0, 22.0)
		art_rect.size = Vector2(404.0, 172.0)
		art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(art_rect)

	var stamp_sb: StyleBoxFlat = _make_style_box(Color("B33727"), Color("8E2619"), 4, 0, 0.0)
	var stamp_badge: Panel = _add_styled_panel(card, Rect2(26.0, 212.0, 94.0, 28.0), stamp_sb)
	_add_label(stamp_badge, "私人活页", Rect2(0.0, 0.0, 94.0, 28.0), 15, Color("F7F1E5"), HORIZONTAL_ALIGNMENT_CENTER)

	# WCAG AAA 14.17:1 (#26211D on #F7F1E5).
	_add_label(card, "字不听话", Rect2(26.0, 246.0, 396.0, 66.0), 50, Color("26211D"), HORIZONTAL_ALIGNMENT_LEFT)
	_add_label(card, "有些话，要划掉几个字才说得出口。", Rect2(26.0, 316.0, 396.0, 38.0), 21, Color("26211D"), HORIZONTAL_ALIGNMENT_LEFT)

	var btn_main_sb: StyleBoxFlat = _make_style_box(Color("B33727"), Color("8C281C"), 7, 1, 0.16)
	var btn_main: Panel = _add_styled_panel(card, Rect2(26.0, 374.0, 396.0, 52.0), btn_main_sb)
	_add_label(btn_main, "开始二十五天完整旅程（22 节点）", Rect2(0.0, 0.0, 396.0, 52.0), 20, Color("F7F1E5"), HORIZONTAL_ALIGNMENT_CENTER)

	var btn_sub_sb: StyleBoxFlat = _make_style_box(Color("EFE7D6"), Color("8C7355"), 7, 1, 0.08)
	var btn_sub: Panel = _add_styled_panel(card, Rect2(26.0, 438.0, 396.0, 46.0), btn_sub_sb)
	_add_label(btn_sub, "三笔短笺 · 六关速览", Rect2(0.0, 0.0, 396.0, 46.0), 19, Color("26211D"), HORIZONTAL_ALIGNMENT_CENTER)

	_add_label(card, "多存档槽   ·   只读章节回看   ·   陈列图鉴   ·   设置", Rect2(26.0, 494.0, 396.0, 30.0), 15, Color("3A302A"), HORIZONTAL_ALIGNMENT_CENTER)
	_add_label(card, "v8.0.6 · 本地离线手账 · 零云端侧写", Rect2(26.0, 528.0, 396.0, 24.0), 14, Color("4E3828"), HORIZONTAL_ALIGNMENT_CENTER)


func _show_journal_drawer_ui() -> void:
	if _v8_journal_ui != null:
		if _v8_journal_ui.has_method("set_pass_phone_locked"):
			_v8_journal_ui.call("set_pass_phone_locked", false)
		if _v8_journal_ui.has_method("refresh_entries"):
			_v8_journal_ui.call("refresh_entries")
		_v8_journal_ui.visible = true
		if _v8_journal_ui.has_method("open_drawer"):
			_v8_journal_ui.call("open_drawer")
		return

	var drawer_sb: StyleBoxFlat = _make_style_box(Color(0.969, 0.945, 0.898, 0.98), Color("B89B6A"), 10, 2, 0.30)
	var drawer: Panel = _add_styled_panel(_fallback_overlay, Rect2(664.0, 28.0, 588.0, 664.0), drawer_sb)

	var endpaper: Texture2D = _soft_load_texture("res://assets/textures/editorial_2d/journal_endpaper_art.png")
	if endpaper != null:
		var bg_tex := TextureRect.new()
		bg_tex.texture = endpaper
		bg_tex.position = Vector2(8.0, 8.0)
		bg_tex.size = Vector2(572.0, 648.0)
		bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_tex.modulate = Color(1.0, 1.0, 1.0, 0.14)
		bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		drawer.add_child(bg_tex)

	_add_label(drawer, "活页手账 · soul.md 白盒视图", Rect2(28.0, 20.0, 420.0, 38.0), 26, Color("26211D"))
	_add_label(drawer, "未记录犹豫时长、反向拖回次数或任何心理侧写标签", Rect2(28.0, 58.0, 532.0, 26.0), 15, Color("4E3828"))

	var entries_demo: Array[Array] = [
		["#e_day01 · Day 1 · 没有把自己丢下", "划去：改完第七版，再", "留下：先吃饭。", "关联物件：热汤双蛋面 (QUAD_DESK)"],
		["#e_day09 · Day 9 · 有人为我留过位置", "划去：别等我了，", "留下：冰箱里留了热汤。", "关联物件：温瓷马克杯 (QUAD_KITCHEN_CORNER)"],
		["#e_day21 · Day 21 · 我也想留一点位置", "划去：也许不该打扰，", "留下：我在。", "关联物件：活页手账本 (QUAD_SHELF)"],
	]
	var row_sb: StyleBoxFlat = _make_style_box(Color(0.985, 0.968, 0.935, 0.95), Color("C8B38E"), 7, 1, 0.06)
	var del_sb: StyleBoxFlat = _make_style_box(Color("EFE6D5"), Color("A83124"), 5, 1, 0.0)

	for i: int in range(entries_demo.size()):
		var item: Array = entries_demo[i]
		var y0: float = 104.0 + float(i) * 168.0
		var card: Panel = _add_styled_panel(drawer, Rect2(24.0, y0, 540.0, 152.0), row_sb)
		_add_label(card, String(item[0]), Rect2(16.0, 10.0, 390.0, 26.0), 16, Color("A83124"))
		_add_label(card, String(item[1]), Rect2(16.0, 40.0, 500.0, 26.0), 17, Color("594E47"))
		_add_label(card, String(item[2]), Rect2(16.0, 72.0, 500.0, 34.0), 22, Color("26211D"))
		_add_label(card, String(item[3]), Rect2(16.0, 112.0, 360.0, 26.0), 14, Color("4E3828"))
		var del_btn: Panel = _add_styled_panel(card, Rect2(414.0, 108.0, 110.0, 30.0), del_sb)
		_add_label(del_btn, "抹去这一页", Rect2(0.0, 0.0, 110.0, 30.0), 14, Color("A83124"), HORIZONTAL_ALIGNMENT_CENTER)

	_add_label(drawer, "五步硬删承诺：抹去后同步从 soul_state.json、soul.md 与桌面物件即时彻底移除", Rect2(24.0, 618.0, 540.0, 28.0), 14, Color("26211D"))


func _show_finale_receipt_ui() -> void:
	var summary: Dictionary = {
		"ending_id": "END_SELF_CARE_ANCHOR",
		"ending_title": "自我照料 · 先把热面吃完",
		"desk_code": "DESK-7K4M",
		"calendar_day": 25,
		"entries": [
			{"day": 1, "tag": "一 · 没有把自己丢下", "struck": "改完第七版，再", "kept": "先吃饭。"},
			{"day": 9, "tag": "二 · 有人为我留过位置", "struck": "别等我了，", "kept": "冰箱里留了热汤。"},
			{"day": 25, "tag": "三 · 我也想留一点位置", "struck": "也许不该打扰，", "kept": "我在。"},
		],
	}
	if _v8_finale_ui != null:
		_v8_finale_ui.visible = true
		if _v8_finale_ui.has_method("open_finale"):
			_v8_finale_ui.call("open_finale", summary)
		return

	var card_sb: StyleBoxFlat = _make_style_box(Color(0.969, 0.945, 0.898, 0.97), Color("8C7355"), 10, 2, 0.28)
	var card: Panel = _add_styled_panel(_fallback_overlay, Rect2(280.0, 48.0, 720.0, 624.0), card_sb)

	_add_label(card, "二十五天桌边回执 · 无水印明信片", Rect2(32.0, 22.0, 460.0, 40.0), 28, Color("26211D"))
	var code_sb: StyleBoxFlat = _make_style_box(Color("141D28"), Color("B89B6A"), 6, 1, 0.1)
	var code_pill: Panel = _add_styled_panel(card, Rect2(506.0, 22.0, 182.0, 38.0), code_sb)
	_add_label(code_pill, "口令 DESK-7K4M", Rect2(0.0, 0.0, 182.0, 38.0), 17, Color("F2BE5A"), HORIZONTAL_ALIGNMENT_CENTER)

	var polaroid_tex: Texture2D = _soft_load_texture("res://assets/textures/editorial_2d/polaroid_04_morning_sprout_framed.png")
	if polaroid_tex == null:
		polaroid_tex = _soft_load_texture("res://assets/textures/editorial_2d/polaroid_04_morning_sprout.png")
	if polaroid_tex != null:
		var p_rect := TextureRect.new()
		p_rect.texture = polaroid_tex
		p_rect.position = Vector2(32.0, 82.0)
		p_rect.size = Vector2(236.0, 268.0)
		p_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		p_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(p_rect)

	var stamp_tex: Texture2D = _soft_load_texture("res://assets/textures/editorial_2d/postmark_stamp_alpha.png")
	if stamp_tex != null:
		var s_rect := TextureRect.new()
		s_rect.texture = stamp_tex
		s_rect.position = Vector2(188.0, 276.0)
		s_rect.size = Vector2(96.0, 96.0)
		s_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		s_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		s_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(s_rect)

	var lines: Array[Array] = [
		["Day 1 · 深夜", "先吃饭。"],
		["Day 9 · 暖灯", "冰箱里留了热汤。"],
		["Day 25 · 清晨", "我在。（不用急着回）"],
	]
	var slip_sb: StyleBoxFlat = _make_style_box(Color("FAF5EA"), Color("D1C0A3"), 6, 1, 0.04)
	for i: int in range(lines.size()):
		var pair: Array = lines[i]
		var slip: Panel = _add_styled_panel(card, Rect2(292.0, 86.0 + float(i) * 92.0, 396.0, 78.0), slip_sb)
		_add_label(slip, String(pair[0]), Rect2(16.0, 8.0, 360.0, 24.0), 15, Color("A83124"))
		_add_label(slip, String(pair[1]), Rect2(16.0, 34.0, 360.0, 34.0), 22, Color("26211D"))

	_add_label(card, "终幕铭牌：自我照料（六种终幕平权，无评分优劣）", Rect2(32.0, 382.0, 656.0, 32.0), 18, Color("26211D"))
	_add_label(card, "支持导入他人 DESK-XXXX 20-bit 离线口令还原书桌陈列，或切换双人同机递手机拆火漆封。", Rect2(32.0, 418.0, 656.0, 30.0), 16, Color("4E3828"))

	var btn_primary: Panel = _add_styled_panel(card, Rect2(32.0, 540.0, 226.0, 50.0), _make_style_box(Color("B33727"), Color("8C281C"), 7, 1, 0.14))
	_add_label(btn_primary, "保存无水印明信片", Rect2(0.0, 0.0, 226.0, 50.0), 18, Color("F7F1E5"), HORIZONTAL_ALIGNMENT_CENTER)

	var btn_linger: Panel = _add_styled_panel(card, Rect2(276.0, 540.0, 210.0, 50.0), _make_style_box(Color("EFE7D6"), Color("8C7355"), 7, 1, 0.08))
	_add_label(btn_linger, "把回执放回桌面", Rect2(0.0, 0.0, 210.0, 50.0), 18, Color("26211D"), HORIZONTAL_ALIGNMENT_CENTER)

	var btn_close: Panel = _add_styled_panel(card, Rect2(504.0, 540.0, 184.0, 50.0), _make_style_box(Color("EFE7D6"), Color("8C7355"), 7, 1, 0.08))
	_add_label(btn_close, "合上手账", Rect2(0.0, 0.0, 184.0, 50.0), 18, Color("26211D"), HORIZONTAL_ALIGNMENT_CENTER)


func _show_coplay_wax_seal_ui() -> void:
	if _v8_journal_ui != null and _v8_journal_ui.has_method("set_pass_phone_locked"):
		_v8_journal_ui.call("set_pass_phone_locked", true)

	var activated_v8_seal: bool = false
	if _v8_finale_ui != null:
		_v8_finale_ui.visible = true
		for m_name: String in ["enter_pass_phone_mode", "open_pass_phone_seal", "show_pass_phone_seal", "start_pass_phone_handoff"]:
			if _v8_finale_ui.has_method(m_name):
				_v8_finale_ui.call(m_name)
				activated_v8_seal = true
				break
		if not activated_v8_seal:
			for btn_node: Node in _v8_finale_ui.find_children("*", "Button", true, false):
				if btn_node is Button:
					var b: Button = btn_node as Button
					if b.text.contains("拆封") or b.text.contains("递给") or b.text.contains("火漆"):
						b.emit_signal("pressed")
						activated_v8_seal = true
						break
		if not activated_v8_seal:
			_v8_finale_ui.visible = false

	if activated_v8_seal:
		return

	# Dedicated Pass-Phone Wax Seal Handoff Envelope UI (with privacy lock pill + wax_seal_emblem).
	var lock_pill: Panel = _add_styled_panel(
		_fallback_overlay,
		Rect2(410.0, 26.0, 460.0, 42.0),
		_make_style_box(Color("141D28"), Color("B89B6A"), 8, 1, 0.20)
	)
	_add_label(lock_pill, "同机递手机模式 · 主人手账已硬锁防窥", Rect2(0.0, 0.0, 460.0, 42.0), 17, Color("F2BE5A"), HORIZONTAL_ALIGNMENT_CENTER)

	var env_sb: StyleBoxFlat = _make_style_box(Color("F7F1E5"), Color("B89B6A"), 12, 2, 0.30)
	var envelope: Panel = _add_styled_panel(_fallback_overlay, Rect2(290.0, 118.0, 700.0, 488.0), env_sb)

	var flap_sb: StyleBoxFlat = _make_style_box(Color("EDE4D2"), Color("C6AD82"), 8, 1, 0.06)
	_add_styled_panel(envelope, Rect2(24.0, 20.0, 652.0, 186.0), flap_sb)

	# Horizontal tear guide across the wax seal center.
	var guide_line := ColorRect.new()
	guide_line.color = Color(0.70, 0.22, 0.15, 0.48)
	guide_line.position = Vector2(96.0, 232.0)
	guide_line.size = Vector2(508.0, 3.0)
	guide_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	envelope.add_child(guide_line)

	var wax_tex: Texture2D = _soft_load_texture("res://assets/textures/editorial_2d/wax_seal_emblem_alpha.png")
	if wax_tex == null:
		wax_tex = _soft_load_texture("res://assets/textures/editorial_2d/wax_seal_emblem.png")
	if wax_tex != null:
		var seal_rect := TextureRect.new()
		seal_rect.texture = wax_tex
		seal_rect.position = Vector2(266.0, 148.0)
		seal_rect.size = Vector2(168.0, 168.0)
		seal_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		seal_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		seal_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		envelope.add_child(seal_rect)

	_add_label(envelope, "给此刻坐在旁边的你", Rect2(60.0, 332.0, 580.0, 38.0), 26, Color("26211D"), HORIZONTAL_ALIGNMENT_CENTER)
	_add_label(envelope, "沿火漆印横向划过拆开短笺（或轻点下方按钮拆封）", Rect2(60.0, 374.0, 580.0, 30.0), 18, Color("4E3828"), HORIZONTAL_ALIGNMENT_CENTER)

	var tap_btn: Panel = _add_styled_panel(envelope, Rect2(228.0, 418.0, 244.0, 46.0), _make_style_box(Color("B33727"), Color("8C281C"), 7, 1, 0.14))
	_add_label(tap_btn, "轻点拆开火漆封", Rect2(0.0, 0.0, 244.0, 46.0), 18, Color("F7F1E5"), HORIZONTAL_ALIGNMENT_CENTER)


func _set_board_visible(vis: bool) -> void:
	if _word_board != null:
		_word_board.visible = vis
	if _fallback_board_root != null and not vis:
		_fallback_board_root.visible = false
	if _cursor_node != null:
		_cursor_node.visible = vis


func _publish_font_scale(scale_val: float) -> void:
	_apply_editorial_theme(_ui_root, scale_val)
	var sl: Node = root.get_node_or_null("SoulLedger")
	if sl != null and sl.has_method("set_setting"):
		sl.call("set_setting", "reduced_motion", true)
		sl.call("set_setting", "font_scale", scale_val)
		return
	var bus: Node = root.get_node_or_null("EventBus")
	if bus != null and bus.has_method("publish_settings"):
		bus.call("publish_settings", {"font_scale": scale_val, "reduced_motion": true})


func _capture_png(filename: String) -> void:
	var full_path: String = _out_dir.path_join(filename)
	if _dry_run:
		await process_frame
		await process_frame
		_captured_files.append(full_path)
		print("[DRY-RUN] Verified state & frame tick for ", filename)
		return

	# Wait 4 process frames + deterministic force_draw so shaders, particles, lighting, and UI layouts settle cleanly.
	for _i: int in range(4):
		await process_frame
	RenderingServer.force_draw(false)

	var vp_tex: ViewportTexture = root.get_texture()
	var img: Image = vp_tex.get_image() if vp_tex != null else null
	if img == null or img.is_empty():
		_errors.append("Empty viewport image for " + filename)
		push_error("Failed to read GPU viewport image for " + filename)
		return
	if img.get_width() != VIEWPORT_SIZE.x or img.get_height() != VIEWPORT_SIZE.y:
		img.resize(VIEWPORT_SIZE.x, VIEWPORT_SIZE.y, Image.INTERPOLATE_LANCZOS)
	var err: Error = img.save_png(full_path)
	if err != OK:
		_errors.append("save_png failed (%d) for %s" % [err, full_path])
		push_error("save_png failed for " + full_path)
		return
	_captured_files.append(full_path)
	_shot_records.append({
		"filename": filename,
		"width": img.get_width(),
		"height": img.get_height(),
		"bytes": FileAccess.get_file_as_bytes(full_path).size(),
		"sha256": FileAccess.get_sha256(full_path),
	})
	print("[CAPTURED] %s (%dx%d)" % [full_path, img.get_width(), img.get_height()])


func _run_gallery_pipeline() -> void:
	_configure_viewport()
	if not _dry_run:
		var mk_err: Error = DirAccess.make_dir_recursive_absolute(_out_dir)
		if mk_err != OK and not DirAccess.dir_exists_absolute(_out_dir):
			push_error("Cannot create output directory: " + _out_dir)
			await _teardown_all()
			quit(1)
			return

	_ensure_autoloads()
	_build_gallery_stage()
	await process_frame
	await process_frame

	var std_tokens: Array[String] = ["改完第七版", "，", "再", "先", "吃饭", "。"]
	var elder_tokens: Array[String] = ["先把", "今晚", "这碗", "热面", "慢慢", "吃完", "再说", "。"]

	# 1. 01_title.png（主标题）
	_hide_all_ui()
	_publish_font_scale(1.0)
	_populate_board_tokens(std_tokens, 1.0, 0)
	_set_light_phase_instant("lamp")
	_set_camera_pose_instant("TITLE")
	_show_title_ui()
	await _capture_png("01_title.png")

	# 2–6. 5 光相书桌（night / lamp / overcast / dusk / morning）
	var phase_shots: Array[Array] = [
		["02_phase_night.png", "night", 1, "深夜雨窗"],
		["03_phase_lamp.png", "lamp", 5, "琥珀台灯"],
		["04_phase_overcast.png", "overcast", 10, "阴云柔光"],
		["05_phase_dusk.png", "dusk", 17, "蜜橘黄昏"],
		["06_phase_morning.png", "morning", 25, "晨光青金"],
	]
	for item: Array in phase_shots:
		_hide_all_ui()
		_populate_board_tokens(std_tokens, 1.0, 0)
		_set_light_phase_instant(String(item[1]))
		_set_camera_pose_instant("QUAD_DESK")
		_show_minimal_hud(int(item[2]), String(item[3]), "QUAD_DESK", 1.0)
		await _capture_png(String(item[0]))

	# 7–10. 4 空间象限（desk / window / kitchen / shelf）
	var quad_shots: Array[Array] = [
		["07_quad_desk.png", "QUAD_DESK", "lamp", 6, "胡桃木书桌"],
		["08_quad_window.png", "QUAD_WINDOW", "overcast", 11, "雨窗与镜雾"],
		["09_quad_kitchen.png", "QUAD_KITCHEN_CORNER", "lamp", 14, "餐角与便签"],
		["10_quad_shelf.png", "QUAD_SHELF", "dusk", 19, "陈列书架"],
	]
	for q_item: Array in quad_shots:
		_hide_all_ui()
		var q_id: String = String(q_item[1])
		if q_id == "QUAD_DESK":
			_set_board_visible(true)
			_populate_board_tokens(std_tokens, 1.0, 0)
		else:
			_set_board_visible(false)
		_set_light_phase_instant(String(q_item[2]))
		_set_camera_pose_instant(q_id)
		_show_minimal_hud(int(q_item[3]), String(q_item[4]), q_id, 1.0)
		await _capture_png(String(q_item[0]))
	_set_board_visible(true)

	# 11. 11_elder_board_135.png（1.35x 长辈大字双行棋盘）
	_hide_all_ui()
	_publish_font_scale(1.35)
	_populate_board_tokens(elder_tokens, 1.35, -1)
	_set_light_phase_instant("lamp")
	_set_camera_pose_instant("QUAD_DESK")
	_show_minimal_hud(12, "1.35x 清晰大字棋盘", "QUAD_DESK", 1.35)
	await _capture_png("11_elder_board_135.png")
	_publish_font_scale(1.0)

	# 12. 12_journal_drawer.png（手账抽屉）
	_hide_all_ui()
	_populate_board_tokens(std_tokens, 1.0, 0)
	_set_light_phase_instant("lamp")
	_set_camera_pose_instant("JOURNAL_FOCUS")
	_show_journal_drawer_ui()
	await _capture_png("12_journal_drawer.png")

	# 13. 13_finale_receipt.png（终幕回执）
	_hide_all_ui()
	_populate_board_tokens(["我", "在", "。"], 1.2, -1)
	_set_light_phase_instant("morning")
	_set_camera_pose_instant("END")
	_show_finale_receipt_ui()
	await _capture_png("13_finale_receipt.png")

	# 14. 14_coplay_wax_seal.png（双人拆蜡封）
	_hide_all_ui()
	_populate_board_tokens(["我", "在", "。"], 1.0, -1)
	_set_light_phase_instant("dusk")
	_set_camera_pose_instant("LETTER")
	_show_coplay_wax_seal_ui()
	await _capture_png("14_coplay_wax_seal.png")

	var ok: bool = (_errors.is_empty() and _captured_files.size() == 14)
	if not _dry_run:
		var manifest_path: String = _out_dir.path_join("gallery_manifest.json")
		var manifest: Dictionary = {
			"schema": "v8.gallery.manifest.v1",
			"ok": ok,
			"dry_run": _dry_run,
			"git_head_sha": _head_sha,
			"out_dir": _out_dir,
			"count": _captured_files.size(),
			"viewport": [VIEWPORT_SIZE.x, VIEWPORT_SIZE.y],
			"captured_at_utc": Time.get_datetime_string_from_system(true),
			"shots": _shot_records,
			"errors": _errors,
		}
		var mf: FileAccess = FileAccess.open(manifest_path, FileAccess.WRITE)
		if mf != null:
			mf.store_string(JSON.stringify(manifest, "\t"))
			mf.close()
		else:
			ok = false
			_errors.append("Failed to write gallery_manifest.json to " + manifest_path)
			push_error("Failed to write gallery_manifest.json to " + manifest_path)
	print("V8_GALLERY_SUMMARY:" + JSON.stringify({
		"ok": ok,
		"dry_run": _dry_run,
		"out_dir": _out_dir,
		"count": _captured_files.size(),
		"errors": _errors,
	}))

	await _teardown_all()
	quit(0 if ok else 1)


func _teardown_all() -> void:
	# 1. Shut down autoload bridges and audio/ledger state cleanly.
	var ad: Node = root.get_node_or_null("AudioDirector")
	if ad != null:
		if ad.has_method("prepare_shutdown"):
			ad.call("prepare_shutdown")
		var sc: Variant = ad.get("_stream_cache")
		if sc is Dictionary:
			(sc as Dictionary).clear()

	var sl: Node = root.get_node_or_null("SoulLedger")
	if sl != null:
		if sl.has_method("prepare_shutdown"):
			sl.call("prepare_shutdown")
		sl.set("state", null)
		sl.set("codex", null)
		sl.set("settings", null)
		sl.set("config", null)

	var eb: Node = root.get_node_or_null("EventBus")
	if eb != null and eb.has_method("disconnect_all_bridges"):
		eb.call("disconnect_all_bridges")

	var legacy_sfx: Node = root.get_node_or_null("Sfx")
	if legacy_sfx != null:
		var fade_tw: Variant = legacy_sfx.get("_fade")
		if fade_tw is Tween and (fade_tw as Tween).is_valid():
			(fade_tw as Tween).kill()
		var s_dict: Variant = legacy_sfx.get("_streams")
		if s_dict is Dictionary:
			(s_dict as Dictionary).clear()

	# 2. Free stage hierarchy synchronously.
	_v8_title_ui = null
	_v8_hud_ui = null
	_v8_journal_ui = null
	_v8_finale_ui = null
	_fallback_overlay = null
	_ui_root = null
	_ui_layer = null
	_word_board = null
	_cursor_node = null
	_fallback_board_root = null
	_fallback_quads_root = null
	_studio_bounce_light = null
	_active_camera = null
	_vfx_coordinator = null
	_camera_rig = null
	_lighting_director = null
	_room_quadrants = null
	_desk_world = null
	_app_root_v8 = null

	if is_instance_valid(_stage_root):
		if _stage_root.get_parent() != null:
			_stage_root.get_parent().remove_child(_stage_root)
		_stage_root.free()
	_stage_root = null

	# 3. Free any autoloads spawned by this gallery runner, plus any stray non-initial children.
	for n: Node in _spawned_autoloads:
		if is_instance_valid(n):
			if n.get_parent() != null:
				n.get_parent().remove_child(n)
			n.free()
	_spawned_autoloads.clear()

	var remaining: Array[Node] = []
	for ch: Node in root.get_children():
		if not _initial_children.has(ch):
			remaining.append(ch)
	for extra: Node in remaining:
		if is_instance_valid(extra):
			root.remove_child(extra)
			extra.free()
	_initial_children.clear()

	# 4. Clear static texture/scene/theme caches on ModelSlots & EditorialTheme so zero Resources/RIDs leak at exit.
	if _editorial_theme_script != null and _editorial_theme_script.has_method("clear_caches"):
		_editorial_theme_script.call("clear_caches")
	if _model_slots_script != null:
		if _model_slots_script.has_method("clear_caches"):
			_model_slots_script.call("clear_caches")
		var tex_cache: Variant = _model_slots_script.get("_tex_cache")
		if tex_cache is Dictionary:
			(tex_cache as Dictionary).clear()
		var scene_cache: Variant = _model_slots_script.get("_scene_cache")
		if scene_cache is Dictionary:
			(scene_cache as Dictionary).clear()

	# 5. Drop all local Resource references and flush RenderingServer frames before quit().
	_font_main = null
	_model_slots_script = null
	_palette_script = null
	_editorial_theme_script = null

	await process_frame
	await process_frame
