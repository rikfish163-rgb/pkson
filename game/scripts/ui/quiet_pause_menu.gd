class_name QuietPauseMenu
extends Control

## Quiet Pause & Settings UI for 《给明天留一份》.
## Accessed via a single subtle low-opacity top-right corner icon ONLY (85% Pure Picture rule).
## Clean toggles for Master / Voice / Music volume, Subtitles ON/OFF, Font Scale (1.0x / 1.2x / 1.35x),
## irreversible 家庭关系边界保护 (family_boundary_locked), and 轻声开麦模式 (optional mic ON/OFF).

signal close_requested()
signal patch_requested(patch: Dictionary)
signal pause_toggled(paused: bool)
signal journal_requested()
signal family_boundary_lock_requested()
signal return_to_title_requested()

const FONT_PATH: String = "res://assets/fonts/lxgw_wenkai.ttf"
const FONT_SCALES: Array[float] = [1.0, 1.2, 1.35]
const CORNER_IDLE_ALPHA: float = 0.72
const CORNER_ACTIVE_ALPHA: float = 0.96

## Warm-paper journal palette (high readability WCAG AAA on cream linen, zero cold slate).
const COLOR_BACKDROP: Color = Color(0.145, 0.118, 0.094, 0.56)
const COLOR_SHEET_BG: Color = Color(0.965, 0.945, 0.898, 0.98)
const COLOR_SHEET_BORDER: Color = Color(0.757, 0.686, 0.588, 0.92)
const COLOR_ROW_BG: Color = Color(0.933, 0.902, 0.847, 0.96)
const COLOR_ROW_BORDER: Color = Color(0.808, 0.745, 0.655, 0.78)
const COLOR_TEXT_PRIMARY: Color = Color(0.227, 0.180, 0.141, 1.0)
const COLOR_TEXT_SECONDARY: Color = Color(0.435, 0.369, 0.306, 1.0)
const COLOR_BRASS_ACCENT: Color = Color(0.745, 0.506, 0.243, 1.0)
const COLOR_ACTIVE_PILL_BG: Color = Color(0.918, 0.843, 0.722, 1.0)
const COLOR_LOCKED_BG: Color = Color(0.867, 0.902, 0.847, 1.0)
const COLOR_LOCKED_BORDER: Color = Color(0.494, 0.616, 0.486, 0.95)
const COLOR_PAPER_BTN_BG: Color = Color(0.980, 0.965, 0.929, 1.0)
const COLOR_PAPER_BTN_HOVER: Color = Color(0.949, 0.918, 0.863, 1.0)
const COLOR_SCROLL_TRACK: Color = Color(0.906, 0.871, 0.808, 0.60)
const COLOR_SCROLL_THUMB: Color = Color(0.745, 0.663, 0.553, 0.78)
const COLOR_SCROLL_THUMB_HOVER: Color = Color(0.655, 0.553, 0.431, 0.94)

@export var allow_escape_toggle: bool = true

var _ui_built: bool = false
var _font: Font = null
var _theme_cache: Theme = null
var _is_open: bool = false
var _syncing_controls: bool = false

var _snapshot: Dictionary[String, Variant] = {
	"master_linear": 1.0,
	"voice_linear": 1.0,
	"music_linear": 0.85,
	"captions_enabled": true,
	"font_scale": 1.0,
	"mic_enabled": false,
	"mic_forced_unavailable": false,
	"reduced_motion": false,
	"family_boundary_locked": false,
}

var _strings: Dictionary[String, String] = {
	"corner_tooltip": "暂停 / 手账",
	"pause_title": "停一会儿",
	"pause_resume": "继续",
	"pause_open_journal": "翻开手账",
	"pause_return_title": "回到标题",
	"setting_master": "总音量",
	"setting_voice": "人声",
	"setting_music": "音乐",
	"setting_subtitles": "单行字幕",
	"setting_reduced_motion": "减少晃动",
	"setting_font_scale": "字号",
	"setting_family_boundary": "家庭关系边界保护",
	"setting_family_available_note": "开启后，本局会避开家庭来电和劝和情节。",
	"setting_family_locked_note": "保护已开启，本局持续生效。",
	"setting_family_unlocked": "开启保护",
	"setting_family_locked": "已开启",
	"setting_mic": "轻声开麦模式",
	"setting_mic_hint": "仅本地感应气息，不录音不上传",
	"setting_mic_unavailable": "无麦长按等效",
	"state_on": "已开启",
	"state_off": "已关闭",
}

var _corner_button: Button = null
var _corner_glyph: _MinimalPauseGlyph = null
var _sheet_overlay: Control = null
var _backdrop: ColorRect = null
var _sheet_panel: PanelContainer = null
var _title_label: Label = null
var _resume_button: Button = null
var _journal_button: Button = null
var _return_title_button: Button = null

var _master_title_label: Label = null
var _master_slider: HSlider = null
var _master_value_label: Label = null
var _voice_title_label: Label = null
var _voice_slider: HSlider = null
var _voice_value_label: Label = null
var _music_title_label: Label = null
var _music_slider: HSlider = null
var _music_value_label: Label = null

var _subtitles_title_label: Label = null
var _subtitles_toggle: Button = null
var _motion_title_label: Label = null
var _motion_toggle: Button = null
var _font_scale_title_label: Label = null
var _font_scale_buttons: Dictionary[float, Button] = {}
var _family_boundary_title_label: Label = null
var _family_boundary_button: Button = null
var _family_boundary_hint_label: Label = null
var _mic_title_label: Label = null
var _mic_toggle: Button = null
var _mic_hint_label: Label = null

var _corner_tween: Tween = null
var _sheet_tween: Tween = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ensure_built()
	_sync_ui_from_snapshot()


func _unhandled_input(event: InputEvent) -> void:
	if not allow_escape_toggle or not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _is_open:
			close_menu()
		else:
			open_menu()


const STRING_KEY_ALIASES: Dictionary[String, String] = {
	"hud.corner.tooltip": "corner_tooltip",
	"pause.title": "pause_title",
	"pause.btn.resume": "pause_resume",
	"pause.btn.keepsake": "pause_open_journal",
	"pause.btn.return_title": "pause_return_title",
	"settings.audio.master": "setting_master",
	"settings.audio.voice": "setting_voice",
	"settings.audio.music": "setting_music",
	"settings.subtitles.label": "setting_subtitles",
	"settings.reduced_motion": "setting_reduced_motion",
	"settings.font_scale.label": "setting_font_scale",
	"settings.boundary.label": "setting_family_boundary",
	"settings.boundary.available_note": "setting_family_available_note",
	"settings.boundary.locked_note": "setting_family_locked_note",
	"settings.mic.label": "setting_mic",
	"settings.mic.note": "setting_mic_hint",
	"settings.mic.unavailable": "setting_mic_unavailable",
	"settings.state.on": "state_on",
	"settings.state.off": "state_off",
}


func configure_strings(table: Dictionary) -> void:
	for k: Variant in table.keys():
		var raw_key: String = String(k)
		var val: String = String(table[k])
		if _strings.has(raw_key):
			_strings[raw_key] = val
		elif STRING_KEY_ALIASES.has(raw_key):
			_strings[STRING_KEY_ALIASES[raw_key]] = val
	if _ui_built:
		_refresh_static_labels()
		_sync_ui_from_snapshot()


## Frozen M11 contract: render(snapshot: Dictionary) -> void.
func render(snapshot: Dictionary) -> void:
	_ensure_built()
	_merge_snapshot(snapshot)
	_apply_theme_scale()
	_sync_ui_from_snapshot()


func apply_settings(snapshot: Dictionary) -> void:
	render(snapshot)


func set_family_boundary_locked(locked: bool) -> void:
	if locked:
		_snapshot["family_boundary_locked"] = true
		if _ui_built:
			_sync_ui_from_snapshot()


func set_corner_icon_visible(visible_flag: bool) -> void:
	_ensure_built()
	if _corner_button != null:
		_corner_button.visible = visible_flag


func open_menu(snapshot: Dictionary = {}) -> void:
	_ensure_built()
	if not snapshot.is_empty():
		_merge_snapshot(snapshot)
	_apply_theme_scale()
	_sync_ui_from_snapshot()
	if _is_open:
		return
	_is_open = true
	_sheet_overlay.visible = true
	_sheet_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	if not is_in_group(&"qa_modal"):
		add_to_group(&"qa_modal")
	_kill_sheet_tween()
	var reduced: bool = bool(_snapshot.get("reduced_motion", false))
	if reduced or not is_inside_tree():
		_sheet_overlay.modulate.a = 1.0
	else:
		_sheet_overlay.modulate.a = 0.0
		_sheet_tween = create_tween()
		_sheet_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		_sheet_tween.tween_property(_sheet_overlay, "modulate:a", 1.0, 0.20)
	if is_inside_tree() and _resume_button != null:
		_resume_button.grab_focus()
	pause_toggled.emit(true)


func close_menu() -> void:
	if not _is_open:
		return
	_is_open = false
	_sheet_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_in_group(&"qa_modal"):
		remove_from_group(&"qa_modal")
	_kill_sheet_tween()
	var reduced: bool = bool(_snapshot.get("reduced_motion", false))
	if reduced or not is_inside_tree():
		_sheet_overlay.visible = false
		_sheet_overlay.modulate.a = 1.0
		pause_toggled.emit(false)
		close_requested.emit()
		return
	_sheet_tween = create_tween()
	_sheet_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_sheet_tween.tween_property(_sheet_overlay, "modulate:a", 0.0, 0.16)
	_sheet_tween.tween_callback(_finish_close)


func is_menu_open() -> bool:
	return _is_open


func current_snapshot() -> Dictionary:
	return _snapshot.duplicate(true)


func prepare_shutdown() -> void:
	_kill_corner_tween()
	_kill_sheet_tween()
	_is_open = false
	if _sheet_overlay != null:
		_sheet_overlay.visible = false
		_sheet_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _finish_close() -> void:
	if _sheet_overlay != null:
		_sheet_overlay.visible = false
		_sheet_overlay.modulate.a = 1.0
	pause_toggled.emit(false)
	close_requested.emit()


func _merge_snapshot(incoming: Dictionary) -> void:
	if incoming.has("master_linear"):
		_snapshot["master_linear"] = clampf(float(incoming["master_linear"]), 0.0, 1.0)
	if incoming.has("voice_linear"):
		_snapshot["voice_linear"] = clampf(float(incoming["voice_linear"]), 0.0, 1.0)
	if incoming.has("music_linear"):
		_snapshot["music_linear"] = clampf(float(incoming["music_linear"]), 0.0, 1.0)
	if incoming.has("captions_enabled"):
		_snapshot["captions_enabled"] = bool(incoming["captions_enabled"])
	if incoming.has("font_scale"):
		_snapshot["font_scale"] = _nearest_font_scale(float(incoming["font_scale"]))
	if incoming.has("mic_enabled"):
		_snapshot["mic_enabled"] = bool(incoming["mic_enabled"])
	if incoming.has("mic_forced_unavailable"):
		_snapshot["mic_forced_unavailable"] = bool(incoming["mic_forced_unavailable"])
	if incoming.has("reduced_motion"):
		_snapshot["reduced_motion"] = bool(incoming["reduced_motion"])
	# Irreversible within a run: once locked, never revert to false.
	if incoming.has("family_boundary_locked") and bool(incoming["family_boundary_locked"]):
		_snapshot["family_boundary_locked"] = true


func _ensure_built() -> void:
	if _ui_built:
		return
	_ui_built = true
	_load_font()
	_build_theme()

	# 1. Single subtle low-opacity top-right corner icon (no visible text label at rest).
	_corner_button = Button.new()
	_corner_button.name = "CornerPauseIcon"
	_corner_button.text = ""
	_corner_button.tooltip_text = _strings["corner_tooltip"]
	_corner_button.focus_mode = Control.FOCUS_ALL
	_corner_button.custom_minimum_size = Vector2(48.0, 48.0)
	_corner_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_corner_button.offset_left = -68.0
	_corner_button.offset_right = -20.0
	_corner_button.offset_top = 20.0
	_corner_button.offset_bottom = 68.0
	_corner_button.modulate.a = CORNER_IDLE_ALPHA
	_corner_button.add_to_group(&"qa_hud")
	_style_corner_icon_button(_corner_button)
	_corner_button.pressed.connect(_on_corner_icon_pressed)
	_corner_button.mouse_entered.connect(_on_corner_hover_changed.bind(true))
	_corner_button.mouse_exited.connect(_on_corner_hover_changed.bind(false))
	_corner_button.focus_entered.connect(_on_corner_hover_changed.bind(true))
	_corner_button.focus_exited.connect(_on_corner_hover_changed.bind(false))
	add_child(_corner_button)

	_corner_glyph = _MinimalPauseGlyph.new()
	_corner_glyph.name = "MinimalPauseGlyph"
	_corner_glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_corner_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_corner_button.add_child(_corner_glyph)

	# 2. Quiet Pause & Settings sheet overlay (hidden until opened).
	_sheet_overlay = Control.new()
	_sheet_overlay.name = "QuietPauseOverlay"
	_sheet_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet_overlay.visible = false
	add_child(_sheet_overlay)

	_backdrop = ColorRect.new()
	_backdrop.name = "PauseBackdrop"
	_backdrop.color = COLOR_BACKDROP
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.gui_input.connect(_on_backdrop_gui_input)
	_sheet_overlay.add_child(_backdrop)

	var margin_shell := MarginContainer.new()
	margin_shell.name = "PauseSheetMargin"
	margin_shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin_shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin_shell.add_theme_constant_override("margin_left", 64)
	margin_shell.add_theme_constant_override("margin_right", 64)
	margin_shell.add_theme_constant_override("margin_top", 36)
	margin_shell.add_theme_constant_override("margin_bottom", 36)
	_sheet_overlay.add_child(margin_shell)

	var center := CenterContainer.new()
	center.name = "PauseSheetCenter"
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin_shell.add_child(center)

	_sheet_panel = PanelContainer.new()
	_sheet_panel.name = "QuietPauseSheet"
	_sheet_panel.custom_minimum_size = Vector2(580.0, 520.0)
	_sheet_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_sheet_panel.add_theme_stylebox_override("panel", _make_sheet_style())
	center.add_child(_sheet_panel)

	var sheet_pad := MarginContainer.new()
	sheet_pad.name = "SheetPadding"
	sheet_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sheet_pad.add_theme_constant_override("margin_left", 28)
	sheet_pad.add_theme_constant_override("margin_right", 28)
	sheet_pad.add_theme_constant_override("margin_top", 24)
	sheet_pad.add_theme_constant_override("margin_bottom", 22)
	_sheet_panel.add_child(sheet_pad)

	var main_vbox := VBoxContainer.new()
	main_vbox.name = "SheetLayout"
	main_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_theme_constant_override("separation", 14)
	sheet_pad.add_child(main_vbox)

	# Header row
	var header := HBoxContainer.new()
	header.name = "HeaderRow"
	header.add_theme_constant_override("separation", 10)
	main_vbox.add_child(header)

	_title_label = Label.new()
	_title_label.name = "PauseTitle"
	_title_label.text = _strings["pause_title"]
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	header.add_child(_title_label)

	_journal_button = Button.new()
	_journal_button.name = "OpenJournalButton"
	_journal_button.text = _strings["pause_open_journal"]
	_journal_button.focus_mode = Control.FOCUS_ALL
	_journal_button.custom_minimum_size = Vector2(104.0, 40.0)
	_style_sheet_button(_journal_button, false)
	_journal_button.pressed.connect(_on_open_journal_pressed)
	header.add_child(_journal_button)

	_resume_button = Button.new()
	_resume_button.name = "ResumeButton"
	_resume_button.text = _strings["pause_resume"]
	_resume_button.focus_mode = Control.FOCUS_ALL
	_resume_button.custom_minimum_size = Vector2(86.0, 40.0)
	_style_sheet_button(_resume_button, true)
	_resume_button.pressed.connect(close_menu)
	header.add_child(_resume_button)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	divider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	divider.color = COLOR_SHEET_BORDER
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vbox.add_child(divider)

	# Scrollable settings list (safe at 1.35x elder font on 1152x648).
	var scroll := ScrollContainer.new()
	scroll.name = "SettingsScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.clip_contents = true
	_apply_warm_scrollbar_theme(scroll)
	main_vbox.add_child(scroll)

	var scroll_pad := MarginContainer.new()
	scroll_pad.name = "SettingsScrollPad"
	scroll_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_pad.add_theme_constant_override("margin_right", 10)
	scroll_pad.add_theme_constant_override("margin_bottom", 16)
	scroll_pad.add_theme_constant_override("margin_top", 2)
	scroll.add_child(scroll_pad)

	var settings_list := VBoxContainer.new()
	settings_list.name = "SettingsList"
	settings_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_list.add_theme_constant_override("separation", 10)
	scroll_pad.add_child(settings_list)

	# Audio sliders: Master, Voice, Music
	var master_row: Dictionary = _build_slider_row("MasterRow", _strings["setting_master"], "master_linear")
	settings_list.add_child(master_row["row"] as Control)
	_master_title_label = master_row["title_label"] as Label
	_master_slider = master_row["slider"] as HSlider
	_master_value_label = master_row["value_label"] as Label

	var voice_row: Dictionary = _build_slider_row("VoiceRow", _strings["setting_voice"], "voice_linear")
	settings_list.add_child(voice_row["row"] as Control)
	_voice_title_label = voice_row["title_label"] as Label
	_voice_slider = voice_row["slider"] as HSlider
	_voice_value_label = voice_row["value_label"] as Label

	var music_row: Dictionary = _build_slider_row("MusicRow", _strings["setting_music"], "music_linear")
	settings_list.add_child(music_row["row"] as Control)
	_music_title_label = music_row["title_label"] as Label
	_music_slider = music_row["slider"] as HSlider
	_music_value_label = music_row["value_label"] as Label

	# Subtitles ON/OFF
	var sub_card := _make_row_card("SubtitlesRow")
	var sub_hbox := HBoxContainer.new()
	sub_hbox.add_theme_constant_override("separation", 12)
	sub_card.add_child(sub_hbox)
	_subtitles_title_label = Label.new()
	_subtitles_title_label.name = "SubtitlesLabel"
	_subtitles_title_label.text = _strings["setting_subtitles"]
	_subtitles_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_subtitles_title_label.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	sub_hbox.add_child(_subtitles_title_label)
	_subtitles_toggle = Button.new()
	_subtitles_toggle.name = "SubtitlesToggle"
	_subtitles_toggle.focus_mode = Control.FOCUS_ALL
	_subtitles_toggle.toggle_mode = true
	_subtitles_toggle.custom_minimum_size = Vector2(108.0, 38.0)
	_style_sheet_button(_subtitles_toggle, false)
	_subtitles_toggle.toggled.connect(_on_subtitles_toggled)
	sub_hbox.add_child(_subtitles_toggle)
	settings_list.add_child(sub_card)

	# Reduced motion ON/OFF
	var motion_card := _make_row_card("ReducedMotionRow")
	var motion_hbox := HBoxContainer.new()
	motion_hbox.add_theme_constant_override("separation", 12)
	motion_card.add_child(motion_hbox)
	_motion_title_label = Label.new()
	_motion_title_label.name = "ReducedMotionLabel"
	_motion_title_label.text = _strings["setting_reduced_motion"]
	_motion_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_motion_title_label.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	motion_hbox.add_child(_motion_title_label)
	_motion_toggle = Button.new()
	_motion_toggle.name = "ReducedMotionToggle"
	_motion_toggle.focus_mode = Control.FOCUS_ALL
	_motion_toggle.toggle_mode = true
	_motion_toggle.custom_minimum_size = Vector2(108.0, 38.0)
	_style_sheet_button(_motion_toggle, false)
	_motion_toggle.toggled.connect(_on_reduced_motion_toggled)
	motion_hbox.add_child(_motion_toggle)
	settings_list.add_child(motion_card)

	# Font Scale 1.0x / 1.2x / 1.35x
	var font_card := _make_row_card("FontScaleRow")
	var font_hbox := HBoxContainer.new()
	font_hbox.add_theme_constant_override("separation", 10)
	font_card.add_child(font_hbox)
	_font_scale_title_label = Label.new()
	_font_scale_title_label.name = "FontScaleLabel"
	_font_scale_title_label.text = _strings["setting_font_scale"]
	_font_scale_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_font_scale_title_label.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	font_hbox.add_child(_font_scale_title_label)
	var scale_group := HBoxContainer.new()
	scale_group.name = "FontScaleButtons"
	scale_group.add_theme_constant_override("separation", 8)
	font_hbox.add_child(scale_group)
	for s: float in FONT_SCALES:
		var s_btn := Button.new()
		s_btn.name = "Scale_%s" % String.num(s, 2).replace(".", "_")
		s_btn.text = "%sx" % _format_scale(s)
		s_btn.focus_mode = Control.FOCUS_ALL
		s_btn.toggle_mode = true
		s_btn.custom_minimum_size = Vector2(68.0, 38.0)
		_style_sheet_button(s_btn, false)
		s_btn.pressed.connect(_on_font_scale_pressed.bind(s))
		scale_group.add_child(s_btn)
		_font_scale_buttons[s] = s_btn
	settings_list.add_child(font_card)

	# 家庭关系边界保护 (family_boundary_locked — irreversible once enabled)
	var fam_card := _make_row_card("FamilyBoundaryRow")
	var fam_vbox := VBoxContainer.new()
	fam_vbox.add_theme_constant_override("separation", 6)
	fam_card.add_child(fam_vbox)
	var fam_hbox := HBoxContainer.new()
	fam_hbox.add_theme_constant_override("separation", 12)
	fam_vbox.add_child(fam_hbox)
	_family_boundary_title_label = Label.new()
	_family_boundary_title_label.name = "FamilyBoundaryLabel"
	_family_boundary_title_label.text = _strings["setting_family_boundary"]
	_family_boundary_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_family_boundary_title_label.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	fam_hbox.add_child(_family_boundary_title_label)
	_family_boundary_button = Button.new()
	_family_boundary_button.name = "FamilyBoundaryToggle"
	_family_boundary_button.focus_mode = Control.FOCUS_ALL
	_family_boundary_button.custom_minimum_size = Vector2(148.0, 38.0)
	_style_sheet_button(_family_boundary_button, false)
	_family_boundary_button.pressed.connect(_on_family_boundary_pressed)
	fam_hbox.add_child(_family_boundary_button)
	_family_boundary_hint_label = Label.new()
	_family_boundary_hint_label.name = "FamilyBoundaryHint"
	_family_boundary_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_family_boundary_hint_label.add_theme_color_override("font_color", COLOR_TEXT_SECONDARY)
	fam_vbox.add_child(_family_boundary_hint_label)
	settings_list.add_child(fam_card)

	# 轻声开麦模式 (optional mic ON/OFF)
	var mic_card := _make_row_card("MicModeRow")
	var mic_vbox := VBoxContainer.new()
	mic_vbox.add_theme_constant_override("separation", 6)
	mic_card.add_child(mic_vbox)
	var mic_hbox := HBoxContainer.new()
	mic_hbox.add_theme_constant_override("separation", 12)
	mic_vbox.add_child(mic_hbox)
	_mic_title_label = Label.new()
	_mic_title_label.name = "MicModeLabel"
	_mic_title_label.text = _strings["setting_mic"]
	_mic_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mic_title_label.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	mic_hbox.add_child(_mic_title_label)
	_mic_toggle = Button.new()
	_mic_toggle.name = "MicModeToggle"
	_mic_toggle.focus_mode = Control.FOCUS_ALL
	_mic_toggle.toggle_mode = true
	_mic_toggle.custom_minimum_size = Vector2(126.0, 38.0)
	_style_sheet_button(_mic_toggle, false)
	_mic_toggle.toggled.connect(_on_mic_toggled)
	mic_hbox.add_child(_mic_toggle)
	_mic_hint_label = Label.new()
	_mic_hint_label.name = "MicModeHint"
	_mic_hint_label.text = _strings["setting_mic_hint"]
	_mic_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mic_hint_label.add_theme_color_override("font_color", COLOR_TEXT_SECONDARY)
	mic_vbox.add_child(_mic_hint_label)
	settings_list.add_child(mic_card)

	# Footer
	var footer := HBoxContainer.new()
	footer.name = "FooterRow"
	footer.alignment = BoxContainer.ALIGNMENT_END
	main_vbox.add_child(footer)

	_return_title_button = Button.new()
	_return_title_button.name = "ReturnTitleButton"
	_return_title_button.text = _strings["pause_return_title"]
	_return_title_button.flat = true
	_return_title_button.focus_mode = Control.FOCUS_ALL
	_return_title_button.add_theme_color_override("font_color", COLOR_TEXT_SECONDARY)
	_return_title_button.add_theme_color_override("font_hover_color", COLOR_TEXT_PRIMARY)
	_return_title_button.add_theme_color_override("font_focus_color", COLOR_BRASS_ACCENT)
	_return_title_button.pressed.connect(_on_return_title_pressed)
	footer.add_child(_return_title_button)

	_apply_theme_scale()


func _build_slider_row(row_name: String, label_text: String, setting_key: String) -> Dictionary:
	var card := _make_row_card(row_name)
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	card.add_child(hbox)

	var lbl := Label.new()
	lbl.name = "Title"
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(88.0, 0.0)
	lbl.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	hbox.add_child(lbl)

	var slider := HSlider.new()
	slider.name = "Slider"
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_ALL
	_style_warm_slider(slider)
	slider.value_changed.connect(_on_volume_slider_changed.bind(setting_key))
	hbox.add_child(slider)

	var val_lbl := Label.new()
	val_lbl.name = "PercentValue"
	val_lbl.custom_minimum_size = Vector2(54.0, 0.0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_color_override("font_color", COLOR_TEXT_SECONDARY)
	hbox.add_child(val_lbl)

	return {
		"row": card,
		"title_label": lbl,
		"slider": slider,
		"value_label": val_lbl,
	}


func _sync_ui_from_snapshot() -> void:
	if not _ui_built:
		return
	_syncing_controls = true

	var master_v: float = float(_snapshot.get("master_linear", 1.0))
	var voice_v: float = float(_snapshot.get("voice_linear", 1.0))
	var music_v: float = float(_snapshot.get("music_linear", 0.85))
	_master_slider.value = master_v
	_master_value_label.text = "%d%%" % int(round(master_v * 100.0))
	_voice_slider.value = voice_v
	_voice_value_label.text = "%d%%" % int(round(voice_v * 100.0))
	_music_slider.value = music_v
	_music_value_label.text = "%d%%" % int(round(music_v * 100.0))

	var caps_on: bool = bool(_snapshot.get("captions_enabled", true))
	_subtitles_toggle.button_pressed = caps_on
	_subtitles_toggle.text = _strings["state_on"] if caps_on else _strings["state_off"]
	_style_sheet_button(_subtitles_toggle, caps_on)

	var reduced_motion_on: bool = bool(_snapshot.get("reduced_motion", false))
	_motion_toggle.button_pressed = reduced_motion_on
	_motion_toggle.text = _strings["state_on"] if reduced_motion_on else _strings["state_off"]
	_style_sheet_button(_motion_toggle, reduced_motion_on)

	var active_scale: float = _nearest_font_scale(float(_snapshot.get("font_scale", 1.0)))
	for s: float in FONT_SCALES:
		var btn: Button = _font_scale_buttons.get(s, null)
		if btn != null:
			var selected: bool = is_equal_approx(s, active_scale)
			btn.button_pressed = selected
			_style_sheet_button(btn, selected)

	var fam_locked: bool = bool(_snapshot.get("family_boundary_locked", false))
	_family_boundary_button.disabled = fam_locked
	_family_boundary_button.text = _strings["setting_family_locked"] if fam_locked else _strings["setting_family_unlocked"]
	_family_boundary_hint_label.text = _strings["setting_family_locked_note"] if fam_locked else _strings["setting_family_available_note"]
	if fam_locked:
		_style_locked_button(_family_boundary_button)
	else:
		_style_sheet_button(_family_boundary_button, false)

	var mic_unavail: bool = bool(_snapshot.get("mic_forced_unavailable", false))
	var mic_on: bool = bool(_snapshot.get("mic_enabled", false)) and not mic_unavail
	_mic_toggle.disabled = mic_unavail
	_mic_toggle.button_pressed = mic_on
	if mic_unavail:
		_mic_toggle.text = _strings["setting_mic_unavailable"]
		_style_sheet_button(_mic_toggle, false)
	else:
		_mic_toggle.text = _strings["state_on"] if mic_on else _strings["state_off"]
		_style_sheet_button(_mic_toggle, mic_on)

	_syncing_controls = false


func _on_corner_icon_pressed() -> void:
	if _is_open:
		close_menu()
	else:
		open_menu()


func _on_corner_hover_changed(active: bool) -> void:
	if _corner_button == null:
		return
	var target_alpha: float = CORNER_ACTIVE_ALPHA if active else CORNER_IDLE_ALPHA
	_kill_corner_tween()
	var reduced: bool = bool(_snapshot.get("reduced_motion", false))
	if reduced or not is_inside_tree():
		_corner_button.modulate.a = target_alpha
		return
	_corner_tween = create_tween()
	_corner_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_corner_tween.tween_property(_corner_button, "modulate:a", target_alpha, 0.18)


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			close_menu()


func _on_volume_slider_changed(new_value: float, setting_key: String) -> void:
	var clamped: float = clampf(new_value, 0.0, 1.0)
	_snapshot[setting_key] = clamped
	if setting_key == "master_linear" and _master_value_label != null:
		_master_value_label.text = "%d%%" % int(round(clamped * 100.0))
	elif setting_key == "voice_linear" and _voice_value_label != null:
		_voice_value_label.text = "%d%%" % int(round(clamped * 100.0))
	elif setting_key == "music_linear" and _music_value_label != null:
		_music_value_label.text = "%d%%" % int(round(clamped * 100.0))
	if not _syncing_controls:
		patch_requested.emit({setting_key: clamped})


func _on_subtitles_toggled(toggled_on: bool) -> void:
	if _syncing_controls:
		return
	_snapshot["captions_enabled"] = toggled_on
	_sync_ui_from_snapshot()
	patch_requested.emit({"captions_enabled": toggled_on})


func _on_reduced_motion_toggled(toggled_on: bool) -> void:
	if _syncing_controls:
		return
	_snapshot["reduced_motion"] = toggled_on
	_sync_ui_from_snapshot()
	patch_requested.emit({"reduced_motion": toggled_on})


func _on_font_scale_pressed(scale_val: float) -> void:
	if _syncing_controls:
		return
	var clean_scale: float = _nearest_font_scale(scale_val)
	_snapshot["font_scale"] = clean_scale
	_apply_theme_scale()
	_sync_ui_from_snapshot()
	patch_requested.emit({"font_scale": clean_scale})


func _on_family_boundary_pressed() -> void:
	if _syncing_controls or bool(_snapshot.get("family_boundary_locked", false)):
		return
	family_boundary_lock_requested.emit()


func _on_mic_toggled(toggled_on: bool) -> void:
	if _syncing_controls or bool(_snapshot.get("mic_forced_unavailable", false)):
		return
	_snapshot["mic_enabled"] = toggled_on
	_sync_ui_from_snapshot()
	patch_requested.emit({"mic_enabled": toggled_on})


func _on_open_journal_pressed() -> void:
	close_menu()
	journal_requested.emit()


func _on_return_title_pressed() -> void:
	close_menu()
	return_to_title_requested.emit()


func _load_font() -> void:
	if ResourceLoader.exists(FONT_PATH):
		var res: Resource = load(FONT_PATH)
		if res is Font:
			_font = res


func _build_theme() -> void:
	_theme_cache = Theme.new()
	if _font != null:
		_theme_cache.default_font = _font
	theme = _theme_cache


func _apply_theme_scale() -> void:
	if _theme_cache == null:
		return
	var scale_val: float = float(_snapshot.get("font_scale", 1.0))
	var body_px: int = int(round(17.0 * scale_val))
	var hint_px: int = int(round(13.5 * scale_val))
	var title_px: int = int(round(24.0 * scale_val))
	_theme_cache.default_font_size = body_px
	if _title_label != null:
		_title_label.add_theme_font_size_override("font_size", title_px)
	if _family_boundary_hint_label != null:
		_family_boundary_hint_label.add_theme_font_size_override("font_size", hint_px)
	if _mic_hint_label != null:
		_mic_hint_label.add_theme_font_size_override("font_size", hint_px)


func _refresh_static_labels() -> void:
	if _corner_button != null:
		_corner_button.tooltip_text = _strings["corner_tooltip"]
	if _title_label != null:
		_title_label.text = _strings["pause_title"]
	if _resume_button != null:
		_resume_button.text = _strings["pause_resume"]
	if _journal_button != null:
		_journal_button.text = _strings["pause_open_journal"]
	if _return_title_button != null:
		_return_title_button.text = _strings["pause_return_title"]
	if _master_title_label != null:
		_master_title_label.text = _strings["setting_master"]
	if _voice_title_label != null:
		_voice_title_label.text = _strings["setting_voice"]
	if _music_title_label != null:
		_music_title_label.text = _strings["setting_music"]
	if _subtitles_title_label != null:
		_subtitles_title_label.text = _strings["setting_subtitles"]
	if _motion_title_label != null:
		_motion_title_label.text = _strings["setting_reduced_motion"]
	if _font_scale_title_label != null:
		_font_scale_title_label.text = _strings["setting_font_scale"]
	if _family_boundary_title_label != null:
		_family_boundary_title_label.text = _strings["setting_family_boundary"]
	if _mic_title_label != null:
		_mic_title_label.text = _strings["setting_mic"]
	if _mic_hint_label != null:
		_mic_hint_label.text = _strings["setting_mic_hint"]


func _nearest_font_scale(raw_scale: float) -> float:
	var best: float = FONT_SCALES[0]
	var best_dist: float = absf(raw_scale - best)
	for s: float in FONT_SCALES:
		var d: float = absf(raw_scale - s)
		if d < best_dist:
			best_dist = d
			best = s
	return best


func _format_scale(s: float) -> String:
	if is_equal_approx(s, 1.0):
		return "1.0"
	if is_equal_approx(s, 1.2):
		return "1.2"
	return "1.35"


func _kill_corner_tween() -> void:
	if _corner_tween != null and _corner_tween.is_valid():
		_corner_tween.kill()
	_corner_tween = null


func _kill_sheet_tween() -> void:
	if _sheet_tween != null and _sheet_tween.is_valid():
		_sheet_tween.kill()
	_sheet_tween = null


func _make_sheet_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_SHEET_BG
	sb.border_color = COLOR_SHEET_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	sb.shadow_color = Color(0.160, 0.118, 0.078, 0.22)
	sb.shadow_size = 22
	sb.shadow_offset = Vector2(0.0, 6.0)
	return sb


func _make_row_card(card_name: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = card_name
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_ROW_BG
	sb.border_color = COLOR_ROW_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0
	card.add_theme_stylebox_override("panel", sb)
	return card


func _style_warm_slider(slider: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.835, 0.788, 0.714, 0.90)
	track.set_corner_radius_all(4)
	track.content_margin_top = 3.0
	track.content_margin_bottom = 3.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = COLOR_BRASS_ACCENT
	fill.set_corner_radius_all(4)
	fill.content_margin_top = 3.0
	fill.content_margin_bottom = 3.0
	var fill_hover := fill.duplicate() as StyleBoxFlat
	fill_hover.bg_color = Color(0.678, 0.443, 0.200, 1.0)
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill_hover)


func _apply_warm_scrollbar_theme(scroll: ScrollContainer) -> void:
	var vbar: VScrollBar = scroll.get_v_scroll_bar()
	if vbar == null:
		return
	vbar.custom_minimum_size = Vector2(7.0, 0.0)
	var track := StyleBoxFlat.new()
	track.bg_color = COLOR_SCROLL_TRACK
	track.set_corner_radius_all(4)
	track.content_margin_left = 1.0
	track.content_margin_right = 1.0
	var grabber := StyleBoxFlat.new()
	grabber.bg_color = COLOR_SCROLL_THUMB
	grabber.set_corner_radius_all(4)
	var grabber_hover := StyleBoxFlat.new()
	grabber_hover.bg_color = COLOR_SCROLL_THUMB_HOVER
	grabber_hover.set_corner_radius_all(4)
	vbar.add_theme_stylebox_override("scroll", track)
	vbar.add_theme_stylebox_override("grabber", grabber)
	vbar.add_theme_stylebox_override("grabber_highlight", grabber_hover)
	vbar.add_theme_stylebox_override("grabber_pressed", grabber_hover)


func _style_corner_icon_button(btn: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.969, 0.949, 0.906, 0.80)
	normal.border_color = Color(0.659, 0.569, 0.459, 0.62)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(24)
	normal.shadow_color = Color(0.165, 0.122, 0.082, 0.14)
	normal.shadow_size = 5
	normal.shadow_offset = Vector2(0.0, 2.0)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.992, 0.976, 0.941, 0.96)
	hover.border_color = COLOR_BRASS_ACCENT

	var focus_sb := hover.duplicate() as StyleBoxFlat
	focus_sb.set_border_width_all(2)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", focus_sb)


func _style_sheet_button(btn: Button, active: bool) -> void:
	btn.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	btn.add_theme_color_override("font_hover_color", COLOR_TEXT_PRIMARY)
	btn.add_theme_color_override("font_focus_color", COLOR_TEXT_PRIMARY)
	btn.add_theme_color_override("font_pressed_color", COLOR_TEXT_PRIMARY)
	btn.add_theme_color_override("font_disabled_color", COLOR_TEXT_SECONDARY)

	var normal := StyleBoxFlat.new()
	normal.bg_color = COLOR_ACTIVE_PILL_BG if active else COLOR_PAPER_BTN_BG
	normal.border_color = COLOR_BRASS_ACCENT if active else COLOR_SHEET_BORDER
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(8)
	normal.content_margin_left = 12.0
	normal.content_margin_right = 12.0
	normal.content_margin_top = 6.0
	normal.content_margin_bottom = 6.0

	var hover := normal.duplicate() as StyleBoxFlat
	hover.border_color = COLOR_BRASS_ACCENT
	hover.bg_color = COLOR_ACTIVE_PILL_BG if active else COLOR_PAPER_BTN_HOVER

	var focus_sb := hover.duplicate() as StyleBoxFlat
	focus_sb.set_border_width_all(2)
	focus_sb.border_color = COLOR_BRASS_ACCENT

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", focus_sb)
	btn.add_theme_stylebox_override("disabled", normal)


func _style_locked_button(btn: Button) -> void:
	btn.add_theme_color_override("font_disabled_color", COLOR_TEXT_PRIMARY)
	var locked := StyleBoxFlat.new()
	locked.bg_color = COLOR_LOCKED_BG
	locked.border_color = COLOR_LOCKED_BORDER
	locked.set_border_width_all(1)
	locked.set_corner_radius_all(8)
	locked.content_margin_left = 12.0
	locked.content_margin_right = 12.0
	locked.content_margin_top = 6.0
	locked.content_margin_bottom = 6.0
	btn.add_theme_stylebox_override("normal", locked)
	btn.add_theme_stylebox_override("disabled", locked)


class _MinimalPauseGlyph:
	extends Control

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var stroke: Color = Color(0.227, 0.180, 0.141, 0.94)
		# Two quiet vertical bars — zero text label at rest.
		draw_rect(Rect2(c.x - 6.0, c.y - 8.0, 3.0, 16.0), stroke, true)
		draw_rect(Rect2(c.x + 3.0, c.y - 8.0, 3.0, 16.0), stroke, true)
