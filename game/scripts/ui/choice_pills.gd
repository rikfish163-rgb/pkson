class_name ChoicePills
extends Control

## Understated floating paper/glass action pills for 《给明天留一份》.
## Strictly at most 3 pills (3–8 CJK chars target), full mouse/touch/keyboard/gamepad focus,
## non-color focus cues, and ZERO psychological labels, scores, or badges.

signal choice_requested(choice_id: StringName)
signal choice_settled(choice_id: StringName)

const FONT_PATH: String = "res://assets/fonts/lxgw_wenkai.ttf"
const MAX_PILLS: int = 3
const STORY_ADVANCE_ID: StringName = &"ui_advance_story"
const CHOICE_ACTIONS: Array[StringName] = [&"choice_1", &"choice_2", &"choice_3"]
const BASE_FONT_SIZE: int = 22
const SETTLE_DURATION_SEC: float = 0.15
const FADE_DURATION_SEC: float = 0.22
const MIN_PILL_WIDTH: float = 118.0
const PILL_HORIZONTAL_PADDING: float = 50.0
const PHRASE_HINT: String = "按住横划，或点下方"

const COLOR_GLASS_IDLE: Color = Color(0.965, 0.945, 0.898, 0.96)
const COLOR_GLASS_BORDER: Color = Color(0.635, 0.545, 0.435, 0.72)
const COLOR_PAPER_ACTIVE: Color = Color(0.992, 0.976, 0.941, 0.98)
const COLOR_INK_LIGHT: Color = Color(0.227, 0.180, 0.141, 1.0)
const COLOR_INK_DARK: Color = Color(0.188, 0.145, 0.110, 1.0)
const COLOR_BRASS_ACCENT: Color = Color(0.745, 0.506, 0.243, 1.0)

var _built: bool = false
var _font: Font = null
var _font_scale: float = 1.0
var _reduced_motion: bool = false
var _selection_locked: bool = false
var _is_vertical_layout: bool = false
var _bottom_clearance_px: float = 96.0
var _choice_ids: Array[StringName] = []
var _choice_labels: Array[String] = []
var _buttons: Array[Button] = []
var _phrase_index: int = -1
var _phrase_text: String = ""
var _phrase_stroke: PhraseStroke = null
var _fade_tween: Tween = null
var _settle_tween: Tween = null

var _anchor_margin: MarginContainer = null
var _pill_container: BoxContainer = null


func _ready() -> void:
	ensure_layout()
	add_to_group(&"qa_choice")
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)
	_apply_safe_area.call_deferred()


func ensure_layout() -> void:
	if _built:
		return
	_built = true
	name = "ChoicePills"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_font()
	_build_tree()
	_hide_immediately()


func present_story_beat(beat: DialogueBeat, reduced_motion: bool) -> void:
	if not beat.choices.is_empty():
		var phrase_turn: Variant = beat.get_meta(&"phrase_turn", {})
		present(beat.choices, [], reduced_motion, phrase_turn if phrase_turn is Dictionary else {})
	elif beat.voice_cue != null or bool(beat.get_meta(&"silence_beat", false)):
		dismiss(true)
	else:
		present_items([STORY_ADVANCE_ID], ["继续剧情"], reduced_motion)


func present(choices: Array[BeatChoice], resolved_labels: Array[String] = [], reduced_motion: bool = false, phrase_turn: Dictionary = {}) -> void:
	var ids: Array[StringName] = []
	var labels: Array[String] = []
	var limit: int = mini(choices.size(), MAX_PILLS)
	for i: int in range(limit):
		var choice: BeatChoice = choices[i]
		if choice == null:
			continue
		ids.append(choice.choice_id)
		var label_text: String = choice.label_text
		if i < resolved_labels.size() and not resolved_labels[i].is_empty():
			label_text = resolved_labels[i]
		labels.append(label_text)
	present_items(ids, labels, reduced_motion, phrase_turn)


func present_dicts(items: Array[Dictionary], reduced_motion: bool = false) -> void:
	var ids: Array[StringName] = []
	var labels: Array[String] = []
	var limit: int = mini(items.size(), MAX_PILLS)
	for i: int in range(limit):
		var entry: Dictionary = items[i]
		var raw_id: String = String(entry.get("choice_id", entry.get("id", "")))
		var raw_label: String = String(entry.get("label_text", entry.get("label", entry.get("text", ""))))
		if raw_id.is_empty() and raw_label.is_empty():
			continue
		ids.append(StringName(raw_id))
		labels.append(raw_label)
	present_items(ids, labels, reduced_motion)


func present_items(choice_ids: Array[StringName], labels: Array[String], reduced_motion: bool = false, phrase_turn: Dictionary = {}) -> void:
	ensure_layout()
	_reduced_motion = reduced_motion
	_kill_tweens()
	_clear_pills()

	var count: int = mini(mini(choice_ids.size(), labels.size()), MAX_PILLS)
	if count <= 0:
		_hide_immediately()
		return

	_selection_locked = false
	for i: int in range(count):
		var clean_label: String = _sanitize_choice_label(labels[i])
		if clean_label.is_empty():
			continue
		_choice_ids.append(choice_ids[i])
		_choice_labels.append(clean_label)

	if _choice_ids.is_empty():
		_hide_immediately()
		return

	_bind_phrase_turn(phrase_turn)
	_rebuild_pills()
	visible = true
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED

	if _reduced_motion or not is_inside_tree():
		modulate.a = 1.0
	else:
		modulate.a = 0.0
		_fade_tween = create_tween()
		_fade_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		_fade_tween.tween_property(self, "modulate:a", 1.0, FADE_DURATION_SEC)

	focus_first_pill()


func dismiss(reduced_motion: bool = false) -> void:
	ensure_layout()
	_reduced_motion = reduced_motion
	_selection_locked = true
	if _phrase_stroke != null:
		_phrase_stroke.disarm()
	_kill_tweens()
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED

	if not visible:
		_clear_pills()
		return

	if _reduced_motion or not is_inside_tree():
		_hide_immediately()
		return

	_fade_tween = create_tween()
	_fade_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	_fade_tween.tween_property(self, "modulate:a", 0.0, 0.18)
	_fade_tween.tween_callback(_hide_immediately)


func set_font_scale(scale: float) -> void:
	_font_scale = clampf(scale, 1.0, 1.35)
	if _built and not _choice_ids.is_empty():
		_rebuild_pills()


func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled


func apply_settings(snapshot: Dictionary) -> void:
	ensure_layout()
	if snapshot.has("font_scale"):
		set_font_scale(float(snapshot.get("font_scale", 1.0)))
	if snapshot.has("reduced_motion"):
		set_reduced_motion(bool(snapshot.get("reduced_motion", false)))


func focus_first_pill() -> void:
	if _buttons.is_empty() or not visible or not is_inside_tree():
		return
	_buttons[0].grab_focus()
	_refresh_pill_markers()


func get_active_pill_count() -> int:
	if not visible:
		return 0
	return _buttons.size()


func get_choice_buttons() -> Array[Button]:
	return _buttons.duplicate()


func set_bottom_clearance_px(clearance_px: float) -> void:
	_bottom_clearance_px = clampf(clearance_px, 44.0, 260.0)
	if not _built or _anchor_margin == null:
		return
	var band_height: float = 228.0 if _is_vertical_layout else 132.0
	_anchor_margin.offset_bottom = -_bottom_clearance_px
	_anchor_margin.offset_top = -(_bottom_clearance_px + band_height)


func get_cluster_rect() -> Rect2:
	if not visible or _buttons.is_empty():
		return Rect2()
	var merged: Rect2 = Rect2()
	var has_any: bool = false
	for btn: Button in _buttons:
		if not btn.is_visible_in_tree():
			continue
		var r: Rect2 = btn.get_global_rect()
		if not r.has_area():
			continue
		if not has_any:
			merged = r
			has_any = true
		else:
			merged = merged.merge(r)
	if has_any and _phrase_stroke != null and _phrase_stroke.is_visible_in_tree():
		merged = merged.merge((_phrase_stroke.get_parent() as Control).get_global_rect())
	return merged


func prepare_shutdown() -> void:
	_kill_tweens()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _selection_locked or _buttons.is_empty():
		return
	var count: int = mini(CHOICE_ACTIONS.size(), _choice_ids.size())
	for idx: int in range(count):
		var action_name: StringName = CHOICE_ACTIONS[idx]
		if InputMap.has_action(action_name) and event.is_action_pressed(action_name, false, true):
			get_viewport().set_input_as_handled()
			_select_pill(idx)
			return


func _load_font() -> void:
	if ResourceLoader.exists(FONT_PATH):
		var res: Resource = load(FONT_PATH)
		if res is Font:
			_font = res as Font


func _build_tree() -> void:
	_anchor_margin = MarginContainer.new()
	_anchor_margin.name = "ChoiceAnchorMargin"
	_anchor_margin.anchor_left = 0.0
	_anchor_margin.anchor_top = 1.0
	_anchor_margin.anchor_right = 1.0
	_anchor_margin.anchor_bottom = 1.0
	_anchor_margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_anchor_margin.offset_left = 0.0
	_anchor_margin.offset_top = -236.0
	_anchor_margin.offset_right = 0.0
	_anchor_margin.offset_bottom = -96.0
	_anchor_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor_margin.add_theme_constant_override("margin_left", 40)
	_anchor_margin.add_theme_constant_override("margin_right", 40)
	_anchor_margin.add_theme_constant_override("margin_top", 8)
	_anchor_margin.add_theme_constant_override("margin_bottom", 8)
	add_child(_anchor_margin)

	_pill_container = _create_box_container(false)
	_anchor_margin.add_child(_pill_container)


func _create_box_container(vertical: bool) -> BoxContainer:
	var box: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	box.name = "PillContainer"
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_SHRINK_END
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 12 if vertical else 18)
	return box


func _rebuild_pills() -> void:
	var had_focus_idx: int = -1
	for i: int in range(_buttons.size()):
		if _buttons[i].has_focus():
			had_focus_idx = i
			break

	var font_size: int = roundi(float(BASE_FONT_SIZE) * _font_scale)
	var available_width: float = _available_pill_width()
	var want_vertical: bool = _should_stack_vertically(font_size, available_width)
	if want_vertical != _is_vertical_layout or _pill_container == null:
		_is_vertical_layout = want_vertical
		if _pill_container != null:
			_anchor_margin.remove_child(_pill_container)
			_pill_container.queue_free()
		_pill_container = _create_box_container(_is_vertical_layout)
		_anchor_margin.add_child(_pill_container)
	else:
		for child: Node in _pill_container.get_children():
			_pill_container.remove_child(child)
			child.queue_free()

	_buttons.clear()
	_phrase_stroke = null
	var style_idle: StyleBoxFlat = _create_pill_style(false, false)
	var style_hover: StyleBoxFlat = _create_pill_style(true, false)
	var style_focus: StyleBoxFlat = _create_pill_style(true, true)
	var style_pressed: StyleBoxFlat = _create_pill_style(true, true, true)

	for i: int in range(_choice_ids.size()):
		var btn: Button = Button.new()
		btn.name = "ChoicePill_%d" % i
		btn.text = _choice_labels[i]
		btn.focus_mode = Control.FOCUS_ALL
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		btn.custom_minimum_size = Vector2(minf(MIN_PILL_WIDTH, available_width), 48.0)
		if _text_width(btn.text, font_size) + PILL_HORIZONTAL_PADDING > available_width:
			btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			btn.custom_minimum_size.x = available_width
		btn.disabled = _selection_locked
		btn.add_theme_stylebox_override("normal", style_idle)
		btn.add_theme_stylebox_override("hover", style_hover)
		btn.add_theme_stylebox_override("pressed", style_pressed)
		btn.add_theme_stylebox_override("focus", style_focus)
		btn.add_theme_color_override("font_color", COLOR_INK_LIGHT)
		btn.add_theme_color_override("font_hover_color", COLOR_INK_DARK)
		btn.add_theme_color_override("font_focus_color", COLOR_INK_DARK)
		btn.add_theme_color_override("font_pressed_color", COLOR_INK_DARK)
		btn.add_theme_font_size_override("font_size", font_size)
		if _font != null:
			btn.add_theme_font_override("font", _font)

		# Left brass focus accent bar (non-color shape cue for accessibility)
		var accent: ColorRect = ColorRect.new()
		accent.name = "FocusAccent"
		accent.anchor_left = 0.0
		accent.anchor_top = 0.5
		accent.anchor_right = 0.0
		accent.anchor_bottom = 0.5
		accent.offset_left = 11.0
		accent.offset_top = -10.0
		accent.offset_right = 17.0
		accent.offset_bottom = 10.0
		accent.color = COLOR_BRASS_ACCENT
		accent.visible = false
		accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(accent)

		btn.pressed.connect(_on_pill_pressed.bind(i))
		btn.gui_input.connect(_on_pill_gui_input.bind(btn))
		btn.focus_entered.connect(_refresh_pill_markers)
		btn.focus_exited.connect(_refresh_pill_markers)
		btn.mouse_entered.connect(_refresh_pill_markers)
		btn.mouse_exited.connect(_refresh_pill_markers)
		btn.add_to_group(&"qa_choice")

		if i == _phrase_index:
			_pill_container.add_child(_create_phrase_option(btn, font_size, available_width))
		else:
			if _phrase_index >= 0 and not _is_vertical_layout:
				btn.size_flags_vertical = Control.SIZE_SHRINK_END
			_pill_container.add_child(btn)
		_buttons.append(btn)

	_wire_focus_neighbors()
	set_bottom_clearance_px(_bottom_clearance_px)
	if had_focus_idx >= 0 and had_focus_idx < _buttons.size() and is_inside_tree():
		_buttons[had_focus_idx].grab_focus()
	_refresh_pill_markers()


func _bind_phrase_turn(phrase_turn: Dictionary) -> void:
	var raw_id: Variant = phrase_turn.get("choice_id")
	var raw_phrase: Variant = phrase_turn.get("phrase")
	if not (raw_id is String or raw_id is StringName) or not raw_phrase is String:
		return
	var phrase: String = String(raw_phrase).replace("\r", " ").replace("\n", " ").strip_edges()
	var index: int = _choice_ids.find(StringName(raw_id))
	if index >= 0 and not String(raw_id).strip_edges().is_empty() and not phrase.is_empty():
		_phrase_index = index
		_phrase_text = phrase


func _create_phrase_option(button: Button, font_size: int, available_width: float) -> VBoxContainer:
	var option: VBoxContainer = VBoxContainer.new()
	option.mouse_filter = Control.MOUSE_FILTER_IGNORE
	option.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	option.size_flags_vertical = Control.SIZE_SHRINK_END
	option.add_theme_constant_override("separation", 4)

	var hint: Label = Label.new()
	hint.text = PHRASE_HINT
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = minf(available_width, ceilf(_text_width(PHRASE_HINT, _phrase_hint_size())))
	hint.add_theme_font_size_override("font_size", _phrase_hint_size())
	hint.add_theme_color_override("font_color", Color("f8ddba"))
	hint.add_theme_color_override("font_outline_color", Color("2b1b16"))
	hint.add_theme_constant_override("outline_size", 4)
	option.add_child(hint)

	_phrase_stroke = PhraseStroke.new()
	_phrase_stroke.text = _phrase_text
	_phrase_stroke.add_theme_font_size_override("font_size", font_size)
	_phrase_stroke.custom_minimum_size = Vector2(minf(available_width, _phrase_width(font_size)), 44.0)
	if _font != null:
		hint.add_theme_font_override("font", _font)
		_phrase_stroke.add_theme_font_override("font", _font)
	if _selection_locked:
		_phrase_stroke.disarm()
	_phrase_stroke.crossed_out.connect(_select_pill.bind(_phrase_index))
	option.add_child(_phrase_stroke)
	option.add_child(button)
	return option


func _available_pill_width() -> float:
	var width: float = size.x if size.x > 0.0 else 1280.0
	return maxf(1.0, width - _anchor_margin.get_theme_constant("margin_left") - _anchor_margin.get_theme_constant("margin_right"))


func _text_width(value: String, font_size: int) -> float:
	var measure_font: Font = _font if _font != null else ThemeDB.fallback_font
	return measure_font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x


func _phrase_width(font_size: int) -> float:
	return ceilf(maxf(64.0, _text_width(_phrase_text, font_size) + 2.0 * PhraseStroke.INSET))


func _phrase_hint_size() -> int:
	return roundi(15.0 * _font_scale)


func _should_stack_vertically(font_size: int, available_width: float) -> bool:
	var estimated_row_width: float = 0.0
	for i: int in range(_choice_labels.size()):
		var pill_width: float = maxf(MIN_PILL_WIDTH, _text_width(_choice_labels[i], font_size) + PILL_HORIZONTAL_PADDING)
		if i == _phrase_index:
			var phrase_option_width: float = maxf(_phrase_width(font_size), _text_width(PHRASE_HINT, _phrase_hint_size()))
			pill_width = maxf(pill_width, phrase_option_width)
		estimated_row_width += pill_width
		if i > 0:
			estimated_row_width += 18.0
	return estimated_row_width > available_width - 24.0


func _wire_focus_neighbors() -> void:
	var count: int = _buttons.size()
	if count <= 0:
		return
	for i: int in range(count):
		var prev_idx: int = (i - 1 + count) % count
		var next_idx: int = (i + 1) % count
		var prev_path: NodePath = _buttons[prev_idx].get_path()
		var next_path: NodePath = _buttons[next_idx].get_path()
		var btn: Button = _buttons[i]
		btn.focus_neighbor_left = prev_path
		btn.focus_neighbor_right = next_path
		btn.focus_neighbor_top = prev_path
		btn.focus_neighbor_bottom = next_path


func _refresh_pill_markers() -> void:
	for btn: Button in _buttons:
		var accent: Node = btn.get_node_or_null("FocusAccent")
		if accent is ColorRect:
			var active: bool = btn.has_focus() or btn.is_hovered()
			(accent as ColorRect).visible = active


func _create_pill_style(active: bool, focused: bool, pressed: bool = false) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	if pressed:
		sb.bg_color = COLOR_BRASS_ACCENT
		sb.border_color = COLOR_INK_DARK
		sb.set_border_width_all(2)
	elif focused:
		sb.bg_color = COLOR_PAPER_ACTIVE
		sb.border_color = COLOR_BRASS_ACCENT
		sb.set_border_width_all(3)
	elif active:
		sb.bg_color = COLOR_PAPER_ACTIVE
		sb.border_color = Color(COLOR_BRASS_ACCENT.r, COLOR_BRASS_ACCENT.g, COLOR_BRASS_ACCENT.b, 0.72)
		sb.set_border_width_all(2)
	else:
		sb.bg_color = COLOR_GLASS_IDLE
		sb.border_color = COLOR_GLASS_BORDER
		sb.set_border_width_all(1)
	sb.set_corner_radius_all(22)
	sb.content_margin_left = 26.0
	sb.content_margin_right = 24.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0
	sb.shadow_color = Color(0.160, 0.118, 0.078, 0.18 if not active else 0.24)
	sb.shadow_size = 4 if pressed else (8 if active else 6)
	sb.shadow_offset = Vector2(0.0, 1.0 if pressed else (2.5 if active else 2.0))
	return sb


func _on_pill_pressed(index: int) -> void:
	_select_pill(index)


func _on_pill_gui_input(event: InputEvent, button: Button) -> void:
	if event is InputEventJoypadButton and event.is_action(&"interact", true):
		button.accept_event()
		if event.is_pressed():
			button.press()


func _select_pill(index: int) -> void:
	if _selection_locked or index < 0 or index >= _choice_ids.size():
		return
	_selection_locked = true
	if _phrase_stroke != null:
		_phrase_stroke.disarm()
	var chosen_id: StringName = _choice_ids[index]
	for btn: Button in _buttons:
		btn.disabled = true

	if _reduced_motion or not is_inside_tree():
		choice_requested.emit(chosen_id)
		choice_settled.emit(chosen_id)
		return

	_kill_settle_tween()
	_settle_tween = create_tween()
	_settle_tween.set_parallel(true)
	for i: int in range(_buttons.size()):
		var target_alpha: float = 1.0 if i == index else 0.22
		var option: Control = (_phrase_stroke.get_parent() as Control) if i == _phrase_index else _buttons[i]
		_settle_tween.tween_property(option, "modulate:a", target_alpha, SETTLE_DURATION_SEC)
	_settle_tween.chain().tween_callback(_on_settle_finished.bind(chosen_id))
	# The story may synchronously replace these buttons on a zero-hold beat.
	choice_requested.emit(chosen_id)


func _on_settle_finished(chosen_id: StringName) -> void:
	_settle_tween = null
	choice_settled.emit(chosen_id)


func _sanitize_choice_label(raw: String) -> String:
	var cleaned: String = raw.replace("\r\n", " ").replace("\n", " ").replace("\r", " ").strip_edges()
	var hard_cap: int = BeatChoice.MAX_CHOICE_CHARS_HARD
	if cleaned.length() > hard_cap:
		return cleaned.substr(0, hard_cap)
	return cleaned


func _clear_pills() -> void:
	_choice_ids.clear()
	_choice_labels.clear()
	_buttons.clear()
	_phrase_index = -1
	_phrase_text = ""
	_phrase_stroke = null
	if _pill_container != null:
		for child: Node in _pill_container.get_children():
			_pill_container.remove_child(child)
			child.queue_free()


func _hide_immediately() -> void:
	if not _built:
		return
	visible = false
	modulate.a = 0.0
	_selection_locked = false
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_clear_pills()


func _kill_settle_tween() -> void:
	if _settle_tween != null and _settle_tween.is_valid():
		_settle_tween.kill()
	_settle_tween = null


func _kill_tweens() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null
	_kill_settle_tween()


func _on_viewport_resized() -> void:
	_apply_safe_area()
	if visible and not _choice_ids.is_empty():
		_rebuild_pills()


func _apply_safe_area() -> void:
	if not _built or not is_inside_tree():
		return
	var margin_l: int = 40
	var margin_r: int = 40
	if OS.has_feature("mobile"):
		var win: Rect2 = Rect2(DisplayServer.window_get_position(), DisplayServer.window_get_size())
		var safe: Rect2 = Rect2(DisplayServer.get_display_safe_area())
		var inner: Rect2 = safe.intersection(win)
		var vp_size: Vector2 = get_viewport_rect().size
		if win.has_area() and inner.has_area() and vp_size.x > 0.0 and vp_size.y > 0.0:
			var units: Vector2 = vp_size / win.size
			margin_l += ceili((inner.position.x - win.position.x) * units.x)
			margin_r += ceili((win.end.x - inner.end.x) * units.x)
	_anchor_margin.add_theme_constant_override("margin_left", margin_l)
	_anchor_margin.add_theme_constant_override("margin_right", margin_r)


class PhraseStroke extends Label:
	signal crossed_out

	const INSET: float = 10.0
	const NO_POINTER: int = -2
	const MOUSE_POINTER: int = -1
	const INK: Color = Color("ef956c")

	var _pointer: int = NO_POINTER
	var _origin: Vector2
	var _tip: Vector2
	var _armed: bool = true
	var _struck: bool = false

	func _init() -> void:
		name = "PhraseStroke"
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_CROSS
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_theme_color_override("font_color", Color("f5d6ac"))
		add_theme_constant_override("line_spacing", 0)
		var paper: StyleBoxFlat = StyleBoxFlat.new()
		paper.bg_color = Color("38251eeb")
		paper.set_corner_radius_all(8)
		paper.content_margin_left = INSET
		paper.content_margin_right = INSET
		paper.content_margin_top = 6.0
		paper.content_margin_bottom = 6.0
		add_theme_stylebox_override("normal", paper)

	func disarm() -> void:
		_armed = false
		_cancel_stroke()

	func _gui_input(event: InputEvent) -> void:
		# The gesture handles native touch so its emulated mouse stream can't submit twice.
		if not _armed or event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_pointer_button(MOUSE_POINTER, event.position, event.pressed, event.canceled)
		elif event is InputEventScreenTouch:
			_pointer_button(event.index, event.position, event.pressed, event.canceled)
		elif event is InputEventMouseMotion and _pointer == MOUSE_POINTER:
			_move_stroke(event.position)
		elif event is InputEventScreenDrag and _pointer == event.index:
			_move_stroke(event.position)

	func _pointer_button(pointer: int, at: Vector2, pressed: bool, canceled: bool) -> void:
		accept_event()
		if pressed:
			if _pointer == NO_POINTER:
				_pointer = pointer
				_origin = at
				_tip = at
			return
		if _pointer != pointer:
			return
		if canceled:
			_cancel_stroke()
			return
		# Count the final segment even when the release follows the press without a motion event.
		_move_stroke(at)
		var span: float = absf(_track_x(_tip.x) - _track_x(_origin.x))
		var required_span: float = maxf(18.0, (size.x - 2.0 * INSET) * 0.55)
		if _pointer == pointer and span >= required_span and span >= absf(_tip.y - _origin.y) * 1.5:
			_struck = true
			disarm()
			crossed_out.emit()
		else:
			_cancel_stroke()

	func _move_stroke(at: Vector2) -> void:
		if absf(at.y - _origin.y) > maxf(22.0, get_line_height() * 0.8):
			_cancel_stroke()
			return
		_tip = at
		queue_redraw()

	func _cancel_stroke() -> void:
		if _pointer != NO_POINTER:
			_pointer = NO_POINTER
			queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_EXIT_TREE or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
			_cancel_stroke()

	func _track_x(x: float) -> float:
		return clampf(x, INSET, size.x - INSET)

	func _draw() -> void:
		var guide_y: float = size.y - 4.0
		if not _struck:
			draw_dashed_line(Vector2(INSET, guide_y), Vector2(size.x - INSET, guide_y), Color("cb9b63a8"), 1.0, 5.0, true, true)
		if _pointer == NO_POINTER and not _struck:
			return

		var line_height: float = float(get_line_height())
		var text_top: float = (size.y - line_height * get_line_count()) * 0.5
		var line: int = clampi(floori((_origin.y - text_top) / line_height), 0, get_line_count() - 1)
		var center_y: float = text_top + (line + 0.5) * line_height
		var start: Vector2 = Vector2(_track_x(_origin.x), center_y + clampf((_origin.y - center_y) * 0.2, -3.0, 3.0))
		var tip: Vector2 = Vector2(_track_x(_tip.x), center_y + clampf((_tip.y - center_y) * 0.2, -3.0, 3.0))
		if absf(tip.x - start.x) < 1.0:
			return
		var shoulder: Vector2 = start.lerp(tip, 0.12) + Vector2(0.0, 0.8)
		var heel: Vector2 = start.lerp(tip, 0.80) - Vector2(0.0, 0.9)
		var weight: float = get_theme_font_size("font_size") / 7.0
		draw_line(start, shoulder, INK, weight * 0.65, true)
		draw_polyline(PackedVector2Array([shoulder, start.lerp(tip, 0.48), heel]), INK, weight, true)
		draw_line(heel, tip, INK, weight * 0.45, true)
