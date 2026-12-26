class_name DeskWorld3D
extends Node3D

const FONT_PATH: String = "res://assets/fonts/lxgw_wenkai.ttf"

const MODEL_PATHS: Dictionary = {
	&"desk_lamp": "res://assets/prototype_d/models/desk_lamp.glb",
	&"warm_mug": "res://assets/prototype_d/models/warm_mug.glb",
	&"buzz_phone": "res://assets/prototype_d/models/buzz_phone.glb",
	&"tomorrow_box": "res://assets/prototype_d/models/tomorrow_box.glb",
	&"tangerine": "res://assets/prototype_d/models/tangerine.glb",
}

const PROP_LAYOUT: Dictionary = {
	&"desk_lamp": {"pos": Vector3(-3.42, 0.0, -1.18), "scale": 1.62, "rot_y": -22.0},
	&"warm_mug": {"pos": Vector3(-1.30, 0.0, -1.72), "scale": 1.45, "rot_y": -20.0},
	&"buzz_phone": {"pos": Vector3(-3.28, 0.0, 0.92), "scale": 1.55, "rot_y": 14.0},
	&"tomorrow_box": {"pos": Vector3(2.92, 0.036, 0.16), "scale": 1.65, "rot_y": -12.0},
	&"tangerine": {"pos": Vector3(3.62, 0.036, -0.96), "scale": 1.45, "rot_y": 25.0},
}

const CAMERA_POS: Vector3 = Vector3(0.0, 5.4, 5.8)
const CAMERA_TARGET: Vector3 = Vector3(0.25, -0.05, 0.15)
const CAMERA_FOV: float = 38.0

const PAPER_CENTER: Vector3 = Vector3(-0.72, 0.0225, 0.18)
const PAPER_SIZE: Vector3 = Vector3(4.18, 0.045, 2.98)

const MORNING_MAT_CENTER: Vector3 = Vector3(3.05, 0.018, 0.14)
const MORNING_MAT_SIZE: Vector3 = Vector3(2.45, 0.036, 2.92)

const TIME_CREASE_X: float = 1.66
const STEAM_PUFF_COUNT: int = 10
const RAIN_STREAK_COUNT: int = 18
const DUST_MOTE_COUNT: int = 14

var _built: bool = false
var _font: Font
var _camera: Camera3D
var _world_env: WorldEnvironment
var _env: Environment
var _key_light: DirectionalLight3D
var _fill_light: DirectionalLight3D
var _lamp_light: OmniLight3D
var _morning_box_light: OmniLight3D

var _desk_mat: StandardMaterial3D
var _paper_mat: StandardMaterial3D
var _morning_mat: StandardMaterial3D
var _crease_glow_mat: StandardMaterial3D
var _window_pane_mat: StandardMaterial3D
var _night_label: Label3D
var _morning_label: Label3D

var _props: Dictionary = {}
var _prop_base_pos: Dictionary = {}
var _prop_base_rot_y: Dictionary = {}

# Prop sub-parts for reactive state feedback
var _lamp_bulb_mat: StandardMaterial3D
var _lamp_shade_mat: StandardMaterial3D
var _mug_tea_mat: StandardMaterial3D
var _phone_dot_mesh: MeshInstance3D
var _phone_dot_mat: StandardMaterial3D
var _phone_screen_mat: StandardMaterial3D
var _box_lid_pivot: Node3D
var _box_interior_mat: StandardMaterial3D
var _box_clasp_mat: StandardMaterial3D
var _box_halo: MeshInstance3D
var _box_halo_mat: StandardMaterial3D
var _box_note_group: Node3D
var _box_note_label: Label3D
var _box_note_seal_mat: StandardMaterial3D

# Procedural atmosphere groups
var _steam_puffs: Array[Dictionary] = []
var _rain_streaks: Array[Dictionary] = []
var _dust_motes: Array[Dictionary] = []
var _sunbeams: Array[MeshInstance3D] = []
var _sunbeam_mats: Array[StandardMaterial3D] = []

# Runtime state
var _time: float = 0.0
var _day_phase: StringName = &"night"
var _lamp_lit: bool = false
var _mug_steaming: bool = false
var _phone_muted: bool = false
var _phone_flip_blend: float = 0.0
var _box_unlocked: bool = false
var _box_sealed: bool = false
var _box_lid_angle: float = 0.0
var _box_lid_target_angle: float = 0.0
var _lamp_base_energy: float = 0.14
var _saved_hearts: int = 0
var _saved_note: String = ""


func _ready() -> void:
	_ensure_built()


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH) as Font
	_build_camera_and_environment()
	_build_desk_surface()
	_build_window_and_atmosphere()
	_build_props()
	_build_steam_puffs()
	_build_box_decorations()
	_build_desk_labels()
	set_day_phase(&"night")
	set_lamp_lit(false)
	set_mug_steaming(false)
	set_phone_muted(false)
	set_tomorrow_box_unlocked(false)


func _build_camera_and_environment() -> void:
	_camera = Camera3D.new()
	_camera.name = "DeskCamera"
	_camera.position = CAMERA_POS
	_camera.fov = CAMERA_FOV
	_camera.near = 0.1
	_camera.far = 45.0
	_camera.look_at_from_position(CAMERA_POS, CAMERA_TARGET, Vector3.UP)
	_camera.current = true
	add_child(_camera)

	_world_env = WorldEnvironment.new()
	_world_env.name = "DeskWorldEnvironment"
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color("#1D283A")
	_env.background_energy_multiplier = 0.85
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("#7F9AC0")
	_env.ambient_light_energy = 0.34
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 0.90
	_world_env.environment = _env
	add_child(_world_env)

	_key_light = DirectionalLight3D.new()
	_key_light.name = "DeskKeyLight"
	_key_light.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	_key_light.light_color = Color("#A8C4E8")
	_key_light.light_energy = 0.56
	_key_light.shadow_enabled = true
	_key_light.shadow_opacity = 0.48
	_key_light.shadow_blur = 1.6
	add_child(_key_light)

	_fill_light = DirectionalLight3D.new()
	_fill_light.name = "DeskFillLight"
	_fill_light.rotation_degrees = Vector3(-64.0, 145.0, 0.0)
	_fill_light.light_color = Color("#9AB6DA")
	_fill_light.light_energy = 0.22
	_fill_light.shadow_enabled = false
	add_child(_fill_light)

	_lamp_light = OmniLight3D.new()
	_lamp_light.name = "DeskLampPoolLight"
	_lamp_light.position = Vector3(-2.35, 1.55, -0.78)
	_lamp_light.light_color = Color("#FFCC82")
	_lamp_light.light_energy = 0.14
	_lamp_light.omni_range = 6.6
	_lamp_light.omni_attenuation = 1.25
	_lamp_light.shadow_enabled = true
	_lamp_light.shadow_opacity = 0.38
	add_child(_lamp_light)

	_morning_box_light = OmniLight3D.new()
	_morning_box_light.name = "TomorrowBoxGlowLight"
	_morning_box_light.position = Vector3(2.92, 0.95, 0.18)
	_morning_box_light.light_color = Color("#FFD489")
	_morning_box_light.light_energy = 0.12
	_morning_box_light.omni_range = 3.8
	_morning_box_light.omni_attenuation = 1.4
	_morning_box_light.shadow_enabled = false
	add_child(_morning_box_light)


func _build_desk_surface() -> void:
	# Main walnut tabletop (top surface at exact y = 0.0)
	_desk_mat = StandardMaterial3D.new()
	_desk_mat.albedo_color = Color("#5A3E2B")
	_desk_mat.roughness = 0.84
	_desk_mat.metallic = 0.0

	var desk_mesh: MeshInstance3D = _add_box_mesh(
		"DeskTop",
		Vector3(16.0, 0.44, 10.0),
		Vector3(0.25, -0.22, -0.4),
		_desk_mat,
		true
	)
	desk_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Subtle wooden plank seam lines for tactile handcrafted warmth
	var seam_mat: StandardMaterial3D = StandardMaterial3D.new()
	seam_mat.albedo_color = Color("#3F2A1C")
	seam_mat.roughness = 0.92
	for i: int in range(6):
		var z_pos: float = -2.2 + float(i) * 0.92
		_add_box_mesh("WoodSeam_%d" % i, Vector3(15.6, 0.008, 0.025), Vector3(0.25, 0.002, z_pos), seam_mat, false)

	# Kraft backing board under night paper
	var kraft_mat: StandardMaterial3D = StandardMaterial3D.new()
	kraft_mat.albedo_color = Color("#B89872")
	kraft_mat.roughness = 0.96
	_add_box_mesh(
		"NightKraftBacking",
		Vector3(PAPER_SIZE.x + 0.16, 0.022, PAPER_SIZE.z + 0.16),
		Vector3(PAPER_CENTER.x, 0.011, PAPER_CENTER.z),
		kraft_mat,
		true
	)

	# Main warm paper sheet (left night workspace)
	_paper_mat = StandardMaterial3D.new()
	_paper_mat.albedo_color = Color("#EDE0CA")
	_paper_mat.roughness = 0.95
	_add_box_mesh("WarmPaper", PAPER_SIZE, PAPER_CENTER, _paper_mat, true)

	# Subtle ruled journal lines & top header on WarmPaper
	var rule_mat: StandardMaterial3D = StandardMaterial3D.new()
	rule_mat.albedo_color = Color("#DAC6AA")
	rule_mat.roughness = 0.98
	for i: int in range(3):
		var rz: float = -0.24 + float(i) * 0.80
		_add_box_mesh(
			"PaperRule_%d" % i,
			Vector3(PAPER_SIZE.x - 0.50, 0.004, 0.016),
			Vector3(PAPER_CENTER.x, PAPER_SIZE.y + 0.001, rz),
			rule_mat,
			false
		)

	# Clean desk paper surface (minimalist zero-clutter layout; 3D swipe arrow provides direct affordance)

	# Glowing warm paper time crease dividing Night & Morning
	var crease_base_mat: StandardMaterial3D = StandardMaterial3D.new()
	crease_base_mat.albedo_color = Color("#C9A982")
	crease_base_mat.roughness = 0.90
	_add_box_mesh("TimeCreaseBase", Vector3(0.11, 0.026, 4.70), Vector3(TIME_CREASE_X, 0.013, 0.05), crease_base_mat, false)

	_crease_glow_mat = StandardMaterial3D.new()
	_crease_glow_mat.albedo_color = Color("#FFE6B8")
	_crease_glow_mat.emission_enabled = true
	_crease_glow_mat.emission = Color("#FFC97A")
	_crease_glow_mat.emission_energy_multiplier = 0.85
	_crease_glow_mat.roughness = 0.45
	_add_box_mesh("TimeCreaseGlow", Vector3(0.032, 0.032, 4.55), Vector3(TIME_CREASE_X, 0.018, 0.05), _crease_glow_mat, false)

	# Small directional arrow mark across the crease
	var arrow_lbl: Label3D = Label3D.new()
	arrow_lbl.name = "CreaseArrowLabel"
	arrow_lbl.text = "→"
	arrow_lbl.position = Vector3(TIME_CREASE_X, 0.048, 0.16)
	arrow_lbl.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	arrow_lbl.font_size = 72
	arrow_lbl.pixel_size = 0.0044
	arrow_lbl.modulate = Color("#FCE4B8")
	arrow_lbl.outline_size = 0
	arrow_lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	if _font != null:
		arrow_lbl.font = _font
	add_child(arrow_lbl)

	# Right Morning Mat (under tomorrow_box & tangerine)
	_morning_mat = StandardMaterial3D.new()
	_morning_mat.albedo_color = Color("#D5C8B8")
	_morning_mat.roughness = 0.94
	_add_box_mesh("MorningMat", MORNING_MAT_SIZE, MORNING_MAT_CENTER, _morning_mat, true)

	# Subtle golden rim around morning mat
	var mat_border_mat: StandardMaterial3D = StandardMaterial3D.new()
	mat_border_mat.albedo_color = Color("#C8A878")
	mat_border_mat.roughness = 0.72
	_add_box_mesh(
		"MorningMatBorder",
		Vector3(MORNING_MAT_SIZE.x + 0.10, 0.020, MORNING_MAT_SIZE.z + 0.10),
		Vector3(MORNING_MAT_CENTER.x, 0.010, MORNING_MAT_CENTER.z),
		mat_border_mat,
		false
	)


func _build_window_and_atmosphere() -> void:
	# Back wooden window sill framing the cozy rain-night / sunny-morning backdrop
	var sill_mat: StandardMaterial3D = StandardMaterial3D.new()
	sill_mat.albedo_color = Color("#463124")
	sill_mat.roughness = 0.85
	_add_box_mesh("WindowSill", Vector3(13.0, 0.22, 0.42), Vector3(0.25, 0.11, -2.55), sill_mat, true)

	_window_pane_mat = StandardMaterial3D.new()
	_window_pane_mat.albedo_color = Color(0.28, 0.42, 0.62, 0.36)
	_window_pane_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_window_pane_mat.emission_enabled = true
	_window_pane_mat.emission = Color("#4D72A6")
	_window_pane_mat.emission_energy_multiplier = 0.55
	_window_pane_mat.roughness = 0.20
	var pane: MeshInstance3D = _add_box_mesh("RainWindowGlow", Vector3(5.6, 2.2, 0.05), Vector3(-1.45, 1.32, -2.72), _window_pane_mat, false)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Mullion frame bars
	_add_box_mesh("WindowMullionV", Vector3(0.08, 2.25, 0.08), Vector3(-1.45, 1.32, -2.67), sill_mat, false)
	_add_box_mesh("WindowMullionH", Vector3(5.7, 0.08, 0.08), Vector3(-1.45, 1.15, -2.67), sill_mat, false)

	# Rain streaks drifting downward at night
	var streak_mesh: BoxMesh = BoxMesh.new()
	streak_mesh.size = Vector3(0.022, 0.42, 0.015)
	for i: int in range(RAIN_STREAK_COUNT):
		var streak: MeshInstance3D = MeshInstance3D.new()
		streak.name = "RainStreak_%d" % i
		streak.mesh = streak_mesh
		var smat: StandardMaterial3D = StandardMaterial3D.new()
		smat.albedo_color = Color(0.76, 0.87, 1.0, 0.38)
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.emission_enabled = true
		smat.emission = Color("#8CB4EA")
		smat.emission_energy_multiplier = 0.65
		streak.material_override = smat
		streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bx: float = -3.9 + fmod(float(i) * 0.73, 4.9)
		var by: float = 0.3 + fmod(float(i) * 0.41, 2.0)
		var bz: float = -2.58 + fmod(float(i) * 0.17, 0.12)
		streak.position = Vector3(bx, by, bz)
		streak.rotation_degrees = Vector3(0.0, 0.0, -14.0)
		add_child(streak)
		_rain_streaks.append({
			"node": streak,
			"base_x": bx,
			"base_z": bz,
			"speed": 1.6 + fmod(float(i) * 0.37, 1.3),
			"phase": float(i) * 0.29,
		})

	# Soft morning sunbeams angled from upper-right
	for i: int in range(3):
		var beam: MeshInstance3D = MeshInstance3D.new()
		beam.name = "MorningSunbeam_%d" % i
		var bmesh: BoxMesh = BoxMesh.new()
		bmesh.size = Vector3(1.15 - float(i) * 0.18, 0.02, 5.2)
		beam.mesh = bmesh
		var bmat: StandardMaterial3D = StandardMaterial3D.new()
		bmat.albedo_color = Color(1.0, 0.90, 0.62, 0.0)
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.emission_enabled = true
		bmat.emission = Color("#FFD684")
		bmat.emission_energy_multiplier = 0.55
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		beam.material_override = bmat
		beam.position = Vector3(1.6 + float(i) * 1.15, 0.12 + float(i) * 0.04, -0.25)
		beam.rotation_degrees = Vector3(0.0, -28.0, 0.0)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.visible = false
		add_child(beam)
		_sunbeams.append(beam)
		_sunbeam_mats.append(bmat)

	# Floating golden dawn dust motes
	var mote_mesh: SphereMesh = SphereMesh.new()
	mote_mesh.radius = 0.032
	mote_mesh.height = 0.064
	for i: int in range(DUST_MOTE_COUNT):
		var mote: MeshInstance3D = MeshInstance3D.new()
		mote.name = "DawnDustMote_%d" % i
		mote.mesh = mote_mesh
		var mmat: StandardMaterial3D = StandardMaterial3D.new()
		mmat.albedo_color = Color(1.0, 0.90, 0.68, 0.52)
		mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mmat.emission_enabled = true
		mmat.emission = Color("#FFDA8A")
		mmat.emission_energy_multiplier = 0.9
		mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mote.material_override = mmat
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mx: float = 0.8 + fmod(float(i) * 0.67, 3.3)
		var my: float = 0.35 + fmod(float(i) * 0.33, 1.45)
		var mz: float = -1.4 + fmod(float(i) * 0.51, 2.8)
		mote.position = Vector3(mx, my, mz)
		mote.visible = false
		add_child(mote)
		_dust_motes.append({
			"node": mote,
			"base_pos": Vector3(mx, my, mz),
			"phase": float(i) * 0.85,
		})


func _build_props() -> void:
	for prop_key_variant: Variant in MODEL_PATHS.keys():
		var prop_id: StringName = prop_key_variant as StringName
		var glb_path: String = MODEL_PATHS[prop_id] as String
		var layout: Dictionary = PROP_LAYOUT[prop_id] as Dictionary
		var container: Node3D = Node3D.new()
		container.name = "Prop_%s" % String(prop_id)
		var pos: Vector3 = layout["pos"] as Vector3
		var scale_f: float = float(layout["scale"])
		var rot_y: float = float(layout["rot_y"])
		container.position = pos
		container.rotation_degrees = Vector3(0.0, rot_y, 0.0)
		container.scale = Vector3.ONE * scale_f
		add_child(container)

		var scene_res: PackedScene = load(glb_path) as PackedScene
		if scene_res != null:
			var inst: Node = scene_res.instantiate()
			if inst != null:
				container.add_child(inst)
		else:
			push_error("DeskWorld3D: failed to load GLB %s" % glb_path)

		_props[prop_id] = container
		_prop_base_pos[prop_id] = pos
		_prop_base_rot_y[prop_id] = rot_y

	_bind_lamp_parts()
	_bind_mug_parts()
	_bind_phone_parts()
	_bind_tomorrow_box_parts()


func _bind_lamp_parts() -> void:
	var root: Node3D = _props.get(&"desk_lamp") as Node3D
	if root == null:
		return
	var bulb: MeshInstance3D = _find_mesh_by_prefix(root, "DeskLamp_Bulb")
	if bulb != null:
		_lamp_bulb_mat = _clone_mesh_material(bulb)
	var shade: MeshInstance3D = _find_mesh_by_prefix(root, "DeskLamp_Shade")
	if shade != null:
		_lamp_shade_mat = _clone_mesh_material(shade)


func _bind_mug_parts() -> void:
	var root: Node3D = _props.get(&"warm_mug") as Node3D
	if root == null:
		return
	var tea: MeshInstance3D = _find_mesh_by_prefix(root, "WarmMug_TeaSurface")
	if tea != null:
		_mug_tea_mat = _clone_mesh_material(tea)


func _bind_phone_parts() -> void:
	var root: Node3D = _props.get(&"buzz_phone") as Node3D
	if root == null:
		return
	_phone_dot_mesh = _find_mesh_by_prefix(root, "BuzzPhone_AlertDot")
	if _phone_dot_mesh != null:
		_phone_dot_mat = _clone_mesh_material(_phone_dot_mesh)
	var screen: MeshInstance3D = _find_mesh_by_prefix(root, "BuzzPhone_Screen")
	if screen != null:
		_phone_screen_mat = _clone_mesh_material(screen)


func _bind_tomorrow_box_parts() -> void:
	var root: Node3D = _props.get(&"tomorrow_box") as Node3D
	if root == null:
		return
	var interior: MeshInstance3D = _find_mesh_by_prefix(root, "TomorrowBox_Interior")
	if interior != null:
		_box_interior_mat = _clone_mesh_material(interior)
	var clasp: MeshInstance3D = _find_mesh_by_prefix(root, "TomorrowBox_Clasp")
	if clasp != null:
		_box_clasp_mat = _clone_mesh_material(clasp)

	# Re-parent TomorrowBox_Lid under a rear-edge hinge pivot so it opens cleanly
	var lid: MeshInstance3D = _find_mesh_by_prefix(root, "TomorrowBox_Lid")
	if lid != null:
		var lid_global: Transform3D = lid.global_transform
		var lid_parent: Node = lid.get_parent()
		_box_lid_pivot = Node3D.new()
		_box_lid_pivot.name = "TomorrowBox_LidPivot"
		_box_lid_pivot.position = Vector3(0.0, 0.24, -0.265)
		root.add_child(_box_lid_pivot)
		if lid_parent != null:
			lid_parent.remove_child(lid)
		_box_lid_pivot.add_child(lid)
		lid.position = Vector3(0.0, 0.035, 0.265)
		lid.rotation = Vector3.ZERO
		lid.scale = Vector3(0.71, 0.07, 0.53)
		if lid_global.basis.get_scale().length() <= 0.0:
			lid.scale = Vector3(0.71, 0.07, 0.53)


func _build_steam_puffs() -> void:
	var mug_root: Node3D = _props.get(&"warm_mug") as Node3D
	if mug_root == null:
		return
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 0.075
	sphere.height = 0.14
	for i: int in range(STEAM_PUFF_COUNT):
		var puff: MeshInstance3D = MeshInstance3D.new()
		puff.name = "SteamPuff_%d" % i
		puff.mesh = sphere
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = Color(0.98, 0.96, 0.92, 0.0)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.emission_enabled = true
		mat.emission = Color("#FFF4E2")
		mat.emission_energy_multiplier = 0.35
		mat.roughness = 1.0
		puff.material_override = mat
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.visible = false
		mug_root.add_child(puff)
		_steam_puffs.append({
			"node": puff,
			"mat": mat,
			"phase": float(i) / float(STEAM_PUFF_COUNT),
			"sway_seed": float(i) * 1.43,
		})


func _build_box_decorations() -> void:
	var box_root: Node3D = _props.get(&"tomorrow_box") as Node3D
	if box_root == null:
		return

	# Breathing golden halo ring around the tomorrow box on the morning mat
	_box_halo = MeshInstance3D.new()
	_box_halo.name = "TomorrowBox_Halo"
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.50
	torus.outer_radius = 0.56
	torus.rings = 36
	torus.ring_segments = 14
	_box_halo.mesh = torus
	_box_halo_mat = StandardMaterial3D.new()
	_box_halo_mat.albedo_color = Color(1.0, 0.80, 0.38, 0.0)
	_box_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_box_halo_mat.emission_enabled = true
	_box_halo_mat.emission = Color("#FFCA62")
	_box_halo_mat.emission_energy_multiplier = 1.3
	_box_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_box_halo.material_override = _box_halo_mat
	_box_halo.position = Vector3(0.0, 0.015, 0.0)
	_box_halo.scale = Vector3(1.0, 0.35, 0.82)
	_box_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box_halo.visible = false
	box_root.add_child(_box_halo)

	# Keepsake note slip + wax seal dot appearing on top when sealed
	_box_note_group = Node3D.new()
	_box_note_group.name = "TomorrowBox_NoteSlip"
	_box_note_group.position = Vector3(0.0, 0.32, 0.02)
	_box_note_group.rotation_degrees = Vector3(0.0, 6.0, 0.0)
	_box_note_group.visible = false
	box_root.add_child(_box_note_group)

	var note_mesh: MeshInstance3D = MeshInstance3D.new()
	var nbox: BoxMesh = BoxMesh.new()
	nbox.size = Vector3(0.56, 0.022, 0.34)
	note_mesh.mesh = nbox
	var nmat: StandardMaterial3D = StandardMaterial3D.new()
	nmat.albedo_color = Color("#FFF4DE")
	nmat.roughness = 0.88
	note_mesh.material_override = nmat
	_box_note_group.add_child(note_mesh)

	var seal_dot: MeshInstance3D = MeshInstance3D.new()
	var s_cyl: CylinderMesh = CylinderMesh.new()
	s_cyl.top_radius = 0.055
	s_cyl.bottom_radius = 0.062
	s_cyl.height = 0.026
	seal_dot.mesh = s_cyl
	_box_note_seal_mat = StandardMaterial3D.new()
	_box_note_seal_mat.albedo_color = Color("#D93F35")
	_box_note_seal_mat.emission_enabled = true
	_box_note_seal_mat.emission = Color("#FF6152")
	_box_note_seal_mat.emission_energy_multiplier = 0.45
	_box_note_seal_mat.roughness = 0.35
	seal_dot.material_override = _box_note_seal_mat
	seal_dot.position = Vector3(0.21, 0.015, 0.11)
	_box_note_group.add_child(seal_dot)

	_box_note_label = Label3D.new()
	_box_note_label.name = "TomorrowBox_NoteLabel"
	_box_note_label.text = "留一份"
	_box_note_label.position = Vector3(-0.02, 0.020, -0.01)
	_box_note_label.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_box_note_label.font_size = 30
	_box_note_label.pixel_size = 0.0024
	_box_note_label.width = 190.0
	_box_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box_note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box_note_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_box_note_label.modulate = Color("#4B2816")
	_box_note_label.outline_size = 0
	_box_note_label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	if _font != null:
		_box_note_label.font = _font
	_box_note_group.add_child(_box_note_label)


func _build_desk_labels() -> void:
	_night_label = Label3D.new()
	_night_label.name = "DeskLabelNight"
	_night_label.text = "今夜 · 23:47"
	_night_label.position = Vector3(-1.35, 0.022, 2.02)
	_night_label.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_night_label.font_size = 64
	_night_label.pixel_size = 0.0046
	_night_label.modulate = Color("#C8DAEE")
	_night_label.outline_size = 6
	_night_label.outline_modulate = Color("#1B2430")
	_night_label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	if _font != null:
		_night_label.font = _font
	add_child(_night_label)

	_morning_label = Label3D.new()
	_morning_label.name = "DeskLabelMorning"
	_morning_label.text = "明早 · 07:30"
	_morning_label.position = Vector3(2.96, 0.022, 2.02)
	_morning_label.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_morning_label.font_size = 64
	_morning_label.pixel_size = 0.0046
	_morning_label.modulate = Color("#FFE2A8")
	_morning_label.outline_size = 6
	_morning_label.outline_modulate = Color("#3D2818")
	_morning_label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	if _font != null:
		_morning_label.font = _font
	add_child(_morning_label)

	var box_cap: Label3D = Label3D.new()
	box_cap.name = "TomorrowBoxMatLabel"
	box_cap.text = "明日保温盒（留≥14）"
	box_cap.position = Vector3(MORNING_MAT_CENTER.x, MORNING_MAT_SIZE.y + 0.014, 1.15)
	box_cap.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	box_cap.font_size = 38
	box_cap.pixel_size = 0.0033
	box_cap.modulate = Color("#4A3422")
	box_cap.outline_size = 0
	box_cap.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	if _font != null:
		box_cap.font = _font
	add_child(box_cap)


func _add_box_mesh(node_name: String, size: Vector3, pos: Vector3, mat: Material, casts_shadow: bool) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _find_mesh_by_prefix(root: Node, prefix: String) -> MeshInstance3D:
	if root is MeshInstance3D and String(root.name).begins_with(prefix):
		return root as MeshInstance3D
	for child: Node in root.get_children():
		var found: MeshInstance3D = _find_mesh_by_prefix(child, prefix)
		if found != null:
			return found
	return null


func _clone_mesh_material(mi: MeshInstance3D) -> StandardMaterial3D:
	var src: Material = mi.get_active_material(0)
	if src is StandardMaterial3D:
		var cloned: StandardMaterial3D = (src as StandardMaterial3D).duplicate() as StandardMaterial3D
		mi.set_surface_override_material(0, cloned)
		return cloned
	var fresh: StandardMaterial3D = StandardMaterial3D.new()
	mi.material_override = fresh
	return fresh


# ---------------------------------------------------------------------------
# Frozen Public Interface
# ---------------------------------------------------------------------------

func get_camera() -> Camera3D:
	_ensure_built()
	return _camera


func get_prop_world_pos(prop_id: StringName) -> Vector3:
	_ensure_built()
	var node: Node3D = _props.get(prop_id) as Node3D
	if node == null:
		return Vector3.ZERO
	if is_inside_tree():
		return node.global_position
	return node.position


func get_tomorrow_box_pos() -> Vector3:
	return get_prop_world_pos(&"tomorrow_box")


func get_tomorrow_box_bounds() -> Rect2:
	var center: Vector3 = get_tomorrow_box_pos()
	return Rect2(center.x - 0.85, center.z - 0.68, 1.70, 1.36)


func set_lamp_lit(lit: bool) -> void:
	_ensure_built()
	_lamp_lit = lit
	if lit:
		_lamp_base_energy = 2.65
		_lamp_light.light_color = Color("#FFCC82")
		_lamp_light.light_energy = _lamp_base_energy
		if _lamp_bulb_mat != null:
			_lamp_bulb_mat.emission_enabled = true
			_lamp_bulb_mat.emission = Color("#FFD68A")
			_lamp_bulb_mat.emission_energy_multiplier = 3.0
		if _lamp_shade_mat != null:
			_lamp_shade_mat.emission_enabled = true
			_lamp_shade_mat.emission = Color("#FFC970")
			_lamp_shade_mat.emission_energy_multiplier = 0.82
	else:
		_lamp_base_energy = 0.14 if _day_phase == &"night" else 0.0
		_lamp_light.light_energy = _lamp_base_energy
		if _lamp_bulb_mat != null:
			_lamp_bulb_mat.emission_enabled = true
			_lamp_bulb_mat.emission = Color("#BFA98A")
			_lamp_bulb_mat.emission_energy_multiplier = 0.08
		if _lamp_shade_mat != null:
			_lamp_shade_mat.emission_enabled = false


func set_mug_steaming(steaming: bool) -> void:
	_ensure_built()
	_mug_steaming = steaming
	for i: int in range(_steam_puffs.size()):
		var entry: Dictionary = _steam_puffs[i]
		var node: MeshInstance3D = entry["node"] as MeshInstance3D
		node.visible = steaming
		if steaming:
			_position_steam_puff(entry)
	if _mug_tea_mat != null:
		_mug_tea_mat.emission_enabled = steaming
		if steaming:
			_mug_tea_mat.emission = Color("#FF9D4D")
			_mug_tea_mat.emission_energy_multiplier = 0.45


func set_phone_muted(muted: bool) -> void:
	_ensure_built()
	_phone_muted = muted
	_phone_flip_blend = 1.0 if muted else 0.0
	_apply_phone_transform(0.0)
	if _phone_dot_mesh != null:
		_phone_dot_mesh.visible = not muted
	if _phone_dot_mat != null:
		_phone_dot_mat.emission_enabled = not muted
		_phone_dot_mat.emission_energy_multiplier = 0.0 if muted else 2.6
	if _phone_screen_mat != null:
		_phone_screen_mat.emission_enabled = not muted
		_phone_screen_mat.emission_energy_multiplier = 0.0 if muted else 0.52


func set_tomorrow_box_unlocked(unlocked: bool) -> void:
	_ensure_built()
	_box_unlocked = unlocked
	if _box_sealed:
		return
	_box_lid_target_angle = -34.0 if unlocked else 0.0
	_box_lid_angle = _box_lid_target_angle
	if _box_lid_pivot != null:
		_box_lid_pivot.rotation_degrees = Vector3(_box_lid_angle, 0.0, 0.0)
	if _box_halo != null:
		_box_halo.visible = unlocked
	if _box_halo_mat != null:
		_box_halo_mat.albedo_color = Color(1.0, 0.80, 0.36, 0.62 if unlocked else 0.0)
		_box_halo_mat.emission_energy_multiplier = 1.35 if unlocked else 0.0
	if _box_interior_mat != null:
		_box_interior_mat.emission_enabled = unlocked
		_box_interior_mat.emission = Color("#FFCB77")
		_box_interior_mat.emission_energy_multiplier = 0.48 if unlocked else 0.0
	if _box_clasp_mat != null:
		_box_clasp_mat.emission_enabled = unlocked
		_box_clasp_mat.emission = Color("#FFD166")
		_box_clasp_mat.emission_energy_multiplier = 0.85 if unlocked else 0.12
	_morning_box_light.light_energy = 1.15 if unlocked else 0.12
	var mat_cap_u: Label3D = get_node_or_null("TomorrowBoxMatLabel") as Label3D
	if mat_cap_u != null:
		mat_cap_u.text = "按住封存 → 晴晨" if unlocked else "明日保温盒（留≥14）"


func set_tomorrow_box_sealed(hearts_saved: int, note_text: String) -> void:
	_ensure_built()
	_box_sealed = true
	_box_unlocked = true
	_saved_hearts = hearts_saved
	_saved_note = note_text
	_box_lid_target_angle = 0.0
	_box_lid_angle = 0.0
	if _box_lid_pivot != null:
		_box_lid_pivot.rotation_degrees = Vector3.ZERO
	var mat_cap_s: Label3D = get_node_or_null("TomorrowBoxMatLabel") as Label3D
	if mat_cap_s != null:
		mat_cap_s.text = "已留给明早"
	if _box_halo != null:
		_box_halo.visible = hearts_saved > 0
	if _box_halo_mat != null:
		_box_halo_mat.albedo_color = Color(1.0, 0.78, 0.34, 0.72 if hearts_saved > 0 else 0.0)
		_box_halo_mat.emission_energy_multiplier = 1.65 if hearts_saved > 0 else 0.0
	if _box_clasp_mat != null:
		_box_clasp_mat.emission_enabled = hearts_saved > 0
		_box_clasp_mat.emission = Color("#FFDA72")
		_box_clasp_mat.emission_energy_multiplier = 1.25 if hearts_saved > 0 else 0.0
	if _box_note_group != null:
		_box_note_group.visible = true
	if _box_note_label != null:
		var clean_note: String = note_text.strip_edges()
		if clean_note.is_empty():
			clean_note = "留一份"
		if hearts_saved > 0:
			_box_note_label.text = "%s\n♥ %d" % [clean_note, hearts_saved]
		else:
			_box_note_label.text = clean_note
	_morning_box_light.light_energy = 1.45 if hearts_saved > 0 else 0.10


func set_day_phase(phase: StringName) -> void:
	_ensure_built()
	_day_phase = phase
	var is_night: bool = phase == &"night"
	var is_warm: bool = phase == &"morning_warm"
	var is_radiant: bool = phase == &"morning_radiant"
	var is_burnout: bool = phase == &"morning_burnout"

	if is_night:
		_env.background_color = Color("#1D283A")
		_env.background_energy_multiplier = 0.85
		_env.ambient_light_color = Color("#7F9AC0")
		_env.ambient_light_energy = 0.34
		_env.tonemap_exposure = 0.90
		_key_light.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
		_key_light.light_color = Color("#A8C4E8")
		_key_light.light_energy = 0.56
		_fill_light.light_color = Color("#9AB6DA")
		_fill_light.light_energy = 0.22
		_desk_mat.albedo_color = Color("#5A3E2B")
		_paper_mat.albedo_color = Color("#EDE0CA")
		_morning_mat.albedo_color = Color("#D5C8B8")
		_crease_glow_mat.emission = Color("#FFC97A")
		_crease_glow_mat.emission_energy_multiplier = 0.85
		_window_pane_mat.albedo_color = Color(0.28, 0.42, 0.62, 0.36)
		_window_pane_mat.emission = Color("#4D72A6")
		_window_pane_mat.emission_energy_multiplier = 0.55
		_night_label.modulate = Color("#C8DAEE")
		_morning_label.modulate = Color("#FFE2A8")
	elif is_warm:
		_env.background_color = Color("#DFB989")
		_env.background_energy_multiplier = 0.80
		_env.ambient_light_color = Color("#F5DFBC")
		_env.ambient_light_energy = 0.34
		_env.tonemap_exposure = 0.80
		_key_light.rotation_degrees = Vector3(-40.0, 38.0, 0.0)
		_key_light.light_color = Color("#FFD499")
		_key_light.light_energy = 0.72
		_fill_light.light_color = Color("#E8C492")
		_fill_light.light_energy = 0.20
		_desk_mat.albedo_color = Color("#6B462F")
		_paper_mat.albedo_color = Color("#EFE0C6")
		_morning_mat.albedo_color = Color("#F0DFBE")
		_crease_glow_mat.emission = Color("#FFCA74")
		_crease_glow_mat.emission_energy_multiplier = 0.90
		_window_pane_mat.albedo_color = Color(1.0, 0.89, 0.66, 0.42)
		_window_pane_mat.emission = Color("#F5C878")
		_window_pane_mat.emission_energy_multiplier = 0.70
		_night_label.modulate = Color("#6A5545")
		_morning_label.modulate = Color("#5C3515")
	elif is_radiant:
		_env.background_color = Color("#E8C18B")
		_env.background_energy_multiplier = 0.84
		_env.ambient_light_color = Color("#F7E3C0")
		_env.ambient_light_energy = 0.36
		_env.tonemap_exposure = 0.78
		_key_light.rotation_degrees = Vector3(-36.0, 42.0, 0.0)
		_key_light.light_color = Color("#FFD79A")
		_key_light.light_energy = 0.78
		_fill_light.light_color = Color("#F0CB94")
		_fill_light.light_energy = 0.22
		_desk_mat.albedo_color = Color("#724930")
		_paper_mat.albedo_color = Color("#F2E4CC")
		_morning_mat.albedo_color = Color("#F4E3C2")
		_crease_glow_mat.emission = Color("#FFD47D")
		_crease_glow_mat.emission_energy_multiplier = 1.05
		_window_pane_mat.albedo_color = Color(1.0, 0.90, 0.68, 0.46)
		_window_pane_mat.emission = Color("#F7CE7E")
		_window_pane_mat.emission_energy_multiplier = 0.85
		_night_label.modulate = Color("#6B503B")
		_morning_label.modulate = Color("#5A3010")
	elif is_burnout:
		_env.background_color = Color("#6D7480")
		_env.background_energy_multiplier = 0.78
		_env.ambient_light_color = Color("#A8B0BC")
		_env.ambient_light_energy = 0.38
		_env.tonemap_exposure = 0.85
		_key_light.rotation_degrees = Vector3(-54.0, 15.0, 0.0)
		_key_light.light_color = Color("#BDC5D2")
		_key_light.light_energy = 0.52
		_fill_light.light_color = Color("#98A0AC")
		_fill_light.light_energy = 0.18
		_desk_mat.albedo_color = Color("#4F4843")
		_paper_mat.albedo_color = Color("#CCC9C2")
		_morning_mat.albedo_color = Color("#B9BAC0")
		_crease_glow_mat.emission = Color("#8B919A")
		_crease_glow_mat.emission_energy_multiplier = 0.15
		_window_pane_mat.albedo_color = Color(0.55, 0.60, 0.66, 0.34)
		_window_pane_mat.emission = Color("#7D8590")
		_window_pane_mat.emission_energy_multiplier = 0.22
		_night_label.modulate = Color("#B5BBC4")
		_morning_label.modulate = Color("#C2C7D0")
		_lamp_light.light_energy = 0.05
		_morning_box_light.light_energy = 0.05

	if not is_burnout and _lamp_lit:
		_lamp_light.light_energy = 2.65 if is_night else 0.75

	for entry: Dictionary in _rain_streaks:
		var streak: MeshInstance3D = entry["node"] as MeshInstance3D
		streak.visible = is_night

	var show_sun: bool = is_warm or is_radiant
	for i: int in range(_sunbeams.size()):
		_sunbeams[i].visible = show_sun
		_sunbeam_mats[i].albedo_color = Color(1.0, 0.88, 0.58, 0.11 if is_radiant else 0.07)
	for entry: Dictionary in _dust_motes:
		var mote: MeshInstance3D = entry["node"] as MeshInstance3D
		mote.visible = show_sun


func step_world(delta: float) -> void:
	_ensure_built()
	var dt: float = maxf(delta, 0.0)
	_time += dt

	# Gentle lamp breathing glow
	if _lamp_lit and _day_phase != &"morning_burnout":
		var target_energy: float = 2.65 if _day_phase == &"night" else 0.75
		_lamp_light.light_energy = target_energy + sin(_time * 2.4) * 0.10

	# Rising warm mug steam puffs
	if _mug_steaming:
		for entry: Dictionary in _steam_puffs:
			var p: float = float(entry["phase"]) + dt * 0.36
			if p >= 1.0:
				p -= floorf(p)
			entry["phase"] = p
			_position_steam_puff(entry)

	# Buzzing phone micro-shake (when unmuted) & flip smoothing
	var target_flip: float = 1.0 if _phone_muted else 0.0
	_phone_flip_blend = move_toward(_phone_flip_blend, target_flip, dt * 4.5)
	_apply_phone_transform(dt)
	if not _phone_muted and _phone_dot_mat != null:
		_phone_dot_mat.emission_energy_multiplier = 1.7 + absf(sin(_time * 6.5)) * 1.6

	# Tomorrow box lid easing & breathing golden halo
	_box_lid_angle = lerpf(_box_lid_angle, _box_lid_target_angle, clampf(dt * 6.0, 0.0, 1.0))
	if _box_lid_pivot != null:
		_box_lid_pivot.rotation_degrees = Vector3(_box_lid_angle, 0.0, 0.0)
	if _box_halo != null and _box_halo.visible:
		var pulse: float = 1.0 + sin(_time * 2.8) * 0.045
		_box_halo.scale = Vector3(pulse, 0.35, 0.82 * pulse)
		if _box_halo_mat != null:
			_box_halo_mat.emission_energy_multiplier = (1.55 if _box_sealed else 1.15) + sin(_time * 2.8) * 0.35

	# Time crease subtle pulse
	if _day_phase != &"morning_burnout":
		var base_crease: float = 0.85 if _day_phase == &"night" else (1.45 if _day_phase == &"morning_radiant" else 1.10)
		_crease_glow_mat.emission_energy_multiplier = base_crease + sin(_time * 2.0) * 0.14

	# Night rain streaks falling
	if _day_phase == &"night":
		for entry: Dictionary in _rain_streaks:
			var streak: MeshInstance3D = entry["node"] as MeshInstance3D
			var speed: float = float(entry["speed"])
			streak.position.y -= speed * dt
			streak.position.x -= speed * 0.24 * dt
			if streak.position.y < 0.25:
				streak.position.y = 2.35
				streak.position.x = float(entry["base_x"]) + 0.48

	# Morning floating golden dust motes
	if _day_phase == &"morning_warm" or _day_phase == &"morning_radiant":
		for entry: Dictionary in _dust_motes:
			var mote: MeshInstance3D = entry["node"] as MeshInstance3D
			var bp: Vector3 = entry["base_pos"] as Vector3
			var ph: float = float(entry["phase"])
			mote.position = Vector3(
				bp.x + sin(_time * 0.75 + ph) * 0.14,
				bp.y + sin(_time * 0.55 + ph * 1.3) * 0.10,
				bp.z + cos(_time * 0.65 + ph) * 0.12
			)


func _position_steam_puff(entry: Dictionary) -> void:
	var puff: MeshInstance3D = entry["node"] as MeshInstance3D
	var mat: StandardMaterial3D = entry["mat"] as StandardMaterial3D
	var p: float = float(entry["phase"])
	var seed_val: float = float(entry["sway_seed"])
	puff.position = Vector3(
		sin(_time * 1.6 + seed_val + p * 4.0) * (0.045 + p * 0.06),
		0.36 + p * 0.78,
		cos(_time * 1.2 + seed_val + p * 3.0) * 0.035
	)
	var s: float = lerpf(0.55, 1.55, p)
	puff.scale = Vector3(s, s * 1.15, s)
	var alpha: float = sin(p * PI) * 0.42
	mat.albedo_color = Color(0.98, 0.96, 0.92, alpha)


func _apply_phone_transform(_dt: float) -> void:
	var phone: Node3D = _props.get(&"buzz_phone") as Node3D
	if phone == null:
		return
	var base_pos: Vector3 = _prop_base_pos[&"buzz_phone"] as Vector3
	var base_rot_y: float = float(_prop_base_rot_y[&"buzz_phone"])
	var scale_f: float = float((PROP_LAYOUT[&"buzz_phone"] as Dictionary)["scale"])
	var shake_x: float = 0.0
	var shake_z: float = 0.0
	var shake_rot: float = 0.0
	if not _phone_muted:
		var pulse_window: float = sin(_time * 2.2)
		if pulse_window > 0.35:
			shake_x = sin(_time * 52.0) * 0.018
			shake_z = cos(_time * 48.0) * 0.010
			shake_rot = sin(_time * 46.0) * 2.2
	var lift_y: float = lerpf(0.0, 0.056 * scale_f, _phone_flip_blend) + sin(_phone_flip_blend * PI) * 0.16
	phone.position = Vector3(base_pos.x + shake_x, base_pos.y + lift_y, base_pos.z + shake_z)
	phone.rotation_degrees = Vector3(0.0, base_rot_y + shake_rot, _phone_flip_blend * 180.0)
