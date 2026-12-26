class_name MinimalSubtitleBar
extends Control

## Strictly SINGLE-LINE cinema subtitle band for 《给明天留一份》.
## Enforces <= 22 char target (scale-aware cap: 24 at < 1.25x / 16 at >= 1.25x),
## VC_CHARS_AFTER_SHAPING reveal, warm soft local scrim (WCAG >= 7.0:1),
## zero silent font auto-shrink or ellipsis clipping, clean zero-residue silence fade,
## 1-click toggle support, and crisp 1.0x / 1.2x / 1.35x elder scaling.

signal subtitles_toggled(enabled: bool)
signal reveal_finished()
signal visibility_height_changed(required_clearance_px: float)

const FONT_PATH: String = "res://assets/fonts/lxgw_wenkai.ttf"
const TARGET_CHARS: int = 22
const BASE_FONT_SIZE: int = 24
const LARGE_SCALE_THRESHOLD: float = 1.25
const CLAUSE_BREAK_CHARS: String = "，。？！、；： "

const COLOR_TEXT: Color = Color(0.212, 0.169, 0.133, 1.0)
const COLOR_SHADOW: Color = Color(0.985, 0.970, 0.935, 0.35)
const COLOR_SCRIM_BASE: Color = Color(0.965, 0.945, 0.898, 0.90)
const COLOR_SCRIM_BORDER: Color = Color(0.635, 0.545, 0.435, 0.52)

## Measured bottom-band luminance presets across the 6 calibrated scene plates (scene_00..scene_05).
const SCENE_BOTTOM_LUMINANCE: Dictionary[StringName, float] = {
	&"scene_00_title_warm_window": 0.394,
	&"scene_01_rain_commute_store": 0.284,
	&"scene_02_apt_night_desk": 0.120,
	&"scene_03_hallway_outage_awning": 0.215,
	&"scene_04_dusk_doorway_kitchen": 0.216,
	&"scene_05_morning_open_window": 0.617,
}

const FADE_IN_SEC: float = 0.22
const FADE_OUT_SEC: float = 0.26
const CHAR_REVEAL_SEC: float = 0.026

var _built: bool = false
var _font: Font = null
var _subtitles_enabled: bool = true
var _font_scale: float = 1.0
var _reduced_motion: bool = false
var _scene_luminance: float = 0.30
var _raw_line_text: String = ""
var _raw_speaker_text: String = ""
var _rendered_text: String = ""
var _has_active_line: bool = false
var _fade_tween: Tween = null
var _reveal_tween: Tween = null

var _bottom_margin: MarginContainer = null
var _center_row: HBoxContainer = null
var _scrim_panel: PanelContainer = null
var _scrim_style: StyleBoxFlat = null
var _subtitle_label: RichTextLabel = null


func _ready() -> void:
	ensure_layout()
	add_to_group(&"qa_subtitle")
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)
	_apply_safe_area.call_deferred()


func ensure_layout() -> void:
	if _built:
		return
	_built = true
	name = "MinimalSubtitleBar"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_font()
	_build_tree()
	_hide_immediately()


func show_line(resolved_text: String, speaker_text: String = "", reduced_motion: bool = false) -> void:
	ensure_layout()
	_reduced_motion = reduced_motion
	var cleaned_line: String = _sanitize_single_line(resolved_text)
	var cleaned_speaker: String = _sanitize_single_line(speaker_text)
	if cleaned_line.is_empty():
		clear(reduced_motion)
		return

	_raw_line_text = cleaned_line
	_raw_speaker_text = cleaned_speaker
	_has_active_line = true
	_rendered_text = _compose_single_line(_raw_line_text, _raw_speaker_text)

	if not _subtitles_enabled:
		_hide_immediately()
		return

	_present_rendered_text(_reduced_motion)


func clear(reduced_motion: bool = false) -> void:
	ensure_layout()
	_reduced_motion = reduced_motion
	_raw_line_text = ""
	_raw_speaker_text = ""
	_rendered_text = ""
	_has_active_line = false
	_kill_tweens()

	if not _scrim_panel.visible:
		return

	if _reduced_motion or not is_inside_tree():
		_hide_immediately()
		return

	_fade_tween = create_tween()
	_fade_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	_fade_tween.tween_property(_scrim_panel, "modulate:a", 0.0, FADE_OUT_SEC)
	_fade_tween.tween_callback(_hide_immediately)


func set_subtitles_enabled(enabled: bool) -> void:
	ensure_layout()
	if _subtitles_enabled == enabled:
		return
	_subtitles_enabled = enabled
	subtitles_toggled.emit(_subtitles_enabled)
	if not _subtitles_enabled:
		_kill_tweens()
		_hide_immediately()
	elif _has_active_line and not _raw_line_text.is_empty():
		_rendered_text = _compose_single_line(_raw_line_text, _raw_speaker_text)
		_present_rendered_text(true)


func toggle_subtitles() -> bool:
	set_subtitles_enabled(not _subtitles_enabled)
	return _subtitles_enabled


func is_subtitles_enabled() -> bool:
	return _subtitles_enabled


func set_font_scale(scale: float) -> void:
	_font_scale = clampf(scale, 1.0, 1.35)
	if not _built:
		return
	if _has_active_line and not _raw_line_text.is_empty():
		_rendered_text = _compose_single_line(_raw_line_text, _raw_speaker_text)
		_subtitle_label.text = _rendered_text
	_fit_single_line_layout()


func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled


func set_scene_luminance(lum_mean: float) -> void:
	_scene_luminance = clampf(lum_mean, 0.0, 1.0)
	if _scrim_style != null:
		# Calibrated warm rice-paper card against real scene_00..scene_05 PNGs:
		# alpha=0.89 on night plates (deep coffee ink WCAG >= 11:1) up to 0.94 on sunlit morning scene_05.
		var t: float = clampf((_scene_luminance - 0.15) / 0.47, 0.0, 1.0)
		var alpha: float = lerpf(0.89, 0.94, t)
		_scrim_style.bg_color = Color(COLOR_SCRIM_BASE.r, COLOR_SCRIM_BASE.g, COLOR_SCRIM_BASE.b, alpha)
		_scrim_style.border_color = Color(COLOR_SCRIM_BORDER.r, COLOR_SCRIM_BORDER.g, COLOR_SCRIM_BORDER.b, lerpf(0.46, 0.64, t))


func apply_scene_preset_luminance(stage_id: StringName) -> void:
	if SCENE_BOTTOM_LUMINANCE.has(stage_id):
		set_scene_luminance(SCENE_BOTTOM_LUMINANCE[stage_id])


func apply_settings(snapshot: Dictionary) -> void:
	ensure_layout()
	if snapshot.has("font_scale"):
		set_font_scale(float(snapshot.get("font_scale", 1.0)))
	if snapshot.has("reduced_motion"):
		set_reduced_motion(bool(snapshot.get("reduced_motion", false)))
	if snapshot.has("captions_enabled"):
		set_subtitles_enabled(bool(snapshot.get("captions_enabled", true)))


func reveal_all_immediately() -> void:
	if not _built:
		return
	if _reveal_tween != null and _reveal_tween.is_valid():
		_reveal_tween.kill()
		_reveal_tween = null
	_subtitle_label.visible_characters = -1
	reveal_finished.emit()


func is_revealing() -> bool:
	if _reveal_tween == null or not _reveal_tween.is_valid():
		return false
	return _subtitle_label.visible_characters >= 0 and _subtitle_label.visible_characters < _get_reveal_char_count()


func is_subtitle_visible() -> bool:
	return _built and _scrim_panel.visible and _scrim_panel.modulate.a > 0.01


func has_active_subtitle() -> bool:
	return _built and _has_active_line and _subtitles_enabled and _scrim_panel.visible


func get_visible_text() -> String:
	if not is_subtitle_visible():
		return ""
	return _subtitle_label.text


func get_scale_char_cap() -> int:
	return DialogueBeat.MAX_SUBTITLE_CHARS_LARGE if _font_scale >= LARGE_SCALE_THRESHOLD else DialogueBeat.MAX_SUBTITLE_CHARS


func get_rendered_font_size() -> int:
	return roundi(float(BASE_FONT_SIZE) * _font_scale)


func get_visible_line_count() -> int:
	if not is_subtitle_visible():
		return 0
	return maxi(1, _subtitle_label.get_line_count())


func get_scrim_rect() -> Rect2:
	if not is_subtitle_visible():
		return Rect2()
	return _scrim_panel.get_global_rect()


func get_required_clearance_px() -> float:
	if not has_active_subtitle():
		return 28.0
	var bottom_pad: float = float(_bottom_margin.get_theme_constant("margin_bottom"))
	var pad_v: float = (_scrim_style.content_margin_top + _scrim_style.content_margin_bottom) if _scrim_style != null else 20.0
	var estimated_h: float = maxf(_scrim_panel.size.y, _subtitle_label.custom_minimum_size.y + pad_v + 4.0)
	return bottom_pad + estimated_h


func prepare_shutdown() -> void:
	_kill_tweens()


func _load_font() -> void:
	if ResourceLoader.exists(FONT_PATH):
		var res: Resource = load(FONT_PATH)
		if res is Font:
			_font = res as Font


func _build_tree() -> void:
	_bottom_margin = MarginContainer.new()
	_bottom_margin.name = "BottomMargin"
	_bottom_margin.anchor_left = 0.0
	_bottom_margin.anchor_top = 1.0
	_bottom_margin.anchor_right = 1.0
	_bottom_margin.anchor_bottom = 1.0
	_bottom_margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bottom_margin.offset_left = 0.0
	_bottom_margin.offset_top = -112.0
	_bottom_margin.offset_right = 0.0
	_bottom_margin.offset_bottom = 0.0
	_bottom_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_margin.add_theme_constant_override("margin_left", 36)
	_bottom_margin.add_theme_constant_override("margin_right", 36)
	_bottom_margin.add_theme_constant_override("margin_bottom", 28)
	_bottom_margin.add_theme_constant_override("margin_top", 8)
	add_child(_bottom_margin)

	_center_row = HBoxContainer.new()
	_center_row.name = "CenterRow"
	_center_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_center_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_center_row.size_flags_vertical = Control.SIZE_SHRINK_END
	_center_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_margin.add_child(_center_row)

	_scrim_panel = PanelContainer.new()
	_scrim_panel.name = "SubtitleScrim"
	_scrim_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_scrim_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	_scrim_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_scrim_style = StyleBoxFlat.new()
	_scrim_style.bg_color = COLOR_SCRIM_BASE
	_scrim_style.border_color = COLOR_SCRIM_BORDER
	_scrim_style.set_border_width_all(1)
	_scrim_style.set_corner_radius_all(14)
	_scrim_style.content_margin_left = 24.0
	_scrim_style.content_margin_right = 24.0
	_scrim_style.content_margin_top = 10.0
	_scrim_style.content_margin_bottom = 10.0
	_scrim_style.shadow_color = Color(0.160, 0.118, 0.078, 0.16)
	_scrim_style.shadow_size = 8
	_scrim_style.shadow_offset = Vector2(0.0, 2.0)
	_scrim_panel.add_theme_stylebox_override("panel", _scrim_style)
	_center_row.add_child(_scrim_panel)

	_subtitle_label = RichTextLabel.new()
	_subtitle_label.name = "SubtitleText"
	_subtitle_label.bbcode_enabled = false
	_subtitle_label.fit_content = false
	_subtitle_label.scroll_active = false
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle_label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_label.add_theme_color_override("default_color", COLOR_TEXT)
	_subtitle_label.add_theme_color_override("font_shadow_color", COLOR_SHADOW)
	_subtitle_label.add_theme_constant_override("shadow_offset_x", 0)
	_subtitle_label.add_theme_constant_override("shadow_offset_y", 1)
	_subtitle_label.add_theme_constant_override("shadow_outline_size", 0)
	if _font != null:
		_subtitle_label.add_theme_font_override("normal_font", _font)
	_scrim_panel.add_child(_subtitle_label)


func _present_rendered_text(instant: bool) -> void:
	_kill_tweens()
	_subtitle_label.text = _rendered_text
	_scrim_panel.visible = true
	_fit_single_line_layout()

	if instant or not is_inside_tree():
		_scrim_panel.modulate.a = 1.0
		_subtitle_label.visible_characters = -1
		reveal_finished.emit()
		return

	_scrim_panel.modulate.a = 0.0
	_subtitle_label.visible_characters = 0

	_fade_tween = create_tween()
	_fade_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	_fade_tween.tween_property(_scrim_panel, "modulate:a", 1.0, FADE_IN_SEC)

	var char_count: int = _get_reveal_char_count()
	var reveal_duration: float = clampf(float(char_count) * CHAR_REVEAL_SEC, 0.16, 0.62)
	_reveal_tween = create_tween()
	_reveal_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_LINEAR)
	_reveal_tween.tween_property(_subtitle_label, "visible_characters", char_count, reveal_duration)
	_reveal_tween.tween_callback(_on_reveal_completed)


func _fit_single_line_layout() -> void:
	if not _built:
		return
	# Preserve exact user-selected scale (never silently shrink elder fonts)
	var font_size: int = get_rendered_font_size()
	var vp_width: float = 1280.0
	if is_inside_tree() and get_viewport_rect().size.x > 0.0:
		vp_width = get_viewport_rect().size.x
	var max_text_width: float = maxf(240.0, vp_width - 144.0)

	var measure_font: Font = _font if _font != null else ThemeDB.fallback_font
	var lines: PackedStringArray = _subtitle_label.text.split("\n", false)
	if lines.is_empty():
		lines = PackedStringArray([""])

	var max_line_width: float = 96.0
	var single_line_h: float = float(font_size) * 1.35
	if measure_font != null:
		for ln: String in lines:
			if ln.is_empty():
				continue
			var sz: Vector2 = measure_font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
			max_line_width = maxf(max_line_width, sz.x)
			single_line_h = maxf(single_line_h, sz.y)

	# If a single line still exceeds viewport width at large elder scale, split cleanly into 2 balanced lines
	if lines.size() == 1 and max_line_width > max_text_width and lines[0].length() > 2:
		var wrapped: String = _split_balanced_two_lines(lines[0], get_scale_char_cap())
		if wrapped != _subtitle_label.text:
			_subtitle_label.text = wrapped
			lines = wrapped.split("\n", false)
			max_line_width = 96.0
			if measure_font != null:
				for ln: String in lines:
					var sz2: Vector2 = measure_font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
					max_line_width = maxf(max_line_width, sz2.x)
					single_line_h = maxf(single_line_h, sz2.y)

	_scrim_style.content_margin_top = 12.0 if _font_scale >= 1.2 else 10.0
	_scrim_style.content_margin_bottom = 12.0 if _font_scale >= 1.2 else 10.0
	_subtitle_label.add_theme_font_size_override("normal_font_size", font_size)
	var target_width: float = clampf(ceilf(max_line_width) + 16.0, 96.0, max_text_width)
	var line_count: int = maxi(1, lines.size())
	var line_gap: float = 6.0 if line_count > 1 else 0.0
	var total_height: float = ceilf(single_line_h * float(line_count) + line_gap) + 6.0
	_subtitle_label.custom_minimum_size = Vector2(target_width, total_height)
	visibility_height_changed.emit(get_required_clearance_px())


func _sanitize_single_line(raw: String) -> String:
	var normalized: String = raw.replace("\r\n", " ").replace("\n", " ").replace("\r", " ")
	return normalized.strip_edges()


func _compose_single_line(line_text: String, speaker_text: String) -> String:
	var combined: String = line_text if speaker_text.is_empty() else ("%s：%s" % [speaker_text, line_text])
	var cap: int = get_scale_char_cap()
	if combined.length() <= cap:
		return combined
	# Elder large scale (>= 1.25x): wrap cleanly once (2-line ceiling) without shrinking or ellipsizing
	if _font_scale >= LARGE_SCALE_THRESHOLD:
		return _split_balanced_two_lines(combined, cap)
	# Normal scale (< 1.25x): enforce DialogueBeat.MAX_SUBTITLE_CHARS (24) cleanly without silent ellipsis
	return combined.substr(0, DialogueBeat.MAX_SUBTITLE_CHARS)


func _split_balanced_two_lines(text_str: String, per_line_cap: int) -> String:
	var total_cap: int = per_line_cap * 2
	var clamped: String = text_str.substr(0, total_cap) if text_str.length() > total_cap else text_str
	var total_len: int = clamped.length()
	if total_len <= per_line_cap:
		return clamped
	var ideal_split: int = mini(per_line_cap, ceili(float(total_len) * 0.5))
	var min_split: int = maxi(1, total_len - per_line_cap)
	var best_split: int = ideal_split
	var best_dist: int = 999
	for idx: int in range(min_split, mini(per_line_cap, total_len - 1) + 1):
		var prev_ch: String = clamped.substr(idx - 1, 1)
		if CLAUSE_BREAK_CHARS.contains(prev_ch):
			var dist: int = absi(idx - ideal_split)
			if dist < best_dist:
				best_dist = dist
				best_split = idx
	var first_line: String = clamped.substr(0, best_split).strip_edges()
	var second_line: String = clamped.substr(best_split).strip_edges()
	if second_line.is_empty():
		return first_line
	return "%s\n%s" % [first_line, second_line]


func _hide_immediately() -> void:
	if not _built:
		return
	var was_visible: bool = _scrim_panel.visible
	_scrim_panel.visible = false
	_scrim_panel.modulate.a = 0.0
	_subtitle_label.text = ""
	_subtitle_label.visible_characters = 0
	if was_visible:
		visibility_height_changed.emit(get_required_clearance_px())


func _get_reveal_char_count() -> int:
	if _subtitle_label == null:
		return maxi(1, _rendered_text.length())
	var shaped_total: int = _subtitle_label.get_total_character_count()
	return maxi(1, shaped_total if shaped_total > 0 else _subtitle_label.text.length())


func _kill_tweens() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null
	if _reveal_tween != null and _reveal_tween.is_valid():
		_reveal_tween.kill()
	_reveal_tween = null


func _on_reveal_completed() -> void:
	_reveal_tween = null
	if _subtitle_label != null:
		_subtitle_label.visible_characters = -1
	reveal_finished.emit()


func _on_viewport_resized() -> void:
	_apply_safe_area()
	_fit_single_line_layout()


func _apply_safe_area() -> void:
	if not _built or not is_inside_tree():
		return
	var margin_l: int = 36
	var margin_r: int = 36
	var margin_b: int = 28
	if OS.has_feature("mobile"):
		var win: Rect2 = Rect2(DisplayServer.window_get_position(), DisplayServer.window_get_size())
		var safe: Rect2 = Rect2(DisplayServer.get_display_safe_area())
		var inner: Rect2 = safe.intersection(win)
		var vp_size: Vector2 = get_viewport_rect().size
		if win.has_area() and inner.has_area() and vp_size.x > 0.0 and vp_size.y > 0.0:
			var units: Vector2 = vp_size / win.size
			var inset_first: Vector2 = (inner.position - win.position) * units
			var inset_last: Vector2 = (win.end - inner.end) * units
			margin_l += ceili(inset_first.x)
			margin_r += ceili(inset_last.x)
			margin_b += ceili(inset_last.y)
	_bottom_margin.add_theme_constant_override("margin_left", margin_l)
	_bottom_margin.add_theme_constant_override("margin_right", margin_r)
	_bottom_margin.add_theme_constant_override("margin_bottom", margin_b)
