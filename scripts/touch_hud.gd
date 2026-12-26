class_name TouchHud
extends CanvasLayer

signal joystick_changed(vec: Vector2)
signal attack_pressed()
signal dash_pressed()
signal reset_pressed()
signal camera_toggle_pressed()
signal camera_dragged(delta_x: float)

var _player_hp_bar: ProgressBar
var _enemy_hp_bar: ProgressBar
var _state_label: Label
var _stats_label: Label
var _banner_label: Label
var _dash_btn: Button
var _joystick: Control

var _banner_timer: float = 0.0
var _camera_touch_id: int = -1
var _last_cam_x: float = 0.0


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Top translucent status bar
	var top_panel := PanelContainer.new()
	top_panel.anchor_left = 0.0
	top_panel.anchor_right = 1.0
	top_panel.anchor_top = 0.0
	top_panel.anchor_bottom = 0.0
	top_panel.offset_left = 18
	top_panel.offset_top = 42
	top_panel.offset_right = -18
	top_panel.offset_bottom = 178
	var top_style := StyleBoxFlat.new()
	top_style.bg_color = Color(0.06, 0.09, 0.15, 0.78)
	top_style.corner_radius_top_left = 16
	top_style.corner_radius_top_right = 16
	top_style.corner_radius_bottom_left = 16
	top_style.corner_radius_bottom_right = 16
	top_style.border_color = Color(0.28, 0.56, 0.88, 0.55)
	top_style.set_border_width_all(2)
	top_style.set_content_margin_all(12)
	top_panel.add_theme_stylebox_override("panel", top_style)
	root.add_child(top_panel)

	var top_vbox := VBoxContainer.new()
	top_vbox.add_theme_constant_override("separation", 8)
	top_panel.add_child(top_vbox)

	# Row 1: HP Bars
	var bars_row := HBoxContainer.new()
	bars_row.add_theme_constant_override("separation", 16)
	top_vbox.add_child(bars_row)

	var p_col := VBoxContainer.new()
	p_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars_row.add_child(p_col)
	var p_title := Label.new()
	p_title.text = "HERO HP"
	p_title.add_theme_font_size_override("font_size", 18)
	p_title.add_theme_color_override("font_color", Color(0.55, 0.86, 1.0))
	p_col.add_child(p_title)
	_player_hp_bar = _make_hp_bar(Color(0.18, 0.72, 1.0))
	p_col.add_child(_player_hp_bar)

	var e_col := VBoxContainer.new()
	e_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars_row.add_child(e_col)
	var e_title := Label.new()
	e_title.text = "DUMMY HP"
	e_title.add_theme_font_size_override("font_size", 18)
	e_title.add_theme_color_override("font_color", Color(1.0, 0.56, 0.45))
	e_col.add_child(e_title)
	_enemy_hp_bar = _make_hp_bar(Color(0.95, 0.30, 0.25))
	e_col.add_child(_enemy_hp_bar)

	# Row 2: State + Stats + Utility buttons
	var meta_row := HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 10)
	top_vbox.add_child(meta_row)

	_state_label = Label.new()
	_state_label.text = "STATE: IDLE"
	_state_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_state_label.add_theme_font_size_override("font_size", 18)
	_state_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	meta_row.add_child(_state_label)

	_stats_label = Label.new()
	_stats_label.text = "KO: 0 | FPS: 60"
	_stats_label.add_theme_font_size_override("font_size", 18)
	_stats_label.add_theme_color_override("font_color", Color(0.98, 0.84, 0.42))
	meta_row.add_child(_stats_label)

	var cam_btn := _make_small_button("CAM", Color(0.22, 0.34, 0.52))
	cam_btn.pressed.connect(func(): camera_toggle_pressed.emit())
	meta_row.add_child(cam_btn)

	var reset_btn := _make_small_button("RESET", Color(0.35, 0.26, 0.46))
	reset_btn.pressed.connect(func(): reset_pressed.emit())
	meta_row.add_child(reset_btn)

	# Combat feedback banner
	_banner_label = Label.new()
	_banner_label.anchor_left = 0.0
	_banner_label.anchor_right = 1.0
	_banner_label.anchor_top = 0.0
	_banner_label.anchor_bottom = 0.0
	_banner_label.offset_top = 196
	_banner_label.offset_bottom = 248
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", 28)
	_banner_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.40))
	_banner_label.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.10))
	_banner_label.add_theme_constant_override("outline_size", 6)
	_banner_label.text = "DRAG LEFT TO MOVE • TAP ATK / DASH"
	_banner_timer = 5.0
	root.add_child(_banner_label)

	# Bottom-Left Virtual ThumbStick
	_joystick = ThumbStick.new()
	_joystick.anchor_left = 0.0
	_joystick.anchor_right = 0.0
	_joystick.anchor_top = 1.0
	_joystick.anchor_bottom = 1.0
	_joystick.offset_left = 36
	_joystick.offset_top = -268
	_joystick.offset_right = 256
	_joystick.offset_bottom = -48
	_joystick.vector_changed.connect(func(v: Vector2): joystick_changed.emit(v))
	root.add_child(_joystick)

	# Bottom-Right Action Buttons (ATK & DASH)
	var atk_btn := _make_action_button("ATK", Color(0.92, 0.34, 0.14), Color(1.0, 0.72, 0.42), 146)
	atk_btn.anchor_left = 1.0
	atk_btn.anchor_right = 1.0
	atk_btn.anchor_top = 1.0
	atk_btn.anchor_bottom = 1.0
	atk_btn.offset_left = -182
	atk_btn.offset_top = -202
	atk_btn.offset_right = -36
	atk_btn.offset_bottom = -56
	atk_btn.pressed.connect(func(): attack_pressed.emit())
	root.add_child(atk_btn)

	_dash_btn = _make_action_button("DASH", Color(0.10, 0.58, 0.86), Color(0.55, 0.92, 1.0), 114)
	_dash_btn.anchor_left = 1.0
	_dash_btn.anchor_right = 1.0
	_dash_btn.anchor_top = 1.0
	_dash_btn.anchor_bottom = 1.0
	_dash_btn.offset_left = -316
	_dash_btn.offset_top = -170
	_dash_btn.offset_right = -202
	_dash_btn.offset_bottom = -56
	_dash_btn.pressed.connect(func(): dash_pressed.emit())
	root.add_child(_dash_btn)


func _make_hp_bar(fill_color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 100
	bar.value = 100
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 22)

	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.14, 0.17, 0.24)
	bg.set_corner_radius_all(8)
	bar.add_theme_stylebox_override("background", bg)

	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(8)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


func _make_small_button(label_text: String, bg_color: Color) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(82, 36)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 16)
	var st := StyleBoxFlat.new()
	st.bg_color = bg_color
	st.set_corner_radius_all(10)
	btn.add_theme_stylebox_override("normal", st)
	var st_p := st.duplicate()
	st_p.bg_color = bg_color.lightened(0.18)
	btn.add_theme_stylebox_override("pressed", st_p)
	btn.add_theme_stylebox_override("hover", st_p)
	return btn


func _make_action_button(label_text: String, bg_color: Color, border_color: Color, diameter: int) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 28 if diameter > 130 else 22)
	btn.add_theme_color_override("font_color", Color.WHITE)
	var radius := diameter / 2
	var st := StyleBoxFlat.new()
	st.bg_color = bg_color
	st.border_color = border_color
	st.set_border_width_all(4)
	st.set_corner_radius_all(radius)
	btn.add_theme_stylebox_override("normal", st)

	var st_p := st.duplicate()
	st_p.bg_color = bg_color.lightened(0.22)
	btn.add_theme_stylebox_override("pressed", st_p)
	btn.add_theme_stylebox_override("hover", st_p)
	return btn


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _camera_touch_id == -1:
			# Allow camera rotation drag in upper 65% of viewport
			var vh: float = get_viewport().get_visible_rect().size.y
			if touch.position.y > 180.0 and touch.position.y < vh * 0.68:
				_camera_touch_id = touch.index
				_last_cam_x = touch.position.x
		elif not touch.pressed and touch.index == _camera_touch_id:
			_camera_touch_id = -1
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _camera_touch_id:
			var dx: float = drag.position.x - _last_cam_x
			_last_cam_x = drag.position.x
			camera_dragged.emit(dx)


func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= delta
		_banner_label.modulate.a = clampf(_banner_timer / 0.6, 0.0, 1.0)
	else:
		_banner_label.modulate.a = 0.0


func update_player_hp(cur: int, mx: int) -> void:
	_player_hp_bar.max_value = mx
	_player_hp_bar.value = cur


func update_enemy_hp(cur: int, mx: int) -> void:
	_enemy_hp_bar.max_value = mx
	_enemy_hp_bar.value = cur


func update_state(state_name: String, combo_step: int) -> void:
	if state_name == "ATTACK":
		_state_label.text = "STATE: ATK C%d" % combo_step
	else:
		_state_label.text = "STATE: %s" % state_name


func update_stats(ko_count: int, fps: int, dash_cd_ratio: float) -> void:
	_stats_label.text = "KO: %d | FPS: %d" % [ko_count, fps]
	if dash_cd_ratio > 0.01:
		_dash_btn.modulate = Color(0.60, 0.65, 0.72, 0.85)
		_dash_btn.text = "%.1fs" % (dash_cd_ratio * 0.8)
	else:
		_dash_btn.modulate = Color(1.0, 1.0, 1.0, 1.0)
		_dash_btn.text = "DASH"


func show_banner(msg: String, color: Color = Color(1.0, 0.92, 0.40), duration: float = 1.4) -> void:
	_banner_label.text = msg
	_banner_label.add_theme_color_override("font_color", color)
	_banner_label.modulate.a = 1.0
	_banner_timer = duration


class ThumbStick extends Control:
	signal vector_changed(vec: Vector2)

	var _touch_index: int = -1
	var _knob_offset: Vector2 = Vector2.ZERO
	var _radius: float = 82.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		var center: Vector2 = size * 0.5
		if event is InputEventScreenTouch:
			var touch := event as InputEventScreenTouch
			if touch.pressed and _touch_index == -1:
				_touch_index = touch.index
				_update_knob(touch.position - center)
				accept_event()
			elif not touch.pressed and touch.index == _touch_index:
				_reset_knob()
				accept_event()
		elif event is InputEventScreenDrag:
			var drag := event as InputEventScreenDrag
			if drag.index == _touch_index:
				_update_knob(drag.position - center)
				accept_event()
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed and _touch_index == -1:
					_touch_index = 99
					_update_knob(mb.position - center)
					accept_event()
				elif not mb.pressed and _touch_index == 99:
					_reset_knob()
					accept_event()
		elif event is InputEventMouseMotion and _touch_index == 99:
			var mm := event as InputEventMouseMotion
			_update_knob(mm.position - center)
			accept_event()

	func _update_knob(offset: Vector2) -> void:
		if offset.length() > _radius:
			offset = offset.normalized() * _radius
		_knob_offset = offset
		vector_changed.emit(_knob_offset / _radius)
		queue_redraw()

	func _reset_knob() -> void:
		_touch_index = -1
		_knob_offset = Vector2.ZERO
		vector_changed.emit(Vector2.ZERO)
		queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		draw_circle(center, _radius + 8.0, Color(0.06, 0.10, 0.18, 0.55))
		draw_arc(center, _radius + 8.0, 0.0, TAU, 48, Color(0.42, 0.76, 1.0, 0.72), 4.0)
		draw_circle(center + _knob_offset, 34.0, Color(0.24, 0.66, 1.0, 0.88))
		draw_arc(center + _knob_offset, 34.0, 0.0, TAU, 32, Color(0.85, 0.96, 1.0, 0.95), 3.0)
