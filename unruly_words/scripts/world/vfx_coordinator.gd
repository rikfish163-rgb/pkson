class_name VfxCoordinator
extends Node
## 局域顿帧 / 光相 / 画质分档 / 动词反馈 / 触觉 的统一协调器（M14）。
## 不使用 Engine.time_scale；无 EventBus autoload 也可独立运行。

signal hitstop_started
signal hitstop_ended
signal fx_strike_committed(pos: Vector3)
signal fx_bolt_clanked
signal fx_wedge_locked
signal fx_thread_snapped(mat: ShaderMaterial)
signal fx_seal_stamped(mat: ShaderMaterial)

enum QualityTier { HIGH_FORWARD_PLUS, COMPAT_DESKTOP, COMPAT_MOBILE }
enum HapticLevel { OFF, SOFT, STRONG }

const SHADER_DIR := "res://shaders/"
const PALETTE_PATH := "res://scripts/ui/art_palette_tokens.gd"
const WAX_HEIGHT_PATH := "res://assets/textures/editorial_2d/wax_seal_emblem_height.png"
const HAPTIC_COOLDOWN_MS := 45
const STEAM_POOL_SIZE := 6
const PHASES: Array[String] = ["night", "lamp", "overcast", "dusk", "morning"]

## 每相 uniform 默认表（courtyard.day 取自 M14 §2，其余为克制的内置值）。
const DEFAULT_MOOD := {
	"night": {"day": 0.0, "shaft": 0.0, "rain": 0.90, "fog": 0.25, "vignette": 0.34},
	"lamp": {"day": 0.17, "shaft": 0.0, "rain": 0.60, "fog": 0.25, "vignette": 0.38},
	"overcast": {"day": 0.40, "shaft": 0.06, "rain": 0.0, "fog": 0.45, "vignette": 0.28},
	"dusk": {"day": 0.57, "shaft": 0.30, "rain": 0.0, "fog": 0.10, "vignette": 0.30},
	"morning": {"day": 1.0, "shaft": 0.22, "rain": 0.0, "fog": 0.05, "vignette": 0.22},
}

## 触觉矩阵 M14 §5: [ms, amp, joy_strong, joy_weak, joy_sec]
const HAPTIC_MATRIX := {
	"strike": [22, 0.55, 0.45, 0.70, 0.045],
	"retract": [10, 0.18, 0.0, 0.20, 0.025],
	"bolt": [35, 0.80, 0.75, 0.35, 0.070],
	"wedge": [26, 0.62, 0.55, 0.50, 0.055],
	"thread": [28, 0.65, 0.40, 0.80, 0.060],
	"seal": [45, 0.85, 0.85, 0.40, 0.110],
}

var quality_tier: int = QualityTier.HIGH_FORWARD_PLUS
var haptic_level: int = HapticLevel.SOFT
var reduced_motion: bool = false
var shake_scale: float = 1.0
var board_frozen: bool = false
var confetti_count: int = 18
var dust_count: int = 26
var grain_amount: float = 0.018

var board_freeze_timer: Timer
var _freezables: Array[Node] = []
var _frozen_nodes: Array[Node] = []
var _mood_tween: Tween
var _current_phase: String = "night"
var _palette_script: GDScript
var _haptic_last_ms: Dictionary = {}
var _steam_pool: Array[CPUParticles3D] = []
var _steam_next: int = 0
var _retract_target: float = 1.0

# 被驱动的材质（由场景注册，均可为空）
var courtyard_mat: ShaderMaterial
var light_shaft_mats: Array[ShaderMaterial] = []
var rain_mat: ShaderMaterial
var mirror_mat: ShaderMaterial
var vignette_mat: ShaderMaterial
var retract_mat: ShaderMaterial
var thread_mats: Array[ShaderMaterial] = []


func _ensure_timer() -> void:
	if board_freeze_timer != null:
		return
	board_freeze_timer = Timer.new()
	board_freeze_timer.one_shot = true
	board_freeze_timer.process_callback = Timer.TIMER_PROCESS_IDLE
	board_freeze_timer.ignore_time_scale = true
	board_freeze_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	board_freeze_timer.timeout.connect(_end_hitstop)
	add_child(board_freeze_timer)


func _ready() -> void:
	_ensure_timer()
	_load_palette()
	apply_quality_profile(QualityTier.COMPAT_MOBILE if OS.has_feature("mobile") else QualityTier.HIGH_FORWARD_PLUS)
	_connect_event_bus()


func _exit_tree() -> void:
	if _mood_tween != null and _mood_tween.is_valid():
		_mood_tween.kill()
	for p: CPUParticles3D in _steam_pool:
		if is_instance_valid(p) and p.get_parent() == null:
			p.free()
	_steam_pool.clear()
	_freezables.clear()
	_frozen_nodes.clear()
	thread_mats.clear()


func _process(delta: float) -> void:
	if retract_mat != null:
		var cv: Variant = retract_mat.get_shader_parameter("retract_ratio")
		var cur: float = float(cv) if cv != null else 1.0
		retract_mat.set_shader_parameter("retract_ratio", lerpf(cur, _retract_target, clampf(delta * 14.0, 0.0, 1.0)))


# ───────── EventBus（可选） ─────────
func _connect_event_bus() -> void:
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus == null:
		return
	if bus.has_signal("light_phase_changed"):
		bus.connect("light_phase_changed", _on_bus_light_phase)
	if bus.has_signal("board_hitstop_requested"):
		bus.connect("board_hitstop_requested", _on_bus_hitstop)
	if bus.has_signal("settings_changed"):
		bus.connect("settings_changed", _on_bus_settings)


func _on_bus_light_phase(phase: Variant = "night", duration: Variant = 1.2) -> void:
	set_lighting_mood(String(phase), float(duration))


func _on_bus_hitstop(duration: Variant = 0.035) -> void:
	trigger_board_hitstop(float(duration))


func _on_bus_settings(a: Variant = null, b: Variant = null) -> void:
	# 兼容 (dict) 或 (key, value) 两种签名。
	if a is Dictionary:
		var d: Dictionary = a
		for k: Variant in d:
			_apply_setting(String(k), d[k])
	elif a != null:
		_apply_setting(String(a), b)


func _apply_setting(key: String, value: Variant) -> void:
	match key:
		"reduced_motion":
			set_reduced_motion(bool(value))
		"haptics", "haptic_level", "haptics_tier":
			set_haptic_level(value)


func set_reduced_motion(on: bool) -> void:
	reduced_motion = on
	shake_scale = 0.0 if on else 1.0
	if vignette_mat != null and vignette_mat.shader != null:
		vignette_mat.set_shader_parameter("reduced_motion", on)
	var motion_scale: float = 0.0 if on else 1.0
	for tm: ShaderMaterial in thread_mats:
		if tm != null and tm.shader != null:
			tm.set_shader_parameter("reduced_motion_scale", motion_scale)


func set_haptic_level(v: Variant) -> void:
	if v is String:
		haptic_level = {"off": HapticLevel.OFF, "soft": HapticLevel.SOFT, "strong": HapticLevel.STRONG}.get(String(v).to_lower(), HapticLevel.SOFT)
	else:
		haptic_level = clampi(int(v), 0, 2)


# ───────── 局域顿帧 ─────────
func register_freezable(node: Node) -> void:
	if node != null and not _freezables.has(node):
		_freezables.append(node)


func unregister_freezable(node: Node) -> void:
	_freezables.erase(node)
	_frozen_nodes.erase(node)


func trigger_board_hitstop(duration: float = 0.035) -> void:
	if duration <= 0.0:
		return
	_ensure_timer()
	if board_frozen:
		board_freeze_timer.start(duration)
		return
	board_frozen = true
	_frozen_nodes.clear()
	for n: Node in _freezables:
		if is_instance_valid(n):
			_frozen_nodes.append(n)
			n.process_mode = Node.PROCESS_MODE_DISABLED
	hitstop_started.emit()
	if board_freeze_timer.is_inside_tree():
		board_freeze_timer.start(duration)
	else:
		board_freeze_timer.wait_time = duration
		board_freeze_timer.autostart = true


func _end_hitstop() -> void:
	for n: Node in _frozen_nodes:
		if is_instance_valid(n):
			n.process_mode = Node.PROCESS_MODE_INHERIT
	_frozen_nodes.clear()
	board_frozen = false
	hitstop_ended.emit()


# ───────── 光相 ─────────
func _load_palette() -> void:
	if not ResourceLoader.exists(PALETTE_PATH):
		return
	var scr: Variant = load(PALETTE_PATH)
	if scr is GDScript:
		_palette_script = scr as GDScript


func _mood_for(phase: String) -> Dictionary:
	if _palette_script == null:
		_load_palette()
	var base: Dictionary = (DEFAULT_MOOD.get(phase, DEFAULT_MOOD["night"]) as Dictionary).duplicate()
	if _palette_script != null:
		var pd: Variant = _palette_script.call("phase", phase)
		if pd is Dictionary:
			var pdict: Dictionary = pd as Dictionary
			if pdict.has("rain_amount"):
				base["rain"] = float(pdict["rain_amount"])
			if pdict.has("fog_amount"):
				base["fog"] = float(pdict["fog_amount"])
			if pdict.has("vignette_strength"):
				base["vignette"] = clampf(float(pdict["vignette_strength"]), 0.0, 0.6)
		base["day"] = float(_palette_script.call("courtyard_day", phase))
	return base


func register_mood_targets(courtyard: ShaderMaterial, shafts: Array, rain: ShaderMaterial, vignette: ShaderMaterial, mirror: ShaderMaterial = null) -> void:
	courtyard_mat = courtyard
	light_shaft_mats.clear()
	for s: Variant in shafts:
		if s is ShaderMaterial:
			light_shaft_mats.append(s as ShaderMaterial)
	rain_mat = rain
	vignette_mat = vignette
	if mirror != null:
		mirror_mat = mirror


func set_lighting_mood(phase: String, dur: float = 1.2) -> void:
	_current_phase = phase if PHASES.has(phase) else "night"
	var phase_idx: int = PHASES.find(_current_phase)
	var m: Dictionary = _mood_for(_current_phase)
	if reduced_motion or quality_tier == QualityTier.COMPAT_MOBILE:
		dur = maxf(dur, 1.2)
	if courtyard_mat != null and courtyard_mat.shader != null:
		courtyard_mat.set_shader_parameter("light_phase", phase_idx)
	if rain_mat != null and rain_mat.shader != null:
		rain_mat.set_shader_parameter("light_phase", phase_idx)
	if mirror_mat != null and mirror_mat.shader != null:
		mirror_mat.set_shader_parameter("light_phase", phase_idx)
	for s: ShaderMaterial in light_shaft_mats:
		if s != null and s.shader != null:
			s.set_shader_parameter("light_phase", phase_idx)
	if _mood_tween != null and _mood_tween.is_valid():
		_mood_tween.kill()
	_mood_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween_param(courtyard_mat, "day", float(m.get("day", 0.0)), dur)
	for s: ShaderMaterial in light_shaft_mats:
		_tween_param(s, "intensity", float(m.get("shaft", 0.0)), dur)
	_tween_param(rain_mat, "rain_amount", float(m.get("rain", 0.0)), dur)
	_tween_param(rain_mat, "fog_amount", float(m.get("fog", 0.25)), dur)
	_tween_param(vignette_mat, "vignette_strength", float(m.get("vignette", 0.3)), dur)
	if dur <= 0.0:
		_mood_tween.kill()


func _tween_param(mat: ShaderMaterial, param: String, to: float, dur: float) -> void:
	if mat == null or mat.shader == null:
		return
	var from_v: Variant = mat.get_shader_parameter(param)
	var from: float = float(from_v) if from_v != null else to
	if dur <= 0.0:
		mat.set_shader_parameter(param, to)
		return
	_mood_tween.tween_method(func(v: float) -> void: mat.set_shader_parameter(param, v), from, to, dur)


# ───────── 画质分档 ─────────
func apply_quality_profile(tier: Variant) -> void:
	var resolved: int = QualityTier.COMPAT_MOBILE
	if tier is String:
		resolved = {
			"HIGH_FORWARD_PLUS": QualityTier.HIGH_FORWARD_PLUS,
			"COMPAT_DESKTOP": QualityTier.COMPAT_DESKTOP,
			"COMPAT_MOBILE": QualityTier.COMPAT_MOBILE,
		}.get(String(tier).to_upper(), QualityTier.COMPAT_MOBILE)
	else:
		resolved = clampi(int(tier), QualityTier.HIGH_FORWARD_PLUS, QualityTier.COMPAT_MOBILE)
	quality_tier = resolved
	match resolved:
		QualityTier.HIGH_FORWARD_PLUS:
			confetti_count = 18
			dust_count = 26
			grain_amount = 0.018
		QualityTier.COMPAT_DESKTOP:
			confetti_count = 12
			dust_count = 18
			grain_amount = 0.012
		_:
			confetti_count = 8
			dust_count = 12
			grain_amount = 0.0
	if vignette_mat != null and vignette_mat.shader != null:
		vignette_mat.set_shader_parameter("grain_amount", grain_amount)


# ───────── 材质工厂 ─────────
func _make_mat(shader_name: String) -> ShaderMaterial:
	var path: String = SHADER_DIR + shader_name + ".gdshader"
	if not ResourceLoader.exists(path):
		return null
	var sh: Variant = load(path)
	if not (sh is Shader):
		return null
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


func make_ink_strike_material() -> ShaderMaterial:
	return _make_mat("ink_strike")


func make_reversible_trace_material() -> ShaderMaterial:
	var m: ShaderMaterial = _make_mat("reversible_trace")
	if m != null:
		retract_mat = m
	return m


func make_warm_steam_material() -> ShaderMaterial:
	return _make_mat("warm_steam")


func make_magnetic_thread_material() -> ShaderMaterial:
	var m: ShaderMaterial = _make_mat("magnetic_thread")
	if m != null:
		m.set_shader_parameter("reduced_motion_scale", 0.0 if reduced_motion else 1.0)
		thread_mats.append(m)
	return m


func make_wax_seal_material() -> ShaderMaterial:
	var m: ShaderMaterial = _make_mat("wax_seal_imprint")
	if m != null and ResourceLoader.exists(WAX_HEIGHT_PATH):
		var tex: Variant = load(WAX_HEIGHT_PATH)
		if tex is Texture2D:
			m.set_shader_parameter("seal_height_map", tex)
	return m


func make_film_vignette_material() -> ShaderMaterial:
	var m: ShaderMaterial = _make_mat("film_vignette_grain")
	if m != null:
		m.set_shader_parameter("grain_amount", grain_amount)
		m.set_shader_parameter("reduced_motion", reduced_motion)
		vignette_mat = m
	return m


# ───────── 动词反馈 ─────────
func on_strike_committed(pos: Vector3 = Vector3.ZERO, mat: ShaderMaterial = null) -> void:
	trigger_board_hitstop(0.035 if not reduced_motion else 0.0)
	if mat != null and mat.shader != null:
		mat.set_shader_parameter("strike_progress", 0.0)
		mat.set_shader_parameter("ink_wetness", 1.0)
		var t: Tween = create_tween().set_parallel(true)
		t.tween_method(func(v: float) -> void: mat.set_shader_parameter("strike_progress", v), 0.0, 1.0, 0.09).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_method(func(v: float) -> void: mat.set_shader_parameter("ink_wetness", v), 1.0, 0.0, 0.8)
	_haptic("strike")
	fx_strike_committed.emit(pos)


func on_strike_retract(ratio: float) -> void:
	_retract_target = clampf(ratio, 0.0, 1.0)
	if ratio >= 1.0:
		_haptic("retract")


func on_bolt_clank() -> void:
	_haptic("bolt")
	fx_bolt_clanked.emit()


func on_wedge_locked() -> void:
	_haptic("wedge")
	fx_wedge_locked.emit()


func on_thread_snapped(mat: ShaderMaterial = null) -> void:
	if mat != null and mat.shader != null:
		mat.set_shader_parameter("reduced_motion_scale", 0.0 if reduced_motion else 1.0)
		var peak: float = 0.15 if reduced_motion else 1.0
		var t: Tween = create_tween()
		t.tween_method(func(v: float) -> void: mat.set_shader_parameter("snap_flash", v), peak, 0.0, 0.12)
	_haptic("thread")
	fx_thread_snapped.emit(mat)


func on_seal_stamped(mat: ShaderMaterial = null) -> void:
	if mat != null and mat.shader != null:
		var t: Tween = create_tween().set_parallel(true)
		t.tween_method(func(v: float) -> void: mat.set_shader_parameter("press_depth", v), 0.0, 1.0, 0.06).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		t.tween_method(func(v: float) -> void: mat.set_shader_parameter("melt_glow", v), 1.0, 0.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_haptic("seal")
	fx_seal_stamped.emit(mat)


func set_paper_backlight(mat: ShaderMaterial, amount: float) -> void:
	if mat != null and mat.shader != null:
		mat.set_shader_parameter("backlight_amount", clampf(amount, 0.0, 1.0))


# ───────── 粒子 ─────────
func make_warm_dust(count: int = -1) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = maxi(1, dust_count if count < 0 else count)
	p.lifetime = 6.0
	p.preprocess = 3.0
	p.direction = Vector3.UP
	p.spread = 25.0
	p.gravity = Vector3(0.0, 0.01, 0.0)
	p.initial_velocity_min = 0.01
	p.initial_velocity_max = 0.04
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.6, 0.35, 0.4)
	var q := QuadMesh.new()
	q.size = Vector2(0.006, 0.006)
	p.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.78, 0.5, 0.35)
	p.material_override = m
	return p


## 预热池：固定 6 个，循环复用，不再 new。
func make_bowl_steam() -> CPUParticles3D:
	if _steam_pool.is_empty():
		for i in STEAM_POOL_SIZE:
			_steam_pool.append(_new_steam())
	var p: CPUParticles3D = _steam_pool[_steam_next]
	_steam_next = (_steam_next + 1) % STEAM_POOL_SIZE
	if p.get_parent() != null:
		p.get_parent().remove_child(p)
	if p.is_inside_tree():
		p.restart()
	return p


func _new_steam() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 6 if quality_tier == QualityTier.COMPAT_MOBILE else 10
	p.lifetime = 2.2
	p.preprocess = 1.0
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.04
	p.initial_velocity_max = 0.08
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	p.mesh = q
	var sm: ShaderMaterial = make_warm_steam_material()
	if sm != null:
		p.material_override = sm
	else:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1.0, 0.95, 0.88, 0.12)
		p.material_override = m
	return p


# ───────── Haptics ─────────
func _haptic(channel: String) -> void:
	if haptic_level == HapticLevel.OFF or not HAPTIC_MATRIX.has(channel):
		return
	var now: int = Time.get_ticks_msec()
	if now - int(_haptic_last_ms.get(channel, -100000)) < HAPTIC_COOLDOWN_MS:
		return
	_haptic_last_ms[channel] = now
	var row: Array = HAPTIC_MATRIX[channel]
	var k: float = 0.5 if haptic_level == HapticLevel.SOFT else 1.0
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(int(row[0]), float(row[1]) * k)
	for dev: int in Input.get_connected_joypads():
		Input.start_joy_vibration(dev, float(row[3]) * k, float(row[2]) * k, float(row[4]))
