class_name RoomQuadrants
extends Node3D
## 四象限 3D 微缩书房（桌面顶面 Y=0.0，紧凑电影感围合，5 光相统一驱动）。

const QUADRANTS: Array[String] = [
	"QUAD_DESK",
	"QUAD_WINDOW",
	"QUAD_KITCHEN_CORNER",
	"QUAD_SHELF",
]

const PHASES: Array[String] = ["night", "lamp", "overcast", "dusk", "morning"]

const QUADRANT_ANCHORS: Dictionary = {
	"QUAD_DESK": Vector3(0.0, 0.0, 0.0),
	"QUAD_WINDOW": Vector3(0.0, 0.0, -0.92),
	"QUAD_KITCHEN_CORNER": Vector3(-2.35, 0.0, -0.35),
	"QUAD_SHELF": Vector3(2.25, 0.0, -0.55),
}

const FLOOR_Y := -0.78
const PALETTE_PATH := "res://scripts/ui/art_palette_tokens.gd"
const MODEL_SLOTS_PATH := "res://scripts/model_slots.gd"
const COURTYARD_SHADER_PATH := "res://shaders/courtyard.gdshader"
const RAIN_SHADER_PATH := "res://shaders/rain_window.gdshader"
const MIRROR_SHADER_PATH := "res://shaders/mirror_fog.gdshader"
const PAPER_TILE_PATH := "res://assets/textures/editorial_2d/paper_cotton_tile.png"

const FALLBACK_PHASE_TOKENS: Dictionary = {
	"night": {"wall": Color("1A2838"), "day": 0.0, "rain_amount": 0.90, "fog_amount": 0.10},
	"lamp": {"wall": Color("3A2C22"), "day": 0.17, "rain_amount": 0.25, "fog_amount": 0.05},
	"overcast": {"wall": Color("A9A79F"), "day": 0.38, "rain_amount": 0.0, "fog_amount": 0.45},
	"dusk": {"wall": Color("B58A6E"), "day": 0.57, "rain_amount": 0.0, "fog_amount": 0.15},
	"morning": {"wall": Color("D9DDD2"), "day": 1.0, "rain_amount": 0.0, "fog_amount": 0.08},
}

const HERO_DESK_MARKERS: Dictionary = {
	"desk": {"pos": Vector3(0.0, 0.0, 0.0), "rot_y": 0.0},
	"cursor_red": {"pos": Vector3(0.0, 0.0, 0.0), "rot_y": 0.0},
	"type_block": {"pos": Vector3(0.0, 0.0, 0.0), "rot_y": 0.0},
	"sentence_rail": {"pos": Vector3(0.0, 0.0, 0.08), "rot_y": 0.0},
	"enter_key": {"pos": Vector3(1.22, 0.0, 0.0), "rot_y": 0.0},
	"printer": {"pos": Vector3(1.32, 0.0, -0.72), "rot_y": -24.0},
	"stamp": {"pos": Vector3(1.139, 0.0, 0.32), "rot_y": 0.0},
	"lamp": {"pos": Vector3(-1.20, 0.0, -0.56), "rot_y": 0.0},
	"phone_facedown": {"pos": Vector3(0.34, 0.0, -0.70), "rot_y": 0.0},
	"paper_note": {"pos": Vector3(-0.42, 0.0, -0.70), "rot_y": 0.0},
}

var _palette_script: GDScript
var _model_slots_script: GDScript
var _quadrant_nodes: Dictionary = {}
var _prop_anchors: Dictionary = {}
var _prop_nodes: Dictionary = {}
var _fridge_sockets: Array[Node3D] = []

var _plaster_wall_mat: StandardMaterial3D
var _walnut_mat: StandardMaterial3D
var _walnut_dark_mat: StandardMaterial3D
var _brass_mat: StandardMaterial3D
var _courtyard_mat: ShaderMaterial
var _rain_mat: ShaderMaterial
var _mirror_mat: ShaderMaterial

var _wipe_image: Image
var _wipe_tex: ImageTexture
var _reflection_tex: ImageTexture
var _mirror_fog_density: float = 0.88
var _current_phase: String = "night"
var _palette_tween: Tween
var _is_built: bool = false


func _init() -> void:
	_ensure_built()


func _ready() -> void:
	_ensure_built()
	_connect_event_bus()
	apply_palette(_current_phase)


func _exit_tree() -> void:
	_disconnect_event_bus()
	if _palette_tween != null and _palette_tween.is_valid():
		_palette_tween.kill()
	_palette_tween = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if _palette_tween != null and _palette_tween.is_valid():
			_palette_tween.kill()
		_palette_tween = null
		_fridge_sockets.clear()
		_prop_nodes.clear()
		_prop_anchors.clear()
		_quadrant_nodes.clear()
		_wipe_image = null
		_wipe_tex = null
		_reflection_tex = null


func _ensure_built() -> void:
	if _is_built:
		return
	_is_built = true
	_load_helper_scripts()
	_init_shared_materials()
	for quad_id: String in QUADRANTS:
		var qnode := Node3D.new()
		qnode.name = quad_id
		qnode.position = QUADRANT_ANCHORS.get(quad_id, Vector3.ZERO) as Vector3
		add_child(qnode)
		_quadrant_nodes[quad_id] = qnode
	_build_quad_desk()
	_build_quad_window()
	_build_quad_kitchen_corner()
	_build_quad_shelf()
	apply_palette("night")


func _load_helper_scripts() -> void:
	if ResourceLoader.exists(PALETTE_PATH):
		var ps: Variant = load(PALETTE_PATH)
		if ps is GDScript:
			_palette_script = ps as GDScript
	if ResourceLoader.exists(MODEL_SLOTS_PATH):
		var ms: Variant = load(MODEL_SLOTS_PATH)
		if ms is GDScript:
			_model_slots_script = ms as GDScript


func _init_shared_materials() -> void:
	_plaster_wall_mat = StandardMaterial3D.new()
	_plaster_wall_mat.albedo_color = Color("1A2838")
	_plaster_wall_mat.roughness = 0.93
	_plaster_wall_mat.metallic = 0.0
	if ResourceLoader.exists(PAPER_TILE_PATH):
		var ptex: Variant = load(PAPER_TILE_PATH)
		if ptex is Texture2D:
			_plaster_wall_mat.detail_enabled = false
			_plaster_wall_mat.uv1_scale = Vector3(3.0, 2.0, 1.0)

	_walnut_mat = StandardMaterial3D.new()
	_walnut_mat.albedo_color = Color("4E3828")
	_walnut_mat.roughness = 0.50
	_walnut_mat.metallic = 0.04

	_walnut_dark_mat = StandardMaterial3D.new()
	_walnut_dark_mat.albedo_color = Color("3B2A1E")
	_walnut_dark_mat.roughness = 0.54
	_walnut_dark_mat.metallic = 0.05

	_brass_mat = StandardMaterial3D.new()
	_brass_mat.albedo_color = Color("C49A58")
	_brass_mat.roughness = 0.28
	_brass_mat.metallic = 0.82


# --------- 象限 1：QUAD_DESK ---------
func _build_quad_desk() -> void:
	var q: Node3D = _quadrant_nodes["QUAD_DESK"] as Node3D

	# 微缩书房地板与墙裙围合（杜绝 #1B1523 暗紫，无空气墙悬空感）
	var enclosure := Node3D.new()
	enclosure.name = "StudyEnclosure"
	q.add_child(enclosure)
	_add_box_mesh(enclosure, "FloorSlab", Vector3(6.30, 0.06, 3.60), Vector3(0.0, FLOOR_Y - 0.03, -0.18), _walnut_dark_mat)
	# 桌下胡桃木暖地垫边框 + 实木桌腿支撑（顶接 desk 底面 Y=-0.07，底落地板 Y=-0.78）
	for lx: float in [-1.84, 1.84]:
		for lz: float in [-0.84, 0.84]:
			_add_box_mesh(enclosure, "DeskLeg", Vector3(0.075, 0.71, 0.075), Vector3(lx, -0.425, lz), _walnut_dark_mat)

	# 后墙围合（预留中央窗户净开口 X in [-0.84, 0.84], Y in [0.05, 1.35]，杜绝窗景遮挡/闪烁）
	var back_z := -1.16
	_add_box_mesh(enclosure, "BackWallLower", Vector3(6.24, 0.83, 0.08), Vector3(0.0, -0.365, back_z), _walnut_mat)
	_add_box_mesh(enclosure, "BackWallLeft", Vector3(2.20, 1.75, 0.08), Vector3(-1.94, 0.925, back_z), _plaster_wall_mat)
	_add_box_mesh(enclosure, "BackWallRight", Vector3(2.20, 1.75, 0.08), Vector3(1.94, 0.925, back_z), _plaster_wall_mat)
	_add_box_mesh(enclosure, "BackWallHeader", Vector3(1.68, 0.45, 0.08), Vector3(0.0, 1.575, back_z), _plaster_wall_mat)
	_add_box_mesh(enclosure, "BackBaseboard", Vector3(6.20, 0.11, 0.025), Vector3(0.0, FLOOR_Y + 0.055, back_z + 0.045), _walnut_dark_mat)

	# 左右微缩半围合侧墙（下层胡桃木护墙板 + 上层哑光石膏墙）
	_add_box_mesh(enclosure, "LeftWainscot", Vector3(0.08, 0.83, 3.40), Vector3(-3.08, -0.365, -0.18), _walnut_mat)
	_add_box_mesh(enclosure, "LeftWallUpper", Vector3(0.08, 1.75, 3.40), Vector3(-3.08, 0.925, -0.18), _plaster_wall_mat)
	_add_box_mesh(enclosure, "RightWainscot", Vector3(0.08, 0.83, 3.40), Vector3(3.08, -0.365, -0.18), _walnut_mat)
	_add_box_mesh(enclosure, "RightWallUpper", Vector3(0.08, 1.75, 3.40), Vector3(3.08, 0.925, -0.18), _plaster_wall_mat)

	# 主书桌（4.10 × 0.07 × 2.08m，顶面严格贴 Y=0.0）
	var desk_node: Node3D = _make_slot_model("desk", Vector3(4.10, 0.07, 2.08))
	desk_node.position = Vector3.ZERO
	_soften_desk_wood_finish(desk_node)
	q.add_child(desk_node)
	_prop_nodes["desk"] = desk_node

	# 英雄槽与桌面位置标记 Marker3D，并挂载常驻书桌静物（琥珀台灯、大回车、火漆印章、翻扣手机、纸条）
	for slot_id: String in HERO_DESK_MARKERS.keys():
		var spec: Dictionary = HERO_DESK_MARKERS[slot_id] as Dictionary
		var world_pos: Vector3 = spec.get("pos", Vector3.ZERO) as Vector3
		var rot_y: float = float(spec.get("rot_y", 0.0))
		_register_anchor(q, slot_id, world_pos - q.position, rot_y)

	var desk_props: Array[Dictionary] = [
		{"slot": "lamp", "pos": Vector3(-0.98, 0.0, -0.52), "rot_y": 24.0, "size": Vector3(0.24, 0.56, 0.36)},
		{"slot": "enter_key", "pos": Vector3(1.18, 0.0, 0.08), "rot_y": -6.0, "size": Vector3(0.24, 0.105, 0.22)},
		{"slot": "stamp", "pos": Vector3(1.08, 0.0, 0.38), "rot_y": -14.0, "size": Vector3(0.11, 0.16, 0.11)},
		{"slot": "phone_facedown", "pos": Vector3(-0.96, 0.0, 0.34), "rot_y": 18.0, "size": Vector3(0.08, 0.012, 0.16)},
		{"slot": "paper_note", "pos": Vector3(0.76, 0.0, -0.46), "rot_y": -11.0, "size": Vector3(0.17, 0.012, 0.12)},
	]
	for dp: Dictionary in desk_props:
		var sid: String = String(dp["slot"])
		var anchor: Marker3D = _prop_anchors.get(sid, null) as Marker3D
		if anchor != null:
			anchor.position = dp["pos"] as Vector3
			anchor.rotation_degrees = Vector3(0.0, float(dp["rot_y"]), 0.0)
			var prop_m: Node3D = _make_slot_model(sid, dp["size"] as Vector3)
			anchor.add_child(prop_m)
			_prop_nodes[sid] = prop_m
			if sid == "paper_note":
				_set_initial_state_branch(prop_m, "State_unfolded")


func _soften_desk_wood_finish(desk_root: Node) -> void:
	# 手工哑光胡桃木漆面修正：压制 GL Compatibility 下高光反光与黄昏过饱和，保留温和木纹层次
	var stack: Array[Node] = [desk_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			var mname: String = String(mi.name).to_lower()
			var is_leather: bool = mname.contains("mat") or mname.contains("leather") or mname.contains("pad")
			if mi.mesh != null:
				for si: int in range(mi.mesh.get_surface_count()):
					var orig: Material = mi.get_active_material(si)
					if orig is StandardMaterial3D:
						var dup: StandardMaterial3D = (orig as StandardMaterial3D).duplicate() as StandardMaterial3D
						if not is_leather:
							dup.roughness = maxf(dup.roughness, 0.84)
							dup.metallic_specular = 0.14
							dup.albedo_color = dup.albedo_color.lerp(Color("7F7062"), 0.52)
						else:
							dup.roughness = maxf(dup.roughness, 0.78)
							dup.metallic_specular = 0.16
							dup.albedo_color = dup.albedo_color.lerp(Color("877361"), 0.42)
						mi.set_surface_override_material(si, dup)
		for ch: Node in cur.get_children():
			stack.append(ch)


# --------- 象限 2：QUAD_WINDOW ---------
func _build_quad_window() -> void:
	var q: Node3D = _quadrant_nodes["QUAD_WINDOW"] as Node3D

	# 书桌后沿与窗台衔接木托（消除桌面 Z=-1.04 与窗框之间缝隙）
	_add_box_mesh(q, "WindowApronSill", Vector3(1.92, 0.07, 0.22), Vector3(0.0, -0.035, -0.16), _walnut_mat)

	# 窗框模型（1.80 × 1.38 × 0.22m，底部 Y=0.0）
	var win_anchor: Marker3D = _register_anchor(q, "window_frame", Vector3(0.0, 0.0, -0.20), 0.0)
	var win_model: Node3D = _make_slot_model("window_frame", Vector3(1.80, 1.38, 0.22))
	win_anchor.add_child(win_model)
	_prop_nodes["window_frame"] = win_model
	var raw_pane: Node = win_model.find_child("Glass_Pane", true, false)
	if raw_pane is Node3D:
		(raw_pane as Node3D).visible = false

	# 窗外远景平面（courtyard.gdshader）与雨滴雾窗平面（rain_window.gdshader）
	_courtyard_mat = _make_shader_material(COURTYARD_SHADER_PATH)
	_rain_mat = _make_shader_material(RAIN_SHADER_PATH)

	var courtyard_plane := MeshInstance3D.new()
	courtyard_plane.name = "CourtyardPlane"
	var cq := QuadMesh.new()
	cq.size = Vector2(2.04, 1.44)
	courtyard_plane.mesh = cq
	if _courtyard_mat != null:
		courtyard_plane.material_override = _courtyard_mat
	courtyard_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	courtyard_plane.position = Vector3(0.0, 0.70, -0.34)
	q.add_child(courtyard_plane)

	var rain_plane := MeshInstance3D.new()
	rain_plane.name = "RainWindowPlane"
	var rq := QuadMesh.new()
	rq.size = Vector2(1.42, 1.21)
	rain_plane.mesh = rq
	if _rain_mat != null:
		rain_plane.material_override = _rain_mat
	rain_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain_plane.position = Vector3(0.0, 0.685, -0.185)
	q.add_child(rain_plane)

	# 窗台盆栽（落于窗台前托板 Y=0.0，绝不悬空）
	var plant_anchor: Marker3D = _register_anchor(q, "potted_plant", Vector3(0.68, 0.0, -0.06), 12.0)
	var plant_model: Node3D = _make_slot_model("potted_plant", Vector3(0.26, 0.34, 0.25))
	plant_anchor.add_child(plant_model)
	_prop_nodes["potted_plant"] = plant_model

	# 侧墙雕花立镜（落于右后桌角 Y=0.0，朝房间微偏 -18°）
	var mirror_anchor: Marker3D = _register_anchor(q, "ornate_mirror", Vector3(1.56, 0.0, 0.04), -18.0)
	var mirror_model: Node3D = _make_slot_model("ornate_mirror", Vector3(0.34, 0.48, 0.14))
	mirror_anchor.add_child(mirror_model)
	_prop_nodes["ornate_mirror"] = mirror_model
	_setup_mirror_material(mirror_model)
	_register_anchor(q, "alarm_clock", Vector3(1.05, 0.0, 0.0), -12.0)


func _setup_mirror_material(mirror_model: Node3D) -> void:
	_mirror_mat = _make_shader_material(MIRROR_SHADER_PATH)
	_wipe_image = Image.create(128, 128, false, Image.FORMAT_RGBA8)
	_wipe_image.fill(Color(1.0, 1.0, 1.0, 1.0))
	_wipe_tex = ImageTexture.create_from_image(_wipe_image)
	_reflection_tex = _build_warm_reflection_texture()

	if _mirror_mat != null:
		_mirror_mat.set_shader_parameter("wipe_mask", _wipe_tex)
		_mirror_mat.set_shader_parameter("reflection_tex", _reflection_tex)
		_mirror_mat.set_shader_parameter("fog_density", _mirror_fog_density)

	var glass_mesh: MeshInstance3D = _find_mesh_by_name(mirror_model, "Mesh_MirrorGlass")
	if glass_mesh == null:
		var fallback_quad := MeshInstance3D.new()
		fallback_quad.name = "Mesh_MirrorGlass"
		var qm := QuadMesh.new()
		qm.size = Vector2(0.24, 0.36)
		fallback_quad.mesh = qm
		fallback_quad.position = Vector3(0.0, 0.25, 0.01)
		mirror_model.add_child(fallback_quad)
		glass_mesh = fallback_quad
	if _mirror_mat != null:
		glass_mesh.material_override = _mirror_mat


func _build_warm_reflection_texture() -> ImageTexture:
	var img := Image.create(96, 128, false, Image.FORMAT_RGBA8)
	var deep_walnut := Color("2A1F18")
	var amber_glow := Color("E8A864")
	var window_mist := Color("6E8294")
	for y: int in range(128):
		var vy: float = float(y) / 127.0
		for x: int in range(96):
			var vx: float = float(x) / 95.0
			var base: Color = deep_walnut.lerp(Color("4A3526"), 1.0 - vy * 0.65)
			var lamp_d: float = Vector2(vx - 0.32, vy - 0.42).length()
			var lamp_w: float = clampf(1.0 - lamp_d * 2.1, 0.0, 1.0)
			var win_w: float = (1.0 - smoothstep(0.18, 0.46, absf(vx - 0.72))) * (1.0 - smoothstep(0.15, 0.42, absf(vy - 0.36)))
			var col: Color = base.lerp(window_mist, win_w * 0.42).lerp(amber_glow, lamp_w * lamp_w * 0.68)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


# --------- 象限 3：QUAD_KITCHEN_CORNER ---------
func _build_quad_kitchen_corner() -> void:
	var q: Node3D = _quadrant_nodes["QUAD_KITCHEN_CORNER"] as Node3D

	# 冰箱实木底座柜（地板 Y=-0.78 至顶面 Y=-0.24，使冰箱贴挂点处于镜头黄金高度）
	_add_box_mesh(q, "FridgePlinth", Vector3(0.60, 0.54, 0.56), Vector3(-0.23, -0.51, -0.33), _walnut_dark_mat, Vector3(0.0, 14.0, 0.0))

	var fridge_anchor: Marker3D = _register_anchor(q, "mini_fridge", Vector3(-0.23, -0.24, -0.33), 14.0)
	var fridge_model: Node3D = _make_slot_model("mini_fridge", Vector3(0.54, 0.88, 0.52))
	fridge_anchor.add_child(fridge_model)
	_prop_nodes["mini_fridge"] = fridge_model
	_collect_or_create_fridge_sockets(fridge_model)

	# 旁侧小餐台（地板 Y=-0.78 至台面顶 Y=-0.02，X 最右端 -2.09 与主书桌 -2.05 留 4cm 呼吸缝零穿模）
	_add_box_mesh(q, "SideCounterBody", Vector3(0.60, 0.72, 0.62), Vector3(-0.06, -0.42, 0.31), _walnut_dark_mat)
	_add_box_mesh(q, "SideCounterTop", Vector3(0.64, 0.04, 0.66), Vector3(-0.06, -0.04, 0.31), _walnut_mat)

	# 台面物件（全部贴紧台面顶 Y=-0.02，包围盒互不重叠）
	var bowl_anchor: Marker3D = _register_anchor(q, "noodle_bowl", Vector3(0.08, -0.02, 0.37), 0.0)
	var bowl_model: Node3D = _make_slot_model("noodle_bowl", Vector3(0.18, 0.18, 0.18))
	bowl_anchor.add_child(bowl_model)
	_prop_nodes["noodle_bowl"] = bowl_model
	_set_initial_state_branch(bowl_model, "State_cold")

	var mug_anchor: Marker3D = _register_anchor(q, "mug_warm", Vector3(-0.19, -0.02, 0.47), 24.0)
	var mug_model: Node3D = _make_slot_model("mug_warm", Vector3(0.24, 0.12, 0.18))
	mug_anchor.add_child(mug_model)
	_prop_nodes["mug_warm"] = mug_model

	var bag_anchor: Marker3D = _register_anchor(q, "takeout_bag", Vector3(-0.12, -0.02, 0.14), 8.0)
	var bag_model: Node3D = _make_slot_model("takeout_bag", Vector3(0.22, 0.24, 0.16))
	bag_anchor.add_child(bag_model)
	_prop_nodes["takeout_bag"] = bag_model
	_register_anchor(q, "strawberry_box", Vector3(0.09, -0.02, 0.14), 6.0)

	# 餐角暖色橱下补光（照亮薄荷绿小冰箱、拉面碗与暖灰石膏转角墙，消除死黑背景）
	var kitchen_fill := OmniLight3D.new()
	kitchen_fill.name = "KitchenCornerFillLight"
	kitchen_fill.position = Vector3(0.38, 0.86, 0.42)
	kitchen_fill.light_color = Color("FFE4BE")
	kitchen_fill.light_energy = 1.15
	kitchen_fill.omni_range = 3.4
	kitchen_fill.omni_attenuation = 1.35
	kitchen_fill.shadow_enabled = false
	q.add_child(kitchen_fill)


func _collect_or_create_fridge_sockets(fridge_model: Node3D) -> void:
	_fridge_sockets.clear()
	var fallback_offsets: Array[Vector3] = [
		Vector3(-0.12, 0.40, 0.24),
		Vector3(-0.02, 0.30, 0.24),
		Vector3(0.08, 0.46, 0.24),
	]
	for i: int in range(3):
		var sname := "Socket_Magnet_%d" % i
		var found: Node = fridge_model.find_child(sname, true, false)
		if found is Node3D:
			_fridge_sockets.append(found as Node3D)
		else:
			var mk := Marker3D.new()
			mk.name = sname
			mk.position = fallback_offsets[i]
			fridge_model.add_child(mk)
			_fridge_sockets.append(mk)


# --------- 象限 4：QUAD_SHELF ---------
func _build_quad_shelf() -> void:
	var q: Node3D = _quadrant_nodes["QUAD_SHELF"] as Node3D

	# 书架实木矮柜底座（地板 Y=-0.78 至 Y=-0.38）+ 旁侧收纳木凳（Y=-0.78 至 Y=-0.26）
	_add_box_mesh(q, "ShelfCredenzaBase", Vector3(0.86, 0.40, 0.36), Vector3(0.27, -0.58, -0.09), _walnut_dark_mat, Vector3(0.0, -26.0, 0.0))
	_add_box_mesh(q, "BoxStorageBench", Vector3(0.54, 0.52, 0.44), Vector3(0.18, -0.52, 0.52), _walnut_mat, Vector3(0.0, 6.0, 0.0))

	# 陈列书架（0.78 × 1.12 × 0.28m，底贴底座顶 Y=-0.38，层板局部高度 0.10 / 0.40 / 0.70 / 1.00）
	var shelf_anchor: Marker3D = _register_anchor(q, "keepsake_shelf", Vector3(0.27, -0.38, -0.09), -26.0)
	var shelf_model: Node3D = _make_slot_model("keepsake_shelf", Vector3(0.78, 1.12, 0.28))
	shelf_anchor.add_child(shelf_model)
	_prop_nodes["keepsake_shelf"] = shelf_model

	# 书架第 2 层（Shelf_1 顶面局部 Y~0.415 -> shelf_anchor 下 Y=0.415）：叠书
	var books_anchor := Marker3D.new()
	books_anchor.name = "Anchor_book_stack"
	books_anchor.position = Vector3(-0.08, 0.415, 0.0)
	books_anchor.rotation_degrees = Vector3(0.0, 6.0, 0.0)
	shelf_anchor.add_child(books_anchor)
	_prop_anchors["book_stack"] = books_anchor
	var books_model: Node3D = _make_slot_model("book_stack", Vector3(0.41, 0.22, 0.24))
	books_anchor.add_child(books_model)
	_prop_nodes["book_stack"] = books_model

	# 书架第 3 层（Shelf_2 顶面局部 Y~0.715 -> shelf_anchor 下 Y=0.715）：手账本
	var journal_anchor := Marker3D.new()
	journal_anchor.name = "Anchor_soul_journal"
	journal_anchor.position = Vector3(0.06, 0.715, 0.01)
	journal_anchor.rotation_degrees = Vector3(0.0, -8.0, 0.0)
	shelf_anchor.add_child(journal_anchor)
	_prop_anchors["soul_journal"] = journal_anchor
	var journal_model: Node3D = _make_slot_model("soul_journal", Vector3(0.28, 0.04, 0.22))
	journal_anchor.add_child(journal_model)
	_prop_nodes["soul_journal"] = journal_model

	# 旁侧矮木凳顶面（Y=-0.26）：搬家纸箱（0.46 × 0.32 × 0.36m，不塞窄架零穿模）
	var box_anchor: Marker3D = _register_anchor(q, "cardboard_box", Vector3(0.18, -0.26, 0.52), 6.0)
	var box_model: Node3D = _make_slot_model("cardboard_box", Vector3(0.46, 0.32, 0.36))
	box_anchor.add_child(box_model)
	_prop_nodes["cardboard_box"] = box_model

	var cat_anchor := Marker3D.new()
	cat_anchor.name = "Anchor_cat_figurine"
	cat_anchor.position = Vector3(0.14, 1.015, 0.0)
	cat_anchor.rotation_degrees = Vector3(0.0, 12.0, 0.0)
	shelf_anchor.add_child(cat_anchor)
	_prop_anchors["cat_figurine"] = cat_anchor
	var cat_model: Node3D = _make_slot_model("cat_figurine", Vector3(0.15, 0.15, 0.15))
	cat_anchor.add_child(cat_model)
	_prop_nodes["cat_figurine"] = cat_model

	# 陈列架暖色阅读角补光（柔和照亮胡桃木隔板、叠书、手账与招财猫，避免背光死黑）
	var shelf_fill := OmniLight3D.new()
	shelf_fill.name = "ShelfCornerFillLight"
	shelf_fill.position = Vector3(-0.36, 0.78, 0.62)
	shelf_fill.light_color = Color("FFE0B4")
	shelf_fill.light_energy = 1.25
	shelf_fill.omni_range = 3.2
	shelf_fill.omni_attenuation = 1.30
	shelf_fill.shadow_enabled = false
	q.add_child(shelf_fill)


# --------- 公开 API ---------
func get_quadrant_node(quad_id: String) -> Node3D:
	_ensure_built()
	return _quadrant_nodes.get(quad_id, null) as Node3D


func get_quadrant_roots() -> Dictionary:
	_ensure_built()
	return _quadrant_nodes.duplicate()


func get_prop_anchor(slot_id: String) -> Node3D:
	_ensure_built()
	return _prop_anchors.get(slot_id, null) as Node3D


func get_prop_node(slot_id: String) -> Node3D:
	_ensure_built()
	return _prop_nodes.get(slot_id, null) as Node3D


func get_fridge_magnet_sockets() -> Array[Node3D]:
	_ensure_built()
	var out: Array[Node3D] = []
	for s: Node3D in _fridge_sockets:
		if is_instance_valid(s):
			out.append(s)
	return out


func get_shader_materials() -> Dictionary:
	_ensure_built()
	return {
		"courtyard_mat": _courtyard_mat,
		"rain_mat": _rain_mat,
		"mirror_mat": _mirror_mat,
	}


func set_mirror_fog(fog: float) -> void:
	_ensure_built()
	_mirror_fog_density = clampf(fog, 0.0, 1.0)
	if _mirror_mat != null and _mirror_mat.shader != null:
		_mirror_mat.set_shader_parameter("fog_density", _mirror_fog_density)


func wipe_mirror(uv: Vector2, radius: float = 0.14) -> void:
	_ensure_built()
	if _wipe_image == null or _wipe_tex == null:
		return
	var clamped_uv := Vector2(clampf(uv.x, 0.0, 1.0), clampf(uv.y, 0.0, 1.0))
	var r: float = clampf(radius, 0.015, 0.65)
	var w: int = _wipe_image.get_width()
	var h: int = _wipe_image.get_height()
	var cx: float = clamped_uv.x * float(w - 1)
	var cy: float = clamped_uv.y * float(h - 1)
	var rx_px: float = r * float(w)
	var ry_px: float = r * float(h)
	var x0: int = maxi(0, int(floor(cx - rx_px)) - 1)
	var x1: int = mini(w - 1, int(ceil(cx + rx_px)) + 1)
	var y0: int = maxi(0, int(floor(cy - ry_px)) - 1)
	var y1: int = mini(h - 1, int(ceil(cy + ry_px)) + 1)
	for py: int in range(y0, y1 + 1):
		var dy: float = (float(py) - cy) / maxf(ry_px, 1.0)
		for px: int in range(x0, x1 + 1):
			var dx: float = (float(px) - cx) / maxf(rx_px, 1.0)
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist <= 1.0:
				var keep_fog: float = smoothstep(0.28, 1.0, dist)
				var prev: Color = _wipe_image.get_pixel(px, py)
				var next_r: float = minf(prev.r, keep_fog)
				_wipe_image.set_pixel(px, py, Color(next_r, next_r, next_r, 1.0))
	_wipe_tex.update(_wipe_image)


func reset_mirror_wipe() -> void:
	_ensure_built()
	if _wipe_image != null and _wipe_tex != null:
		_wipe_image.fill(Color.WHITE)
		_wipe_tex.update(_wipe_image)


func apply_palette(phase_id: String) -> void:
	_ensure_built()
	var resolved: String = phase_id if PHASES.has(phase_id) else "night"
	_current_phase = resolved
	var phase_idx: int = maxi(0, PHASES.find(resolved))
	var fallback: Dictionary = FALLBACK_PHASE_TOKENS.get(resolved, FALLBACK_PHASE_TOKENS["night"]) as Dictionary
	var wall_col: Color = fallback.get("wall", Color("1A2838")) as Color
	var day_val: float = float(fallback.get("day", 0.0))
	var rain_val: float = float(fallback.get("rain_amount", 0.0))
	var fog_val: float = float(fallback.get("fog_amount", 0.1))

	if _palette_script != null:
		var pd: Variant = _palette_script.call("phase", resolved)
		if pd is Dictionary:
			var pdict: Dictionary = pd as Dictionary
			wall_col = pdict.get("wall", wall_col) as Color
			rain_val = float(pdict.get("rain_amount", rain_val))
			fog_val = float(pdict.get("fog_amount", fog_val))
		day_val = float(_palette_script.call("courtyard_day", resolved))

	if _plaster_wall_mat != null:
		_plaster_wall_mat.albedo_color = wall_col
	if _courtyard_mat != null and _courtyard_mat.shader != null:
		_courtyard_mat.set_shader_parameter("light_phase", phase_idx)
		_courtyard_mat.set_shader_parameter("day", day_val)
	if _rain_mat != null and _rain_mat.shader != null:
		_rain_mat.set_shader_parameter("light_phase", phase_idx)
		_rain_mat.set_shader_parameter("rain_amount", rain_val)
		_rain_mat.set_shader_parameter("fog_amount", fog_val)
	if _mirror_mat != null and _mirror_mat.shader != null:
		_mirror_mat.set_shader_parameter("light_phase", phase_idx)
		_mirror_mat.set_shader_parameter("fog_density", _mirror_fog_density)


# --------- 内部工具与 EventBus ---------
func _connect_event_bus() -> void:
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus != null and bus.has_signal("light_phase_changed"):
		if not bus.is_connected("light_phase_changed", _on_light_phase_changed):
			bus.connect("light_phase_changed", _on_light_phase_changed)


func _disconnect_event_bus() -> void:
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus != null and bus.has_signal("light_phase_changed"):
		if bus.is_connected("light_phase_changed", _on_light_phase_changed):
			bus.disconnect("light_phase_changed", _on_light_phase_changed)


func _on_light_phase_changed(phase: String, _duration: float = 0.8) -> void:
	apply_palette(phase)


func _register_anchor(parent: Node3D, slot_id: String, local_pos: Vector3, rot_y_deg: float = 0.0) -> Marker3D:
	var mk := Marker3D.new()
	mk.name = "Anchor_" + slot_id
	mk.position = local_pos
	mk.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	parent.add_child(mk)
	_prop_anchors[slot_id] = mk
	return mk


func _make_slot_model(slot_id: String, target_size: Vector3) -> Node3D:
	if _model_slots_script != null and _model_slots_script.has_method("make"):
		var built: Variant = _model_slots_script.call("make", slot_id, target_size)
		if built is Node3D:
			return built as Node3D
	var glb_path := "res://assets/models/%s.glb" % slot_id
	if ResourceLoader.exists(glb_path):
		var packed: Variant = load(glb_path)
		if packed is PackedScene:
			var inst: Node = (packed as PackedScene).instantiate()
			if inst is Node3D:
				return inst as Node3D
			if inst != null:
				inst.free()
	var fallback := Node3D.new()
	fallback.name = slot_id + "_fallback"
	var y_center: float = -target_size.y * 0.5 if slot_id == "desk" else target_size.y * 0.5
	_add_box_mesh(fallback, "Body", target_size, Vector3(0.0, y_center, 0.0), _walnut_mat)
	return fallback


func _make_shader_material(shader_path: String) -> ShaderMaterial:
	if not ResourceLoader.exists(shader_path):
		return null
	var sh: Variant = load(shader_path)
	if not (sh is Shader):
		return null
	var mat := ShaderMaterial.new()
	mat.shader = sh as Shader
	return mat


func _add_box_mesh(parent: Node3D, node_name: String, sz: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _set_initial_state_branch(root: Node, active_state: String) -> void:
	if _model_slots_script != null and _model_slots_script.has_method("set_variant"):
		_model_slots_script.call("set_variant", root, active_state, false)
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Node3D and String(cur.name).begins_with("State_"):
			(cur as Node3D).visible = (String(cur.name) == active_state)
		for ch: Node in cur.get_children():
			stack.append(ch)


func _find_mesh_by_name(root: Node, target_name: String) -> MeshInstance3D:
	var found: Node = root.find_child(target_name, true, false)
	if found is MeshInstance3D:
		return found as MeshInstance3D
	if found != null:
		for ch: Node in found.get_children():
			if ch is MeshInstance3D:
				return ch as MeshInstance3D
	return null
