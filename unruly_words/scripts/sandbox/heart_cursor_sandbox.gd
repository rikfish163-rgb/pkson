extends Node3D

const HEART_CURSOR_SCRIPT: GDScript = preload("res://scripts/sandbox/heart_cluster_cursor.gd")
const FONT_PATH: String = "res://assets/fonts/PaperDesk.ttf"

var _cursor: Node3D
var _camera: Camera3D
var _lamp: OmniLight3D
var _environment: WorldEnvironment
var _stage_cards: Array[Node3D] = []
var _stage_labels: Array[Label3D] = []
var _stage_index: int = 1
var _stage_completed: bool = false
var _revealed_text: String = ""
var _swipe_progress: float = 0.0
var _swipe_active: bool = false
var _wedge_amount: float = 0.0
var _last_mouse_ratio: float = 0.0
var _mouse_swiping: bool = false
var _freeze_visual: float = 0.0
var _font: Font
var _hint_label: Label
var _stage_buttons: Array[Button] = []
var _gap_glow: MeshInstance3D
var _truth_card: Node3D
var _truth_label: Label3D

func _ready() -> void:
	_font = load(FONT_PATH) as Font
	_build_world()
	load_stage(1)

func _process(delta: float) -> void:
	if _freeze_visual > 0.0:
		_freeze_visual = maxf(0.0, _freeze_visual - delta)
		return
	if _cursor != null:
		_cursor.call("step_visuals", delta)
	_update_gap_glow(delta)

func _build_world() -> void:
	_camera = Camera3D.new()
	_camera.name = "DeskCamera"
	_camera.position = Vector3(0.0, 4.9, 5.2)
	_camera.look_at_from_position(_camera.position, Vector3(0.0, -0.05, 0.10), Vector3.UP)
	_camera.current = true
	_camera.fov = 38.0
	add_child(_camera)
	_environment = WorldEnvironment.new()
	_environment.name = "WarmDeskEnvironment"
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#B5967B")
	env.background_energy_multiplier = 0.55
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#F5DFC4")
	env.ambient_light_energy = 0.28
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.88
	_environment.environment = env
	add_child(_environment)
	var key: DirectionalLight3D = DirectionalLight3D.new()
	key.name = "WarmKeyLight"
	key.rotation_degrees = Vector3(-52.0, -28.0, 0.0)
	key.light_color = Color("#FFE3C2")
	key.light_energy = 0.62
	key.shadow_enabled = true
	add_child(key)
	_lamp = OmniLight3D.new()
	_lamp.name = "CompletionLamp"
	_lamp.position = Vector3(2.8, 2.1, -1.2)
	_lamp.light_color = Color("#FFC67A")
	_lamp.light_energy = 0.45
	_lamp.omni_range = 6.0
	add_child(_lamp)
	_add_box("DeskTop", Vector3(13.0, 0.42, 8.5), Vector3(0.0, -0.58, 0.0), Color("#7D573B"), 0.88)
	_add_box("WarmPaper", Vector3(7.9, 0.08, 4.4), Vector3(0.0, -0.32, 0.10), Color("#EEDFC8"), 0.96)
	_add_tea_cup()
	_gap_glow = _add_box("ElasticGapGlow", Vector3(0.06, 0.26, 0.92), Vector3(0.0, -0.14, 0.12), Color("#E06D61"), 0.52)
	_gap_glow.visible = false
	_cursor = HEART_CURSOR_SCRIPT.new() as Node3D
	_cursor.name = "HeartClusterCursor"
	_cursor.position = Vector3(0.0, 0.12, 0.12)
	add_child(_cursor)
	_build_hud()

func _add_box(node_name: String, size: Vector3, position: Vector3, color: Color, roughness: float) -> MeshInstance3D:
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	mesh_instance.name = node_name
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	mesh_instance.mesh = box
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = 0.0
	mesh_instance.material_override = material
	mesh_instance.position = position
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mesh_instance)
	return mesh_instance

func _add_tea_cup() -> void:
	var cup: MeshInstance3D = MeshInstance3D.new()
	cup.name = "CreamCeramicCup"
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.top_radius = 0.34
	cylinder.bottom_radius = 0.28
	cylinder.height = 0.38
	cup.mesh = cylinder
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color("#D8C2A2")
	material.roughness = 0.65
	cup.material_override = material
	cup.position = Vector3(3.05, -0.11, -1.25)
	add_child(cup)
	var saucer: MeshInstance3D = MeshInstance3D.new()
	saucer.name = "CreamCupSaucer"
	var saucer_mesh: CylinderMesh = CylinderMesh.new()
	saucer_mesh.top_radius = 0.52
	saucer_mesh.bottom_radius = 0.52
	saucer_mesh.height = 0.045
	saucer.mesh = saucer_mesh
	saucer.material_override = material
	saucer.position = Vector3(3.05, -0.26, -1.25)
	add_child(saucer)

func _build_hud() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "MinimalHUD"
	add_child(layer)
	_hint_label = Label.new()
	_hint_label.position = Vector2(38.0, 28.0)
	_hint_label.add_theme_font_size_override("font_size", 20)
	_hint_label.add_theme_color_override("font_color", Color("#6E5748"))
	if _font != null:
		_hint_label.add_theme_font_override("font", _font)
	layer.add_child(_hint_label)
	var bottom: HBoxContainer = HBoxContainer.new()
	bottom.name = "StageDots"
	bottom.position = Vector2(566.0, 654.0)
	bottom.size = Vector2(190.0, 42.0)
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 12)
	layer.add_child(bottom)
	for i: int in range(3):
		var button: Button = Button.new()
		button.text = str(i + 1)
		button.custom_minimum_size = Vector2(38.0, 38.0)
		button.add_theme_font_size_override("font_size", 18)
		button.add_theme_color_override("font_color", Color("#5A4336"))
		button.add_theme_color_override("font_hover_color", Color("#D9382E"))
		var normal: StyleBoxFlat = StyleBoxFlat.new()
		normal.bg_color = Color("#F7EBDD")
		normal.border_color = Color("#D6BDA7")
		normal.set_corner_radius_all(19)
		normal.set_border_width_all(1)
		button.add_theme_stylebox_override("normal", normal)
		var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
		hover.bg_color = Color("#FFF7EC")
		button.add_theme_stylebox_override("hover", hover)
		button.pressed.connect(_on_stage_button.bind(i + 1))
		bottom.add_child(button)
		_stage_buttons.append(button)
	var reset: Button = Button.new()
	reset.text = "[R] 重来"
	reset.position = Vector2(1052.0, 657.0)
	reset.size = Vector2(112.0, 34.0)
	reset.flat = true
	reset.add_theme_font_size_override("font_size", 18)
	reset.add_theme_color_override("font_color", Color("#6E5748"))
	if _font != null:
		reset.add_theme_font_override("font", _font)
	reset.pressed.connect(_on_reset_button)
	layer.add_child(reset)

func _on_stage_button(stage: int) -> void:
	load_stage(stage)

func _on_reset_button() -> void:
	load_stage(_stage_index)

func load_stage(index: int) -> void:
	_stage_index = clampi(index, 1, 3)
	_stage_completed = false
	_revealed_text = ""
	_swipe_progress = 0.0
	_swipe_active = false
	_wedge_amount = 0.0
	_mouse_swiping = false
	_clear_cards()
	if _cursor != null:
		_cursor.call("retreat_tag", 1)
		_cursor.call("retreat_tag", 2)
		_cursor.call("set_morph_state", 0)
	if _lamp != null:
		_lamp.light_energy = 0.45
	_gap_glow.visible = _stage_index == 3
	if _stage_index == 1:
		_build_stage_one()
		_hint_label.text = "1 / 3 · 划掉多余的犹豫"
	elif _stage_index == 2:
		_build_stage_two()
		_hint_label.text = "2 / 3 · 让真话透出一条边"
	else:
		_build_stage_three()
		_hint_label.text = "3 / 3 · 撑开一句没说完的话"
	_update_button_state()

func _clear_cards() -> void:
	for card: Node3D in _stage_cards:
		if is_instance_valid(card):
			card.free()
	_stage_cards.clear()
	_stage_labels.clear()
	_truth_card = null
	_truth_label = null

func _make_card(card_name: String, text_value: String, position: Vector3, size: Vector3, color: Color) -> Node3D:
	var card: Node3D = Node3D.new()
	card.name = card_name
	card.position = position
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	mesh_instance.mesh = box
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	mesh_instance.material_override = material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	card.add_child(mesh_instance)
	var label: Label3D = Label3D.new()
	label.text = text_value
	label.position = Vector3(0.0, size.y * 0.5 + 0.015, 0.0)
	label.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	label.font_size = 76
	label.pixel_size = 0.0040
	label.modulate = Color("#2B211A")
	label.outline_size = 0
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	if _font != null:
		label.font = _font
	card.add_child(label)
	add_child(card)
	_stage_cards.append(card)
	_stage_labels.append(label)
	return card

func _build_stage_one() -> void:
	_make_card("TodayCard", "今天", Vector3(-2.35, -0.20, 0.12), Vector3(1.50, 0.14, 0.96), Color("#E8D6BC"))
	_make_card("HesitationCard", "好像什么都没做好，", Vector3(0.0, -0.17, 0.12), Vector3(2.90, 0.16, 0.96), Color("#EFE1CB"))
	_make_card("WarmCard", "先吃口热的。", Vector3(2.48, -0.20, 0.12), Vector3(1.76, 0.14, 0.96), Color("#E8D6BC"))

func _build_stage_two() -> void:
	_truth_card = _make_card("TruthCard", "其实很想有人陪", Vector3(0.0, -0.22, -0.02), Vector3(3.40, 0.14, 1.06), Color("#E7B980"))
	_truth_label = _stage_labels[_stage_labels.size() - 1]
	var top: Node3D = _make_card("FrostedCard", "不用麻烦了", Vector3(0.0, 0.02, 0.18), Vector3(3.75, 0.16, 1.08), Color("#D8CBB8"))
	var top_mesh: MeshInstance3D = top.get_child(0) as MeshInstance3D
	var top_mat: StandardMaterial3D = top_mesh.material_override as StandardMaterial3D
	top_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	top_mat.albedo_color = Color(0.84, 0.78, 0.70, 0.88)

func _build_stage_three() -> void:
	_make_card("LeftWordCard", "没", Vector3(-0.62, -0.18, 0.12), Vector3(1.06, 0.16, 1.02), Color("#E8D6BC"))
	_make_card("RightWordCard", "事", Vector3(0.62, -0.18, 0.12), Vector3(1.06, 0.16, 1.02), Color("#E8D6BC"))
	_truth_card = _make_card("FoldedTruthCard", "有一点累，但撑住了", Vector3(0.0, -0.19, 0.12), Vector3(3.25, 0.13, 0.86), Color("#E7B980"))
	_truth_label = _stage_labels[_stage_labels.size() - 1]
	_truth_label.modulate = Color(0.17, 0.13, 0.10, 0.0)
	_truth_card.scale = Vector3(0.12, 1.0, 1.0)

func simulate_hover_target() -> void:
	if _cursor == null:
		return
	if _stage_index == 3:
		_cursor.call("set_morph_state", 2)
	else:
		_cursor.call("set_morph_state", 1)

func simulate_swipe(start_ratio: float, end_ratio: float, steps: int = 12) -> void:
	if _stage_index == 3 or _stage_completed:
		return
	_swipe_active = true
	var step_count: int = maxi(2, steps)
	var start: float = clampf(start_ratio, 0.0, 1.0)
	var finish: float = clampf(end_ratio, 0.0, 1.0)
	_swipe_progress = maxf(_swipe_progress, absf(finish - start))
	for i: int in range(step_count):
		var ratio: float = lerpf(start, finish, float(i) / float(step_count - 1))
		var world_pos: Vector3 = _swipe_world_point(ratio)
		_cursor.call("stamp_heart_at", world_pos, _stage_index)
		_cursor.call("step_visuals", 0.016)

func simulate_swipe_release() -> void:
	if _stage_index == 3 or not _swipe_active:
		return
	_swipe_active = false
	if _swipe_progress >= 0.42:
		_complete_swipe()
	else:
		_cursor.call("retreat_tag", _stage_index)
		_cursor.call("step_visuals", 0.52)
		_swipe_progress = 0.0

func simulate_wedge_drag(amount: float, release: bool = false) -> void:
	if _stage_index != 3 or _stage_completed:
		return
	_wedge_amount = clampf(amount, 0.0, 1.0)
	_apply_wedge_positions()
	if release:
		if _wedge_amount >= 0.55:
			_complete_wedge()
		else:
			_wedge_amount = 0.0
			_apply_wedge_positions()

func fast_forward_animations(sec: float) -> void:
	var remaining: float = maxf(sec, 0.0)
	while remaining > 0.0:
		var step: float = minf(remaining, 0.05)
		if _cursor != null:
			_cursor.call("step_visuals", step)
		_update_gap_glow(step)
		remaining -= step

func get_stage_index() -> int:
	return _stage_index

func get_cursor_morph_state() -> int:
	if _cursor == null:
		return 0
	return int(_cursor.call("get_morph_state"))

func get_heart_count() -> int:
	if _cursor == null:
		return 0
	return int(_cursor.call("get_heart_count"))

func get_active_stamp_count() -> int:
	if _cursor == null:
		return 0
	return int(_cursor.call("get_active_stamp_count"))

func is_stage_completed() -> bool:
	return _stage_completed

func get_revealed_text() -> String:
	return _revealed_text

func _complete_swipe() -> void:
	_stage_completed = true
	_freeze_visual = 0.035
	_cursor.call("dissolve_tag", _stage_index)
	_cursor.call("step_visuals", 0.62)
	if _stage_index == 1:
		_revealed_text = "今天，先吃口热的。"
		if _stage_cards.size() >= 3:
			var left: Node3D = _stage_cards[0]
			left.position.x = 0.0
			left.scale.x = 2.18
			_stage_labels[0].text = _revealed_text
			_stage_cards[1].visible = false
			_stage_cards[2].visible = false
	else:
		_revealed_text = "其实很想有人陪"
		if _stage_cards.size() >= 2:
			_stage_cards[1].visible = false
			_truth_card.visible = true
			_truth_card.position.y = -0.06
			_truth_label.modulate = Color("#5A321E")
		_lamp.light_energy = 1.15

func _complete_wedge() -> void:
	_stage_completed = true
	_freeze_visual = 0.035
	_revealed_text = "有一点累，但撑住了"
	_wedge_amount = 1.0
	_apply_wedge_positions()
	_truth_card.scale = Vector3.ONE
	_truth_label.modulate = Color("#5A321E")
	_lamp.light_energy = 1.05

func _apply_wedge_positions() -> void:
	if _stage_cards.size() < 2:
		return
	var spread: float = 0.62 + _wedge_amount * 1.72
	_stage_cards[0].position.x = -spread
	_stage_cards[1].position.x = spread
	_gap_glow.scale.x = 0.5 + _wedge_amount * 2.0
	_gap_glow.visible = not _stage_completed
	if _truth_card != null and not _stage_completed:
		_truth_card.scale.x = 0.12 + _wedge_amount * 0.88
		_truth_label.modulate = Color(0.17, 0.13, 0.10, clampf(_wedge_amount * 1.2, 0.0, 1.0))

func _update_gap_glow(delta: float) -> void:
	if _stage_index != 3 or _gap_glow == null:
		return
	var pulse: float = 0.82 + sin(Time.get_ticks_msec() * 0.004) * 0.12
	var gap_material: StandardMaterial3D = _gap_glow.material_override as StandardMaterial3D
	if gap_material != null:
		gap_material.albedo_color = Color(1.0, 0.72, 0.67, 1.0)
		gap_material.emission_enabled = true
		gap_material.emission = Color(1.0, 0.35, 0.28, 1.0)
		gap_material.emission_energy_multiplier = pulse

func _swipe_world_point(ratio: float) -> Vector3:
	var x: float = lerpf(-1.25, 1.25, ratio)
	return Vector3(x, -0.04, 0.42)

func _point_in_target(screen_position: Vector2) -> bool:
	var size: Vector2 = get_viewport().get_visible_rect().size
	var nx: float = screen_position.x / maxf(size.x, 1.0)
	var ny: float = screen_position.y / maxf(size.y, 1.0)
	if _stage_index == 3:
		return absf(nx - 0.5) < 0.08 and ny > 0.32 and ny < 0.70
	return nx > 0.28 and nx < 0.72 and ny > 0.30 and ny < 0.72

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if not key_event.pressed or key_event.echo:
			return
		if key_event.keycode == KEY_1:
			load_stage(1)
		elif key_event.keycode == KEY_2:
			load_stage(2)
		elif key_event.keycode == KEY_3:
			load_stage(3)
		elif key_event.keycode == KEY_R:
			load_stage(_stage_index)
	elif event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		if not _mouse_swiping and _point_in_target(motion.position):
			simulate_hover_target()
		if _mouse_swiping:
			var size: Vector2 = get_viewport().get_visible_rect().size
			var ratio: float = clampf(motion.position.x / maxf(size.x, 1.0), 0.0, 1.0)
			if _stage_index == 3:
				simulate_wedge_drag(absf(ratio - 0.5) * 2.0, false)
			else:
				simulate_swipe(_last_mouse_ratio, ratio, 3)
			_last_mouse_ratio = ratio
	elif event is InputEventMouseButton:
		var mouse: InputEventMouseButton = event as InputEventMouseButton
		if mouse.button_index != MOUSE_BUTTON_LEFT:
			return
		var size: Vector2 = get_viewport().get_visible_rect().size
		var ratio: float = clampf(mouse.position.x / maxf(size.x, 1.0), 0.0, 1.0)
		if mouse.pressed and _point_in_target(mouse.position):
			_mouse_swiping = true
			_last_mouse_ratio = ratio
			simulate_hover_target()
			if _stage_index == 3:
				simulate_wedge_drag(absf(ratio - 0.5) * 2.0, false)
		else:
			if _mouse_swiping:
				if _stage_index == 3:
					simulate_wedge_drag(absf(ratio - 0.5) * 2.0, true)
				else:
					simulate_swipe(_last_mouse_ratio, ratio, 3)
					simulate_swipe_release()
			_mouse_swiping = false

func _update_button_state() -> void:
	for i: int in range(_stage_buttons.size()):
		_stage_buttons[i].disabled = i + 1 == _stage_index

func cleanup() -> void:
	if _cursor != null and _cursor.has_method("cleanup"):
		_cursor.call("cleanup")
	_clear_cards()
	if is_instance_valid(_cursor):
		_cursor.queue_free()
	_cursor = null
