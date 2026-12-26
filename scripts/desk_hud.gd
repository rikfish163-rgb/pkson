class_name DeskHud
extends CanvasLayer

signal act_selected(act_index: int)
signal lamp_toggled()
signal reset_view_pressed()
signal journal_toggled()
signal mute_toggled()

var _title_label: Label
var _sub_label: Label
var _caption_panel: PanelContainer
var _caption_label: Label
var _hint_label: Label
var _act_buttons: Array[Button] = []
var _lamp_btn: Button
var _mute_btn: Button
var _journal_overlay: PanelContainer
var _caption_tween: Tween


func _ready() -> void:
	layer = 10
	_build_ui()


func _build_ui() -> void:
	var root := Control.new()
	root.name = "HudRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Top-left minimal Act & Day card
	var top_card := PanelContainer.new()
	top_card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	top_card.position = Vector2(18, 18)
	top_card.add_theme_stylebox_override("panel", _make_glass_style(Color(0.08, 0.09, 0.12, 0.62), 14))
	root.add_child(top_card)

	var top_vb := VBoxContainer.new()
	top_vb.add_theme_constant_override("separation", 3)
	top_card.add_child(top_vb)

	_title_label = Label.new()
	_title_label.text = "序幕 · Day 1 · 冷灰雨夜"
	_title_label.add_theme_font_size_override("font_size", 18)
	_title_label.add_theme_color_override("font_color", Color(0.96, 0.94, 0.89))
	top_vb.add_child(_title_label)

	_sub_label = Label.new()
	_sub_label.text = "拖拽微调视角 · 点击桌面物件交互 · 幕1可直接在镜面擦雾"
	_sub_label.add_theme_font_size_override("font_size", 12)
	_sub_label.add_theme_color_override("font_color", Color(0.76, 0.79, 0.84))
	top_vb.add_child(_sub_label)

	# Top-right compact utility buttons (Lamp / View Reset / Journal / Mute)
	var util_hb := HBoxContainer.new()
	util_hb.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	util_hb.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	util_hb.position = Vector2(-18, 18)
	util_hb.add_theme_constant_override("separation", 8)
	root.add_child(util_hb)

	_lamp_btn = _make_pill_button("台灯: 开")
	_lamp_btn.pressed.connect(func(): lamp_toggled.emit())
	util_hb.add_child(_lamp_btn)

	var journal_btn := _make_pill_button("手账")
	journal_btn.pressed.connect(func(): journal_toggled.emit())
	util_hb.add_child(journal_btn)

	var reset_btn := _make_pill_button("复位")
	reset_btn.pressed.connect(func(): reset_view_pressed.emit())
	util_hb.add_child(reset_btn)

	_mute_btn = _make_pill_button("声音")
	_mute_btn.pressed.connect(func(): mute_toggled.emit())
	util_hb.add_child(_mute_btn)

	# Bottom dock: narrative caption + 4-Act Switcher bar
	var bottom_vb := VBoxContainer.new()
	bottom_vb.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_vb.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom_vb.offset_left = 18
	bottom_vb.offset_right = -18
	bottom_vb.offset_bottom = -18
	bottom_vb.add_theme_constant_override("separation", 10)
	bottom_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom_vb)

	_caption_panel = PanelContainer.new()
	_caption_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_caption_panel.add_theme_stylebox_override("panel", _make_glass_style(Color(0.07, 0.08, 0.11, 0.74), 12))
	_caption_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_vb.add_child(_caption_panel)

	var cap_vb := VBoxContainer.new()
	cap_vb.add_theme_constant_override("separation", 2)
	_caption_panel.add_child(cap_vb)

	_caption_label = Label.new()
	_caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption_label.custom_minimum_size = Vector2(360, 0)
	_caption_label.add_theme_font_size_override("font_size", 15)
	_caption_label.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88))
	cap_vb.add_child(_caption_label)

	_hint_label = Label.new()
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 11)
	_hint_label.add_theme_color_override("font_color", Color(0.78, 0.74, 0.66))
	cap_vb.add_child(_hint_label)

	# 4-Act Switcher bar
	var act_bar := PanelContainer.new()
	act_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	act_bar.add_theme_stylebox_override("panel", _make_glass_style(Color(0.08, 0.09, 0.12, 0.68), 16))
	bottom_vb.add_child(act_bar)

	var act_hb := HBoxContainer.new()
	act_hb.add_theme_constant_override("separation", 8)
	act_bar.add_child(act_hb)

	var labels := [
		"序幕 · 雨夜",
		"幕1 · 暖灯",
		"幕2 · 余晖",
		"终幕 · 晨光",
	]
	for i in range(labels.size()):
		var btn := _make_pill_button(labels[i])
		var idx := i
		btn.pressed.connect(func(): act_selected.emit(idx))
		act_hb.add_child(btn)
		_act_buttons.append(btn)

	# 《十八天，留下来的三样东西》 soul.md Journal Preview Overlay
	_journal_overlay = PanelContainer.new()
	_journal_overlay.set_anchors_preset(Control.PRESET_CENTER)
	_journal_overlay.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_journal_overlay.grow_vertical = Control.GROW_DIRECTION_BOTH
	_journal_overlay.custom_minimum_size = Vector2(460, 320)
	_journal_overlay.add_theme_stylebox_override("panel", _make_glass_style(Color(0.14, 0.12, 0.10, 0.93), 16))
	_journal_overlay.visible = false
	root.add_child(_journal_overlay)

	var j_vb := VBoxContainer.new()
	j_vb.add_theme_constant_override("separation", 10)
	_journal_overlay.add_child(j_vb)

	var j_head := HBoxContainer.new()
	j_vb.add_child(j_head)

	var j_title := Label.new()
	j_title.text = "《十八天，留下来的三样东西》 · soul.md"
	j_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	j_title.add_theme_font_size_override("font_size", 17)
	j_title.add_theme_color_override("font_color", Color(0.98, 0.92, 0.80))
	j_head.add_child(j_title)

	var close_btn := _make_pill_button("合上手账")
	close_btn.pressed.connect(func(): _journal_overlay.visible = false)
	j_head.add_child(close_btn)

	var j_body := RichTextLabel.new()
	j_body.bbcode_enabled = true
	j_body.fit_content = true
	j_body.custom_minimum_size = Vector2(420, 230)
	j_body.add_theme_font_size_override("normal_font_size", 14)
	j_body.add_theme_color_override("default_color", Color(0.92, 0.89, 0.84))
	j_body.text = (
		"[color=#f0c987]栏① · 留给自己的（Day 4）[/color]\n"
		+ "那一页没有改完，饭还是热来吃了。「今晚先这样。」\n\n"
		+ "[color=#e8a87c]栏② · 别人留下的（Day 11）[/color]\n"
		+ "她问要不要带饭，没有问为什么没回消息。我收下了。\n\n"
		+ "[color=#b8d8be]栏③ · 想递出去的（Day 18）[/color]\n"
		+ "「今天吃了什么，不用急着回。」折好放进抽屉，等我觉得可以的时候再发。"
	)
	j_vb.add_child(j_body)


func set_act_state(act_idx: int, title: String, subtitle: String, caption: String, hint: String) -> void:
	_title_label.text = title
	_sub_label.text = subtitle
	show_caption(caption, hint)
	for i in range(_act_buttons.size()):
		var btn := _act_buttons[i]
		var active := (i == act_idx)
		var bg := Color(0.84, 0.62, 0.36, 0.90) if active else Color(0.16, 0.18, 0.23, 0.72)
		var fg := Color(0.10, 0.08, 0.06) if active else Color(0.90, 0.90, 0.92)
		btn.add_theme_stylebox_override("normal", _make_glass_style(bg, 10))
		btn.add_theme_color_override("font_color", fg)


func show_caption(text: String, hint: String = "") -> void:
	_caption_label.text = text
	_hint_label.text = hint
	_hint_label.visible = not hint.is_empty()
	_caption_panel.modulate.a = 0.0
	if _caption_tween != null and _caption_tween.is_valid():
		_caption_tween.kill()
	_caption_tween = create_tween()
	_caption_tween.tween_property(_caption_panel, "modulate:a", 1.0, 0.32)


func set_lamp_status(is_on: bool) -> void:
	_lamp_btn.text = "台灯: 开" if is_on else "台灯: 关"


func set_mute_status(is_muted: bool) -> void:
	_mute_btn.text = "静音" if is_muted else "声音"


func toggle_journal() -> void:
	_journal_overlay.visible = not _journal_overlay.visible


func _make_pill_button(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_color_override("font_color", Color(0.92, 0.92, 0.94))
	btn.add_theme_stylebox_override("normal", _make_glass_style(Color(0.16, 0.18, 0.23, 0.75), 10))
	btn.add_theme_stylebox_override("hover", _make_glass_style(Color(0.26, 0.29, 0.36, 0.85), 10))
	btn.add_theme_stylebox_override("pressed", _make_glass_style(Color(0.76, 0.56, 0.34, 0.90), 10))
	return btn


func _make_glass_style(bg: Color, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color(1.0, 0.96, 0.88, 0.14)
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	return sb
