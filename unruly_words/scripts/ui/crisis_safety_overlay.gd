class_name CrisisSafetyOverlay
extends CanvasLayer
## Stage 0 离线危机安全网温和支持卡（CrisisSafetyGate UI）。
## 伦理不变量：不说教、不评判、不落盘、不联网、不触发任何存档写入或统计（ephemeral_only / never_persist）。
## 视觉标杆：低饱和深静蓝灰柔和遮罩 + 居中手工暖棉纸信笺卡片（WCAG AAA >= 12:1），零红框零警报感。

@warning_ignore("unused_signal")
signal dismissed()
@warning_ignore("unused_signal")
signal rest_requested()
@warning_ignore("unused_signal")
signal hotline_copied(phone_number: String)

const FONT_PATH := "res://assets/fonts/PaperDesk.ttf"
const PAPER_TILE_PATH := "res://assets/textures/editorial_2d/paper_cotton_tile.png"
const EDITORIAL_THEME_PATH := "res://scripts/ui/editorial_theme.gd"
const LOCALIZATION_PATH := "res://data/localization_zh.json"

const DEFAULT_TITLE := "如果此刻实在太沉重"
const DEFAULT_BODY := "如果此刻实在太沉重，这里有一些真实、随时可以打通的声音，不用一个人扛着。"
const DEFAULT_BTN_STAY := "继续留在桌边"
const DEFAULT_BTN_REST := "合上手账休息"
const DEFAULT_COPY_IDLE_HINT := "点选任一号码即可复制到剪贴板，全程本地离线，不会留下任何记录。"

const CANONICAL_HOTLINES: Array[Dictionary] = [
	{
		"number": "400-161-9995",
		"label": "希望 24 热线",
	},
	{
		"number": "010-82951332",
		"label": "北京心理危机研究与干预中心",
	},
	{
		"number": "12355",
		"label": "青少年服务与心理援助热线",
	},
	{
		"number": "12320",
		"label": "卫生健康公益热线",
	},
	{
		"number": "12356",
		"label": "全国统一心理援助热线 · 24小时",
	},
]

# 色彩令牌：全部前景/背景对比度均经 WCAG AAA >= 12:1 校验（实测 13.5:1 ~ 17.8:1），绝不使用高饱和红框。
const COLOR_SCRIM_NORMAL := Color(0.063, 0.118, 0.180, 0.84)      # #101E2E 低饱和深静蓝灰柔和遮罩
const COLOR_SCRIM_HC := Color(0.039, 0.071, 0.114, 0.94)          # 高对比遮罩
const COLOR_PAPER_NORMAL := Color("F7F1E5")                       # 暖棉纸 (#F7F1E5)
const COLOR_PAPER_HC := Color("FCF9F2")                           # 高对比纯暖白纸
const COLOR_SUBCARD_NORMAL := Color("F1E9D8")                     # 热线内卡暖亚麻底
const COLOR_SUBCARD_HOVER := Color("EAE0CA")                      # 热线内卡悬停
const COLOR_SUBCARD_PRESSED := Color("E2D5BC")                    # 热线内卡按下
const COLOR_SUBCARD_HC := Color("F7F3E8")                         # 高对比内卡底
const COLOR_INK_PRIMARY := Color("1C1714")                        # 深胡桃浓墨（对 #F7F1E5 达 15.6:1）
const COLOR_INK_SECONDARY := Color("241E1A")                      # 温润次级深墨（对 #F1E9D8 达 13.6:1）
const COLOR_INK_HC := Color("0F0C0A")                             # 高对比极深墨（达 18.2:1）
const COLOR_BRASS_BORDER := Color("9C8460")                       # 细线黄铜描边（低饱和克制）
const COLOR_BRASS_FOCUS := Color("5C482C")                        # 键盘焦点深黄铜框
const COLOR_RULE_MUTED := Color(0.549, 0.451, 0.333, 0.32)        # 信笺柔和分隔细线
const COLOR_BTN_STAY_BG := Color("241E1A")                        # 主按钮沉静深胡桃底（对 #F7F1E5 字 14.5:1）
const COLOR_BTN_STAY_HOVER := Color("332A24")
const COLOR_BTN_STAY_PRESSED := Color("171310")

var _font_scale: float = 1.0
var _high_contrast: bool = false
var _reduced_motion: bool = false
var _is_open: bool = false
var _loc_strings: Dictionary = {}
var _active_hotlines: Array[Dictionary] = []

var _paper_font: Font = null
var _paper_texture: Texture2D = null
var _fade_tween: Tween = null

var _root_ctrl: Control = null
var _scrim_rect: ColorRect = null
var _outer_margin: MarginContainer = null
var _card_panel: PanelContainer = null
var _paper_grain_rect: TextureRect = null
var _card_margin: MarginContainer = null
var _header_bookmark: ColorRect = null
var _title_label: Label = null
var _body_label: Label = null
var _divider_top: ColorRect = null
var _hotline_scroll: ScrollContainer = null
var _hotline_grid: GridContainer = null
var _copy_hint_label: Label = null
var _divider_bottom: ColorRect = null
var _stay_button: Button = null
var _rest_button: Button = null
var _hotline_buttons: Array[Button] = []
var _hotline_badge_labels: Dictionary = {}


func _init() -> void:
	layer = 96
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_active_hotlines = CANONICAL_HOTLINES.duplicate(true)


func _enter_tree() -> void:
	_connect_event_bus()


func _ready() -> void:
	_load_optional_resources()
	_load_localization_readonly()
	_pull_initial_settings_readonly()
	_build_ui()
	_rebuild_hotline_cards(CANONICAL_HOTLINES)
	_apply_visual_tokens()
	_connect_event_bus()


func _exit_tree() -> void:
	_kill_fade_tween()
	_disconnect_event_bus()


func _input(event: InputEvent) -> void:
	if not _is_open or not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()
		_on_stay_pressed()
		return
	if event is InputEventKey:
		var key_evt: InputEventKey = event as InputEventKey
		if key_evt.pressed and not key_evt.echo and key_evt.keycode == KEY_ESCAPE:
			var vp2 := get_viewport()
			if vp2 != null:
				vp2.set_input_as_handled()
			_on_stay_pressed()


## 公开入口：弹出温和克制支持卡。纯内存瞬态渲染，绝不落盘、不统计、不写任何存档。
func show_support_card(payload: Dictionary = {}) -> void:
	if _root_ctrl == null:
		_load_optional_resources()
		_load_localization_readonly()
		_build_ui()

	_pull_initial_settings_readonly()

	var title_text: String = str(payload.get("card_title", "")).strip_edges()
	if title_text.is_empty():
		title_text = _tr_local("crisis.title", DEFAULT_TITLE)

	var body_text: String = str(payload.get("card_body", "")).strip_edges()
	if body_text.is_empty():
		body_text = _tr_local("crisis.body", DEFAULT_BODY)

	var stay_text: String = DEFAULT_BTN_STAY
	var rest_text: String = DEFAULT_BTN_REST
	var custom_buttons: Variant = payload.get("buttons", null)
	if typeof(custom_buttons) == TYPE_ARRAY:
		var btn_arr: Array = custom_buttons as Array
		if btn_arr.size() >= 1 and not str(btn_arr[0]).strip_edges().is_empty():
			stay_text = str(btn_arr[0]).strip_edges()
		if btn_arr.size() >= 2 and not str(btn_arr[1]).strip_edges().is_empty():
			rest_text = str(btn_arr[1]).strip_edges()
	else:
		stay_text = _tr_local("crisis.btn_stay", DEFAULT_BTN_STAY)
		rest_text = _tr_local("crisis.btn_rest", DEFAULT_BTN_REST)

	_title_label.text = title_text
	_body_label.text = body_text
	_stay_button.text = stay_text
	_rest_button.text = rest_text
	_copy_hint_label.text = DEFAULT_COPY_IDLE_HINT

	var merged_hotlines: Array[Dictionary] = _resolve_hotline_entries(payload)
	_rebuild_hotline_cards(merged_hotlines)
	_apply_visual_tokens()

	_is_open = true
	visible = true
	_kill_fade_tween()

	if _reduced_motion or not is_inside_tree():
		_root_ctrl.modulate.a = 1.0
	else:
		_root_ctrl.modulate.a = 0.0
		_fade_tween = create_tween()
		_fade_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_fade_tween.tween_property(_root_ctrl, "modulate:a", 1.0, 0.16)

	if _stay_button != null and _stay_button.is_inside_tree():
		_stay_button.grab_focus()


## 公开入口：平静收起支持卡并清空内存瞬态提示。
func hide_support_card() -> void:
	_kill_fade_tween()
	_is_open = false
	visible = false
	if _root_ctrl != null:
		_root_ctrl.modulate.a = 1.0
	if _copy_hint_label != null:
		_copy_hint_label.text = DEFAULT_COPY_IDLE_HINT
	_reset_copy_badges()


func is_card_visible() -> bool:
	return _is_open and visible


func get_hotline_entries() -> Array[Dictionary]:
	return _active_hotlines.duplicate(true)


## 校验当前主正文与信笺纸底的 WCAG 对比度（设计不变量 >= 12.0）。
func get_card_contrast_ratio() -> float:
	var paper: Color = COLOR_PAPER_HC if _high_contrast else COLOR_PAPER_NORMAL
	var ink: Color = COLOR_INK_HC if _high_contrast else COLOR_INK_PRIMARY
	return ArtPaletteTokens.contrast_ratio(ink, paper)


## 一键复制热线号码到系统剪贴板并展示温和轻提示（纯剪贴板写入，不落盘、不统计）。
func copy_hotline_number(phone_number: String, org_label: String = "") -> void:
	var cleaned: String = phone_number.strip_edges()
	if cleaned.is_empty():
		return
	DisplayServer.clipboard_set(cleaned)
	_reset_copy_badges()
	if _hotline_badge_labels.has(cleaned):
		var badge: Label = _hotline_badge_labels[cleaned] as Label
		if badge != null:
			badge.text = "已复制"
	if _copy_hint_label != null:
		if org_label.strip_edges().is_empty():
			_copy_hint_label.text = "已复制号码 %s 到剪贴板，可随时粘贴拨打。" % cleaned
		else:
			_copy_hint_label.text = "已复制 %s（%s）到剪贴板，可随时粘贴拨打。" % [cleaned, org_label.strip_edges()]
	hotline_copied.emit(cleaned)


## 响应无障碍字号缩放（1.0 / 1.2 / 1.35）、高对比度与减少动态设置（纯只读应用）。
func apply_accessibility(settings: Dictionary) -> void:
	var raw_scale: float = float(settings.get("font_scale", _font_scale))
	if raw_scale >= 1.30:
		_font_scale = 1.35
	elif raw_scale >= 1.12:
		_font_scale = 1.2
	else:
		_font_scale = 1.0

	if settings.has("high_contrast"):
		_high_contrast = bool(settings.get("high_contrast", false))
	elif settings.has("high_contrast_paper"):
		_high_contrast = bool(settings.get("high_contrast_paper", false))

	if settings.has("reduced_motion"):
		_reduced_motion = bool(settings.get("reduced_motion", false))
	elif settings.has("reduce_motion"):
		_reduced_motion = bool(settings.get("reduce_motion", false))

	if _root_ctrl != null:
		_apply_visual_tokens()


# ---------------------------------------------------------------------------
# Internal: EventBus & Read-Only Config Loading
# ---------------------------------------------------------------------------

func _connect_event_bus() -> void:
	if not is_inside_tree():
		return
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus == null:
		return
	if bus.has_signal("crisis_gate_triggered"):
		var cb_crisis := Callable(self, "_on_crisis_gate_triggered")
		if not bus.is_connected("crisis_gate_triggered", cb_crisis):
			bus.connect("crisis_gate_triggered", cb_crisis)
	if bus.has_signal("settings_changed"):
		var cb_settings := Callable(self, "_on_settings_changed")
		if not bus.is_connected("settings_changed", cb_settings):
			bus.connect("settings_changed", cb_settings)


func _disconnect_event_bus() -> void:
	if not is_inside_tree():
		return
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus == null:
		return
	var cb_crisis := Callable(self, "_on_crisis_gate_triggered")
	if bus.has_signal("crisis_gate_triggered") and bus.is_connected("crisis_gate_triggered", cb_crisis):
		bus.disconnect("crisis_gate_triggered", cb_crisis)
	var cb_settings := Callable(self, "_on_settings_changed")
	if bus.has_signal("settings_changed") and bus.is_connected("settings_changed", cb_settings):
		bus.disconnect("settings_changed", cb_settings)


func _on_crisis_gate_triggered(_source_node: String) -> void:
	# 故意不记录、不上传、不存储 _source_node，直接弹出温和支持卡。
	show_support_card()


func _on_settings_changed(settings: Dictionary) -> void:
	apply_accessibility(settings)


func _load_optional_resources() -> void:
	if _paper_font == null and ResourceLoader.exists(FONT_PATH):
		var loaded_font: Resource = load(FONT_PATH)
		if loaded_font is Font:
			_paper_font = loaded_font as Font
	if _paper_texture == null and ResourceLoader.exists(PAPER_TILE_PATH):
		var loaded_tex: Resource = load(PAPER_TILE_PATH)
		if loaded_tex is Texture2D:
			_paper_texture = loaded_tex as Texture2D


func _load_localization_readonly() -> void:
	if not _loc_strings.is_empty():
		return
	if not FileAccess.file_exists(LOCALIZATION_PATH):
		return
	var f := FileAccess.open(LOCALIZATION_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		var root_dict: Dictionary = parsed as Dictionary
		var strings_v: Variant = root_dict.get("strings", {})
		if typeof(strings_v) == TYPE_DICTIONARY:
			_loc_strings = (strings_v as Dictionary).duplicate(true)


func _pull_initial_settings_readonly() -> void:
	if not is_inside_tree():
		return
	var ledger: Node = get_node_or_null("/root/SoulLedger")
	if ledger == null:
		return
	var settings_obj: Variant = ledger.get("settings")
	if settings_obj != null and typeof(settings_obj) == TYPE_OBJECT and (settings_obj as Object).has_method("get_all"):
		var all_cfg: Variant = (settings_obj as Object).call("get_all")
		if typeof(all_cfg) == TYPE_DICTIONARY:
			apply_accessibility(all_cfg as Dictionary)


func _tr_local(key: String, fallback: String) -> String:
	var v: String = str(_loc_strings.get(key, "")).strip_edges()
	return fallback if v.is_empty() else v


# ---------------------------------------------------------------------------
# Internal: UI Construction
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	if _root_ctrl != null:
		return

	_root_ctrl = Control.new()
	_root_ctrl.name = "SupportOverlayRoot"
	_root_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root_ctrl)

	# 尝试通过 EditorialTheme 安全挂载基础主题（若并行尚未落位亦完全自包含运行）
	if ResourceLoader.exists(EDITORIAL_THEME_PATH):
		var theme_script: Variant = load(EDITORIAL_THEME_PATH)
		if theme_script != null and (theme_script as Object).has_method("build_theme"):
			var built: Variant = (theme_script as Object).call("build_theme", _font_scale, _high_contrast, "night")
			if built is Theme:
				_root_ctrl.theme = built as Theme

	_scrim_rect = ColorRect.new()
	_scrim_rect.name = "CalmBlueGreyScrim"
	_scrim_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim_rect.color = COLOR_SCRIM_NORMAL
	_scrim_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_root_ctrl.add_child(_scrim_rect)

	_outer_margin = MarginContainer.new()
	_outer_margin.name = "SafeViewportMargin"
	_outer_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_outer_margin.add_theme_constant_override("margin_left", 36)
	_outer_margin.add_theme_constant_override("margin_right", 36)
	_outer_margin.add_theme_constant_override("margin_top", 20)
	_outer_margin.add_theme_constant_override("margin_bottom", 20)
	_outer_margin.mouse_filter = Control.MOUSE_FILTER_PASS
	_root_ctrl.add_child(_outer_margin)

	var center_box := CenterContainer.new()
	center_box.name = "CardCenter"
	center_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_outer_margin.add_child(center_box)

	_card_panel = PanelContainer.new()
	_card_panel.name = "CottonStationeryCard"
	_card_panel.custom_minimum_size = Vector2(760.0, 0.0)
	_card_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center_box.add_child(_card_panel)

	if _paper_texture != null:
		_paper_grain_rect = TextureRect.new()
		_paper_grain_rect.name = "SubtlePaperGrain"
		_paper_grain_rect.texture = _paper_texture
		_paper_grain_rect.stretch_mode = TextureRect.STRETCH_TILE
		_paper_grain_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_paper_grain_rect.modulate = Color(1.0, 1.0, 1.0, 0.035)
		_paper_grain_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_card_panel.add_child(_paper_grain_rect)

	_card_margin = MarginContainer.new()
	_card_margin.name = "CardInnerPadding"
	_card_margin.add_theme_constant_override("margin_left", 34)
	_card_margin.add_theme_constant_override("margin_right", 34)
	_card_margin.add_theme_constant_override("margin_top", 24)
	_card_margin.add_theme_constant_override("margin_bottom", 24)
	_card_panel.add_child(_card_margin)

	var vbox := VBoxContainer.new()
	vbox.name = "StationeryFlow"
	vbox.add_theme_constant_override("separation", 12)
	_card_margin.add_child(vbox)

	# 顶部沉静亚麻黄铜书签细条（非红框、无警报图标）
	_header_bookmark = ColorRect.new()
	_header_bookmark.name = "CalmBrassBookmark"
	_header_bookmark.custom_minimum_size = Vector2(56.0, 3.0)
	_header_bookmark.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_header_bookmark.color = COLOR_BRASS_BORDER
	_header_bookmark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_header_bookmark)

	_title_label = Label.new()
	_title_label.name = "SupportTitle"
	_title_label.text = _tr_local("crisis.title", DEFAULT_TITLE)
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_title_label)

	_body_label = Label.new()
	_body_label.name = "SupportBody"
	_body_label.text = _tr_local("crisis.body", DEFAULT_BODY)
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_body_label)

	_divider_top = ColorRect.new()
	_divider_top.name = "TopHairline"
	_divider_top.custom_minimum_size = Vector2(0.0, 1.0)
	_divider_top.color = COLOR_RULE_MUTED
	_divider_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_divider_top)

	_hotline_scroll = ScrollContainer.new()
	_hotline_scroll.name = "HotlineScroll"
	_hotline_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_hotline_scroll.follow_focus = true
	_hotline_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(_hotline_scroll)

	_hotline_grid = GridContainer.new()
	_hotline_grid.name = "HotlineGrid"
	_hotline_grid.columns = 2
	_hotline_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hotline_grid.add_theme_constant_override("h_separation", 12)
	_hotline_grid.add_theme_constant_override("v_separation", 10)
	_hotline_scroll.add_child(_hotline_grid)

	_copy_hint_label = Label.new()
	_copy_hint_label.name = "CopyFeedbackHint"
	_copy_hint_label.text = DEFAULT_COPY_IDLE_HINT
	_copy_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_copy_hint_label)

	_divider_bottom = ColorRect.new()
	_divider_bottom.name = "BottomHairline"
	_divider_bottom.custom_minimum_size = Vector2(0.0, 1.0)
	_divider_bottom.color = COLOR_RULE_MUTED
	_divider_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_divider_bottom)

	var action_row := HBoxContainer.new()
	action_row.name = "ActionRow"
	action_row.alignment = BoxContainer.ALIGNMENT_END
	action_row.add_theme_constant_override("separation", 14)
	vbox.add_child(action_row)

	_rest_button = Button.new()
	_rest_button.name = "RestButton"
	_rest_button.text = _tr_local("crisis.btn_rest", DEFAULT_BTN_REST)
	_rest_button.focus_mode = Control.FOCUS_ALL
	_rest_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_rest_button.pressed.connect(_on_rest_pressed)
	action_row.add_child(_rest_button)

	_stay_button = Button.new()
	_stay_button.name = "StayAtDeskButton"
	_stay_button.text = _tr_local("crisis.btn_stay", DEFAULT_BTN_STAY)
	_stay_button.focus_mode = Control.FOCUS_ALL
	_stay_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_stay_button.pressed.connect(_on_stay_pressed)
	action_row.add_child(_stay_button)


func _resolve_hotline_entries(payload: Dictionary) -> Array[Dictionary]:
	var resolved: Array[Dictionary] = []
	var seen_numbers: Dictionary = {}

	for item: Dictionary in CANONICAL_HOTLINES:
		var num: String = str(item.get("number", "")).strip_edges()
		var lbl: String = str(item.get("label", "")).strip_edges()
		if not num.is_empty():
			resolved.append({"number": num, "label": lbl})
			seen_numbers[num] = true

	var extra_raw: Variant = payload.get("hotlines", null)
	if typeof(extra_raw) == TYPE_ARRAY:
		for entry: Variant in extra_raw as Array:
			if typeof(entry) == TYPE_DICTIONARY:
				var d: Dictionary = entry as Dictionary
				var d_num: String = str(d.get("number", "")).strip_edges()
				var d_lbl: String = str(d.get("label", "心理援助热线")).strip_edges()
				if not d_num.is_empty() and not seen_numbers.has(d_num):
					resolved.append({"number": d_num, "label": d_lbl})
					seen_numbers[d_num] = true
			elif typeof(entry) == TYPE_STRING:
				var s_num: String = str(entry).strip_edges()
				if not s_num.is_empty() and not seen_numbers.has(s_num):
					resolved.append({"number": s_num, "label": "心理支持热线"})
					seen_numbers[s_num] = true

	return resolved


func _rebuild_hotline_cards(entries: Array[Dictionary]) -> void:
	if _hotline_grid == null:
		return

	_active_hotlines = entries.duplicate(true)
	_hotline_buttons.clear()
	_hotline_badge_labels.clear()

	for child: Node in _hotline_grid.get_children():
		_hotline_grid.remove_child(child)
		child.queue_free()

	for idx: int in range(_active_hotlines.size()):
		var item: Dictionary = _active_hotlines[idx]
		var number_str: String = str(item.get("number", "")).strip_edges()
		var label_str: String = str(item.get("label", "")).strip_edges()

		var card_btn := Button.new()
		card_btn.name = "HotlineCard_%d" % idx
		card_btn.text = ""
		card_btn.focus_mode = Control.FOCUS_ALL
		card_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card_btn.tooltip_text = "点击复制 %s（%s）" % [number_str, label_str]
		card_btn.set_meta("hotline_number", number_str)
		card_btn.set_meta("hotline_label", label_str)
		card_btn.pressed.connect(copy_hotline_number.bind(number_str, label_str))

		# 若总数为奇数，最后一张全国统一热线横跨或保持等宽整齐排布
		var pad := MarginContainer.new()
		pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pad.add_theme_constant_override("margin_left", 14)
		pad.add_theme_constant_override("margin_right", 14)
		pad.add_theme_constant_override("margin_top", 10)
		pad.add_theme_constant_override("margin_bottom", 10)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_btn.add_child(pad)

		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_child(row)

		var info_col := VBoxContainer.new()
		info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_col.add_theme_constant_override("separation", 2)
		info_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(info_col)

		var num_lbl := Label.new()
		num_lbl.name = "PhoneNumberLabel"
		num_lbl.text = number_str
		num_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_col.add_child(num_lbl)

		var org_lbl := Label.new()
		org_lbl.name = "OrgNameLabel"
		org_lbl.text = label_str
		org_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		org_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_col.add_child(org_lbl)

		var copy_badge := Label.new()
		copy_badge.name = "CopyActionTag"
		copy_badge.text = "复制号码"
		copy_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		copy_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		copy_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(copy_badge)

		_hotline_grid.add_child(card_btn)
		_hotline_buttons.append(card_btn)
		_hotline_badge_labels[number_str] = copy_badge


func _reset_copy_badges() -> void:
	for key: Variant in _hotline_badge_labels.keys():
		var lbl: Label = _hotline_badge_labels[key] as Label
		if lbl != null:
			lbl.text = "复制号码"


# ---------------------------------------------------------------------------
# Internal: Typography, Responsive Sizing & WCAG AAA >= 12:1 Styling
# ---------------------------------------------------------------------------

func _scaled_px(base_px: int) -> int:
	return maxi(12, int(round(float(base_px) * _font_scale)))


func _apply_visual_tokens() -> void:
	if _root_ctrl == null:
		return

	var paper_col: Color = COLOR_PAPER_HC if _high_contrast else COLOR_PAPER_NORMAL
	var ink_primary: Color = COLOR_INK_HC if _high_contrast else COLOR_INK_PRIMARY
	var ink_secondary: Color = COLOR_INK_HC if _high_contrast else COLOR_INK_SECONDARY
	var subcard_col: Color = COLOR_SUBCARD_HC if _high_contrast else COLOR_SUBCARD_NORMAL
	var border_col: Color = COLOR_INK_HC if _high_contrast else COLOR_BRASS_BORDER

	_scrim_rect.color = COLOR_SCRIM_HC if _high_contrast else COLOR_SCRIM_NORMAL

	if _paper_grain_rect != null:
		_paper_grain_rect.visible = not _high_contrast

	# 响应式卡片宽度与内边距：确保 1280x720 下 1.0x / 1.2x / 1.35x 均不裁切、不重叠
	var target_card_width: float = 760.0
	var scroll_max_h: float = 280.0
	if _font_scale >= 1.30:
		target_card_width = 920.0
		scroll_max_h = 316.0
		_card_margin.add_theme_constant_override("margin_left", 28)
		_card_margin.add_theme_constant_override("margin_right", 28)
		_card_margin.add_theme_constant_override("margin_top", 18)
		_card_margin.add_theme_constant_override("margin_bottom", 18)
	elif _font_scale >= 1.12:
		target_card_width = 840.0
		scroll_max_h = 298.0
		_card_margin.add_theme_constant_override("margin_left", 30)
		_card_margin.add_theme_constant_override("margin_right", 30)
		_card_margin.add_theme_constant_override("margin_top", 20)
		_card_margin.add_theme_constant_override("margin_bottom", 20)
	else:
		target_card_width = 760.0
		scroll_max_h = 264.0
		_card_margin.add_theme_constant_override("margin_left", 34)
		_card_margin.add_theme_constant_override("margin_right", 34)
		_card_margin.add_theme_constant_override("margin_top", 24)
		_card_margin.add_theme_constant_override("margin_bottom", 24)

	_card_panel.custom_minimum_size = Vector2(target_card_width, 0.0)

	# 暖棉纸主信笺框（无红边、柔和纸影）
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = paper_col
	card_style.border_color = border_col
	card_style.set_border_width_all(2 if _high_contrast else 1)
	card_style.set_corner_radius_all(8)
	card_style.shadow_color = Color(0.03, 0.06, 0.10, 0.30 if not _high_contrast else 0.45)
	card_style.shadow_size = 18
	card_style.shadow_offset = Vector2(0.0, 6.0)
	_card_panel.add_theme_stylebox_override("panel", card_style)

	_header_bookmark.color = border_col
	_divider_top.color = border_col if _high_contrast else COLOR_RULE_MUTED
	_divider_bottom.color = border_col if _high_contrast else COLOR_RULE_MUTED

	_style_label(_title_label, _scaled_px(24), ink_primary)
	_style_label(_body_label, _scaled_px(16), ink_primary)
	_style_label(_copy_hint_label, _scaled_px(13), ink_secondary)

	# 计算热线网格卡片紧凑高度，使 3 行（5 张热线卡）在 1.35x 下依然完整显示于 720p 视口内
	var row_min_h: float = 68.0
	if _font_scale >= 1.30:
		row_min_h = 88.0
	elif _font_scale >= 1.12:
		row_min_h = 78.0

	var row_count: int = maxi(1, int(ceil(float(_hotline_buttons.size()) / 2.0)))
	var content_h: float = float(row_count) * row_min_h + float(maxi(0, row_count - 1)) * 10.0 + 4.0
	_hotline_scroll.custom_minimum_size = Vector2(0.0, minf(content_h, scroll_max_h))

	var sub_normal := _make_box_style(subcard_col, border_col, 1, 6)
	var sub_hover := _make_box_style(COLOR_SUBCARD_HOVER if not _high_contrast else paper_col, ink_primary if _high_contrast else COLOR_BRASS_FOCUS, 2 if _high_contrast else 1, 6)
	var sub_pressed := _make_box_style(COLOR_SUBCARD_PRESSED if not _high_contrast else subcard_col, COLOR_BRASS_FOCUS, 2, 6)
	var sub_focus := _make_box_style(COLOR_SUBCARD_HOVER if not _high_contrast else paper_col, ink_primary if _high_contrast else COLOR_BRASS_FOCUS, 2, 6)

	for btn: Button in _hotline_buttons:
		btn.custom_minimum_size = Vector2(0.0, row_min_h)
		btn.add_theme_stylebox_override("normal", sub_normal)
		btn.add_theme_stylebox_override("hover", sub_hover)
		btn.add_theme_stylebox_override("pressed", sub_pressed)
		btn.add_theme_stylebox_override("focus", sub_focus)

		var num_lbl := btn.find_child("PhoneNumberLabel", true, false) as Label
		var org_lbl := btn.find_child("OrgNameLabel", true, false) as Label
		var tag_lbl := btn.find_child("CopyActionTag", true, false) as Label
		if num_lbl != null:
			_style_label(num_lbl, _scaled_px(20), ink_primary)
		if org_lbl != null:
			_style_label(org_lbl, _scaled_px(13), ink_secondary)
		if tag_lbl != null:
			_style_label(tag_lbl, _scaled_px(13), ink_secondary)

	# 底部双按钮：克制沉静胡桃深墨主按钮 + 暖棉纸线框次级按钮（对比度均 >= 13.5:1）
	var btn_pad_x: int = 20
	var btn_pad_y: int = 10
	var btn_font_px: int = _scaled_px(16)

	var stay_bg: Color = COLOR_INK_HC if _high_contrast else COLOR_BTN_STAY_BG
	var stay_fg: Color = COLOR_PAPER_HC if _high_contrast else COLOR_PAPER_NORMAL
	_style_button(
		_stay_button,
		btn_font_px,
		stay_fg,
		_make_padded_button_style(stay_bg, border_col, 1, 6, btn_pad_x, btn_pad_y),
		_make_padded_button_style(COLOR_BTN_STAY_HOVER, COLOR_PAPER_NORMAL if _high_contrast else border_col, 2 if _high_contrast else 1, 6, btn_pad_x, btn_pad_y),
		_make_padded_button_style(COLOR_BTN_STAY_PRESSED, border_col, 2, 6, btn_pad_x, btn_pad_y),
		_make_padded_button_style(COLOR_BTN_STAY_HOVER, stay_fg if _high_contrast else COLOR_BRASS_BORDER, 2, 6, btn_pad_x, btn_pad_y)
	)

	_style_button(
		_rest_button,
		btn_font_px,
		ink_primary,
		_make_padded_button_style(subcard_col, border_col, 1, 6, btn_pad_x, btn_pad_y),
		_make_padded_button_style(COLOR_SUBCARD_HOVER if not _high_contrast else paper_col, ink_primary if _high_contrast else COLOR_BRASS_FOCUS, 2 if _high_contrast else 1, 6, btn_pad_x, btn_pad_y),
		_make_padded_button_style(COLOR_SUBCARD_PRESSED, COLOR_BRASS_FOCUS, 2, 6, btn_pad_x, btn_pad_y),
		_make_padded_button_style(COLOR_SUBCARD_HOVER if not _high_contrast else paper_col, ink_primary if _high_contrast else COLOR_BRASS_FOCUS, 2, 6, btn_pad_x, btn_pad_y)
	)


func _style_label(lbl: Label, px: int, col: Color) -> void:
	if lbl == null:
		return
	if _paper_font != null:
		lbl.add_theme_font_override("font", _paper_font)
	lbl.add_theme_font_size_override("font_size", px)
	lbl.add_theme_color_override("font_color", col)


func _style_button(
	btn: Button,
	px: int,
	fg: Color,
	normal_sb: StyleBoxFlat,
	hover_sb: StyleBoxFlat,
	pressed_sb: StyleBoxFlat,
	focus_sb: StyleBoxFlat
) -> void:
	if btn == null:
		return
	if _paper_font != null:
		btn.add_theme_font_override("font", _paper_font)
	btn.add_theme_font_size_override("font_size", px)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_focus_color", fg)
	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("focus", focus_sb)


func _make_box_style(bg: Color, border: Color, border_w: int, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	return sb


func _make_padded_button_style(
	bg: Color,
	border: Color,
	border_w: int,
	radius: int,
	pad_x: int,
	pad_y: int
) -> StyleBoxFlat:
	var sb := _make_box_style(bg, border, border_w, radius)
	sb.content_margin_left = float(pad_x)
	sb.content_margin_right = float(pad_x)
	sb.content_margin_top = float(pad_y)
	sb.content_margin_bottom = float(pad_y)
	return sb


# ---------------------------------------------------------------------------
# Internal: Button Handlers & Tween Cleanup
# ---------------------------------------------------------------------------

func _on_stay_pressed() -> void:
	hide_support_card()
	dismissed.emit()


func _on_rest_pressed() -> void:
	hide_support_card()
	rest_requested.emit()


func _kill_fade_tween() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null
