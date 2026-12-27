class_name TitleScreen
extends Control

## Minimal Cinema Title Screen for 《给明天留一份》 ("85% Pure Picture" rule).
## Displays full-bleed warm Chinese window key art, clean title lockup,
## ONLY two clear actions ("开始故事", plus "继续故事" when a save exists),
## and compact, labeled corner audio/subtitle toggles. Zero mode-catalog clutter.

signal start_requested()
signal continue_requested()
signal audio_toggled(enabled: bool)
signal subtitles_toggled(enabled: bool)
signal settings_patch_requested(patch: Dictionary)

const FONT_PATH: String = "res://assets/fonts/lxgw_wenkai.ttf"
const KEY_ART_CANDIDATES: Array[String] = [
	"res://assets/scenes/scene_00_title_warm_window.png",
	"res://assets/cinema/scene_00_title_warm_window/02_hero.png",
]

const DEFAULT_TITLE: String = "给明天留一份"
const DEFAULT_SUBTITLE: String = "雨夜里，点选你会做的事。故事会接着回应。"
const DEFAULT_ENTER: String = "开始故事"
const DEFAULT_CONTINUE: String = "继续故事"

const COLOR_WARM_COTTON: Color = Color(0.973, 0.953, 0.910, 1.0)
const COLOR_WARM_PLASTER: Color = Color(0.902, 0.875, 0.824, 0.90)
const COLOR_PRACTICAL_AMBER: Color = Color(0.949, 0.714, 0.427, 1.0)
const COLOR_SLATE_SCRIM: Color = Color(0.086, 0.114, 0.153, 1.0)
const COLOR_ACTION_INK: Color = Color(0.196, 0.146, 0.104, 1.0)
const COLOR_CORNER_REST_ALPHA: float = 0.82
const COLOR_CORNER_ACTIVE_ALPHA: float = 1.0

const BASE_TITLE_SIZE: int = 54
const BASE_SUBTITLE_SIZE: int = 18
const BASE_BUTTON_SIZE: int = 22
const BASE_CORNER_BUTTON_SIZE: int = 15
const TITLE_FADE_DURATION_SEC: float = 0.18

var _built: bool = false
var _font: Font = null
var _can_continue: bool = false
var _audio_enabled: bool = true
var _subtitles_enabled: bool = true
var _font_scale: float = 1.0
var _reduced_motion: bool = false
var _fade_tween: Tween = null
var _corner_tween: Tween = null

var _fallback_backdrop: _KeyArtFallbackBackdrop = null
var _key_art_rect: TextureRect = null
var _left_scrim: TextureRect = null
var _safe_margin: MarginContainer = null
var _title_label: Label = null
var _subtitle_label: Label = null
var _enter_button: Button = null
var _continue_button: Button = null
var _enter_underline: ColorRect = null
var _continue_underline: ColorRect = null
var _enter_focus_dot: ColorRect = null
var _continue_focus_dot: ColorRect = null
var _corner_box: HBoxContainer = null
var _audio_button: Button = null
var _subtitle_button: Button = null
var _audio_icon: _CornerGlyphIcon = null
var _subtitle_icon: _CornerGlyphIcon = null


func _ready() -> void:
	ensure_layout()
	add_to_group(&"qa_hud")
	add_to_group(&"qa_title")
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)
	_apply_safe_area.call_deferred()
	_update_typography()
	_update_focus_neighbors()
	if visible:
		focus_primary_action.call_deferred()


func ensure_layout() -> void:
	if _built:
		return
	_built = true
	name = "TitleScreen"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_load_font()
	_build_tree()
	_try_load_default_key_art()
	render(_can_continue, DEFAULT_TITLE, DEFAULT_ENTER, DEFAULT_CONTINUE, DEFAULT_SUBTITLE)


func render(
	can_continue: bool,
	title_text: String = DEFAULT_TITLE,
	enter_text: String = DEFAULT_ENTER,
	continue_text: String = DEFAULT_CONTINUE,
	subtitle_text: String = DEFAULT_SUBTITLE
) -> void:
	ensure_layout()
	_can_continue = can_continue
	_title_label.text = title_text if not title_text.is_empty() else DEFAULT_TITLE
	_subtitle_label.text = subtitle_text
	_subtitle_label.visible = not subtitle_text.is_empty()
	_enter_button.text = enter_text if not enter_text.is_empty() else DEFAULT_ENTER
	_continue_button.text = continue_text if not continue_text.is_empty() else DEFAULT_CONTINUE
	_continue_button.visible = _can_continue
	_continue_button.disabled = not _can_continue
	_continue_underline.visible = _can_continue
	_continue_focus_dot.visible = _can_continue
	_update_button_visual_states()
	_update_focus_neighbors()
	if visible and is_inside_tree():
		focus_primary_action()


func set_can_continue(can_continue: bool) -> void:
	ensure_layout()
	_can_continue = can_continue
	_continue_button.visible = _can_continue
	_continue_button.disabled = not _can_continue
	_continue_underline.visible = _can_continue
	_continue_focus_dot.visible = _can_continue
	_update_button_visual_states()
	_update_focus_neighbors()


func set_key_art(texture: Texture2D) -> void:
	ensure_layout()
	_key_art_rect.texture = texture
	_key_art_rect.visible = texture != null
	_fallback_backdrop.visible = texture == null


func set_key_art_path(path: String) -> void:
	ensure_layout()
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var loaded: Resource = load(path)
	if loaded is Texture2D:
		set_key_art(loaded as Texture2D)


func refresh_key_art() -> bool:
	ensure_layout()
	for candidate: String in KEY_ART_CANDIDATES:
		if ResourceLoader.exists(candidate):
			var loaded: Resource = load(candidate)
			if loaded is Texture2D:
				set_key_art(loaded as Texture2D)
				return true
	return false


func set_audio_enabled(enabled: bool) -> void:
	ensure_layout()
	_audio_enabled = enabled
	_audio_button.set_pressed_no_signal(not enabled)
	_audio_icon.set_enabled(enabled)
	_audio_button.text = "声音 开" if enabled else "声音 关"
	_audio_button.tooltip_text = "声音：开" if enabled else "声音：关"


func set_subtitles_enabled(enabled: bool) -> void:
	ensure_layout()
	_subtitles_enabled = enabled
	_subtitle_button.set_pressed_no_signal(not enabled)
	_subtitle_icon.set_enabled(enabled)
	_subtitle_button.text = "字幕 开" if enabled else "字幕 关"
	_subtitle_button.tooltip_text = "字幕：开" if enabled else "字幕：关"


func set_font_scale(scale: float) -> void:
	_font_scale = clampf(scale, 1.0, 1.35)
	if _built:
		_update_typography()


func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled


func apply_settings(snapshot: Dictionary) -> void:
	ensure_layout()
	if snapshot.has("font_scale"):
		set_font_scale(float(snapshot.get("font_scale", 1.0)))
	if snapshot.has("reduced_motion"):
		set_reduced_motion(bool(snapshot.get("reduced_motion", false)))
	if snapshot.has("captions_enabled"):
		set_subtitles_enabled(bool(snapshot.get("captions_enabled", true)))
	if snapshot.has("master_linear"):
		set_audio_enabled(float(snapshot.get("master_linear", 1.0)) > 0.001)


func show_screen(can_continue: bool, reduced_motion: bool = false) -> void:
	ensure_layout()
	_reduced_motion = reduced_motion
	set_can_continue(can_continue)
	_kill_fade_tween()
	visible = true
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if _reduced_motion:
		modulate.a = 1.0
	else:
		modulate.a = 0.0
		_fade_tween = create_tween()
		_fade_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		_fade_tween.tween_property(self, "modulate:a", 1.0, TITLE_FADE_DURATION_SEC)
	focus_primary_action()


func hide_screen(reduced_motion: bool = false) -> void:
	ensure_layout()
	_reduced_motion = reduced_motion
	_kill_fade_tween()
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	if _reduced_motion or not is_inside_tree():
		modulate.a = 0.0
		visible = false
		return
	_fade_tween = create_tween()
	_fade_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	_fade_tween.tween_property(self, "modulate:a", 0.0, 0.24)
	_fade_tween.tween_callback(_on_hide_finished)


func focus_primary_action() -> void:
	if not _built or not visible or not is_inside_tree():
		return
	if _can_continue and _continue_button.visible:
		_continue_button.grab_focus()
	else:
		_enter_button.grab_focus()
	_update_button_visual_states()


func get_visible_action_count() -> int:
	if not _built:
		return 0
	var count: int = 0
	if _enter_button.visible:
		count += 1
	if _continue_button.visible:
		count += 1
	return count


func prepare_shutdown() -> void:
	_kill_fade_tween()
	if _corner_tween != null and _corner_tween.is_valid():
		_corner_tween.kill()
	_corner_tween = null


func _load_font() -> void:
	if ResourceLoader.exists(FONT_PATH):
		var res: Resource = load(FONT_PATH)
		if res is Font:
			_font = res as Font


func _try_load_default_key_art() -> void:
	for candidate: String in KEY_ART_CANDIDATES:
		if ResourceLoader.exists(candidate):
			var loaded: Resource = load(candidate)
			if loaded is Texture2D:
				set_key_art(loaded as Texture2D)
				return


func _build_tree() -> void:
	_fallback_backdrop = _KeyArtFallbackBackdrop.new()
	_fallback_backdrop.name = "WarmWindowFallback"
	_fallback_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fallback_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fallback_backdrop)

	_key_art_rect = TextureRect.new()
	_key_art_rect.name = "KeyArt"
	_key_art_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_key_art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_key_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_key_art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_key_art_rect.visible = false
	add_child(_key_art_rect)

	_left_scrim = TextureRect.new()
	_left_scrim.name = "RightRainWindowScrim"
	_left_scrim.anchor_left = 0.44
	_left_scrim.anchor_top = 0.0
	_left_scrim.anchor_right = 1.0
	_left_scrim.anchor_bottom = 0.62
	_left_scrim.offset_left = 0.0
	_left_scrim.offset_top = 0.0
	_left_scrim.offset_right = 0.0
	_left_scrim.offset_bottom = 0.0
	_left_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_left_scrim.stretch_mode = TextureRect.STRETCH_SCALE
	_left_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left_scrim.texture = _create_right_window_scrim_texture()
	add_child(_left_scrim)

	_safe_margin = MarginContainer.new()
	_safe_margin.name = "SafeMargin"
	_safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe_margin.add_theme_constant_override("margin_left", 48)
	_safe_margin.add_theme_constant_override("margin_top", 36)
	_safe_margin.add_theme_constant_override("margin_right", 40)
	_safe_margin.add_theme_constant_override("margin_bottom", 44)
	add_child(_safe_margin)

	var content_root: Control = Control.new()
	content_root.name = "ContentRoot"
	content_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe_margin.add_child(content_root)

	# Calibrated to scene_00_title_warm_window.png: sits cleanly over the calm upper-right
	# rain-window blue sky (lum=0.12-0.15), keeping lamp, steaming bowl, paper note, and pothos 100% clear.
	var title_column: VBoxContainer = VBoxContainer.new()
	title_column.name = "TitleLockup"
	title_column.anchor_left = 0.53
	title_column.anchor_top = 0.10
	title_column.anchor_right = 0.96
	title_column.anchor_bottom = 0.54
	title_column.offset_left = 0.0
	title_column.offset_top = 0.0
	title_column.offset_right = 0.0
	title_column.offset_bottom = 0.0
	title_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_column.add_theme_constant_override("separation", 8)
	content_root.add_child(title_column)

	_title_label = Label.new()
	_title_label.name = "TitleLabel"
	_title_label.text = DEFAULT_TITLE
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_label.add_theme_color_override("font_color", COLOR_WARM_COTTON)
	_title_label.add_theme_color_override("font_shadow_color", Color(0.045, 0.065, 0.095, 0.76))
	_title_label.add_theme_constant_override("shadow_offset_x", 0)
	_title_label.add_theme_constant_override("shadow_offset_y", 2)
	_title_label.add_theme_constant_override("shadow_outline_size", 5)
	title_column.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.name = "SubtitleLabel"
	_subtitle_label.text = DEFAULT_SUBTITLE
	_subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.custom_minimum_size = Vector2(0.0, 24.0)
	_subtitle_label.add_theme_color_override("font_color", COLOR_WARM_PLASTER)
	_subtitle_label.add_theme_color_override("font_shadow_color", Color(0.045, 0.065, 0.095, 0.68))
	_subtitle_label.add_theme_constant_override("shadow_offset_x", 0)
	_subtitle_label.add_theme_constant_override("shadow_offset_y", 1)
	_subtitle_label.add_theme_constant_override("shadow_outline_size", 3)
	title_column.add_child(_subtitle_label)

	var breath_spacer: Control = Control.new()
	breath_spacer.name = "BreathSpacer"
	breath_spacer.custom_minimum_size = Vector2(0.0, 22.0)
	breath_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_column.add_child(breath_spacer)

	var actions_box: HBoxContainer = HBoxContainer.new()
	actions_box.name = "QuietActions"
	actions_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	actions_box.add_theme_constant_override("separation", 30)
	title_column.add_child(actions_box)

	var enter_row: VBoxContainer = _create_quiet_action_row(
		"EnterAction",
		DEFAULT_ENTER,
		false
	)
	actions_box.add_child(enter_row)

	var continue_row: VBoxContainer = _create_quiet_action_row(
		"ContinueAction",
		DEFAULT_CONTINUE,
		true
	)
	actions_box.add_child(continue_row)

	# Compact, labeled corner toggles (audio + subtitles)
	_corner_box = HBoxContainer.new()
	_corner_box.name = "CornerToggles"
	_corner_box.anchor_left = 1.0
	_corner_box.anchor_top = 0.0
	_corner_box.anchor_right = 1.0
	_corner_box.anchor_bottom = 0.0
	_corner_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_corner_box.offset_left = -236.0
	_corner_box.offset_top = 0.0
	_corner_box.offset_right = 0.0
	_corner_box.offset_bottom = 36.0
	_corner_box.add_theme_constant_override("separation", 10)
	_corner_box.modulate.a = COLOR_CORNER_REST_ALPHA
	content_root.add_child(_corner_box)

	_audio_icon = _CornerGlyphIcon.new()
	_audio_icon.configure(_CornerGlyphIcon.GlyphKind.AUDIO, true)
	_audio_button = _create_corner_toggle_button("AudioToggle", "声音：开", _audio_icon)
	_audio_button.pressed.connect(_on_audio_toggle_pressed)
	_corner_box.add_child(_audio_button)

	_subtitle_icon = _CornerGlyphIcon.new()
	_subtitle_icon.configure(_CornerGlyphIcon.GlyphKind.SUBTITLE, true)
	_subtitle_button = _create_corner_toggle_button("SubtitleToggle", "字幕：开", _subtitle_icon)
	_subtitle_button.pressed.connect(_on_subtitle_toggle_pressed)
	_corner_box.add_child(_subtitle_button)


func _create_quiet_action_row(row_name: String, label_text: String, is_continue: bool) -> VBoxContainer:
	var row: VBoxContainer = VBoxContainer.new()
	row.name = row_name
	row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 4)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.name = "LabelRow"
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 10)
	row.add_child(hbox)

	var dot_holder: CenterContainer = CenterContainer.new()
	dot_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot_holder.custom_minimum_size = Vector2(10.0, 28.0)
	hbox.add_child(dot_holder)

	var focus_dot: ColorRect = ColorRect.new()
	focus_dot.name = "FocusDot"
	focus_dot.custom_minimum_size = Vector2(6.0, 6.0)
	focus_dot.color = COLOR_PRACTICAL_AMBER
	focus_dot.modulate.a = 0.0
	focus_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot_holder.add_child(focus_dot)

	var btn: Button = Button.new()
	btn.name = "ContinueButton" if is_continue else "EnterButton"
	btn.text = label_text
	btn.flat = false
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.custom_minimum_size = Vector2(112.0, 44.0)
	btn.add_theme_stylebox_override("normal", _create_action_style(is_continue, false, false))
	btn.add_theme_stylebox_override("hover", _create_action_style(is_continue, true, false))
	btn.add_theme_stylebox_override("pressed", _create_action_style(is_continue, true, true, true))
	btn.add_theme_stylebox_override("focus", _create_action_style(is_continue, true, true))
	if is_continue:
		btn.add_theme_color_override("font_color", COLOR_WARM_COTTON)
		btn.add_theme_color_override("font_hover_color", COLOR_WARM_COTTON)
		btn.add_theme_color_override("font_focus_color", COLOR_WARM_COTTON)
		btn.add_theme_color_override("font_pressed_color", COLOR_ACTION_INK)
	else:
		btn.add_theme_color_override("font_color", COLOR_ACTION_INK)
		btn.add_theme_color_override("font_hover_color", COLOR_ACTION_INK)
		btn.add_theme_color_override("font_focus_color", COLOR_ACTION_INK)
		btn.add_theme_color_override("font_pressed_color", COLOR_ACTION_INK)
	btn.focus_entered.connect(_update_button_visual_states)
	btn.focus_exited.connect(_update_button_visual_states)
	btn.mouse_entered.connect(_update_button_visual_states)
	btn.mouse_exited.connect(_update_button_visual_states)
	if is_continue:
		btn.pressed.connect(_on_continue_pressed)
	else:
		btn.pressed.connect(_on_enter_pressed)
	hbox.add_child(btn)

	var underline: ColorRect = ColorRect.new()
	underline.name = "BrassUnderline"
	underline.custom_minimum_size = Vector2(72.0, 2.0)
	underline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	underline.color = COLOR_PRACTICAL_AMBER
	underline.modulate.a = 0.18
	underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(underline)

	if is_continue:
		_continue_button = btn
		_continue_underline = underline
		_continue_focus_dot = focus_dot
	else:
		_enter_button = btn
		_enter_underline = underline
		_enter_focus_dot = focus_dot
	return row


func _create_corner_toggle_button(btn_name: String, tooltip: String, icon_node: _CornerGlyphIcon) -> Button:
	var btn: Button = Button.new()
	btn.name = btn_name
	btn.text = "声音 开" if btn_name == "AudioToggle" else "字幕 开"
	btn.toggle_mode = true
	btn.flat = false
	btn.tooltip_text = tooltip
	btn.focus_mode = Control.FOCUS_ALL
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.custom_minimum_size = Vector2(108.0, 40.0)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_stylebox_override("normal", _create_corner_style(false))
	btn.add_theme_stylebox_override("pressed", _create_corner_style(false))
	btn.add_theme_stylebox_override("hover", _create_corner_style(true))
	btn.add_theme_stylebox_override("focus", _create_corner_style(true))
	btn.add_theme_color_override("font_color", COLOR_WARM_COTTON)
	btn.add_theme_color_override("font_hover_color", COLOR_WARM_COTTON)
	btn.add_theme_color_override("font_focus_color", COLOR_WARM_COTTON)
	btn.add_theme_color_override("font_pressed_color", COLOR_WARM_COTTON)
	btn.mouse_entered.connect(_on_corner_attention_changed)
	btn.mouse_exited.connect(_on_corner_attention_changed)
	btn.focus_entered.connect(_on_corner_attention_changed)
	btn.focus_exited.connect(_on_corner_attention_changed)

	icon_node.anchor_left = 1.0
	icon_node.anchor_top = 0.5
	icon_node.anchor_right = 1.0
	icon_node.anchor_bottom = 0.5
	icon_node.offset_left = -28.0
	icon_node.offset_top = -10.0
	icon_node.offset_right = -8.0
	icon_node.offset_bottom = 10.0
	icon_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(icon_node)
	return btn


func _create_right_window_scrim_texture() -> GradientTexture2D:
	# Soft feathered mist anchored purely over the upper-right rain window sky;
	# zero dimming over the left desk lamp, steaming bowl, paper note, or pothos.
	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.46, 0.80, 1.0])
	grad.colors = PackedColorArray([
		Color(COLOR_SLATE_SCRIM.r, COLOR_SLATE_SCRIM.g, COLOR_SLATE_SCRIM.b, 0.48),
		Color(COLOR_SLATE_SCRIM.r, COLOR_SLATE_SCRIM.g, COLOR_SLATE_SCRIM.b, 0.30),
		Color(COLOR_SLATE_SCRIM.r, COLOR_SLATE_SCRIM.g, COLOR_SLATE_SCRIM.b, 0.08),
		Color(COLOR_SLATE_SCRIM.r, COLOR_SLATE_SCRIM.g, COLOR_SLATE_SCRIM.b, 0.0),
	])
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 256
	tex.height = 160
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.62, 0.34)
	tex.fill_to = Vector2(0.04, 0.96)
	return tex


func _create_action_style(is_continue: bool, active: bool, focused: bool, pressed: bool = false) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	if is_continue:
		sb.bg_color = Color(COLOR_SLATE_SCRIM.r, COLOR_SLATE_SCRIM.g, COLOR_SLATE_SCRIM.b, 0.68 if active else 0.46)
		sb.border_color = COLOR_PRACTICAL_AMBER if focused else Color(COLOR_WARM_COTTON.r, COLOR_WARM_COTTON.g, COLOR_WARM_COTTON.b, 0.62)
	else:
		sb.bg_color = Color(0.973, 0.902, 0.765, 1.0) if not active else Color(1.0, 0.965, 0.88, 1.0)
		sb.border_color = COLOR_PRACTICAL_AMBER
	if pressed:
		sb.bg_color = COLOR_PRACTICAL_AMBER
		sb.border_color = COLOR_WARM_COTTON
	sb.set_border_width_all(2 if active or focused else 1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 7.0
	sb.content_margin_bottom = 7.0
	sb.shadow_color = Color(0.035, 0.045, 0.060, 0.30 if active else 0.20)
	sb.shadow_size = 7 if active else 4
	sb.shadow_offset = Vector2(0.0, 2.0)
	return sb

func _create_corner_style(highlighted: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(COLOR_SLATE_SCRIM.r, COLOR_SLATE_SCRIM.g, COLOR_SLATE_SCRIM.b, 0.76 if highlighted else 0.54)
	sb.border_color = COLOR_PRACTICAL_AMBER if highlighted else Color(0.85, 0.80, 0.72, 0.58)
	sb.set_border_width_all(1 if not highlighted else 2)
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 8.0
	sb.content_margin_right = 26.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


func _update_typography() -> void:
	var vp_w: float = 1280.0
	if is_inside_tree() and get_viewport_rect().size.x > 0.0:
		vp_w = get_viewport_rect().size.x
	var width_factor: float = clampf(vp_w / 1280.0, 0.85, 1.05)
	var title_size: int = roundi(float(BASE_TITLE_SIZE) * lerpf(1.0, _font_scale, 0.42) * width_factor)
	var subtitle_size: int = roundi(float(BASE_SUBTITLE_SIZE) * lerpf(1.0, _font_scale, 0.60) * width_factor)
	var btn_size: int = roundi(float(BASE_BUTTON_SIZE) * _font_scale)
	if _font != null:
		_title_label.add_theme_font_override("font", _font)
		_subtitle_label.add_theme_font_override("font", _font)
		_enter_button.add_theme_font_override("font", _font)
		_continue_button.add_theme_font_override("font", _font)
		_audio_button.add_theme_font_override("font", _font)
		_subtitle_button.add_theme_font_override("font", _font)
	_title_label.add_theme_font_size_override("font_size", title_size)
	_subtitle_label.add_theme_font_size_override("font_size", subtitle_size)
	_enter_button.add_theme_font_size_override("font_size", btn_size)
	_continue_button.add_theme_font_size_override("font_size", btn_size)
	_audio_button.add_theme_font_size_override("font_size", roundi(float(BASE_CORNER_BUTTON_SIZE) * _font_scale))
	_subtitle_button.add_theme_font_size_override("font_size", roundi(float(BASE_CORNER_BUTTON_SIZE) * _font_scale))


func _update_button_visual_states() -> void:
	if not _built:
		return
	var enter_active: bool = _enter_button.has_focus() or _enter_button.is_hovered()
	_enter_underline.modulate.a = 0.92 if enter_active else 0.20
	_enter_focus_dot.modulate.a = 1.0 if enter_active else 0.0

	var continue_active: bool = _continue_button.visible and (_continue_button.has_focus() or _continue_button.is_hovered())
	_continue_underline.modulate.a = 0.92 if continue_active else 0.20
	_continue_focus_dot.modulate.a = 1.0 if continue_active else 0.0


func _update_focus_neighbors() -> void:
	if not _built:
		return
	var enter_path: NodePath = _enter_button.get_path()
	var audio_path: NodePath = _audio_button.get_path()
	var sub_path: NodePath = _subtitle_button.get_path()

	if _can_continue and _continue_button.visible:
		var cont_path: NodePath = _continue_button.get_path()
		_enter_button.focus_neighbor_right = cont_path
		_enter_button.focus_neighbor_left = cont_path
		_enter_button.focus_neighbor_bottom = cont_path
		_enter_button.focus_neighbor_top = audio_path
		_continue_button.focus_neighbor_left = enter_path
		_continue_button.focus_neighbor_right = enter_path
		_continue_button.focus_neighbor_bottom = enter_path
		_continue_button.focus_neighbor_top = sub_path
	else:
		_enter_button.focus_neighbor_left = enter_path
		_enter_button.focus_neighbor_right = enter_path
		_enter_button.focus_neighbor_bottom = enter_path
		_enter_button.focus_neighbor_top = audio_path

	_audio_button.focus_neighbor_left = sub_path
	_audio_button.focus_neighbor_right = sub_path
	_audio_button.focus_neighbor_bottom = enter_path
	_subtitle_button.focus_neighbor_left = audio_path
	_subtitle_button.focus_neighbor_right = audio_path
	_subtitle_button.focus_neighbor_bottom = _continue_button.get_path() if (_can_continue and _continue_button.visible) else enter_path


func _on_corner_attention_changed() -> void:
	var active: bool = (
		_audio_button.is_hovered()
		or _audio_button.has_focus()
		or _subtitle_button.is_hovered()
		or _subtitle_button.has_focus()
	)
	var target_alpha: float = COLOR_CORNER_ACTIVE_ALPHA if active else COLOR_CORNER_REST_ALPHA
	if _corner_tween != null and _corner_tween.is_valid():
		_corner_tween.kill()
	if _reduced_motion or not is_inside_tree():
		_corner_box.modulate.a = target_alpha
		return
	_corner_tween = create_tween()
	_corner_tween.tween_property(_corner_box, "modulate:a", target_alpha, 0.16)


func _on_enter_pressed() -> void:
	start_requested.emit()


func _on_continue_pressed() -> void:
	if _can_continue:
		continue_requested.emit()


func _on_audio_toggle_pressed() -> void:
	set_audio_enabled(not _audio_enabled)
	audio_toggled.emit(_audio_enabled)
	settings_patch_requested.emit({"master_linear": 1.0 if _audio_enabled else 0.0})


func _on_subtitle_toggle_pressed() -> void:
	set_subtitles_enabled(not _subtitles_enabled)
	subtitles_toggled.emit(_subtitles_enabled)
	settings_patch_requested.emit({"captions_enabled": _subtitles_enabled})


func _on_hide_finished() -> void:
	visible = false


func _on_viewport_resized() -> void:
	_apply_safe_area()
	_update_typography()


func _apply_safe_area() -> void:
	if not _built or not is_inside_tree():
		return
	var base_left: int = 48
	var base_top: int = 36
	var base_right: int = 40
	var base_bottom: int = 44
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x < 1000.0:
		base_left = 32
	if OS.has_feature("mobile"):
		var win: Rect2 = Rect2(DisplayServer.window_get_position(), DisplayServer.window_get_size())
		var safe: Rect2 = Rect2(DisplayServer.get_display_safe_area())
		var inner: Rect2 = safe.intersection(win)
		if win.has_area() and inner.has_area() and vp_size.x > 0.0 and vp_size.y > 0.0:
			var units: Vector2 = vp_size / win.size
			var inset_first: Vector2 = (inner.position - win.position) * units
			var inset_last: Vector2 = (win.end - inner.end) * units
			base_left += ceili(inset_first.x)
			base_top += ceili(inset_first.y)
			base_right += ceili(inset_last.x)
			base_bottom += ceili(inset_last.y)
	_safe_margin.add_theme_constant_override("margin_left", base_left)
	_safe_margin.add_theme_constant_override("margin_top", base_top)
	_safe_margin.add_theme_constant_override("margin_right", base_right)
	_safe_margin.add_theme_constant_override("margin_bottom", base_bottom)


func _kill_fade_tween() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null


class _KeyArtFallbackBackdrop:
	extends Control

	func _draw() -> void:
		var rect: Rect2 = Rect2(Vector2.ZERO, size)
		# Rainy slate-blue night interior backdrop (never dead black)
		draw_rect(rect, Color(0.149, 0.204, 0.271, 1.0), true)
		# Soft warm interior wall on right half
		var wall_rect: Rect2 = Rect2(Vector2(size.x * 0.48, 0.0), Vector2(size.x * 0.52, size.y))
		draw_rect(wall_rect, Color(0.220, 0.212, 0.204, 0.85), true)
		# Aluminum window frame hints
		var win_rect: Rect2 = Rect2(Vector2(size.x * 0.08, size.y * 0.08), Vector2(size.x * 0.46, size.y * 0.54))
		draw_rect(win_rect, Color(0.192, 0.278, 0.349, 0.92), true)
		draw_rect(win_rect, Color(0.545, 0.580, 0.600, 0.55), false, 3.0)
		# Distant warm neighborhood windows outside in rain
		var lit_windows: Array[Vector2] = [
			Vector2(0.16, 0.26), Vector2(0.24, 0.32), Vector2(0.35, 0.22),
			Vector2(0.42, 0.38), Vector2(0.19, 0.44), Vector2(0.31, 0.48),
		]
		for pt: Vector2 in lit_windows:
			var wpos: Vector2 = Vector2(size.x * pt.x, size.y * pt.y)
			draw_rect(Rect2(wpos, Vector2(12.0, 8.0)), Color(0.949, 0.745, 0.447, 0.62), true)
		# Warm oak desk band at bottom
		var desk_rect: Rect2 = Rect2(Vector2(0.0, size.y * 0.66), Vector2(size.x, size.y * 0.34))
		draw_rect(desk_rect, Color(0.486, 0.365, 0.255, 1.0), true)
		# Practical 2700K amber lamp pool on desk
		var lamp_center: Vector2 = Vector2(size.x * 0.68, size.y * 0.58)
		for ring: int in range(5, 0, -1):
			var radius: float = float(ring) * size.y * 0.085
			var alpha: float = 0.055 * float(6 - ring)
			draw_circle(lamp_center, radius, Color(0.949, 0.714, 0.427, alpha))


class _CornerGlyphIcon:
	extends Control

	enum GlyphKind { AUDIO = 0, SUBTITLE = 1 }

	var _kind: GlyphKind = GlyphKind.AUDIO
	var _enabled: bool = true

	func configure(kind: GlyphKind, enabled: bool) -> void:
		_kind = kind
		_enabled = enabled
		queue_redraw()

	func set_enabled(enabled: bool) -> void:
		_enabled = enabled
		queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var ink: Color = Color(0.973, 0.953, 0.910, 0.95) if _enabled else Color(0.75, 0.72, 0.68, 0.62)
		if _kind == GlyphKind.AUDIO:
			var speaker: PackedVector2Array = PackedVector2Array([
				c + Vector2(-7.0, -3.0),
				c + Vector2(-3.0, -3.0),
				c + Vector2(1.5, -6.5),
				c + Vector2(1.5, 6.5),
				c + Vector2(-3.0, 3.0),
				c + Vector2(-7.0, 3.0),
			])
			draw_colored_polygon(speaker, ink)
			if _enabled:
				draw_arc(c + Vector2(2.0, 0.0), 4.5, -0.78, 0.78, 12, ink, 1.6, true)
				draw_arc(c + Vector2(2.0, 0.0), 7.8, -0.78, 0.78, 14, ink, 1.5, true)
			else:
				draw_line(c + Vector2(-6.5, -6.5), c + Vector2(7.5, 6.5), Color(0.88, 0.52, 0.38, 0.95), 1.8, true)
		else:
			var box: Rect2 = Rect2(c + Vector2(-8.5, -6.0), Vector2(17.0, 12.0))
			draw_rect(box, ink, false, 1.5)
			draw_line(c + Vector2(-5.5, 1.5), c + Vector2(5.5, 1.5), ink, 1.7, true)
			draw_line(c + Vector2(-3.5, -2.0), c + Vector2(3.5, -2.0), ink, 1.4, true)
			if not _enabled:
				draw_line(c + Vector2(-7.5, -7.0), c + Vector2(7.5, 7.0), Color(0.88, 0.52, 0.38, 0.95), 1.8, true)
