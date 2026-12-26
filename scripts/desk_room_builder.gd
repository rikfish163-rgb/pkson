class_name DeskRoomBuilder
extends RefCounted

## Builds the architectural room, window frame, CC0 3D furniture/props,
## crafted hero props (soul.md journal, face-down phone, sticky note, wax letter),
## lighting rig, and atmospheric particles for the 4-Act Cozy Desk Showcase.

const DESK_Y := 0.800
const WALL_Z := -0.88


static func build_scene(root: Node3D) -> Dictionary:
	var refs := {}
	refs["props"] = {}

	var mat_wood := _make_pbr_mat(
		"res://assets/textures/wood_table_001/wood_table_001_diffuse_1k.jpg",
		"res://assets/textures/wood_table_001/wood_table_001_nor_gl_1k.jpg",
		"res://assets/textures/wood_table_001/wood_table_001_rough_1k.jpg",
		"res://assets/textures/wood_table_001/wood_table_001_ao_1k.jpg",
		Vector3(3.2, 3.2, 1.0),
		Color(0.86, 0.78, 0.70)
	)
	var mat_frame_wood := _make_pbr_mat(
		"res://assets/textures/wood_table_001/wood_table_001_diffuse_1k.jpg",
		"res://assets/textures/wood_table_001/wood_table_001_nor_gl_1k.jpg",
		"res://assets/textures/wood_table_001/wood_table_001_rough_1k.jpg",
		"res://assets/textures/wood_table_001/wood_table_001_ao_1k.jpg",
		Vector3(1.5, 1.5, 1.0),
		Color(0.54, 0.42, 0.34)
	)
	var mat_wall := _make_pbr_mat(
		"res://assets/textures/beige_wall_001/beige_wall_001_diffuse_1k.jpg",
		"res://assets/textures/beige_wall_001/beige_wall_001_nor_gl_1k.jpg",
		"res://assets/textures/beige_wall_001/beige_wall_001_rough_1k.jpg",
		"res://assets/textures/beige_wall_001/beige_wall_001_ao_1k.jpg",
		Vector3(2.8, 2.2, 1.0),
		Color(0.92, 0.89, 0.84)
	)
	var mat_linen := _make_pbr_mat(
		"res://assets/textures/rough_linen/rough_linen_diffuse_1k.jpg",
		"res://assets/textures/rough_linen/rough_linen_nor_gl_1k.jpg",
		"res://assets/textures/rough_linen/rough_linen_rough_1k.jpg",
		"res://assets/textures/rough_linen/rough_linen_ao_1k.jpg",
		Vector3(2.0, 4.0, 1.0),
		Color(0.92, 0.88, 0.82)
	)
	mat_linen.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mat_leather := _make_pbr_mat(
		"res://assets/textures/brown_leather/brown_leather_diffuse_1k.jpg",
		"res://assets/textures/brown_leather/brown_leather_nor_gl_1k.jpg",
		"res://assets/textures/brown_leather/brown_leather_rough_1k.jpg",
		"res://assets/textures/brown_leather/brown_leather_ao_1k.jpg",
		Vector3(1.0, 1.0, 1.0),
		Color(0.74, 0.54, 0.42)
	)

	var room := Node3D.new()
	room.name = "RoomShell"
	root.add_child(room)

	# 1. Floor, ceiling, side walls, and windowed back wall
	_add_box(room, "Floor", Vector3(5.2, 0.08, 4.6), Vector3(0.0, -0.04, 1.1), mat_wood)
	_add_box(room, "Ceiling", Vector3(5.2, 0.08, 4.6), Vector3(0.0, 3.04, 1.1), mat_wall)
	_add_box(room, "LeftWall", Vector3(0.12, 3.1, 4.6), Vector3(-2.35, 1.5, 1.1), mat_wall)
	_add_box(room, "RightWall", Vector3(0.12, 3.1, 4.6), Vector3(2.35, 1.5, 1.1), mat_wall)

	# Window opening in back wall: X in [-0.78, +0.78], Y in [0.92, 2.26]
	_add_box(room, "BackWallBottom", Vector3(4.8, 0.92, 0.14), Vector3(0.0, 0.46, WALL_Z), mat_wall)
	_add_box(room, "BackWallTop", Vector3(4.8, 0.78, 0.14), Vector3(0.0, 2.65, WALL_Z), mat_wall)
	_add_box(room, "BackWallLeft", Vector3(1.62, 1.34, 0.14), Vector3(-1.59, 1.59, WALL_Z), mat_wall)
	_add_box(room, "BackWallRight", Vector3(1.62, 1.34, 0.14), Vector3(1.59, 1.59, WALL_Z), mat_wall)

	# Baseboard & deep wooden windowsill + crisp window mullions
	_add_box(room, "BaseboardBack", Vector3(4.7, 0.12, 0.03), Vector3(0.0, 0.06, WALL_Z + 0.085), mat_frame_wood)
	_add_box(room, "Windowsill", Vector3(1.76, 0.05, 0.28), Vector3(0.0, 0.905, WALL_Z + 0.08), mat_frame_wood)
	_add_box(room, "WinFrameTop", Vector3(1.68, 0.06, 0.16), Vector3(0.0, 2.25, WALL_Z + 0.01), mat_frame_wood)
	_add_box(room, "WinFrameLeft", Vector3(0.06, 1.36, 0.16), Vector3(-0.77, 1.59, WALL_Z + 0.01), mat_frame_wood)
	_add_box(room, "WinFrameRight", Vector3(0.06, 1.36, 0.16), Vector3(0.77, 1.59, WALL_Z + 0.01), mat_frame_wood)
	_add_box(room, "WinMullionV", Vector3(0.035, 1.32, 0.06), Vector3(0.0, 1.59, WALL_Z - 0.01), mat_frame_wood)
	_add_box(room, "WinMullionH", Vector3(1.52, 0.035, 0.06), Vector3(0.0, 1.62, WALL_Z - 0.01), mat_frame_wood)

	# Curtain rod & gently pleated linen curtains
	var rod_mesh := CylinderMesh.new()
	rod_mesh.top_radius = 0.014
	rod_mesh.bottom_radius = 0.014
	rod_mesh.height = 2.15
	var rod := MeshInstance3D.new()
	rod.name = "CurtainRod"
	rod.mesh = rod_mesh
	rod.rotation.z = PI * 0.5
	rod.position = Vector3(0.0, 2.38, WALL_Z + 0.12)
	rod.material_override = mat_frame_wood
	room.add_child(rod)

	var curtains := Node3D.new()
	curtains.name = "Curtains"
	room.add_child(curtains)
	for side in [-1.0, 1.0]:
		for i in range(4):
			var strip := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.11, 1.92, 0.028)
			strip.mesh = bm
			strip.material_override = mat_linen
			var offset_x: float = side * (0.86 + float(i) * 0.075)
			var wave_z: float = WALL_Z + 0.12 + (0.025 if i % 2 == 0 else -0.018)
			strip.position = Vector3(offset_x, 1.42, wave_z)
			strip.rotation.y = side * (0.14 if i % 2 == 0 else -0.14)
			curtains.add_child(strip)
	refs["curtains"] = curtains

	# Raindrop window glass pane
	var glass := MeshInstance3D.new()
	glass.name = "WindowGlass"
	var glass_quad := QuadMesh.new()
	glass_quad.size = Vector2(1.54, 1.32)
	glass.mesh = glass_quad
	glass.position = Vector3(0.0, 1.59, WALL_Z - 0.03)
	var rain_mat := ShaderMaterial.new()
	rain_mat.shader = load("res://shaders/rain_window.gdshader")
	rain_mat.set_shader_parameter("rain_amount", 0.85)
	rain_mat.set_shader_parameter("fog_amount", 0.25)
	glass.material_override = rain_mat
	room.add_child(glass)
	refs["rain_mat"] = rain_mat

	# 2. Load CC0 3D Furniture & Props at exact measured metric coordinates
	var props_root := Node3D.new()
	props_root.name = "DeskProps"
	root.add_child(props_root)

	# Main study desk: surface at Y = 0.800m
	var desk := _spawn_gltf(
		props_root,
		"StudyDesk",
		"res://assets/models/wooden_table_02/wooden_table_02_1k.gltf",
		Vector3(0.0, 0.0, -0.24),
		Vector3(1.38, 1.0, 1.24),
		Vector3.ZERO
	)
	refs["desk"] = desk

	# Warm articulated desk lamp (left rear, pointing onto center desk)
	var lamp := _spawn_gltf(
		props_root,
		"DeskLamp",
		"res://assets/models/desk_lamp_arm_01/desk_lamp_arm_01_1k.gltf",
		Vector3(-0.60, DESK_Y + 0.064, -0.36),
		Vector3(0.72, 0.72, 0.72),
		Vector3(0.0, -0.58, 0.0)
	)
	_attach_clickable(lamp, "lamp", Vector3(0.0, 0.25, 0.0), Vector3(0.28, 0.62, 0.34))
	refs["props"]["lamp"] = {
		"node": lamp,
		"focus_pos": Vector3(-0.18, 1.28, 0.42),
		"focus_target": Vector3(-0.46, 1.06, -0.28),
		"sfx": "lamp",
	}

	# Lamp spot origin tucked cleanly inside hood (no floating white ball clipping hood wall)
	var lamp_head_pos := Vector3(-0.43, 1.32, -0.27)
	var bulb := MeshInstance3D.new()
	bulb.name = "LampBulbGlow"
	var bulb_sphere := SphereMesh.new()
	bulb_sphere.radius = 0.014
	bulb_sphere.height = 0.028
	bulb.mesh = bulb_sphere
	bulb.position = lamp_head_pos
	bulb.visible = false
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color(1.0, 0.90, 0.72)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(1.0, 0.78, 0.46)
	bulb_mat.emission_energy_multiplier = 2.0
	bulb.material_override = bulb_mat
	props_root.add_child(bulb)
	refs["bulb_mat"] = bulb_mat

	var lamp_spot := SpotLight3D.new()
	lamp_spot.name = "DeskLampSpot"
	lamp_spot.position = lamp_head_pos + Vector3(0.03, -0.04, 0.03)
	lamp_spot.light_color = Color(1.0, 0.79, 0.50)
	lamp_spot.light_energy = 2.2
	lamp_spot.spot_range = 2.8
	lamp_spot.spot_attenuation = 1.45
	lamp_spot.spot_angle = 58.0
	lamp_spot.spot_angle_attenuation = 1.15
	lamp_spot.shadow_enabled = true
	lamp_spot.shadow_bias = 0.03
	props_root.add_child(lamp_spot)
	lamp_spot.look_at(Vector3(-0.08, DESK_Y, -0.10), Vector3.UP)
	refs["lamp_spot"] = lamp_spot

	var lamp_fill := OmniLight3D.new()
	lamp_fill.name = "DeskLampBounce"
	lamp_fill.position = Vector3(-0.18, 1.12, -0.06)
	lamp_fill.light_color = Color(1.0, 0.78, 0.52)
	lamp_fill.light_energy = 0.35
	lamp_fill.omni_range = 2.6
	lamp_fill.shadow_enabled = false
	props_root.add_child(lamp_fill)
	refs["lamp_fill"] = lamp_fill

	var lamp_cone := MeshInstance3D.new()
	lamp_cone.name = "LampLightCone"
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.045
	cone_mesh.bottom_radius = 0.40
	cone_mesh.height = 0.58
	cone_mesh.radial_segments = 24
	cone_mesh.cap_top = false
	cone_mesh.cap_bottom = false
	lamp_cone.mesh = cone_mesh
	var cone_mat := ShaderMaterial.new()
	cone_mat.shader = load("res://shaders/light_shaft.gdshader")
	cone_mat.set_shader_parameter("beam_color", Color(1.0, 0.80, 0.50, 1.0))
	cone_mat.set_shader_parameter("intensity", 0.14)
	lamp_cone.material_override = cone_mat
	lamp_cone.position = Vector3(-0.26, 1.07, -0.17)
	lamp_cone.rotation = Vector3(0.22, 0.0, 0.42)
	props_root.add_child(lamp_cone)
	refs["lamp_cone_mat"] = cone_mat

	# Warm tea set / ceramic cup (right center) + rising steam
	var tea := _spawn_gltf(
		props_root,
		"WarmTeaSet",
		"res://assets/models/tea_set_01/tea_set_01_1k.gltf",
		Vector3(0.38, DESK_Y + 0.001, -0.11),
		Vector3(0.45, 0.45, 0.45),
		Vector3(0.0, -0.35, 0.0)
	)
	_attach_clickable(tea, "tea", Vector3(0.0, 0.14, 0.0), Vector3(0.85, 0.30, 0.55))
	refs["props"]["tea"] = {
		"node": tea,
		"base_pos": tea.position,
		"focus_pos": Vector3(0.32, 1.12, 0.44),
		"focus_target": Vector3(0.36, 0.86, -0.11),
		"sfx": "ceramic",
	}

	var steam := _make_steam_particles(Vector3(0.36, DESK_Y + 0.09, -0.10))
	props_root.add_child(steam)
	refs["steam_particles"] = steam

	# Potted plant on sunny left windowsill
	var plant := _spawn_gltf(
		props_root,
		"WindowPlant",
		"res://assets/models/potted_plant_02/potted_plant_02_1k.gltf",
		Vector3(-0.54, 0.93, WALL_Z + 0.11),
		Vector3(0.42, 0.42, 0.42),
		Vector3(0.0, 0.4, 0.0)
	)
	_attach_clickable(plant, "plant", Vector3(0.0, 0.36, 0.0), Vector3(0.65, 0.76, 0.65))
	refs["props"]["plant"] = {
		"node": plant,
		"focus_pos": Vector3(-0.22, 1.30, 0.12),
		"focus_target": Vector3(-0.54, 1.12, WALL_Z + 0.11),
		"sfx": "paper",
	}

	# Alarm clock (left rear desk, facing player)
	var clock := _spawn_gltf(
		props_root,
		"AlarmClock",
		"res://assets/models/alarm_clock_01/alarm_clock_01_1k.gltf",
		Vector3(-0.28, DESK_Y + 0.001, -0.45),
		Vector3(0.95, 0.95, 0.95),
		Vector3(0.0, 0.24, 0.0)
	)
	_attach_clickable(clock, "clock", Vector3(0.0, 0.09, 0.0), Vector3(0.18, 0.20, 0.12))
	refs["props"]["clock"] = {
		"node": clock,
		"focus_pos": Vector3(-0.20, 1.06, 0.12),
		"focus_target": Vector3(-0.28, 0.89, -0.45),
		"sfx": "lamp",
	}

	# Ornate mirror leaning gently at right rear desk + interactive arched wipeable fog pane
	var mirror := _spawn_gltf(
		props_root,
		"FogMirror",
		"res://assets/models/ornate_mirror_01/ornate_mirror_01_1k.gltf",
		Vector3(0.45, DESK_Y + 0.214, -0.46),
		Vector3(0.52, 0.52, 0.52),
		Vector3(-0.14, -0.36, 0.0)
	)
	_attach_clickable(mirror, "mirror", Vector3(0.0, 0.0, 0.02), Vector3(0.48, 0.72, 0.14))

	var wipe_img := Image.create(64, 64, false, Image.FORMAT_L8)
	wipe_img.fill(Color(1.0, 1.0, 1.0, 1.0))
	var wipe_tex := ImageTexture.create_from_image(wipe_img)

	var mirror_fog_quad := MeshInstance3D.new()
	mirror_fog_quad.name = "MirrorFogSurface"
	var mq := QuadMesh.new()
	mq.size = Vector2(0.42, 0.65)
	mirror_fog_quad.mesh = mq
	mirror_fog_quad.position = Vector3(0.0, -0.04, 0.030)
	var mirror_fog_mat := ShaderMaterial.new()
	mirror_fog_mat.shader = load("res://shaders/mirror_fog.gdshader")
	mirror_fog_mat.set_shader_parameter("wipe_mask", wipe_tex)
	if ResourceLoader.exists("res://assets/textures/route1/portrait.jpg"):
		mirror_fog_mat.set_shader_parameter("reflection_tex", load("res://assets/textures/route1/portrait.jpg"))
	mirror_fog_mat.set_shader_parameter("fog_density", 0.90)
	mirror_fog_quad.material_override = mirror_fog_mat
	mirror.add_child(mirror_fog_quad)

	# Dedicated collision plane for precise UV finger/mouse mirror wiping
	var wipe_body := StaticBody3D.new()
	wipe_body.name = "MirrorWipeCollider"
	wipe_body.set_meta("is_mirror_wipe", true)
	var wipe_shape := CollisionShape3D.new()
	var wbox := BoxShape3D.new()
	wbox.size = Vector3(0.42, 0.65, 0.02)
	wipe_shape.shape = wbox
	wipe_body.add_child(wipe_shape)
	mirror_fog_quad.add_child(wipe_body)

	refs["mirror_wipe_img"] = wipe_img
	refs["mirror_wipe_tex"] = wipe_tex
	refs["mirror_fog_mat"] = mirror_fog_mat
	refs["mirror_fog_quad"] = mirror_fog_quad
	refs["props"]["mirror"] = {
		"node": mirror,
		"focus_pos": Vector3(0.24, 1.10, 0.16),
		"focus_target": Vector3(0.44, 1.02, -0.45),
		"sfx": "paper",
	}

	# Parcel / gift box on floor right beside desk
	var parcel := _spawn_gltf(
		props_root,
		"ParcelBox",
		"res://assets/models/cardboard_box_01/cardboard_box_01_1k.gltf",
		Vector3(0.95, 0.005, -0.34),
		Vector3(0.58, 0.58, 0.58),
		Vector3(0.0, -0.44, 0.0)
	)
	_attach_clickable(parcel, "parcel", Vector3(0.0, 0.16, 0.0), Vector3(0.42, 0.36, 0.54))
	refs["props"]["parcel"] = {
		"node": parcel,
		"focus_pos": Vector3(0.62, 0.88, 0.58),
		"focus_target": Vector3(0.95, 0.16, -0.34),
		"sfx": "paper",
	}

	# 3. Crafted Hero Props directly on desk surface (positioned cleanly above bottom HUD)
	# 3a. 《划改手账》 (Open leather-bound soul.md journal)
	var journal := _build_journal(props_root, mat_leather)
	journal.position = Vector3(-0.10, DESK_Y + 0.002, -0.15)
	journal.rotation.y = 0.10
	_attach_clickable(journal, "journal", Vector3(0.0, 0.02, 0.0), Vector3(0.32, 0.06, 0.23))
	refs["props"]["journal"] = {
		"node": journal,
		"focus_pos": Vector3(-0.08, 1.15, 0.30),
		"focus_target": Vector3(-0.10, DESK_Y + 0.01, -0.15),
		"sfx": "paper",
	}

	# 3b. Face-down smartphone with subtle cold-blue notification edge glow
	var phone_pack := _build_phone(props_root)
	var phone: Node3D = phone_pack["node"]
	phone.position = Vector3(-0.43, DESK_Y + 0.006, -0.06)
	phone.rotation.y = -0.28
	_attach_clickable(phone, "phone", Vector3(0.0, 0.01, 0.0), Vector3(0.11, 0.04, 0.18))
	refs["phone_glow_mat"] = phone_pack["glow_mat"]
	refs["phone_light"] = phone_pack["light"]
	refs["props"]["phone"] = {
		"node": phone,
		"focus_pos": Vector3(-0.36, 1.08, 0.34),
		"focus_target": Vector3(-0.43, DESK_Y + 0.01, -0.06),
		"sfx": "lamp",
	}

	# 3c. Sticky note ("今晚先这样")
	var sticky := _build_sticky_note(props_root)
	sticky.position = Vector3(0.09, DESK_Y + 0.003, -0.32)
	sticky.rotation.y = -0.16
	_attach_clickable(sticky, "sticky", Vector3(0.0, 0.01, 0.0), Vector3(0.12, 0.03, 0.12))
	refs["sticky_note"] = sticky
	refs["props"]["sticky"] = {
		"node": sticky,
		"focus_pos": Vector3(0.07, 1.06, 0.08),
		"focus_target": Vector3(0.09, DESK_Y + 0.01, -0.32),
		"sfx": "paper",
	}

	# 3d. Folded letter with crimson wax seal (Act 3)
	var letter := _build_wax_letter(props_root)
	letter.position = Vector3(0.13, DESK_Y + 0.005, -0.11)
	letter.rotation.y = -0.20
	_attach_clickable(letter, "letter", Vector3(0.0, 0.01, 0.0), Vector3(0.16, 0.04, 0.12))
	refs["wax_letter"] = letter
	refs["props"]["letter"] = {
		"node": letter,
		"focus_pos": Vector3(0.11, 1.06, 0.28),
		"focus_target": Vector3(0.13, DESK_Y + 0.01, -0.11),
		"sfx": "paper",
	}

	# 3e. Tactile 3D Polaroid photo card resting near the journal (Route 1 emotional 2D-in-3D moment)
	var polaroid := _build_polaroid_card(props_root)
	polaroid.position = Vector3(-0.34, DESK_Y + 0.004, -0.24)
	polaroid.rotation = Vector3(0.0, 0.34, 0.0)
	_attach_clickable(polaroid, "polaroid", Vector3(0.0, 0.01, 0.0), Vector3(0.13, 0.03, 0.16))
	refs["props"]["polaroid"] = {
		"node": polaroid,
		"focus_pos": Vector3(-0.28, 1.06, 0.06),
		"focus_target": Vector3(-0.34, DESK_Y + 0.01, -0.24),
		"sfx": "paper",
	}

	# 4. Sunbeams streaming through window (Acts 2 & 3)
	var sunbeams := Node3D.new()
	sunbeams.name = "WindowSunbeams"
	var sunbeam_mat := ShaderMaterial.new()
	sunbeam_mat.shader = load("res://shaders/light_shaft.gdshader")
	sunbeam_mat.set_shader_parameter("beam_color", Color(1.0, 0.84, 0.56, 1.0))
	sunbeam_mat.set_shader_parameter("intensity", 0.0)
	sunbeam_mat.set_shader_parameter("softness", 1.8)
	for x_off in [-0.36, 0.34]:
		var beam := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.24
		bm.bottom_radius = 0.52
		bm.height = 2.05
		bm.radial_segments = 18
		bm.cap_top = false
		bm.cap_bottom = false
		beam.mesh = bm
		beam.material_override = sunbeam_mat
		beam.position = Vector3(x_off, 1.38, -0.34)
		beam.rotation = Vector3(0.68, 0.0, -0.18)
		sunbeams.add_child(beam)
	root.add_child(sunbeams)
	refs["sunbeam_mat"] = sunbeam_mat

	# 5. Drifting dust motes + Act 2 warm glimmer particles
	var dust := _make_dust_particles()
	root.add_child(dust)
	refs["dust_particles"] = dust

	var glimmers := _make_glimmer_particles()
	root.add_child(glimmers)
	refs["glimmer_particles"] = glimmers

	# 6. WorldEnvironment + Exterior DirectionalLight3D (Moon / Sunset / Morning Sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := PanoramaSkyMaterial.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.28
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.35
	env.fog_enabled = true
	env.fog_light_color = Color(0.18, 0.24, 0.34)
	env.fog_density = 0.045
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.05
	env.adjustment_contrast = 1.04

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	root.add_child(world_env)
	refs["world_env"] = world_env
	refs["env"] = env
	refs["sky_mat"] = sky_mat

	var sun := DirectionalLight3D.new()
	sun.name = "WindowSunLight"
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.light_energy = 0.55
	sun.light_color = Color(0.55, 0.68, 0.92)
	sun.rotation_degrees = Vector3(-28.0, -162.0, 0.0)
	root.add_child(sun)
	refs["sun_light"] = sun

	# Subtle warm rim fill from camera side so dark areas keep detail (no crushed black)
	var room_fill := OmniLight3D.new()
	room_fill.name = "RoomSoftFill"
	room_fill.position = Vector3(0.25, 1.75, 1.45)
	room_fill.light_color = Color(0.75, 0.80, 0.90)
	room_fill.light_energy = 0.32
	room_fill.omni_range = 5.5
	room_fill.shadow_enabled = false
	root.add_child(room_fill)
	refs["room_fill"] = room_fill

	return refs


static func _make_pbr_mat(
	albedo_path: String,
	normal_path: String,
	rough_path: String,
	ao_path: String,
	uv_scale: Vector3,
	tint: Color
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	if ResourceLoader.exists(albedo_path):
		mat.albedo_texture = load(albedo_path)
	if ResourceLoader.exists(normal_path):
		mat.normal_enabled = true
		mat.normal_texture = load(normal_path)
		mat.normal_scale = 0.65
	if ResourceLoader.exists(rough_path):
		mat.roughness_texture = load(rough_path)
	if ResourceLoader.exists(ao_path):
		mat.ao_enabled = true
		mat.ao_texture = load(ao_path)
		mat.ao_light_affect = 0.55
	mat.uv1_scale = uv_scale
	return mat


static func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _spawn_gltf(
	parent: Node3D,
	node_name: String,
	scene_path: String,
	pos: Vector3,
	scale_vec: Vector3,
	rot_rad: Vector3
) -> Node3D:
	var wrapper := Node3D.new()
	wrapper.name = node_name
	wrapper.position = pos
	wrapper.scale = scale_vec
	wrapper.rotation = rot_rad
	var packed: PackedScene = load(scene_path)
	if packed != null:
		var inst := packed.instantiate()
		wrapper.add_child(inst)
	parent.add_child(wrapper)
	return wrapper


static func _attach_clickable(parent: Node3D, prop_id: String, offset: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "ClickBody_" + prop_id
	body.set_meta("prop_id", prop_id)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = offset
	body.add_child(shape)
	parent.add_child(body)


static func _build_journal(parent: Node3D, leather_mat: StandardMaterial3D) -> Node3D:
	var node := Node3D.new()
	node.name = "SoulJournal"
	parent.add_child(node)

	# Leather back cover
	_add_box(node, "Cover", Vector3(0.30, 0.008, 0.21), Vector3(0.0, 0.004, 0.0), leather_mat)

	# Cream paper base blocks
	var base_page_mat := StandardMaterial3D.new()
	base_page_mat.albedo_color = Color(0.95, 0.91, 0.83)
	base_page_mat.roughness = 0.88

	# Left and right slightly angled open pages
	var left_page := _add_box(node, "LeftPage", Vector3(0.138, 0.008, 0.194), Vector3(-0.071, 0.012, 0.0), base_page_mat)
	left_page.rotation.z = -0.04
	var right_page := _add_box(node, "RightPage", Vector3(0.138, 0.008, 0.194), Vector3(0.071, 0.012, 0.0), base_page_mat)
	right_page.rotation.z = 0.04

	# Crisp upright watercolor spread quads resting flush on the open pages (toned albedo prevents lamp blowout)
	if ResourceLoader.exists("res://assets/textures/route1/journal_left.jpg"):
		var lmat := StandardMaterial3D.new()
		lmat.albedo_texture = load("res://assets/textures/route1/journal_left.jpg")
		lmat.albedo_color = Color(0.56, 0.54, 0.51)
		lmat.roughness = 0.94
		var lq := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.136, 0.192)
		lq.mesh = qm
		lq.material_override = lmat
		lq.position = Vector3(0.0, 0.0046, 0.0)
		lq.rotation.x = -PI * 0.5
		left_page.add_child(lq)
	if ResourceLoader.exists("res://assets/textures/route1/journal_right.jpg"):
		var rmat := StandardMaterial3D.new()
		rmat.albedo_texture = load("res://assets/textures/route1/journal_right.jpg")
		rmat.albedo_color = Color(0.56, 0.54, 0.51)
		rmat.roughness = 0.94
		var rq := MeshInstance3D.new()
		var qm2 := QuadMesh.new()
		qm2.size = Vector2(0.136, 0.192)
		rq.mesh = qm2
		rq.material_override = rmat
		rq.position = Vector3(0.0, 0.0046, 0.0)
		rq.rotation.x = -PI * 0.5
		right_page.add_child(rq)

	# Terracotta bookmark ribbon
	var ribbon_mat := StandardMaterial3D.new()
	ribbon_mat.albedo_color = Color(0.72, 0.26, 0.22)
	ribbon_mat.roughness = 0.75
	_add_box(node, "Ribbon", Vector3(0.010, 0.002, 0.235), Vector3(0.002, 0.016, 0.015), ribbon_mat)

	# Slim wooden pen resting next to journal
	var pen_mat := StandardMaterial3D.new()
	pen_mat.albedo_color = Color(0.24, 0.20, 0.19)
	pen_mat.roughness = 0.35
	pen_mat.metallic = 0.2
	var pen := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.0045
	pm.bottom_radius = 0.0045
	pm.height = 0.145
	pen.mesh = pm
	pen.rotation = Vector3(PI * 0.5, 0.22, 0.0)
	pen.position = Vector3(0.185, 0.006, 0.02)
	pen.material_override = pen_mat
	node.add_child(pen)

	return node



static func _build_phone(parent: Node3D) -> Dictionary:
	var node := Node3D.new()
	node.name = "FaceDownPhone"
	parent.add_child(node)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.12, 0.13, 0.16)
	body_mat.roughness = 0.26
	body_mat.metallic = 0.55
	_add_box(node, "PhoneBody", Vector3(0.074, 0.008, 0.152), Vector3(0.0, 0.004, 0.0), body_mat)

	# Small rear camera bump
	var cam_mat := StandardMaterial3D.new()
	cam_mat.albedo_color = Color(0.06, 0.06, 0.08)
	cam_mat.roughness = 0.12
	cam_mat.metallic = 0.75
	_add_box(node, "CameraBump", Vector3(0.026, 0.003, 0.028), Vector3(-0.018, 0.009, -0.052), cam_mat)

	# Subtle screen notification bleed glow underneath the face-down phone
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(0.55, 0.78, 1.0)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(0.45, 0.72, 1.0)
	glow_mat.emission_energy_multiplier = 2.6
	_add_box(node, "ScreenEdgeGlow", Vector3(0.078, 0.002, 0.156), Vector3(0.0, 0.0005, 0.0), glow_mat)

	var light := OmniLight3D.new()
	light.name = "PhoneBleedLight"
	light.position = Vector3(0.0, 0.025, 0.0)
	light.light_color = Color(0.48, 0.72, 1.0)
	light.light_energy = 0.35
	light.omni_range = 0.42
	light.shadow_enabled = false
	node.add_child(light)

	return {"node": node, "glow_mat": glow_mat, "light": light}


static func _build_sticky_note(parent: Node3D) -> Node3D:
	var node := Node3D.new()
	node.name = "StickyNote"
	parent.add_child(node)

	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	img.fill(Color(0.98, 0.90, 0.62))
	for row in range(3):
		var y := 34 + row * 24
		for x in range(22, 102 - row * 12):
			if (x + row * 3) % 7 != 0:
				img.set_pixel(x, y, Color(0.32, 0.26, 0.18))
				img.set_pixel(x, y + 1, Color(0.32, 0.26, 0.18))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.roughness = 0.86
	_add_box(node, "NotePaper", Vector3(0.088, 0.002, 0.088), Vector3.ZERO, mat)
	return node



static func _build_wax_letter(parent: Node3D) -> Node3D:
	var node := Node3D.new()
	node.name = "WaxSealedLetter"
	parent.add_child(node)

	var env_mat := StandardMaterial3D.new()
	env_mat.albedo_color = Color(0.95, 0.91, 0.82)
	env_mat.roughness = 0.84
	_add_box(node, "EnvelopeBody", Vector3(0.145, 0.006, 0.095), Vector3(0.0, 0.003, 0.0), env_mat)

	var wax_mat := StandardMaterial3D.new()
	wax_mat.albedo_color = Color(0.72, 0.17, 0.19)
	wax_mat.roughness = 0.34
	wax_mat.metallic_specular = 0.65
	var wax := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.014
	cm.bottom_radius = 0.016
	cm.height = 0.005
	wax.mesh = cm
	wax.position = Vector3(0.0, 0.007, 0.004)
	wax.material_override = wax_mat
	node.add_child(wax)
	return node


static func _build_polaroid_card(parent: Node3D) -> Node3D:
	var node := Node3D.new()
	node.name = "PolaroidPhoto"
	parent.add_child(node)

	var paper_mat := StandardMaterial3D.new()
	paper_mat.albedo_color = Color(0.64, 0.61, 0.56)
	paper_mat.roughness = 0.88
	_add_box(node, "CardBorder", Vector3(0.105, 0.0025, 0.132), Vector3.ZERO, paper_mat)

	if ResourceLoader.exists("res://assets/textures/route1/portrait.jpg"):
		var photo_mat := StandardMaterial3D.new()
		photo_mat.albedo_texture = load("res://assets/textures/route1/portrait.jpg")
		photo_mat.albedo_color = Color(0.58, 0.56, 0.54)
		photo_mat.roughness = 0.55
		var pq := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.090, 0.098)
		pq.mesh = qm
		pq.material_override = photo_mat
		pq.position = Vector3(0.0, 0.0018, -0.009)
		pq.rotation.x = -PI * 0.5
		node.add_child(pq)
	return node


static func _make_steam_particles(pos: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "TeaSteam"
	p.position = pos
	p.amount = 14
	p.lifetime = 2.6
	p.preprocess = 1.2
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 18.0
	p.gravity = Vector3(0.015, 0.02, 0.0)
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.09
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.035
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.06, 0.06)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = _make_soft_circle_tex(Color(1.0, 0.96, 0.90, 0.24))
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mesh.material = mat
	p.mesh = mesh
	return p


static func _make_dust_particles() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "WarmDustMotes"
	p.position = Vector3(-0.08, 1.18, -0.18)
	p.amount = 36
	p.lifetime = 6.5
	p.preprocess = 3.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.72, 0.42, 0.48)
	p.direction = Vector3(0.2, 0.4, 0.0)
	p.spread = 120.0
	p.gravity = Vector3(0.0, 0.002, 0.0)
	p.initial_velocity_min = 0.012
	p.initial_velocity_max = 0.032
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.014, 0.014)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = _make_soft_circle_tex(Color(1.0, 0.88, 0.64, 0.55))
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mesh.material = mat
	p.mesh = mesh
	return p


static func _make_glimmer_particles() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Act2Glimmers"
	p.position = Vector3(0.08, 1.02, -0.12)
	p.amount = 16
	p.lifetime = 4.2
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.55, 0.24, 0.30)
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 80.0
	p.gravity = Vector3(0.0, 0.005, 0.0)
	p.initial_velocity_min = 0.02
	p.initial_velocity_max = 0.05
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.032, 0.032)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = _make_soft_circle_tex(Color(1.0, 0.82, 0.45, 0.90))
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mesh.material = mat
	p.mesh = mesh
	return p


static func _make_soft_circle_tex(tint: Color) -> ImageTexture:
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var center := Vector2(float(sz) * 0.5, float(sz) * 0.5)
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(center) / (float(sz) * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * tint.a
			img.set_pixel(x, y, Color(tint.r, tint.g, tint.b, a))
	return ImageTexture.create_from_image(img)
