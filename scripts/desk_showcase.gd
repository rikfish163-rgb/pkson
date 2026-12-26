extends Node3D

## Main controller for the 4-Act Cozy 3D Desk & Window Showcase ("十八天书桌").
## Supports smooth HDRI/lighting/fog/rain/audio transitions across all 4 Acts,
## interactive 3D prop inspection, real-time mirror mist wiping, and automated
## screenshot capture via `--capture-shots=<dir>`.

const ACT_PRESETS := [
	{
		"title": "序幕 · Day 1 · 冷灰雨夜",
		"subtitle": "点击桌面痛感静物或长按陪伴 · 按 1-4 切换幕次",
		"caption": "今晚，他连解释自己为什么累都觉得费力。桌上有几件静物，你先看见了哪一件？",
		"hint": "窗外细雨微落 · 手机翻扣在桌 · 可点台灯/手账/茶杯/镜子",
		"hdri": "res://assets/hdris/dikhololo_night_1k.hdr",
		"sky_energy": 0.68,
		"ambient_contrib": 0.45,
		"sun_color": Color(0.48, 0.64, 0.92),
		"sun_energy": 0.38,
		"sun_rot": Vector3(-26.0, -162.0, 0.0),
		"fog_color": Color(0.10, 0.14, 0.21),
		"fog_density": 0.045,
		"exposure": 0.94,
		"lamp_default": true,
		"lamp_energy": 1.65,
		"lamp_cone": 0.15,
		"rain": 0.92,
		"window_fog": 0.36,
		"sunbeam": 0.0,
		"sunbeam_color": Color(0.65, 0.78, 1.0, 1.0),
		"phone_glow": 2.4,
		"sticky_visible": false,
		"letter_visible": false,
		"glimmers": false,
		"mirror_fog": 0.35,
		"room_fill_color": Color(0.42, 0.52, 0.68),
		"room_fill_energy": 0.22,
		"ambient_audio": "res://assets/audio/ambient/rain_night_loop.ogg",
	},
	{
		"title": "幕 1 · Day 4 · 暖黄台灯（自爱）",
		"subtitle": "点击镜子拉近后，直接用鼠标/手指在镜面上擦散雾气",
		"caption": "第四天。那一页没有改完，但暖黄台灯还亮着。擦开镜面一角雾气，看看桌角留下的便签。",
		"hint": "在右侧镜面上滑动涂擦，擦散 35% 雾气即显影",
		"hdri": "res://assets/hdris/cayley_interior_1k.hdr",
		"sky_energy": 0.42,
		"ambient_contrib": 0.48,
		"sun_color": Color(0.76, 0.64, 0.54),
		"sun_energy": 0.22,
		"sun_rot": Vector3(-22.0, -165.0, 0.0),
		"fog_color": Color(0.16, 0.12, 0.09),
		"fog_density": 0.032,
		"exposure": 0.95,
		"lamp_default": true,
		"lamp_energy": 2.45,
		"lamp_cone": 0.20,
		"rain": 0.10,
		"window_fog": 0.18,
		"sunbeam": 0.0,
		"sunbeam_color": Color(1.0, 0.80, 0.50, 1.0),
		"phone_glow": 0.35,
		"sticky_visible": true,
		"letter_visible": false,
		"glimmers": false,
		"mirror_fog": 0.92,
		"room_fill_color": Color(0.84, 0.68, 0.52),
		"room_fill_energy": 0.28,
		"ambient_audio": "res://assets/audio/ambient/room_warm_loop.ogg",
	},
	{
		"title": "幕 2 · Day 11 · 黄昏余晖（被爱）",
		"subtitle": "跨周桌面余波已生效 · 空气中浮现可拾取的微光",
		"caption": "第十一天。斜阳穿过窗框照在温热茶杯与卷角便签上，她问要不要带饭，没有催你回消息。",
		"hint": "点按温茶、便签或手账，查看被记住的原话余波",
		"hdri": "res://assets/hdris/belfast_sunset_puresky_1k.hdr",
		"sky_energy": 0.85,
		"ambient_contrib": 0.58,
		"sun_color": Color(1.0, 0.64, 0.34),
		"sun_energy": 1.45,
		"sun_rot": Vector3(-19.0, -158.0, 0.0),
		"fog_color": Color(0.42, 0.28, 0.20),
		"fog_density": 0.022,
		"exposure": 0.92,
		"lamp_default": true,
		"lamp_energy": 1.15,
		"lamp_cone": 0.08,
		"rain": 0.0,
		"window_fog": 0.03,
		"sunbeam": 0.18,
		"sunbeam_color": Color(1.0, 0.72, 0.38, 1.0),
		"phone_glow": 0.0,
		"sticky_visible": true,
		"letter_visible": false,
		"glimmers": true,
		"mirror_fog": 0.12,
		"room_fill_color": Color(0.92, 0.74, 0.58),
		"room_fill_energy": 0.30,
		"ambient_audio": "res://assets/audio/ambient/room_warm_loop.ogg",
	},
	{
		"title": "终幕 · Day 18 · 晴朗晨光（去爱）",
		"subtitle": "桌上放着折好的蜡封信笺 · 点击手账回顾十八天",
		"caption": "第十八天。晴朗晨光照亮窗边新叶，折笺盖好蜡印：「今天吃了什么，不用急着回。」",
		"hint": "点击蜡封信笺或《划改手账》查看终幕三栏回顾",
		"hdri": "res://assets/hdris/kloofendal_misty_morning_puresky_1k.hdr",
		"sky_energy": 0.52,
		"ambient_contrib": 0.54,
		"sun_color": Color(1.0, 0.93, 0.80),
		"sun_energy": 1.18,
		"sun_rot": Vector3(-28.0, -166.0, 0.0),
		"fog_color": Color(0.68, 0.76, 0.84),
		"fog_density": 0.008,
		"exposure": 0.82,
		"lamp_default": false,
		"lamp_energy": 0.0,
		"lamp_cone": 0.0,
		"rain": 0.0,
		"window_fog": 0.0,
		"sunbeam": 0.14,
		"sunbeam_color": Color(1.0, 0.95, 0.82, 1.0),
		"phone_glow": 0.0,
		"sticky_visible": true,
		"letter_visible": true,
		"glimmers": false,
		"mirror_fog": 0.05,
		"room_fill_color": Color(0.88, 0.92, 0.96),
		"room_fill_energy": 0.24,
		"ambient_audio": "res://assets/audio/ambient/morning_breeze_loop.ogg",
	},
]

const PROP_CAPTIONS := {
	"lamp": ["暖黄台灯", "拉亮一盏低饱和的暖灯，让这一小块桌面先安静下来。"],
	"tea": ["温水茶具", "把桌边凉掉的杯子换成了温水，先暖一暖手。"],
	"plant": ["窗边绿植", "窗台上的叶片在光里微微晃动，日子还在往前走。"],
	"clock": ["桌面闹钟", "时间没有催你交出完美答卷，今夜可以先停在这里。"],
	"mirror": ["雾气镜面", "直接在镜面上拖动手指或鼠标，擦散一角雾气即可显影。"],
	"parcel": ["墙角纸盒", "落了点灰的旧包裹，压在心里的事今晚不必急着拆开。"],
	"journal": ["《划改手账》", "已翻开本地主权手账预览，真实原话与桌面物件一一对应。"],
	"phone": ["翻扣手机", "把不断弹出红点的手机屏幕扣过去，今晚暂时不回消息。"],
	"sticky": ["桌角便签", "「今晚先这样，明天再改。」边角已经微微碰卷。"],
	"letter": ["蜡封折笺", "「今天吃了什么，不用急着回。」可带回现实，亦可暂存抽屉。"],
	"polaroid": ["桌面拍立得", "一张留有暖灯余温的旧照，不必完美，也能被好好记住。"],
}

var _refs: Dictionary = {}
var _camera: Camera3D
var _hud: DeskHud
var _ambient_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _sfx_map: Dictionary = {}

var _current_act: int = 0
var _lamp_on: bool = true
var _is_muted: bool = false
var _tea_nudged: bool = false

# Camera orbit & focus state
var _orbit_yaw: float = 0.0
var _orbit_pitch: float = -0.14
var _focused_prop: String = ""
var _cam_target_pos: Vector3 = Vector3(0.0, 1.38, 1.32)
var _cam_target_look: Vector3 = Vector3(0.0, 1.02, -0.34)
var _is_dragging: bool = false
var _is_wiping_mirror: bool = false
var _drag_moved: float = 0.0
var _press_pos: Vector2 = Vector2.ZERO
var _wiped_notified: bool = false
var _time_acc: float = 0.0


func _ready() -> void:
	_refs = DeskRoomBuilder.build_scene(self)
	_setup_camera()
	_setup_audio()
	_setup_hud()
	_apply_act(0, true)

	# Check optional automated screenshot capture mode: --capture-shots=<dir> or --capture-route1=<dir>
	var route1_dir := _parse_arg_value("--capture-route1=")
	if not route1_dir.is_empty():
		call_deferred("_run_route1_capture", route1_dir)
		return
	var capture_dir := _parse_arg_value("--capture-shots=")
	if not capture_dir.is_empty():
		call_deferred("_run_capture_sequence", capture_dir)


func _setup_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "ShowcaseCamera"
	_camera.near = 0.05
	_camera.far = 40.0
	_camera.fov = _compute_adaptive_fov()
	add_child(_camera)
	_reset_camera_targets()
	_camera.global_position = _cam_target_pos
	_camera.look_at(_cam_target_look, Vector3.UP)


func _compute_adaptive_fov() -> float:
	var vp := get_viewport().get_visible_rect().size
	var aspect := vp.x / maxf(vp.y, 1.0)
	# Wider vertical FOV on portrait mobile so the whole desk + window stay framed cleanly
	return 56.0 if aspect < 0.85 else 44.0


func _setup_audio() -> void:
	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.name = "AmbientPlayer"
	_ambient_player.volume_db = -8.0
	add_child(_ambient_player)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "SfxPlayer"
	_sfx_player.volume_db = -4.0
	add_child(_sfx_player)

	_sfx_map = {
		"lamp": load("res://assets/audio/ambient/sfx_lamp_click.ogg"),
		"ceramic": load("res://assets/audio/ambient/sfx_ceramic_tap.ogg"),
		"paper": load("res://assets/audio/ambient/sfx_paper_rustle.ogg"),
	}


func _setup_hud() -> void:
	_hud = DeskHud.new()
	_hud.name = "DeskHud"
	add_child(_hud)
	_hud.act_selected.connect(func(idx: int): _apply_act(idx, false))
	_hud.lamp_toggled.connect(_toggle_lamp)
	_hud.reset_view_pressed.connect(_reset_camera_targets)
	_hud.journal_toggled.connect(func():
		_play_sfx("paper")
		_hud.toggle_journal()
	)
	_hud.mute_toggled.connect(_toggle_mute)


func _process(delta: float) -> void:
	_time_acc += delta
	_camera.fov = lerpf(_camera.fov, _compute_adaptive_fov(), minf(1.0, delta * 5.0))

	# Gentle breathing micro-motion + smooth camera glide
	var desired_pos := _cam_target_pos
	var desired_look := _cam_target_look
	if _focused_prop.is_empty():
		var vp := get_viewport().get_visible_rect().size
		var portrait := (vp.x / maxf(vp.y, 1.0)) < 0.85
		var radius := 1.88 if portrait else 1.62
		var base_y := 1.44 if portrait else 1.38
		desired_look = Vector3(0.0, 1.03, -0.34)
		desired_pos = desired_look + Vector3(
			sin(_orbit_yaw) * radius,
			(base_y - desired_look.y) - _orbit_pitch * 0.95,
			cos(_orbit_yaw) * radius
		)

	desired_pos.y += sin(_time_acc * 0.75) * 0.006
	_camera.global_position = _camera.global_position.lerp(desired_pos, minf(1.0, delta * 6.5))
	_camera.look_at(_camera.global_position.lerp(desired_look, 0.9999), Vector3.UP)
	_camera.look_at(desired_look, Vector3.UP)

	# Subtle phone notification pulse in Act 0
	var preset: Dictionary = ACT_PRESETS[_current_act]
	var base_phone_glow: float = preset["phone_glow"]
	if base_phone_glow > 0.01:
		var pulse := 0.55 + 0.45 * sin(_time_acc * 2.1)
		var gmat: StandardMaterial3D = _refs["phone_glow_mat"]
		var plight: OmniLight3D = _refs["phone_light"]
		gmat.emission_energy_multiplier = base_phone_glow * pulse
		plight.light_energy = 0.28 * pulse

	# Gentle curtain breeze sway
	var curtains: Node3D = _refs["curtains"]
	if curtains != null:
		var breeze := 0.022 if _current_act == 3 else 0.009
		curtains.rotation.z = sin(_time_acc * 0.9) * breeze


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1:
				_apply_act(0, false)
			KEY_2:
				_apply_act(1, false)
			KEY_3:
				_apply_act(2, false)
			KEY_4:
				_apply_act(3, false)
			KEY_L:
				_toggle_lamp()
			KEY_R, KEY_ESCAPE:
				_reset_camera_targets()
			KEY_J:
				_play_sfx("paper")
				_hud.toggle_journal()
			KEY_M:
				_toggle_mute()

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_is_dragging = true
			_drag_moved = 0.0
			_press_pos = event.position
			_is_wiping_mirror = _try_wipe_mirror_at(event.position)
		else:
			if _is_dragging and not _is_wiping_mirror and _drag_moved < 10.0:
				_try_click_prop(event.position)
			_is_dragging = false
			_is_wiping_mirror = false
	elif event is InputEventMouseMotion and _is_dragging:
		_drag_moved += event.relative.length()
		if _is_wiping_mirror:
			_try_wipe_mirror_at(event.position)
		elif _focused_prop.is_empty():
			_orbit_yaw = clampf(_orbit_yaw - event.relative.x * 0.0042, -0.52, 0.52)
			_orbit_pitch = clampf(_orbit_pitch + event.relative.y * 0.0028, -0.32, 0.16)
		else:
			# Allow subtle mirror wipe if focused on mirror
			if _focused_prop == "mirror" and _try_wipe_mirror_at(event.position):
				_is_wiping_mirror = true


func _apply_act(act_idx: int, instant: bool) -> void:
	_current_act = clampi(act_idx, 0, ACT_PRESETS.size() - 1)
	var p: Dictionary = ACT_PRESETS[_current_act]
	var dur := 0.01 if instant else 0.95

	# Swap panoramic HDRI sky
	var sky_mat: PanoramaSkyMaterial = _refs["sky_mat"]
	if ResourceLoader.exists(p["hdri"]):
		sky_mat.panorama = load(p["hdri"])

	var env: Environment = _refs["env"]
	var sun: DirectionalLight3D = _refs["sun_light"]
	var room_fill: OmniLight3D = _refs["room_fill"]
	var rain_mat: ShaderMaterial = _refs["rain_mat"]
	var sunbeam_mat: ShaderMaterial = _refs["sunbeam_mat"]
	var mirror_fog_mat: ShaderMaterial = _refs["mirror_fog_mat"]

	_lamp_on = p["lamp_default"]
	_hud.set_lamp_status(_lamp_on)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_SINE)
	tw.set_ease(Tween.EASE_IN_OUT)

	tw.tween_property(env, "background_energy_multiplier", p["sky_energy"], dur)
	tw.tween_property(env, "ambient_light_sky_contribution", p["ambient_contrib"], dur)
	tw.tween_property(env, "fog_light_color", p["fog_color"], dur)
	tw.tween_property(env, "fog_density", p["fog_density"], dur)
	tw.tween_property(env, "tonemap_exposure", p["exposure"], dur)

	tw.tween_property(sun, "light_color", p["sun_color"], dur)
	tw.tween_property(sun, "light_energy", p["sun_energy"], dur)
	tw.tween_property(sun, "rotation_degrees", p["sun_rot"], dur)

	tw.tween_property(room_fill, "light_color", p["room_fill_color"], dur)
	tw.tween_property(room_fill, "light_energy", p["room_fill_energy"], dur)

	_tween_shader_float(tw, rain_mat, "rain_amount", p["rain"], dur)
	_tween_shader_float(tw, rain_mat, "fog_amount", p["window_fog"], dur)
	_tween_shader_float(tw, sunbeam_mat, "intensity", p["sunbeam"], dur)
	sunbeam_mat.set_shader_parameter("beam_color", p["sunbeam_color"])
	_tween_shader_float(tw, mirror_fog_mat, "fog_density", p["mirror_fog"], dur)

	# Reset mirror mist when entering Act 1 so user can wipe fresh fog
	if _current_act == 1:
		_reset_mirror_wipe_mask()

	_apply_lamp_visuals(dur)

	# Cross-week desktop prop continuity
	var sticky: Node3D = _refs["sticky_note"]
	var letter: Node3D = _refs["wax_letter"]
	var glimmers: CPUParticles3D = _refs["glimmer_particles"]
	sticky.visible = p["sticky_visible"]
	letter.visible = p["letter_visible"]
	glimmers.emitting = p["glimmers"]

	# Phone glow baseline
	var gmat: StandardMaterial3D = _refs["phone_glow_mat"]
	var plight: OmniLight3D = _refs["phone_light"]
	if p["phone_glow"] <= 0.01:
		gmat.emission_energy_multiplier = 0.0
		plight.light_energy = 0.0

	_switch_ambient_audio(p["ambient_audio"])
	_hud.set_act_state(_current_act, p["title"], p["subtitle"], p["caption"], p["hint"])


func _apply_lamp_visuals(dur: float) -> void:
	var p: Dictionary = ACT_PRESETS[_current_act]
	var target_spot := float(p["lamp_energy"]) if _lamp_on else 0.0
	if _lamp_on and target_spot < 1.1:
		target_spot = 1.85
	var target_cone := float(p["lamp_cone"]) if _lamp_on else 0.0
	if _lamp_on and target_cone < 0.06:
		target_cone = 0.12
	var target_fill := 0.30 if _lamp_on else 0.0
	var target_bulb := 2.1 if _lamp_on else 0.0

	var spot: SpotLight3D = _refs["lamp_spot"]
	var fill: OmniLight3D = _refs["lamp_fill"]
	var bulb_mat: StandardMaterial3D = _refs["bulb_mat"]
	var cone_mat: ShaderMaterial = _refs["lamp_cone_mat"]

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(spot, "light_energy", target_spot, dur)
	tw.tween_property(fill, "light_energy", target_fill, dur)
	tw.tween_property(bulb_mat, "emission_energy_multiplier", target_bulb, dur)
	_tween_shader_float(tw, cone_mat, "intensity", target_cone, dur)


func _toggle_lamp() -> void:
	_lamp_on = not _lamp_on
	_play_sfx("lamp")
	_hud.set_lamp_status(_lamp_on)
	_apply_lamp_visuals(0.28)
	_hud.show_caption(
		"台灯亮起，暖黄光圈落回书桌。" if _lamp_on else "台灯熄灭，房间只剩窗外自然天光。"
	)


func _toggle_mute() -> void:
	_is_muted = not _is_muted
	var bus_idx := AudioServer.get_bus_index("Master")
	if bus_idx >= 0:
		AudioServer.set_bus_mute(bus_idx, _is_muted)
	_hud.set_mute_status(_is_muted)


func _switch_ambient_audio(path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var stream = load(path)
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	if _ambient_player.stream == stream and _ambient_player.playing:
		return
	_ambient_player.stream = stream
	_ambient_player.play()


func _play_sfx(key: String) -> void:
	if _sfx_map.has(key) and _sfx_map[key] != null:
		_sfx_player.stream = _sfx_map[key]
		_sfx_player.play()


func _reset_camera_targets() -> void:
	_focused_prop = ""
	_orbit_yaw = 0.0
	_orbit_pitch = -0.14


func _try_click_prop(screen_pos: Vector2) -> void:
	var hit := _raycast(screen_pos)
	if hit.is_empty():
		if not _focused_prop.is_empty():
			_reset_camera_targets()
		return
	var collider: Object = hit["collider"]
	if collider is Node and collider.has_meta("prop_id"):
		var prop_id: String = collider.get_meta("prop_id")
		_focus_prop(prop_id)


func _focus_prop(prop_id: String) -> void:
	var props: Dictionary = _refs["props"]
	if not props.has(prop_id):
		return
	var info: Dictionary = props[prop_id]
	_focused_prop = prop_id
	_cam_target_pos = info["focus_pos"]
	_cam_target_look = info["focus_target"]
	_play_sfx(info.get("sfx", "paper"))

	# Prop-specific tactile micro-feedback
	if prop_id == "lamp":
		_toggle_lamp()
		return
	elif prop_id == "tea":
		_tea_nudged = not _tea_nudged
		var tea_node: Node3D = info["node"]
		var base_pos: Vector3 = info["base_pos"]
		var target := base_pos + (Vector3(-0.08, 0.0, 0.07) if _tea_nudged else Vector3.ZERO)
		create_tween().tween_property(tea_node, "position", target, 0.45).set_trans(Tween.TRANS_SINE)
	elif prop_id == "journal":
		_hud.toggle_journal()
	elif prop_id == "plant":
		var plant_node: Node3D = info["node"]
		var tw := create_tween()
		tw.tween_property(plant_node, "rotation:z", 0.05, 0.18)
		tw.tween_property(plant_node, "rotation:z", -0.03, 0.22)
		tw.tween_property(plant_node, "rotation:z", 0.0, 0.25)

	if PROP_CAPTIONS.has(prop_id):
		var pair: Array = PROP_CAPTIONS[prop_id]
		_hud.show_caption(pair[1], "正在凝视：%s · 点击空白处或按 R 复位视角" % pair[0])


func _try_wipe_mirror_at(screen_pos: Vector2) -> bool:
	var hit := _raycast(screen_pos)
	if hit.is_empty():
		return false
	var collider: Object = hit["collider"]
	if not (collider is Node and collider.has_meta("is_mirror_wipe")):
		return false
	var quad: MeshInstance3D = _refs["mirror_fog_quad"]
	var local_hit: Vector3 = quad.to_local(hit["position"])
	var qsize: Vector2 = (quad.mesh as QuadMesh).size
	var u := clampf(local_hit.x / qsize.x + 0.5, 0.0, 1.0)
	var v := clampf(0.5 - local_hit.y / qsize.y, 0.0, 1.0)
	_paint_mirror_wipe(Vector2(u, v), 7.5)
	return true


func _paint_mirror_wipe(uv: Vector2, radius_px: float) -> void:
	var img: Image = _refs["mirror_wipe_img"]
	var tex: ImageTexture = _refs["mirror_wipe_tex"]
	var cx := uv.x * float(img.get_width())
	var cy := uv.y * float(img.get_height())
	var r := int(ceilf(radius_px))
	for y in range(maxi(0, int(cy) - r), mini(img.get_height(), int(cy) + r + 1)):
		for x in range(maxi(0, int(cx) - r), mini(img.get_width(), int(cx) + r + 1)):
			var d := Vector2(float(x) - cx, float(y) - cy).length()
			if d < radius_px:
				var falloff := smoothstep(radius_px, radius_px * 0.25, d)
				var cur := img.get_pixel(x, y).r
				var nxt := maxf(0.0, cur - falloff * 0.65)
				img.set_pixel(x, y, Color(nxt, nxt, nxt, 1.0))
	tex.update(img)

	if not _wiped_notified:
		var cleared := _compute_mirror_cleared_ratio()
		if cleared >= 0.30:
			_wiped_notified = true
			_play_sfx("paper")
			_hud.show_caption(
				"雾散开了一角，桌角那张「明天再改」的便签露了出来。不必擦净整块镜子，这样就够了。",
				"镜面显影完成（已擦散 %d%%）" % int(cleared * 100.0)
			)


func _reset_mirror_wipe_mask() -> void:
	var img: Image = _refs["mirror_wipe_img"]
	var tex: ImageTexture = _refs["mirror_wipe_tex"]
	img.fill(Color(1.0, 1.0, 1.0, 1.0))
	tex.update(img)
	_wiped_notified = false


func _compute_mirror_cleared_ratio() -> float:
	var img: Image = _refs["mirror_wipe_img"]
	var total := float(img.get_width() * img.get_height())
	var clear_sum := 0.0
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			if img.get_pixel(x, y).r < 0.45:
				clear_sum += 1.0
	return clear_sum / maxf(total, 1.0)


func _raycast(screen_pos: Vector2) -> Dictionary:
	var from := _camera.project_ray_origin(screen_pos)
	var to := from + _camera.project_ray_normal(screen_pos) * 12.0
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	return get_world_3d().direct_space_state.intersect_ray(query)


func _tween_shader_float(tw: Tween, mat: ShaderMaterial, param: String, target: float, dur: float) -> void:
	var raw = mat.get_shader_parameter(param)
	var start_val: float = float(raw) if raw != null else target
	tw.tween_method(func(v: float): mat.set_shader_parameter(param, v), start_val, target, dur)


func _parse_arg_value(prefix: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(prefix):
			return arg.substr(prefix.length())
	for arg in OS.get_cmdline_args():
		if arg.begins_with(prefix):
			return arg.substr(prefix.length())
	return ""


func _run_route1_capture(out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	# Shot 1: Act 1 warm desk overview with watercolor journal, Polaroid, and wiped portrait mirror
	_reset_camera_targets()
	_apply_act(1, true)
	for step in range(14):
		var t := float(step) / 13.0
		_paint_mirror_wipe(Vector2(0.28 + t * 0.44, 0.30 + t * 0.38), 11.5)
	for step in range(10):
		var t := float(step) / 9.0
		_paint_mirror_wipe(Vector2(0.32 + t * 0.38, 0.56 - t * 0.22), 10.5)
	for _f in range(12):
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("route1_overview.png"))

	# Shot 2: Mirror close-up showing painted portrait emerging from wiped mist
	_focused_prop = "mirror"
	_cam_target_pos = Vector3(0.28, 1.07, 0.02)
	_cam_target_look = Vector3(0.45, 1.01, -0.46)
	_camera.global_position = _cam_target_pos
	_camera.look_at(_cam_target_look, Vector3.UP)
	_hud.show_caption("雾散开了一角，不必把整块镜子擦净，此刻的你已经够好了。", "路线 1 实机特写 · 3D 擦雾镜面 + Banana 3 柔光肖像")
	for _f in range(10):
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("route1_mirror.png"))

	# Shot 3: Close-up on open watercolor 《划改手账》 + Polaroid photo + tea set
	_focused_prop = "journal"
	_cam_target_pos = Vector3(-0.14, 1.18, 0.28)
	_cam_target_look = Vector3(-0.14, 0.81, -0.17)
	_camera.global_position = _cam_target_pos
	_camera.look_at(_cam_target_look, Vector3.UP)
	_hud.show_caption("第四天。那一页没有改完，热茶还在冒着白气。", "路线 1 实机特写 · 3D 书桌光影 + 水彩手账 & 拍立得")
	for _f in range(10):
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("route1_journal.png"))
	print("[ROUTE1 CAPTURE] Done!")
	get_tree().quit()


func _run_capture_sequence(out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	for i in range(ACT_PRESETS.size()):
		_reset_camera_targets()
		_apply_act(i, true)
		if i == 1:
			# Simulate a gentle diagonal wipe across the mirror for visual QA
			for step in range(9):
				var t := float(step) / 8.0
				_paint_mirror_wipe(Vector2(0.32 + t * 0.42, 0.35 + t * 0.35), 9.0)
		for _f in range(12):
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		var out_path := out_dir.path_join("act_%d.png" % i)
		img.save_png(out_path)
		print("[CAPTURE] Saved ", out_path)
	get_tree().quit()
