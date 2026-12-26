extends Node3D

const ModelSlots := preload("res://scripts/model_slots.gd")

const ARENA_HALF_X := 1.06
const ARENA_HALF_Z := 0.62

const CAMERA_PRESETS := {
	"TITLE": {"pos": Vector3(0.28, 0.88, 1.76), "target": Vector3(0.0, 0.12, 0.0), "fov": 40.0},
	"EDITOR": {"pos": Vector3(0.0, 1.78, 1.48), "target": Vector3(0.0, 0.02, 0.04), "fov": 40.0},
	"END": {"pos": Vector3(0.0, 0.72, 1.54), "target": Vector3(0.02, 0.18, -0.02), "fov": 38.0}
}

const SOUVENIR_SLOTS := [
	Vector3(-1.26, 0.0, 0.24),
	Vector3(-1.24, 0.0, -0.18),
	Vector3(-0.88, 0.0, -0.78),
	Vector3(0.76, 0.0, -0.78),
	Vector3(-0.42, 0.0, -0.78)
]

var cam: Camera3D
var sun_light: DirectionalLight3D
var lamp_spot: SpotLight3D
var cursor_light: OmniLight3D
var world_env: WorldEnvironment
var enter_key_root: Node3D
var printer_root: Node3D
var stamp_root: Node3D
var souvenirs_root: Node3D
var love_bar_fill: MeshInstance3D

var _env_res: Environment
var _cam_target_pos := Vector3(0.28, 0.88, 1.76)
var _cam_target_look := Vector3(0.0, 0.12, 0.0)
var _cam_target_fov := 40.0
var _cam_cur_look := Vector3(0.0, 0.12, 0.0)
var _parallax := Vector2.ZERO
var _shake_power := 0.0
var _lamp_base_energy := 1.05
var _lamp_boost := 0.0
var _light_tw: Tween
var _wall_mat: StandardMaterial3D

func _load_external_texture(path: String, fallback: ImageTexture) -> ImageTexture:
	var img := Image.new()
	if img.load(ProjectSettings.globalize_path(path)) == OK:
		return ImageTexture.create_from_image(img)
	return fallback

func _ready() -> void:
	_build_environment()
	_build_lights()
	_build_editor_desk()
	_build_atmosphere_props()
	_build_hero_anchors()
	_build_lamp_dust()
	set_camera_preset("TITLE", true)
	set_light_phase("night", 0.0)

func _build_environment() -> void:
	world_env = WorldEnvironment.new()
	_env_res = Environment.new()
	_env_res.background_mode = Environment.BG_COLOR
	_env_res.background_color = Color("1B1523")
	_env_res.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env_res.ambient_light_color = Color("A98FB4")
	_env_res.ambient_light_energy = 0.38
	_env_res.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env_res.tonemap_exposure = 0.88
	_env_res.ssao_enabled = true
	_env_res.ssao_radius = 0.34
	_env_res.ssao_intensity = 1.50
	_env_res.glow_enabled = true
	_env_res.glow_intensity = 0.20
	_env_res.glow_bloom = 0.015
	_env_res.glow_hdr_threshold = 1.52
	world_env.environment = _env_res
	add_child(world_env)

	cam = Camera3D.new()
	cam.fov = 40.0
	cam.near = 0.05
	cam.far = 30.0
	cam.current = true
	add_child(cam)

func _build_lights() -> void:
	sun_light = DirectionalLight3D.new()
	sun_light.rotation_degrees = Vector3(-54.0, 26.0, 0.0)
	sun_light.light_color = Color("B7A4D0")
	sun_light.light_energy = 0.34
	sun_light.shadow_enabled = true
	sun_light.shadow_bias = 0.05
	sun_light.shadow_normal_bias = 1.1
	sun_light.shadow_blur = 2.8
	sun_light.directional_shadow_max_distance = 6.5
	add_child(sun_light)

	lamp_spot = SpotLight3D.new()
	lamp_spot.position = Vector3(-0.88, 0.92, -0.35)
	lamp_spot.look_at_from_position(lamp_spot.position, Vector3(0.0, 0.0, 0.04), Vector3.UP)
	lamp_spot.light_color = Color("FFB978")
	lamp_spot.light_energy = 1.05
	lamp_spot.spot_range = 4.2
	lamp_spot.spot_angle = 64.0
	lamp_spot.spot_attenuation = 0.72
	lamp_spot.shadow_enabled = true
	lamp_spot.shadow_bias = 0.05
	lamp_spot.shadow_normal_bias = 0.9
	lamp_spot.shadow_blur = 1.8
	add_child(lamp_spot)

	cursor_light = OmniLight3D.new()
	cursor_light.light_color = Color("FF644A")
	cursor_light.light_energy = 0.34
	cursor_light.omni_range = 0.52
	cursor_light.omni_attenuation = 1.4
	cursor_light.shadow_enabled = false
	add_child(cursor_light)

func _build_editor_desk() -> void:
	var desk := ModelSlots.make("desk", Vector3(2.90, 0.07, 1.85))
	add_child(desk)

	var wall := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(5.4, 2.8)
	wall.mesh = pm
	_wall_mat = ModelSlots.make_material(Color("2A2033"), 0.96, 0.0, Color.BLACK, 0.0, ModelSlots.make_paper_texture(Color("FFFFFF"), 0.025))
	wall.material_override = _wall_mat
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.position = Vector3(0.0, 0.75, -0.96)
	wall.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	add_child(wall)

	# Warm stitched leather writing mat + cream stationery sheet in center
	var mat_pad := MeshInstance3D.new()
	var mpm := BoxMesh.new()
	mpm.size = Vector3(ARENA_HALF_X * 2.0 + 0.06, 0.006, ARENA_HALF_Z * 2.0 + 0.06)
	mat_pad.mesh = mpm
	mat_pad.material_override = ModelSlots.make_material(Color.WHITE, 0.80, 0.02, Color.BLACK, 0.0, ModelSlots.make_leather_texture(Color("3D2E25")))
	mat_pad.position = Vector3(0.0, 0.003, 0.0)
	add_child(mat_pad)

	var sheet := MeshInstance3D.new()
	var shm := BoxMesh.new()
	shm.size = Vector3(1.88, 0.003, 1.02)
	sheet.mesh = shm
	sheet.material_override = ModelSlots.make_material(Color("E7D5BE"), 0.92, 0.0, Color.BLACK, 0.0, ModelSlots.make_paper_texture(Color("E7D5BE"), 0.045))
	sheet.position = Vector3(0.0, 0.0075, 0.0)
	add_child(sheet)

	# A single coral margin makes the paper feel authored while leaving the puzzle area clear.
	var margin := MeshInstance3D.new()
	var margin_mesh := BoxMesh.new()
	margin_mesh.size = Vector3(0.006, 0.002, 0.88)
	margin.mesh = margin_mesh
	margin.material_override = ModelSlots.make_material(Color("D96A61"), 0.92, 0.0)
	margin.position = Vector3(-0.78, 0.010, 0.0)
	margin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(margin)

	# Subtle walnut & brass desk blotter frame
	var walnut_fallback := ModelSlots.make_wood_texture(Color("4A2F3B"), Color("251A24"), 7)
	var walnut_tex := _load_external_texture("res://assets/external/polyhaven/dark_wood_diff_1k.jpg", walnut_fallback)
	var walnut := ModelSlots.make_material(Color.WHITE, 0.45, 0.06, Color.BLACK, 0.0, walnut_tex)
	var brass := ModelSlots.make_material(Color("CFA35A"), 0.26, 0.84)
	var rail_h := 0.038
	var rail_t := 0.032
	var w_full := ARENA_HALF_X * 2.0 + rail_t * 2.0
	var d_full := ARENA_HALF_Z * 2.0 + rail_t * 2.0
	var rails := [
		[Vector3(w_full, rail_h, rail_t), Vector3(0.0, rail_h * 0.5, -ARENA_HALF_Z - rail_t * 0.5)],
		[Vector3(w_full, rail_h, rail_t), Vector3(0.0, rail_h * 0.5, ARENA_HALF_Z + rail_t * 0.5)],
		[Vector3(rail_t, rail_h, d_full), Vector3(-ARENA_HALF_X - rail_t * 0.5, rail_h * 0.5, 0.0)],
		[Vector3(rail_t, rail_h, d_full), Vector3(ARENA_HALF_X + rail_t * 0.5, rail_h * 0.5, 0.0)]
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
			cap.position = Vector3(sx * (ARENA_HALF_X + rail_t * 0.5), (rail_h + 0.006) * 0.5, sz * (ARENA_HALF_Z + rail_t * 0.5))
			add_child(cap)

	love_bar_fill = MeshInstance3D.new()
	var lbm := BoxMesh.new()
	lbm.size = Vector3(1.0, 0.007, 0.010)
	love_bar_fill.mesh = lbm
	love_bar_fill.material_override = ModelSlots.make_material(Color("F4C259"), 0.28, 0.35, Color("F29D42"), 0.82)
	love_bar_fill.position = Vector3(-ARENA_HALF_X + 0.22, rail_h + 0.004, ARENA_HALF_Z + rail_t * 0.5)
	love_bar_fill.scale = Vector3(0.45, 1.0, 1.0)
	add_child(love_bar_fill)

func _build_atmosphere_props() -> void:
	var lamp := ModelSlots.make("lamp", Vector3(0.44, 0.62, 0.44))
	lamp.position = Vector3(-1.26, 0.0, -0.64)
	lamp.rotation_degrees = Vector3(0.0, -24.0, 0.0)
	add_child(lamp)
	var ls := ModelSlots.make_contact_shadow(0.32, 0.32, 0.34)
	ls.position = Vector3(-1.26, 0.001, -0.64)
	add_child(ls)

	var shelf := MeshInstance3D.new()
	var shm := BoxMesh.new()
	shm.size = Vector3(1.50, 0.020, 0.09)
	shelf.mesh = shm
	shelf.material_override = ModelSlots.make_material(Color("5A4030"), 0.58, 0.04)
	shelf.position = Vector3(0.0, 0.46, -0.92)
	add_child(shelf)
	for i in range(2):
		var ph := Node3D.new()
		ph.position = Vector3(-0.42 + float(i) * 0.84, 0.54, -0.93)
		ph.rotation_degrees = Vector3(-8.0, 0.0, -5.0 if i == 0 else 6.0)
		add_child(ph)
		var card := MeshInstance3D.new()
		var cbm := BoxMesh.new()
		cbm.size = Vector3(0.13, 0.15, 0.006)
		card.mesh = cbm
		card.material_override = ModelSlots.make_material(Color("EBE2CF"), 0.72, 0.0)
		ph.add_child(card)
		var inner := MeshInstance3D.new()
		var ibm := BoxMesh.new()
		ibm.size = Vector3(0.105, 0.10, 0.007)
		inner.mesh = ibm
		inner.material_override = ModelSlots.make_material(Color.WHITE, 0.65, 0.0, Color.BLACK, 0.0, _make_polaroid_tex(i))
		inner.position = Vector3(0.0, 0.012, 0.002)
		ph.add_child(inner)

func _make_polaroid_tex(kind: int) -> ImageTexture:
	var img := Image.create(64, 60, false, Image.FORMAT_RGBA8)
	for y in range(60):
		var fy := float(y) / 60.0
		for x in range(64):
			var fx := float(x) / 64.0
			if kind == 0:
				var col := Color("F2B880").lerp(Color("B86E58"), clampf(fy * 1.25, 0.0, 1.0))
				if Vector2(fx - 0.64, fy - 0.34).length() < 0.14: col = Color("FFE6B0")
				if fy > 0.66 + sin(fx * 5.2 + 0.5) * 0.09: col = Color("4B352D")
				img.set_pixel(x, y, col)
			else:
				var col := Color("2C3F5E").lerp(Color("6B89A6"), clampf(fy * 0.9, 0.0, 1.0))
				var md := Vector2(fx - 0.32, fy - 0.28).length()
				var md2 := Vector2(fx - 0.37, fy - 0.25).length()
				if md < 0.13 and md2 > 0.10: col = Color("F9E5A8")
				if fy > 0.72: col = Color("342925")
				elif fx > 0.56 and fx < 0.80 and fy > 0.44 and fy < 0.72:
					col = Color("F2BD66") if (absf(fx - 0.68) > 0.015 and absf(fy - 0.58) > 0.015) else Color("4A3528")
				img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _build_lamp_dust() -> void:
	var dust := CPUParticles3D.new()
	dust.position = Vector3(-0.55, 0.34, -0.20)
	dust.amount = 26
	dust.lifetime = 8.0
	dust.preprocess = 3.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	dust.emission_sphere_radius = 0.36
	var qm := QuadMesh.new()
	qm.size = Vector2(0.013, 0.013)
	dust.mesh = qm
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
	dust.material_override = dmat
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.gravity = Vector3(0.002, 0.006, 0.0)
	dust.initial_velocity_min = 0.005
	dust.initial_velocity_max = 0.015
	dust.spread = 180.0
	add_child(dust)

func _build_hero_anchors() -> void:
	enter_key_root = Node3D.new()
	enter_key_root.position = Vector3(ARENA_HALF_X + 0.16, 0.0, 0.0)
	add_child(enter_key_root)
	var ek := ModelSlots.make("enter_key", Vector3(0.24, 0.105, 0.22))
	enter_key_root.add_child(ek)
	enter_key_root.add_child(ModelSlots.make_contact_shadow(0.30, 0.28, 0.34))

	printer_root = Node3D.new()
	printer_root.position = Vector3(1.20, 0.0, -0.68)
	printer_root.rotation_degrees = Vector3(0.0, -24.0, 0.0)
	add_child(printer_root)
	var pr := ModelSlots.make("printer", Vector3(0.26, 0.15, 0.19))
	printer_root.add_child(pr)
	printer_root.add_child(ModelSlots.make_contact_shadow(0.32, 0.25, 0.32))

	stamp_root = Node3D.new()
	stamp_root.position = Vector3(1.16, 0.0, 0.34)
	add_child(stamp_root)
	var st := ModelSlots.make("stamp", Vector3(0.10, 0.15, 0.10))
	stamp_root.add_child(st)
	stamp_root.add_child(ModelSlots.make_contact_shadow(0.14, 0.14, 0.30))

	souvenirs_root = Node3D.new()
	add_child(souvenirs_root)

func _process(delta: float) -> void:
	var k := clampf(delta * 4.8, 0.0, 1.0)
	var p_off := Vector3(_parallax.x * 0.018, _parallax.y * -0.012, 0.0)
	var sh_off := Vector3.ZERO
	if _shake_power > 0.0005:
		sh_off = Vector3(randf_range(-_shake_power, _shake_power), randf_range(-_shake_power, _shake_power), 0.0)
		_shake_power = lerpf(_shake_power, 0.0, clampf(delta * 14.0, 0.0, 1.0))
	else:
		_shake_power = 0.0
	cam.position = cam.position.lerp(_cam_target_pos + p_off, k) + sh_off
	_cam_cur_look = _cam_cur_look.lerp(_cam_target_look, k)
	cam.look_at(_cam_cur_look, Vector3.UP)
	cam.fov = lerpf(cam.fov, _cam_target_fov, k)
	lamp_spot.light_energy = _lamp_base_energy + _lamp_boost

func shake(power: float = 0.012) -> void:
	_shake_power = maxf(_shake_power, power)

func set_love_meter(frac: float) -> void:
	var f := clampf(frac, 0.05, 1.0)
	var full_w := ARENA_HALF_X * 1.90
	var w := full_w * f
	var tw := create_tween().set_parallel()
	tw.tween_property(love_bar_fill, "scale:x", w, 0.36).set_trans(Tween.TRANS_BACK)
	tw.tween_property(love_bar_fill, "position:x", -full_w * 0.5 + w * 0.5, 0.36).set_trans(Tween.TRANS_BACK)

func set_camera_preset(preset_name: String, instant: bool = false) -> void:
	if not CAMERA_PRESETS.has(preset_name):
		return
	var p: Dictionary = CAMERA_PRESETS[preset_name]
	_cam_target_pos = p["pos"] as Vector3
	_cam_target_look = p["target"] as Vector3
	_cam_target_fov = float(p["fov"])
	if instant:
		cam.position = _cam_target_pos
		_cam_cur_look = _cam_target_look
		cam.look_at(_cam_cur_look, Vector3.UP)
		cam.fov = _cam_target_fov

func set_parallax(offset_norm: Vector2) -> void:
	_parallax = offset_norm.clamp(Vector2(-1, -1), Vector2(1, 1))

func set_lamp_boost(extra: float) -> void:
	_lamp_boost = extra

func set_light_phase(phase: String, duration: float = 1.0) -> void:
	if _light_tw and _light_tw.is_valid():
		_light_tw.kill()
	var bg := Color("1B1523")
	var wall_col := Color("2A2033")
	var sun_col := Color("B7A4D0")
	var sun_e := 0.34
	var spot_col := Color("FFB978")
	var spot_e := 1.05
	var amb_col := Color("A98FB4")
	var amb_e := 0.38
	var cur_e := 0.34

	if phase == "lamp":
		bg = Color("231923")
		wall_col = Color("3A2934")
		sun_col = Color("B8C4DD")
		sun_e = 0.44
		spot_col = Color("FFBE6B")
		spot_e = 1.45
		amb_col = Color("C4A88F")
		amb_e = 0.44
		cur_e = 0.30
	elif phase == "morning":
		bg = Color("B5A590")
		wall_col = Color("A3937E")
		sun_col = Color("FFE0B0")
		sun_e = 0.72
		spot_col = Color("FFD28C")
		spot_e = 0.45
		amb_col = Color("B8C4D0")
		amb_e = 0.44
		cur_e = 0.22

	if duration <= 0.01:
		_env_res.background_color = bg
		_wall_mat.albedo_color = wall_col
		sun_light.light_color = sun_col
		sun_light.light_energy = sun_e
		lamp_spot.light_color = spot_col
		_lamp_base_energy = spot_e
		_env_res.ambient_light_color = amb_col
		_env_res.ambient_light_energy = amb_e
		cursor_light.light_energy = cur_e
		return

	_light_tw = create_tween().set_parallel()
	_light_tw.tween_property(_env_res, "background_color", bg, duration)
	_light_tw.tween_property(_wall_mat, "albedo_color", wall_col, duration)
	_light_tw.tween_property(sun_light, "light_color", sun_col, duration)
	_light_tw.tween_property(sun_light, "light_energy", sun_e, duration)
	_light_tw.tween_property(lamp_spot, "light_color", spot_col, duration)
	_light_tw.tween_property(self, "_lamp_base_energy", spot_e, duration)
	_light_tw.tween_property(_env_res, "ambient_light_color", amb_col, duration)
	_light_tw.tween_property(_env_res, "ambient_light_energy", amb_e, duration)
	_light_tw.tween_property(cursor_light, "light_energy", cur_e, duration)

func spawn_souvenir(model_slot: String, slot_idx: int, instant: bool = false) -> Node3D:
	var target_sz := Vector3(0.16, 0.12, 0.14)
	var base_y := 0.0
	if model_slot == "noodle_bowl": target_sz = Vector3(0.17, 0.09, 0.17)
	elif model_slot == "cat_figurine": target_sz = Vector3(0.15, 0.15, 0.15)
	elif model_slot == "strawberry_box": target_sz = Vector3(0.18, 0.08, 0.14)
	elif model_slot == "mug_warm": target_sz = Vector3(0.13, 0.12, 0.12)
	elif model_slot == "paper_note":
		target_sz = Vector3(0.17, 0.010, 0.12)
		base_y = 0.005
	var holder := Node3D.new()
	holder.position = SOUVENIR_SLOTS[slot_idx % SOUVENIR_SLOTS.size()]
	souvenirs_root.add_child(holder)
	var m := ModelSlots.make(model_slot, target_sz)
	m.position.y = base_y if instant else (base_y + 0.24)
	holder.add_child(m)
	var sh := ModelSlots.make_contact_shadow(target_sz.x * 1.3, target_sz.z * 1.3, 0.30)
	sh.position.y = base_y + 0.0008
	holder.add_child(sh)
	if not instant:
		var tw := m.create_tween()
		tw.tween_property(m, "position:y", base_y, 0.34).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	return holder

func clear_souvenirs() -> void:
	for c in souvenirs_root.get_children():
		souvenirs_root.remove_child(c)
		c.queue_free()

func get_camera() -> Camera3D:
	return cam

func get_enter_cap() -> Node3D:
	return enter_key_root.find_child("Cap", true, false) as Node3D
