class_name ArenaBuilder
extends RefCounted

static func build_arena(parent: Node3D) -> void:
	var is_desktop := not OS.has_feature("android")

	# Environment (rich sky + real-time shadows on desktop GPU, lightweight on Android)
	var env := Environment.new()
	if is_desktop:
		var sky := Sky.new()
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color(0.10, 0.20, 0.38)
		sky_mat.sky_horizon_color = Color(0.42, 0.58, 0.76)
		sky_mat.ground_bottom_color = Color(0.08, 0.11, 0.16)
		sky_mat.ground_horizon_color = Color(0.24, 0.30, 0.38)
		sky.sky_material = sky_mat
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 0.75
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	else:
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.09, 0.15, 0.27)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.55, 0.68, 0.85)
		env.ambient_light_energy = 0.65

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	parent.add_child(world_env)

	# Key Directional Light
	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = is_desktop
	sun.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
	parent.add_child(sun)

	# Subtle Fill Light
	var fill := DirectionalLight3D.new()
	fill.name = "FillLight"
	fill.light_energy = 0.35
	fill.light_color = Color(0.55, 0.75, 1.0)
	fill.shadow_enabled = false
	fill.rotation_degrees = Vector3(-25.0, 145.0, 0.0)
	parent.add_child(fill)

	# Ground with procedural grid texture
	var ground_body := StaticBody3D.new()
	ground_body.name = "ArenaGround"
	parent.add_child(ground_body)

	var ground_col := CollisionShape3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(28.0, 1.0, 28.0)
	ground_col.shape = ground_shape
	ground_col.position = Vector3(0.0, -0.5, 0.0)
	ground_body.add_child(ground_col)

	var ground_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(28.0, 28.0)
	ground_mesh.mesh = plane
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_texture = _create_grid_texture()
	floor_mat.uv1_scale = Vector3(14.0, 14.0, 1.0)
	floor_mat.roughness = 0.82
	ground_mesh.material_override = floor_mat
	ground_body.add_child(ground_mesh)

	# Center glowing combat ring
	var ring_mesh := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 4.65
	torus.outer_radius = 4.90
	torus.rings = 32
	torus.ring_segments = 12
	ring_mesh.mesh = torus
	ring_mesh.position = Vector3(0.0, 0.04, 0.0)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.20, 0.72, 1.0)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(0.15, 0.62, 1.0)
	ring_mat.emission_energy_multiplier = 1.4
	ring_mesh.material_override = ring_mat
	parent.add_child(ring_mesh)

	# 8 Arena pillars + boundary colliders for spatial depth
	var pillar_mat := StandardMaterial3D.new()
	pillar_mat.albedo_color = Color(0.20, 0.25, 0.34)
	pillar_mat.roughness = 0.65

	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = Color(0.95, 0.48, 0.16)
	cap_mat.emission_enabled = true
	cap_mat.emission = Color(0.95, 0.42, 0.10)
	cap_mat.emission_energy_multiplier = 1.1

	for i in range(8):
		var angle := (TAU / 8.0) * float(i) + (TAU / 16.0)
		var pos := Vector3(cos(angle) * 11.2, 0.0, sin(angle) * 11.2)
		var pillar := StaticBody3D.new()
		pillar.position = pos
		parent.add_child(pillar)

		var col := CollisionShape3D.new()
		var cyl_shape := CylinderShape3D.new()
		cyl_shape.radius = 0.65
		cyl_shape.height = 3.8
		col.shape = cyl_shape
		col.position = Vector3(0.0, 1.9, 0.0)
		pillar.add_child(col)

		var mesh_inst := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.55
		cyl.bottom_radius = 0.68
		cyl.height = 3.6
		mesh_inst.mesh = cyl
		mesh_inst.position = Vector3(0.0, 1.8, 0.0)
		mesh_inst.material_override = pillar_mat
		pillar.add_child(mesh_inst)

		var cap := MeshInstance3D.new()
		var cap_box := BoxMesh.new()
		cap_box.size = Vector3(1.25, 0.28, 1.25)
		cap.mesh = cap_box
		cap.position = Vector3(0.0, 3.74, 0.0)
		cap.material_override = cap_mat
		pillar.add_child(cap)

	# Invisible arena perimeter walls
	var wall_positions := [
		[Vector3(0.0, 1.5, -13.5), Vector3(28.0, 3.0, 1.0)],
		[Vector3(0.0, 1.5, 13.5), Vector3(28.0, 3.0, 1.0)],
		[Vector3(-13.5, 1.5, 0.0), Vector3(1.0, 3.0, 28.0)],
		[Vector3(13.5, 1.5, 0.0), Vector3(1.0, 3.0, 28.0)],
	]
	for w in wall_positions:
		var wall := StaticBody3D.new()
		wall.position = w[0]
		var wcol := CollisionShape3D.new()
		var wbox := BoxShape3D.new()
		wbox.size = w[1]
		wcol.shape = wbox
		wall.add_child(wcol)
		parent.add_child(wall)


static func _create_grid_texture() -> ImageTexture:
	var size := 128
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var base_a := Color(0.14, 0.18, 0.25)
	var base_b := Color(0.17, 0.22, 0.30)
	var line_c := Color(0.26, 0.35, 0.48)

	for y in range(size):
		for x in range(size):
			var is_border := x < 3 or y < 3 or x >= size - 2 or y >= size - 2
			if is_border:
				img.set_pixel(x, y, line_c)
			else:
				var checker := ((x / 64) + (y / 64)) % 2 == 0
				img.set_pixel(x, y, base_a if checker else base_b)

	return ImageTexture.create_from_image(img)
