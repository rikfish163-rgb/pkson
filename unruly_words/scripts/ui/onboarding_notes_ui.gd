class_name OnboardingNotesUI
extends Control
## 桌边 4 张无标签日常便签 + 轻量 TA/她/他 称谓角标面板（驱动 64 格无感分流）。
## 呈现为书桌一角摊开的 4 张暖棉纸手写日常碎句便签（L1..L4），支持朱砂曲别针/折角高亮、
## 展开 2 条轻量日常细句 n2_option、桌角 TA/她/他 角标与「先不选，直接开始」（默认 L2 + TA）。

signal onboarding_completed(selection: Dictionary)
signal note_selected(life_pack: String)
signal pronoun_changed(pronoun: String)

const LIFE_PACKS_JSON_PATH := "res://data/life_packs.json"
const LOCALIZATION_ZH_PATH := "res://data/localization_zh.json"
const EDITORIAL_THEME_PATH := "res://scripts/ui/editorial_theme.gd"
const PAPER_FONT_PATH := "res://assets/fonts/PaperDesk.ttf"
const PAPER_TILE_PATH := "res://assets/textures/editorial_2d/paper_cotton_tile.png"

const PACK_ORDER: Array[String] = ["L1", "L2", "L3", "L4"]
const PRONOUN_OPTIONS: Array[String] = ["TA", "她", "他"]
const DEFAULT_SKIP_PACK := "L2"
const DEFAULT_PRONOUN := "TA"

const PACK_DOODLE_PATHS: Dictionary = {
	"L1": "res://assets/textures/editorial_2d/note_doodle_umbrella.png",
	"L2": "res://assets/textures/editorial_2d/note_doodle_noodles.png",
	"L3": "res://assets/textures/editorial_2d/note_doodle_soup.png",
	"L4": "res://assets/textures/editorial_2d/note_doodle_plant.png",
}

const PACK_DOODLE_KINDS: Dictionary = {
	"L1": "umbrella",
	"L2": "noodles",
	"L3": "soup",
	"L4": "plant",
}

## 内置离线兜底（当 life_packs.json 缺失或解析异常时保证 100% 可玩且字段齐全）
const FALLBACK_LIFE_PACKS: Dictionary = {
	"L1": {
		"pack_id": "L1",
		"note_hooks": [
			{
				"hook_id": "HOOK_L1_1",
				"n2_option": "L1_1",
				"snippet_zh": "小组汇报改第三遍",
				"unlocks_fact": "fact_dorm_no_stove",
			},
			{
				"hook_id": "HOOK_L1_2",
				"n2_option": "L1_2",
				"snippet_zh": "打印店门前排了半小时",
				"unlocks_fact": "fact_light_peer_split",
			},
		],
	},
	"L2": {
		"pack_id": "L2",
		"note_hooks": [
			{
				"hook_id": "HOOK_L2_1",
				"n2_option": "L2_1",
				"snippet_zh": "到家外卖放了一小时",
				"unlocks_fact": "fact_solo_living",
			},
			{
				"hook_id": "HOOK_L2_2",
				"n2_option": "L2_2",
				"snippet_zh": "急诊挂号单自己签完字",
				"unlocks_fact": "fact_clinic_self_sign",
			},
		],
	},
	"L3": {
		"pack_id": "L3",
		"note_hooks": [
			{
				"hook_id": "HOOK_L3_1",
				"n2_option": "L3_1",
				"snippet_zh": "陪人复诊又接工作电话",
				"unlocks_fact": "fact_dual_tab_pressure",
			},
			{
				"hook_id": "HOOK_L3_2",
				"n2_option": "L3_2",
				"snippet_zh": "车库里多坐了十五分钟",
				"unlocks_fact": "fact_buffer_fifteen_min",
			},
		],
	},
	"L4": {
		"pack_id": "L4",
		"note_hooks": [
			{
				"hook_id": "HOOK_L4_1",
				"n2_option": "L4_1",
				"snippet_zh": "托班点名后刚坐下",
				"unlocks_fact": "fact_care_toddler_fragmented",
			},
			{
				"hook_id": "HOOK_L4_2",
				"n2_option": "L4_2",
				"snippet_zh": "冰箱门上贴着交接表",
				"unlocks_fact": "fact_care_schedule_board",
			},
		],
	},
}

## 日常桌面文案内置兜底（亦支持从 localization_zh.json 读取同名 onboarding.* 键）
const FALLBACK_STRINGS: Dictionary = {
	"onboarding.desk_lead": "桌角散着几张这几天的碎纸条",
	"onboarding.desk_sub": "夹起一张最像最近日常的便签，或直接翻开第一页。",
	"onboarding.pronoun_tag": "信里称呼那个人",
	"onboarding.note_pin_idle": "轻点夹起",
	"onboarding.note_pin_active": "已夹上曲别针",
	"onboarding.detail_idle": "点选上方任意一张便签，可展开两句桌边细碎日常；也可以先不选直接开始。",
	"onboarding.detail_prompt": "那天的桌边更像哪一句？（可任选一句，或直接继续）",
	"onboarding.skip_btn": "先不选，直接开始",
	"onboarding.confirm_idle": "先夹起一张便签",
	"onboarding.confirm_ready": "夹好便签，翻开这一页",
	"onboarding.nav_hint": "Tab 切换焦点 · Enter 夹起或继续",
	"onboarding.nav_hint_tap": "单点即可夹起便签 · Tab / Enter 可全键盘操作",
}

# 纸墨色彩令牌（对齐 ArtPaletteTokens，保证正文 WCAG AAA >= 7:1、标签 >= 4.5:1）
const COL_PAPER_SHEET := Color("F2EAD9")
const COL_PAPER_CARD := Color("F7F1E5")
const COL_PAPER_CARD_ACTIVE := Color("FCF8F0")
const COL_PAPER_TRAY := Color("EFE6D4")
const COL_PAPER_HC := Color("FFFDF8")

const COL_INK_PRIMARY := Color("26211D")
const COL_INK_WALNUT := Color("4A3526")
const COL_INK_MUTED := Color("594333")
const COL_INK_HC := Color("120F0D")

const COL_BRASS_LINE := Color("B89B6A")
const COL_BRASS_DEEP := Color("8C7355")
const COL_BRASS_FOCUS := Color("C89B4B")
const COL_CINNABAR := Color("A32F22")
const COL_CINNABAR_HOVER := Color("B8392A")
const COL_CINNABAR_PRESSED := Color("872318")
const COL_CINNABAR_ACCENT := Color("B33727")
const COL_BUTTON_CREAM := Color("FAF6EE")

var _packs_data: Dictionary = {}
var _loc_strings: Dictionary = {}
var _paper_font: Font = null
var _paper_tile_tex: Texture2D = null
var _doodle_textures: Dictionary = {}

var _selected_pack: String = ""
var _selected_hook_idx: int = 0
var _selected_pronoun: String = DEFAULT_PRONOUN

var _font_scale: float = 1.0
var _high_contrast: bool = false
var _colorblind_dual: bool = false
var _reduced_motion: bool = false
var _tap_replace_drag: bool = false
var _phase_id: String = "lamp"

var _bus_connected: bool = false
var _detail_tween: Tween = null

# UI 节点引用
var _backdrop: ColorRect = null
var _outer_margin: MarginContainer = null
var _desk_sheet: PanelContainer = null
var _sheet_tile_overlay: TextureRect = null
var _sheet_margin: MarginContainer = null
var _main_vbox: VBoxContainer = null

var _lead_label: Label = null
var _sub_label: Label = null
var _pronoun_box: PanelContainer = null
var _pronoun_caption: Label = null
var _pronoun_buttons: Dictionary = {}

var _notes_hbox: HBoxContainer = null
var _note_slots: Dictionary = {}

var _detail_panel: PanelContainer = null
var _detail_idle_label: Label = null
var _detail_active_box: VBoxContainer = null
var _detail_prompt_label: Label = null
var _detail_options_hbox: HBoxContainer = null
var _n2_buttons: Array[Button] = []

var _skip_btn: Button = null
var _nav_hint_label: Label = null
var _confirm_btn: Button = null


## 便签纸面手绘工艺叠加层：横线暗纹、胶带压痕、选中态朱砂曲别针与右下折角高亮。
class _StickyNoteOverlay extends Control:
	var is_selected: bool = false
	var is_hovered: bool = false
	var is_focused: bool = false
	var high_contrast: bool = false
	var dual_encode: bool = false
	var brass_color: Color = Color("B89B6A")
	var cinnabar_color: Color = Color("B33727")
	var paper_color: Color = Color("FCF8F0")
	var ink_color: Color = Color("26211D")

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 16.0 or h <= 16.0:
			return

		# 纸面下半区极淡手工信笺横线
		var rule_alpha: float = 0.22 if high_contrast else 0.14
		var rule_col := Color(brass_color.r, brass_color.g, brass_color.b, rule_alpha)
		var rule_start_y: float = h * 0.56
		var rule_step: float = maxf((h * 0.30) / 3.0, 22.0)
		for i: int in range(3):
			var ry: float = rule_start_y + float(i) * rule_step
			if ry < h - 22.0:
				draw_line(Vector2(18.0, ry), Vector2(w - 18.0, ry), rule_col, 1.0)

		if not is_selected:
			# 未选中时：顶缘极柔和半透明和纸胶带条
			var tape_w: float = minf(w * 0.28, 66.0)
			var tape_x: float = (w - tape_w) * 0.5
			var tape_col := Color(brass_color.r, brass_color.g, brass_color.b, 0.20 if not is_hovered else 0.30)
			draw_rect(Rect2(tape_x, 4.0, tape_w, 9.0), tape_col, true)
			draw_line(Vector2(tape_x, 4.0), Vector2(tape_x + tape_w, 4.0), Color(brass_color.r, brass_color.g, brass_color.b, 0.34), 1.0)
		else:
			# 选中态 1：右下折角高亮（Dog-Ear Fold）
			var fold: float = clampf(minf(w, h) * 0.10, 18.0, 26.0)
			var p_corner := Vector2(w, h)
			var p_left := Vector2(w - fold, h)
			var p_top := Vector2(w, h - fold)
			var p_inner := Vector2(w - fold, h - fold)

			# 折角底下透出的桌垫阴影三角
			var under_col := Color(0.20, 0.14, 0.10, 0.24 if not high_contrast else 0.42)
			draw_colored_polygon(PackedVector2Array([p_left, p_top, p_corner]), under_col)

			# 翻折过来的暖棉纸背面三角 + 朱砂折痕细边
			var flap_col := paper_color.darkened(0.07)
			draw_colored_polygon(PackedVector2Array([p_left, p_inner, p_top]), flap_col)
			draw_line(p_left, p_top, cinnabar_color, 1.8, true)
			draw_line(p_left, p_inner, Color(cinnabar_color.r, cinnabar_color.g, cinnabar_color.b, 0.65), 1.2, true)
			draw_line(p_inner, p_top, Color(cinnabar_color.r, cinnabar_color.g, cinnabar_color.b, 0.65), 1.2, true)

			# 选中态 2：左上缘细腻朱砂曲别针（Cinnabar Paperclip）
			_draw_cinnabar_paperclip(Vector2(28.0, 3.0))

			# 色盲双编码 / 高对比度：右上几何双环印记 + 内衬虚线边，确保不靠颜色也可一眼辨识
			if dual_encode or high_contrast:
				var badge_center := Vector2(w - 22.0, 22.0)
				draw_circle(badge_center, 9.5, cinnabar_color)
				draw_arc(badge_center, 9.5, 0.0, TAU, 24, paper_color, 1.5, true)
				draw_line(badge_center + Vector2(-4.0, 0.2), badge_center + Vector2(-1.0, 3.4), paper_color, 2.0, true)
				draw_line(badge_center + Vector2(-1.0, 3.4), badge_center + Vector2(4.5, -3.2), paper_color, 2.0, true)

		if is_focused:
			var focus_col := ink_color if high_contrast else cinnabar_color
			draw_rect(Rect2(3.0, 3.0, w - 6.0, h - 6.0), focus_col, false, 2.0)


	func _draw_cinnabar_paperclip(origin: Vector2) -> void:
		var shadow := Color(0.12, 0.08, 0.05, 0.22)
		var clip_w: float = 14.0
		var x0: float = origin.x
		var x1: float = origin.x + clip_w
		var xc: float = origin.x + clip_w * 0.5

		# 投影层
		var so := Vector2(1.5, 2.0)
		draw_arc(Vector2(xc, origin.y + 6.0) + so, clip_w * 0.5, PI, TAU, 16, shadow, 2.4, true)
		draw_line(Vector2(x0, origin.y + 6.0) + so, Vector2(x0, origin.y + 27.0) + so, shadow, 2.4, true)
		draw_line(Vector2(x1, origin.y + 6.0) + so, Vector2(x1, origin.y + 25.0) + so, shadow, 2.4, true)
		draw_arc(Vector2(xc, origin.y + 25.0) + so, clip_w * 0.5, 0.0, PI, 16, shadow, 2.4, true)

		# 朱砂漆面曲别针主体
		draw_arc(Vector2(xc, origin.y + 6.0), clip_w * 0.5, PI, TAU, 18, cinnabar_color, 2.5, true)
		draw_line(Vector2(x0, origin.y + 6.0), Vector2(x0, origin.y + 27.0), cinnabar_color, 2.5, true)
		draw_line(Vector2(x1, origin.y + 6.0), Vector2(x1, origin.y + 25.0), cinnabar_color, 2.5, true)
		draw_arc(Vector2(xc, origin.y + 25.0), clip_w * 0.5, 0.0, PI, 18, cinnabar_color, 2.5, true)

		# 内圈回折细丝
		var inner_r: float = clip_w * 0.26
		draw_line(Vector2(xc - inner_r, origin.y + 11.0), Vector2(xc - inner_r, origin.y + 23.0), cinnabar_color.lightened(0.12), 1.8, true)
		draw_arc(Vector2(xc, origin.y + 11.0), inner_r, PI, TAU, 14, cinnabar_color.lightened(0.12), 1.8, true)


## 程序化手绘钢笔淡彩兜底插画（当外部贴图未落位时提供同风格温暖线稿）。
class _ProceduralDoodle extends Control:
	var kind: String = "noodles"
	var ink_color: Color = Color("4A3526")
	var wash_color: Color = Color("D9C5A7")
	var accent_color: Color = Color("B33727")

	func _init(doodle_kind: String = "noodles") -> void:
		kind = doodle_kind
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var c := size * 0.5
		var r: float = minf(size.x, size.y) * 0.36
		if r <= 8.0:
			return
		draw_circle(c, r * 0.88, Color(wash_color.r, wash_color.g, wash_color.b, 0.32))
		match kind:
			"umbrella":
				# 伞面弧线与伞柄
				draw_arc(c + Vector2(0.0, -2.0), r * 0.62, PI, TAU, 20, ink_color, 2.0, true)
				draw_line(c + Vector2(-r * 0.62, -2.0), c + Vector2(r * 0.62, -2.0), ink_color, 1.6, true)
				draw_line(c + Vector2(0.0, -r * 0.68), c + Vector2(0.0, r * 0.52), ink_color, 2.0, true)
				draw_arc(c + Vector2(r * 0.12, r * 0.52), r * 0.12, 0.0, PI, 12, accent_color, 2.0, true)
			"soup":
				# 暖汤杯与热气
				var cup_rect := Rect2(c.x - r * 0.48, c.y - r * 0.10, r * 0.96, r * 0.58)
				draw_rect(cup_rect, ink_color, false, 2.0)
				draw_arc(c + Vector2(r * 0.48, r * 0.18), r * 0.18, -PI * 0.5, PI * 0.5, 14, ink_color, 1.8, true)
				draw_line(c + Vector2(-r * 0.62, r * 0.54), c + Vector2(r * 0.62, r * 0.54), ink_color, 1.6, true)
				draw_arc(c + Vector2(-r * 0.14, -r * 0.34), r * 0.14, PI * 0.6, PI * 1.5, 10, accent_color, 1.5, true)
				draw_arc(c + Vector2(r * 0.16, -r * 0.38), r * 0.14, PI * 0.6, PI * 1.5, 10, accent_color, 1.5, true)
			"plant":
				# 陶盆与两片新芽
				var pot := PackedVector2Array([
					c + Vector2(-r * 0.38, r * 0.08),
					c + Vector2(r * 0.38, r * 0.08),
					c + Vector2(r * 0.28, r * 0.62),
					c + Vector2(-r * 0.28, r * 0.62),
				])
				draw_polyline(PackedVector2Array([pot[0], pot[1], pot[2], pot[3], pot[0]]), ink_color, 2.0, true)
				draw_line(c + Vector2(0.0, r * 0.08), c + Vector2(0.0, -r * 0.38), ink_color, 2.0, true)
				draw_arc(c + Vector2(-r * 0.22, -r * 0.26), r * 0.22, -PI * 0.2, PI * 0.85, 14, accent_color, 1.8, true)
				draw_arc(c + Vector2(r * 0.22, -r * 0.34), r * 0.22, PI * 0.15, PI * 1.2, 14, ink_color, 1.8, true)
			_:
				# 面碗与双筷
				draw_arc(c + Vector2(0.0, r * 0.05), r * 0.56, 0.0, PI, 20, ink_color, 2.0, true)
				draw_line(c + Vector2(-r * 0.60, r * 0.05), c + Vector2(r * 0.60, r * 0.05), ink_color, 2.0, true)
				draw_line(c + Vector2(-r * 0.52, -r * 0.18), c + Vector2(r * 0.64, -r * 0.36), accent_color, 1.8, true)
				draw_line(c + Vector2(-r * 0.48, -r * 0.06), c + Vector2(r * 0.66, -r * 0.22), ink_color, 1.8, true)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE

	_load_resources_safely()
	_load_localization_safely()
	_load_life_packs_safely()
	_sync_initial_settings_from_ledger()
	_build_ui()
	_connect_event_bus()
	_apply_theme_and_styles()
	_refresh_notes_content()
	_refresh_selection_visuals(true)
	call_deferred("_grab_initial_focus")


func _enter_tree() -> void:
	if _main_vbox != null and not _bus_connected:
		_connect_event_bus()


func _exit_tree() -> void:
	_disconnect_event_bus()
	if _detail_tween != null and _detail_tween.is_valid():
		_detail_tween.kill()
	_detail_tween = null


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible:
		return
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	# 数字键 1..4 快捷夹起对应便签（无障碍单键辅助）
	match key_event.keycode:
		KEY_1, KEY_KP_1:
			select_note("L1")
			_focus_note_card("L1")
			get_viewport().set_input_as_handled()
		KEY_2, KEY_KP_2:
			select_note("L2")
			_focus_note_card("L2")
			get_viewport().set_input_as_handled()
		KEY_3, KEY_KP_3:
			select_note("L3")
			_focus_note_card("L3")
			get_viewport().set_input_as_handled()
		KEY_4, KEY_KP_4:
			select_note("L4")
			_focus_note_card("L4")
			get_viewport().set_input_as_handled()


# ==================== 公开接口 ====================

## 打开桌边便签引导页，可选预设称谓与初始选中生活包（默认不预选便签，保持零倾向）。
func open_onboarding(initial_pronoun: String = DEFAULT_PRONOUN, initial_pack: String = "") -> void:
	_sync_initial_settings_from_ledger()
	_load_life_packs_safely()
	set_pronoun(initial_pronoun, false)
	if initial_pack in PACK_ORDER:
		_selected_pack = initial_pack
		_selected_hook_idx = 0
	else:
		_selected_pack = ""
		_selected_hook_idx = 0
	visible = true
	_apply_theme_and_styles()
	_refresh_notes_content()
	_refresh_selection_visuals(true)
	call_deferred("_grab_initial_focus")


## 平静收起桌边便签引导页。
func close_onboarding() -> void:
	visible = false


## 重置为未夹起便签 + 默认 TA 称谓状态。
func reset_selection() -> void:
	_selected_pack = ""
	_selected_hook_idx = 0
	_selected_pronoun = DEFAULT_PRONOUN
	if _main_vbox != null:
		_refresh_selection_visuals(true)


## 点选某张生活包日常便签（"L1".."L4"），默认同时定位其第一条日常细句。
func select_note(pack_id: String, hook_index: int = 0) -> void:
	if not (pack_id in PACK_ORDER):
		return
	var hooks: Array[Dictionary] = _get_pack_hooks(pack_id)
	var clamped_idx: int = clampi(hook_index, 0, maxi(hooks.size() - 1, 0))
	var changed: bool = (_selected_pack != pack_id) or (_selected_hook_idx != clamped_idx)
	_selected_pack = pack_id
	_selected_hook_idx = clamped_idx
	if _main_vbox != null:
		_refresh_selection_visuals(false)
	if changed:
		_play_ui_cue("FOLEY_PAPER_FOLD_CREASE")
		note_selected.emit(pack_id)


## 按 n2_option 标识（如 "L1_2"、"L2_1"）切换当前或对应生活包的日常细句。
func select_n2_option(n2_option_id: String) -> void:
	var target: String = n2_option_id.strip_edges()
	if target.is_empty():
		return
	for pid: String in PACK_ORDER:
		var hooks: Array[Dictionary] = _get_pack_hooks(pid)
		for idx: int in range(hooks.size()):
			if str(hooks[idx].get("n2_option", "")) == target:
				_selected_pack = pid
				_selected_hook_idx = idx
				if _main_vbox != null:
					_refresh_selection_visuals(false)
				_play_ui_cue("UI_BUTTON_WOOD_CLICK")
				return


## 随时切换桌角称谓角标（"TA" | "她" | "他"），不打断当前便签阅读流程。
func set_pronoun(pronoun: String, play_sound: bool = true) -> void:
	var normalized: String = pronoun.strip_edges()
	if not (normalized in PRONOUN_OPTIONS):
		normalized = DEFAULT_PRONOUN
	var changed: bool = (_selected_pronoun != normalized)
	_selected_pronoun = normalized
	if _main_vbox != null:
		_refresh_pronoun_buttons()
	if changed:
		if play_sound:
			_play_ui_cue("UI_BUTTON_WOOD_CLICK")
		pronoun_changed.emit(_selected_pronoun)


func get_pronoun() -> String:
	return _selected_pronoun


## 获取当前选择快照（若尚未夹起便签则以中立 L2 预览返回，不触发完成信号）。
func get_current_selection() -> Dictionary:
	var pack_id: String = _selected_pack if (_selected_pack in PACK_ORDER) else DEFAULT_SKIP_PACK
	return _build_selection_payload(pack_id, _selected_hook_idx, _selected_pronoun, _selected_pack == "")


## 确认提交当前选中的便签与称谓，发出 onboarding_completed(selection)。
func confirm_selection() -> Dictionary:
	var pack_id: String = _selected_pack if (_selected_pack in PACK_ORDER) else DEFAULT_SKIP_PACK
	var payload: Dictionary = _build_selection_payload(pack_id, _selected_hook_idx, _selected_pronoun, false)
	_play_ui_cue("FOLEY_PAPER_FOLD_CREASE")
	onboarding_completed.emit(payload.duplicate(true))
	return payload


## 「先不选，直接开始」跳过入口：默认中立 L2 + TA，发出 onboarding_completed(selection)。
func skip_onboarding() -> Dictionary:
	_selected_pack = DEFAULT_SKIP_PACK
	_selected_hook_idx = 0
	_selected_pronoun = DEFAULT_PRONOUN
	if _main_vbox != null:
		_refresh_pronoun_buttons()
	var payload: Dictionary = _build_selection_payload(DEFAULT_SKIP_PACK, 0, DEFAULT_PRONOUN, true)
	_play_ui_cue("UI_BUTTON_WOOD_CLICK")
	onboarding_completed.emit(payload.duplicate(true))
	return payload


## 响应式更新字号缩放（1.0 / 1.2 / 1.35）、高对比度、色盲双编码、减动效与单手点击无障碍配置。
func apply_settings(settings: Dictionary) -> void:
	if settings.has("font_scale"):
		var raw_scale: float = float(settings.get("font_scale", 1.0))
		if raw_scale >= 1.30:
			_font_scale = 1.35
		elif raw_scale >= 1.15:
			_font_scale = 1.2
		else:
			_font_scale = 1.0
	if settings.has("high_contrast"):
		_high_contrast = bool(settings.get("high_contrast", false))
	if settings.has("colorblind_dual_encoding"):
		_colorblind_dual = bool(settings.get("colorblind_dual_encoding", false))
	if settings.has("reduced_motion"):
		_reduced_motion = bool(settings.get("reduced_motion", false))
	if settings.has("tap_replace_drag"):
		_tap_replace_drag = bool(settings.get("tap_replace_drag", false))

	if _main_vbox != null:
		_apply_theme_and_styles()
		_refresh_notes_content()
		_refresh_selection_visuals(true)


## 同步 5 相环境光影底衬氛围（"night" | "lamp" | "overcast" | "dusk" | "morning"）。
func set_light_phase(phase_id: String) -> void:
	_phase_id = phase_id if phase_id in ArtPaletteTokens.PHASES else "lamp"
	if _main_vbox != null:
		_apply_theme_and_styles()


# ==================== 资源与数据安全加载 ====================

func _load_resources_safely() -> void:
	if ResourceLoader.exists(PAPER_FONT_PATH):
		var font_res: Resource = load(PAPER_FONT_PATH)
		if font_res is Font:
			_paper_font = font_res as Font

	if ResourceLoader.exists(PAPER_TILE_PATH):
		var tile_res: Resource = load(PAPER_TILE_PATH)
		if tile_res is Texture2D:
			_paper_tile_tex = tile_res as Texture2D

	_doodle_textures.clear()
	for pack_id: String in PACK_ORDER:
		var tex_path: String = str(PACK_DOODLE_PATHS.get(pack_id, ""))
		if not tex_path.is_empty() and ResourceLoader.exists(tex_path):
			var tex_res: Resource = load(tex_path)
			if tex_res is Texture2D:
				_doodle_textures[pack_id] = tex_res as Texture2D


func _load_localization_safely() -> void:
	_loc_strings = FALLBACK_STRINGS.duplicate(true)
	var ledger: Node = _get_soul_ledger()
	if ledger != null:
		var cfg: Variant = ledger.get("config")
		if cfg != null and cfg is Object and (cfg as Object).has_method("get_table"):
			var loc_tbl: Variant = (cfg as Object).call("get_table", "localization_zh")
			if loc_tbl is Dictionary and not (loc_tbl as Dictionary).is_empty():
				_merge_localization_dict(loc_tbl as Dictionary)
				return

	if not FileAccess.file_exists(LOCALIZATION_ZH_PATH):
		return
	var f: FileAccess = FileAccess.open(LOCALIZATION_ZH_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		_merge_localization_dict(parsed as Dictionary)


func _merge_localization_dict(raw: Dictionary) -> void:
	var strings_var: Variant = raw.get("strings", raw)
	if not (strings_var is Dictionary):
		return
	var strings_dict: Dictionary = strings_var as Dictionary
	for k: Variant in strings_dict.keys():
		var ks: String = str(k)
		if ks.begins_with("onboarding.") and strings_dict[k] is String:
			var val: String = str(strings_dict[k]).strip_edges()
			if not val.is_empty():
				_loc_strings[ks] = val


func _load_life_packs_safely() -> void:
	_packs_data = FALLBACK_LIFE_PACKS.duplicate(true)

	var loaded_root: Dictionary = {}
	var ledger: Node = _get_soul_ledger()
	if ledger != null:
		var cfg: Variant = ledger.get("config")
		if cfg != null and cfg is Object and (cfg as Object).has_method("get_table"):
			var tbl: Variant = (cfg as Object).call("get_table", "life_packs")
			if tbl is Dictionary:
				loaded_root = tbl as Dictionary

	if loaded_root.is_empty() and FileAccess.file_exists(LIFE_PACKS_JSON_PATH):
		var f: FileAccess = FileAccess.open(LIFE_PACKS_JSON_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Dictionary:
				loaded_root = parsed as Dictionary

	var packs_var: Variant = loaded_root.get("life_packs", {})
	if not (packs_var is Dictionary):
		return
	var packs_dict: Dictionary = packs_var as Dictionary

	for pack_id: String in PACK_ORDER:
		var raw_pack: Variant = packs_dict.get(pack_id, null)
		if not (raw_pack is Dictionary):
			continue
		var pdict: Dictionary = raw_pack as Dictionary
		var raw_hooks: Variant = pdict.get("note_hooks", [])
		if not (raw_hooks is Array):
			continue
		var parsed_hooks: Array[Dictionary] = []
		for item: Variant in (raw_hooks as Array):
			if not (item is Dictionary):
				continue
			var h: Dictionary = item as Dictionary
			var snippet: String = str(h.get("snippet_zh", "")).strip_edges()
			var n2_opt: String = str(h.get("n2_option", "")).strip_edges()
			if snippet.is_empty() or n2_opt.is_empty():
				continue
			parsed_hooks.append({
				"hook_id": str(h.get("hook_id", "HOOK_%s" % n2_opt)),
				"n2_option": n2_opt,
				"snippet_zh": snippet,
				"unlocks_fact": str(h.get("unlocks_fact", "")),
			})
		if not parsed_hooks.is_empty():
			_packs_data[pack_id] = {
				"pack_id": pack_id,
				"note_hooks": parsed_hooks,
			}


func _sync_initial_settings_from_ledger() -> void:
	var ledger: Node = _get_soul_ledger()
	if ledger == null:
		return
	var settings_obj: Variant = ledger.get("settings")
	if settings_obj != null and settings_obj is Object and (settings_obj as Object).has_method("get_all"):
		var all_settings: Variant = (settings_obj as Object).call("get_all")
		if all_settings is Dictionary:
			apply_settings(all_settings as Dictionary)


# ==================== 界面构建 ====================

func _build_ui() -> void:
	# 1. 柔和暖木暗幕（透出书桌轮廓，杜绝冰冷黑灰弹窗）
	_backdrop = ColorRect.new()
	_backdrop.name = "DeskCornerBackdrop"
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	# 2. SafeArea 外边距容器（兼容 1280x720 及 1.35x 大字缩放不贴边、不裁切）
	_outer_margin = MarginContainer.new()
	_outer_margin.name = "SafeOuterMargin"
	_outer_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_outer_margin)

	# 3. 书桌一角棉纸桌垫主体
	_desk_sheet = PanelContainer.new()
	_desk_sheet.name = "DeskCottonBlotter"
	_desk_sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_desk_sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_outer_margin.add_child(_desk_sheet)

	var sheet_overlay_holder := Control.new()
	sheet_overlay_holder.name = "PaperGrainHolder"
	sheet_overlay_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet_overlay_holder.clip_contents = true
	_desk_sheet.add_child(sheet_overlay_holder)

	_sheet_tile_overlay = TextureRect.new()
	_sheet_tile_overlay.name = "CottonTileGrain"
	_sheet_tile_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet_tile_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet_tile_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sheet_tile_overlay.stretch_mode = TextureRect.STRETCH_TILE
	if _paper_tile_tex != null:
		_sheet_tile_overlay.texture = _paper_tile_tex
	sheet_overlay_holder.add_child(_sheet_tile_overlay)

	_sheet_margin = MarginContainer.new()
	_sheet_margin.name = "SheetInnerMargin"
	_sheet_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sheet_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_desk_sheet.add_child(_sheet_margin)

	_main_vbox = VBoxContainer.new()
	_main_vbox.name = "OnboardingLayoutVBox"
	_main_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sheet_margin.add_child(_main_vbox)

	_build_top_bar()
	_build_notes_spread()
	_build_detail_tray()
	_build_footer_bar()
	_wire_focus_neighbors()


func _build_top_bar() -> void:
	var top_bar := HBoxContainer.new()
	top_bar.name = "TopDeskHeader"
	top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.alignment = BoxContainer.ALIGNMENT_BEGIN
	top_bar.add_theme_constant_override("separation", 16)
	_main_vbox.add_child(top_bar)

	# 左侧桌边轻语（纯日常碎句语境，不展示分类标签）
	var title_vbox := VBoxContainer.new()
	title_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vbox.add_theme_constant_override("separation", 2)
	top_bar.add_child(title_vbox)

	_lead_label = Label.new()
	_lead_label.name = "DeskWhisperLead"
	_lead_label.text = _tr_local("onboarding.desk_lead")
	_lead_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_vbox.add_child(_lead_label)

	_sub_label = Label.new()
	_sub_label.name = "DeskWhisperSub"
	_sub_label.text = _tr_local("onboarding.desk_sub")
	_sub_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_vbox.add_child(_sub_label)

	# 右上桌角：极轻量 TA / 她 / 他 称谓角标选择器
	_pronoun_box = PanelContainer.new()
	_pronoun_box.name = "PronounCornerBadge"
	_pronoun_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_bar.add_child(_pronoun_box)

	var pronoun_margin := MarginContainer.new()
	pronoun_margin.add_theme_constant_override("margin_left", 10)
	pronoun_margin.add_theme_constant_override("margin_right", 8)
	pronoun_margin.add_theme_constant_override("margin_top", 5)
	pronoun_margin.add_theme_constant_override("margin_bottom", 5)
	_pronoun_box.add_child(pronoun_margin)

	var pronoun_hbox := HBoxContainer.new()
	pronoun_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	pronoun_hbox.add_theme_constant_override("separation", 6)
	pronoun_margin.add_child(pronoun_hbox)

	_pronoun_caption = Label.new()
	_pronoun_caption.name = "PronounCaption"
	_pronoun_caption.text = _tr_local("onboarding.pronoun_tag")
	pronoun_hbox.add_child(_pronoun_caption)

	_pronoun_buttons.clear()
	for p_opt: String in PRONOUN_OPTIONS:
		var p_btn := Button.new()
		p_btn.name = "PronounBtn_%s" % p_opt
		p_btn.toggle_mode = true
		p_btn.focus_mode = Control.FOCUS_ALL
		p_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		p_btn.custom_minimum_size = Vector2(44.0, 30.0)
		p_btn.pressed.connect(_on_pronoun_button_pressed.bind(p_opt))
		pronoun_hbox.add_child(p_btn)
		_pronoun_buttons[p_opt] = p_btn


func _build_notes_spread() -> void:
	_notes_hbox = HBoxContainer.new()
	_notes_hbox.name = "FourStickyNotesSpread"
	_notes_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notes_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_notes_hbox.add_theme_constant_override("separation", 14)
	_main_vbox.add_child(_notes_hbox)

	_note_slots.clear()
	# 微错落顶部留白模拟手工摊开在书桌一角的自然呼吸感（不旋转容器，保证文字渲染锐利无锯齿且零裁切）
	var stagger_offsets: Array[int] = [0, 8, 2, 10]

	for idx: int in range(PACK_ORDER.size()):
		var pack_id: String = PACK_ORDER[idx]
		var col_holder := VBoxContainer.new()
		col_holder.name = "NoteColumn_%s" % pack_id
		col_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col_holder.add_theme_constant_override("separation", 0)
		_notes_hbox.add_child(col_holder)

		var top_spacer := Control.new()
		top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_spacer.custom_minimum_size = Vector2(0.0, float(stagger_offsets[idx]))
		col_holder.add_child(top_spacer)

		var card_btn := Button.new()
		card_btn.name = "StickyNote_%s" % pack_id
		card_btn.toggle_mode = true
		card_btn.focus_mode = Control.FOCUS_ALL
		card_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card_btn.clip_contents = false
		col_holder.add_child(card_btn)

		var bottom_spacer := Control.new()
		bottom_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bottom_spacer.custom_minimum_size = Vector2(0.0, float(10 - stagger_offsets[idx]))
		col_holder.add_child(bottom_spacer)

		var card_margin := MarginContainer.new()
		card_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		card_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_margin.add_theme_constant_override("margin_left", 16)
		card_margin.add_theme_constant_override("margin_right", 16)
		card_margin.add_theme_constant_override("margin_top", 16)
		card_margin.add_theme_constant_override("margin_bottom", 14)
		card_btn.add_child(card_margin)

		var card_vbox := VBoxContainer.new()
		card_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card_vbox.add_theme_constant_override("separation", 8)
		card_margin.add_child(card_vbox)

		# 配图画框（安全加载 note_doodle_*.png，缺失时自动回退手绘钢笔淡彩矢量插画）
		var art_center := CenterContainer.new()
		art_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_vbox.add_child(art_center)

		var art_frame := PanelContainer.new()
		art_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_frame.custom_minimum_size = Vector2(118.0, 118.0)
		art_center.add_child(art_frame)

		var tex_rect := TextureRect.new()
		tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tex_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
		art_frame.add_child(tex_rect)

		var fallback_doodle := _ProceduralDoodle.new(str(PACK_DOODLE_KINDS.get(pack_id, "noodles")))
		art_frame.add_child(fallback_doodle)

		if _doodle_textures.has(pack_id):
			tex_rect.texture = _doodle_textures[pack_id] as Texture2D
			tex_rect.visible = true
			fallback_doodle.visible = false
		else:
			tex_rect.visible = false
			fallback_doodle.visible = true

		# 主日常碎句（仅呈现桌边手写碎句，不带分类头衔）
		var primary_snippet := Label.new()
		primary_snippet.name = "PrimarySnippet"
		primary_snippet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		primary_snippet.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		primary_snippet.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		primary_snippet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_vbox.add_child(primary_snippet)

		# 第二句轻铅笔旁注碎句
		var secondary_snippet := Label.new()
		secondary_snippet.name = "SecondarySnippet"
		secondary_snippet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		secondary_snippet.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		secondary_snippet.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		secondary_snippet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_vbox.add_child(secondary_snippet)

		var flex_spacer := Control.new()
		flex_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flex_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card_vbox.add_child(flex_spacer)

		# 底部极轻夹纸状态角注
		var pin_status := Label.new()
		pin_status.name = "PinStatusHint"
		pin_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pin_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		card_vbox.add_child(pin_status)

		# 顶层手绘曲别针 + 右下折角 + 信笺横线叠加层
		var overlay := _StickyNoteOverlay.new()
		card_btn.add_child(overlay)

		card_btn.pressed.connect(_on_note_card_pressed.bind(pack_id))
		card_btn.mouse_entered.connect(_on_note_card_hover.bind(pack_id, true))
		card_btn.mouse_exited.connect(_on_note_card_hover.bind(pack_id, false))
		card_btn.focus_entered.connect(_on_note_card_focus.bind(pack_id, true))
		card_btn.focus_exited.connect(_on_note_card_focus.bind(pack_id, false))

		_note_slots[pack_id] = {
			"button": card_btn,
			"top_spacer": top_spacer,
			"bottom_spacer": bottom_spacer,
			"card_margin": card_margin,
			"art_frame": art_frame,
			"tex_rect": tex_rect,
			"fallback_doodle": fallback_doodle,
			"primary_label": primary_snippet,
			"secondary_label": secondary_snippet,
			"pin_label": pin_status,
			"overlay": overlay,
		}


func _build_detail_tray() -> void:
	_detail_panel = PanelContainer.new()
	_detail_panel.name = "ExpandedN2DetailTray"
	_detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_panel.custom_minimum_size = Vector2(0.0, 84.0)
	_main_vbox.add_child(_detail_panel)

	var tray_margin := MarginContainer.new()
	tray_margin.add_theme_constant_override("margin_left", 16)
	tray_margin.add_theme_constant_override("margin_right", 16)
	tray_margin.add_theme_constant_override("margin_top", 10)
	tray_margin.add_theme_constant_override("margin_bottom", 10)
	_detail_panel.add_child(tray_margin)

	_detail_idle_label = Label.new()
	_detail_idle_label.name = "DetailIdleHint"
	_detail_idle_label.text = _tr_local("onboarding.detail_idle")
	_detail_idle_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_idle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_detail_idle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tray_margin.add_child(_detail_idle_label)

	_detail_active_box = VBoxContainer.new()
	_detail_active_box.name = "DetailActiveOptionsBox"
	_detail_active_box.visible = false
	_detail_active_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_active_box.add_theme_constant_override("separation", 6)
	tray_margin.add_child(_detail_active_box)

	_detail_prompt_label = Label.new()
	_detail_prompt_label.name = "DetailPromptLabel"
	_detail_prompt_label.text = _tr_local("onboarding.detail_prompt")
	_detail_prompt_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_active_box.add_child(_detail_prompt_label)

	_detail_options_hbox = HBoxContainer.new()
	_detail_options_hbox.name = "N2OptionsRow"
	_detail_options_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_options_hbox.add_theme_constant_override("separation", 12)
	_detail_active_box.add_child(_detail_options_hbox)

	_n2_buttons.clear()
	for idx: int in range(2):
		var opt_btn := Button.new()
		opt_btn.name = "N2OptionBtn_%d" % idx
		opt_btn.toggle_mode = true
		opt_btn.focus_mode = Control.FOCUS_ALL
		opt_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		opt_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		opt_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		opt_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		opt_btn.pressed.connect(_on_n2_option_button_pressed.bind(idx))
		_detail_options_hbox.add_child(opt_btn)
		_n2_buttons.append(opt_btn)


func _build_footer_bar() -> void:
	var footer_bar := HBoxContainer.new()
	footer_bar.name = "BottomActionFooter"
	footer_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	footer_bar.add_theme_constant_override("separation", 14)
	_main_vbox.add_child(footer_bar)

	_skip_btn = Button.new()
	_skip_btn.name = "SkipNeutralStartBtn"
	_skip_btn.focus_mode = Control.FOCUS_ALL
	_skip_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_skip_btn.text = _tr_local("onboarding.skip_btn")
	_skip_btn.pressed.connect(_on_skip_button_pressed)
	footer_bar.add_child(_skip_btn)

	_nav_hint_label = Label.new()
	_nav_hint_label.name = "KeyboardTapNavHint"
	_nav_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nav_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nav_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer_bar.add_child(_nav_hint_label)

	_confirm_btn = Button.new()
	_confirm_btn.name = "ConfirmNoteStartBtn"
	_confirm_btn.focus_mode = Control.FOCUS_ALL
	_confirm_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_confirm_btn.pressed.connect(_on_confirm_button_pressed)
	footer_bar.add_child(_confirm_btn)


func _wire_focus_neighbors() -> void:
	# 4 张便签左右循环与上下焦点可达（Tab + 方向键双畅通）
	for i: int in range(PACK_ORDER.size()):
		var cur_id: String = PACK_ORDER[i]
		var prev_id: String = PACK_ORDER[(i + PACK_ORDER.size() - 1) % PACK_ORDER.size()]
		var next_id: String = PACK_ORDER[(i + 1) % PACK_ORDER.size()]
		var cur_btn: Button = (_note_slots[cur_id] as Dictionary)["button"] as Button
		var prev_btn: Button = (_note_slots[prev_id] as Dictionary)["button"] as Button
		var next_btn: Button = (_note_slots[next_id] as Dictionary)["button"] as Button
		cur_btn.focus_neighbor_left = cur_btn.get_path_to(prev_btn)
		cur_btn.focus_neighbor_right = cur_btn.get_path_to(next_btn)


func _grab_initial_focus() -> void:
	if not is_inside_tree() or not visible:
		return
	var target_pack: String = _selected_pack if (_selected_pack in PACK_ORDER) else "L1"
	_focus_note_card(target_pack)


func _focus_note_card(pack_id: String) -> void:
	if not _note_slots.has(pack_id):
		return
	var slot: Dictionary = _note_slots[pack_id] as Dictionary
	var btn: Button = slot.get("button", null) as Button
	if btn != null and btn.is_inside_tree() and btn.visible:
		btn.grab_focus()


# ==================== 样式、主题与大字缩放 ====================

func _scaled_px(base_px: int) -> int:
	return int(roundf(float(base_px) * _font_scale))


func _apply_theme_and_styles() -> void:
	# 若并行产出的 EditorialTheme 已落位则安全复用其基础 Theme，再叠加便签专属手工纸墨样式
	if ResourceLoader.exists(EDITORIAL_THEME_PATH):
		var theme_script: Variant = load(EDITORIAL_THEME_PATH)
		if theme_script != null and theme_script is Object:
			var ts_obj: Object = theme_script as Object
			if ts_obj.has_method("build_theme"):
				var built: Variant = ts_obj.call("build_theme", _font_scale, _high_contrast, _phase_id)
				if built is Theme:
					theme = built as Theme

	var phase_tokens: Dictionary = ArtPaletteTokens.phase(_phase_id)
	if _high_contrast:
		phase_tokens = ArtPaletteTokens.high_contrast(phase_tokens)

	var bg_base: Color = phase_tokens.get("bg", Color("1B1613")) as Color
	var backdrop_col: Color = bg_base.darkened(0.28)
	backdrop_col.a = 0.94 if _high_contrast else 0.80
	_backdrop.color = backdrop_col

	var is_large: bool = _font_scale >= 1.30
	var outer_h: int = 18 if is_large else 28
	var outer_v: int = 10 if is_large else 18
	_outer_margin.add_theme_constant_override("margin_left", outer_h)
	_outer_margin.add_theme_constant_override("margin_right", outer_h)
	_outer_margin.add_theme_constant_override("margin_top", outer_v)
	_outer_margin.add_theme_constant_override("margin_bottom", outer_v)

	var inner_h: int = 18 if is_large else 24
	var inner_v: int = 12 if is_large else 18
	_sheet_margin.add_theme_constant_override("margin_left", inner_h)
	_sheet_margin.add_theme_constant_override("margin_right", inner_h)
	_sheet_margin.add_theme_constant_override("margin_top", inner_v)
	_sheet_margin.add_theme_constant_override("margin_bottom", inner_v)
	_main_vbox.add_theme_constant_override("separation", 10 if is_large else 12)

	var ink_main: Color = COL_INK_HC if _high_contrast else COL_INK_PRIMARY
	var ink_sub: Color = COL_INK_HC if _high_contrast else COL_INK_WALNUT
	var ink_muted: Color = COL_INK_PRIMARY if _high_contrast else COL_INK_MUTED
	var sheet_bg: Color = COL_PAPER_HC if _high_contrast else COL_PAPER_SHEET
	var brass_border: Color = COL_INK_PRIMARY if _high_contrast else COL_BRASS_LINE

	# 桌垫主容器样式
	var sheet_style := StyleBoxFlat.new()
	sheet_style.bg_color = sheet_bg
	sheet_style.border_color = brass_border
	sheet_style.set_border_width_all(2 if _high_contrast else 1)
	sheet_style.set_corner_radius_all(8)
	sheet_style.shadow_color = Color(0.06, 0.04, 0.02, 0.34 if not _high_contrast else 0.50)
	sheet_style.shadow_size = 18
	sheet_style.shadow_offset = Vector2(0.0, 6.0)
	_desk_sheet.add_theme_stylebox_override("panel", sheet_style)

	_sheet_tile_overlay.visible = (_paper_tile_tex != null) and (not _high_contrast)
	_sheet_tile_overlay.modulate = Color(1.0, 0.98, 0.94, 0.07)

	# 顶部文案字号与对比度（>= 14:1 AAA）
	_style_label(_lead_label, _scaled_px(19), ink_main)
	_style_label(_sub_label, _scaled_px(13), ink_sub)

	# 桌角称谓角标容器
	var pronoun_panel_style := StyleBoxFlat.new()
	pronoun_panel_style.bg_color = COL_PAPER_HC if _high_contrast else COL_PAPER_CARD
	pronoun_panel_style.border_color = COL_BRASS_DEEP if not _high_contrast else COL_INK_HC
	pronoun_panel_style.set_border_width_all(2 if _high_contrast else 1)
	pronoun_panel_style.set_corner_radius_all(6)
	_pronoun_box.add_theme_stylebox_override("panel", pronoun_panel_style)
	_style_label(_pronoun_caption, _scaled_px(13), ink_sub)
	_refresh_pronoun_buttons()

	# 4 张日常便签响应式卡片尺寸与配图画框
	var art_side: float = 96.0 if is_large else (108.0 if _font_scale >= 1.15 else 120.0)
	var stagger_offsets: Array[int] = [0, 8, 2, 10]
	for idx: int in range(PACK_ORDER.size()):
		var pack_id: String = PACK_ORDER[idx]
		var slot: Dictionary = _note_slots[pack_id] as Dictionary
		var top_sp: Control = slot["top_spacer"] as Control
		var bot_sp: Control = slot["bottom_spacer"] as Control
		var stag: int = 0 if (_reduced_motion or is_large) else stagger_offsets[idx]
		top_sp.custom_minimum_size = Vector2(0.0, float(stag))
		bot_sp.custom_minimum_size = Vector2(0.0, float(maxi(0, (0 if (_reduced_motion or is_large) else 10) - stag)))

		var cm: MarginContainer = slot["card_margin"] as MarginContainer
		var pad_h: int = 12 if is_large else 16
		var pad_v: int = 12 if is_large else 15
		cm.add_theme_constant_override("margin_left", pad_h)
		cm.add_theme_constant_override("margin_right", pad_h)
		cm.add_theme_constant_override("margin_top", pad_v)
		cm.add_theme_constant_override("margin_bottom", pad_v - 2)

		var art_frame: PanelContainer = slot["art_frame"] as PanelContainer
		art_frame.custom_minimum_size = Vector2(art_side, art_side)
		var art_style := StyleBoxFlat.new()
		art_style.bg_color = Color("FAF5EB") if not _high_contrast else COL_PAPER_HC
		art_style.border_color = Color(COL_BRASS_LINE.r, COL_BRASS_LINE.g, COL_BRASS_LINE.b, 0.45)
		art_style.set_border_width_all(1)
		art_style.set_corner_radius_all(4)
		art_frame.add_theme_stylebox_override("panel", art_style)

		var p_lbl: Label = slot["primary_label"] as Label
		var s_lbl: Label = slot["secondary_label"] as Label
		var pin_lbl: Label = slot["pin_label"] as Label
		_style_label(p_lbl, _scaled_px(16), ink_main)
		_style_label(s_lbl, _scaled_px(13), ink_sub)
		_style_label(pin_lbl, _scaled_px(12), ink_muted)

		var overlay: _StickyNoteOverlay = slot["overlay"] as _StickyNoteOverlay
		overlay.high_contrast = _high_contrast
		overlay.dual_encode = _colorblind_dual
		overlay.brass_color = COL_BRASS_DEEP if _high_contrast else COL_BRASS_LINE
		overlay.cinnabar_color = COL_CINNABAR_PRESSED if _high_contrast else COL_CINNABAR_ACCENT
		overlay.paper_color = COL_PAPER_HC if _high_contrast else COL_PAPER_CARD_ACTIVE
		overlay.ink_color = ink_main
		overlay.queue_redraw()

	# 展开式 n2_option 日常细句托盘
	_detail_panel.custom_minimum_size = Vector2(0.0, 96.0 if is_large else 82.0)
	var tray_style := StyleBoxFlat.new()
	tray_style.bg_color = COL_PAPER_HC if _high_contrast else COL_PAPER_TRAY
	tray_style.border_color = COL_BRASS_DEEP if _high_contrast else COL_BRASS_LINE
	tray_style.set_border_width_all(2 if _high_contrast else 1)
	tray_style.set_corner_radius_all(6)
	_detail_panel.add_theme_stylebox_override("panel", tray_style)

	_style_label(_detail_idle_label, _scaled_px(14), ink_sub)
	_style_label(_detail_prompt_label, _scaled_px(13), ink_sub)

	# 底部按钮与导航提示
	_nav_hint_label.text = _tr_local("onboarding.nav_hint_tap" if _tap_replace_drag else "onboarding.nav_hint")
	_style_label(_nav_hint_label, _scaled_px(12), ink_muted)

	_apply_ghost_paper_button_style(_skip_btn, _scaled_px(14), Vector2(168.0, 42.0 if not is_large else 48.0))
	_apply_cinnabar_primary_button_style(_confirm_btn, _scaled_px(15), Vector2(216.0, 42.0 if not is_large else 48.0))


func _style_label(lbl: Label, px_size: int, col: Color) -> void:
	if lbl == null:
		return
	if _paper_font != null:
		lbl.add_theme_font_override("font", _paper_font)
	lbl.add_theme_font_size_override("font_size", px_size)
	lbl.add_theme_color_override("font_color", col)


func _make_button_box(bg: Color, border: Color, border_px: int, radius: int = 6, pad_h: int = 14, pad_v: int = 7) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_px)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_v)
	sb.content_margin_bottom = float(pad_v)
	return sb


func _apply_ghost_paper_button_style(btn: Button, px_size: int, min_sz: Vector2) -> void:
	if btn == null:
		return
	btn.custom_minimum_size = min_sz
	if _paper_font != null:
		btn.add_theme_font_override("font", _paper_font)
	btn.add_theme_font_size_override("font_size", px_size)

	var ink: Color = COL_INK_HC if _high_contrast else COL_INK_PRIMARY
	var paper_n: Color = COL_PAPER_HC if _high_contrast else COL_PAPER_CARD
	var paper_h: Color = COL_PAPER_CARD_ACTIVE if not _high_contrast else Color("F5EFE2")
	var border_n: Color = COL_INK_HC if _high_contrast else COL_BRASS_DEEP
	var bw: int = 2 if _high_contrast else 1

	btn.add_theme_color_override("font_color", ink)
	btn.add_theme_color_override("font_hover_color", ink)
	btn.add_theme_color_override("font_pressed_color", ink)
	btn.add_theme_color_override("font_focus_color", ink)

	btn.add_theme_stylebox_override("normal", _make_button_box(paper_n, border_n, bw))
	btn.add_theme_stylebox_override("hover", _make_button_box(paper_h, COL_CINNABAR_ACCENT, maxi(bw, 1)))
	btn.add_theme_stylebox_override("pressed", _make_button_box(COL_PAPER_TRAY, COL_CINNABAR_PRESSED, 2))
	btn.add_theme_stylebox_override("focus", _make_button_box(paper_h, COL_CINNABAR_ACCENT if not _high_contrast else COL_INK_HC, 2))


func _apply_cinnabar_primary_button_style(btn: Button, px_size: int, min_sz: Vector2) -> void:
	if btn == null:
		return
	btn.custom_minimum_size = min_sz
	if _paper_font != null:
		btn.add_theme_font_override("font", _paper_font)
	btn.add_theme_font_size_override("font_size", px_size)

	var bg_normal: Color = COL_CINNABAR_PRESSED if _high_contrast else COL_CINNABAR
	var bg_hover: Color = COL_CINNABAR if _high_contrast else COL_CINNABAR_HOVER
	var bg_pressed: Color = Color("6E1A11") if _high_contrast else COL_CINNABAR_PRESSED
	var fg_cream: Color = Color.WHITE if _high_contrast else COL_BUTTON_CREAM
	var disabled_ink: Color = COL_INK_PRIMARY if _high_contrast else COL_INK_MUTED
	var disabled_bg: Color = COL_PAPER_TRAY

	btn.add_theme_color_override("font_color", fg_cream)
	btn.add_theme_color_override("font_hover_color", fg_cream)
	btn.add_theme_color_override("font_pressed_color", fg_cream)
	btn.add_theme_color_override("font_focus_color", fg_cream)
	btn.add_theme_color_override("font_disabled_color", disabled_ink)

	btn.add_theme_stylebox_override("normal", _make_button_box(bg_normal, COL_CINNABAR_PRESSED, 1))
	btn.add_theme_stylebox_override("hover", _make_button_box(bg_hover, COL_BRASS_FOCUS, 1))
	btn.add_theme_stylebox_override("pressed", _make_button_box(bg_pressed, COL_CINNABAR_PRESSED, 2))
	btn.add_theme_stylebox_override("focus", _make_button_box(bg_hover, COL_BRASS_FOCUS if not _high_contrast else Color.WHITE, 2))
	btn.add_theme_stylebox_override("disabled", _make_button_box(disabled_bg, COL_BRASS_LINE, 1))


# ==================== 内容与交互态刷新 ====================

func _refresh_notes_content() -> void:
	for pack_id: String in PACK_ORDER:
		if not _note_slots.has(pack_id):
			continue
		var slot: Dictionary = _note_slots[pack_id] as Dictionary
		var hooks: Array[Dictionary] = _get_pack_hooks(pack_id)
		var lead_text: String = str(hooks[0].get("snippet_zh", "")) if hooks.size() > 0 else ""
		var second_text: String = str(hooks[1].get("snippet_zh", "")) if hooks.size() > 1 else ""

		var p_lbl: Label = slot["primary_label"] as Label
		var s_lbl: Label = slot["secondary_label"] as Label
		p_lbl.text = "「%s」" % lead_text
		s_lbl.text = "· %s" % second_text if not second_text.is_empty() else ""
		s_lbl.visible = not second_text.is_empty()


func _refresh_pronoun_buttons() -> void:
	var px_sz: int = _scaled_px(13)
	var min_w: float = 48.0 if _font_scale < 1.30 else 56.0
	var min_h: float = 30.0 if _font_scale < 1.30 else 36.0

	for p_opt: String in PRONOUN_OPTIONS:
		var btn: Button = _pronoun_buttons.get(p_opt, null) as Button
		if btn == null:
			continue
		var active: bool = (p_opt == _selected_pronoun)
		btn.set_pressed_no_signal(active)
		btn.custom_minimum_size = Vector2(min_w, min_h)
		if _paper_font != null:
			btn.add_theme_font_override("font", _paper_font)
		btn.add_theme_font_size_override("font_size", px_sz)

		if _colorblind_dual and active:
			btn.text = "● %s" % p_opt
		else:
			btn.text = p_opt

		if active:
			var bg_a: Color = COL_CINNABAR_PRESSED if _high_contrast else COL_CINNABAR
			var fg_a: Color = Color.WHITE if _high_contrast else COL_BUTTON_CREAM
			var box_a: StyleBoxFlat = _make_button_box(bg_a, COL_CINNABAR_PRESSED, 1, 5, 9, 3)
			var box_af: StyleBoxFlat = _make_button_box(bg_a, COL_BRASS_FOCUS if not _high_contrast else Color.WHITE, 2, 5, 9, 3)
			btn.add_theme_color_override("font_color", fg_a)
			btn.add_theme_color_override("font_hover_color", fg_a)
			btn.add_theme_color_override("font_pressed_color", fg_a)
			btn.add_theme_color_override("font_focus_color", fg_a)
			btn.add_theme_stylebox_override("normal", box_a)
			btn.add_theme_stylebox_override("hover", box_a)
			btn.add_theme_stylebox_override("pressed", box_a)
			btn.add_theme_stylebox_override("focus", box_af)
		else:
			var fg_i: Color = COL_INK_HC if _high_contrast else COL_INK_PRIMARY
			var bg_i: Color = COL_PAPER_HC if _high_contrast else COL_PAPER_SHEET
			var bg_ih: Color = COL_PAPER_CARD_ACTIVE
			var bd_i: Color = COL_INK_HC if _high_contrast else COL_BRASS_LINE
			btn.add_theme_color_override("font_color", fg_i)
			btn.add_theme_color_override("font_hover_color", fg_i)
			btn.add_theme_color_override("font_pressed_color", fg_i)
			btn.add_theme_color_override("font_focus_color", fg_i)
			btn.add_theme_stylebox_override("normal", _make_button_box(bg_i, bd_i, 1, 5, 9, 3))
			btn.add_theme_stylebox_override("hover", _make_button_box(bg_ih, COL_BRASS_DEEP, 1, 5, 9, 3))
			btn.add_theme_stylebox_override("pressed", _make_button_box(bg_ih, COL_CINNABAR_ACCENT, 1, 5, 9, 3))
			btn.add_theme_stylebox_override("focus", _make_button_box(bg_ih, COL_CINNABAR_ACCENT, 2, 5, 9, 3))


func _refresh_selection_visuals(instant: bool) -> void:
	var has_pack: bool = (_selected_pack in PACK_ORDER)
	var ink_main: Color = COL_INK_HC if _high_contrast else COL_INK_PRIMARY
	var ink_muted: Color = COL_INK_PRIMARY if _high_contrast else COL_INK_MUTED
	var active_cinnabar_ink: Color = COL_CINNABAR_PRESSED if _high_contrast else Color("8F281C")

	for pack_id: String in PACK_ORDER:
		if not _note_slots.has(pack_id):
			continue
		var slot: Dictionary = _note_slots[pack_id] as Dictionary
		var btn: Button = slot["button"] as Button
		var pin_lbl: Label = slot["pin_label"] as Label
		var p_lbl: Label = slot["primary_label"] as Label
		var s_lbl: Label = slot["secondary_label"] as Label
		var overlay: _StickyNoteOverlay = slot["overlay"] as _StickyNoteOverlay

		var selected: bool = (pack_id == _selected_pack)
		btn.set_pressed_no_signal(selected)
		overlay.is_selected = selected
		overlay.queue_redraw()

		_apply_note_card_style(btn, selected)

		var hooks: Array[Dictionary] = _get_pack_hooks(pack_id)
		var h0: String = str(hooks[0].get("snippet_zh", "")) if hooks.size() > 0 else ""
		var h1: String = str(hooks[1].get("snippet_zh", "")) if hooks.size() > 1 else ""
		if selected and _selected_hook_idx == 1 and not h1.is_empty():
			p_lbl.text = "「%s」" % h1
			s_lbl.text = "· %s" % h0
		else:
			p_lbl.text = "「%s」" % h0
			s_lbl.text = "· %s" % h1 if not h1.is_empty() else ""

		if selected:
			pin_lbl.text = "● %s" % _tr_local("onboarding.note_pin_active")
			pin_lbl.add_theme_color_override("font_color", active_cinnabar_ink)
			p_lbl.add_theme_color_override("font_color", ink_main)
		else:
			pin_lbl.text = "○ %s" % _tr_local("onboarding.note_pin_idle")
			pin_lbl.add_theme_color_override("font_color", ink_muted)
			p_lbl.add_theme_color_override("font_color", ink_main)

	# 刷新展开式 2 条 n2_option 细句区
	if not has_pack:
		_detail_idle_label.visible = true
		_detail_active_box.visible = false
	else:
		var was_hidden: bool = not _detail_active_box.visible
		_detail_idle_label.visible = false
		_detail_active_box.visible = true
		var hooks: Array[Dictionary] = _get_pack_hooks(_selected_pack)
		for idx: int in range(_n2_buttons.size()):
			var opt_btn: Button = _n2_buttons[idx]
			if idx < hooks.size():
				opt_btn.visible = true
				var snippet: String = str(hooks[idx].get("snippet_zh", ""))
				var opt_active: bool = (idx == _selected_hook_idx)
				opt_btn.set_pressed_no_signal(opt_active)
				opt_btn.text = ("%s  %s" % ["●" if opt_active else "○", snippet])
				_apply_n2_pill_style(opt_btn, opt_active)
			else:
				opt_btn.visible = false

		if was_hidden and not instant and not _reduced_motion and is_inside_tree():
			if _detail_tween != null and _detail_tween.is_valid():
				_detail_tween.kill()
			_detail_active_box.modulate.a = 0.0
			_detail_tween = create_tween()
			_detail_tween.tween_property(_detail_active_box, "modulate:a", 1.0, 0.16)
		else:
			_detail_active_box.modulate.a = 1.0

	# 确认主按钮状态
	_confirm_btn.disabled = not has_pack
	_confirm_btn.text = _tr_local("onboarding.confirm_ready" if has_pack else "onboarding.confirm_idle")
	_refresh_pronoun_buttons()


func _apply_note_card_style(btn: Button, selected: bool) -> void:
	var bg_normal: Color = (COL_PAPER_HC if _high_contrast else COL_PAPER_CARD_ACTIVE) if selected else (COL_PAPER_HC if _high_contrast else COL_PAPER_CARD)
	var bg_hover: Color = COL_PAPER_HC if _high_contrast else COL_PAPER_CARD_ACTIVE
	var border_col: Color = (COL_CINNABAR_PRESSED if _high_contrast else COL_CINNABAR_ACCENT) if selected else (COL_INK_HC if _high_contrast else COL_BRASS_LINE)
	var bw: int = (3 if _high_contrast else 2) if selected else (2 if _high_contrast else 1)

	var sb_normal := StyleBoxFlat.new()
	sb_normal.bg_color = bg_normal
	sb_normal.border_color = border_col
	sb_normal.set_border_width_all(bw)
	sb_normal.set_corner_radius_all(5)
	sb_normal.corner_radius_bottom_right = 2 if selected else 5
	sb_normal.shadow_color = Color(0.10, 0.06, 0.03, 0.22 if selected else 0.12)
	sb_normal.shadow_size = 12 if selected else 6
	sb_normal.shadow_offset = Vector2(0.0, 4.0 if selected else 2.0)

	var sb_hover: StyleBoxFlat = sb_normal.duplicate() as StyleBoxFlat
	sb_hover.bg_color = bg_hover
	sb_hover.border_color = COL_CINNABAR_ACCENT if selected else COL_BRASS_DEEP

	var sb_focus: StyleBoxFlat = sb_hover.duplicate() as StyleBoxFlat
	sb_focus.border_color = COL_INK_HC if _high_contrast else COL_CINNABAR_ACCENT
	sb_focus.set_border_width_all(maxi(bw, 2))

	btn.add_theme_stylebox_override("normal", sb_normal)
	btn.add_theme_stylebox_override("hover", sb_hover)
	btn.add_theme_stylebox_override("pressed", sb_normal)
	btn.add_theme_stylebox_override("focus", sb_focus)


func _apply_n2_pill_style(btn: Button, active: bool) -> void:
	var px_sz: int = _scaled_px(14)
	btn.custom_minimum_size = Vector2(0.0, 36.0 if _font_scale < 1.30 else 42.0)
	if _paper_font != null:
		btn.add_theme_font_override("font", _paper_font)
	btn.add_theme_font_size_override("font_size", px_sz)

	var ink: Color = COL_INK_HC if _high_contrast else COL_INK_PRIMARY
	var bg_col: Color = (COL_PAPER_HC if _high_contrast else COL_PAPER_CARD_ACTIVE) if active else (COL_PAPER_HC if _high_contrast else COL_PAPER_CARD)
	var bd_col: Color = (COL_CINNABAR_PRESSED if _high_contrast else COL_CINNABAR_ACCENT) if active else (COL_BRASS_DEEP if _high_contrast else COL_BRASS_LINE)
	var bw: int = 2 if (active or _high_contrast) else 1

	btn.add_theme_color_override("font_color", ink)
	btn.add_theme_color_override("font_hover_color", ink)
	btn.add_theme_color_override("font_pressed_color", ink)
	btn.add_theme_color_override("font_focus_color", ink)

	btn.add_theme_stylebox_override("normal", _make_button_box(bg_col, bd_col, bw, 5, 12, 5))
	btn.add_theme_stylebox_override("hover", _make_button_box(COL_PAPER_CARD_ACTIVE, COL_CINNABAR_ACCENT, bw, 5, 12, 5))
	btn.add_theme_stylebox_override("pressed", _make_button_box(COL_PAPER_CARD_ACTIVE, COL_CINNABAR_PRESSED, 2, 5, 12, 5))
	btn.add_theme_stylebox_override("focus", _make_button_box(COL_PAPER_CARD_ACTIVE, COL_CINNABAR_ACCENT if not _high_contrast else COL_INK_HC, 2, 5, 12, 5))


# ==================== 数据组装与回调 ====================

func _get_pack_hooks(pack_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pack_var: Variant = _packs_data.get(pack_id, FALLBACK_LIFE_PACKS.get(pack_id, {}))
	if pack_var is Dictionary:
		var hooks_var: Variant = (pack_var as Dictionary).get("note_hooks", [])
		if hooks_var is Array:
			for h: Variant in (hooks_var as Array):
				if h is Dictionary:
					out.append((h as Dictionary).duplicate(true))
	if out.is_empty():
		var fb_pack: Dictionary = FALLBACK_LIFE_PACKS.get(DEFAULT_SKIP_PACK, {}) as Dictionary
		for fb_h: Variant in (fb_pack.get("note_hooks", []) as Array):
			if fb_h is Dictionary:
				out.append((fb_h as Dictionary).duplicate(true))
	return out


func _build_selection_payload(pack_id: String, hook_idx: int, pronoun: String, is_skipped: bool) -> Dictionary:
	var valid_pack: String = pack_id if (pack_id in PACK_ORDER) else DEFAULT_SKIP_PACK
	var valid_pronoun: String = pronoun if (pronoun in PRONOUN_OPTIONS) else DEFAULT_PRONOUN
	var hooks: Array[Dictionary] = _get_pack_hooks(valid_pack)
	var idx: int = clampi(hook_idx, 0, maxi(hooks.size() - 1, 0))
	var chosen_hook: Dictionary = hooks[idx] if not hooks.is_empty() else {
		"hook_id": "HOOK_L2_1",
		"n2_option": "L2_1",
		"unlocks_fact": "fact_solo_living",
	}

	return {
		"life_pack": valid_pack,
		"n2_option": str(chosen_hook.get("n2_option", "%s_1" % valid_pack)),
		"pronoun": valid_pronoun,
		"unlocks_fact": str(chosen_hook.get("unlocks_fact", "")),
		"hook_id": str(chosen_hook.get("hook_id", "HOOK_%s_1" % valid_pack)),
		"skipped": is_skipped,
	}


func _tr_local(key: String) -> String:
	return str(_loc_strings.get(key, FALLBACK_STRINGS.get(key, key)))


func _on_note_card_pressed(pack_id: String) -> void:
	var already_this: bool = (_selected_pack == pack_id)
	var next_hook_idx: int = _selected_hook_idx if already_this else 0
	select_note(pack_id, next_hook_idx)
	# 若该便签已处于夹起状态，再次按 Enter/点击可将键盘焦点顺滑移向确认按钮，兼顾精细选句与快捷推进
	if already_this and _confirm_btn != null and not _confirm_btn.disabled:
		_confirm_btn.grab_focus()


func _on_note_card_hover(pack_id: String, hovered: bool) -> void:
	if not _note_slots.has(pack_id):
		return
	var overlay: _StickyNoteOverlay = (_note_slots[pack_id] as Dictionary)["overlay"] as _StickyNoteOverlay
	overlay.is_hovered = hovered
	overlay.queue_redraw()


func _on_note_card_focus(pack_id: String, focused: bool) -> void:
	if not _note_slots.has(pack_id):
		return
	var overlay: _StickyNoteOverlay = (_note_slots[pack_id] as Dictionary)["overlay"] as _StickyNoteOverlay
	overlay.is_focused = focused
	overlay.queue_redraw()


func _on_n2_option_button_pressed(hook_idx: int) -> void:
	if not (_selected_pack in PACK_ORDER):
		return
	_selected_hook_idx = maxi(hook_idx, 0)
	_refresh_selection_visuals(true)
	_play_ui_cue("UI_BUTTON_WOOD_CLICK")


func _on_pronoun_button_pressed(pronoun: String) -> void:
	set_pronoun(pronoun, true)


func _on_confirm_button_pressed() -> void:
	confirm_selection()


func _on_skip_button_pressed() -> void:
	skip_onboarding()


# ==================== EventBus & Autoload 安全桥接 ====================

func _get_event_bus() -> Node:
	return get_node_or_null("/root/EventBus") if is_inside_tree() else null


func _get_soul_ledger() -> Node:
	return get_node_or_null("/root/SoulLedger") if is_inside_tree() else null


func _get_audio_director() -> Node:
	return get_node_or_null("/root/AudioDirector") if is_inside_tree() else null


func _play_ui_cue(cue_id: String) -> void:
	var ad: Node = _get_audio_director()
	if ad != null:
		if ad.has_method("play_cue"):
			ad.call("play_cue", cue_id)
			return
		if ad.has_method("play"):
			ad.call("play", "paper_rustle" if cue_id == "FOLEY_PAPER_FOLD_CREASE" else "click")
			return
	var sfx_legacy: Node = get_node_or_null("/root/Sfx") if is_inside_tree() else null
	if sfx_legacy != null and sfx_legacy.has_method("play"):
		sfx_legacy.call("play", "click")


func _connect_event_bus() -> void:
	if _bus_connected:
		return
	var bus: Node = _get_event_bus()
	if bus == null:
		return
	if bus.has_signal("settings_changed") and not bus.is_connected("settings_changed", _on_bus_settings_changed):
		bus.connect("settings_changed", _on_bus_settings_changed)
	if bus.has_signal("light_phase_changed") and not bus.is_connected("light_phase_changed", _on_bus_light_phase_changed):
		bus.connect("light_phase_changed", _on_bus_light_phase_changed)
	_bus_connected = true


func _disconnect_event_bus() -> void:
	var bus: Node = _get_event_bus()
	if bus != null:
		if bus.has_signal("settings_changed") and bus.is_connected("settings_changed", _on_bus_settings_changed):
			bus.disconnect("settings_changed", _on_bus_settings_changed)
		if bus.has_signal("light_phase_changed") and bus.is_connected("light_phase_changed", _on_bus_light_phase_changed):
			bus.disconnect("light_phase_changed", _on_bus_light_phase_changed)
	_bus_connected = false


func _on_bus_settings_changed(settings: Dictionary) -> void:
	apply_settings(settings)


func _on_bus_light_phase_changed(phase: String, _duration: float) -> void:
	set_light_phase(phase)
