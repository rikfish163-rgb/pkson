extends Node3D
## Miniature study props, rain window, and 5-phase courtyard atmosphere.
## All positions use the desk top surface as Y = 0.0.

const M := preload("res://scripts/model_slots.gd")

const COURTYARD_SHADER_PATH := "res://shaders/courtyard.gdshader"
const RAIN_WINDOW_SHADER_PATH := "res://shaders/rain_window.gdshader"

const PHASE_INDEX: Dictionary = {
	"night": 0,
	"lamp": 1,
	"overcast": 2,
	"dusk": 3,
	"morning": 4,
}

const PHASE_DAY_FALLBACK: Dictionary = {
	"night": 0.0,
	"lamp": 0.17,
	"overcast": 0.38,
	"dusk": 0.57,
	"morning": 1.0,
}

const PHASE_WARMTH: Dictionary = {
	"night": 0.50,
	"lamp": 0.72,
	"overcast": 0.42,
	"dusk": 0.64,
	"morning": 0.35,
}

const PHASE_BULB_ENERGY: Dictionary = {
	"night": 0.38,
	"lamp": 0.58,
	"overcast": 0.30,
	"dusk": 0.26,
	"morning": 0.14,
}

var sky := ShaderMaterial.new()
var pane := ShaderMaterial.new()
var sprout: Node3D

var brass: StandardMaterial3D = M.make_material(Color("D5A25E"), 0.30, 0.72)
var blue: StandardMaterial3D = M.make_material(Color("1D4052"), 0.38, 0.12)
var dark: StandardMaterial3D = M.make_material(ArtPaletteTokens.WALNUT, 0.50, 0.04)
var ivory: StandardMaterial3D = M.make_material(ArtPaletteTokens.COTTON_PAPER, 0.86, 0.0)

var lamp_node: Node3D
var lamp_bulb_light: OmniLight3D
var books_node: Node3D
var plant_node: Node3D
var cup_node: Node3D
var current_phase: String = "night"
var sprout_calendar_day: int = 1
var sprout_cared: bool = true

var _light: Tween
var _atmosphere_driven_rain: bool = false
var _shadow_mat: StandardMaterial3D

var daylight: float = 0.0:
	set(value):
		daylight = clampf(value, 0.0, 1.0)
		sky.set_shader_parameter("day", daylight)
		if not _atmosphere_driven_rain:
			pane.set_shader_parameter("rain_amount", maxf(0.0, 0.9 - daylight * 1.8))

var rain_amount: float = 0.90:
	set(value):
		rain_amount = clampf(value, 0.0, 1.0)
		pane.set_shader_parameter("rain_amount", rain_amount)

var fog_amount: float = 0.10:
	set(value):
		fog_amount = clampf(value, 0.0, 1.0)
		pane.set_shader_parameter("fog_amount", fog_amount)

var window_warmth: float = 0.50:
	set(value):
		window_warmth = clampf(value, 0.0, 1.0)
		sky.set_shader_parameter("window_warmth", window_warmth)


func _ready() -> void:
	_window()
	_lamp()
	_books()
	_plant()
	_pencil()
	_cup()
	set_sprout_growth(sprout_calendar_day, sprout_cared)
	set_atmosphere(current_phase, 0.0)


func _exit_tree() -> void:
	if _light != null and _light.is_valid():
		_light.kill()
	_light = null
	_atmosphere_driven_rain = false


func _try_make_glb(slot_name: String, target_size: Vector3) -> Node3D:
	var glb_path := "res://assets/models/%s.glb" % slot_name
	if not ResourceLoader.exists(glb_path):
		return null
	var inst: Node3D = M.make(slot_name, target_size)
	if inst == null:
		return null
	if inst.name.ends_with("_fallback"):
		inst.free()
		return null
	return inst


func _add_local_shadow(parent: Node3D, width: float, depth: float, alpha: float = 0.26) -> MeshInstance3D:
	if _shadow_mat == null:
		var grad := Gradient.new()
		var c0 := ArtPaletteTokens.WALNUT.darkened(0.68)
		grad.set_color(0, Color(c0.r, c0.g, c0.b, 1.0))
		grad.set_color(1, Color(c0.r, c0.g, c0.b, 0.0))
		var gtex := GradientTexture2D.new()
		gtex.gradient = grad
		gtex.fill = GradientTexture2D.FILL_RADIAL
		gtex.fill_from = Vector2(0.5, 0.5)
		gtex.fill_to = Vector2(0.5, 0.0)
		gtex.width = 64
		gtex.height = 64
		_shadow_mat = StandardMaterial3D.new()
		_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shadow_mat.albedo_color = Color(1.0, 1.0, 1.0, alpha)
		_shadow_mat.albedo_texture = gtex
		_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(width, depth)
	mi.mesh = pm
	mi.material_override = _shadow_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 0.0008
	parent.add_child(mi)
	return mi


func _window() -> void:
	if ResourceLoader.exists(COURTYARD_SHADER_PATH):
		sky.shader = load(COURTYARD_SHADER_PATH) as Shader
	if ResourceLoader.exists(RAIN_WINDOW_SHADER_PATH):
		pane.shader = load(RAIN_WINDOW_SHADER_PATH) as Shader
	for mat in [sky, pane]:
		var surface := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(4.2, 1.22)
		surface.mesh = quad
		surface.material_override = mat
		surface.position = Vector3(0.0, 0.68, -0.932 if mat == sky else -0.924)
		surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(surface)
	for x in [-1.62, -0.81, 0.08, 0.94, 1.76]:
		M._add_box(self, Vector3(0.043, 1.48, 0.07), Vector3(x, 0.64, -0.891), blue)
		M._add_box(self, Vector3(0.008, 1.48, 0.01), Vector3(x + 0.017, 0.64, -0.851), brass)
	M._add_box(self, Vector3(4.15, 0.042, 0.10), Vector3(0.0, 0.70, -0.887), blue)
	M._add_box(self, Vector3(4.15, 0.105, 0.15), Vector3(0.0, 0.052, -0.871), dark)
	M._add_box(self, Vector3(4.15, 0.026, 0.20), Vector3(0.0, 0.112, -0.864), blue)
	M._add_box(self, Vector3(4.15, 0.005, 0.01), Vector3(0.0, 0.105, -0.763), brass)


func _lamp() -> void:
	var base := Node3D.new()
	base.name = "DeskLamp"
	base.position = Vector3(-1.20, 0.0, -0.56)
	add_child(base)
	lamp_node = base

	var glow := OmniLight3D.new()
	glow.name = "LampBulbLight"
	glow.light_color = Color("FFB978")
	glow.omni_range = 0.78
	glow.light_energy = 0.42
	lamp_bulb_light = glow

	var glb := _try_make_glb("lamp", Vector3(0.24, 0.56, 0.36))
	if glb != null:
		glb.rotation_degrees = Vector3(0.0, -115.0, 0.0)
		base.add_child(glb)
		_add_local_shadow(base, 0.24, 0.24, 0.28)
		var socket := glb.find_child("Socket_Bulb", true, false) as Node3D
		if socket != null:
			glow.position = Vector3(0.0, -0.04, 0.0)
			socket.add_child(glow)
		else:
			glow.position = Vector3(0.18, 0.44, 0.08)
			base.add_child(glow)
		return

	var porcelain := M.make_material(Color("26707A"), 0.24, 0.28, Color("245764"), 0.10)
	var lit := M.make_material(Color("FFDF88"), 0.70, 0.0, Color("FFBA51"), 2.3)
	M._add_cyl(base, 0.144, 0.17, 0.041, Vector3(0.0, 0.021, 0.0), blue)
	M._add_cyl(base, 0.093, 0.15, 0.024, Vector3(0.0, 0.052, 0.0), porcelain)
	M._add_torus(base, 0.146, 0.151, Vector3(0.0, 0.042, 0.0), brass)
	M._add_cyl(base, 0.015, 0.017, 0.071, Vector3(0.083, 0.069, 0.025), brass)
	M._add_cyl(base, 0.032, 0.054, 0.086, Vector3(0.0, 0.093, 0.0), brass)
	M._add_cyl(base, 0.016, 0.016, 0.49, Vector3(0.0, 0.34, 0.0), blue)
	M._add_sph(base, 0.034, Vector3(0.0, 0.57, 0.0), brass)
	M._add_cyl(base, 0.012, 0.012, 0.265, Vector3(0.122, 0.62, 0.0), brass, Vector3(0.0, 0.0, -68.0))
	var head := Node3D.new()
	base.add_child(head)
	head.position = Vector3(0.25, 0.605, 0.0)
	head.rotation_degrees = Vector3(-12.0, 0.0, 19.0)
	M._add_cyl(head, 0.042, 0.069, 0.082, Vector3(0.0, 0.063, 0.0), brass)
	M._add_cyl(head, 0.07, 0.183, 0.158, Vector3(0.0, -0.031, 0.0), porcelain)
	M._add_torus(head, 0.174, 0.188, Vector3(0.0, -0.11, 0.0), brass)
	M._add_cyl(head, 0.171, 0.169, 0.012, Vector3(0.0, -0.115, 0.0), lit)
	M._add_sph(head, 0.053, Vector3(0.0, -0.107, 0.0), lit)
	glow.position = Vector3(0.0, -0.18, 0.0)
	head.add_child(glow)


func _books() -> void:
	var holder := Node3D.new()
	holder.name = "BookStack"
	holder.position = Vector3(0.81, 0.0, -0.696)
	add_child(holder)
	books_node = holder

	var glb := _try_make_glb("book_stack", Vector3(0.42, 0.22, 0.26))
	if glb != null:
		glb.rotation_degrees = Vector3(0.0, 14.0, 0.0)
		holder.add_child(glb)
		_add_local_shadow(holder, 0.45, 0.29, 0.26)
		return

	var colors := ["AE503D", "367376", "B9864F"]
	for i in range(3):
		var book := Node3D.new()
		holder.add_child(book)
		book.position = Vector3(0.0, 0.032 + i * 0.061, 0.0)
		book.rotation.y = -0.08 + 0.16 * i
		var cover := M.make_material(Color(colors[i]), 0.75)
		M._add_box(book, Vector3(0.405, 0.043, 0.21), Vector3.ZERO, ivory)
		for sign_y in [-1, 1]:
			M._add_box(book, Vector3(0.418, 0.009, 0.23), Vector3(0.0, sign_y * 0.025, 0.0), cover)
		M._add_box(book, Vector3(0.418, 0.058, 0.014), Vector3(0.0, 0.0, 0.111), cover)
		for x in [-0.17, -0.154, 0.16]:
			M._add_box(book, Vector3(0.005, 0.055, 0.002), Vector3(x, 0.0, 0.119), brass)
		M._add_box(book, Vector3(0.15, 0.015, 0.002), Vector3(0.0, 0.0, 0.119), ivory)
	var ribbon := M.make_material(ArtPaletteTokens.CINNABAR, 0.80)
	M._add_box(holder, Vector3(0.035, 0.004, 0.115), Vector3(0.04, 0.126, 0.139), ribbon)


func _plant() -> void:
	var pot := Node3D.new()
	pot.name = "PottedPlant"
	pot.position = Vector3(1.22, 0.0, -0.49)
	add_child(pot)
	plant_node = pot

	var glb := _try_make_glb("potted_plant", Vector3(0.26, 0.34, 0.26))
	if glb != null:
		pot.add_child(glb)
		_add_local_shadow(pot, 0.26, 0.26, 0.26)
		var glb_sprout := glb.find_child("State_Sprout_New", true, false) as Node3D
		if glb_sprout != null:
			sprout = glb_sprout
		else:
			sprout = _build_fallback_sprout(pot, 0.14)
		return

	var clay := M.make_material(Color("CA6642"), 0.90)
	var soil := M.make_material(ArtPaletteTokens.WALNUT.darkened(0.22), 0.88)
	M._add_cyl(pot, 0.124, 0.086, 0.175, Vector3(0.0, 0.088, 0.0), clay)
	M._add_cyl(pot, 0.135, 0.13, 0.039, Vector3(0.0, 0.176, 0.0), ivory)
	M._add_cyl(pot, 0.121, 0.121, 0.009, Vector3(0.0, 0.197, 0.0), soil)
	for i in range(14):
		var leaf := Node3D.new()
		if i == 13:
			leaf.name = "State_Sprout_New"
		pot.add_child(leaf)
		leaf.position.y = 0.195
		leaf.rotation.y = 2.4 * i
		var hue := ["416F55", "83A653", "538551", "A7BC61"][i % 4] as String
		var green := M.make_material(Color(hue), 0.65, 0.0, Color(hue), 0.12)
		var h := 0.21 + 0.012 * i
		var angle := 0.54 - 0.03 * i
		var stalk := M._add_cyl(leaf, 0.0027, 0.004, h, Vector3(sin(angle), cos(angle), 0.0) * h * 0.5, green)
		stalk.rotation.z = -angle
		var blade := M._add_sph(leaf, 0.082, Vector3(sin(angle) * h + 0.047, cos(angle) * h, 0.0), green, Vector3(1.1, 0.17, 0.55))
		blade.rotation.z = -0.48 + i * 0.096
		blade.rotation.x = 0.55
		if i == 13:
			sprout = leaf


func _build_fallback_sprout(parent: Node3D, y_pos: float) -> Node3D:
	var sp := Node3D.new()
	sp.name = "State_Sprout_New"
	sp.position = Vector3(0.018, y_pos, 0.034)
	parent.add_child(sp)
	var green := M.make_material(Color("6E9E4B"), 0.58, 0.0)
	M._add_cyl(sp, 0.002, 0.0028, 0.03, Vector3(0.0, 0.015, 0.0), green)
	for sgn in [-1.0, 1.0]:
		var lf := M._add_sph(sp, 0.011, Vector3(sgn * 0.012, 0.032, 0.0), green, Vector3(1.4, 0.24, 0.7))
		lf.rotation_degrees.z = -sgn * 28.0
	return sp


func _pencil() -> void:
	var pencil := Node3D.new()
	pencil.name = "DeskPencil"
	add_child(pencil)
	pencil.position = Vector3(0.42, 0.036, 0.56)
	pencil.rotation_degrees = Vector3(0.0, -4.0, 90.0)
	var body_mat := M.make_material(Color("D46B3E"), 0.52)
	var lead_mat := M.make_material(ArtPaletteTokens.WALNUT.darkened(0.35), 0.42)
	var eraser_mat := M.make_material(Color("E29578"), 0.72)
	M._add_cyl(pencil, 0.014, 0.014, 0.54, Vector3.ZERO, body_mat, Vector3.ZERO, 6)
	M._add_cyl(pencil, 0.002, 0.014, 0.05, Vector3(0.0, 0.294, 0.0), ivory, Vector3.ZERO, 6)
	M._add_cyl(pencil, 0.0006, 0.005, 0.016, Vector3(0.0, 0.313, 0.0), lead_mat)
	M._add_cyl(pencil, 0.015, 0.015, 0.049, Vector3(0.0, -0.25, 0.0), brass)
	M._add_cyl(pencil, 0.014, 0.014, 0.031, Vector3(0.0, -0.29, 0.0), eraser_mat)
	for dy in [-0.036, 0.11]:
		M._add_cyl(pencil, 0.0145, 0.0145, 0.004, Vector3(0.0, dy, 0.0), brass)


func _cup() -> void:
	var cup := Node3D.new()
	cup.name = "WarmMug"
	cup.position = Vector3(-1.204, 0.0, 0.038)
	add_child(cup)
	cup_node = cup

	var glb := _try_make_glb("mug_warm", Vector3(0.24, 0.12, 0.18))
	if glb != null:
		cup.add_child(glb)
		_add_local_shadow(cup, 0.24, 0.20, 0.26)
		return

	M._add_cyl(cup, 0.145, 0.147, 0.012, Vector3(0.0, 0.007, 0.0), dark)
	M._add_cyl(cup, 0.11, 0.093, 0.16, Vector3(0.0, 0.09, 0.0), ivory)
	M._add_torus(cup, 0.103, 0.113, Vector3(0.0, 0.17, 0.0), blue)
	M._add_cyl(cup, 0.102, 0.102, 0.003, Vector3(0.0, 0.171, 0.0), M.make_material(Color("573325"), 0.16))
	M._add_torus(cup, 0.044, 0.059, Vector3(-0.11, 0.09, 0.0), ivory, Vector3(90.0, 0.0, 0.0))
	for y in [0.047, 0.056]:
		M._add_cyl(cup, 0.099, 0.099, 0.004, Vector3(0.0, y, 0.0), blue)


## Independently drives sprout growth and State_Sprout_New visibility from calendar progress & care.
func set_sprout_growth(calendar_day: int, cared: bool = true) -> void:
	sprout_calendar_day = calendar_day
	sprout_cared = cared
	if sprout == null or not is_instance_valid(sprout):
		return
	var active: bool = cared and calendar_day >= 1
	sprout.visible = active
	if plant_node != null and is_instance_valid(plant_node):
		var sprout_state := plant_node.find_child("State_Sprout_New", true, false) as Node3D
		if sprout_state != null:
			sprout_state.visible = active
	if not active:
		sprout.scale = Vector3.ONE * 0.15
		return
	var progress := clampf(float(calendar_day - 1) / 24.0, 0.0, 1.0)
	var growth_scale := lerpf(0.25, 1.20, progress)
	sprout.scale = Vector3.ONE * growth_scale


## 5-phase atmosphere driver ("night", "lamp", "overcast", "dusk", "morning").
func set_atmosphere(phase: String, duration: float = 0.0) -> void:
	current_phase = phase
	var phase_idx: int = int(PHASE_INDEX.get(phase, 2))
	var day: float = (
		ArtPaletteTokens.courtyard_day(phase)
		if ArtPaletteTokens.PHASES.has(phase)
		else float(PHASE_DAY_FALLBACK.get(phase, 0.38))
	)
	var tokens: Dictionary = (
		ArtPaletteTokens.phase(phase)
		if ArtPaletteTokens.PHASES.has(phase)
		else ArtPaletteTokens.phase("overcast")
	)
	var target_rain: float = float(tokens.get("rain_amount", 0.0))
	var target_fog: float = float(tokens.get("fog_amount", 0.15))
	var target_warmth: float = float(PHASE_WARMTH.get(phase, 0.50))
	var target_bulb_col: Color = tokens.get("lamp_color", Color("FFB978")) as Color
	var target_bulb_e: float = float(PHASE_BULB_ENERGY.get(phase, 0.32))

	sky.set_shader_parameter("light_phase", phase_idx)
	pane.set_shader_parameter("light_phase", phase_idx)

	if _light != null and _light.is_valid():
		_light.kill()
	_light = null
	_atmosphere_driven_rain = false

	if duration <= 0.001 or not is_inside_tree():
		_atmosphere_driven_rain = true
		daylight = day
		rain_amount = target_rain
		fog_amount = target_fog
		window_warmth = target_warmth
		if lamp_bulb_light != null and is_instance_valid(lamp_bulb_light):
			lamp_bulb_light.light_color = target_bulb_col
			lamp_bulb_light.light_energy = target_bulb_e
		_atmosphere_driven_rain = false
		return

	_atmosphere_driven_rain = true
	_light = create_tween().set_parallel()
	_light.tween_property(self, "daylight", day, duration)
	_light.tween_property(self, "rain_amount", target_rain, duration)
	_light.tween_property(self, "fog_amount", target_fog, duration)
	_light.tween_property(self, "window_warmth", target_warmth, duration)
	if lamp_bulb_light != null and is_instance_valid(lamp_bulb_light):
		_light.tween_property(lamp_bulb_light, "light_color", target_bulb_col, duration)
		_light.tween_property(lamp_bulb_light, "light_energy", target_bulb_e, duration)
	_light.finished.connect(func() -> void: _atmosphere_driven_rain = false)


## Legacy alias kept 100% compatible with desk_world.gd, main.gd, and rehearse.gd.
func light(phase: String, duration: float = 0.0) -> void:
	set_atmosphere(phase, duration)
