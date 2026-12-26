class_name CodexShelfUI
extends Control
## 零羞辱跨周目陈列图鉴与 6 种平权终幕铭牌展示页（v8.0.6）。
## 设计准则：
## 1. 零羞辱：绝不展示缺失率、完成百分比、差评或未达成警告；未见证项以温柔浅棉纸线框「留待某个夜晚」呈现。
## 2. 平权终幕：6 枚终幕铭牌同等规格、同等尊严并列陈列，无真假/好坏结局分级。
## 3. 纸墨工艺：暖棉纸 (#F7F1E5)、胡桃深墨 (#26211D / #4E3828)、细线黄铜 (#B89B6A / #8C7355)、朱砂印泥 (#B33727)，满足 WCAG AAA/AA。

signal back_requested
signal prop_selected(prop_id: String, prop_data: Dictionary)
signal plaque_selected(ending_id: String, plaque_data: Dictionary)
signal view_changed(view_mode: String)

const VIEW_PROPS := "props"
const VIEW_PLAQUES := "plaques"
const QUAD_ALL := "ALL"

const FONT_PATH := "res://assets/fonts/PaperDesk.ttf"
const EDITORIAL_THEME_PATH := "res://scripts/ui/editorial_theme.gd"
const PAPER_TILE_PATH := "res://assets/textures/editorial_2d/paper_cotton_tile.png"
const WAX_SEAL_ALPHA_PATH := "res://assets/textures/editorial_2d/wax_seal_emblem_alpha.png"
const WAX_SEAL_FALLBACK_PATH := "res://assets/textures/editorial_2d/wax_seal_emblem.png"
const POSTMARK_ALPHA_PATH := "res://assets/textures/editorial_2d/postmark_stamp_alpha.png"

const PROPS_CATALOG_PATH := "res://data/props_catalog.json"
const LIFE_PACKS_PATH := "res://data/life_packs.json"
const CONFLICT_ARCS_PATH := "res://data/conflict_arcs.json"
const LOCALIZATION_PATH := "res://data/localization_zh.json"

const QUAD_ORDER: Array[String] = [
	QUAD_ALL,
	"QUAD_DESK",
	"QUAD_WINDOW",
	"QUAD_KITCHEN_CORNER",
	"QUAD_SHELF",
]

const QUAD_FALLBACK_LABELS: Dictionary = {
	"ALL": "全部陈列",
	"QUAD_DESK": "书桌",
	"QUAD_WINDOW": "雨窗",
	"QUAD_KITCHEN_CORNER": "餐角",
	"QUAD_SHELF": "陈列架",
}

const QUAD_DUAL_GLYPHS: Dictionary = {
	"ALL": "◇",
	"QUAD_DESK": "▪",
	"QUAD_WINDOW": "▫",
	"QUAD_KITCHEN_CORNER": "●",
	"QUAD_SHELF": "▲",
}

const PROP_ORDER: Array[String] = [
	"prop_noodle_bowl",
	"prop_soup_bowl",
	"prop_phone",
	"prop_mug_warm",
	"prop_sticky_note",
	"prop_lamp_arm",
	"prop_chopsticks",
	"prop_wax_letter",
	"prop_thermos_bag",
	"prop_fridge_magnet",
	"prop_strawberry_box",
	"prop_garlic_jar",
	"prop_potted_sprout",
	"prop_rain_glass",
	"prop_alarm_clock",
	"prop_cat_figurine",
	"prop_polaroid_frame",
	"prop_transit_card",
	"prop_watch_band",
	"prop_medical_slip",
	"prop_draft_box",
	"prop_book_stack",
]

const PROP_ILLUSTRATION_PATHS: Dictionary = {
	"prop_noodle_bowl": "res://assets/textures/editorial_2d/polaroid_01_noodles_framed.png",
	"prop_soup_bowl": "res://assets/textures/editorial_2d/note_doodle_soup_alpha.png",
	"prop_mug_warm": "res://assets/textures/editorial_2d/polaroid_03_sunset_tea_framed.png",
	"prop_sticky_note": "res://assets/textures/editorial_2d/note_doodle_plant_alpha.png",
	"prop_chopsticks": "res://assets/textures/editorial_2d/note_doodle_noodles_alpha.png",
	"prop_wax_letter": "res://assets/textures/editorial_2d/wax_seal_emblem_alpha.png",
	"prop_potted_sprout": "res://assets/textures/editorial_2d/polaroid_04_morning_sprout_framed.png",
	"prop_rain_glass": "res://assets/textures/editorial_2d/note_doodle_umbrella_alpha.png",
	"prop_cat_figurine": "res://assets/textures/editorial_2d/polaroid_02_cat_framed.png",
	"prop_polaroid_frame": "res://assets/textures/editorial_2d/polaroid_03_sunset_tea_framed.png",
}

const FALLBACK_LIFE_PACKS: Dictionary = {
	"L1": "高校与轻关系",
	"L2": "独居与职场",
	"L3": "夹心与家庭",
	"L4": "照护与切碎时间",
	"L5": "退休与新日程",
	"L6": "中性日常",
}

const FALLBACK_PROPS: Dictionary = {
	"prop_noodle_bowl": {
		"prop_id": "prop_noodle_bowl",
		"name_zh": "粗瓷面碗",
		"quadrant": "QUAD_DESK",
		"unlock_node": "LVL_01",
		"life_packs": ["L1", "L2", "L3", "L4", "L5", "L6"],
		"reconcile_safe": true,
		"journal_text_zh": "先热了面，加了两个荷包蛋；没有等到忙完才坐下吃饭。",
	},
	"prop_soup_bowl": {
		"prop_id": "prop_soup_bowl",
		"name_zh": "留汤青釉碗",
		"quadrant": "QUAD_DESK",
		"unlock_node": "LVL_04",
		"life_packs": ["L1", "L2", "L3", "L4", "L5", "L6"],
		"reconcile_safe": true,
		"journal_text_zh": "锅里留了半碗热汤，旁边多摆了一只空碗。",
	},
	"prop_phone": {
		"prop_id": "prop_phone",
		"name_zh": "翻扣的手机",
		"quadrant": "QUAD_DESK",
		"unlock_node": "LVL_01",
		"life_packs": ["L1", "L2", "L3", "L4", "L5", "L6"],
		"reconcile_safe": true,
		"journal_text_zh": "把手机反扣在桌面，屏幕上那些还没想好怎么回的消息先放一会儿。",
	},
	"prop_mug_warm": {
		"prop_id": "prop_mug_warm",
		"name_zh": "温热陶瓷杯",
		"quadrant": "QUAD_DESK",
		"unlock_node": "LVL_03",
		"life_packs": ["L1", "L2", "L3", "L4", "L5", "L6"],
		"reconcile_safe": true,
		"journal_text_zh": "倒掉放凉的水，重新接了一杯温水放在手边。",
	},
	"prop_sticky_note": {
		"prop_id": "prop_sticky_note",
		"name_zh": "卷角便签",
		"quadrant": "QUAD_DESK",
		"unlock_node": "INT_01",
		"life_packs": ["L1", "L2", "L3", "L4", "L5", "L6"],
		"reconcile_safe": true,
		"journal_text_zh": "一周前随手划下的那一道弯，在冰箱角的旧便签上按原样留了下来。",
	},
	"prop_lamp_arm": {
		"prop_id": "prop_lamp_arm",
		"name_zh": "摇臂台灯",
		"quadrant": "QUAD_DESK",
		"unlock_node": "LVL_01",
		"life_packs": ["L1", "L2", "L3", "L4", "L5", "L6"],
		"reconcile_safe": true,
		"journal_text_zh": "台灯一直亮在桌角，光线暖了些，不催你写完什么。",
	},
	"prop_chopsticks": {
		"prop_id": "prop_chopsticks",
		"name_zh": "原木筷套",
		"quadrant": "QUAD_DESK",
		"unlock_node": "LVL_01",
		"life_packs": ["L1", "L2", "L3", "L4", "L5", "L6"],
		"reconcile_safe": true,
		"journal_text_zh": "拆开纸封，把筷子搁在了热面碗边。",
	},
	"prop_wax_letter": {
		"prop_id": "prop_wax_letter",
		"name_zh": "蜡封折笺",
		"quadrant": "QUAD_DESK",
		"unlock_node": "LVL_18",
		"life_packs": ["L1", "L2", "L3", "L4", "L5", "L6"],
		"reconcile_safe": true,
		"journal_text_zh": "落印成「我」，把这一页折好收进琥珀蜡封。",
	},
	"prop_thermos_bag": {
		"prop_id": "prop_thermos_bag",
		"name_zh": "保温袋",
		"quadrant": "QUAD_KITCHEN_CORNER",
		"unlock_node": "INT_02",
		"life_packs": ["L1", "L2", "L3", "L4", "L5", "L6"],
		"reconcile_safe": true,
		"journal_text_zh": "有人顺路提来一袋热饭，放在门边没有多说话。",
	},
	"prop_fridge_magnet": {
		"prop_id": "prop_fridge_magnet",
		"name_zh": "冰箱贴与菜谱纸",
		"quadrant": "QUAD_KITCHEN_CORNER",
		"unlock_node": "INT_02",
		"life_packs": ["L3", "L4", "L5"],
		"reconcile_safe": true,
		"journal_text_zh": "冰箱门上夹着写有土豆丝和热汤做法的便签纸。",
	},
	"prop_strawberry_box": {
		"prop_id": "prop_strawberry_box",
		"name_zh": "草莓纸盒",
		"quadrant": "QUAD_KITCHEN_CORNER",
		"unlock_node": "LVL_09",
		"life_packs": ["L1", "L2"],
		"reconcile_safe": true,
		"journal_text_zh": "反方向坐了三站地铁带回的一盒草莓，纸盒刚揭开。",
	},
	"prop_garlic_jar": {
		"prop_id": "prop_garlic_jar",
		"name_zh": "糖蒜玻璃罐",
		"quadrant": "QUAD_KITCHEN_CORNER",
		"unlock_node": "LVL_11",
		"life_packs": ["L2", "L5"],
		"reconcile_safe": false,
		"journal_text_zh": "玻璃罐里泡着糖蒜，是安全家庭线里留下的日常小菜。",
		"neutral_journal_text_zh": "玻璃罐里泡着糖蒜，是餐角留下的日常佐餐小菜。",
	},
	"prop_potted_sprout": {
		"prop_id": "prop_potted_sprout",
		"name_zh": "窗台绿植新芽",
		"quadrant": "QUAD_WINDOW",
		"unlock_node": "LVL_02",
		"life_packs": ["L1", "L2", "L3", "L4", "L5", "L6"],
		"reconcile_safe": true,
		"journal_text_zh": "窗台盆土里冒出了新芽，随着日历一页页翻过慢慢舒展开。",
	},
	"prop_rain_glass": {
		"prop_id": "prop_rain_glass",
		"name_zh": "雨夜窗玻璃痕",
		"quadrant": "QUAD_WINDOW",
		"unlock_node": "INT_01",
		"life_packs": ["L1", "L2", "L3", "L4", "L5", "L6"],
		"reconcile_safe": true,
		"journal_text_zh": "雨夜过去后，窗玻璃上的雾气被擦开了一角，晨光透了进来。",
	},
	"prop_alarm_clock": {
		"prop_id": "prop_alarm_clock",
		"name_zh": "静音小闹钟",
		"quadrant": "QUAD_WINDOW",
		"unlock_node": "LVL_05",
		"life_packs": ["L1", "L2"],
		"reconcile_safe": true,
		"journal_text_zh": "拨掉了刺耳的倒计时，把明早的闹钟调成轻声。",
	},
	"prop_cat_figurine": {
		"prop_id": "prop_cat_figurine",
		"name_zh": "橘白瓷猫",
		"quadrant": "QUAD_SHELF",
		"unlock_node": "LVL_03",
		"life_packs": ["L1", "L2", "L3", "L4", "L5", "L6"],
		"reconcile_safe": true,
		"journal_text_zh": "原本背对书桌的橘白瓷猫转了过来，面前多了一小碟清水。",
	},
	"prop_polaroid_frame": {
		"prop_id": "prop_polaroid_frame",
		"name_zh": "拍立得相框",
		"quadrant": "QUAD_SHELF",
		"unlock_node": "INT_03",
		"life_packs": ["L1", "L2", "L3", "L4", "L5", "L6"],
		"reconcile_safe": true,
		"journal_text_zh": "镜角夹着一张暖色调街景拍立得，不挂任何标签。",
	},
	"prop_transit_card": {
		"prop_id": "prop_transit_card",
		"name_zh": "地铁次卡 / 车钥匙",
		"quadrant": "QUAD_SHELF",
		"unlock_node": "LVL_08",
		"life_packs": ["L1", "L2", "L3"],
		"reconcile_safe": true,
		"journal_text_zh": "记着反方向多坐三站的路程，或者楼下车里多停的那十分钟。",
	},
	"prop_watch_band": {
		"prop_id": "prop_watch_band",
		"name_zh": "压力报警手表",
		"quadrant": "QUAD_SHELF",
		"unlock_node": "LVL_07",
		"life_packs": ["L2"],
		"reconcile_safe": true,
		"journal_text_zh": "把一直提示心率偏高的手表摘了下来，面朝下放在绒布盘里。",
	},
	"prop_medical_slip": {
		"prop_id": "prop_medical_slip",
		"name_zh": "空白紧急联系人/复查单",
		"quadrant": "QUAD_SHELF",
		"unlock_node": "INT_04",
		"life_packs": ["L2", "L4"],
		"reconcile_safe": true,
		"journal_text_zh": "复查单的紧急联系人一栏不再空着，用铅笔写了一位可靠朋友的名字。",
	},
	"prop_draft_box": {
		"prop_id": "prop_draft_box",
		"name_zh": "旧草稿纸盒",
		"quadrant": "QUAD_SHELF",
		"unlock_node": "LVL_13",
		"life_packs": ["L1", "L2", "L3", "L4", "L5", "L6"],
		"reconcile_safe": true,
		"journal_text_zh": "盒子里收着被剥离下来的旧客套和暂存折纸，不用强迫自己现在处理。",
	},
	"prop_book_stack": {
		"prop_id": "prop_book_stack",
		"name_zh": "精装书堆",
		"quadrant": "QUAD_SHELF",
		"unlock_node": "LVL_17",
		"life_packs": ["L1", "L2", "L3", "L4", "L5", "L6"],
		"reconcile_safe": true,
		"journal_text_zh": "书脊一本叠着一本，记录着走过的不同生活切片。",
	},
}

const FALLBACK_PLAQUES: Array[Dictionary] = [
	{
		"ending_id": "END_FIRM_BOUNDARY",
		"plaque_name_zh": "安全边界",
		"title_zh": "门外的风，停在门外",
		"note_zh": "把消耗与越界安静留在门外，不为勉强的客套委屈自己。守住界限同样是一份完整而体面的落笔。",
		"keepsake_ids": ["prop_phone", "prop_potted_sprout", "prop_sticky_note"],
	},
	{
		"ending_id": "END_FOLDED_DRAWER",
		"plaque_name_zh": "暂存抽屉",
		"title_zh": "折进抽屉的半页纸",
		"note_zh": "还没想好如何开口的话不必强迫今晚写完，折好收进木抽屉里，留给往后慢慢安置。",
		"keepsake_ids": ["prop_draft_box", "prop_wax_letter", "prop_sticky_note"],
	},
	{
		"ending_id": "END_QUIET_PRESENCE",
		"plaque_name_zh": "静音在场",
		"title_zh": "两只微暖的茶杯",
		"note_zh": "没有多余的劝慰与追问，只是并排放在晨光木桌上的两只微暖茶杯，不说话也算在场。",
		"keepsake_ids": ["prop_mug_warm", "prop_rain_glass", "prop_lamp_arm"],
	},
	{
		"ending_id": "END_SELF_CARE_ANCHOR",
		"plaque_name_zh": "自我照料",
		"title_zh": "先顾好明早的那碗热汤",
		"note_zh": "先拆开筷套吃一口热面，把明早的闹钟调成轻声。安顿好眼前的自己，是一切书写的起点。",
		"keepsake_ids": ["prop_noodle_bowl", "prop_soup_bowl", "prop_chopsticks"],
	},
	{
		"ending_id": "END_CANDID_GIFT",
		"plaque_name_zh": "赤诚落笔",
		"title_zh": "晨光里落笔成我",
		"note_zh": "划去层层叠叠的试探，在晨光打亮的纸面上坦白留下一句心意，郑重落印成「我」。",
		"keepsake_ids": ["prop_wax_letter", "prop_soup_bowl", "prop_strawberry_box"],
	},
	{
		"ending_id": "END_UNSPOKEN_WARMTH",
		"plaque_name_zh": "含蓄留白",
		"title_zh": "桌角留了半盏温水",
		"note_zh": "删去了沉重的负担词，只留下一句轻巧克制的日常挂念，像放在桌角不催人喝完的温水。",
		"keepsake_ids": ["prop_mug_warm", "prop_thermos_bag", "prop_sticky_note"],
	},
]

# --- 色彩令牌（严格遵循 Florence × Assemble with Care × Unpacking × Strange Horticulture） ---
const COL_BACKDROP := Color("201A16")
const COL_BACKDROP_HC := Color("120F0D")
const COL_FOLIO_PAPER := ArtPaletteTokens.COTTON_PAPER # #F7F1E5
const COL_FOLIO_PAPER_HC := Color("FFFDF8")
const COL_CARD_WITNESSED := Color("FAF5EB")
const COL_CARD_UNWITNESSED := Color("F2EADC")
const COL_CARD_SELECTED := Color("FFFBF2")
const COL_DETAIL_PAPER := Color("F9F4E8")

const COL_INK_PRIMARY := Color("26211D")       # on #F7F1E5 = 14.17:1 (AAA)
const COL_INK_PRIMARY_HC := Color("120F0D")    # on #FFFDF8 > 18:1 (AAA)
const COL_INK_SECONDARY := ArtPaletteTokens.WALNUT # #4E3828 on #F7F1E5 = 9.72:1 (AAA)
const COL_INK_RESTING := Color("594535")       # on #F2EADC = 7.45:1 (AAA)

const COL_BRASS_LINE := Color("B89B6A")
const COL_BRASS_DEEP := Color("8C7355")
const COL_BRASS_WIRE := Color("C9BAA1")
const COL_BRASS_BADGE_BG := Color("EDE0C9")
const COL_BRASS_BADGE_INK := Color("46321E")   # on #EDE0C9 = 8.9:1 (AAA)

const COL_CINNABAR := ArtPaletteTokens.CINNABAR # #B33727
const COL_CINNABAR_HOVER := Color("C74231")
const COL_CINNABAR_PRESSED := Color("942B1E")
const COL_CINNABAR_HC := Color("8A261A")
const COL_CREAM_TEXT := Color("FAF5EC")

const COL_FOCUS_GOLD := Color("D69E3A")

# --- 运行期状态 ---
var _font: Font = null
var _loc_strings: Dictionary = {}
var _props_catalog: Dictionary = {}
var _life_pack_labels: Dictionary = {}
var _plaques_catalog: Array[Dictionary] = []

var _codex_data: Dictionary = {}
var _codex_override: Dictionary = {}
var _has_codex_override: bool = false

var _font_scale: float = 1.0
var _high_contrast: bool = false
var _colorblind_dual: bool = false
var _reduced_motion: bool = false
var _do_not_prompt_reconcile: bool = false
var _phase_id: String = "lamp"

var _current_view: String = VIEW_PROPS
var _current_quad_filter: String = QUAD_ALL
var _selected_prop_id: String = "prop_noodle_bowl"
var _selected_ending_id: String = "END_FIRM_BOUNDARY"

var _connected_bus: Node = null
var _ui_built: bool = false

# --- 节点引用 ---
var _backdrop_rect: ColorRect = null
var _outer_margin: MarginContainer = null
var _folio_panel: PanelContainer = null
var _paper_grain_rect: TextureRect = null

var _back_btn: Button = null
var _header_title_lbl: Label = null
var _header_subtitle_lbl: Label = null
var _tab_props_btn: Button = null
var _tab_plaques_btn: Button = null

var _gentle_banner_panel: PanelContainer = null
var _gentle_banner_lbl: Label = null

var _props_stage: VBoxContainer = null
var _quad_filter_bar: HBoxContainer = null
var _quad_buttons: Dictionary = {}
var _props_scroll: ScrollContainer = null
var _props_grid: GridContainer = null
var _prop_card_buttons: Dictionary = {}

var _plaques_stage: VBoxContainer = null
var _plaques_scroll: ScrollContainer = null
var _plaques_grid: GridContainer = null
var _plaque_card_buttons: Dictionary = {}

var _detail_panel: PanelContainer = null
var _detail_badge_panel: PanelContainer = null
var _detail_badge_lbl: Label = null
var _detail_art_holder: PanelContainer = null
var _detail_art_rect: TextureRect = null
var _detail_title_lbl: Label = null
var _detail_subtitle_lbl: Label = null
var _detail_meta_lbl: Label = null
var _detail_packs_title_lbl: Label = null
var _detail_packs_body_lbl: Label = null
var _detail_note_title_lbl: Label = null
var _detail_note_body_lbl: Label = null
var _detail_seal_rect: TextureRect = null
var _detail_footer_lbl: Label = null


func _init() -> void:
	name = "CodexShelfUI"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	_load_static_resources()
	_sync_settings_from_ledger()
	_build_ui_if_needed()
	_connect_event_bus()
	if not resized.is_connected(_on_self_resized):
		resized.connect(_on_self_resized)
	refresh_codex()


func _exit_tree() -> void:
	_disconnect_event_bus()
	if resized.is_connected(_on_self_resized):
		resized.disconnect(_on_self_resized)


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		_play_ui_sound("FOLEY_PAGE_TURN_JOURNAL")
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()
		back_requested.emit()
		return
	if event is InputEventKey:
		var key_evt := event as InputEventKey
		if key_evt.pressed and not key_evt.echo and key_evt.keycode == KEY_ESCAPE:
			_play_ui_sound("FOLEY_PAGE_TURN_JOURNAL")
			var vp2 := get_viewport()
			if vp2 != null:
				vp2.set_input_as_handled()
			back_requested.emit()


# ==============================================================================
# 公开 API
# ==============================================================================

func refresh_codex() -> void:
	_load_static_resources()
	_sync_settings_from_ledger()
	_build_ui_if_needed()
	_codex_data = _read_codex_data()
	_apply_editorial_styles()
	_update_header_and_banner()
	_rebuild_quadrant_filter_bar()
	_rebuild_props_grid()
	_rebuild_plaques_grid()
	_ensure_valid_selection()
	_update_view_visibility()
	_refresh_detail_panel()
	_update_responsive_columns()


func switch_view(view_mode: String) -> void:
	var target: String = VIEW_PLAQUES if view_mode == VIEW_PLAQUES else VIEW_PROPS
	var changed: bool = (_current_view != target)
	_current_view = target
	_build_ui_if_needed()
	_update_header_and_banner()
	_update_view_visibility()
	_refresh_detail_panel()
	_update_responsive_columns()
	if changed:
		view_changed.emit(_current_view)


func get_current_view() -> String:
	return _current_view


func filter_by_quadrant(quad_id: String) -> void:
	if not QUAD_ORDER.has(quad_id):
		_current_quad_filter = QUAD_ALL
	else:
		_current_quad_filter = quad_id
	_build_ui_if_needed()
	_rebuild_quadrant_filter_bar()
	_rebuild_props_grid()
	_update_responsive_columns()


func select_prop(prop_id: String) -> void:
	if not _props_catalog.has(prop_id):
		return
	_selected_prop_id = prop_id
	if _current_view != VIEW_PROPS:
		_current_view = VIEW_PROPS
		_update_view_visibility()
	_update_card_selection_styles()
	_refresh_detail_panel()
	var prop_info: Dictionary = (_props_catalog[prop_id] as Dictionary).duplicate(true)
	prop_info["witnessed"] = is_prop_witnessed(prop_id)
	prop_info["witnessed_life_packs"] = get_prop_witnessed_packs(prop_id)
	prop_selected.emit(prop_id, prop_info)


func select_plaque(ending_id: String) -> void:
	var found_plaque: Dictionary = _get_plaque_by_id(ending_id)
	if found_plaque.is_empty():
		return
	_selected_ending_id = ending_id
	if _current_view != VIEW_PLAQUES:
		_current_view = VIEW_PLAQUES
		_update_view_visibility()
	_update_card_selection_styles()
	_refresh_detail_panel()
	var out: Dictionary = found_plaque.duplicate(true)
	out["witnessed"] = is_ending_witnessed(ending_id)
	plaque_selected.emit(ending_id, out)


func set_codex_override(codex_dict: Dictionary) -> void:
	_codex_override = codex_dict.duplicate(true)
	_has_codex_override = true
	refresh_codex()


func clear_codex_override() -> void:
	_codex_override.clear()
	_has_codex_override = false
	refresh_codex()


func apply_accessibility(settings: Dictionary) -> void:
	_apply_settings_dict(settings)
	if _ui_built:
		refresh_codex()


func is_prop_witnessed(prop_id: String) -> bool:
	var unlocked_raw: Variant = _codex_data.get("unlocked_props", {})
	if unlocked_raw is Dictionary:
		var unlocked_dict := unlocked_raw as Dictionary
		if not unlocked_dict.has(prop_id):
			return false
		var packs_val: Variant = unlocked_dict.get(prop_id, [])
		if packs_val is Array:
			return not (packs_val as Array).is_empty()
		return bool(packs_val)
	if unlocked_raw is Array:
		return (unlocked_raw as Array).has(prop_id)
	return false


func get_prop_witnessed_packs(prop_id: String) -> Array[String]:
	var result: Array[String] = []
	var unlocked_raw: Variant = _codex_data.get("unlocked_props", {})
	if unlocked_raw is Dictionary:
		var unlocked_dict := unlocked_raw as Dictionary
		var packs_val: Variant = unlocked_dict.get(prop_id, [])
		if packs_val is Array:
			for p: Variant in (packs_val as Array):
				var pid: String = str(p).strip_edges()
				if not pid.is_empty() and not result.has(pid):
					result.append(pid)
	return result


func is_ending_witnessed(ending_id: String) -> bool:
	if ending_id.is_empty():
		return false
	var variants_raw: Variant = _codex_data.get("witnessed_variants", [])
	if variants_raw is Array:
		for v: Variant in (variants_raw as Array):
			if str(v) == ending_id:
				return true
	var runs_raw: Variant = _codex_data.get("runs_completed", [])
	if runs_raw is Array:
		for run_item: Variant in (runs_raw as Array):
			if run_item is Dictionary:
				var fv: String = str((run_item as Dictionary).get("finale_variant", ""))
				if fv == ending_id:
					return true
			elif str(run_item) == ending_id:
				return true
	return false


func get_witnessed_prop_ids() -> Array[String]:
	var out: Array[String] = []
	for pid: String in PROP_ORDER:
		if is_prop_witnessed(pid):
			out.append(pid)
	return out


func get_witnessed_ending_ids() -> Array[String]:
	var out: Array[String] = []
	for plaque: Dictionary in _plaques_catalog:
		var eid: String = str(plaque.get("ending_id", ""))
		if is_ending_witnessed(eid):
			out.append(eid)
	return out


# ==============================================================================
# 数据与静态资源安全加载（零裸 preload、零 globalize_path("res://")）
# ==============================================================================

func _load_static_resources() -> void:
	if _font == null and ResourceLoader.exists(FONT_PATH):
		var loaded_font: Resource = load(FONT_PATH)
		if loaded_font is Font:
			_font = loaded_font as Font

	if _loc_strings.is_empty():
		_loc_strings = _load_localization_strings()

	if _props_catalog.is_empty():
		_props_catalog = _load_props_catalog()

	if _life_pack_labels.is_empty():
		_life_pack_labels = _load_life_pack_labels()

	if _plaques_catalog.is_empty():
		_plaques_catalog = _load_plaques_catalog()


func _safe_load_texture(res_path: String) -> Texture2D:
	if res_path.is_empty() or not ResourceLoader.exists(res_path):
		return null
	var res: Resource = load(res_path)
	if res is Texture2D:
		return res as Texture2D
	return null


func _read_json_dict(res_path: String) -> Dictionary:
	if not FileAccess.file_exists(res_path):
		return {}
	var f := FileAccess.open(res_path, FileAccess.READ)
	if f == null:
		return {}
	var raw: String = f.get_as_text()
	f.close()
	if raw.strip_edges().is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


func _load_localization_strings() -> Dictionary:
	var table: Dictionary = _read_json_dict(LOCALIZATION_PATH)
	var strings_raw: Variant = table.get("strings", {})
	if strings_raw is Dictionary:
		return (strings_raw as Dictionary).duplicate(true)
	return {}


func _tr_local(key: String, fallback: String) -> String:
	var val: Variant = _loc_strings.get(key, null)
	if val is String and not (val as String).is_empty():
		return val as String
	return fallback


func _load_props_catalog() -> Dictionary:
	var catalog: Dictionary = FALLBACK_PROPS.duplicate(true)
	var parsed: Dictionary = _read_json_dict(PROPS_CATALOG_PATH)
	var props_raw: Variant = parsed.get("props", {})
	if props_raw is Dictionary:
		var props_dict := props_raw as Dictionary
		for key_var: Variant in props_dict.keys():
			var pid: String = str(key_var)
			var entry_var: Variant = props_dict[key_var]
			if entry_var is Dictionary:
				var merged: Dictionary = (catalog.get(pid, {}) as Dictionary).duplicate(true)
				var src := entry_var as Dictionary
				for field_key: Variant in src.keys():
					merged[str(field_key)] = src[field_key]
				merged["prop_id"] = pid
				catalog[pid] = merged
	return catalog


func _load_life_pack_labels() -> Dictionary:
	var labels: Dictionary = FALLBACK_LIFE_PACKS.duplicate(true)
	var parsed: Dictionary = _read_json_dict(LIFE_PACKS_PATH)
	var packs_raw: Variant = parsed.get("life_packs", {})
	if packs_raw is Dictionary:
		var packs_dict := packs_raw as Dictionary
		for pid_var: Variant in packs_dict.keys():
			var pid: String = str(pid_var)
			var item_var: Variant = packs_dict[pid_var]
			if item_var is Dictionary:
				var lbl: String = str((item_var as Dictionary).get("label_zh", ""))
				if not lbl.is_empty():
					labels[pid] = lbl
	return labels


func _load_plaques_catalog() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var by_id_extra: Dictionary = {}
	var parsed: Dictionary = _read_json_dict(CONFLICT_ARCS_PATH)
	var endings_raw: Variant = parsed.get("endings_6", [])
	if endings_raw is Array:
		for item_var: Variant in (endings_raw as Array):
			if item_var is Dictionary:
				var d := item_var as Dictionary
				var eid: String = str(d.get("ending_id", ""))
				if not eid.is_empty():
					by_id_extra[eid] = d

	for base_plaque: Dictionary in FALLBACK_PLAQUES:
		var row: Dictionary = base_plaque.duplicate(true)
		var eid: String = str(row.get("ending_id", ""))
		if by_id_extra.has(eid):
			var ext := by_id_extra[eid] as Dictionary
			var ext_title: String = str(ext.get("title_zh", ""))
			if not ext_title.is_empty():
				row["title_zh"] = ext_title
			var ext_keepsakes: Variant = ext.get("keepsake_ids", null)
			if ext_keepsakes is Array and not (ext_keepsakes as Array).is_empty():
				row["keepsake_ids"] = (ext_keepsakes as Array).duplicate()
		result.append(row)
	return result


func _get_autoload(node_path: String) -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null(node_path)


func _read_codex_data() -> Dictionary:
	var clean: Dictionary = {
		"schema_version": 1,
		"witnessed_life_packs": [],
		"witnessed_variants": [],
		"unlocked_props": {},
		"journal_stages_seen": [],
		"runs_completed": [],
	}

	if _has_codex_override:
		return _merge_codex_dict(clean, _codex_override)

	var ledger: Node = _get_autoload("/root/SoulLedger")
	if ledger == null:
		ledger = _get_autoload("/root/SoulJournal")
	if ledger != null:
		var codex_obj: Variant = ledger.get("codex")
		if codex_obj is Object and (codex_obj as Object).has_method("get_data"):
			var raw_data: Variant = (codex_obj as Object).call("get_data")
			if raw_data is Dictionary:
				return _merge_codex_dict(clean, raw_data as Dictionary)

	# 无 Autoload 环境下的只读兜底（不创建或写入任何磁盘文件）
	if FileAccess.file_exists("user://meta_codex.json"):
		var f := FileAccess.open("user://meta_codex.json", FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Dictionary:
				return _merge_codex_dict(clean, parsed as Dictionary)

	return clean


func _merge_codex_dict(base: Dictionary, incoming: Dictionary) -> Dictionary:
	var out: Dictionary = base.duplicate(true)
	for k: String in ["witnessed_life_packs", "witnessed_variants", "journal_stages_seen", "runs_completed"]:
		var v: Variant = incoming.get(k, null)
		if v is Array:
			out[k] = (v as Array).duplicate(true)
	var props_val: Variant = incoming.get("unlocked_props", null)
	if props_val is Dictionary:
		out["unlocked_props"] = (props_val as Dictionary).duplicate(true)
	elif props_val is Array:
		var converted: Dictionary = {}
		for item: Variant in (props_val as Array):
			var pid: String = str(item)
			if not pid.is_empty():
				converted[pid] = ["L6"]
		out["unlocked_props"] = converted
	return out


func _sync_settings_from_ledger() -> void:
	var ledger: Node = _get_autoload("/root/SoulLedger")
	if ledger == null:
		return
	var settings_obj: Variant = ledger.get("settings")
	if settings_obj is Object and (settings_obj as Object).has_method("get_all"):
		var all_settings: Variant = (settings_obj as Object).call("get_all")
		if all_settings is Dictionary:
			_apply_settings_dict(all_settings as Dictionary)


func _apply_settings_dict(settings: Dictionary) -> void:
	if settings.has("font_scale"):
		var fs: float = float(settings.get("font_scale", 1.0))
		if fs >= 1.30:
			_font_scale = 1.35
		elif fs >= 1.12:
			_font_scale = 1.2
		else:
			_font_scale = 1.0
	if settings.has("high_contrast"):
		_high_contrast = bool(settings.get("high_contrast", false))
	elif settings.has("high_contrast_paper"):
		_high_contrast = bool(settings.get("high_contrast_paper", false))
	if settings.has("colorblind_dual_encoding"):
		_colorblind_dual = bool(settings.get("colorblind_dual_encoding", false))
	elif settings.has("colorblind_dual_encode"):
		_colorblind_dual = bool(settings.get("colorblind_dual_encode", false))
	if settings.has("reduced_motion"):
		_reduced_motion = bool(settings.get("reduced_motion", false))
	elif settings.has("reduce_motion"):
		_reduced_motion = bool(settings.get("reduce_motion", false))
	if settings.has("do_not_prompt_reconcile"):
		_do_not_prompt_reconcile = bool(settings.get("do_not_prompt_reconcile", false))


# ==============================================================================
# EventBus 生命周期连接与防泄漏解绑
# ==============================================================================

func _connect_event_bus() -> void:
	var bus: Node = _get_autoload("/root/EventBus")
	if bus == null:
		return
	_connected_bus = bus
	if bus.has_signal("settings_changed") and not bus.is_connected("settings_changed", _on_bus_settings_changed):
		bus.connect("settings_changed", _on_bus_settings_changed)
	if bus.has_signal("light_phase_changed") and not bus.is_connected("light_phase_changed", _on_bus_light_phase_changed):
		bus.connect("light_phase_changed", _on_bus_light_phase_changed)
	if bus.has_signal("entry_recorded") and not bus.is_connected("entry_recorded", _on_bus_codex_potentially_updated):
		bus.connect("entry_recorded", _on_bus_codex_potentially_updated)
	if bus.has_signal("ritual_completed") and not bus.is_connected("ritual_completed", _on_bus_ritual_completed):
		bus.connect("ritual_completed", _on_bus_ritual_completed)


func _disconnect_event_bus() -> void:
	var bus: Node = _connected_bus
	if bus == null or not is_instance_valid(bus):
		bus = _get_autoload("/root/EventBus")
	if bus != null and is_instance_valid(bus):
		if bus.has_signal("settings_changed") and bus.is_connected("settings_changed", _on_bus_settings_changed):
			bus.disconnect("settings_changed", _on_bus_settings_changed)
		if bus.has_signal("light_phase_changed") and bus.is_connected("light_phase_changed", _on_bus_light_phase_changed):
			bus.disconnect("light_phase_changed", _on_bus_light_phase_changed)
		if bus.has_signal("entry_recorded") and bus.is_connected("entry_recorded", _on_bus_codex_potentially_updated):
			bus.disconnect("entry_recorded", _on_bus_codex_potentially_updated)
		if bus.has_signal("ritual_completed") and bus.is_connected("ritual_completed", _on_bus_ritual_completed):
			bus.disconnect("ritual_completed", _on_bus_ritual_completed)
	_connected_bus = null


func _on_bus_settings_changed(settings: Dictionary) -> void:
	apply_accessibility(settings)


func _on_bus_light_phase_changed(phase: String, _duration: float) -> void:
	if ArtPaletteTokens.PHASES.has(phase):
		_phase_id = phase
		if _ui_built and is_visible_in_tree():
			_apply_editorial_styles()


func _on_bus_codex_potentially_updated(_entry: Dictionary) -> void:
	if _ui_built and is_visible_in_tree():
		refresh_codex()


func _on_bus_ritual_completed(_ritual_id: String, _payload: Dictionary) -> void:
	if _ui_built and is_visible_in_tree():
		refresh_codex()


# ==============================================================================
# UI 构建（1280×720 横屏自适应，支持 1.0x / 1.2x / 1.35x 零裁切重叠）
# ==============================================================================

func _build_ui_if_needed() -> void:
	if _ui_built:
		return
	_ui_built = true

	# 1. 胡桃木装帧底衬
	_backdrop_rect = ColorRect.new()
	_backdrop_rect.name = "WalnutBookclothBackdrop"
	_backdrop_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop_rect.color = COL_BACKDROP
	_backdrop_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop_rect)

	# 2. 外围安全留白
	_outer_margin = MarginContainer.new()
	_outer_margin.name = "SafeAreaMargin"
	_outer_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_outer_margin)

	# 3. 手工暖棉纸主画册
	_folio_panel = PanelContainer.new()
	_folio_panel.name = "CottonFolioPanel"
	_folio_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_folio_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_outer_margin.add_child(_folio_panel)

	var folio_overlay := Control.new()
	folio_overlay.name = "PaperGrainOverlayHost"
	folio_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	folio_overlay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	folio_overlay.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_folio_panel.add_child(folio_overlay)

	var paper_tex: Texture2D = _safe_load_texture(PAPER_TILE_PATH)
	if paper_tex != null:
		_paper_grain_rect = TextureRect.new()
		_paper_grain_rect.name = "PaperCottonGrain"
		_paper_grain_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_paper_grain_rect.texture = paper_tex
		_paper_grain_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_paper_grain_rect.stretch_mode = TextureRect.STRETCH_TILE
		_paper_grain_rect.modulate = Color(1.0, 0.98, 0.94, 0.055)
		_paper_grain_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		folio_overlay.add_child(_paper_grain_rect)

	var folio_inner_margin := MarginContainer.new()
	folio_inner_margin.name = "FolioInnerMargin"
	folio_inner_margin.add_theme_constant_override("margin_left", 22)
	folio_inner_margin.add_theme_constant_override("margin_right", 22)
	folio_inner_margin.add_theme_constant_override("margin_top", 16)
	folio_inner_margin.add_theme_constant_override("margin_bottom", 16)
	folio_inner_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	folio_inner_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_folio_panel.add_child(folio_inner_margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.name = "RootVBox"
	root_vbox.add_theme_constant_override("separation", 10)
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	folio_inner_margin.add_child(root_vbox)

	# 4. 顶部栏：返回按钮 + 标题组 + 双视角切换（纪念物陈列（22） / 终幕铭牌（6））
	var header_bar := HBoxContainer.new()
	header_bar.name = "TopHeaderBar"
	header_bar.add_theme_constant_override("separation", 14)
	header_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	root_vbox.add_child(header_bar)

	_back_btn = Button.new()
	_back_btn.name = "BackButton"
	_back_btn.text = "← 返回"
	_back_btn.focus_mode = Control.FOCUS_ALL
	_back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_back_btn.pressed.connect(_on_back_pressed)
	header_bar.add_child(_back_btn)

	var title_box := VBoxContainer.new()
	title_box.name = "HeaderTitleBox"
	title_box.add_theme_constant_override("separation", 2)
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_bar.add_child(title_box)

	_header_title_lbl = Label.new()
	_header_title_lbl.name = "HeaderTitle"
	_header_title_lbl.text = _tr_local("title.shelf_codex", "纪念物陈列")
	_header_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_box.add_child(_header_title_lbl)

	_header_subtitle_lbl = Label.new()
	_header_subtitle_lbl.name = "HeaderSubtitle"
	_header_subtitle_lbl.text = "走过的夜晚会安静留在这里；还没照面的格子，留待某个夜晚。"
	_header_subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_box.add_child(_header_subtitle_lbl)

	var switcher_box := HBoxContainer.new()
	switcher_box.name = "ViewSwitcherBox"
	switcher_box.add_theme_constant_override("separation", 8)
	header_bar.add_child(switcher_box)

	_tab_props_btn = Button.new()
	_tab_props_btn.name = "TabPropsButton"
	_tab_props_btn.text = "纪念物陈列（22）"
	_tab_props_btn.toggle_mode = true
	_tab_props_btn.button_pressed = true
	_tab_props_btn.focus_mode = Control.FOCUS_ALL
	_tab_props_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_tab_props_btn.pressed.connect(func() -> void:
		_play_ui_sound("FOLEY_PAGE_TURN_JOURNAL")
		switch_view(VIEW_PROPS)
	)
	switcher_box.add_child(_tab_props_btn)

	_tab_plaques_btn = Button.new()
	_tab_plaques_btn.name = "TabPlaquesButton"
	_tab_plaques_btn.text = "终幕铭牌（6）"
	_tab_plaques_btn.toggle_mode = true
	_tab_plaques_btn.button_pressed = false
	_tab_plaques_btn.focus_mode = Control.FOCUS_ALL
	_tab_plaques_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_tab_plaques_btn.pressed.connect(func() -> void:
		_play_ui_sound("FOLEY_PAGE_TURN_JOURNAL")
		switch_view(VIEW_PLAQUES)
	)
	switcher_box.add_child(_tab_plaques_btn)

	# 细线黄铜分割线
	var brass_rule := ColorRect.new()
	brass_rule.name = "BrassHairlineDivider"
	brass_rule.custom_minimum_size = Vector2(0, 1)
	brass_rule.color = COL_BRASS_LINE
	brass_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(brass_rule)

	# 5. 零羞辱温和导语条
	_gentle_banner_panel = PanelContainer.new()
	_gentle_banner_panel.name = "GentleNarrativeBanner"
	root_vbox.add_child(_gentle_banner_panel)

	_gentle_banner_lbl = Label.new()
	_gentle_banner_lbl.name = "GentleBannerLabel"
	_gentle_banner_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gentle_banner_panel.add_child(_gentle_banner_lbl)

	# 6. 主内容双栏区：左侧陈列舞台 + 右侧纸质详卡
	var body_split := HBoxContainer.new()
	body_split.name = "BodySplitContainer"
	body_split.add_theme_constant_override("separation", 16)
	body_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(body_split)

	var left_stage_host := Control.new()
	left_stage_host.name = "LeftStageHost"
	left_stage_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_stage_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_stage_host.size_flags_stretch_ratio = 2.15
	body_split.add_child(left_stage_host)

	# 6A. 纪念物陈列（22）视图
	_props_stage = VBoxContainer.new()
	_props_stage.name = "PropsShelfStage"
	_props_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_props_stage.add_theme_constant_override("separation", 10)
	left_stage_host.add_child(_props_stage)

	var filter_scroll := ScrollContainer.new()
	filter_scroll.name = "QuadrantFilterScroll"
	filter_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	filter_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	filter_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_props_stage.add_child(filter_scroll)

	_quad_filter_bar = HBoxContainer.new()
	_quad_filter_bar.name = "QuadrantFilterBar"
	_quad_filter_bar.add_theme_constant_override("separation", 8)
	filter_scroll.add_child(_quad_filter_bar)

	_props_scroll = ScrollContainer.new()
	_props_scroll.name = "PropsScrollContainer"
	_props_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_props_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_props_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_props_stage.add_child(_props_scroll)

	_props_grid = GridContainer.new()
	_props_grid.name = "PropsGrid"
	_props_grid.columns = 3
	_props_grid.add_theme_constant_override("h_separation", 10)
	_props_grid.add_theme_constant_override("v_separation", 10)
	_props_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_props_scroll.add_child(_props_grid)

	# 6B. 6 种平权终幕铭牌视图
	_plaques_stage = VBoxContainer.new()
	_plaques_stage.name = "EqualPlaquesStage"
	_plaques_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_plaques_stage.add_theme_constant_override("separation", 10)
	_plaques_stage.visible = false
	left_stage_host.add_child(_plaques_stage)

	_plaques_scroll = ScrollContainer.new()
	_plaques_scroll.name = "PlaquesScrollContainer"
	_plaques_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_plaques_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_plaques_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_plaques_stage.add_child(_plaques_scroll)

	_plaques_grid = GridContainer.new()
	_plaques_grid.name = "EqualPlaquesGrid"
	_plaques_grid.columns = 3
	_plaques_grid.add_theme_constant_override("h_separation", 12)
	_plaques_grid.add_theme_constant_override("v_separation", 12)
	_plaques_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_plaques_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_plaques_scroll.add_child(_plaques_grid)

	# 6C. 右侧纸面详卡（内含纵向 ScrollContainer 确保 1.35x 绝不裁切）
	_detail_panel = PanelContainer.new()
	_detail_panel.name = "DetailReadingCard"
	_detail_panel.custom_minimum_size = Vector2(320, 0)
	_detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_panel.size_flags_stretch_ratio = 1.0
	body_split.add_child(_detail_panel)

	var detail_scroll := ScrollContainer.new()
	detail_scroll.name = "DetailScroll"
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_panel.add_child(detail_scroll)

	var detail_margin := MarginContainer.new()
	detail_margin.name = "DetailMargin"
	detail_margin.add_theme_constant_override("margin_left", 16)
	detail_margin.add_theme_constant_override("margin_right", 16)
	detail_margin.add_theme_constant_override("margin_top", 14)
	detail_margin.add_theme_constant_override("margin_bottom", 14)
	detail_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.add_child(detail_margin)

	var detail_vbox := VBoxContainer.new()
	detail_vbox.name = "DetailVBox"
	detail_vbox.add_theme_constant_override("separation", 10)
	detail_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_margin.add_child(detail_vbox)

	var badge_row := HBoxContainer.new()
	badge_row.name = "DetailBadgeRow"
	badge_row.add_theme_constant_override("separation", 8)
	detail_vbox.add_child(badge_row)

	_detail_badge_panel = PanelContainer.new()
	_detail_badge_panel.name = "DetailBrassBadge"
	badge_row.add_child(_detail_badge_panel)

	_detail_badge_lbl = Label.new()
	_detail_badge_lbl.name = "DetailBrassBadgeLabel"
	_detail_badge_panel.add_child(_detail_badge_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	badge_row.add_child(spacer)

	var seal_tex: Texture2D = _safe_load_texture(WAX_SEAL_ALPHA_PATH)
	if seal_tex == null:
		seal_tex = _safe_load_texture(POSTMARK_ALPHA_PATH)
	if seal_tex == null:
		seal_tex = _safe_load_texture(WAX_SEAL_FALLBACK_PATH)
	if seal_tex != null:
		_detail_seal_rect = TextureRect.new()
		_detail_seal_rect.name = "DetailSealAccent"
		_detail_seal_rect.custom_minimum_size = Vector2(30, 30)
		_detail_seal_rect.texture = seal_tex
		_detail_seal_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_detail_seal_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_detail_seal_rect.modulate = Color(1.0, 1.0, 1.0, 0.85)
		_detail_seal_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_row.add_child(_detail_seal_rect)

	_detail_art_holder = PanelContainer.new()
	_detail_art_holder.name = "DetailFlatPaperArtHolder"
	_detail_art_holder.visible = false
	detail_vbox.add_child(_detail_art_holder)

	_detail_art_rect = TextureRect.new()
	_detail_art_rect.name = "DetailFlatPaperArt"
	_detail_art_rect.custom_minimum_size = Vector2(0, 118)
	_detail_art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail_art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_art_holder.add_child(_detail_art_rect)

	_detail_title_lbl = Label.new()
	_detail_title_lbl.name = "DetailTitle"
	_detail_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_vbox.add_child(_detail_title_lbl)

	_detail_subtitle_lbl = Label.new()
	_detail_subtitle_lbl.name = "DetailSubtitle"
	_detail_subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_vbox.add_child(_detail_subtitle_lbl)

	_detail_meta_lbl = Label.new()
	_detail_meta_lbl.name = "DetailMeta"
	_detail_meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_vbox.add_child(_detail_meta_lbl)

	var detail_divider := ColorRect.new()
	detail_divider.custom_minimum_size = Vector2(0, 1)
	detail_divider.color = COL_BRASS_WIRE
	detail_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_vbox.add_child(detail_divider)

	_detail_packs_title_lbl = Label.new()
	_detail_packs_title_lbl.name = "DetailPacksTitle"
	_detail_packs_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_vbox.add_child(_detail_packs_title_lbl)

	_detail_packs_body_lbl = Label.new()
	_detail_packs_body_lbl.name = "DetailPacksBody"
	_detail_packs_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_vbox.add_child(_detail_packs_body_lbl)

	_detail_note_title_lbl = Label.new()
	_detail_note_title_lbl.name = "DetailNoteTitle"
	_detail_note_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_vbox.add_child(_detail_note_title_lbl)

	_detail_note_body_lbl = Label.new()
	_detail_note_body_lbl.name = "DetailNoteBody"
	_detail_note_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_vbox.add_child(_detail_note_body_lbl)

	var spacer_bottom := Control.new()
	spacer_bottom.custom_minimum_size = Vector2(0, 6)
	detail_vbox.add_child(spacer_bottom)

	_detail_footer_lbl = Label.new()
	_detail_footer_lbl.name = "DetailZeroShameFooter"
	_detail_footer_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_vbox.add_child(_detail_footer_lbl)


# ==============================================================================
# 卡片与视图内容渲染
# ==============================================================================

func _update_header_and_banner() -> void:
	if not _ui_built:
		return

	_tab_props_btn.set_pressed_no_signal(_current_view == VIEW_PROPS)
	_tab_plaques_btn.set_pressed_no_signal(_current_view == VIEW_PLAQUES)
	_tab_props_btn.text = "纪念物陈列（%d）" % PROP_ORDER.size()
	_tab_plaques_btn.text = "终幕铭牌（%d）" % _plaques_catalog.size()

	_style_view_tab_button(_tab_props_btn, _current_view == VIEW_PROPS)
	_style_view_tab_button(_tab_plaques_btn, _current_view == VIEW_PLAQUES)

	if _current_view == VIEW_PROPS:
		_header_title_lbl.text = _tr_local("title.shelf_codex", "纪念物陈列")
		_header_subtitle_lbl.text = "桌边、雨窗、餐角与陈列架上的日常旧物；未照面处留待某个夜晚。"
		var witnessed_packs_text: String = _format_global_witnessed_packs()
		_gentle_banner_lbl.text = witnessed_packs_text
	else:
		_header_title_lbl.text = "平权终幕铭牌"
		_header_subtitle_lbl.text = "六种落笔同等规格、同等尊严，无真假或优劣结局分级。"
		var runs_note: String = _format_gentle_runs_note()
		_gentle_banner_lbl.text = runs_note


func _format_global_witnessed_packs() -> String:
	var raw_packs: Variant = _codex_data.get("witnessed_life_packs", [])
	var names: Array[String] = []
	if raw_packs is Array:
		for p: Variant in (raw_packs as Array):
			var pid: String = str(p)
			if _do_not_prompt_reconcile and (pid == "L3" or pid == "L4"):
				names.append(_life_pack_labels.get(pid, pid))
			elif not pid.is_empty():
				names.append(str(_life_pack_labels.get(pid, pid)))
	if names.is_empty():
		return "陈列手记 · 每一格器物只记录曾在桌边停留过的日常温度，不设收集进度，也不催促集齐。"
	return "曾走过的生活切片：" + " · ".join(names) + "  |  其余格子留待某个夜晚自然相遇。"


func _format_gentle_runs_note() -> String:
	var runs_raw: Variant = _codex_data.get("runs_completed", [])
	var run_count: int = (runs_raw as Array).size() if runs_raw is Array else 0
	if run_count <= 0:
		return "平权陈列 · 安全边界、暂存抽屉、静音在场、自我照料、赤诚落笔、含蓄留白皆为完整的回答，留待夜色慢慢走过。"
	return "已合上过 %d 段手账旅途 · 无论选择守住边界、折进抽屉还是坦白落笔，每一种终幕都拥有同等尊严。" % run_count


func _rebuild_quadrant_filter_bar() -> void:
	if _quad_filter_bar == null:
		return
	for child: Node in _quad_filter_bar.get_children():
		_quad_filter_bar.remove_child(child)
		child.queue_free()
	_quad_buttons.clear()

	for quad_id: String in QUAD_ORDER:
		var btn := Button.new()
		btn.name = "Filter_" + quad_id
		btn.toggle_mode = true
		var is_active: bool = (_current_quad_filter == quad_id)
		btn.set_pressed_no_signal(is_active)
		btn.focus_mode = Control.FOCUS_ALL
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.text = _format_quadrant_filter_label(quad_id)
		_style_filter_pill_button(btn, is_active)
		var captured_quad: String = quad_id
		btn.pressed.connect(func() -> void:
			_play_ui_sound("UI_BUTTON_WOOD_CLICK")
			filter_by_quadrant(captured_quad)
		)
		_quad_filter_bar.add_child(btn)
		_quad_buttons[quad_id] = btn


func _rebuild_props_grid() -> void:
	if _props_grid == null:
		return
	for child: Node in _props_grid.get_children():
		_props_grid.remove_child(child)
		child.queue_free()
	_prop_card_buttons.clear()

	for prop_id: String in PROP_ORDER:
		if not _props_catalog.has(prop_id):
			continue
		var prop_dict := _props_catalog[prop_id] as Dictionary
		var quad: String = str(prop_dict.get("quadrant", "QUAD_DESK"))
		if _current_quad_filter != QUAD_ALL and quad != _current_quad_filter:
			continue

		var witnessed: bool = is_prop_witnessed(prop_id)
		var is_selected: bool = (_selected_prop_id == prop_id)
		var card_btn: Button = _create_prop_card(prop_id, prop_dict, witnessed, is_selected)
		_props_grid.add_child(card_btn)
		_prop_card_buttons[prop_id] = card_btn


func _create_prop_card(prop_id: String, prop_dict: Dictionary, witnessed: bool, is_selected: bool) -> Button:
	var card := Button.new()
	card.name = "PropCard_" + prop_id
	card.text = ""
	card.focus_mode = Control.FOCUS_ALL
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(210, float(_scaled_px(138)))
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_shelf_card_button(card, witnessed, is_selected)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(vbox)

	# 顶行：象限签 + 黄铜徽标 / 浅棉纸线框签
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 6)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(top_row)

	var quad_id: String = str(prop_dict.get("quadrant", "QUAD_DESK"))
	var quad_lbl := Label.new()
	quad_lbl.text = _format_quadrant_tag(quad_id)
	quad_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quad_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_label_font(quad_lbl, 12, _ink_secondary())
	top_row.add_child(quad_lbl)

	var badge_panel := PanelContainer.new()
	badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_panel.add_theme_stylebox_override("panel", _make_badge_style(witnessed))
	top_row.add_child(badge_panel)

	var badge_lbl := Label.new()
	badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if witnessed:
		badge_lbl.text = "◆ 黄铜徽记"
		_apply_label_font(badge_lbl, 11, COL_BRASS_BADGE_INK)
	else:
		badge_lbl.text = "◌ 留待某夜"
		_apply_label_font(badge_lbl, 11, _ink_resting())
	badge_panel.add_child(badge_lbl)

	# 物品名称
	var title_lbl := Label.new()
	title_lbl.text = str(prop_dict.get("name_zh", prop_id))
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_label_font(title_lbl, 16, _ink_primary() if witnessed else _ink_secondary())
	vbox.add_child(title_lbl)

	# 短注或「留待某个夜晚」温柔提示
	var snippet_lbl := Label.new()
	snippet_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	snippet_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	snippet_lbl.max_lines_visible = 2
	snippet_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	snippet_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if witnessed:
		snippet_lbl.text = _resolve_prop_journal_text(prop_dict)
		_apply_label_font(snippet_lbl, 13, _ink_secondary())
	else:
		snippet_lbl.text = "留待某个夜晚"
		_apply_label_font(snippet_lbl, 13, _ink_resting())
	vbox.add_child(snippet_lbl)

	# 底行：见证过的生活包微签
	var packs_footer := Label.new()
	packs_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	packs_footer.max_lines_visible = 1
	packs_footer.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	packs_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if witnessed:
		var packs: Array[String] = get_prop_witnessed_packs(prop_id)
		packs_footer.text = _format_pack_chips_inline(packs)
		_apply_label_font(packs_footer, 11, COL_BRASS_BADGE_INK if not _high_contrast else _ink_primary())
	else:
		packs_footer.text = "浅棉纸线框 · 不催促寻访"
		_apply_label_font(packs_footer, 11, _ink_resting())
	vbox.add_child(packs_footer)

	var captured_id: String = prop_id
	card.pressed.connect(func() -> void:
		_play_ui_sound("UI_BUTTON_WOOD_CLICK")
		select_prop(captured_id)
	)
	return card


func _rebuild_plaques_grid() -> void:
	if _plaques_grid == null:
		return
	for child: Node in _plaques_grid.get_children():
		_plaques_grid.remove_child(child)
		child.queue_free()
	_plaque_card_buttons.clear()

	# 6 种终幕铭牌严格同等尺寸、同等排版规格、同等尊严并列展示
	for plaque: Dictionary in _plaques_catalog:
		var ending_id: String = str(plaque.get("ending_id", ""))
		var witnessed: bool = is_ending_witnessed(ending_id)
		var is_selected: bool = (_selected_ending_id == ending_id)
		var plaque_btn: Button = _create_equal_plaque_card(plaque, witnessed, is_selected)
		_plaques_grid.add_child(plaque_btn)
		_plaque_card_buttons[ending_id] = plaque_btn


func _create_equal_plaque_card(plaque: Dictionary, witnessed: bool, is_selected: bool) -> Button:
	var ending_id: String = str(plaque.get("ending_id", ""))
	var card := Button.new()
	card.name = "PlaqueCard_" + ending_id
	card.text = ""
	card.focus_mode = Control.FOCUS_ALL
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(220, float(_scaled_px(182)))
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_plaque_card_button(card, witnessed, is_selected)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 7)
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(vbox)

	# 顶部平权黄铜铭牌眉标（6 枚铭牌完全一致的规格与尊严，绝无序号或等级）
	var crest_row := HBoxContainer.new()
	crest_row.add_theme_constant_override("separation", 6)
	crest_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(crest_row)

	var equal_tag := Label.new()
	equal_tag.text = "◇ 平权终幕铭牌"
	equal_tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	equal_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_label_font(equal_tag, 11, _ink_secondary())
	crest_row.add_child(equal_tag)

	var status_badge := PanelContainer.new()
	status_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_badge.add_theme_stylebox_override("panel", _make_badge_style(witnessed))
	crest_row.add_child(status_badge)

	var status_lbl := Label.new()
	status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if witnessed:
		status_lbl.text = "◆ 已落印"
		_apply_label_font(status_lbl, 11, COL_BRASS_BADGE_INK)
	else:
		status_lbl.text = "◌ 留待某个夜晚"
		_apply_label_font(status_lbl, 11, _ink_resting())
	status_badge.add_child(status_lbl)

	# 铭牌主名（安全边界 / 暂存抽屉 / 静音在场 / 自我照料 / 赤诚落笔 / 含蓄留白）
	var plaque_name_lbl := Label.new()
	plaque_name_lbl.text = str(plaque.get("plaque_name_zh", ending_id))
	plaque_name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	plaque_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_label_font(plaque_name_lbl, 18, _ink_primary())
	vbox.add_child(plaque_name_lbl)

	# 细黄铜内衬短线
	var inner_line := ColorRect.new()
	inner_line.custom_minimum_size = Vector2(0, 1)
	inner_line.color = COL_BRASS_LINE if witnessed else COL_BRASS_WIRE
	inner_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(inner_line)

	# 铭文句或温柔留白句
	var body_lbl := Label.new()
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_lbl.max_lines_visible = 3
	body_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	body_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if witnessed:
		body_lbl.text = "「%s」\n%s" % [
			str(plaque.get("title_zh", "")),
			str(plaque.get("note_zh", "")),
		]
		_apply_label_font(body_lbl, 13, _ink_secondary())
	else:
		body_lbl.text = "「%s」\n留待某个夜晚顺着心意自然走到，不必特意收集。" % str(plaque.get("title_zh", ""))
		_apply_label_font(body_lbl, 13, _ink_resting())
	vbox.add_child(body_lbl)

	var captured_eid: String = ending_id
	card.pressed.connect(func() -> void:
		_play_ui_sound("UI_BUTTON_WOOD_CLICK")
		select_plaque(captured_eid)
	)
	return card


# ==============================================================================
# 右侧详卡更新（支持点击查看纪念物详卡与铭牌详卡）
# ==============================================================================

func _ensure_valid_selection() -> void:
	if not _props_catalog.has(_selected_prop_id):
		var witnessed_props: Array[String] = get_witnessed_prop_ids()
		if not witnessed_props.is_empty():
			_selected_prop_id = witnessed_props[0]
		elif not PROP_ORDER.is_empty():
			_selected_prop_id = PROP_ORDER[0]

	if _get_plaque_by_id(_selected_ending_id).is_empty() and not _plaques_catalog.is_empty():
		var witnessed_endings: Array[String] = get_witnessed_ending_ids()
		if not witnessed_endings.is_empty():
			_selected_ending_id = witnessed_endings[0]
		else:
			_selected_ending_id = str(_plaques_catalog[0].get("ending_id", "END_FIRM_BOUNDARY"))


func _refresh_detail_panel() -> void:
	if not _ui_built:
		return
	if _current_view == VIEW_PROPS:
		_render_prop_detail(_selected_prop_id)
	else:
		_render_plaque_detail(_selected_ending_id)


func _render_prop_detail(prop_id: String) -> void:
	var prop_dict: Dictionary = _props_catalog.get(prop_id, {}) as Dictionary
	if prop_dict.is_empty():
		return
	var witnessed: bool = is_prop_witnessed(prop_id)
	var quad_id: String = str(prop_dict.get("quadrant", "QUAD_DESK"))

	_detail_badge_panel.add_theme_stylebox_override("panel", _make_badge_style(witnessed))
	if witnessed:
		_detail_badge_lbl.text = "◆ 黄铜陈列徽 · 已在桌边停留"
		_apply_label_font(_detail_badge_lbl, 12, COL_BRASS_BADGE_INK)
	else:
		_detail_badge_lbl.text = "◌ 浅棉纸线框 · 留待某个夜晚"
		_apply_label_font(_detail_badge_lbl, 12, _ink_resting())

	if _detail_seal_rect != null:
		_detail_seal_rect.visible = witnessed

	# 平面纸卡插画（仅在已见证且存在 2D 纸面资源时挂载于平面相框内）
	var illust_tex: Texture2D = null
	if witnessed and PROP_ILLUSTRATION_PATHS.has(prop_id):
		illust_tex = _safe_load_texture(str(PROP_ILLUSTRATION_PATHS[prop_id]))
	if illust_tex != null:
		_detail_art_rect.texture = illust_tex
		_detail_art_holder.visible = true
	else:
		_detail_art_rect.texture = null
		_detail_art_holder.visible = false

	_detail_title_lbl.text = str(prop_dict.get("name_zh", prop_id))
	_apply_label_font(_detail_title_lbl, 21, _ink_primary())

	_detail_subtitle_lbl.text = "空间象限：%s" % _format_quadrant_tag(quad_id)
	_apply_label_font(_detail_subtitle_lbl, 14, _ink_secondary())

	var unlock_node: String = str(prop_dict.get("unlock_node", ""))
	_detail_meta_lbl.text = "初遇章节印记：%s" % (_format_node_gentle_hint(unlock_node) if witnessed else "尚未翻至这一夜")
	_apply_label_font(_detail_meta_lbl, 13, _ink_resting())

	_detail_packs_title_lbl.text = "见证过的生活包"
	_apply_label_font(_detail_packs_title_lbl, 14, _ink_primary())

	if witnessed:
		var witnessed_packs: Array[String] = get_prop_witnessed_packs(prop_id)
		_detail_packs_body_lbl.text = _format_pack_list_multiline(witnessed_packs)
		_apply_label_font(_detail_packs_body_lbl, 13, _ink_secondary())
	else:
		_detail_packs_body_lbl.text = "这一格还空着浅浅的棉纸线框，留待某个夜晚顺路遇见。"
		_apply_label_font(_detail_packs_body_lbl, 13, _ink_resting())

	_detail_note_title_lbl.text = "桌边温暖短注"
	_apply_label_font(_detail_note_title_lbl, 14, _ink_primary())

	if witnessed:
		_detail_note_body_lbl.text = _resolve_prop_journal_text(prop_dict)
		_apply_label_font(_detail_note_body_lbl, 14, _ink_primary())
	else:
		_detail_note_body_lbl.text = "留待某个夜晚。\n不设收集要求，也没有错过的惩罚；无论桌面留下哪几样旧物，那段夜晚都已经足够完整。"
		_apply_label_font(_detail_note_body_lbl, 14, _ink_resting())

	_detail_footer_lbl.text = "本地白盒索引（meta_codex.json）仅保存见证过的物件编号，绝不记录玩家原始输入字句。"
	_apply_label_font(_detail_footer_lbl, 11, _ink_resting())


func _render_plaque_detail(ending_id: String) -> void:
	var plaque: Dictionary = _get_plaque_by_id(ending_id)
	if plaque.is_empty():
		return
	var witnessed: bool = is_ending_witnessed(ending_id)

	_detail_art_rect.texture = null
	_detail_art_holder.visible = false
	if _detail_seal_rect != null:
		_detail_seal_rect.visible = witnessed

	_detail_badge_panel.add_theme_stylebox_override("panel", _make_badge_style(witnessed))
	if witnessed:
		_detail_badge_lbl.text = "◆ 平权终幕铭牌 · 已在旅途落印"
		_apply_label_font(_detail_badge_lbl, 12, COL_BRASS_BADGE_INK)
	else:
		_detail_badge_lbl.text = "◌ 平权终幕铭牌 · 留待某个夜晚"
		_apply_label_font(_detail_badge_lbl, 12, _ink_resting())

	_detail_title_lbl.text = str(plaque.get("plaque_name_zh", ending_id))
	_apply_label_font(_detail_title_lbl, 22, _ink_primary())

	_detail_subtitle_lbl.text = "「%s」" % str(plaque.get("title_zh", ""))
	_apply_label_font(_detail_subtitle_lbl, 15, _ink_secondary())

	_detail_meta_lbl.text = "铭牌规格：六种终幕同等尊严 · 无隐藏真结局或优劣分级"
	_apply_label_font(_detail_meta_lbl, 12, _ink_resting())

	_detail_packs_title_lbl.text = "呼应的桌边纪念物"
	_apply_label_font(_detail_packs_title_lbl, 14, _ink_primary())

	var keepsake_names: Array[String] = []
	var keepsakes_raw: Variant = plaque.get("keepsake_ids", [])
	if keepsakes_raw is Array:
		for kid_var: Variant in (keepsakes_raw as Array):
			var kid: String = str(kid_var)
			var pdict: Dictionary = _props_catalog.get(kid, {}) as Dictionary
			var pname: String = str(pdict.get("name_zh", kid))
			if not pname.is_empty():
				keepsake_names.append(pname)
	_detail_packs_body_lbl.text = " · ".join(keepsake_names) if not keepsake_names.is_empty() else "桌边留下的三样日常旧物"
	_apply_label_font(_detail_packs_body_lbl, 13, _ink_secondary())

	_detail_note_title_lbl.text = "终幕短注"
	_apply_label_font(_detail_note_title_lbl, 14, _ink_primary())

	if witnessed:
		_detail_note_body_lbl.text = str(plaque.get("note_zh", ""))
		_apply_label_font(_detail_note_body_lbl, 14, _ink_primary())
	else:
		_detail_note_body_lbl.text = "%s\n\n这一枚铭牌目前留待某个夜晚。每一局顺着自己心意走到的收束都无需重刷补齐。" % str(plaque.get("note_zh", ""))
		_apply_label_font(_detail_note_body_lbl, 14, _ink_resting())

	_detail_footer_lbl.text = "六枚铭牌平权并列：守住边界、折进抽屉、静音陪伴、自我照料、赤诚落笔与含蓄留白皆具同等分量。"
	_apply_label_font(_detail_footer_lbl, 11, _ink_resting())


# ==============================================================================
# 样式系统（对接 EditorialTheme 安全加载 + 内置手工纸墨高对比 StyleBox 兜底）
# ==============================================================================

func _apply_editorial_styles() -> void:
	if not _ui_built:
		return

	# 安全对接并行产出的 EditorialTheme（若尚未落位亦能独立完整渲染）
	if ResourceLoader.exists(EDITORIAL_THEME_PATH):
		var ed_script: Resource = load(EDITORIAL_THEME_PATH)
		if ed_script is Script:
			var s := ed_script as Script
			if s.has_method("build_theme"):
				var built: Variant = s.call("build_theme", _font_scale, _high_contrast, _phase_id)
				if built is Theme:
					theme = built as Theme

	_backdrop_rect.color = COL_BACKDROP_HC if _high_contrast else COL_BACKDROP
	if _paper_grain_rect != null:
		_paper_grain_rect.visible = not _high_contrast

	var pad_h: int = 18 if _font_scale >= 1.30 else 26
	var pad_v: int = 12 if _font_scale >= 1.30 else 18
	_outer_margin.add_theme_constant_override("margin_left", pad_h)
	_outer_margin.add_theme_constant_override("margin_right", pad_h)
	_outer_margin.add_theme_constant_override("margin_top", pad_v)
	_outer_margin.add_theme_constant_override("margin_bottom", pad_v)

	_folio_panel.add_theme_stylebox_override("panel", _make_folio_panel_style())
	_gentle_banner_panel.add_theme_stylebox_override("panel", _make_banner_style())
	_detail_panel.add_theme_stylebox_override("panel", _make_detail_panel_style())
	_detail_art_holder.add_theme_stylebox_override("panel", _make_art_frame_style())

	_style_secondary_paper_button(_back_btn)
	_apply_label_font(_header_title_lbl, 22, _ink_primary())
	_apply_label_font(_header_subtitle_lbl, 13, _ink_secondary())
	_apply_label_font(_gentle_banner_lbl, 13, _ink_secondary())


func _update_view_visibility() -> void:
	if not _ui_built:
		return
	_props_stage.visible = (_current_view == VIEW_PROPS)
	_plaques_stage.visible = (_current_view == VIEW_PLAQUES)
	_tab_props_btn.set_pressed_no_signal(_current_view == VIEW_PROPS)
	_tab_plaques_btn.set_pressed_no_signal(_current_view == VIEW_PLAQUES)
	_style_view_tab_button(_tab_props_btn, _current_view == VIEW_PROPS)
	_style_view_tab_button(_tab_plaques_btn, _current_view == VIEW_PLAQUES)


func _update_card_selection_styles() -> void:
	for pid_var: Variant in _prop_card_buttons.keys():
		var pid: String = str(pid_var)
		var btn := _prop_card_buttons[pid] as Button
		if btn != null and is_instance_valid(btn):
			_style_shelf_card_button(btn, is_prop_witnessed(pid), pid == _selected_prop_id)
	for eid_var: Variant in _plaque_card_buttons.keys():
		var eid: String = str(eid_var)
		var pbtn := _plaque_card_buttons[eid] as Button
		if pbtn != null and is_instance_valid(pbtn):
			_style_plaque_card_button(pbtn, is_ending_witnessed(eid), eid == _selected_ending_id)


func _update_responsive_columns() -> void:
	if not _ui_built:
		return
	var eff_width: float = size.x if size.x > 100.0 else 1280.0
	var cols: int = 3
	if _font_scale >= 1.30 or eff_width < 1100.0:
		cols = 2
	if _props_grid != null:
		_props_grid.columns = cols
	if _plaques_grid != null:
		# 3×2 或 2×3 均严格整除 6，确保 6 枚平权铭牌在任何字号缩放下完全等宽等高
		_plaques_grid.columns = cols
	if _detail_panel != null:
		_detail_panel.custom_minimum_size.x = 340.0 if _font_scale >= 1.30 else 316.0


func _on_self_resized() -> void:
	_update_responsive_columns()


func _scaled_px(base_px: int) -> int:
	return maxi(10, int(round(float(base_px) * _font_scale)))


func _ink_primary() -> Color:
	return COL_INK_PRIMARY_HC if _high_contrast else COL_INK_PRIMARY


func _ink_secondary() -> Color:
	return COL_INK_PRIMARY_HC if _high_contrast else COL_INK_SECONDARY


func _ink_resting() -> Color:
	return COL_INK_SECONDARY if _high_contrast else COL_INK_RESTING


func _paper_bg() -> Color:
	return COL_FOLIO_PAPER_HC if _high_contrast else COL_FOLIO_PAPER


func _apply_label_font(lbl: Label, base_px: int, col: Color) -> void:
	if lbl == null:
		return
	if _font != null:
		lbl.add_theme_font_override("font", _font)
	lbl.add_theme_font_size_override("font_size", _scaled_px(base_px))
	lbl.add_theme_color_override("font_color", col)


func _apply_button_font(btn: Button, base_px: int, normal_col: Color, active_col: Color) -> void:
	if btn == null:
		return
	if _font != null:
		btn.add_theme_font_override("font", _font)
	btn.add_theme_font_size_override("font_size", _scaled_px(base_px))
	btn.add_theme_color_override("font_color", normal_col)
	btn.add_theme_color_override("font_hover_color", active_col)
	btn.add_theme_color_override("font_pressed_color", active_col)
	btn.add_theme_color_override("font_focus_color", normal_col)


func _make_folio_panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = _paper_bg()
	sb.border_color = COL_INK_SECONDARY if _high_contrast else COL_BRASS_LINE
	sb.set_border_width_all(2 if _high_contrast else 1)
	sb.set_corner_radius_all(8)
	sb.shadow_color = Color(0.06, 0.04, 0.03, 0.28)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	return sb


func _make_banner_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("FBF8F1") if _high_contrast else Color("F1E8D8")
	sb.border_color = COL_BRASS_DEEP if _high_contrast else COL_BRASS_WIRE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	return sb


func _make_detail_panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_FOLIO_PAPER_HC if _high_contrast else COL_DETAIL_PAPER
	sb.border_color = COL_INK_SECONDARY if _high_contrast else COL_BRASS_DEEP
	sb.set_border_width_all(2 if _high_contrast else 1)
	sb.set_corner_radius_all(6)
	sb.shadow_color = Color(0.12, 0.09, 0.06, 0.10)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 2)
	return sb


func _make_art_frame_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("F3ECE0")
	sb.border_color = COL_BRASS_WIRE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _make_badge_style(witnessed: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if witnessed:
		sb.bg_color = COL_BRASS_BADGE_BG
		sb.border_color = COL_BRASS_DEEP
	else:
		sb.bg_color = Color("F6EFE3") if not _high_contrast else COL_FOLIO_PAPER_HC
		sb.border_color = COL_BRASS_WIRE if not _high_contrast else COL_BRASS_DEEP
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	return sb


func _make_focus_ring_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = COL_CINNABAR_HC if _high_contrast else COL_FOCUS_GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	return sb


func _style_secondary_paper_button(btn: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = COL_FOLIO_PAPER_HC if _high_contrast else Color("F2E9D8")
	normal.border_color = COL_INK_SECONDARY if _high_contrast else COL_BRASS_DEEP
	normal.set_border_width_all(2 if _high_contrast else 1)
	normal.set_corner_radius_all(5)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 7
	normal.content_margin_bottom = 7

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("FAF4E8")
	hover.border_color = COL_CINNABAR

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("E8DEC9")

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", _make_focus_ring_style())
	_apply_button_font(btn, 14, _ink_primary(), _ink_primary())


func _style_view_tab_button(btn: Button, active: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7

	if active:
		sb.bg_color = COL_CINNABAR_HC if _high_contrast else COL_CINNABAR
		sb.border_color = COL_INK_PRIMARY_HC if _high_contrast else COL_CINNABAR_PRESSED
		sb.set_border_width_all(1)
		var hover_act := sb.duplicate() as StyleBoxFlat
		hover_act.bg_color = COL_CINNABAR_HC if _high_contrast else COL_CINNABAR_HOVER
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", hover_act)
		btn.add_theme_stylebox_override("pressed", sb)
		btn.add_theme_stylebox_override("focus", _make_focus_ring_style())
		_apply_button_font(btn, 14, COL_CREAM_TEXT, COL_CREAM_TEXT)
	else:
		sb.bg_color = COL_FOLIO_PAPER_HC if _high_contrast else Color("F2E9D8")
		sb.border_color = COL_INK_SECONDARY if _high_contrast else COL_BRASS_LINE
		sb.set_border_width_all(1)
		var hover_inact := sb.duplicate() as StyleBoxFlat
		hover_inact.bg_color = Color("FAF4E8")
		hover_inact.border_color = COL_BRASS_DEEP
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", hover_inact)
		btn.add_theme_stylebox_override("pressed", hover_inact)
		btn.add_theme_stylebox_override("focus", _make_focus_ring_style())
		_apply_button_font(btn, 14, _ink_primary(), _ink_primary())


func _style_filter_pill_button(btn: Button, active: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	if active:
		sb.bg_color = COL_INK_PRIMARY_HC if _high_contrast else ArtPaletteTokens.WALNUT
		sb.border_color = COL_BRASS_DEEP
		sb.set_border_width_all(1)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb)
		btn.add_theme_stylebox_override("pressed", sb)
		btn.add_theme_stylebox_override("focus", _make_focus_ring_style())
		_apply_button_font(btn, 12, COL_CREAM_TEXT, COL_CREAM_TEXT)
	else:
		sb.bg_color = COL_FOLIO_PAPER_HC if _high_contrast else Color("F3EBDD")
		sb.border_color = COL_BRASS_DEEP if _high_contrast else COL_BRASS_WIRE
		sb.set_border_width_all(1)
		var hov := sb.duplicate() as StyleBoxFlat
		hov.bg_color = Color("FAF5EC")
		hov.border_color = COL_BRASS_DEEP
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", hov)
		btn.add_theme_stylebox_override("pressed", hov)
		btn.add_theme_stylebox_override("focus", _make_focus_ring_style())
		_apply_button_font(btn, 12, _ink_secondary(), _ink_primary())


func _style_shelf_card_button(btn: Button, witnessed: bool, selected: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(6)
	if selected:
		sb.bg_color = COL_FOLIO_PAPER_HC if _high_contrast else COL_CARD_SELECTED
		sb.border_color = COL_CINNABAR_HC if _high_contrast else COL_CINNABAR
		sb.set_border_width_all(2)
	elif witnessed:
		sb.bg_color = COL_FOLIO_PAPER_HC if _high_contrast else COL_CARD_WITNESSED
		sb.border_color = COL_INK_SECONDARY if _high_contrast else COL_BRASS_LINE
		sb.set_border_width_all(2 if _high_contrast else 1)
	else:
		# 温柔浅棉纸线框
		sb.bg_color = COL_FOLIO_PAPER_HC if _high_contrast else COL_CARD_UNWITNESSED
		sb.border_color = COL_BRASS_DEEP if _high_contrast else COL_BRASS_WIRE
		sb.set_border_width_all(1)

	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = COL_FOLIO_PAPER_HC if _high_contrast else Color("FFFDF7")
	hov.border_color = COL_CINNABAR if selected else COL_BRASS_DEEP

	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	btn.add_theme_stylebox_override("focus", _make_focus_ring_style())


func _style_plaque_card_button(btn: Button, witnessed: bool, selected: bool) -> void:
	# 6 枚平权终幕铭牌统一采用庄重对称的黄铜铭牌线框规格
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(6)
	if selected:
		sb.bg_color = COL_FOLIO_PAPER_HC if _high_contrast else COL_CARD_SELECTED
		sb.border_color = COL_CINNABAR_HC if _high_contrast else COL_CINNABAR
		sb.set_border_width_all(2)
	elif witnessed:
		sb.bg_color = COL_FOLIO_PAPER_HC if _high_contrast else COL_CARD_WITNESSED
		sb.border_color = COL_INK_SECONDARY if _high_contrast else COL_BRASS_DEEP
		sb.set_border_width_all(2 if _high_contrast else 1)
	else:
		sb.bg_color = COL_FOLIO_PAPER_HC if _high_contrast else COL_CARD_UNWITNESSED
		sb.border_color = COL_BRASS_DEEP if _high_contrast else COL_BRASS_WIRE
		sb.set_border_width_all(1)

	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = COL_FOLIO_PAPER_HC if _high_contrast else Color("FFFDF7")
	hov.border_color = COL_CINNABAR if selected else COL_BRASS_DEEP

	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	btn.add_theme_stylebox_override("focus", _make_focus_ring_style())


# ==============================================================================
# 文本格式化与交互辅助
# ==============================================================================

func _format_quadrant_tag(quad_id: String) -> String:
	var loc_map: Dictionary = {
		"QUAD_DESK": _tr_local("hud.quad_desk", "书桌"),
		"QUAD_WINDOW": _tr_local("hud.quad_window", "雨窗"),
		"QUAD_KITCHEN_CORNER": _tr_local("hud.quad_kitchen", "餐角"),
		"QUAD_SHELF": _tr_local("hud.quad_shelf", "陈列架"),
	}
	var label: String = str(loc_map.get(quad_id, QUAD_FALLBACK_LABELS.get(quad_id, quad_id)))
	if _colorblind_dual:
		var glyph: String = str(QUAD_DUAL_GLYPHS.get(quad_id, "▪"))
		return "%s %s" % [glyph, label]
	return label


func _format_quadrant_filter_label(quad_id: String) -> String:
	if quad_id == QUAD_ALL:
		var all_lbl: String = "全部象限"
		return ("◇ " + all_lbl) if _colorblind_dual else all_lbl
	return _format_quadrant_tag(quad_id)


func _resolve_prop_journal_text(prop_dict: Dictionary) -> String:
	var safe_flag: bool = bool(prop_dict.get("reconcile_safe", true))
	if _do_not_prompt_reconcile and not safe_flag:
		var neutral_copy: String = str(prop_dict.get("neutral_journal_text_zh", ""))
		if not neutral_copy.is_empty():
			return neutral_copy
		return "餐角安静留着的一罐日常小菜。"
	return str(prop_dict.get("journal_text_zh", ""))


func _format_pack_chips_inline(pack_ids: Array[String]) -> String:
	if pack_ids.is_empty():
		return "桌边停留过的旧物"
	var parts: Array[String] = []
	for pid: String in pack_ids:
		parts.append(str(_life_pack_labels.get(pid, pid)))
	return "见证日常：" + " · ".join(parts)


func _format_pack_list_multiline(pack_ids: Array[String]) -> String:
	if pack_ids.is_empty():
		return "已在桌边见证并收录。"
	var lines: Array[String] = []
	for pid: String in pack_ids:
		var label: String = str(_life_pack_labels.get(pid, pid))
		lines.append("· %s（%s）" % [label, pid])
	return "\n".join(lines)


func _format_node_gentle_hint(node_id: String) -> String:
	if node_id.is_empty():
		return "日常夜色"
	if node_id.begins_with("INT_"):
		return "桌边间奏（%s）" % node_id
	if node_id.begins_with("LVL_"):
		return "夜色书页（%s）" % node_id
	return node_id


func _get_plaque_by_id(ending_id: String) -> Dictionary:
	for plaque: Dictionary in _plaques_catalog:
		if str(plaque.get("ending_id", "")) == ending_id:
			return plaque
	return {}


func _on_back_pressed() -> void:
	_play_ui_sound("FOLEY_PAGE_TURN_JOURNAL")
	back_requested.emit()


func _play_ui_sound(cue_id: String) -> void:
	var ad: Node = _get_autoload("/root/AudioDirector")
	if ad != null:
		if ad.has_method("play_cue"):
			ad.call("play_cue", cue_id)
			return
		if ad.has_method("play"):
			ad.call("play", cue_id)
			return
	var legacy_sfx: Node = _get_autoload("/root/Sfx")
	if legacy_sfx != null and legacy_sfx.has_method("play"):
		var alias: String = "page_flip" if cue_id.contains("PAGE") else "click"
		legacy_sfx.call("play", alias)
