class_name LightingDirector
extends Node3D
## 5 相 HDRI + 多光源微缩书房光影状态机（Unpacking × Assemble with Care 暖胶片标杆）。
## 适配 GL Compatibility 桌面与移动端：ACES 色调映射（exposure 0.82–0.96 防过曝发白）、
## 杜绝 #1B1523 暗紫脏影、HDRI 缺失自动回退 BG_COLOR、移动端自动关闭 SSAO 并切换低耗 Glow。

signal phase_changed(phase_id: String, duration: float)

const PHASES: Array[String] = ["night", "lamp", "overcast", "dusk", "morning"]
const DEFAULT_PHASE := "night"
const PALETTE_PATH := "res://scripts/ui/art_palette_tokens.gd"
const HDRI_DIR := "res://assets/hdris/"
const LIGHT_SHAFT_SHADER_PATH := "res://shaders/light_shaft.gdshader"

## ArtPaletteTokens 离线安全兜底表（与 ArtPaletteTokens._PHASE 严格一致，零暗紫 #1B1523）。
const FALLBACK_PALETTE: Dictionary = {
	"night": {
		"bg": Color("101E2E"),
		"sun_color": Color("7BA8D8"),
		"sun_energy": 0.36,
		"lamp_color": Color("FFB870"),
		"lamp_energy": 0.58,
		"wall": Color("1A2838"),
		"hdri": "dikhololo_night_1k.hdr",
	},
	"lamp": {
		"bg": Color("1B1613"),
		"sun_color": Color("9CB0C9"),
		"sun_energy": 0.28,
		"lamp_color": Color("FFB978"),
		"lamp_energy": 1.22,
		"wall": Color("3A2C22"),
		"hdri": "cayley_interior_1k.hdr",
	},
	"overcast": {
		"bg": Color("6E7378"),
		"sun_color": Color("D2D8DE"),
		"sun_energy": 0.68,
		"lamp_color": Color("FFD099"),
		"lamp_energy": 0.52,
		"wall": Color("A9A79F"),
		"hdri": "cayley_interior_1k.hdr",
	},
	"dusk": {
		"bg": Color("8E6254"),
		"sun_color": Color("F0C69E"),
		"sun_energy": 0.78,
		"lamp_color": Color("FFC478"),
		"lamp_energy": 0.44,
		"wall": Color("B58A6E"),
		"hdri": "belfast_sunset_puresky_1k.hdr",
	},
	"morning": {
		"bg": Color("9FB4BA"),
		"sun_color": Color("FFE4B8"),
		"sun_energy": 1.18,
		"lamp_color": Color("FFD89B"),
		"lamp_energy": 0.25,
		"wall": Color("D9DDD2"),
		"hdri": "kloofendal_misty_morning_puresky_1k.hdr",
	},
}

## 5 相物理曝光与微缩光影细化参数（exposure 严格锁在 [0.82, 0.96] 防止棉纸 #F7F1E5 发白过曝）。
const PHASE_PROFILES: Dictionary = {
	"night": {
		"exposure": 0.92,
		"bg_energy": 0.52,
		"ambient_color": Color("1D2E42"),
		"ambient_energy": 0.36,
		"sky_contrib": 0.24,
		"sun_rot_deg": Vector3(-52.0, 24.0, 0.0),
		"bulb_ratio": 0.42,
		"cursor_energy": 0.046,
		"shaft_strength": 0.0,
	},
	"lamp": {
		"exposure": 0.90,
		"bg_energy": 0.42,
		"ambient_color": Color("4B3A2D"),
		"ambient_energy": 0.44,
		"sky_contrib": 0.20,
		"sun_rot_deg": Vector3(-50.0, 22.0, 0.0),
		"bulb_ratio": 0.46,
		"cursor_energy": 0.054,
		"shaft_strength": 0.0,
	},
	"overcast": {
		"exposure": 0.88,
		"bg_energy": 0.50,
		"ambient_color": Color("8D9194"),
		"ambient_energy": 0.43,
		"sky_contrib": 0.28,
		"sun_rot_deg": Vector3(-56.0, 18.0, 0.0),
		"bulb_ratio": 0.36,
		"cursor_energy": 0.038,
		"shaft_strength": 0.08,
	},
	"dusk": {
		"exposure": 0.86,
		"bg_energy": 0.56,
		"ambient_color": Color("9E7358"),
		"ambient_energy": 0.45,
		"sky_contrib": 0.28,
		"sun_rot_deg": Vector3(-34.0, 32.0, 0.0),
		"bulb_ratio": 0.38,
		"cursor_energy": 0.042,
		"shaft_strength": 0.30,
	},
	"morning": {
		"exposure": 0.84,
		"bg_energy": 0.60,
		"ambient_color": Color("B4C4C8"),
		"ambient_energy": 0.48,
		"sky_contrib": 0.30,
		"sun_rot_deg": Vector3(-42.0, -24.0, 0.0),
		"bulb_ratio": 0.28,
		"cursor_energy": 0.032,
		"shaft_strength": 0.22,
	},
}

## 3 片窗前斜射暖光束几何（由 Z≈-0.84 窗框斜洒向书桌面，仅 overcast/dusk/morning 平滑显现）。
const SHAFT_SPECS: Array[Dictionary] = [
	{
		"size": Vector2(0.76, 1.52),
		"pos": Vector3(-0.62, 0.56, -0.46),
		"rot_deg": Vector3(-38.0, 14.0, -6.0),
		"softness": 2.1,
	},
	{
		"size": Vector2(0.92, 1.62),
		"pos": Vector3(0.06, 0.58, -0.44),
		"rot_deg": Vector3(-40.0, 4.0, -2.0),
		"softness": 2.3,
	},
	{
		"size": Vector2(0.72, 1.46),
		"pos": Vector3(0.78, 0.54, -0.48),
		"rot_deg": Vector3(-37.0, -12.0, 5.0),
		"softness": 2.4,
	},
]

const CURSOR_LIGHT_COLOR := Color("DC4233")
const DEFAULT_LAMP_POS := Vector3(-0.87, 0.73, -0.325)
const DEFAULT_LAMP_TARGET := Vector3(0.0, 0.0, 0.04)
const DEFAULT_BULB_POS := Vector3(-0.95, 0.52, -0.48)

var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var lamp_spot: SpotLight3D
var lamp_bulb_light: OmniLight3D
var cursor_light: OmniLight3D

var _env_res: Environment
var _sky: Sky
var _sky_mat: PanoramaSkyMaterial
var _palette_script: GDScript
var _hdri_cache: Dictionary = {}
var _using_hdri_sky: bool = false

var _shaft_root: Node3D
var _shaft_meshes: Array[MeshInstance3D] = []
var _shaft_materials: Array[ShaderMaterial] = []
var _shaft_strength: float = 0.0

var _owned_nodes: Array[Node] = []
var _current_phase: String = DEFAULT_PHASE
var _reduced_motion: bool = false
var _phase_initialized: bool = false

var _lamp_base_energy: float = 0.58
var _bulb_base_energy: float = 0.24
var _lamp_pulse_boost: float = 0.0

var _phase_tween: Tween
var _pulse_tween: Tween


func _enter_tree() -> void:
	_connect_event_bus()


func _ready() -> void:
	_load_palette()
	_ensure_nodes()
	_connect_event_bus()
	if not _phase_initialized:
		set_phase(_current_phase, 0.0)


func _exit_tree() -> void:
	_kill_tweens()
	_disconnect_event_bus()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_kill_tweens()
		for n: Node in _owned_nodes:
			if is_instance_valid(n) and n.get_parent() == null:
				n.free()
		_owned_nodes.clear()
		_shaft_meshes.clear()
		_shaft_materials.clear()
		_hdri_cache.clear()
		_sky = null
		_sky_mat = null
		_env_res = null
		_palette_script = null


# ───────── 公开 API ─────────

## 复用 DeskWorld 既有环境与光源节点；未传入的槽位由本节点自动补齐管理。
func bind_scene_nodes(
	p_world_env: WorldEnvironment,
	p_sun: DirectionalLight3D,
	p_lamp_spot: SpotLight3D,
	p_cursor_light: OmniLight3D = null
) -> void:
	if p_world_env != null and p_world_env != world_env:
		_release_owned_node(world_env)
		world_env = p_world_env
		if world_env.environment != null:
			_env_res = world_env.environment
		else:
			_env_res = Environment.new()
			world_env.environment = _env_res
		_configure_environment_baseline(_env_res)

	if p_sun != null and p_sun != sun_light:
		_release_owned_node(sun_light)
		sun_light = p_sun

	if p_lamp_spot != null and p_lamp_spot != lamp_spot:
		_release_owned_node(lamp_spot)
		lamp_spot = p_lamp_spot

	if p_cursor_light != null and p_cursor_light != cursor_light:
		_release_owned_node(cursor_light)
		cursor_light = p_cursor_light

	_ensure_nodes()
	set_phase(_current_phase, 0.0)


## 切换 5 相光影状态机（night / lamp / overcast / dusk / morning）。
## 非法 phase_id 安全兜底回 night；duration <= 0.0 或开启 reduced_motion 时瞬切。
func set_phase(phase_id: String, duration: float = 0.8) -> void:
	_load_palette()
	_ensure_nodes()
	_phase_initialized = true

	var resolved_phase: String = phase_id if PHASES.has(phase_id) else DEFAULT_PHASE
	_current_phase = resolved_phase
	var phase_idx: int = maxi(0, PHASES.find(resolved_phase))

	var pal: Dictionary = _resolve_palette_tokens(resolved_phase)
	var prof: Dictionary = PHASE_PROFILES.get(resolved_phase, PHASE_PROFILES[DEFAULT_PHASE]) as Dictionary

	var is_mobile: bool = OS.has_feature("mobile")
	var sun_scale: float = 0.72 if is_mobile else 1.0
	var lamp_scale: float = 0.76 if is_mobile else 1.0
	var amb_scale: float = 0.82 if is_mobile else 1.0

	var bg_col: Color = pal.get("bg", Color("101E2E")) as Color
	var sun_col: Color = pal.get("sun_color", Color("7BA8D8")) as Color
	var sun_energy: float = float(pal.get("sun_energy", 0.36)) * sun_scale
	var lamp_col: Color = pal.get("lamp_color", Color("FFB978")) as Color
	var lamp_energy: float = float(pal.get("lamp_energy", 0.58)) * lamp_scale
	var hdri_name: String = String(pal.get("hdri", ""))

	var exposure: float = clampf(float(prof.get("exposure", 0.88)), 0.82, 0.96)
	var bg_energy: float = float(prof.get("bg_energy", 0.50))
	var amb_col: Color = prof.get("ambient_color", Color("1D2E42")) as Color
	var amb_energy: float = float(prof.get("ambient_energy", 0.38)) * amb_scale
	var sky_contrib: float = clampf(float(prof.get("sky_contrib", 0.25)), 0.0, 0.5)
	var sun_rot: Vector3 = prof.get("sun_rot_deg", Vector3(-52.0, 24.0, 0.0)) as Vector3
	var bulb_energy: float = lamp_energy * float(prof.get("bulb_ratio", 0.40))
	var cur_energy: float = float(prof.get("cursor_energy", 0.044))
	var target_shaft: float = float(prof.get("shaft_strength", 0.0))
	if resolved_phase == "night" or resolved_phase == "lamp":
		target_shaft = 0.0

	_apply_sky_or_fallback(hdri_name, bg_col, sky_contrib)
	_update_shaft_phase_uniforms(phase_idx, sun_col)

	var eff_dur: float = 0.0 if _reduced_motion else maxf(0.0, duration)
	if not is_inside_tree():
		eff_dur = 0.0

	if _phase_tween != null and _phase_tween.is_valid():
		_phase_tween.kill()
		_phase_tween = null

	if eff_dur <= 0.0:
		_apply_phase_instant(
			bg_col,
			bg_energy,
			exposure,
			amb_col,
			amb_energy,
			sun_col,
			sun_energy,
			sun_rot,
			lamp_col,
			lamp_energy,
			bulb_energy,
			cur_energy,
			target_shaft
		)
		phase_changed.emit(_current_phase, 0.0)
		return

	if target_shaft > 0.001:
		_set_shaft_meshes_visible(true)

	var from_lamp: float = _lamp_base_energy
	var from_bulb: float = _bulb_base_energy
	var from_shaft: float = _shaft_strength

	_phase_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_phase_tween.tween_property(_env_res, "background_color", bg_col, eff_dur)
	_phase_tween.tween_property(_env_res, "background_energy_multiplier", bg_energy, eff_dur)
	_phase_tween.tween_property(_env_res, "tonemap_exposure", exposure, eff_dur)
	_phase_tween.tween_property(_env_res, "ambient_light_color", amb_col, eff_dur)
	_phase_tween.tween_property(_env_res, "ambient_light_energy", amb_energy, eff_dur)

	_phase_tween.tween_property(sun_light, "light_color", sun_col, eff_dur)
	_phase_tween.tween_property(sun_light, "light_energy", sun_energy, eff_dur)
	_phase_tween.tween_property(sun_light, "rotation_degrees", sun_rot, eff_dur)

	_phase_tween.tween_property(lamp_spot, "light_color", lamp_col, eff_dur)
	_phase_tween.tween_property(lamp_bulb_light, "light_color", lamp_col, eff_dur)
	_phase_tween.tween_method(_set_lamp_base_energy, from_lamp, lamp_energy, eff_dur)
	_phase_tween.tween_method(_set_bulb_base_energy, from_bulb, bulb_energy, eff_dur)

	_phase_tween.tween_property(cursor_light, "light_energy", cur_energy, eff_dur)
	_phase_tween.tween_method(set_light_shaft_strength, from_shaft, target_shaft, eff_dur)
	phase_changed.emit(_current_phase, eff_dur)


## 兼容 DeskWorld 旧命名调用。
func set_light_phase(phase_id: String, duration: float = 0.8) -> void:
	set_phase(phase_id, duration)


func get_current_phase() -> String:
	return _current_phase


## 台灯暖光脉冲（用于提交、仪式点亮或按键反馈），不干扰相位基础亮度。
func pulse_lamp(amount: float = 0.24, decay_sec: float = 0.35) -> void:
	_ensure_nodes()
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
		_pulse_tween = null

	var clamped_amount: float = maxf(0.0, amount)
	if _reduced_motion:
		clamped_amount *= 0.45

	if clamped_amount <= 0.0 or decay_sec <= 0.0:
		_set_lamp_pulse_boost(0.0)
		return

	_set_lamp_pulse_boost(maxf(_lamp_pulse_boost, clamped_amount))
	if not is_inside_tree():
		return

	var eff_decay: float = minf(decay_sec, 0.12) if _reduced_motion else decay_sec
	_pulse_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pulse_tween.tween_method(_set_lamp_pulse_boost, _lamp_pulse_boost, 0.0, eff_decay)


## 减动效开关：开启后光相切换自动瞬切、台灯脉冲降幅快收。
func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled
	if _reduced_motion and _phase_tween != null and _phase_tween.is_valid():
		_phase_tween.kill()
		_phase_tween = null
		set_phase(_current_phase, 0.0)


func is_reduced_motion() -> bool:
	return _reduced_motion


## 设置窗前斜射光束强度（0.0 时自动隐藏网格节省透明像素填充开销）。
func set_light_shaft_strength(strength: float) -> void:
	_ensure_nodes()
	_shaft_strength = clampf(strength, 0.0, 1.5)
	var show_shafts: bool = _shaft_strength > 0.001
	_set_shaft_meshes_visible(show_shafts)
	for mat: ShaderMaterial in _shaft_materials:
		if mat != null and mat.shader != null:
			mat.set_shader_parameter("intensity", _shaft_strength)


func get_light_shaft_strength() -> float:
	return _shaft_strength


## 暴露全部 light_shaft.gdshader 材质实例供 VfxCoordinator 注册。
func get_light_shaft_materials() -> Array[ShaderMaterial]:
	_ensure_nodes()
	var copy: Array[ShaderMaterial] = []
	for mat: ShaderMaterial in _shaft_materials:
		if mat != null:
			copy.append(mat)
	return copy


func get_environment() -> Environment:
	if not _phase_initialized:
		set_phase(_current_phase, 0.0)
	else:
		_ensure_nodes()
	return _env_res


func is_using_hdri_sky() -> bool:
	if not _phase_initialized:
		set_phase(_current_phase, 0.0)
	return _using_hdri_sky


# ───────── 内部构建与状态更新 ─────────

func _load_palette() -> void:
	if _palette_script != null:
		return
	if not ResourceLoader.exists(PALETTE_PATH):
		return
	var res: Variant = load(PALETTE_PATH)
	if res is GDScript:
		_palette_script = res as GDScript


func _resolve_palette_tokens(phase_id: String) -> Dictionary:
	var fallback: Dictionary = (FALLBACK_PALETTE.get(phase_id, FALLBACK_PALETTE[DEFAULT_PHASE]) as Dictionary).duplicate()
	if _palette_script != null:
		var remote: Variant = _palette_script.call("phase", phase_id)
		if remote is Dictionary:
			var rdict: Dictionary = remote as Dictionary
			for k: Variant in rdict.keys():
				fallback[String(k)] = rdict[k]
	return fallback


func _ensure_nodes() -> void:
	if world_env == null or not is_instance_valid(world_env):
		world_env = WorldEnvironment.new()
		world_env.name = "WorldEnvironment"
		_env_res = Environment.new()
		world_env.environment = _env_res
		_configure_environment_baseline(_env_res)
		add_child(world_env)
		_owned_nodes.append(world_env)
	elif _env_res == null:
		if world_env.environment != null:
			_env_res = world_env.environment
		else:
			_env_res = Environment.new()
			world_env.environment = _env_res
		_configure_environment_baseline(_env_res)

	if sun_light == null or not is_instance_valid(sun_light):
		sun_light = DirectionalLight3D.new()
		sun_light.name = "SunLight"
		sun_light.rotation_degrees = Vector3(-52.0, 24.0, 0.0)
		sun_light.light_color = Color("7BA8D8")
		sun_light.light_energy = 0.36
		sun_light.shadow_enabled = true
		sun_light.shadow_bias = 0.05
		sun_light.shadow_normal_bias = 1.1
		sun_light.shadow_blur = 1.5
		sun_light.directional_shadow_max_distance = 7.0
		add_child(sun_light)
		_owned_nodes.append(sun_light)

	if lamp_spot == null or not is_instance_valid(lamp_spot):
		lamp_spot = SpotLight3D.new()
		lamp_spot.name = "LampSpot"
		lamp_spot.position = DEFAULT_LAMP_POS
		lamp_spot.look_at_from_position(DEFAULT_LAMP_POS, DEFAULT_LAMP_TARGET, Vector3.UP)
		lamp_spot.light_color = Color("FFB978")
		lamp_spot.light_energy = _lamp_base_energy
		lamp_spot.spot_range = 4.2
		lamp_spot.spot_angle = 52.0
		lamp_spot.spot_attenuation = 0.72
		lamp_spot.shadow_enabled = true
		lamp_spot.shadow_bias = 0.05
		lamp_spot.shadow_normal_bias = 0.9
		lamp_spot.shadow_blur = 1.8
		add_child(lamp_spot)
		_owned_nodes.append(lamp_spot)

	if lamp_bulb_light == null or not is_instance_valid(lamp_bulb_light):
		lamp_bulb_light = OmniLight3D.new()
		lamp_bulb_light.name = "LampBulbLight"
		lamp_bulb_light.position = DEFAULT_BULB_POS
		lamp_bulb_light.light_color = Color("FFB978")
		lamp_bulb_light.light_energy = _bulb_base_energy
		lamp_bulb_light.omni_range = 0.82
		lamp_bulb_light.omni_attenuation = 1.25
		lamp_bulb_light.shadow_enabled = false
		add_child(lamp_bulb_light)
		_owned_nodes.append(lamp_bulb_light)

	if cursor_light == null or not is_instance_valid(cursor_light):
		cursor_light = OmniLight3D.new()
		cursor_light.name = "CursorLight"
		cursor_light.light_color = CURSOR_LIGHT_COLOR
		cursor_light.light_energy = 0.046
		cursor_light.omni_range = 0.52
		cursor_light.omni_attenuation = 1.4
		cursor_light.shadow_enabled = false
		add_child(cursor_light)
		_owned_nodes.append(cursor_light)

	if _shaft_root == null or not is_instance_valid(_shaft_root):
		_build_light_shafts()


func _configure_environment_baseline(env: Environment) -> void:
	if env == null:
		return
	var is_mobile: bool = OS.has_feature("mobile")
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.90
	env.tonemap_white = 1.35

	# 移动端自动关闭 SSAO 并启用低耗单级高阈值 Glow，杜绝棉纸泛白过曝。
	env.ssao_enabled = not is_mobile
	if not is_mobile:
		env.ssao_radius = 0.32
		env.ssao_intensity = 1.25

	env.glow_enabled = true
	if is_mobile:
		env.glow_intensity = 0.08
		env.glow_bloom = 0.0
		env.glow_hdr_threshold = 1.62
		for lvl: int in range(7):
			env.set_glow_level(lvl, lvl == 1)
	else:
		env.glow_intensity = 0.16
		env.glow_bloom = 0.012
		env.glow_hdr_threshold = 1.48


func _build_light_shafts() -> void:
	_shaft_meshes.clear()
	_shaft_materials.clear()

	_shaft_root = Node3D.new()
	_shaft_root.name = "LightShafts"
	add_child(_shaft_root)
	_owned_nodes.append(_shaft_root)

	var shaft_shader: Shader = null
	if ResourceLoader.exists(LIGHT_SHAFT_SHADER_PATH):
		var loaded: Variant = load(LIGHT_SHAFT_SHADER_PATH)
		if loaded is Shader:
			shaft_shader = loaded as Shader

	for i: int in range(SHAFT_SPECS.size()):
		var spec: Dictionary = SHAFT_SPECS[i]
		var mi := MeshInstance3D.new()
		mi.name = "LightShaft_%d" % i
		var qm := QuadMesh.new()
		qm.size = spec.get("size", Vector2(0.8, 1.5)) as Vector2
		mi.mesh = qm
		mi.position = spec.get("pos", Vector3(0.0, 0.56, -0.45)) as Vector3
		mi.rotation_degrees = spec.get("rot_deg", Vector3(-38.0, 0.0, 0.0)) as Vector3
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false

		var sm := ShaderMaterial.new()
		if shaft_shader != null:
			sm.shader = shaft_shader
			sm.set_shader_parameter("beam_color", Color(1.0, 0.78, 0.48, 1.0))
			sm.set_shader_parameter("intensity", 0.0)
			sm.set_shader_parameter("softness", float(spec.get("softness", 2.2)))
			sm.set_shader_parameter("light_phase", 0)
			sm.set_shader_parameter("phase_beam_mix", 0.55)
			mi.material_override = sm
		else:
			var fallback_mat := StandardMaterial3D.new()
			fallback_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			fallback_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			fallback_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			fallback_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			fallback_mat.albedo_color = Color(1.0, 0.78, 0.48, 0.0)
			mi.material_override = fallback_mat

		_shaft_root.add_child(mi)
		_shaft_meshes.append(mi)
		_shaft_materials.append(sm)


func _load_hdri_texture(hdri_name: String) -> Texture2D:
	if hdri_name.is_empty():
		return null
	if _hdri_cache.has(hdri_name):
		var cached: Variant = _hdri_cache.get(hdri_name, null)
		if cached is Texture2D:
			return cached as Texture2D
		return null

	var full_path: String = HDRI_DIR + hdri_name
	if not ResourceLoader.exists(full_path):
		return null
	var loaded: Variant = load(full_path)
	if loaded is Texture2D:
		var tex: Texture2D = loaded as Texture2D
		_hdri_cache[hdri_name] = tex
		return tex
	return null


func _apply_sky_or_fallback(hdri_name: String, bg_col: Color, sky_contrib: float) -> void:
	if _env_res == null:
		return
	var hdri_tex: Texture2D = _load_hdri_texture(hdri_name)
	if hdri_tex != null:
		if _sky_mat == null:
			_sky_mat = PanoramaSkyMaterial.new()
		_sky_mat.panorama = hdri_tex
		if _sky == null:
			_sky = Sky.new()
			_sky.radiance_size = Sky.RADIANCE_SIZE_128 if OS.has_feature("mobile") else Sky.RADIANCE_SIZE_256
			_sky.sky_material = _sky_mat
		_env_res.sky = _sky
		_env_res.background_mode = Environment.BG_SKY
		_env_res.background_color = bg_col
		_env_res.ambient_light_source = Environment.AMBIENT_SOURCE_BG
		_env_res.ambient_light_sky_contribution = sky_contrib
		_env_res.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		_using_hdri_sky = true
	else:
		_env_res.background_mode = Environment.BG_COLOR
		_env_res.background_color = bg_col
		_env_res.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_env_res.ambient_light_sky_contribution = 0.0
		_env_res.reflected_light_source = Environment.REFLECTION_SOURCE_BG
		_using_hdri_sky = false


func _apply_phase_instant(
	bg_col: Color,
	bg_energy: float,
	exposure: float,
	amb_col: Color,
	amb_energy: float,
	sun_col: Color,
	sun_energy: float,
	sun_rot: Vector3,
	lamp_col: Color,
	lamp_energy: float,
	bulb_energy: float,
	cur_energy: float,
	target_shaft: float
) -> void:
	_env_res.background_color = bg_col
	_env_res.background_energy_multiplier = bg_energy
	_env_res.tonemap_exposure = exposure
	_env_res.ambient_light_color = amb_col
	_env_res.ambient_light_energy = amb_energy

	sun_light.light_color = sun_col
	sun_light.light_energy = sun_energy
	sun_light.rotation_degrees = sun_rot

	lamp_spot.light_color = lamp_col
	lamp_bulb_light.light_color = lamp_col
	_set_lamp_base_energy(lamp_energy)
	_set_bulb_base_energy(bulb_energy)

	cursor_light.light_energy = cur_energy
	set_light_shaft_strength(target_shaft)


func _update_shaft_phase_uniforms(phase_idx: int, beam_tint: Color) -> void:
	for mat: ShaderMaterial in _shaft_materials:
		if mat != null and mat.shader != null:
			mat.set_shader_parameter("light_phase", phase_idx)
			mat.set_shader_parameter("beam_color", beam_tint)


func _set_shaft_meshes_visible(vis: bool) -> void:
	for mi: MeshInstance3D in _shaft_meshes:
		if is_instance_valid(mi):
			mi.visible = vis


func _set_lamp_base_energy(val: float) -> void:
	_lamp_base_energy = maxf(0.0, val)
	_apply_lamp_energies()


func _set_bulb_base_energy(val: float) -> void:
	_bulb_base_energy = maxf(0.0, val)
	_apply_lamp_energies()


func _set_lamp_pulse_boost(val: float) -> void:
	_lamp_pulse_boost = maxf(0.0, val)
	_apply_lamp_energies()


func _apply_lamp_energies() -> void:
	if lamp_spot != null and is_instance_valid(lamp_spot):
		lamp_spot.light_energy = maxf(0.0, _lamp_base_energy + _lamp_pulse_boost)
	if lamp_bulb_light != null and is_instance_valid(lamp_bulb_light):
		lamp_bulb_light.light_energy = maxf(0.0, _bulb_base_energy + _lamp_pulse_boost * 0.55)


func _release_owned_node(node: Node) -> void:
	if node == null:
		return
	if _owned_nodes.has(node):
		_owned_nodes.erase(node)
		if is_instance_valid(node):
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
			node.free()


func _kill_tweens() -> void:
	if _phase_tween != null and _phase_tween.is_valid():
		_phase_tween.kill()
	_phase_tween = null
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
	_pulse_tween = null


# ───────── EventBus 软桥接 ─────────

func _connect_event_bus() -> void:
	if not is_inside_tree():
		return
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus == null:
		return
	if bus.has_signal("light_phase_changed") and not bus.is_connected("light_phase_changed", _on_bus_light_phase_changed):
		bus.connect("light_phase_changed", _on_bus_light_phase_changed)
	if bus.has_signal("settings_changed") and not bus.is_connected("settings_changed", _on_bus_settings_changed):
		bus.connect("settings_changed", _on_bus_settings_changed)


func _disconnect_event_bus() -> void:
	if not is_inside_tree():
		return
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus == null:
		return
	if bus.has_signal("light_phase_changed") and bus.is_connected("light_phase_changed", _on_bus_light_phase_changed):
		bus.disconnect("light_phase_changed", _on_bus_light_phase_changed)
	if bus.has_signal("settings_changed") and bus.is_connected("settings_changed", _on_bus_settings_changed):
		bus.disconnect("settings_changed", _on_bus_settings_changed)


func _on_bus_light_phase_changed(phase: Variant = DEFAULT_PHASE, duration: Variant = 0.8) -> void:
	set_phase(String(phase), float(duration))


func _on_bus_settings_changed(settings: Variant = null, value: Variant = null) -> void:
	if settings is Dictionary:
		var d: Dictionary = settings as Dictionary
		if d.has("reduced_motion"):
			set_reduced_motion(bool(d.get("reduced_motion", false)))
	elif settings != null and String(settings) == "reduced_motion":
		set_reduced_motion(bool(value))
