extends RefCounted

# v5 标准 .glb 槽位加载器（Pivot 包裹 + desk 顶面贴 y=0）+ 精修多部件 PBR 兜底模型
static var _tex_cache: Dictionary = {}

static func make(slot_name: String, target_size: Vector3) -> Node3D:
	var path := "res://assets/models/%s.glb" % slot_name
	if ResourceLoader.exists(path):
		var packed := load(path) as PackedScene
		if packed != null:
			var inst := packed.instantiate() as Node3D
			if inst != null:
				var aabb := _merged_aabb(inst, Transform3D.IDENTITY)
				if aabb.size.x > 0.0001 and aabb.size.y > 0.0001 and aabb.size.z > 0.0001:
					var f: float = minf(target_size.x / aabb.size.x, minf(target_size.y / aabb.size.y, target_size.z / aabb.size.z))
					var root := Node3D.new()
					root.name = slot_name + "_slot"
					var pivot := Node3D.new()
					pivot.name = "ModelPivot"
					root.add_child(pivot)
					pivot.add_child(inst)
					pivot.scale = Vector3.ONE * f
					var c: Vector3 = aabb.get_center()
					var anchor_y: float = aabb.end.y if slot_name == "desk" else aabb.position.y
					pivot.position = -Vector3(c.x, anchor_y, c.z) * f
					return root
				inst.free()
	return _build_fallback(slot_name, target_size)

static func _merged_aabb(node: Node, parent_xform: Transform3D) -> AABB:
	var xform := parent_xform
	if node is Node3D:
		xform = parent_xform * (node as Node3D).transform
	var has_any := false
	var acc := AABB()
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			acc = xform * mi.get_aabb()
			has_any = true
	for ch in node.get_children():
		var ca := _merged_aabb(ch, xform)
		if ca.size.length_squared() > 0.0000001:
			if has_any:
				acc = acc.merge(ca)
			else:
				acc = ca
				has_any = true
	return acc

static func make_material(albedo: Color, roughness: float = 0.55, metallic: float = 0.0, emission: Color = Color.BLACK, emission_energy: float = 0.0, tex: Texture2D = null, double_sided: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = roughness
	m.metallic = metallic
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	if tex != null:
		m.albedo_texture = tex
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func make_wood_texture(base_col: Color, grain_col: Color, seed_val: int = 42) -> ImageTexture:
	var key := "wood_%s_%s_%d" % [base_col.to_html(), grain_col.to_html(), seed_val]
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for y in range(256):
		var band := sin(float(y) * 0.14) * 0.5 + 0.5
		var fine := sin(float(y) * 0.78 + sin(float(y) * 0.06) * 4.5) * 0.5 + 0.5
		for x in range(256):
			var wave := sin(float(x) * 0.025 + float(y) * 0.06) * 0.5 + 0.5
			var n := (rng.randf() - 0.5) * 0.07
			var t := clampf(band * 0.40 + fine * 0.36 + wave * 0.24 + n, 0.0, 1.0)
			img.set_pixel(x, y, base_col.lerp(grain_col, t))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex

static func make_paper_texture(bg_col: Color, speckle: float = 0.04) -> ImageTexture:
	var key := "paper_%s_%.2f" % [bg_col.to_html(), speckle]
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 202612
	for y in range(128):
		for x in range(128):
			var v := (rng.randf() - 0.5) * speckle
			img.set_pixel(x, y, Color(clampf(bg_col.r + v, 0.0, 1.0), clampf(bg_col.g + v, 0.0, 1.0), clampf(bg_col.b + v * 0.9, 0.0, 1.0), 1.0))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex

static func make_leather_texture(base_col: Color) -> ImageTexture:
	var key := "leather_%s" % base_col.to_html()
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 773
	for y in range(128):
		for x in range(128):
			var v := (rng.randf() - 0.5) * 0.055
			var border_stitch := (y == 5 or y == 122 or x == 5 or x == 122) and (((x + y) / 4) % 2 == 0)
			if border_stitch:
				img.set_pixel(x, y, base_col.lightened(0.32))
			else:
				img.set_pixel(x, y, Color(clampf(base_col.r + v, 0, 1), clampf(base_col.g + v, 0, 1), clampf(base_col.b + v, 0, 1), 1.0))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex

static func make_contact_shadow(width: float, depth: float, alpha: float = 0.28) -> MeshInstance3D:
	var key := "shadow_blob"
	var tex: ImageTexture
	if _tex_cache.has(key):
		tex = _tex_cache[key] as ImageTexture
	else:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in range(64):
			for x in range(64):
				var dx := (float(x) + 0.5) / 32.0 - 1.0
				var dy := (float(y) + 0.5) / 32.0 - 1.0
				var d := sqrt(dx * dx + dy * dy)
				var a := clampf(1.0 - d, 0.0, 1.0)
				a = a * a
				img.set_pixel(x, y, Color(0.04, 0.025, 0.015, a))
		tex = ImageTexture.create_from_image(img)
		_tex_cache[key] = tex
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(width, depth)
	mi.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 1.0, 1.0, alpha)
	mat.albedo_texture = tex
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 0.0008
	return mi

static func _add_box(p: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, node_name: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if node_name != "":
		mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	p.add_child(mi)
	return mi

static func _add_cyl(p: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, segs: int = 28) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	p.add_child(mi)
	return mi

static func _add_sph(p: Node3D, r: float, pos: Vector3, mat: Material, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	p.add_child(mi)
	return mi

static func _add_torus(p: Node3D, inner_r: float, outer_r: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, node_name: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if node_name != "":
		mi.name = node_name
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 32
	tm.ring_segments = 16
	mi.mesh = tm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	p.add_child(mi)
	return mi

static func _build_fallback(slot_name: String, sz: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = slot_name + "_fallback"
	match slot_name:
		"desk":
			var wood_tex := make_wood_texture(Color("5A3F2E"), Color("3A261C"), 17)
			var top_mat := make_material(Color.WHITE, 0.48, 0.04, Color.BLACK, 0.0, wood_tex)
			var trim_mat := make_material(Color("2D1E16"), 0.55, 0.10)
			var brass := make_material(Color("C49A58"), 0.30, 0.80)
			_add_box(root, Vector3(sz.x, sz.y, sz.z), Vector3(0.0, -sz.y * 0.5, 0.0), top_mat)
			_add_box(root, Vector3(sz.x + 0.008, 0.014, sz.z + 0.008), Vector3(0.0, -sz.y + 0.007, 0.0), trim_mat)
			_add_box(root, Vector3(sz.x - 0.04, 0.007, 0.006), Vector3(0.0, -sz.y * 0.46, sz.z * 0.5 + 0.005), brass)
			for lx in [-sz.x * 0.44, sz.x * 0.44]:
				for lz in [-sz.z * 0.38, sz.z * 0.38]:
					_add_box(root, Vector3(0.056, 0.65, 0.056), Vector3(lx, -sz.y - 0.325, lz), trim_mat)

		"lamp":
			var iron := make_material(Color("272629"), 0.40, 0.78)
			var brass := make_material(Color("CFA25E"), 0.26, 0.86)
			var shade := make_material(Color("B99E78"), 0.64, 0.04, Color("D9A55A"), 0.14, null, true)
			var bulb := make_material(Color("FFF1CE"), 0.20, 0.0, Color("FFCA70"), 2.2)
			_add_cyl(root, 0.095, 0.115, 0.022, Vector3(0.0, 0.011, 0.0), iron)
			_add_torus(root, 0.088, 0.096, Vector3(0.0, 0.022, 0.0), brass)
			_add_cyl(root, 0.017, 0.024, 0.036, Vector3(0.0, 0.034, 0.0), brass)
			_add_cyl(root, 0.009, 0.009, 0.34, Vector3(0.02, 0.19, 0.03), iron, Vector3(8.0, 0.0, -10.0))
			_add_sph(root, 0.018, Vector3(0.05, 0.35, 0.06), brass)
			_add_cyl(root, 0.008, 0.008, 0.30, Vector3(0.14, 0.45, 0.12), iron, Vector3(24.0, 0.0, -48.0))
			_add_sph(root, 0.016, Vector3(0.24, 0.54, 0.16), brass)
			var head := Node3D.new()
			head.position = Vector3(0.26, 0.52, 0.17)
			head.rotation_degrees = Vector3(24.0, 12.0, -32.0)
			root.add_child(head)
			_add_cyl(head, 0.040, 0.118, 0.125, Vector3(0.0, -0.02, 0.0), shade)
			_add_torus(head, 0.112, 0.120, Vector3(0.0, -0.08, 0.0), brass)
			_add_sph(head, 0.034, Vector3(0.0, -0.055, 0.0), bulb)

		"cursor_red":
			# Unnamed living red cursor prop with clean brass/gold growth rings (Lv.2+)
			var body_pivot := Node3D.new()
			body_pivot.name = "BodyPivot"
			root.add_child(body_pivot)
			var red_glow := make_material(Color("DC4233"), 0.24, 0.14, Color("E84836"), 0.72)
			var core := make_material(Color("FFB099"), 0.18, 0.0, Color("FF7B61"), 0.95)
			var gold_ring_mat := make_material(Color("F2BE54"), 0.24, 0.86, Color("F0AC3E"), 0.82)
			_add_box(body_pivot, Vector3(sz.x * 0.48, sz.y - 0.026, sz.z * 0.84), Vector3(0.0, sz.y * 0.5, 0.0), red_glow)
			_add_box(body_pivot, Vector3(sz.x * 0.20, sz.y - 0.036, sz.z * 0.96), Vector3(0.0, sz.y * 0.5, 0.002), core)
			_add_box(body_pivot, Vector3(sz.x * 1.18, 0.017, sz.z), Vector3(0.0, sz.y - 0.0085, 0.0), red_glow)
			_add_box(body_pivot, Vector3(sz.x * 1.18, 0.017, sz.z), Vector3(0.0, 0.0085, 0.0), red_glow)
			# Growth halos (toggled Lv.2/3/4 — pure sculptural form, zero cheesy names!)
			var r1 := _add_torus(body_pivot, 0.030, 0.037, Vector3(0.0, 0.006, 0.0), gold_ring_mat, Vector3.ZERO, "Halo1")
			r1.visible = false
			var r2 := _add_torus(body_pivot, 0.044, 0.049, Vector3(0.0, sz.y * 0.45, 0.0), gold_ring_mat, Vector3(18.0, 0.0, -16.0), "Halo2")
			r2.visible = false

		"sentence_rail":
			var walnut_tex := make_wood_texture(Color("4C3425"), Color("2A1C13"), 5)
			var walnut := make_material(Color.WHITE, 0.46, 0.06, Color.BLACK, 0.0, walnut_tex)
			var felt := make_material(Color("241A15"), 0.94, 0.0)
			var brass := make_material(Color("CA9E58"), 0.26, 0.86)
			_add_box(root, Vector3(sz.x, sz.y * 0.56, sz.z), Vector3(0.0, sz.y * 0.28, 0.0), walnut)
			_add_box(root, Vector3(sz.x - 0.03, 0.009, sz.z * 0.62), Vector3(0.0, sz.y * 0.58, 0.0), felt)
			_add_box(root, Vector3(sz.x + 0.016, 0.015, 0.016), Vector3(0.0, sz.y * 0.68, sz.z * 0.44), brass)
			_add_box(root, Vector3(sz.x + 0.016, 0.024, 0.018), Vector3(0.0, sz.y * 0.75, -sz.z * 0.44), brass)
			# Brass end caps & decorative corner screws
			for ex in [-sz.x * 0.5, sz.x * 0.5]:
				_add_box(root, Vector3(0.028, sz.y * 1.0, sz.z + 0.012), Vector3(ex, sz.y * 0.5, 0.0), brass)
				for sz_off in [-sz.z * 0.34, sz.z * 0.34]:
					_add_cyl(root, 0.006, 0.006, 0.006, Vector3(ex, sz.y + 0.002, sz_off), make_material(Color("664C29"), 0.35, 0.85), Vector3.ZERO, 12)
			# Subtle embedded front love-meter LED track (actual bar scaled by DeskWorld!)
			_add_box(root, Vector3(sz.x - 0.14, 0.006, 0.006), Vector3(0.0, sz.y * 0.24, sz.z * 0.505), make_material(Color("1B1512"), 0.8, 0.1))

		"type_block":
			var oak_tex := make_wood_texture(Color("CEB086"), Color("A7855A"), 9)
			var oak := make_material(Color.WHITE, 0.48, 0.03, Color.BLACK, 0.0, oak_tex)
			var brass := make_material(Color("C49A58"), 0.30, 0.82)
			var back_wood := make_material(Color("8E6A42"), 0.56, 0.04)
			var face_paper := make_material(Color("E8DFCC"), 0.70, 0.0, Color.BLACK, 0.0, make_paper_texture(Color("E8DFCC"), 0.03))
			_add_box(root, Vector3(sz.x, sz.y, sz.z * 0.72), Vector3(0.0, sz.y * 0.5, 0.0), oak)
			_add_box(root, Vector3(sz.x + 0.006, 0.010, sz.z * 0.78), Vector3(0.0, 0.005, 0.0), brass)
			_add_box(root, Vector3(sz.x * 0.94, sz.y * 0.88, 0.006), Vector3(0.0, sz.y * 0.51, sz.z * 0.37), face_paper)
			_add_box(root, Vector3(sz.x * 0.84, sz.y * 0.52, sz.z * 0.36), Vector3(0.0, sz.y * 0.28, -sz.z * 0.45), back_wood, Vector3(22.0, 0.0, 0.0))

		"enter_key":
			var base_root := Node3D.new()
			base_root.name = "Base"
			root.add_child(base_root)
			var base_mat := make_material(Color("2E2A28"), 0.46, 0.42)
			var brass := make_material(Color("CA9E58"), 0.28, 0.84)
			_add_box(base_root, Vector3(sz.x, sz.y * 0.44, sz.z), Vector3(0.0, sz.y * 0.22, 0.0), base_mat)
			_add_box(base_root, Vector3(sz.x + 0.010, 0.011, sz.z + 0.010), Vector3(0.0, 0.006, 0.0), brass)
			for cx in [-sz.x * 0.44, sz.x * 0.44]:
				for cz in [-sz.z * 0.40, sz.z * 0.40]:
					_add_cyl(base_root, 0.005, 0.005, 0.008, Vector3(cx, sz.y * 0.44, cz), brass, Vector3.ZERO, 10)

			var cap_root := Node3D.new()
			cap_root.name = "Cap"
			cap_root.position = Vector3(0.0, sz.y * 0.44, 0.0)
			root.add_child(cap_root)
			var cap_skirt := make_material(Color("C84635"), 0.36, 0.06, Color("E84836"), 0.35)
			var cap_top := make_material(Color("E8614B"), 0.32, 0.05, Color("FF5C42"), 0.55)
			var arrow_mat := make_material(Color("FFF5E8"), 0.25, 0.0, Color("FFE6C4"), 0.9)
			# Multi-tier chamfered mechanical keycap!
			_add_box(cap_root, Vector3(sz.x * 0.86, sz.y * 0.32, sz.z * 0.80), Vector3(0.0, sz.y * 0.16, 0.0), cap_skirt)
			_add_box(cap_root, Vector3(sz.x * 0.74, sz.y * 0.26, sz.z * 0.68), Vector3(0.0, sz.y * 0.42, 0.0), cap_top)
			var ty := sz.y * 0.56
			_add_box(cap_root, Vector3(sz.x * 0.30, 0.006, 0.013), Vector3(0.0, ty, 0.015), arrow_mat)
			_add_box(cap_root, Vector3(0.013, 0.006, sz.z * 0.22), Vector3(sz.x * 0.14, ty, -0.002), arrow_mat)
			_add_box(cap_root, Vector3(0.026, 0.006, 0.011), Vector3(-sz.x * 0.13, ty, 0.005), arrow_mat, Vector3(0.0, 32.0, 0.0))
			_add_box(cap_root, Vector3(0.026, 0.006, 0.011), Vector3(-sz.x * 0.13, ty, 0.025), arrow_mat, Vector3(0.0, -32.0, 0.0))

		"printer":
			var body_mat := make_material(Color("C7BBA6"), 0.60, 0.06)
			var trim := make_material(Color("8A7D6B"), 0.52, 0.16)
			var dark := make_material(Color("211D1B"), 0.62, 0.25)
			var led := make_material(Color("4ECB8D"), 0.22, 0.0, Color("52E29A"), 1.6)
			var brass := make_material(Color("C29855"), 0.28, 0.85)
			_add_box(root, Vector3(sz.x, sz.y * 0.76, sz.z), Vector3(0.0, sz.y * 0.38, 0.0), body_mat)
			_add_box(root, Vector3(sz.x + 0.008, 0.014, sz.z + 0.008), Vector3(0.0, 0.007, 0.0), trim)
			_add_box(root, Vector3(sz.x * 0.90, sz.y * 0.24, sz.z * 0.72), Vector3(0.0, sz.y * 0.86, -0.01), body_mat)
			_add_cyl(root, 0.015, 0.015, sz.x * 0.72, Vector3(0.0, sz.y * 0.96, 0.022), dark, Vector3(0.0, 0.0, 90.0))
			_add_box(root, Vector3(sz.x * 0.66, 0.012, 0.018), Vector3(0.0, sz.y * 0.99, 0.012), dark)
			_add_box(root, Vector3(sz.x * 0.72, 0.014, 0.010), Vector3(0.0, sz.y * 0.52, sz.z * 0.50), dark)
			_add_sph(root, 0.007, Vector3(sz.x * 0.34, sz.y * 0.52, sz.z * 0.51), led)
			_add_cyl(root, 0.018, 0.018, 0.024, Vector3(-sz.x * 0.52, sz.y * 0.46, 0.02), brass, Vector3(0.0, 0.0, 90.0))

		"stamp":
			var wood_mat := make_material(Color("875636"), 0.44, 0.05)
			var brass := make_material(Color("CFA25E"), 0.26, 0.86)
			var rubber := make_material(Color("C23D2E"), 0.70, 0.0)
			_add_cyl(root, sz.x * 0.48, sz.x * 0.48, 0.018, Vector3(0.0, 0.009, 0.0), rubber)
			_add_cyl(root, sz.x * 0.42, sz.x * 0.47, 0.016, Vector3(0.0, 0.026, 0.0), brass)
			_add_cyl(root, sz.x * 0.21, sz.x * 0.32, sz.y * 0.48, Vector3(0.0, 0.034 + sz.y * 0.24, 0.0), wood_mat)
			_add_sph(root, sz.x * 0.30, Vector3(0.0, 0.034 + sz.y * 0.52, 0.0), wood_mat)

		"noodle_bowl":
			var ceramic := make_material(Color("EAE3D5"), 0.28, 0.04)
			var rim := make_material(Color("C85C42"), 0.34, 0.02)
			var soup := make_material(Color("D3934B"), 0.20, 0.06)
			var egg_w := make_material(Color("F7F1E6"), 0.42, 0.0)
			var yolk := make_material(Color("F09D28"), 0.26, 0.0)
			var bamboo := make_material(Color("C49E66"), 0.54, 0.0)
			_add_cyl(root, sz.x * 0.48, sz.x * 0.28, sz.y * 0.78, Vector3(0.0, sz.y * 0.39, 0.0), ceramic)
			_add_torus(root, sz.x * 0.45, sz.x * 0.49, Vector3(0.0, sz.y * 0.77, 0.0), rim)
			_add_cyl(root, sz.x * 0.44, sz.x * 0.44, 0.008, Vector3(0.0, sz.y * 0.68, 0.0), soup)
			for ex in [-0.028, 0.026]:
				_add_sph(root, 0.025, Vector3(ex, sz.y * 0.74, -0.005 if ex < 0 else 0.014), egg_w, Vector3(1.15, 0.32, 0.95))
				_add_sph(root, 0.012, Vector3(ex, sz.y * 0.77, -0.005 if ex < 0 else 0.014), yolk, Vector3(1.0, 0.55, 1.0))
			for cz in [-0.011, 0.011]:
				_add_cyl(root, 0.003, 0.004, sz.x * 1.15, Vector3(0.02, sz.y * 0.84, cz), bamboo, Vector3(0.0, 12.0, 88.0))

		"cat_figurine":
			var fur := make_material(Color("EDE4D4"), 0.72, 0.0)
			var orange := make_material(Color("DD8A4B"), 0.68, 0.0)
			var dish := make_material(Color("92BDD0"), 0.24, 0.08)
			var water := make_material(Color("C4E5F2"), 0.12, 0.18)
			_add_sph(root, 0.038, Vector3(-0.015, 0.042, 0.0), fur, Vector3(0.95, 1.12, 0.9))
			_add_sph(root, 0.030, Vector3(-0.015, 0.095, 0.010), fur)
			_add_sph(root, 0.016, Vector3(-0.028, 0.106, 0.012), orange, Vector3(0.9, 0.8, 0.9))
			for ex in [-0.036, 0.006]:
				_add_cyl(root, 0.001, 0.011, 0.024, Vector3(ex, 0.128, 0.010), orange, Vector3(0.0, 0.0, -12.0 if ex < -0.015 else 12.0), 8)
			_add_cyl(root, 0.007, 0.008, 0.065, Vector3(-0.055, 0.038, -0.02), orange, Vector3(-28.0, 20.0, 35.0))
			_add_cyl(root, 0.032, 0.028, 0.014, Vector3(0.044, 0.007, 0.026), dish)
			_add_cyl(root, 0.027, 0.027, 0.003, Vector3(0.044, 0.013, 0.026), water)

		"strawberry_box":
			var box_mat := make_material(Color("CEAE82"), 0.68, 0.0)
			var berry := make_material(Color("D43830"), 0.34, 0.0)
			var leaf := make_material(Color("4D8B4C"), 0.62, 0.0)
			_add_box(root, Vector3(sz.x, sz.y * 0.56, sz.z), Vector3(0.0, sz.y * 0.28, 0.0), box_mat)
			for i in range(6):
				var bx: float = (-0.045 if (i % 3 == 0) else (0.0 if i % 3 == 1 else 0.045))
				var bz: float = (-0.024 if i < 3 else 0.024)
				_add_sph(root, 0.021, Vector3(bx, sz.y * 0.66, bz), berry, Vector3(0.95, 1.15, 0.95))
				_add_cyl(root, 0.002, 0.011, 0.008, Vector3(bx, sz.y * 0.90, bz), leaf, Vector3.ZERO, 6)

		"mug_warm":
			var cup := make_material(Color("E8D7BE"), 0.32, 0.05)
			var tea := make_material(Color("B06E36"), 0.20, 0.05)
			_add_cyl(root, sz.x * 0.42, sz.x * 0.39, sz.y * 0.95, Vector3(0.0, sz.y * 0.475, 0.0), cup)
			_add_cyl(root, sz.x * 0.37, sz.x * 0.37, 0.006, Vector3(0.0, sz.y * 0.86, 0.0), tea)
			_add_torus(root, sz.x * 0.14, sz.x * 0.20, Vector3(sz.x * 0.40, sz.y * 0.50, 0.0), cup, Vector3(90.0, 0.0, 0.0))

		"paper_note":
			var paper := make_material(Color("E8DEC8"), 0.78, 0.0, Color.BLACK, 0.0, make_paper_texture(Color("E8DEC8"), 0.03), true)
			var tape := make_material(Color(0.86, 0.73, 0.46, 0.80), 0.58, 0.0)
			_add_box(root, Vector3(sz.x, maxf(0.006, sz.y), sz.z), Vector3(0.0, maxf(0.003, sz.y * 0.5), 0.0), paper)
			_add_box(root, Vector3(sz.x * 0.34, 0.002, 0.016), Vector3(0.0, maxf(0.007, sz.y + 0.001), -sz.z * 0.46), tape, Vector3(0.0, 5.0, 0.0))

		_:
			var fallback := make_material(Color("C4B094"), 0.55, 0.05)
			_add_box(root, sz, Vector3(0.0, sz.y * 0.5, 0.0), fallback)
	return root
