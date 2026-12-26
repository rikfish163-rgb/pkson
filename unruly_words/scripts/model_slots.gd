extends RefCounted

# v8.0.6 标准 24 槽位 .glb 加载器（Pivot 包裹 + desk 顶面贴 Y=0 + State_* 多态切换 + Socket/Mesh 查询 + 零泄漏缓存清理 + 24 槽精修 PBR 兜底）

const ALL_SLOTS: Array[String] = [
	"desk", "cursor_red", "enter_key", "sentence_rail", "type_block", "printer",
	"stamp", "noodle_bowl", "cat_figurine", "strawberry_box", "paper_note", "mug_warm",
	"soul_journal", "phone_facedown", "alarm_clock", "takeout_bag", "lamp", "potted_plant",
	"book_stack", "ornate_mirror", "cardboard_box", "mini_fridge", "keepsake_shelf", "window_frame",
]

const DEFAULT_SLOT_SIZES: Dictionary = {
	"desk": Vector3(4.10, 0.07, 2.08),
	"cursor_red": Vector3(0.048, 0.16, 0.036),
	"enter_key": Vector3(0.24, 0.105, 0.22),
	"sentence_rail": Vector3(1.36, 0.05, 0.16),
	"type_block": Vector3(0.20, 0.095, 0.05),
	"printer": Vector3(0.26, 0.15, 0.19),
	"stamp": Vector3(0.11, 0.16, 0.11),
	"noodle_bowl": Vector3(0.18, 0.10, 0.18),
	"cat_figurine": Vector3(0.15, 0.15, 0.15),
	"strawberry_box": Vector3(0.18, 0.08, 0.14),
	"paper_note": Vector3(0.17, 0.012, 0.12),
	"mug_warm": Vector3(0.24, 0.12, 0.18),
	"soul_journal": Vector3(0.28, 0.04, 0.22),
	"phone_facedown": Vector3(0.08, 0.012, 0.16),
	"alarm_clock": Vector3(0.13, 0.14, 0.08),
	"takeout_bag": Vector3(0.22, 0.24, 0.16),
	"lamp": Vector3(0.24, 0.56, 0.36),
	"potted_plant": Vector3(0.26, 0.34, 0.26),
	"book_stack": Vector3(0.42, 0.22, 0.26),
	"ornate_mirror": Vector3(0.34, 0.48, 0.14),
	"cardboard_box": Vector3(0.46, 0.32, 0.36),
	"mini_fridge": Vector3(0.54, 0.88, 0.52),
	"keepsake_shelf": Vector3(0.78, 1.12, 0.28),
	"window_frame": Vector3(1.80, 1.38, 0.22),
}

static var _tex_cache: Dictionary = {}
static var _scene_cache: Dictionary = {}


static func get_default_size(slot_name: String) -> Vector3:
	return DEFAULT_SLOT_SIZES.get(slot_name, Vector3(0.18, 0.18, 0.18)) as Vector3


static func clear_caches() -> void:
	_tex_cache.clear()
	_scene_cache.clear()


static func _load_packed_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	if not ResourceLoader.exists(path):
		return null
	var res: Resource = load(path)
	var packed := res as PackedScene
	if packed != null:
		_scene_cache[path] = packed
	return packed


static func make(slot_name: String, target_size: Vector3 = Vector3.ZERO) -> Node3D:
	var eff_size: Vector3 = target_size
	if eff_size.x <= 0.0001 or eff_size.y <= 0.0001 or eff_size.z <= 0.0001:
		eff_size = get_default_size(slot_name)
	var path := "res://assets/models/%s.glb" % slot_name
	var packed := _load_packed_scene(path)
	if packed != null:
		var inst := packed.instantiate() as Node3D
		if inst != null:
			var aabb := _merged_aabb(inst, Transform3D.IDENTITY)
			if aabb.size.x > 0.0001 and aabb.size.y > 0.0001 and aabb.size.z > 0.0001:
				var f: float = minf(eff_size.x / aabb.size.x, minf(eff_size.y / aabb.size.y, eff_size.z / aabb.size.z))
				var root := Node3D.new()
				root.name = slot_name + "_slot"
				var holder: Node3D = root
				if slot_name == "cursor_red":
					var body_pivot := Node3D.new()
					body_pivot.name = "BodyPivot"
					root.add_child(body_pivot)
					holder = body_pivot
				var pivot := Node3D.new()
				pivot.name = "ModelPivot"
				holder.add_child(pivot)
				pivot.add_child(inst)
				pivot.scale = Vector3.ONE * f
				var c: Vector3 = aabb.get_center()
				var anchor_y: float = aabb.end.y if slot_name == "desk" else aabb.position.y
				pivot.position = -Vector3(c.x, anchor_y, c.z) * f
				set_variant(root, "default", false)
				return root
			inst.free()
	return _build_fallback(slot_name, eff_size)


static func _merged_aabb(node: Node, parent_xform: Transform3D = Transform3D.IDENTITY) -> AABB:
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


static func set_variant(node: Node, variant_id: String, animate: bool = true) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	var state_nodes: Array[Node3D] = []
	_collect_state_nodes(node, state_nodes)
	if state_nodes.is_empty():
		return false

	var vid := variant_id.strip_edges()
	var vlow := vid.to_lower()
	var active_names: Array[String] = []
	var matched := false

	if vid == "" or vlow == "default" or vlow == "neutral_idle":
		var default_candidates: Array[String] = ["State_default", "State_folded", "State_cold"]
		for cand in default_candidates:
			if _has_state_named(state_nodes, cand):
				active_names.append(cand)
				break
		matched = true
	elif vlow == "none" or vlow == "hidden" or vlow == "off":
		matched = true
	elif vlow in ["stage_1", "state_stage_1", "lv1", "lv_1"]:
		if _has_halo_states(state_nodes):
			matched = true
	elif vlow in ["stage_2", "stage_3", "state_stage_2", "state_stage_3", "lv2", "lv3", "lv_2", "lv_3"]:
		var h1 := _resolve_state_name(state_nodes, "State_Halo1")
		if h1 != "":
			active_names.append(h1)
			matched = true
	elif vlow in ["stage_4", "stage_5", "state_stage_4", "state_stage_5", "lv4", "lv5", "lv_4", "lv_5"]:
		var h1 := _resolve_state_name(state_nodes, "State_Halo1")
		var h2 := _resolve_state_name(state_nodes, "State_Halo2")
		if h1 != "":
			active_names.append(h1)
			matched = true
		if h2 != "":
			active_names.append(h2)
			matched = true
	else:
		var wanted := vid if vid.begins_with("State_") else ("State_" + vid)
		var resolved := _resolve_state_name(state_nodes, wanted)
		if resolved != "":
			active_names.append(resolved)
			matched = true

	if not matched:
		return false

	for sn in state_nodes:
		var base_scale: Vector3 = sn.scale
		if sn.has_meta("_ms_base_scale"):
			base_scale = sn.get_meta("_ms_base_scale") as Vector3
		else:
			sn.set_meta("_ms_base_scale", base_scale)

		if sn.has_meta("_ms_var_tw"):
			var wr := sn.get_meta("_ms_var_tw") as WeakRef
			if wr != null:
				var prev_tw := wr.get_ref() as Tween
				if prev_tw != null and prev_tw.is_valid():
					prev_tw.kill()
			sn.remove_meta("_ms_var_tw")

		var should_show := active_names.has(String(sn.name))
		var was_visible := sn.visible
		sn.visible = should_show
		if should_show and animate and sn.is_inside_tree() and not was_visible:
			sn.scale = base_scale * 0.86
			var tw := sn.create_tween()
			tw.tween_property(sn, "scale", base_scale, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			sn.set_meta("_ms_var_tw", weakref(tw))
		else:
			sn.scale = base_scale
	return true


static func _collect_state_nodes(cur: Node, out: Array[Node3D]) -> void:
	if cur is Node3D and String(cur.name).begins_with("State_"):
		out.append(cur as Node3D)
		return
	for ch in cur.get_children():
		_collect_state_nodes(ch, out)


static func _has_state_named(state_nodes: Array[Node3D], target: String) -> bool:
	for sn in state_nodes:
		if String(sn.name) == target:
			return true
	return false


static func _has_halo_states(state_nodes: Array[Node3D]) -> bool:
	for sn in state_nodes:
		var low := String(sn.name).to_lower()
		if low == "state_halo1" or low == "state_halo2":
			return true
	return false


static func _resolve_state_name(state_nodes: Array[Node3D], wanted: String) -> String:
	for sn in state_nodes:
		if String(sn.name) == wanted:
			return String(sn.name)
	var wlow := wanted.to_lower()
	for sn in state_nodes:
		if String(sn.name).to_lower() == wlow:
			return String(sn.name)
	return ""


static func find_socket(node: Node, socket_name: String) -> Node3D:
	if node == null or not is_instance_valid(node):
		return null
	var clean := socket_name.strip_edges()
	if clean == "":
		return null
	var candidates: Array[String] = []
	if clean.begins_with("Socket_"):
		candidates.append(clean)
		candidates.append(clean.substr(7))
	else:
		candidates.append("Socket_" + clean)
		candidates.append(clean)
	for cand in candidates:
		var hit := _find_node3d_recursive(node, cand, false)
		if hit != null:
			return hit
	for cand in candidates:
		var hit_ci := _find_node3d_recursive(node, cand, true)
		if hit_ci != null:
			return hit_ci
	return null


static func find_mesh(node: Node, mesh_name: String) -> MeshInstance3D:
	if node == null or not is_instance_valid(node):
		return null
	var clean := mesh_name.strip_edges()
	if clean == "":
		return null
	var candidates: Array[String] = []
	if clean.begins_with("Mesh_"):
		candidates.append(clean)
		candidates.append(clean.substr(5))
	else:
		candidates.append("Mesh_" + clean)
		candidates.append(clean)
	for cand in candidates:
		var hit := _find_mesh_recursive(node, cand, false)
		if hit != null:
			return hit
	for cand in candidates:
		var hit_ci := _find_mesh_recursive(node, cand, true)
		if hit_ci != null:
			return hit_ci
	return null


static func _find_node3d_recursive(cur: Node, target: String, case_insensitive: bool) -> Node3D:
	if cur is Node3D:
		var nm := String(cur.name)
		if (not case_insensitive and nm == target) or (case_insensitive and nm.to_lower() == target.to_lower()):
			return cur as Node3D
	for ch in cur.get_children():
		var res := _find_node3d_recursive(ch, target, case_insensitive)
		if res != null:
			return res
	return null


static func _find_mesh_recursive(cur: Node, target: String, case_insensitive: bool) -> MeshInstance3D:
	if cur is MeshInstance3D:
		var nm := String(cur.name)
		if (not case_insensitive and nm == target) or (case_insensitive and nm.to_lower() == target.to_lower()):
			return cur as MeshInstance3D
	for ch in cur.get_children():
		var res := _find_mesh_recursive(ch, target, case_insensitive)
		if res != null:
			return res
	return null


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


static func _add_cyl(p: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, segs: int = 28, node_name: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if node_name != "":
		mi.name = node_name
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


static func _add_sph(p: Node3D, r: float, pos: Vector3, mat: Material, scl: Vector3 = Vector3.ONE, node_name: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if node_name != "":
		mi.name = node_name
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


static func _add_socket(p: Node3D, socket_name: String, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> Node3D:
	var s := Node3D.new()
	s.name = socket_name
	s.position = pos
	s.rotation_degrees = rot_deg
	p.add_child(s)
	return s


static func _build_fallback(slot_name: String, sz: Vector3 = Vector3.ZERO) -> Node3D:
	var eff_sz: Vector3 = sz
	if eff_sz.x <= 0.0001 or eff_sz.y <= 0.0001 or eff_sz.z <= 0.0001:
		eff_sz = get_default_size(slot_name)
	var root := Node3D.new()
	root.name = slot_name + "_fallback"
	match slot_name:
		"desk":
			var wood_tex := make_wood_texture(Color("4E3828"), Color("352419"), 17)
			var top_mat := make_material(Color.WHITE, 0.50, 0.04, Color.BLACK, 0.0, wood_tex)
			var trim_mat := make_material(Color("2D1E16"), 0.55, 0.10)
			var brass := make_material(Color("C49A58"), 0.28, 0.80)
			_add_box(root, Vector3(eff_sz.x, eff_sz.y, eff_sz.z), Vector3(0.0, -eff_sz.y * 0.5, 0.0), top_mat, Vector3.ZERO, "desk_board")
			_add_box(root, Vector3(eff_sz.x + 0.008, 0.014, eff_sz.z + 0.008), Vector3(0.0, -eff_sz.y + 0.007, 0.0), trim_mat, Vector3.ZERO, "desk_brass_edge")
			_add_box(root, Vector3(eff_sz.x - 0.04, 0.007, 0.006), Vector3(0.0, -eff_sz.y * 0.46, eff_sz.z * 0.5 + 0.005), brass, Vector3.ZERO, "desk_brass_inlay")
			for lx in [-eff_sz.x * 0.44, eff_sz.x * 0.44]:
				for lz in [-eff_sz.z * 0.38, eff_sz.z * 0.38]:
					_add_box(root, Vector3(0.056, 0.65, 0.056), Vector3(lx, -eff_sz.y - 0.325, lz), trim_mat)

		"lamp":
			var iron := make_material(Color("272629"), 0.40, 0.78)
			var brass := make_material(Color("CFA25E"), 0.28, 0.86)
			var shade := make_material(Color("B99E78"), 0.64, 0.04, Color("FFB978"), 0.14, null, true)
			var bulb := make_material(Color("FFF1CE"), 0.20, 0.0, Color("FFB978"), 2.2)
			_add_cyl(root, 0.095, 0.115, 0.022, Vector3(0.0, 0.011, 0.0), iron)
			_add_torus(root, 0.088, 0.096, Vector3(0.0, 0.022, 0.0), brass)
			_add_cyl(root, 0.017, 0.024, 0.036, Vector3(0.0, 0.034, 0.0), brass)
			_add_cyl(root, 0.009, 0.009, 0.34, Vector3(0.02, 0.19, 0.03), iron, Vector3(8.0, 0.0, -10.0))
			_add_sph(root, 0.018, Vector3(0.05, 0.35, 0.06), brass)
			_add_cyl(root, 0.008, 0.008, 0.30, Vector3(0.14, 0.45, 0.12), iron, Vector3(24.0, 0.0, -48.0))
			_add_sph(root, 0.016, Vector3(0.24, 0.54, 0.16), brass)
			var head := Node3D.new()
			head.name = "LampHead"
			head.position = Vector3(0.26, 0.52, 0.17)
			head.rotation_degrees = Vector3(24.0, 12.0, -32.0)
			root.add_child(head)
			_add_cyl(head, 0.040, 0.118, 0.125, Vector3(0.0, -0.02, 0.0), shade)
			_add_torus(head, 0.112, 0.120, Vector3(0.0, -0.08, 0.0), brass)
			var bulb_mesh := _add_sph(head, 0.034, Vector3(0.0, -0.055, 0.0), bulb, Vector3.ONE, "Bulb")
			_add_socket(bulb_mesh, "Socket_Bulb", Vector3.ZERO)

		"cursor_red":
			var body_pivot := Node3D.new()
			body_pivot.name = "BodyPivot"
			root.add_child(body_pivot)
			var red_glow := make_material(Color("DC4233"), 0.24, 0.14, Color("E84836"), 0.72)
			var core := make_material(Color("FFB099"), 0.18, 0.0, Color("FF7B61"), 0.95)
			var gold_ring_mat := make_material(Color("F2BE54"), 0.28, 0.86, Color("F0AC3E"), 0.82)
			_add_box(body_pivot, Vector3(eff_sz.x * 0.48, maxf(0.02, eff_sz.y - 0.026), eff_sz.z * 0.84), Vector3(0.0, eff_sz.y * 0.5, 0.0), red_glow, Vector3.ZERO, "Stem")
			_add_box(body_pivot, Vector3(eff_sz.x * 0.20, maxf(0.02, eff_sz.y - 0.036), eff_sz.z * 0.96), Vector3(0.0, eff_sz.y * 0.5, 0.002), core)
			_add_box(body_pivot, Vector3(eff_sz.x * 1.18, 0.017, eff_sz.z), Vector3(0.0, eff_sz.y - 0.0085, 0.0), red_glow, Vector3.ZERO, "Cap_Top")
			_add_box(body_pivot, Vector3(eff_sz.x * 1.18, 0.017, eff_sz.z), Vector3(0.0, 0.0085, 0.0), red_glow, Vector3.ZERO, "Cap_Bottom")
			var r1 := _add_torus(body_pivot, 0.030, 0.037, Vector3(0.0, 0.006, 0.0), gold_ring_mat, Vector3.ZERO, "State_Halo1")
			r1.visible = false
			var r2 := _add_torus(body_pivot, 0.044, 0.049, Vector3(0.0, eff_sz.y * 0.45, 0.0), gold_ring_mat, Vector3(18.0, 0.0, -16.0), "State_Halo2")
			r2.visible = false

		"sentence_rail":
			var walnut_tex := make_wood_texture(Color("4E3828"), Color("2E1E14"), 5)
			var walnut := make_material(Color.WHITE, 0.50, 0.06, Color.BLACK, 0.0, walnut_tex)
			var felt := make_material(Color("241A15"), 0.90, 0.0)
			var brass := make_material(Color("CA9E58"), 0.28, 0.86)
			_add_box(root, Vector3(eff_sz.x, eff_sz.y * 0.56, eff_sz.z), Vector3(0.0, eff_sz.y * 0.28, 0.0), walnut, Vector3.ZERO, "Rail_Base")
			_add_box(root, Vector3(eff_sz.x - 0.03, 0.009, eff_sz.z * 0.62), Vector3(0.0, eff_sz.y * 0.58, 0.0), felt)
			_add_box(root, Vector3(eff_sz.x + 0.016, 0.015, 0.016), Vector3(0.0, eff_sz.y * 0.68, eff_sz.z * 0.44), brass, Vector3.ZERO, "Rail_Brass_Front")
			_add_box(root, Vector3(eff_sz.x + 0.016, 0.024, 0.018), Vector3(0.0, eff_sz.y * 0.75, -eff_sz.z * 0.44), brass, Vector3.ZERO, "Rail_Brass_Back")
			for ex in [-eff_sz.x * 0.5, eff_sz.x * 0.5]:
				_add_box(root, Vector3(0.028, eff_sz.y, eff_sz.z + 0.012), Vector3(ex, eff_sz.y * 0.5, 0.0), brass)

		"type_block":
			var oak_tex := make_wood_texture(Color("CEB086"), Color("A7855A"), 9)
			var oak := make_material(Color.WHITE, 0.50, 0.03, Color.BLACK, 0.0, oak_tex)
			var brass := make_material(Color("C49A58"), 0.28, 0.82)
			var face_paper := make_material(Color("F7F1E5"), 0.90, 0.0, Color.BLACK, 0.0, make_paper_texture(Color("F7F1E5"), 0.03))
			_add_box(root, Vector3(eff_sz.x, eff_sz.y, eff_sz.z * 0.72), Vector3(0.0, eff_sz.y * 0.5, 0.0), oak, Vector3.ZERO, "Block_Body")
			_add_box(root, Vector3(eff_sz.x + 0.006, 0.010, eff_sz.z * 0.78), Vector3(0.0, 0.005, 0.0), brass)
			_add_box(root, Vector3(eff_sz.x * 0.94, eff_sz.y * 0.88, 0.006), Vector3(0.0, eff_sz.y * 0.51, eff_sz.z * 0.37), face_paper, Vector3.ZERO, "Mesh_TextPlate")

		"enter_key":
			var base_root := Node3D.new()
			base_root.name = "Base"
			root.add_child(base_root)
			var base_mat := make_material(Color("2E2A28"), 0.46, 0.42)
			var brass := make_material(Color("CA9E58"), 0.28, 0.84)
			_add_box(base_root, Vector3(eff_sz.x, eff_sz.y * 0.44, eff_sz.z), Vector3(0.0, eff_sz.y * 0.22, 0.0), base_mat)
			_add_box(base_root, Vector3(eff_sz.x + 0.010, 0.011, eff_sz.z + 0.010), Vector3(0.0, 0.006, 0.0), brass)
			var cap_root := Node3D.new()
			cap_root.name = "Cap"
			cap_root.position = Vector3(0.0, eff_sz.y * 0.44, 0.0)
			root.add_child(cap_root)
			var cap_skirt := make_material(Color("C84635"), 0.36, 0.06, Color("E84836"), 0.35)
			var cap_top := make_material(Color("E8614B"), 0.32, 0.05, Color("FF5C42"), 0.55)
			var arrow_mat := make_material(Color("F7F1E5"), 0.25, 0.0, Color("FFE6C4"), 0.9)
			_add_box(cap_root, Vector3(eff_sz.x * 0.86, eff_sz.y * 0.32, eff_sz.z * 0.80), Vector3(0.0, eff_sz.y * 0.16, 0.0), cap_skirt)
			_add_box(cap_root, Vector3(eff_sz.x * 0.74, eff_sz.y * 0.26, eff_sz.z * 0.68), Vector3(0.0, eff_sz.y * 0.42, 0.0), cap_top)
			var ty := eff_sz.y * 0.56
			_add_box(cap_root, Vector3(eff_sz.x * 0.30, 0.006, 0.013), Vector3(0.0, ty, 0.015), arrow_mat)

		"printer":
			var body_mat := make_material(Color("DFD6C5"), 0.60, 0.06)
			var trim := make_material(Color("8A7D6B"), 0.52, 0.16)
			var dark := make_material(Color("26211D"), 0.62, 0.25)
			var led := make_material(Color("4ECB8D"), 0.22, 0.0, Color("52E29A"), 1.6)
			_add_box(root, Vector3(eff_sz.x, eff_sz.y * 0.76, eff_sz.z), Vector3(0.0, eff_sz.y * 0.38, 0.0), body_mat, Vector3.ZERO, "Body")
			_add_box(root, Vector3(eff_sz.x + 0.008, 0.014, eff_sz.z + 0.008), Vector3(0.0, 0.007, 0.0), trim)
			_add_box(root, Vector3(eff_sz.x * 0.90, eff_sz.y * 0.24, eff_sz.z * 0.72), Vector3(0.0, eff_sz.y * 0.86, -0.01), body_mat, Vector3.ZERO, "Lid")
			_add_box(root, Vector3(eff_sz.x * 0.66, 0.012, 0.018), Vector3(0.0, eff_sz.y * 0.99, 0.012), dark)
			_add_sph(root, 0.007, Vector3(eff_sz.x * 0.34, eff_sz.y * 0.52, eff_sz.z * 0.51), led, Vector3.ONE, "LED")
			_add_socket(root, "Socket_Paper", Vector3(0.0, eff_sz.y, 0.012))

		"stamp":
			var wood_mat := make_material(Color("4E3828"), 0.50, 0.05)
			var brass := make_material(Color("CFA25E"), 0.28, 0.86)
			var rubber := make_material(Color("B33727"), 0.70, 0.0)
			_add_cyl(root, eff_sz.x * 0.48, eff_sz.x * 0.48, 0.018, Vector3(0.0, 0.009, 0.0), rubber, Vector3.ZERO, 28, "Pad_Cinnabar")
			_add_cyl(root, eff_sz.x * 0.42, eff_sz.x * 0.47, 0.016, Vector3(0.0, 0.026, 0.0), brass)
			_add_cyl(root, eff_sz.x * 0.21, eff_sz.x * 0.32, eff_sz.y * 0.48, Vector3(0.0, 0.034 + eff_sz.y * 0.24, 0.0), wood_mat)
			_add_sph(root, eff_sz.x * 0.30, Vector3(0.0, 0.034 + eff_sz.y * 0.52, 0.0), wood_mat)

		"noodle_bowl":
			var ceramic := make_material(Color("EAE3D5"), 0.25, 0.04)
			var rim := make_material(Color("B33727"), 0.30, 0.02)
			var soup_cold := make_material(Color("B88346"), 0.32, 0.04)
			var soup_hot := make_material(Color("D3934B"), 0.20, 0.06)
			var water_mat := make_material(Color("D6E6EC"), 0.10, 0.05)
			var egg_w := make_material(Color("F7F1E5"), 0.42, 0.0)
			var yolk := make_material(Color("F09D28"), 0.26, 0.0)
			var bamboo := make_material(Color("C49E66"), 0.50, 0.0)
			_add_cyl(root, eff_sz.x * 0.48, eff_sz.x * 0.28, eff_sz.y * 0.78, Vector3(0.0, eff_sz.y * 0.39, 0.0), ceramic, Vector3.ZERO, 28, "bowl")
			_add_torus(root, eff_sz.x * 0.45, eff_sz.x * 0.49, Vector3(0.0, eff_sz.y * 0.77, 0.0), rim)
			for cz in [-0.011, 0.011]:
				_add_cyl(root, 0.003, 0.004, eff_sz.x * 1.15, Vector3(0.02, eff_sz.y * 0.84, cz), bamboo, Vector3(0.0, 12.0, 88.0))
			var st_cold := _add_socket(root, "State_cold", Vector3.ZERO)
			_add_cyl(st_cold, eff_sz.x * 0.43, eff_sz.x * 0.43, 0.008, Vector3(0.0, eff_sz.y * 0.62, 0.0), soup_cold)
			var st_hot := _add_socket(root, "State_hot_eggs", Vector3.ZERO)
			_add_cyl(st_hot, eff_sz.x * 0.44, eff_sz.x * 0.44, 0.008, Vector3(0.0, eff_sz.y * 0.68, 0.0), soup_hot)
			for ex in [-0.028, 0.026]:
				_add_sph(st_hot, 0.024, Vector3(ex, eff_sz.y * 0.74, -0.005 if ex < 0.0 else 0.014), egg_w, Vector3(1.15, 0.32, 0.95))
				_add_sph(st_hot, 0.012, Vector3(ex, eff_sz.y * 0.77, -0.005 if ex < 0.0 else 0.014), yolk, Vector3(1.0, 0.55, 1.0))
			var st_clean := _add_socket(root, "State_clean_water", Vector3.ZERO)
			_add_cyl(st_clean, eff_sz.x * 0.42, eff_sz.x * 0.42, 0.006, Vector3(0.0, eff_sz.y * 0.55, 0.0), water_mat)
			var st_twin := _add_socket(root, "State_twin_bowls", Vector3.ZERO)
			_add_cyl(st_twin, eff_sz.x * 0.32, eff_sz.x * 0.20, eff_sz.y * 0.65, Vector3(eff_sz.x * 0.42, eff_sz.y * 0.33, 0.02), ceramic)

		"cat_figurine":
			var fur := make_material(Color("F7F1E5"), 0.25, 0.0)
			var orange := make_material(Color("DD8A4B"), 0.28, 0.0)
			var dish := make_material(Color("92BDD0"), 0.25, 0.08)
			var water := make_material(Color("C4E5F2"), 0.08, 0.12)
			_add_sph(root, 0.038, Vector3(-0.015, 0.042, 0.0), fur, Vector3(0.95, 1.12, 0.9), "Cat_Body")
			_add_sph(root, 0.030, Vector3(-0.015, 0.095, 0.010), fur, Vector3.ONE, "Cat_Head")
			_add_sph(root, 0.016, Vector3(-0.028, 0.106, 0.012), orange, Vector3(0.9, 0.8, 0.9))
			for ex in [-0.036, 0.006]:
				_add_cyl(root, 0.001, 0.011, 0.024, Vector3(ex, 0.128, 0.010), orange, Vector3(0.0, 0.0, -12.0 if ex < -0.015 else 12.0), 8)
			_add_cyl(root, 0.032, 0.028, 0.014, Vector3(0.044, 0.007, 0.026), dish)
			_add_cyl(root, 0.027, 0.027, 0.003, Vector3(0.044, 0.013, 0.026), water)

		"strawberry_box":
			var box_mat := make_material(Color("CEAE82"), 0.85, 0.0)
			var berry := make_material(Color("C93B2B"), 0.34, 0.0)
			var leaf := make_material(Color("4D8B4C"), 0.62, 0.0)
			_add_box(root, Vector3(eff_sz.x, eff_sz.y * 0.56, eff_sz.z), Vector3(0.0, eff_sz.y * 0.28, 0.0), box_mat)
			for i in range(6):
				var bx: float = (-0.045 if (i % 3 == 0) else (0.0 if i % 3 == 1 else 0.045))
				var bz: float = (-0.024 if i < 3 else 0.024)
				_add_sph(root, 0.021, Vector3(bx, eff_sz.y * 0.66, bz), berry, Vector3(0.95, 1.15, 0.95))
				_add_cyl(root, 0.002, 0.011, 0.008, Vector3(bx, eff_sz.y * 0.90, bz), leaf, Vector3.ZERO, 6)

		"mug_warm":
			var cup := make_material(Color("EAE0CE"), 0.25, 0.05)
			var tea := make_material(Color("B06E36"), 0.16, 0.05)
			_add_cyl(root, eff_sz.x * 0.34, eff_sz.x * 0.30, eff_sz.y * 0.92, Vector3(0.0, eff_sz.y * 0.48, 0.0), cup)
			_add_cyl(root, eff_sz.x * 0.46, eff_sz.x * 0.42, 0.014, Vector3(0.0, 0.007, 0.0), cup)
			_add_cyl(root, eff_sz.x * 0.29, eff_sz.x * 0.29, 0.006, Vector3(0.0, eff_sz.y * 0.84, 0.0), tea)
			_add_torus(root, eff_sz.x * 0.11, eff_sz.x * 0.16, Vector3(eff_sz.x * 0.32, eff_sz.y * 0.50, 0.0), cup, Vector3(90.0, 0.0, 0.0))

		"paper_note":
			var paper := make_material(Color("F7F1E5"), 0.90, 0.0, Color.BLACK, 0.0, make_paper_texture(Color("F7F1E5"), 0.03), true)
			var tape := make_material(Color(0.86, 0.73, 0.46, 0.80), 0.58, 0.0)
			var h := maxf(0.006, eff_sz.y)
			var st_folded := _add_socket(root, "State_folded", Vector3.ZERO)
			_add_box(st_folded, Vector3(eff_sz.x * 0.54, h, eff_sz.z * 0.82), Vector3(0.0, h * 0.5, 0.0), paper, Vector3.ZERO, "Mesh_NoteFolded")
			var st_unfolded := _add_socket(root, "State_unfolded", Vector3.ZERO)
			_add_box(st_unfolded, Vector3(eff_sz.x, h * 0.6, eff_sz.z), Vector3(0.0, h * 0.3, 0.0), paper, Vector3.ZERO, "Mesh_NoteText")
			_add_box(st_unfolded, Vector3(eff_sz.x * 0.34, 0.002, 0.016), Vector3(0.0, h * 0.6 + 0.001, -eff_sz.z * 0.46), tape)

		"soul_journal":
			var leather := make_material(Color.WHITE, 0.52, 0.04, Color.BLACK, 0.0, make_leather_texture(Color("4E3828")))
			var pages := make_material(Color("F7F1E5"), 0.90, 0.0)
			var brass := make_material(Color("CFA25E"), 0.28, 0.86)
			_add_box(root, Vector3(eff_sz.x, eff_sz.y * 0.22, eff_sz.z), Vector3(0.0, eff_sz.y * 0.11, 0.0), leather, Vector3.ZERO, "Cover_Back")
			_add_box(root, Vector3(eff_sz.x * 0.95, eff_sz.y * 0.58, eff_sz.z * 0.94), Vector3(0.004, eff_sz.y * 0.50, 0.0), pages, Vector3.ZERO, "Pages")
			_add_box(root, Vector3(eff_sz.x, eff_sz.y * 0.22, eff_sz.z), Vector3(0.0, eff_sz.y * 0.89, 0.0), leather, Vector3.ZERO, "Cover_Front")
			_add_box(root, Vector3(0.024, eff_sz.y * 0.42, 0.032), Vector3(eff_sz.x * 0.49, eff_sz.y * 0.50, 0.0), brass, Vector3.ZERO, "Clasp_Plate")

		"phone_facedown":
			var shell := make_material(Color("262A30"), 0.32, 0.65)
			var glow := make_material(Color("FFB978"), 0.20, 0.0, Color("FFB978"), 0.45)
			_add_box(root, Vector3(eff_sz.x, eff_sz.y * 0.82, eff_sz.z), Vector3(0.0, eff_sz.y * 0.49, 0.0), shell, Vector3.ZERO, "Mesh_Body")
			_add_box(root, Vector3(eff_sz.x * 1.03, eff_sz.y * 0.18, eff_sz.z * 1.02), Vector3(0.0, eff_sz.y * 0.09, 0.0), glow, Vector3.ZERO, "Mesh_EdgeGlow")

		"alarm_clock":
			var body_mat := make_material(Color("526B64"), 0.36, 0.32)
			var dial := make_material(Color("F7F1E5"), 0.85, 0.0)
			var brass := make_material(Color("CFA25E"), 0.28, 0.86)
			_add_cyl(root, eff_sz.x * 0.44, eff_sz.x * 0.44, eff_sz.z * 0.82, Vector3(0.0, eff_sz.y * 0.48, 0.0), body_mat, Vector3(90.0, 0.0, 0.0))
			_add_cyl(root, eff_sz.x * 0.37, eff_sz.x * 0.37, 0.006, Vector3(0.0, eff_sz.y * 0.48, eff_sz.z * 0.42), dial, Vector3(90.0, 0.0, 0.0))
			for sgn in [-1.0, 1.0]:
				_add_sph(root, eff_sz.x * 0.14, Vector3(sgn * eff_sz.x * 0.28, eff_sz.y * 0.88, 0.0), brass)

		"takeout_bag":
			var kraft := make_material(Color("C8A87D"), 0.90, 0.0, Color.BLACK, 0.0, make_paper_texture(Color("C8A87D"), 0.05))
			var receipt := make_material(Color("F7F1E5"), 0.90, 0.0, Color.BLACK, 0.0, null, true)
			_add_box(root, Vector3(eff_sz.x, eff_sz.y * 0.82, eff_sz.z), Vector3(0.0, eff_sz.y * 0.41, 0.0), kraft, Vector3.ZERO, "Mesh_Body")
			_add_box(root, Vector3(eff_sz.x * 0.96, eff_sz.y * 0.18, eff_sz.z * 0.42), Vector3(0.0, eff_sz.y * 0.88, 0.0), kraft, Vector3(12.0, 0.0, 0.0), "Mesh_FoldTop")
			_add_box(root, Vector3(eff_sz.x * 0.28, eff_sz.y * 0.26, 0.004), Vector3(eff_sz.x * 0.14, eff_sz.y * 0.68, eff_sz.z * 0.51), receipt, Vector3(-6.0, 0.0, -4.0), "Mesh_ReceiptTag")

		"potted_plant":
			var clay := make_material(Color("B86443"), 0.78, 0.0)
			var soil := make_material(Color("3B2A20"), 0.92, 0.0)
			var leaf_mat := make_material(Color("538052"), 0.58, 0.0)
			var sprout_mat := make_material(Color("84AD58"), 0.48, 0.0, Color("84AD58"), 0.08)
			_add_cyl(root, eff_sz.x * 0.36, eff_sz.x * 0.26, eff_sz.y * 0.48, Vector3(0.0, eff_sz.y * 0.24, 0.0), clay, Vector3.ZERO, 24, "potted_plant_02_pot")
			_add_cyl(root, eff_sz.x * 0.33, eff_sz.x * 0.33, 0.014, Vector3(0.0, eff_sz.y * 0.47, 0.0), soil, Vector3.ZERO, 24, "potted_plant_02_dirt")
			_add_sph(root, eff_sz.x * 0.34, Vector3(0.0, eff_sz.y * 0.72, 0.0), leaf_mat, Vector3(1.0, 0.78, 1.0), "potted_plant_02_leaves")
			var sp := _add_sph(root, eff_sz.x * 0.12, Vector3(eff_sz.x * 0.12, eff_sz.y * 0.58, eff_sz.z * 0.10), sprout_mat, Vector3(0.8, 1.4, 0.5), "State_Sprout_New")
			sp.visible = false

		"book_stack":
			var cols: Array[Color] = [Color("8E4739"), Color("3B666B"), Color("A87D4B")]
			var paper := make_material(Color("F7F1E5"), 0.90, 0.0)
			var bh := eff_sz.y / 3.0
			for i in range(3):
				var cover := make_material(cols[i], 0.78, 0.0)
				var by := bh * (float(i) + 0.5)
				_add_box(root, Vector3(eff_sz.x * 0.94, bh * 0.88, eff_sz.z * 0.92), Vector3(0.0, by, 0.0), cover, Vector3(0.0, float(i - 1) * 4.0, 0.0))
				_add_box(root, Vector3(eff_sz.x * 0.90, bh * 0.70, eff_sz.z * 0.88), Vector3(0.006, by, 0.0), paper, Vector3(0.0, float(i - 1) * 4.0, 0.0))

		"ornate_mirror":
			var walnut := make_material(Color("4E3828"), 0.50, 0.06)
			var brass := make_material(Color("CFA25E"), 0.28, 0.86)
			var glass := make_material(Color("DCE6EA"), 0.08, 0.85)
			_add_box(root, Vector3(eff_sz.x, 0.024, eff_sz.z), Vector3(0.0, 0.012, 0.0), walnut, Vector3.ZERO, "Stand_Base")
			_add_box(root, Vector3(eff_sz.x * 0.88, eff_sz.y * 0.90, 0.026), Vector3(0.0, eff_sz.y * 0.50, 0.0), brass, Vector3.ZERO, "Mesh_MirrorFrame")
			_add_box(root, Vector3(eff_sz.x * 0.76, eff_sz.y * 0.78, 0.008), Vector3(0.0, eff_sz.y * 0.50, 0.012), glass, Vector3.ZERO, "Mesh_MirrorGlass")

		"cardboard_box":
			var card := make_material(Color("B8966E"), 0.90, 0.0, Color.BLACK, 0.0, make_paper_texture(Color("B8966E"), 0.05))
			var tape := make_material(Color("D2B48C"), 0.62, 0.0)
			_add_box(root, eff_sz, Vector3(0.0, eff_sz.y * 0.5, 0.0), card, Vector3.ZERO, "cardboard_box")
			_add_box(root, Vector3(eff_sz.x * 0.98, 0.004, 0.048), Vector3(0.0, eff_sz.y + 0.002, 0.0), tape)

		"mini_fridge":
			var cream := make_material(Color("EFE8DA"), 0.30, 0.12)
			var chrome := make_material(Color("D4C8B4"), 0.25, 0.85)
			_add_box(root, Vector3(eff_sz.x, eff_sz.y * 0.96, eff_sz.z * 0.92), Vector3(0.0, eff_sz.y * 0.50, 0.0), cream, Vector3.ZERO, "Fridge_Body")
			_add_box(root, Vector3(eff_sz.x * 0.96, eff_sz.y * 0.32, 0.028), Vector3(0.0, eff_sz.y * 0.78, eff_sz.z * 0.47), cream, Vector3.ZERO, "Door_Upper")
			_add_box(root, Vector3(eff_sz.x * 0.96, eff_sz.y * 0.58, 0.028), Vector3(0.0, eff_sz.y * 0.31, eff_sz.z * 0.47), cream, Vector3.ZERO, "Door_Lower")
			_add_box(root, Vector3(0.12, 0.018, 0.032), Vector3(-eff_sz.x * 0.30, eff_sz.y * 0.52, eff_sz.z * 0.50), chrome)
			var z_front := eff_sz.z * 0.486
			_add_socket(root, "Socket_Magnet_0", Vector3(-eff_sz.x * 0.18, eff_sz.y * 0.80, z_front))
			_add_socket(root, "Socket_Magnet_1", Vector3(eff_sz.x * 0.16, eff_sz.y * 0.76, z_front))
			_add_socket(root, "Socket_Magnet_2", Vector3(0.04, eff_sz.y * 0.44, z_front))

		"keepsake_shelf":
			var walnut_tex := make_wood_texture(Color("4E3828"), Color("352419"), 23)
			var walnut := make_material(Color.WHITE, 0.50, 0.05, Color.BLACK, 0.0, walnut_tex)
			for sx in [-eff_sz.x * 0.47, eff_sz.x * 0.47]:
				_add_box(root, Vector3(0.036, eff_sz.y, eff_sz.z), Vector3(sx, eff_sz.y * 0.5, 0.0), walnut)
			for i in range(4):
				var sy := 0.04 + float(i) * (eff_sz.y - 0.10) / 3.0
				_add_box(root, Vector3(eff_sz.x, 0.024, eff_sz.z), Vector3(0.0, sy, 0.0), walnut, Vector3.ZERO, "Shelf_%d" % i)

		"window_frame":
			var frame_mat := make_material(Color("4E3828"), 0.50, 0.06)
			var glass_mat := make_material(Color(0.72, 0.82, 0.88, 0.22), 0.08, 0.10)
			glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_add_box(root, Vector3(eff_sz.x + 0.06, 0.045, eff_sz.z), Vector3(0.0, 0.0225, 0.0), frame_mat, Vector3.ZERO, "Sill")
			_add_box(root, Vector3(eff_sz.x, 0.045, eff_sz.z * 0.6), Vector3(0.0, eff_sz.y - 0.0225, 0.0), frame_mat, Vector3.ZERO, "Frame_Top")
			for fx in [-eff_sz.x * 0.48, 0.0, eff_sz.x * 0.48]:
				_add_box(root, Vector3(0.04, eff_sz.y, eff_sz.z * 0.55), Vector3(fx, eff_sz.y * 0.5, 0.0), frame_mat)
			_add_box(root, Vector3(eff_sz.x * 0.94, eff_sz.y * 0.92, 0.008), Vector3(0.0, eff_sz.y * 0.5, 0.0), glass_mat, Vector3.ZERO, "Glass_Pane")

		_:
			var fallback := make_material(Color("C4B094"), 0.55, 0.05)
			_add_box(root, eff_sz, Vector3(0.0, eff_sz.y * 0.5, 0.0), fallback)

	set_variant(root, "default", false)
	return root
