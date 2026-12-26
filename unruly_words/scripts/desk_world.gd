extends Node3D
## 3D 微缩书房总装配与兼容桥接层（v8.0.6）。
## 保留全部既有公开属性/方法兼容 main.gd、rehearse.gd 与 --smoke-test，
## 同时移除 3D 情绪数值条、切换 ArtPaletteTokens 5 相暖胶片色温并软挂载 6 大世界子系统。

const ModelSlots := preload("res://scripts/model_slots.gd")

const PALETTE_PATH := "res://scripts/ui/art_palette_tokens.gd"
const STILL_LIFE_PATH := "res://scripts/still_life.gd"
const ROOM_QUADRANTS_PATH := "res://scripts/world/room_quadrants.gd"
const CAMERA_RIG_PATH := "res://scripts/world/camera_rig.gd"
const LIGHTING_DIRECTOR_PATH := "res://scripts/world/lighting_director.gd"
const PROPS_RELAY_PATH := "res://scripts/world/props_relay_manager.gd"
const POLAROID_GALLERY_PATH := "res://scripts/world/polaroid_gallery_3d.gd"
const VFX_COORDINATOR_PATH := "res://scripts/world/vfx_coordinator.gd"
const WALNUT_TEX_PATH := "res://assets/external/polyhaven/dark_wood_diff_1k.jpg"

const PHASES: Array[String] = ["night", "lamp", "overcast", "dusk", "morning"]

const ARENA_HALF_X := 1.06
const ARENA_HALF_Z := 0.62
const STAMP_HOME := Vector3(1.139, 0.0, 0.32)

const CAMERA_PRESETS := {
	"TITLE": {"pos": Vector3(0.15, 0.95, 1.93), "target": Vector3(0.0, 0.21, 0.0), "fov": 40.0},
	"LETTER": {"pos": Vector3(0.0, 1.55, 1.43), "target": Vector3(0.0, 0.035, -0.015), "fov": 40.0},
	"EDITOR": {"pos": Vector3(0.0, 1.78, 1.48), "target": Vector3(0.0, 0.02, 0.04), "fov": 40.0},
	"QUAD_DESK": {"pos": Vector3(0.0, 1.78, 1.48), "target": Vector3(0.0, 0.02, 0.04), "fov": 40.0},
	"QUAD_WINDOW": {"pos": Vector3(0.18, 0.92, 0.86), "target": Vector3(0.10, 0.62, -0.92), "fov": 42.0},
	"QUAD_KITCHEN_CORNER": {"pos": Vector3(-1.35, 0.96, 0.92), "target": Vector3(-2.25, 0.32, -0.35), "fov": 42.0},
	"QUAD_SHELF": {"pos": Vector3(1.30, 0.98, 0.88), "target": Vector3(2.20, 0.42, -0.55), "fov": 42.0},
	"JOURNAL_FOCUS": {"pos": Vector3(0.0, 1.18, 0.88), "target": Vector3(0.0, 0.02, 0.02), "fov": 36.0},
	"END": {"pos": Vector3(0.0, 0.72, 1.54), "target": Vector3(0.02, 0.25, -0.02), "fov": 38.0},
}

const SOUVENIR_SLOTS := [
	Vector3(-1.104, 0.036, 0.27),
	Vector3(-1.18, 0.0, -0.25),
	Vector3(-0.88, 0.0, -0.78),
	Vector3(0.34, 0.0, -0.70),
	Vector3(-0.42, 0.0, -0.70),
	Vector3(-0.16, 0.0, -0.70),
]

## 内置 5 相暖胶片兜底令牌（与 ArtPaletteTokens 严格同源，彻底杜绝旧版暗紫脏影基调）。
const FALLBACK_PHASE_TOKENS := {
	"night": {
		"bg": Color("101E2E"),
		"wall": Color("1A2838"),
		"sun_color": Color("7BA8D8"),
		"sun_energy": 0.36,
		"lamp_color": Color("FFB870"),
		"lamp_energy": 0.58,
		"paper": Color("EEF2F5"),
		"ambient_color": Color("6E8BA8"),
		"ambient_energy": 0.38,
		"cursor_energy": 0.044,
		"day": 0.0,
	},
	"lamp": {
		"bg": Color("1B1613"),
		"wall": Color("3A2C22"),
		"sun_color": Color("9CB0C9"),
		"sun_energy": 0.28,
		"lamp_color": Color("FFB978"),
		"lamp_energy": 1.22,
		"paper": Color("F7F1E5"),
		"ambient_color": Color("C4A88E"),
		"ambient_energy": 0.44,
		"cursor_energy": 0.054,
		"day": 0.17,
	},
	"overcast": {
		"bg": Color("6E7378"),
		"wall": Color("A9A79F"),
		"sun_color": Color("D2D8DE"),
		"sun_energy": 0.68,
		"lamp_color": Color("FFD099"),
		"lamp_energy": 0.52,
		"paper": Color("E8E6DF"),
		"ambient_color": Color("B8BEC4"),
		"ambient_energy": 0.52,
		"cursor_energy": 0.040,
		"day": 0.38,
	},
	"dusk": {
		"bg": Color("8E6254"),
		"wall": Color("B58A6E"),
		"sun_color": Color("FFBA7A"),
		"sun_energy": 0.86,
		"lamp_color": Color("FFC478"),
		"lamp_energy": 0.44,
		"paper": Color("F7F1E5"),
		"ambient_color": Color("D8B8A4"),
		"ambient_energy": 0.56,
		"cursor_energy": 0.040,
		"day": 0.57,
	},
	"morning": {
		"bg": Color("9FB4BA"),
		"wall": Color("D9DDD2"),
		"sun_color": Color("FFE4B8"),
		"sun_energy": 1.18,
		"lamp_color": Color("FFD89B"),
		"lamp_energy": 0.25,
		"paper": Color("F7F1E5"),
		"ambient_color": Color("CBE0E6"),
		"ambient_energy": 0.68,
		"cursor_energy": 0.032,
		"day": 1.0,
	},
}

# 既有公开节点属性（100% 保留供 main.gd / rehearse.gd / --smoke-test 访问）
var room: Node3D = null
var cam: Camera3D = null
var sun_light: DirectionalLight3D = null
var lamp_spot: SpotLight3D = null
var cursor_light: OmniLight3D = null
var world_env: WorldEnvironment = null
var enter_key_root: Node3D = null
var printer_root: Node3D = null
var stamp_root: Node3D = null
var souvenirs_root: Node3D = null
var love_bar_fill: MeshInstance3D = null

# v8.0 软挂载 6 大世界子系统（存在即自动实例化并挂载为子节点）
var quadrants: Node3D = null
var camera_rig: Node3D = null
var lighting_director: Node3D = null
var props_relay: Node3D = null
var polaroid_gallery: Node3D = null
var vfx_coordinator: Node = null

var _palette_script: GDScript = null
var _env_res: Environment = null
var _desk_node: Node3D = null
var _wall_node: MeshInstance3D = null
var _wall_mat: StandardMaterial3D = null
var _sheet_mat: StandardMaterial3D = null
var _dust_particles: CPUParticles3D = null

var _current_phase: String = "night"
var _current_preset: String = "TITLE"
var _camera_rig_attached: bool = false
var _cam_target_pos := Vector3(0.15, 0.95, 1.93)
var _cam_target_look := Vector3(0.0, 0.21, 0.0)
var _cam_target_fov := 40.0
var _cam_cur_look := Vector3(0.0, 0.21, 0.0)
var _parallax := Vector2.ZERO
var _shake_power := 0.0
var _lamp_base_energy := 0.58
var _lamp_boost := 0.0
var _lamp_pulse_energy := 0.0
var _enter_cap_home_y := 0.046

var _light_tw: Tween = null
var _lamp_pulse_tw: Tween = null
var _enter_tw: Tween = null
var _stamp_tw: Tween = null
var _room_fallback_tw: Tween = null
var _souvenir_tweens: Array[Tween] = []


func _ready() -> void:
	_load_palette_script()
	_build_environment()
	_build_lights()
	_build_editor_desk()
	_build_room_still_life()
	_build_hero_anchors()
	_mount_subsystems()
	_build_lamp_dust()
	_connect_event_bus()
	set_camera_preset("TITLE", true)
	set_light_phase("night", 0.0)


func _exit_tree() -> void:
	_disconnect_event_bus()
	_kill_tween(_light_tw)
	_light_tw = null
	_kill_tween(_lamp_pulse_tw)
	_lamp_pulse_tw = null
	_kill_tween(_enter_tw)
	_enter_tw = null
	_kill_tween(_stamp_tw)
	_stamp_tw = null
	_kill_tween(_room_fallback_tw)
	_room_fallback_tw = null
	for tw: Tween in _souvenir_tweens:
		_kill_tween(tw)
	_souvenir_tweens.clear()
	_clear_model_slots_cache()


static func _kill_tween(tw: Tween) -> void:
	if tw != null and tw.is_valid():
		tw.kill()


func _clear_model_slots_cache() -> void:
	var scr: Script = ModelSlots
	if scr == null:
		return
	for m: Dictionary in scr.get_script_method_list():
		if String(m.get("name", "")) == "clear_caches":
			(scr as Object).call("clear_caches")
			return
	if "_tex_cache" in (scr as Object):
		var cache_v: Variant = (scr as Object).get("_tex_cache")
		if cache_v is Dictionary:
			(cache_v as Dictionary).clear()


func _load_palette_script() -> void:
	if _palette_script != null:
		return
	if ResourceLoader.exists(PALETTE_PATH):
		var loaded: Variant = load(PALETTE_PATH)
		if loaded is GDScript:
			_palette_script = loaded as GDScript


func _resolve_phase_tokens(phase_id: String) -> Dictionary:
	_load_palette_script()
	var safe_id: String = phase_id if FALLBACK_PHASE_TOKENS.has(phase_id) else "night"
	var base: Dictionary = (FALLBACK_PHASE_TOKENS.get(safe_id, FALLBACK_PHASE_TOKENS["night"]) as Dictionary).duplicate()
	if _palette_script != null:
		var pd: Variant = (_palette_script as Object).call("phase", safe_id)
		if pd is Dictionary:
			var pdict: Dictionary = pd as Dictionary
			for k: Variant in pdict.keys():
				base[k] = pdict[k]
		base["day"] = float((_palette_script as Object).call("courtyard_day", safe_id))
	return base


func _instantiate_optional(script_path: String, node_name: String) -> Node:
	if not ResourceLoader.exists(script_path):
		return null
	var res: Variant = load(script_path)
	if not (res is GDScript):
		return null
	var inst: Variant = (res as GDScript).new()
	if inst is Node:
		var n: Node = inst as Node
		n.name = node_name
		return n
	if inst is Object and not (inst is RefCounted):
		(inst as Object).free()
	return null


func _build_environment() -> void:
	var night_tokens: Dictionary = _resolve_phase_tokens("night")
	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	_env_res = Environment.new()
	_env_res.background_mode = Environment.BG_COLOR
	_env_res.background_color = night_tokens.get("bg", Color("101E2E")) as Color
	_env_res.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env_res.ambient_light_color = night_tokens.get("ambient_color", Color("6E8BA8")) as Color
	_env_res.ambient_light_energy = float(night_tokens.get("ambient_energy", 0.38))
	_env_res.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env_res.tonemap_exposure = 0.90
	_env_res.ssao_enabled = not OS.has_feature("mobile")
	_env_res.ssao_radius = 0.34
	_env_res.ssao_intensity = 1.35
	_env_res.glow_enabled = true
	_env_res.glow_intensity = 0.18
	_env_res.glow_bloom = 0.014
	_env_res.glow_hdr_threshold = 1.50
	world_env.environment = _env_res
	add_child(world_env)

	cam = Camera3D.new()
	cam.name = "DeskCamera3D"
	cam.fov = 40.0
	cam.near = 0.05
	cam.far = 30.0
	cam.current = true
	add_child(cam)


func _build_lights() -> void:
	var night_tokens: Dictionary = _resolve_phase_tokens("night")

	sun_light = DirectionalLight3D.new()
	sun_light.name = "SunLight"
	sun_light.rotation_degrees = Vector3(-54.0, 26.0, 0.0)
	sun_light.light_color = night_tokens.get("sun_color", Color("7BA8D8")) as Color
	sun_light.light_energy = float(night_tokens.get("sun_energy", 0.36))
	sun_light.shadow_enabled = true
	sun_light.shadow_bias = 0.05
	sun_light.shadow_normal_bias = 1.1
	sun_light.shadow_blur = 1.5
	sun_light.directional_shadow_max_distance = 6.5
	add_child(sun_light)

	lamp_spot = SpotLight3D.new()
	lamp_spot.name = "LampSpot"
	lamp_spot.position = Vector3(-0.87, 0.73, -0.325)
	lamp_spot.look_at_from_position(lamp_spot.position, Vector3(0.0, 0.0, 0.04), Vector3.UP)
	lamp_spot.light_color = night_tokens.get("lamp_color", Color("FFB978")) as Color
	_lamp_base_energy = float(night_tokens.get("lamp_energy", 0.58))
	lamp_spot.light_energy = _lamp_base_energy
	lamp_spot.spot_range = 4.2
	lamp_spot.spot_angle = 52.0
	lamp_spot.spot_attenuation = 0.72
	lamp_spot.shadow_enabled = true
	lamp_spot.shadow_bias = 0.05
	lamp_spot.shadow_normal_bias = 0.9
	lamp_spot.shadow_blur = 1.8
	add_child(lamp_spot)

	cursor_light = OmniLight3D.new()
	cursor_light.name = "CursorLight"
	cursor_light.light_color = Color("FF644A")
	cursor_light.light_energy = float(night_tokens.get("cursor_energy", 0.044))
	cursor_light.omni_range = 0.52
	cursor_light.omni_attenuation = 1.4
	cursor_light.shadow_enabled = false
	add_child(cursor_light)


func _build_editor_desk() -> void:
	var night_tokens: Dictionary = _resolve_phase_tokens("night")

	_desk_node = ModelSlots.make("desk", Vector3(4.10, 0.07, 2.08))
	add_child(_desk_node)

	_wall_node = MeshInstance3D.new()
	_wall_node.name = "BackWallFallback"
	var pm := PlaneMesh.new()
	pm.size = Vector2(5.4, 2.8)
	_wall_node.mesh = pm
	_wall_mat = ModelSlots.make_material(
		night_tokens.get("wall", Color("1A2838")) as Color,
		0.94,
		0.0,
		Color.BLACK,
		0.0,
		ModelSlots.make_paper_texture(Color.WHITE, 0.025)
	)
	_wall_node.material_override = _wall_mat
	_wall_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wall_node.position = Vector3(0.0, 0.75, -0.96)
	_wall_node.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	add_child(_wall_node)

	# 暖缝线写字垫 + 暖棉纸核心信笺 (#F7F1E5)
	var mat_pad := MeshInstance3D.new()
	mat_pad.name = "LeatherWritingMat"
	var mpm := BoxMesh.new()
	mpm.size = Vector3(ARENA_HALF_X * 2.0 + 0.06, 0.006, ARENA_HALF_Z * 2.0 + 0.06)
	mat_pad.mesh = mpm
	mat_pad.material_override = ModelSlots.make_material(
		Color.WHITE,
		0.80,
		0.02,
		Color.BLACK,
		0.0,
		ModelSlots.make_leather_texture(Color("273745"))
	)
	mat_pad.position = Vector3(0.0, 0.003, 0.0)
	add_child(mat_pad)

	var sheet := MeshInstance3D.new()
	sheet.name = "StationerySheet"
	var shm := BoxMesh.new()
	shm.size = Vector3(1.88, 0.003, 1.02)
	sheet.mesh = shm
	var paper_col: Color = Color("F7F1E5")
	_sheet_mat = ModelSlots.make_material(
		paper_col,
		0.90,
		0.0,
		Color("FFE0AD"),
		0.055,
		ModelSlots.make_paper_texture(paper_col, 0.042)
	)
	sheet.material_override = _sheet_mat
	sheet.position = Vector3(0.0, 0.0075, 0.0)
	add_child(sheet)

	var margin := MeshInstance3D.new()
	margin.name = "StationeryMargin"
	var margin_mesh := BoxMesh.new()
	margin_mesh.size = Vector3(0.006, 0.002, 0.88)
	margin.mesh = margin_mesh
	margin.material_override = ModelSlots.make_material(Color("D96A61"), 0.90, 0.0)
	margin.position = Vector3(-0.78, 0.010, 0.0)
	margin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(margin)

	# 胡桃木 (#4E3828) 与黄铜桌面镇纸框（零 love_bar_fill 数值条！）
	var walnut_tex: Texture2D = null
	if ResourceLoader.exists(WALNUT_TEX_PATH):
		var loaded_tex: Variant = load(WALNUT_TEX_PATH)
		if loaded_tex is Texture2D:
			walnut_tex = loaded_tex as Texture2D
	if walnut_tex == null:
		walnut_tex = ModelSlots.make_wood_texture(Color("4E3828"), Color("332318"), 19)
	var walnut := ModelSlots.make_material(Color.WHITE, 0.48, 0.05, Color.BLACK, 0.0, walnut_tex)
	var brass := ModelSlots.make_material(Color("CFA35A"), 0.28, 0.84)

	var rail_h := 0.038
	var rail_t := 0.032
	var w_full := ARENA_HALF_X * 2.0 + rail_t * 2.0
	var d_full := ARENA_HALF_Z * 2.0 + rail_t * 2.0
	var rails := [
		[Vector3(w_full, rail_h, rail_t), Vector3(0.0, rail_h * 0.5, -ARENA_HALF_Z - rail_t * 0.5)],
		[Vector3(w_full, rail_h, rail_t), Vector3(0.0, rail_h * 0.5, ARENA_HALF_Z + rail_t * 0.5)],
		[Vector3(rail_t, rail_h, d_full), Vector3(-ARENA_HALF_X - rail_t * 0.5, rail_h * 0.5, 0.0)],
		[Vector3(rail_t, rail_h, d_full), Vector3(ARENA_HALF_X + rail_t * 0.5, rail_h * 0.5, 0.0)],
	]
	for r in rails:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = r[0] as Vector3
		mi.mesh = bm
		mi.material_override = walnut
		mi.position = r[1] as Vector3
		add_child(mi)

	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var cap := MeshInstance3D.new()
			var cbm := BoxMesh.new()
			cbm.size = Vector3(0.048, rail_h + 0.006, 0.048)
			cap.mesh = cbm
			cap.material_override = brass
			cap.position = Vector3(
				sx * (ARENA_HALF_X + rail_t * 0.5),
				(rail_h + 0.006) * 0.5,
				sz * (ARENA_HALF_Z + rail_t * 0.5)
			)
			add_child(cap)

	love_bar_fill = null


func _build_room_still_life() -> void:
	room = _instantiate_optional(STILL_LIFE_PATH, "StillLifeRoom") as Node3D
	if room == null:
		room = Node3D.new()
		room.name = "StillLifeRoomFallback"
	add_child(room)


func _build_hero_anchors() -> void:
	enter_key_root = Node3D.new()
	enter_key_root.name = "EnterKeyRoot"
	enter_key_root.position = Vector3(ARENA_HALF_X + 0.16, 0.0, 0.0)
	add_child(enter_key_root)
	var ek := ModelSlots.make("enter_key", Vector3(0.24, 0.105, 0.22))
	enter_key_root.add_child(ek)
	enter_key_root.add_child(ModelSlots.make_contact_shadow(0.30, 0.28, 0.34))
	var cap: Node3D = get_enter_cap()
	if cap != null:
		_enter_cap_home_y = cap.position.y

	printer_root = Node3D.new()
	printer_root.name = "PrinterRoot"
	printer_root.visible = false
	printer_root.position = Vector3(1.32, 0.0, -0.72)
	printer_root.rotation_degrees = Vector3(0.0, -24.0, 0.0)
	add_child(printer_root)
	var pr := ModelSlots.make("printer", Vector3(0.26, 0.15, 0.19))
	printer_root.add_child(pr)
	printer_root.add_child(ModelSlots.make_contact_shadow(0.32, 0.25, 0.32))

	stamp_root = Node3D.new()
	stamp_root.name = "StampRoot"
	stamp_root.position = STAMP_HOME
	add_child(stamp_root)
	var st := ModelSlots.make("stamp", Vector3(0.15, 0.19, 0.15))
	stamp_root.add_child(st)
	stamp_root.add_child(ModelSlots.make_contact_shadow(0.14, 0.14, 0.30))

	souvenirs_root = Node3D.new()
	souvenirs_root.name = "SouvenirsRoot"
	add_child(souvenirs_root)


func _mount_subsystems() -> void:
	# 1. RoomQuadrants
	quadrants = _instantiate_optional(ROOM_QUADRANTS_PATH, "RoomQuadrants") as Node3D
	if quadrants != null:
		add_child(quadrants)
		if quadrants.get_child_count() > 0:
			if _desk_node != null:
				_desk_node.visible = false
			if _wall_node != null:
				_wall_node.visible = false
			if room != null:
				for rch: Node in room.get_children():
					if rch is MeshInstance3D:
						(rch as MeshInstance3D).visible = false

	# 2. CameraRig
	camera_rig = _instantiate_optional(CAMERA_RIG_PATH, "CameraRig") as Node3D
	if camera_rig != null:
		add_child(camera_rig)
		if camera_rig.has_method("attach_camera"):
			camera_rig.call("attach_camera", cam)
			_camera_rig_attached = true
		cam.current = true

	# 3. LightingDirector
	lighting_director = _instantiate_optional(LIGHTING_DIRECTOR_PATH, "LightingDirector") as Node3D
	if lighting_director != null:
		add_child(lighting_director)
		if lighting_director.has_method("bind_scene_nodes"):
			lighting_director.call("bind_scene_nodes", world_env, sun_light, lamp_spot, cursor_light)
		for ch: Node in lighting_director.get_children():
			if ch is WorldEnvironment and ch != world_env:
				lighting_director.remove_child(ch)
				ch.free()

	# 4. PropsRelayManager
	props_relay = _instantiate_optional(PROPS_RELAY_PATH, "PropsRelayManager") as Node3D
	if props_relay != null:
		add_child(props_relay)
		if props_relay.has_method("register_quadrant_roots"):
			var roots: Dictionary = {
				"QUAD_DESK": souvenirs_root,
				"QUAD_WINDOW": self,
				"QUAD_KITCHEN_CORNER": self,
				"QUAD_SHELF": self,
			}
			if quadrants != null and quadrants.has_method("get_quadrant_node"):
				for qid: String in ["QUAD_DESK", "QUAD_WINDOW", "QUAD_KITCHEN_CORNER", "QUAD_SHELF"]:
					var qn: Variant = quadrants.call("get_quadrant_node", qid)
					if qn is Node3D and qn != null:
						roots[qid] = qn
			props_relay.call("register_quadrant_roots", roots)

	# 5. PolaroidGallery3D
	polaroid_gallery = _instantiate_optional(POLAROID_GALLERY_PATH, "PolaroidGallery3D") as Node3D
	if polaroid_gallery != null:
		add_child(polaroid_gallery)
		if quadrants != null and polaroid_gallery.has_method("populate_default_gallery"):
			var desk_anchor: Node3D = null
			if quadrants.has_method("get_quadrant_node"):
				var qd: Variant = quadrants.call("get_quadrant_node", "QUAD_DESK")
				if qd is Node3D:
					desk_anchor = qd as Node3D
			var fridge_sockets: Array = []
			if quadrants.has_method("get_fridge_magnet_sockets"):
				var fs: Variant = quadrants.call("get_fridge_magnet_sockets")
				if fs is Array:
					fridge_sockets = fs as Array
			polaroid_gallery.call("populate_default_gallery", desk_anchor, fridge_sockets)

	# 6. VfxCoordinator（注册 room / quadrants / lighting_director 的 shader 材质）
	vfx_coordinator = _instantiate_optional(VFX_COORDINATOR_PATH, "VfxCoordinator")
	if vfx_coordinator != null:
		add_child(vfx_coordinator)
		_register_vfx_materials()


func _register_vfx_materials() -> void:
	if vfx_coordinator == null or not vfx_coordinator.has_method("register_mood_targets"):
		return
	var courtyard_mat: ShaderMaterial = null
	var rain_mat: ShaderMaterial = null
	var mirror_mat: ShaderMaterial = null
	var shafts: Array = []

	if room != null:
		var sky_v: Variant = room.get("sky")
		if sky_v is ShaderMaterial:
			courtyard_mat = sky_v as ShaderMaterial
		var pane_v: Variant = room.get("pane")
		if pane_v is ShaderMaterial:
			rain_mat = pane_v as ShaderMaterial

	if quadrants != null and quadrants.has_method("get_shader_materials"):
		var qm_v: Variant = quadrants.call("get_shader_materials")
		if qm_v is Dictionary:
			var qm: Dictionary = qm_v as Dictionary
			var mm: Variant = qm.get("mirror_mat", null)
			if mm is ShaderMaterial:
				mirror_mat = mm as ShaderMaterial
			if courtyard_mat == null and qm.get("courtyard_mat", null) is ShaderMaterial:
				courtyard_mat = qm.get("courtyard_mat", null) as ShaderMaterial
			if rain_mat == null and qm.get("rain_mat", null) is ShaderMaterial:
				rain_mat = qm.get("rain_mat", null) as ShaderMaterial

	if lighting_director != null and lighting_director.has_method("get_light_shaft_materials"):
		var sh_v: Variant = lighting_director.call("get_light_shaft_materials")
		if sh_v is Array:
			shafts = sh_v as Array

	var vig_mat: ShaderMaterial = null
	var vig_v: Variant = vfx_coordinator.get("vignette_mat")
	if vig_v is ShaderMaterial:
		vig_mat = vig_v as ShaderMaterial

	vfx_coordinator.call("register_mood_targets", courtyard_mat, shafts, rain_mat, vig_mat, mirror_mat)


func _build_lamp_dust() -> void:
	var amount := 14 if OS.has_feature("mobile") else 26
	if vfx_coordinator != null and "dust_count" in vfx_coordinator:
		amount = maxi(1, int(vfx_coordinator.get("dust_count")))

	_dust_particles = CPUParticles3D.new()
	_dust_particles.name = "LampWarmDust"
	_dust_particles.position = Vector3(-0.55, 0.34, -0.20)
	_dust_particles.amount = amount
	_dust_particles.lifetime = 8.0
	_dust_particles.preprocess = 3.0
	_dust_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_dust_particles.emission_sphere_radius = 0.36
	var qm := QuadMesh.new()
	qm.size = Vector2(0.006, 0.006)
	_dust_particles.mesh = qm
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.89, 0.66, 0.68))
	grad.set_color(1, Color(1.0, 0.82, 0.48, 0.0))
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(0.5, 0.0)
	gtex.width = 32
	gtex.height = 32
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.albedo_texture = gtex
	dmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_dust_particles.material_override = dmat
	_dust_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust_particles.gravity = Vector3(0.002, 0.006, 0.0)
	_dust_particles.initial_velocity_min = 0.005
	_dust_particles.initial_velocity_max = 0.015
	_dust_particles.spread = 180.0
	add_child(_dust_particles)


func _connect_event_bus() -> void:
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus == null:
		return
	if bus.has_signal("light_phase_changed") and not bus.is_connected("light_phase_changed", _on_bus_light_phase):
		bus.connect("light_phase_changed", _on_bus_light_phase)
	if bus.has_signal("quadrant_changed") and not bus.is_connected("quadrant_changed", _on_bus_quadrant_changed):
		bus.connect("quadrant_changed", _on_bus_quadrant_changed)


func _disconnect_event_bus() -> void:
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus == null:
		return
	if bus.has_signal("light_phase_changed") and bus.is_connected("light_phase_changed", _on_bus_light_phase):
		bus.disconnect("light_phase_changed", _on_bus_light_phase)
	if bus.has_signal("quadrant_changed") and bus.is_connected("quadrant_changed", _on_bus_quadrant_changed):
		bus.disconnect("quadrant_changed", _on_bus_quadrant_changed)


func _on_bus_light_phase(phase_id: String, duration: float = 1.0) -> void:
	var safe_phase: String = phase_id if PHASES.has(phase_id) else "night"
	_current_phase = safe_phase
	_update_room_still_life(safe_phase, duration)
	if quadrants != null and quadrants.has_method("apply_palette"):
		quadrants.call("apply_palette", safe_phase)
	if lighting_director == null:
		_apply_fallback_lighting(safe_phase, duration)
	else:
		_apply_wall_and_paper_only(safe_phase, duration)


func _on_bus_quadrant_changed(quad_id: String, instant: bool = false) -> void:
	if not _camera_rig_attached:
		set_camera_preset(quad_id, instant)
	else:
		_current_preset = quad_id


func _process(delta: float) -> void:
	if not _camera_rig_attached and cam != null:
		var k := 1.0 - exp(-9.5 * delta)
		var p_off := Vector3(_parallax.x * 0.018, _parallax.y * -0.012, 0.0)
		var sh_off := Vector3.ZERO
		if _shake_power > 0.0005:
			sh_off = Vector3(
				randf_range(-_shake_power, _shake_power),
				randf_range(-_shake_power, _shake_power),
				0.0
			)
			_shake_power = lerpf(_shake_power, 0.0, clampf(delta * 14.0, 0.0, 1.0))
		else:
			_shake_power = 0.0
		cam.position = cam.position.lerp(_cam_target_pos + p_off, k) + sh_off
		_cam_cur_look = _cam_cur_look.lerp(_cam_target_look, k)
		cam.look_at(_cam_cur_look, Vector3.UP)
		cam.fov = lerpf(cam.fov, _cam_target_fov, k)

	if lighting_director == null and lamp_spot != null:
		lamp_spot.light_energy = _lamp_base_energy + _lamp_boost + _lamp_pulse_energy


## 已废弃 3D 情绪数值条：保留空操作 100% 兼容旧调用方（love_bar_fill 恒为 null）。
func set_love_meter(_v: float) -> void:
	pass


func add_shake(power: float = 0.012) -> void:
	_shake_power = maxf(_shake_power, power)
	if _camera_rig_attached and camera_rig != null:
		if camera_rig.has_method("add_shake"):
			camera_rig.call("add_shake", power)
		elif camera_rig.has_method("shake"):
			camera_rig.call("shake", power)


func shake(power: float = 0.012) -> void:
	add_shake(power)


func set_camera_preset(preset_name: String, instant: bool = false) -> void:
	var resolved_key: String = preset_name
	if not CAMERA_PRESETS.has(resolved_key) and resolved_key == "QUAD_DESK":
		resolved_key = "EDITOR"
	if CAMERA_PRESETS.has(resolved_key):
		var p: Dictionary = CAMERA_PRESETS[resolved_key]
		_cam_target_pos = p["pos"] as Vector3
		_cam_target_look = p["target"] as Vector3
		_cam_target_fov = float(p["fov"])
	_current_preset = preset_name

	if _camera_rig_attached and camera_rig != null:
		if camera_rig.has_method("set_preset"):
			camera_rig.call("set_preset", preset_name, instant)
		return

	if not CAMERA_PRESETS.has(resolved_key) or cam == null:
		return
	if instant:
		cam.position = _cam_target_pos
		_cam_cur_look = _cam_target_look
		cam.look_at(_cam_cur_look, Vector3.UP)
		cam.fov = _cam_target_fov


func set_quadrant(quad_id: String, instant: bool = false) -> void:
	set_camera_preset(quad_id, instant)


func get_current_preset() -> String:
	if _camera_rig_attached and camera_rig != null and camera_rig.has_method("get_current_preset"):
		return String(camera_rig.call("get_current_preset"))
	return _current_preset


func set_parallax(offset_norm: Vector2) -> void:
	_parallax = offset_norm.clamp(Vector2(-1.0, -1.0), Vector2(1.0, 1.0))
	if _camera_rig_attached and camera_rig != null and camera_rig.has_method("set_parallax"):
		camera_rig.call("set_parallax", _parallax)


func pulse_lamp(amount: float = 0.24, decay_sec: float = 0.35) -> void:
	if lighting_director != null and lighting_director.has_method("pulse_lamp"):
		lighting_director.call("pulse_lamp", amount, decay_sec)
		return
	_kill_tween(_lamp_pulse_tw)
	_lamp_pulse_energy = maxf(_lamp_pulse_energy, amount)
	if not is_inside_tree() or decay_sec <= 0.01:
		_lamp_pulse_energy = 0.0
		return
	_lamp_pulse_tw = create_tween()
	_lamp_pulse_tw.tween_property(self, "_lamp_pulse_energy", 0.0, decay_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func set_lamp_boost(extra: float) -> void:
	_lamp_boost = extra
	if lighting_director != null:
		if lighting_director.has_method("set_lamp_boost"):
			lighting_director.call("set_lamp_boost", extra)
		elif extra > 0.001 and lighting_director.has_method("pulse_lamp"):
			lighting_director.call("pulse_lamp", extra, 0.45)


func set_light_phase(phase: String, duration: float = 1.0) -> void:
	var safe_phase: String = phase if PHASES.has(phase) else "night"
	_current_phase = safe_phase

	_update_room_still_life(safe_phase, duration)
	_notify_audio_ambience(safe_phase)

	if quadrants != null and quadrants.has_method("apply_palette"):
		quadrants.call("apply_palette", safe_phase)

	if polaroid_gallery != null and polaroid_gallery.has_method("apply_light_phase"):
		polaroid_gallery.call("apply_light_phase", safe_phase, duration)

	if vfx_coordinator != null and vfx_coordinator.has_method("set_lighting_mood"):
		vfx_coordinator.call("set_lighting_mood", safe_phase, duration)

	if lighting_director != null and lighting_director.has_method("set_phase"):
		lighting_director.call("set_phase", safe_phase, duration)
		_apply_wall_and_paper_only(safe_phase, duration)
		return

	_apply_fallback_lighting(safe_phase, duration)


func get_current_phase() -> String:
	if lighting_director != null and lighting_director.has_method("get_current_phase"):
		return String(lighting_director.call("get_current_phase"))
	return _current_phase


func _update_room_still_life(safe_phase: String, duration: float) -> void:
	if room == null:
		return
	if room.has_method("set_atmosphere"):
		room.call("set_atmosphere", safe_phase, duration)
		return
	# 兼容升级前后的 still_life.gd（避免旧版 bare [phase] 在 "overcast" 下崩溃）
	if safe_phase == "overcast" and not room.has_method("set_sprout_growth"):
		_kill_tween(_room_fallback_tw)
		var target_day := float(_resolve_phase_tokens(safe_phase).get("day", 0.38))
		if duration <= 0.01 or not is_inside_tree():
			if "daylight" in room:
				room.set("daylight", target_day)
		elif "daylight" in room:
			_room_fallback_tw = create_tween()
			_room_fallback_tw.tween_property(room, "daylight", target_day, duration)
		return
	if room.has_method("light"):
		room.call("light", safe_phase, duration)


func _notify_audio_ambience(safe_phase: String) -> void:
	var ad: Node = get_node_or_null("/root/AudioDirector")
	if ad != null:
		if ad.has_method("set_ambience_phase"):
			ad.call("set_ambience_phase", safe_phase)
			return
		if ad.has_method("ambience"):
			ad.call("ambience", safe_phase)
			return
	var sfx_node: Node = get_node_or_null("/root/Sfx")
	if sfx_node != null and sfx_node.has_method("ambience"):
		var sfx_phase: String = safe_phase
		if "AMBIENCE" in sfx_node:
			var amb_v: Variant = sfx_node.get("AMBIENCE")
			if amb_v is Dictionary and not (amb_v as Dictionary).has(sfx_phase):
				sfx_phase = "lamp"
		sfx_node.call("ambience", sfx_phase)


func _apply_wall_and_paper_only(safe_phase: String, duration: float) -> void:
	_kill_tween(_light_tw)
	var tokens: Dictionary = _resolve_phase_tokens(safe_phase)
	var wall_col: Color = tokens.get("wall", Color("1A2838")) as Color
	var paper_col: Color = tokens.get("paper", Color("F7F1E5")) as Color
	if duration <= 0.01 or not is_inside_tree():
		if _wall_mat != null:
			_wall_mat.albedo_color = wall_col
		if _sheet_mat != null:
			_sheet_mat.albedo_color = paper_col
		return
	_light_tw = create_tween().set_parallel(true)
	if _wall_mat != null:
		_light_tw.tween_property(_wall_mat, "albedo_color", wall_col, duration)
	if _sheet_mat != null:
		_light_tw.tween_property(_sheet_mat, "albedo_color", paper_col, duration)


func _apply_fallback_lighting(safe_phase: String, duration: float) -> void:
	_kill_tween(_light_tw)
	var tokens: Dictionary = _resolve_phase_tokens(safe_phase)
	var bg: Color = tokens.get("bg", Color("101E2E")) as Color
	var wall_col: Color = tokens.get("wall", Color("1A2838")) as Color
	var paper_col: Color = tokens.get("paper", Color("F7F1E5")) as Color
	var sun_col: Color = tokens.get("sun_color", Color("7BA8D8")) as Color
	var sun_e: float = float(tokens.get("sun_energy", 0.36))
	var spot_col: Color = tokens.get("lamp_color", Color("FFB978")) as Color
	var spot_e: float = float(tokens.get("lamp_energy", 0.58))
	var amb_col: Color = tokens.get("ambient_color", bg.lerp(wall_col, 0.5).lightened(0.32)) as Color
	var amb_e: float = float(tokens.get("ambient_energy", 0.42))
	var cur_e: float = float(tokens.get("cursor_energy", 0.044))

	if OS.has_feature("mobile"):
		sun_e *= 0.64
		spot_e *= 0.68
		amb_e *= 0.73

	if duration <= 0.01 or not is_inside_tree():
		_env_res.background_color = bg
		if _wall_mat != null:
			_wall_mat.albedo_color = wall_col
		if _sheet_mat != null:
			_sheet_mat.albedo_color = paper_col
		sun_light.light_color = sun_col
		sun_light.light_energy = sun_e
		lamp_spot.light_color = spot_col
		_lamp_base_energy = spot_e
		lamp_spot.light_energy = _lamp_base_energy + _lamp_boost + _lamp_pulse_energy
		_env_res.ambient_light_color = amb_col
		_env_res.ambient_light_energy = amb_e
		cursor_light.light_energy = cur_e
		return

	_light_tw = create_tween().set_parallel(true)
	_light_tw.tween_property(_env_res, "background_color", bg, duration)
	if _wall_mat != null:
		_light_tw.tween_property(_wall_mat, "albedo_color", wall_col, duration)
	if _sheet_mat != null:
		_light_tw.tween_property(_sheet_mat, "albedo_color", paper_col, duration)
	_light_tw.tween_property(sun_light, "light_color", sun_col, duration)
	_light_tw.tween_property(sun_light, "light_energy", sun_e, duration)
	_light_tw.tween_property(lamp_spot, "light_color", spot_col, duration)
	_light_tw.tween_property(self, "_lamp_base_energy", spot_e, duration)
	_light_tw.tween_property(_env_res, "ambient_light_color", amb_col, duration)
	_light_tw.tween_property(_env_res, "ambient_light_energy", amb_e, duration)
	_light_tw.tween_property(cursor_light, "light_energy", cur_e, duration)


func spawn_souvenir(model_slot: String, slot_idx: int, instant: bool = false) -> Node3D:
	var slot_name := "Keepsake%d" % slot_idx
	var existing := souvenirs_root.get_node_or_null(slot_name) as Node3D
	if existing != null:
		return existing
	var safe_idx: int = posmod(slot_idx, SOUVENIR_SLOTS.size())
	var target_sz := Vector3(0.16, 0.12, 0.14)
	var base_y := 0.0
	if model_slot == "noodle_bowl":
		target_sz = Vector3(0.17, 0.09, 0.17)
	elif model_slot == "cat_figurine":
		target_sz = Vector3(0.15, 0.15, 0.15)
	elif model_slot == "strawberry_box":
		target_sz = Vector3(0.18, 0.08, 0.14)
	elif model_slot == "mug_warm":
		target_sz = Vector3(0.13, 0.12, 0.12)
	elif model_slot == "paper_note":
		target_sz = Vector3(0.17, 0.010, 0.12)
		base_y = 0.005

	var holder := Node3D.new()
	holder.name = slot_name
	holder.position = SOUVENIR_SLOTS[safe_idx]
	souvenirs_root.add_child(holder)

	var m := ModelSlots.make(model_slot, target_sz)
	m.position.y = base_y if instant else (base_y + 0.24)
	holder.add_child(m)

	var sh := ModelSlots.make_contact_shadow(target_sz.x * 1.3, target_sz.z * 1.3, 0.30)
	sh.position.y = base_y + 0.0008
	holder.add_child(sh)

	if not instant and is_inside_tree():
		var tw := m.create_tween()
		tw.tween_property(m, "position:y", base_y, 0.34).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		_souvenir_tweens.append(tw)
	return holder


func place_souvenir(model_slot: String, slot_idx: int = 0, instant: bool = false) -> Node3D:
	return spawn_souvenir(model_slot, slot_idx, instant)


func clear_souvenirs() -> void:
	for tw: Tween in _souvenir_tweens:
		_kill_tween(tw)
	_souvenir_tweens.clear()
	if souvenirs_root == null:
		return
	for c in souvenirs_root.get_children():
		souvenirs_root.remove_child(c)
		c.queue_free()


func press_enter(slam: bool = true) -> void:
	add_shake(0.020 if slam else 0.008)
	var cap: Node3D = get_enter_cap()
	if cap == null:
		return
	_kill_tween(_enter_tw)
	if not is_inside_tree():
		cap.position.y = _enter_cap_home_y
		return
	var travel: float = 0.028 if slam else 0.018
	_enter_tw = create_tween()
	_enter_tw.tween_property(cap, "position:y", _enter_cap_home_y - travel, 0.06)
	_enter_tw.tween_property(cap, "position:y", _enter_cap_home_y, 0.24).set_trans(Tween.TRANS_ELASTIC)


func stamp_pulse(at: Variant = null) -> void:
	if stamp_root == null:
		return
	_kill_tween(_stamp_tw)
	var target_pos: Vector3 = at as Vector3 if at is Vector3 else STAMP_HOME
	if not is_inside_tree():
		stamp_root.position = STAMP_HOME
		return
	_stamp_tw = create_tween()
	_stamp_tw.tween_property(stamp_root, "position", target_pos + Vector3.UP * 0.22, 0.24).set_trans(Tween.TRANS_SINE)
	_stamp_tw.tween_property(stamp_root, "position", target_pos, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_stamp_tw.tween_callback(func() -> void:
		add_shake(0.010)
		if vfx_coordinator != null and vfx_coordinator.has_method("on_seal_stamped"):
			vfx_coordinator.call("on_seal_stamped")
	)
	_stamp_tw.tween_property(stamp_root, "position", target_pos + Vector3.UP * 0.18, 0.20)
	_stamp_tw.tween_property(stamp_root, "position", STAMP_HOME, 0.30).set_trans(Tween.TRANS_SINE)


func get_camera() -> Camera3D:
	return cam


func get_enter_cap() -> Node3D:
	if enter_key_root == null:
		return null
	return enter_key_root.find_child("Cap", true, false) as Node3D
