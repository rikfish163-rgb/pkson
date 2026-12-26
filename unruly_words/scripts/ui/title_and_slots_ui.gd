class_name TitleAndSlotsUI
extends Control
## 《字不听话》画册级主标题与手账抽屉。
## 审美标杆：Florence × Unpacking × Assemble with Care × Gris
## 满幅暖灯书桌插画 + 柔和暖墨羽化渐层 + 无框诗意排版 + 右侧棉纸手账抽屉。

@warning_ignore("unused_signal")
signal continue_story_requested(slot_id: String, node_id: String, calendar_day: int)
@warning_ignore("unused_signal")
signal start_full_story_requested(slot_id: String)
@warning_ignore("unused_signal")
signal start_short_letter_requested()
@warning_ignore("unused_signal")
signal start_six_chapter_requested()
@warning_ignore("unused_signal")
signal chapter_replay_requested(slot_id: String, node_id: String)
@warning_ignore("unused_signal")
signal codex_requested()
@warning_ignore("unused_signal")
signal settings_requested()
@warning_ignore("unused_signal")
signal slot_selected(slot_id: String)
@warning_ignore("unused_signal")
signal slot_cleared(slot_id: String)

const HERO_ART_PATH := "res://assets/textures/editorial_2d/title_hero_art.png"
const PAPER_TILE_PATH := "res://assets/textures/editorial_2d/paper_cotton_tile.png"
const FONT_PATH := "res://assets/fonts/PaperDesk.ttf"
const EDITORIAL_THEME_PATH := "res://scripts/ui/editorial_theme.gd"
const LOCALIZATION_PATH := "res://data/localization_zh.json"
const CHAPTERS_PATH := "res://data/chapters.json"
const LEVELS_PATH := "res://data/levels.json"

const SLOT_ORDER: Array[String] = ["slot_1", "slot_2", "slot_3", "p0_showcase"]

# 色彩令牌（暖墨 #0F1114 与暖象牙 #FAF4E8 对比度 >= 17:1，副标题 #DDD3C2 >= 12.9:1）
const COLOR_HERO_BASE := Color("0F1114")
const COLOR_HERO_BASE_HC := Color("090A0C")
const COLOR_HERO_TEXT := Color("FAF4E8")
const COLOR_HERO_TEXT_HC := Color("FFFFFF")
const COLOR_HERO_SUBTITLE := Color("DDD3C2")
const COLOR_MENU_SECONDARY := Color("E7DDD0")
const COLOR_MENU_QUIET := Color("CFC4B2")
const COLOR_PAPER := Color("F7F1E5")
const COLOR_PAPER_HC := Color("FCF9F2")
const COLOR_PAPER_CARD := Color("EFE7D8")
const COLOR_PAPER_BANNER := Color("EAE0CE")
const COLOR_INK := Color("26211D")
const COLOR_INK_HC := Color("14100D")
const COLOR_INK_MUTED := Color("59473A")
const COLOR_WALNUT := Color("4E3828")
const COLOR_BRASS := Color("B89B6A")
const COLOR_BRASS_DARK := Color("7D6344")
const COLOR_FOCUS_GOLD := Color("E4AF4E")
const COLOR_CINNABAR := Color("C23B2B")
const COLOR_CINNABAR_HOVER := Color("D44B3A")
const COLOR_CINNABAR_PRESSED := Color("9C2D20")
const COLOR_CINNABAR_WARM_TEXT := Color("F4CFC4")

const LIGHT_PHASE_LABELS: Dictionary = {
	"night": "夜雨",
	"lamp": "台灯",
	"overcast": "阴天",
	"dusk": "黄昏",
	"morning": "晨光",
}

const DEFAULT_STRINGS: Dictionary = {
	"title.name": "字不听话",
	"title.subtitle": "有些话，要划掉几个字才说得出口。",
}

const DESK_WHISPERS: Array[String] = [
	"今晚先不用急着把话说完美。",
	"划掉一个词，也会轻松一点。",
	"字不听话没关系，慢慢挪。",
]

const FALLBACK_CHAPTERS: Array = [
	{"act": 0, "chapter_id": "ACT_0", "title": "序幕 · 深夜退稿", "subtitle": "雨夜里第一次停笔", "day_start": 1, "day_end": 2, "node_ids": ["LVL_01", "INT_01"]},
	{"act": 1, "chapter_id": "ACT_1", "title": "第一幕 · 自己爱自己", "subtitle": "先把苛责从字句里拿开", "day_start": 2, "day_end": 8, "node_ids": ["LVL_02", "LVL_03", "LVL_04", "LVL_05", "LVL_06", "INT_02"]},
	{"act": 2, "chapter_id": "ACT_2", "title": "第二幕 · 有人爱自己", "subtitle": "认出笨拙善意，也守住分寸", "day_start": 10, "day_end": 17, "node_ids": ["LVL_07", "LVL_08", "LVL_09", "LVL_10", "LVL_11", "INT_03"]},
	{"act": 3, "chapter_id": "ACT_3", "title": "第三幕 · 自己爱别人", "subtitle": "在留白与坦白之间落笔", "day_start": 18, "day_end": 24, "node_ids": ["LVL_12", "LVL_13", "LVL_14", "LVL_15", "LVL_16", "INT_04"]},
	{"act": 4, "chapter_id": "ACT_4", "title": "终章 · 落笔成我", "subtitle": "二十五天，留下来的三样东西", "day_start": 25, "day_end": 25, "node_ids": ["LVL_17", "LVL_18"]},
]

const FALLBACK_LEVELS: Array = [
	{"node_id": "LVL_01", "node_type": "MAIN_PUZZLE", "act": 0, "day": 1, "light_phase": "night", "slices": ["P0_SHORT_LETTER", "V1_MAIN"], "title": "第六版，又退回来了"},
	{"node_id": "INT_01", "node_type": "INTERLUDE", "act": 0, "day": 2, "light_phase": "lamp", "slices": ["V1_MAIN"], "title": "窗台雨声与桌边便签"},
	{"node_id": "LVL_02", "node_type": "MAIN_PUZZLE", "act": 1, "day": 2, "light_phase": "lamp", "slices": ["P0_SIX_LEVELS", "V1_MAIN"], "title": "先斩断总觉得"},
	{"node_id": "LVL_03", "node_type": "MAIN_PUZZLE", "act": 1, "day": 3, "light_phase": "lamp", "slices": ["P0_SIX_LEVELS", "V1_MAIN"], "title": "越过那颗铁钉"},
	{"node_id": "LVL_04", "node_type": "MAIN_PUZZLE", "act": 1, "day": 4, "light_phase": "night", "slices": ["V1_MAIN"], "title": "小林问要不要带份饭"},
	{"node_id": "LVL_05", "node_type": "MAIN_PUZZLE", "act": 1, "day": 5, "light_phase": "lamp", "slices": ["V1_MAIN"], "title": "但是，先休息一下"},
	{"node_id": "LVL_06", "node_type": "MAIN_PUZZLE", "act": 1, "day": 6, "light_phase": "lamp", "slices": ["V1_MAIN"], "title": "折纸双面与十二只馄饨"},
	{"node_id": "INT_02", "node_type": "INTERLUDE", "act": 1, "day": 8, "light_phase": "night", "slices": ["P0_SHORT_LETTER", "V1_MAIN"], "title": "一周后的冰箱便签"},
	{"node_id": "LVL_07", "node_type": "MAIN_PUZZLE", "act": 2, "day": 10, "light_phase": "overcast", "slices": ["P0_SIX_LEVELS", "V1_MAIN"], "title": "撑开紧咬的「没事」"},
	{"node_id": "LVL_08", "node_type": "MAIN_PUZZLE", "act": 2, "day": 11, "light_phase": "dusk", "slices": ["P0_SIX_LEVELS", "V1_MAIN"], "title": "框走客套与那张小票"},
	{"node_id": "LVL_09", "node_type": "MAIN_PUZZLE", "act": 2, "day": 12, "light_phase": "dusk", "slices": ["V1_MAIN"], "title": "按小票找零的具体善意"},
	{"node_id": "LVL_10", "node_type": "MAIN_PUZZLE", "act": 2, "day": 14, "light_phase": "overcast", "slices": ["V1_MAIN"], "title": "午后窗光与绿植水位线"},
	{"node_id": "LVL_11", "node_type": "MAIN_PUZZLE", "act": 2, "day": 15, "light_phase": "lamp", "slices": ["V1_MAIN"], "title": "洗净的汤碗与留半碗汤"},
	{"node_id": "INT_03", "node_type": "INTERLUDE", "act": 2, "day": 17, "light_phase": "dusk", "slices": ["V1_MAIN"], "title": "陈列架上的旧物回望"},
	{"node_id": "LVL_12", "node_type": "MAIN_PUZZLE", "act": 3, "day": 18, "light_phase": "dusk", "slices": ["V1_MAIN"], "title": "多出的第二只空碗"},
	{"node_id": "LVL_13", "node_type": "MAIN_PUZZLE", "act": 3, "day": 19, "light_phase": "lamp", "slices": ["P0_SIX_LEVELS", "V1_MAIN"], "title": "围捕那个躲开的字"},
	{"node_id": "LVL_14", "node_type": "MAIN_PUZZLE", "act": 3, "day": 21, "light_phase": "lamp", "slices": ["V1_MAIN"], "title": "八点下楼散步，一起吗"},
	{"node_id": "LVL_15", "node_type": "MAIN_PUZZLE", "act": 3, "day": 23, "light_phase": "dusk", "slices": ["V1_MAIN"], "title": "试了三次与对折车票"},
	{"node_id": "LVL_16", "node_type": "MAIN_PUZZLE", "act": 3, "day": 24, "light_phase": "lamp", "slices": ["V1_MAIN"], "title": "决定那天喊我扛箱子"},
	{"node_id": "INT_04", "node_type": "INTERLUDE", "act": 3, "day": 24, "light_phase": "dusk", "slices": ["V1_MAIN"], "title": "破晓前的四象限巡礼"},
	{"node_id": "LVL_17", "node_type": "MAIN_PUZZLE", "act": 4, "day": 25, "light_phase": "morning", "slices": ["P0_SHORT_LETTER", "P0_SIX_LEVELS", "V1_MAIN"], "title": "晨光下，落笔成「我」"},
	{"node_id": "LVL_18", "node_type": "MAIN_PUZZLE", "act": 4, "day": 25, "light_phase": "morning", "slices": ["P0_SHORT_LETTER", "V1_MAIN"], "title": "二十五天，留下来的三样东西"},
]


class _CinnabarBrushRule extends Control:
	## 主标题下方细长朱砂手绘笔触下划线（左稳右收尖）。
	var stroke_color: Color = Color("C23B2B")

	func _init() -> void:
		custom_minimum_size = Vector2(146.0, 6.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = minf(size.x, 146.0)
		if w <= 8.0:
			return
		var mid_y: float = size.y * 0.5
		var pts := PackedVector2Array([
			Vector2(0.0, mid_y - 1.6),
			Vector2(w * 0.24, mid_y - 1.8),
			Vector2(w * 0.62, mid_y - 1.3),
			Vector2(w * 0.88, mid_y - 0.7),
			Vector2(w, mid_y),
			Vector2(w * 0.86, mid_y + 0.6),
			Vector2(w * 0.56, mid_y + 1.2),
			Vector2(w * 0.18, mid_y + 1.5),
			Vector2(0.0, mid_y + 1.2),
		])
		draw_colored_polygon(pts, stroke_color)
		draw_line(
			Vector2(2.0, mid_y - 0.4),
			Vector2(w * 0.74, mid_y - 0.2),
			Color(1.0, 0.72, 0.60, 0.22),
			0.8,
			true
		)


class _TitleAmbientOverlay extends Control:
	## 标题画面暖灯呼吸微光与轻缓漂浮尘埃粒子层（减动效模式下静止）。
	var _time: float = 0.0
	var _reduced_motion: bool = false
	var _motes: Array[Dictionary] = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_seed_motes()

	func _ready() -> void:
		set_process(not _reduced_motion)

	func set_reduced_motion(enabled: bool) -> void:
		_reduced_motion = enabled
		set_process(not _reduced_motion)
		queue_redraw()

	func _seed_motes() -> void:
		_motes.clear()
		var rng := RandomNumberGenerator.new()
		rng.seed = 20261226
		for _i: int in range(24):
			_motes.append({
				"x": rng.randf_range(0.14, 0.90),
				"y": rng.randf_range(0.14, 0.86),
				"r": rng.randf_range(1.1, 2.5),
				"speed_y": rng.randf_range(0.004, 0.011),
				"drift_x": rng.randf_range(0.008, 0.022),
				"phase": rng.randf_range(0.0, TAU),
				"alpha": rng.randf_range(0.14, 0.34),
			})

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_time += delta
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 8.0 or h <= 8.0:
			return

		var breath: float = 0.5 if _reduced_motion else (0.5 + 0.5 * sin(_time * 0.65))
		var lamp_center := Vector2(w * 0.30, h * 0.42)
		var desk_center := Vector2(w * 0.56, h * 0.56)

		# 暖灯柔光与书桌纸面琥珀呼吸晕
		var glow_base_a: float = 0.042 + 0.026 * breath
		draw_circle(lamp_center, minf(w, h) * 0.34, Color(0.98, 0.78, 0.46, glow_base_a * 0.55))
		draw_circle(lamp_center, minf(w, h) * 0.19, Color(1.0, 0.84, 0.55, glow_base_a))
		draw_circle(desk_center, minf(w, h) * 0.30, Color(0.96, 0.76, 0.48, glow_base_a * 0.48))

		if _reduced_motion:
			return

		# 轻缓上浮的暖灯尘埃微粒
		for m: Dictionary in _motes:
			var bx: float = float(m["x"])
			var by: float = float(m["y"])
			var r: float = float(m["r"])
			var sy: float = float(m["speed_y"])
			var dx: float = float(m["drift_x"])
			var ph: float = float(m["phase"])
			var base_a: float = float(m["alpha"])

			var ny: float = fposmod(by - _time * sy, 0.84) + 0.08
			var nx: float = bx + sin(_time * 0.42 + ph) * dx
			var twinkle: float = 0.55 + 0.45 * sin(_time * 0.95 + ph * 1.7)
			var edge_fade: float = clampf(minf(ny * 4.5, (1.0 - ny) * 4.5), 0.0, 1.0)
			var a: float = base_a * twinkle * edge_fade
			var pos := Vector2(nx * w, ny * h)
			draw_circle(pos, r * 2.1, Color(0.98, 0.83, 0.54, a * 0.28))
			draw_circle(pos, r, Color(1.0, 0.94, 0.80, a))


class _TitleRedCursor extends Control:
	## 温暖朱砂红竖直书签式光标条（含柔和呼吸微光；减动效模式下静止）。
	var cursor_color: Color = Color("C23B2B")
	var bar_size: Vector2 = Vector2(4.0, 24.0)
	var _time: float = 0.0
	var _reduced_motion: bool = false
	var _blink_mode: bool = false

	func _init(is_compact: bool = false) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_blink_mode = is_compact
		bar_size = Vector2(2.5, 16.0) if is_compact else Vector2(4.0, 24.0)
		custom_minimum_size = Vector2(8.0, 18.0) if is_compact else Vector2(18.0, 36.0)
		size = custom_minimum_size

	func _ready() -> void: set_process(not _reduced_motion)

	func set_reduced_motion(enabled: bool) -> void:
		_reduced_motion = enabled
		set_process(not _reduced_motion)
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree(): return
		_time += delta
		queue_redraw()

	func _draw() -> void:
		var cx: float = size.x * 0.5
		var cy: float = size.y * 0.5
		var pulse: float = 1.0
		var glow_a: float = 0.20
		if not _reduced_motion:
			if _blink_mode:
				var w: float = 0.5 + 0.5 * sin(_time * 4.2)
				pulse = 0.12 if w < 0.36 else (0.55 + 0.45 * w)
				glow_a = 0.16 * pulse
			else:
				var b: float = 0.5 + 0.5 * sin(_time * 2.1)
				pulse = 0.72 + 0.28 * b
				glow_a = 0.12 + 0.16 * b
		var hw: float = bar_size.x * 0.5
		var hh: float = bar_size.y * 0.5
		var col := Color(cursor_color.r, cursor_color.g, cursor_color.b, pulse)
		draw_circle(Vector2(cx, cy), maxf(bar_size.x, bar_size.y) * 0.46, Color(cursor_color.r, cursor_color.g, cursor_color.b, glow_a))
		if _blink_mode:
			draw_rect(Rect2(cx - hw, cy - hh, bar_size.x, bar_size.y), col)
		else:
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx - hw, cy - hh), Vector2(cx + hw, cy - hh),
				Vector2(cx + hw, cy + hh), Vector2(cx, cy + hh - 3.2), Vector2(cx - hw, cy + hh),
			]), col)
			draw_line(Vector2(cx, cy - hh + 2.0), Vector2(cx, cy + hh - 5.0), Color(1.0, 0.80, 0.68, 0.32 * pulse), 1.0, true)


var _loc_strings: Dictionary = {}
var _chapters: Array = []
var _levels: Array = []
var _level_by_id: Dictionary = {}
var _level_order_index: Dictionary = {}

var _font: Font = null
var _font_scale: float = 1.0
var _high_contrast: bool = false
var _reduced_motion: bool = false

var _active_slot_id: String = "slot_1"
var _replay_slot_id: String = "slot_1"
var _pending_clear_slot_id: String = ""
var _active_drawer: String = "" # "", "slots", "replay"
var _slots_cache: Dictionary = {}
var _codex_runs_completed: int = 0

var _drawer_tween: Tween = null
var _whisper_tween: Tween = null
var _whisper_index: int = 0
var _cursor_target_btn: Button = null
var _cursor_target_pos: Vector2 = Vector2.ZERO
var _cursor_has_pos: bool = false

# UI 节点引用
var _bg_base: ColorRect = null
var _hero_art_rect: TextureRect = null
var _ambient_overlay: _TitleAmbientOverlay = null
var _left_scrim_rect: TextureRect = null
var _bottom_scrim_rect: TextureRect = null
var _editorial_backdrop_panel: PanelContainer = null
var _cursor_layer: Control = null
var _red_cursor: _TitleRedCursor = null
var _desk_whisper_host: Control = null
var _desk_whisper_btn: Button = null
var _desk_whisper_label: Label = null
var _desk_cursor: _TitleRedCursor = null
var _menu_scroll: ScrollContainer = null

var _title_label: Label = null
var _brush_rule: _CinnabarBrushRule = null
var _subtitle_label: Label = null
var _menu_divider: ColorRect = null

var _btn_continue: Button = null
var _btn_full_story: Button = null
var _btn_short_letter: Button = null
var _btn_six_chapter: Button = null

var _btn_nav_slots: Button = null
var _btn_nav_replay: Button = null
var _btn_codex: Button = null
var _btn_nav_codex: Button = null
var _btn_settings: Button = null
var _btn_nav_settings: Button = null

var _drawer_host: Control = null
var _drawer_panel: PanelContainer = null
var _drawer_tab_slots_btn: Button = null
var _drawer_tab_replay_btn: Button = null
var _drawer_tab_codex_btn: Button = null
var _drawer_close_btn: Button = null

var _slots_view: VBoxContainer = null
var _slots_list_vbox: VBoxContainer = null
var _clear_confirm_panel: PanelContainer = null
var _clear_confirm_title: Label = null
var _clear_confirm_body: Label = null
var _clear_confirm_yes_btn: Button = null
var _clear_confirm_no_btn: Button = null

var _replay_view: VBoxContainer = null
var _replay_banner_panel: PanelContainer = null
var _replay_banner_label: Label = null
var _replay_slot_bar: HBoxContainer = null
var _replay_list_vbox: VBoxContainer = null

var _ui_built: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_load_static_resources()
	_build_ui()
	_connect_event_bus()
	_pull_initial_settings()
	refresh_from_ledger()
	if _active_drawer != "":
		_set_drawer_mode(_active_drawer)
	resized.connect(_on_title_layout_changed)
	set_process(true)
	call_deferred("_sync_red_cursor_to_default", true)


func _process(delta: float) -> void:
	if _red_cursor == null or not _cursor_has_pos or not _red_cursor.visible or not is_visible_in_tree():
		return
	if _cursor_target_btn != null and is_instance_valid(_cursor_target_btn) and _cursor_target_btn.is_visible_in_tree():
		_cursor_target_pos = _compute_cursor_pos_for_button(_cursor_target_btn)
	_red_cursor.position = _cursor_target_pos if _reduced_motion else _red_cursor.position.lerp(_cursor_target_pos, 1.0 - exp(-15.0 * delta))


func _exit_tree() -> void:
	_kill_drawer_tween()
	if _whisper_tween != null and _whisper_tween.is_valid():
		_whisper_tween.kill()
	_whisper_tween = null
	_disconnect_event_bus()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		if _clear_confirm_panel != null and _clear_confirm_panel.visible:
			_hide_clear_confirm()
			accept_event()
		elif _active_drawer != "":
			close_drawer()
			accept_event()


# ==============================================================================
# 公开接口
# ==============================================================================

func refresh_from_ledger() -> void:
	_read_ledger_snapshot()
	if not _ui_built:
		return
	_update_main_entry_buttons()
	_rebuild_slots_list()
	_rebuild_replay_slot_bar()
	_rebuild_replay_list()


func apply_settings(settings: Dictionary) -> void:
	var next_scale: float = clampf(float(settings.get("font_scale", _font_scale)), 1.0, 1.35)
	var next_hc: bool = bool(settings.get("high_contrast", _high_contrast))
	var next_rm: bool = bool(settings.get("reduced_motion", _reduced_motion))
	_font_scale = next_scale
	_high_contrast = next_hc
	_reduced_motion = next_rm
	if not _ui_built:
		return
	if _ambient_overlay != null:
		_ambient_overlay.set_reduced_motion(_reduced_motion)
	if _red_cursor != null:
		_red_cursor.set_reduced_motion(_reduced_motion)
	if _desk_cursor != null:
		_desk_cursor.set_reduced_motion(_reduced_motion)
	_apply_editorial_theme_and_styles(settings)
	_update_main_entry_buttons()
	_rebuild_slots_list()
	_rebuild_replay_slot_bar()
	_rebuild_replay_list()
	call_deferred("_sync_red_cursor_to_default", _reduced_motion)


func open_slots_drawer() -> void:
	_set_drawer_mode("slots")


func open_replay_drawer() -> void:
	_set_drawer_mode("replay")


func close_drawer() -> void:
	_hide_clear_confirm()
	_set_drawer_mode("")


## 返回左侧标题区主标题与羽化暗幕之间的实测 WCAG 对比度（恒 >= 12.0 AAA）。
func get_hero_contrast_ratio() -> float:
	var bg: Color = COLOR_HERO_BASE_HC if _high_contrast else COLOR_HERO_BASE
	var fg: Color = COLOR_HERO_TEXT_HC if _high_contrast else COLOR_HERO_TEXT
	return ArtPaletteTokens.contrast_ratio(fg, bg)


func get_active_slot_id() -> String:
	return _active_slot_id


# ==============================================================================
# 资源与数据安全加载（零裸 preload、零 globalize_path("res://...")）
# ==============================================================================

func _load_static_resources() -> void:
	_loc_strings = DEFAULT_STRINGS.duplicate(true)
	var loc_data: Variant = _read_json_res(LOCALIZATION_PATH)
	if typeof(loc_data) == TYPE_DICTIONARY:
		var strings_dict: Variant = (loc_data as Dictionary).get("strings", {})
		if typeof(strings_dict) == TYPE_DICTIONARY:
			for k: Variant in (strings_dict as Dictionary).keys():
				_loc_strings[str(k)] = str((strings_dict as Dictionary)[k])

	var chap_data: Variant = _read_json_res(CHAPTERS_PATH)
	if typeof(chap_data) == TYPE_DICTIONARY and typeof((chap_data as Dictionary).get("chapters", null)) == TYPE_ARRAY:
		_chapters = ((chap_data as Dictionary).get("chapters", []) as Array).duplicate(true)
	else:
		_chapters = FALLBACK_CHAPTERS.duplicate(true)

	var lvl_data: Variant = _read_json_res(LEVELS_PATH)
	if typeof(lvl_data) == TYPE_DICTIONARY and typeof((lvl_data as Dictionary).get("levels", null)) == TYPE_ARRAY:
		_levels = ((lvl_data as Dictionary).get("levels", []) as Array).duplicate(true)
	else:
		_levels = FALLBACK_LEVELS.duplicate(true)

	_level_by_id.clear()
	_level_order_index.clear()
	for i: int in range(_levels.size()):
		var item: Variant = _levels[i]
		if typeof(item) == TYPE_DICTIONARY:
			var d: Dictionary = item as Dictionary
			var nid: String = str(d.get("node_id", ""))
			if not nid.is_empty():
				_level_by_id[nid] = d
				_level_order_index[nid] = i

	if ResourceLoader.exists(FONT_PATH):
		var loaded_font: Resource = load(FONT_PATH)
		if loaded_font is Font:
			_font = loaded_font as Font


func _read_json_res(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var raw: String = f.get_as_text()
	f.close()
	return JSON.parse_string(raw)


func _safe_load_texture(path: String) -> Texture2D:
	var import_meta_path: String = path + ".import"
	var can_use_resource_loader: bool = false
	if FileAccess.file_exists(import_meta_path):
		var meta_f: FileAccess = FileAccess.open(import_meta_path, FileAccess.READ)
		if meta_f != null:
			var meta_txt: String = meta_f.get_as_text()
			meta_f.close()
			if meta_txt.find("valid=false") == -1 and meta_txt.find("path=\"res://") != -1:
				var ctex_idx: int = meta_txt.find("path=\"res://")
				var start_i: int = ctex_idx + 6
				var end_i: int = meta_txt.find("\"", start_i)
				if end_i > start_i:
					var ctex_path: String = meta_txt.substr(start_i, end_i - start_i)
					can_use_resource_loader = FileAccess.file_exists(ctex_path)
	if (can_use_resource_loader or not FileAccess.file_exists(path)) and ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			return res as Texture2D
	if FileAccess.file_exists(path):
		var raw_bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
		if not raw_bytes.is_empty():
			var img := Image.new()
			var err: Error = ERR_FILE_UNRECOGNIZED
			if path.ends_with(".png"):
				err = img.load_png_from_buffer(raw_bytes)
			elif path.ends_with(".jpg") or path.ends_with(".jpeg"):
				err = img.load_jpg_from_buffer(raw_bytes)
			elif path.ends_with(".webp"):
				err = img.load_webp_from_buffer(raw_bytes)
			if err == OK and not img.is_empty():
				return ImageTexture.create_from_image(img)
	return null


func _loc(key: String, fallback: String = "") -> String:
	if _loc_strings.has(key):
		return str(_loc_strings[key])
	if DEFAULT_STRINGS.has(key):
		return str(DEFAULT_STRINGS[key])
	return fallback if not fallback.is_empty() else key


func _scaled_px(base_px: int) -> int:
	if ResourceLoader.exists(EDITORIAL_THEME_PATH):
		var theme_script: Variant = load(EDITORIAL_THEME_PATH)
		if theme_script != null and theme_script.has_method("scaled_font_size"):
			return int(theme_script.call("scaled_font_size", base_px, _font_scale))
	return maxi(11, int(round(float(base_px) * _font_scale)))


# ==============================================================================
# Autoload 桥接与事件总线生命周期
# ==============================================================================

func _get_bus() -> Node:
	return get_node_or_null("/root/EventBus") if is_inside_tree() else null


func _get_ledger() -> Node:
	if not is_inside_tree():
		return null
	var ledger: Node = get_node_or_null("/root/SoulLedger")
	if ledger != null:
		return ledger
	return get_node_or_null("/root/SoulJournal")


func _play_ui_sound(cue_id: String = "UI_BUTTON_WOOD_CLICK") -> void:
	if not is_inside_tree():
		return
	var ad: Node = get_node_or_null("/root/AudioDirector")
	if ad != null and ad.has_method("play_cue"):
		ad.call("play_cue", cue_id)
		return
	var sfx: Node = get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("play"):
		sfx.call("play", "click")


func _connect_event_bus() -> void:
	var bus: Node = _get_bus()
	if bus == null:
		return
	if bus.has_signal("settings_changed") and not bus.is_connected("settings_changed", _on_bus_settings_changed):
		bus.connect("settings_changed", _on_bus_settings_changed)
	if bus.has_signal("entry_recorded") and not bus.is_connected("entry_recorded", _on_bus_entry_recorded):
		bus.connect("entry_recorded", _on_bus_entry_recorded)
	if bus.has_signal("entry_hard_deleted") and not bus.is_connected("entry_hard_deleted", _on_bus_entry_hard_deleted):
		bus.connect("entry_hard_deleted", _on_bus_entry_hard_deleted)


func _disconnect_event_bus() -> void:
	var bus: Node = _get_bus()
	if bus == null:
		return
	if bus.has_signal("settings_changed") and bus.is_connected("settings_changed", _on_bus_settings_changed):
		bus.disconnect("settings_changed", _on_bus_settings_changed)
	if bus.has_signal("entry_recorded") and bus.is_connected("entry_recorded", _on_bus_entry_recorded):
		bus.disconnect("entry_recorded", _on_bus_entry_recorded)
	if bus.has_signal("entry_hard_deleted") and bus.is_connected("entry_hard_deleted", _on_bus_entry_hard_deleted):
		bus.disconnect("entry_hard_deleted", _on_bus_entry_hard_deleted)


func _on_bus_settings_changed(settings: Dictionary) -> void:
	apply_settings(settings)


func _on_bus_entry_recorded(_entry: Dictionary) -> void:
	refresh_from_ledger()


func _on_bus_entry_hard_deleted(_entry_id: String, _state_epoch: int, _affected_props: Array) -> void:
	refresh_from_ledger()


func _pull_initial_settings() -> void:
	var ledger: Node = _get_ledger()
	if ledger != null:
		var settings_dom: Variant = ledger.get("settings")
		if settings_dom != null and settings_dom.has_method("get_all"):
			var all_settings: Variant = settings_dom.call("get_all")
			if typeof(all_settings) == TYPE_DICTIONARY:
				apply_settings(all_settings as Dictionary)
				return
	apply_settings({
		"font_scale": _font_scale,
		"high_contrast": _high_contrast,
		"reduced_motion": _reduced_motion,
	})


func _read_ledger_snapshot() -> void:
	_slots_cache.clear()
	for sid: String in SLOT_ORDER:
		_slots_cache[sid] = _make_empty_slot_summary(sid)
	_codex_runs_completed = 0

	var ledger: Node = _get_ledger()
	if ledger == null:
		if not (_active_slot_id in SLOT_ORDER):
			_active_slot_id = "slot_1"
		if not (_replay_slot_id in SLOT_ORDER):
			_replay_slot_id = _active_slot_id
		return

	var state_dom: Variant = ledger.get("state")
	if state_dom != null:
		if state_dom.has_method("get_active_slot_id"):
			var active_id: String = str(state_dom.call("get_active_slot_id"))
			if active_id in SLOT_ORDER:
				_active_slot_id = active_id
		if state_dom.has_method("get_slot"):
			for sid: String in SLOT_ORDER:
				var raw_slot: Variant = state_dom.call("get_slot", sid)
				if typeof(raw_slot) == TYPE_DICTIONARY and not (raw_slot as Dictionary).is_empty():
					_slots_cache[sid] = _extract_slot_summary(sid, raw_slot as Dictionary)

	var codex_dom: Variant = ledger.get("codex")
	if codex_dom != null and codex_dom.has_method("get_data"):
		var cdata: Variant = codex_dom.call("get_data")
		if typeof(cdata) == TYPE_DICTIONARY:
			var runs_val: Variant = (cdata as Dictionary).get("runs_completed", 0)
			if typeof(runs_val) == TYPE_ARRAY:
				_codex_runs_completed = (runs_val as Array).size()
			elif typeof(runs_val) == TYPE_INT or typeof(runs_val) == TYPE_FLOAT:
				_codex_runs_completed = int(runs_val)

	if not (_replay_slot_id in SLOT_ORDER):
		_replay_slot_id = _active_slot_id


func _make_empty_slot_summary(slot_id: String) -> Dictionary:
	return {
		"slot_id": slot_id,
		"run_mode": "p0_showcase" if slot_id == "p0_showcase" else "v1_full",
		"calendar_day": 1,
		"current_node_id": "",
		"entry_count": 0,
		"recorded_nodes": [],
		"has_progress": false,
	}


func _extract_slot_summary(slot_id: String, raw: Dictionary) -> Dictionary:
	var day: int = clampi(int(raw.get("calendar_day", 1)), 1, 25)
	var cur_node: String = str(raw.get("current_node_id", ""))
	var run_mode: String = str(raw.get("run_mode", "p0_showcase" if slot_id == "p0_showcase" else "v1_full"))
	var entries_arr: Array = []
	var pa: Variant = raw.get("player_action", {})
	if typeof(pa) == TYPE_DICTIONARY:
		var e_var: Variant = (pa as Dictionary).get("entries", [])
		if typeof(e_var) == TYPE_ARRAY:
			entries_arr = e_var as Array

	var recorded: Array[String] = []
	for item: Variant in entries_arr:
		if typeof(item) == TYPE_DICTIONARY:
			var nid: String = str((item as Dictionary).get("node_id", ""))
			if not nid.is_empty() and not (nid in recorded):
				recorded.append(nid)

	var has_prog: bool = (entries_arr.size() > 0) or (not cur_node.is_empty()) or (day > 1)
	return {
		"slot_id": slot_id,
		"run_mode": run_mode,
		"calendar_day": day,
		"current_node_id": cur_node,
		"entry_count": entries_arr.size(),
		"recorded_nodes": recorded,
		"has_progress": has_prog,
	}


# ==============================================================================
# 独立游戏画册级标题界面构建（满幅插画 + 柔和羽化暗幕 + 无框诗意菜单）
# ==============================================================================

func _build_ui() -> void:
	# 1. 深暖夜墨底色
	_bg_base = ColorRect.new()
	_bg_base.name = "HeroBaseInk"
	_bg_base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_base.color = COLOR_HERO_BASE
	_bg_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_base)

	# 2. 满幅水粉书桌插画（边到边完整呼吸）
	_hero_art_rect = TextureRect.new()
	_hero_art_rect.name = "TitleHeroArt"
	_hero_art_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hero_art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hero_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_hero_art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hero_tex: Texture2D = _safe_load_texture(HERO_ART_PATH)
	if hero_tex != null:
		_hero_art_rect.texture = hero_tex
		_hero_art_rect.modulate = Color(1.06, 1.03, 0.99, 1.0)
	else:
		_hero_art_rect.texture = _make_procedural_hero_fallback()
	add_child(_hero_art_rect)

	# 3. 轻柔暖灯呼吸微光与漂浮尘埃层（减动效模式下自动静止）
	_ambient_overlay = _TitleAmbientOverlay.new()
	_ambient_overlay.name = "WarmLampAmbientOverlay"
	_ambient_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_ambient_overlay)

	# 4. 左侧柔和羽化暗幕（仅柔和覆盖左 46%，右侧汤面、茶杯、雨窗与红键帽自然发光）
	_left_scrim_rect = TextureRect.new()
	_left_scrim_rect.name = "WarmInkLeftScrim"
	_left_scrim_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_left_scrim_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_left_scrim_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_left_scrim_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_left_scrim_rect)

	_bottom_scrim_rect = TextureRect.new()
	_bottom_scrim_rect.name = "WarmInkBottomScrim"
	_bottom_scrim_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bottom_scrim_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bottom_scrim_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_bottom_scrim_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bottom_scrim_rect)

	# 5. 安全边距排版区（左三分之一无框诗意排布，右侧按需滑出棉纸手账抽屉）
	var safe_margin := MarginContainer.new()
	safe_margin.name = "SafeAreaMargin"
	safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe_margin.add_theme_constant_override("margin_left", 72)
	safe_margin.add_theme_constant_override("margin_right", 48)
	safe_margin.add_theme_constant_override("margin_top", 44)
	safe_margin.add_theme_constant_override("margin_bottom", 40)
	add_child(safe_margin)

	var main_hbox := HBoxContainer.new()
	main_hbox.name = "EditorialSplit"
	main_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_hbox.add_theme_constant_override("separation", 36)
	safe_margin.add_child(main_hbox)

	_build_left_editorial_column(main_hbox)
	_build_right_cotton_drawer(main_hbox)
	_build_red_cursor_layer()
	_build_desk_whisper_overlay()

	_ui_built = true


func _build_left_editorial_column(parent: HBoxContainer) -> void:
	# 完全透明无框容器，彻底去除暗色卡片边框
	_editorial_backdrop_panel = PanelContainer.new()
	_editorial_backdrop_panel.name = "LeftEditorialColumn"
	_editorial_backdrop_panel.custom_minimum_size = Vector2(440.0, 0.0)
	_editorial_backdrop_panel.size_flags_horizontal = Control.SIZE_FILL
	_editorial_backdrop_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(_editorial_backdrop_panel)

	var col_vbox := VBoxContainer.new()
	col_vbox.name = "ColumnVBox"
	col_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_vbox.add_theme_constant_override("separation", 0)
	_editorial_backdrop_panel.add_child(col_vbox)

	var top_air := Control.new()
	top_air.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_air.size_flags_stretch_ratio = 0.45
	top_air.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col_vbox.add_child(top_air)

	# 诗意标题组（直接浮于夜室暖暗光影之中）
	var title_block := VBoxContainer.new()
	title_block.name = "PoeticTitleBlock"
	title_block.add_theme_constant_override("separation", 10)
	col_vbox.add_child(title_block)

	_title_label = Label.new()
	_title_label.name = "MainTitleLabel"
	_title_label.text = _loc("title.name", "字不听话")
	title_block.add_child(_title_label)

	var rule_wrap := HBoxContainer.new()
	rule_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_block.add_child(rule_wrap)
	_brush_rule = _CinnabarBrushRule.new()
	_brush_rule.name = "CinnabarBrushUnderline"
	rule_wrap.add_child(_brush_rule)

	_subtitle_label = Label.new()
	_subtitle_label.name = "SubtitleLabel"
	_subtitle_label.text = _loc("title.subtitle", "有些话，要划掉几个字才说得出口。")
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_block.add_child(_subtitle_label)

	var title_menu_gap := Control.new()
	title_menu_gap.custom_minimum_size = Vector2(0.0, 32.0)
	title_menu_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col_vbox.add_child(title_menu_gap)

	# 极简无框纵向独立游戏菜单（1.35x 放大时自动温和滚动不裁切）
	_menu_scroll = ScrollContainer.new()
	_menu_scroll.name = "EntriesScroll"
	_menu_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_menu_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_menu_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_menu_scroll.size_flags_stretch_ratio = 3.2
	_menu_scroll.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_menu_scroll.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _sync_red_cursor_to_default(true))
	col_vbox.add_child(_menu_scroll)

	var entries_vbox := VBoxContainer.new()
	entries_vbox.name = "EntriesVBox"
	entries_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entries_vbox.add_theme_constant_override("separation", 14)
	_menu_scroll.add_child(entries_vbox)

	# 主线入口：继续这一晚（无进度时彻底隐藏）
	_btn_continue = _make_interactive_button("ContinueStoryButton")
	_btn_continue.text = "继续这一晚"
	_btn_continue.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_btn_continue.pressed.connect(_on_continue_story_pressed)
	_bind_red_cursor_button(_btn_continue)
	entries_vbox.add_child(_btn_continue)

	# 主线入口：开始故事
	_btn_full_story = _make_interactive_button("StartFullStoryButton")
	_btn_full_story.text = "开始故事"
	_btn_full_story.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_btn_full_story.pressed.connect(_on_start_full_story_pressed)
	_bind_red_cursor_button(_btn_full_story)
	entries_vbox.add_child(_btn_full_story)

	# 保留节点与信号以兼容旧链路，但首屏默认隐藏，避免选择瘫痪
	_btn_short_letter = _make_interactive_button("ShortLetterButton")
	_btn_short_letter.text = "三笔短笺"
	_btn_short_letter.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_btn_short_letter.visible = false
	_btn_short_letter.pressed.connect(_on_short_letter_pressed)
	entries_vbox.add_child(_btn_short_letter)

	_btn_six_chapter = _make_interactive_button("SixChapterButton")
	_btn_six_chapter.text = "六关旧稿"
	_btn_six_chapter.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_btn_six_chapter.visible = false
	_btn_six_chapter.pressed.connect(_on_six_chapter_pressed)
	entries_vbox.add_child(_btn_six_chapter)

	# 细黄铜微光分隔线
	var div_margin := MarginContainer.new()
	div_margin.add_theme_constant_override("margin_top", 8)
	div_margin.add_theme_constant_override("margin_bottom", 8)
	div_margin.add_theme_constant_override("margin_left", 14)
	div_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	entries_vbox.add_child(div_margin)

	var div_row := HBoxContainer.new()
	div_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	div_margin.add_child(div_row)

	_menu_divider = ColorRect.new()
	_menu_divider.name = "BrassHairlineDivider"
	_menu_divider.custom_minimum_size = Vector2(120.0, 1.0)
	_menu_divider.color = Color(COLOR_BRASS.r, COLOR_BRASS.g, COLOR_BRASS.b, 0.25)
	_menu_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	div_row.add_child(_menu_divider)

	# 次级诗意入口：手账与存档 / 纪念物架 / 设置
	_btn_nav_slots = _make_interactive_button("NavSlotsButton")
	_btn_nav_slots.text = "手账与存档"
	_btn_nav_slots.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_btn_nav_slots.pressed.connect(_on_toggle_slots_drawer_pressed)
	_bind_red_cursor_button(_btn_nav_slots)
	entries_vbox.add_child(_btn_nav_slots)

	_btn_codex = _make_interactive_button("NavCodexButton")
	_btn_codex.text = "纪念物架"
	_btn_codex.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_btn_codex.pressed.connect(_on_codex_pressed)
	_bind_red_cursor_button(_btn_codex)
	_btn_nav_codex = _btn_codex
	entries_vbox.add_child(_btn_codex)

	_btn_settings = _make_interactive_button("NavSettingsButton")
	_btn_settings.text = "设置"
	_btn_settings.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_btn_settings.pressed.connect(_on_settings_pressed)
	_bind_red_cursor_button(_btn_settings)
	_btn_nav_settings = _btn_settings
	entries_vbox.add_child(_btn_settings)

	var bottom_air := Control.new()
	bottom_air.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bottom_air.size_flags_stretch_ratio = 0.55
	bottom_air.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col_vbox.add_child(bottom_air)


func _build_right_cotton_drawer(parent: HBoxContainer) -> void:
	_drawer_host = Control.new()
	_drawer_host.name = "RightDrawerHost"
	_drawer_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drawer_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_drawer_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(_drawer_host)

	_drawer_panel = PanelContainer.new()
	_drawer_panel.name = "CottonPaperDrawer"
	_drawer_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_drawer_panel.visible = false
	_drawer_host.add_child(_drawer_panel)

	# 温润棉纸纹理轻叠层（极低透明度保持 WCAG AAA 正文对比度）
	var paper_tex: Texture2D = _safe_load_texture(PAPER_TILE_PATH)
	if paper_tex != null:
		var paper_overlay := TextureRect.new()
		paper_overlay.name = "CottonPaperGrain"
		paper_overlay.texture = paper_tex
		paper_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		paper_overlay.stretch_mode = TextureRect.STRETCH_TILE
		paper_overlay.modulate = Color(1.0, 1.0, 1.0, 0.05)
		paper_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_drawer_panel.add_child(paper_overlay)

	var drawer_margin := MarginContainer.new()
	drawer_margin.add_theme_constant_override("margin_left", 24)
	drawer_margin.add_theme_constant_override("margin_right", 24)
	drawer_margin.add_theme_constant_override("margin_top", 20)
	drawer_margin.add_theme_constant_override("margin_bottom", 20)
	_drawer_panel.add_child(drawer_margin)

	var drawer_vbox := VBoxContainer.new()
	drawer_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drawer_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	drawer_vbox.add_theme_constant_override("separation", 12)
	drawer_margin.add_child(drawer_vbox)

	# 抽屉顶栏（存档 / 重温章节 / 纪念物 + 合上）
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	drawer_vbox.add_child(top_bar)

	_drawer_tab_slots_btn = _make_interactive_button("DrawerTabSlots")
	_drawer_tab_slots_btn.text = "存档"
	_drawer_tab_slots_btn.pressed.connect(open_slots_drawer)
	top_bar.add_child(_drawer_tab_slots_btn)

	_drawer_tab_replay_btn = _make_interactive_button("DrawerTabReplay")
	_drawer_tab_replay_btn.text = "重温章节"
	_drawer_tab_replay_btn.pressed.connect(open_replay_drawer)
	_btn_nav_replay = _drawer_tab_replay_btn
	top_bar.add_child(_drawer_tab_replay_btn)

	_drawer_tab_codex_btn = _make_interactive_button("DrawerTabCodex")
	_drawer_tab_codex_btn.text = "纪念物"
	_drawer_tab_codex_btn.pressed.connect(_on_drawer_codex_tab_pressed)
	top_bar.add_child(_drawer_tab_codex_btn)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(top_spacer)

	_drawer_close_btn = _make_interactive_button("DrawerCloseButton")
	_drawer_close_btn.text = "合上"
	_drawer_close_btn.pressed.connect(_on_close_drawer_pressed)
	top_bar.add_child(_drawer_close_btn)

	var header_rule := ColorRect.new()
	header_rule.custom_minimum_size = Vector2(0.0, 1.0)
	header_rule.color = Color(COLOR_BRASS_DARK.r, COLOR_BRASS_DARK.g, COLOR_BRASS_DARK.b, 0.38)
	drawer_vbox.add_child(header_rule)

	# 子视图 A：手账册子（多存档）
	_slots_view = VBoxContainer.new()
	_slots_view.name = "MultiSlotsSubview"
	_slots_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slots_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_slots_view.add_theme_constant_override("separation", 10)
	drawer_vbox.add_child(_slots_view)

	# 内联棉纸二次确认卡
	_clear_confirm_panel = PanelContainer.new()
	_clear_confirm_panel.name = "SlotClearConfirmCard"
	_clear_confirm_panel.visible = false
	_slots_view.add_child(_clear_confirm_panel)

	var confirm_vbox := VBoxContainer.new()
	confirm_vbox.add_theme_constant_override("separation", 8)
	_clear_confirm_panel.add_child(confirm_vbox)

	_clear_confirm_title = Label.new()
	_clear_confirm_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirm_vbox.add_child(_clear_confirm_title)

	_clear_confirm_body = Label.new()
	_clear_confirm_body.text = "这一册的日程、手账与桌面物件会回到空白，其他册子与纪念物架不受影响。"
	_clear_confirm_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirm_vbox.add_child(_clear_confirm_body)

	var confirm_btns := HBoxContainer.new()
	confirm_btns.alignment = BoxContainer.ALIGNMENT_END
	confirm_btns.add_theme_constant_override("separation", 10)
	confirm_vbox.add_child(confirm_btns)

	_clear_confirm_no_btn = _make_interactive_button("CancelClearSlotButton")
	_clear_confirm_no_btn.text = "再留着"
	_clear_confirm_no_btn.pressed.connect(_hide_clear_confirm)
	confirm_btns.add_child(_clear_confirm_no_btn)

	_clear_confirm_yes_btn = _make_interactive_button("ConfirmClearSlotButton")
	_clear_confirm_yes_btn.text = "确认擦净"
	_clear_confirm_yes_btn.pressed.connect(_on_confirm_clear_slot_pressed)
	confirm_btns.add_child(_clear_confirm_yes_btn)

	var slots_scroll := ScrollContainer.new()
	slots_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	slots_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slots_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_slots_view.add_child(slots_scroll)

	_slots_list_vbox = VBoxContainer.new()
	_slots_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slots_list_vbox.add_theme_constant_override("separation", 10)
	slots_scroll.add_child(_slots_list_vbox)

	# 子视图 B：重温章节
	_replay_view = VBoxContainer.new()
	_replay_view.name = "ChapterReplaySubview"
	_replay_view.visible = false
	_replay_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_replay_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_replay_view.add_theme_constant_override("separation", 10)
	drawer_vbox.add_child(_replay_view)

	_replay_banner_panel = PanelContainer.new()
	_replay_banner_panel.name = "ReadonlySandboxNotice"
	_replay_view.add_child(_replay_banner_panel)

	_replay_banner_label = Label.new()
	_replay_banner_label.text = "重温旧页不会改动你正在写的手账。"
	_replay_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_replay_banner_panel.add_child(_replay_banner_label)

	_replay_slot_bar = HBoxContainer.new()
	_replay_slot_bar.name = "ReplaySlotSelectorBar"
	_replay_slot_bar.add_theme_constant_override("separation", 6)
	_replay_view.add_child(_replay_slot_bar)

	var replay_scroll := ScrollContainer.new()
	replay_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	replay_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	replay_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_replay_view.add_child(replay_scroll)

	_replay_list_vbox = VBoxContainer.new()
	_replay_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_replay_list_vbox.add_theme_constant_override("separation", 8)
	replay_scroll.add_child(_replay_list_vbox)


func _make_interactive_button(node_name: String) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return btn


func _build_red_cursor_layer() -> void:
	_cursor_layer = Control.new()
	_cursor_layer.name = "TitleCursorLayer"
	_cursor_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cursor_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cursor_layer)

	_red_cursor = _TitleRedCursor.new(false)
	_red_cursor.name = "TitleRedCursor"
	_red_cursor.cursor_color = COLOR_CINNABAR
	_cursor_layer.add_child(_red_cursor)


func _build_desk_whisper_overlay() -> void:
	# 叠加于右侧插画空白棉纸中部（避开绿台灯、热面碗、茶杯与红键帽）
	_desk_whisper_host = Control.new()
	_desk_whisper_host.name = "TitleDeskWhisperHost"
	_desk_whisper_host.anchor_left = 0.445
	_desk_whisper_host.anchor_right = 0.655
	_desk_whisper_host.anchor_top = 0.635
	_desk_whisper_host.anchor_bottom = 0.775
	_desk_whisper_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_desk_whisper_host)

	_desk_whisper_btn = Button.new()
	_desk_whisper_btn.name = "TitleDeskWhisperButton"
	_desk_whisper_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_desk_whisper_btn.flat = true
	_desk_whisper_btn.focus_mode = Control.FOCUS_ALL
	_desk_whisper_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_desk_whisper_btn.rotation_degrees = -15.5
	_desk_whisper_btn.pressed.connect(_on_desk_whisper_pressed)
	_desk_whisper_btn.mouse_entered.connect(func() -> void: _update_desk_whisper_style(true))
	_desk_whisper_btn.mouse_exited.connect(func() -> void: _update_desk_whisper_style(false))
	_desk_whisper_btn.resized.connect(func() -> void: _desk_whisper_btn.pivot_offset = _desk_whisper_btn.size * 0.5)
	_desk_whisper_host.add_child(_desk_whisper_btn)

	var whisper_row := HBoxContainer.new()
	whisper_row.name = "WhisperRow"
	whisper_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	whisper_row.alignment = BoxContainer.ALIGNMENT_CENTER
	whisper_row.add_theme_constant_override("separation", 3)
	whisper_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desk_whisper_btn.add_child(whisper_row)

	_desk_whisper_label = Label.new()
	_desk_whisper_label.name = "TitleDeskWhisperLabel"
	_desk_whisper_label.text = DESK_WHISPERS[0]
	_desk_whisper_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desk_whisper_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_desk_whisper_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	whisper_row.add_child(_desk_whisper_label)

	_desk_cursor = _TitleRedCursor.new(true)
	_desk_cursor.name = "TitleDeskCursor"
	_desk_cursor.cursor_color = COLOR_CINNABAR
	_desk_cursor.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	whisper_row.add_child(_desk_cursor)


func _bind_red_cursor_button(btn: Button) -> void:
	if btn == null: return
	btn.mouse_entered.connect(_on_menu_button_pointed.bind(btn))
	btn.focus_entered.connect(_on_menu_button_pointed.bind(btn))

func _on_menu_button_pointed(btn: Button) -> void:
	if btn == null or not btn.is_visible_in_tree(): return
	_cursor_target_btn = btn
	_cursor_target_pos = _compute_cursor_pos_for_button(btn)
	if not _cursor_has_pos or _reduced_motion: _red_cursor.position = _cursor_target_pos
	_cursor_has_pos = true

func _compute_cursor_pos_for_button(btn: Button) -> Vector2:
	var lp: Vector2 = btn.global_position - global_position
	return Vector2(lp.x - _red_cursor.size.x - 2.0, lp.y + (btn.size.y - _red_cursor.size.y) * 0.5)

func _sync_red_cursor_to_default(snap: bool = false) -> void:
	if _red_cursor == null or not is_inside_tree(): return
	var target: Button = _cursor_target_btn
	if target == null or not is_instance_valid(target) or not target.is_visible_in_tree():
		target = _btn_continue if (_btn_continue != null and _btn_continue.visible) else _btn_full_story
	if target == null or not target.is_visible_in_tree(): return
	_cursor_target_btn = target
	_cursor_target_pos = _compute_cursor_pos_for_button(target)
	if snap or not _cursor_has_pos or _reduced_motion: _red_cursor.position = _cursor_target_pos
	_cursor_has_pos = true

func _on_title_layout_changed() -> void: call_deferred("_sync_red_cursor_to_default", true)

func _on_desk_whisper_pressed() -> void:
	_play_ui_sound("UI_BUTTON_WOOD_CLICK")
	_whisper_index = (_whisper_index + 1) % DESK_WHISPERS.size()
	var next_line: String = DESK_WHISPERS[_whisper_index]
	if _desk_whisper_label == null: return
	if _whisper_tween != null and _whisper_tween.is_valid(): _whisper_tween.kill()
	if _reduced_motion or not is_inside_tree():
		_desk_whisper_label.text = next_line
		_desk_whisper_label.modulate.a = 1.0
		return
	_whisper_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_whisper_tween.tween_property(_desk_whisper_label, "modulate:a", 0.0, 0.12)
	_whisper_tween.tween_callback(func() -> void: _desk_whisper_label.text = next_line)
	_whisper_tween.tween_property(_desk_whisper_label, "modulate:a", 1.0, 0.22)

func _update_desk_whisper_style(hovered: bool) -> void:
	if _desk_whisper_btn == null or _desk_whisper_label == null: return
	var empty := StyleBoxEmpty.new()
	var focus_st := StyleBoxFlat.new()
	focus_st.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	focus_st.border_color = Color(COLOR_CINNABAR.r, COLOR_CINNABAR.g, COLOR_CINNABAR.b, 0.48)
	focus_st.border_width_bottom = 1
	for state_name: String in ["normal", "hover", "pressed"]:
		_desk_whisper_btn.add_theme_stylebox_override(state_name, empty)
	_desk_whisper_btn.add_theme_stylebox_override("focus", focus_st)
	var ink: Color = COLOR_INK_HC if _high_contrast else Color(0.24, 0.18, 0.14, 0.96 if hovered else 0.78)
	_style_label(_desk_whisper_label, 15 if _font_scale < 1.15 else 16, ink)
	if _desk_cursor != null:
		_desk_cursor.cursor_color = Color("E04836") if _high_contrast else COLOR_CINNABAR
		_desk_cursor.queue_redraw()


# ==============================================================================
# 主题、无框诗意排版与 WCAG AAA 对比度实时同步
# ==============================================================================

func _apply_editorial_theme_and_styles(settings: Dictionary) -> void:
	if ResourceLoader.exists(EDITORIAL_THEME_PATH):
		var theme_script: Variant = load(EDITORIAL_THEME_PATH)
		if theme_script != null:
			if theme_script.has_method("apply_to_control"):
				theme_script.call("apply_to_control", self, settings)
			elif theme_script.has_method("build_theme"):
				var built: Variant = theme_script.call("build_theme", _font_scale, _high_contrast, "lamp")
				if built is Theme:
					theme = built as Theme
	elif _font != null:
		var fallback_theme := Theme.new()
		fallback_theme.default_font = _font
		fallback_theme.default_font_size = _scaled_px(15)
		theme = fallback_theme

	var base_ink: Color = COLOR_HERO_BASE_HC if _high_contrast else COLOR_HERO_BASE
	var hero_fg: Color = COLOR_HERO_TEXT_HC if _high_contrast else COLOR_HERO_TEXT
	var subtitle_fg: Color = COLOR_HERO_TEXT_HC if _high_contrast else COLOR_HERO_SUBTITLE

	_bg_base.color = base_ink
	_left_scrim_rect.texture = _make_horizontal_scrim(base_ink, _high_contrast)
	_bottom_scrim_rect.texture = _make_vertical_bottom_scrim(base_ink, _high_contrast)

	# 左侧容器保持完全透明无框，让水粉书桌画满幅呼吸
	_editorial_backdrop_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var col_min_w: float = 430.0
	if _font_scale >= 1.3:
		col_min_w = 500.0
	elif _font_scale >= 1.15:
		col_min_w = 465.0
	_editorial_backdrop_panel.custom_minimum_size = Vector2(col_min_w, 0.0)

	# 主标题「字不听话」（大字号书卷感）与细朱砂笔触
	var title_px: int = 64 if _font_scale <= 1.05 else (68 if _font_scale <= 1.25 else 72)
	_style_hero_label(_title_label, title_px, hero_fg, 3)
	if _brush_rule != null:
		_brush_rule.stroke_color = Color("E04836") if _high_contrast else COLOR_CINNABAR
		_brush_rule.queue_redraw()
	if _red_cursor != null:
		_red_cursor.cursor_color = Color("E04836") if _high_contrast else COLOR_CINNABAR
		_red_cursor.queue_redraw()
	_update_desk_whisper_style(false)
	var sub_px: int = 20 if _font_scale <= 1.05 else (22 if _font_scale <= 1.25 else 24)
	_style_hero_label(_subtitle_label, sub_px, subtitle_fg, 2)

	if _menu_divider != null:
		_menu_divider.color = Color(COLOR_BRASS.r, COLOR_BRASS.g, COLOR_BRASS.b, 0.48 if _high_contrast else 0.25)

	# 菜单次级条目
	var secondary_px: int = _menu_px(22)
	var quiet_px: int = _menu_px(19)
	_apply_borderless_menu_button_style(_btn_short_letter, secondary_px, false, false)
	_apply_borderless_menu_button_style(_btn_six_chapter, secondary_px, false, false)
	_apply_borderless_menu_button_style(_btn_nav_slots, quiet_px, false, _active_drawer != "", true)
	_apply_borderless_menu_button_style(_btn_codex, quiet_px, false, false, true)
	_apply_borderless_menu_button_style(_btn_settings, quiet_px, false, false, true)

	# 右侧手工棉纸抽屉样式
	var drawer_style := StyleBoxFlat.new()
	drawer_style.bg_color = COLOR_PAPER_HC if _high_contrast else COLOR_PAPER
	drawer_style.border_color = COLOR_INK_HC if _high_contrast else COLOR_BRASS
	drawer_style.set_border_width_all(2 if _high_contrast else 1)
	drawer_style.border_width_left = 3
	drawer_style.set_corner_radius_all(8)
	drawer_style.shadow_color = Color(0.04, 0.03, 0.02, 0.42)
	drawer_style.shadow_size = 20
	drawer_style.shadow_offset = Vector2(-6.0, 6.0)
	_drawer_panel.add_theme_stylebox_override("panel", drawer_style)

	_apply_paper_tab_button_style(_drawer_tab_slots_btn, _active_drawer == "slots")
	_apply_paper_tab_button_style(_drawer_tab_replay_btn, _active_drawer == "replay")
	_apply_paper_tab_button_style(_drawer_tab_codex_btn, false)
	_apply_paper_secondary_button_style(_drawer_close_btn, _scaled_px(13))

	# 二次确认棉纸卡样式
	var confirm_style := StyleBoxFlat.new()
	confirm_style.bg_color = COLOR_PAPER_HC if _high_contrast else Color("FBF6EC")
	confirm_style.border_color = COLOR_CINNABAR
	confirm_style.set_border_width_all(2 if _high_contrast else 1)
	confirm_style.border_width_left = 4
	confirm_style.set_corner_radius_all(6)
	confirm_style.content_margin_left = 14.0
	confirm_style.content_margin_right = 14.0
	confirm_style.content_margin_top = 12.0
	confirm_style.content_margin_bottom = 12.0
	_clear_confirm_panel.add_theme_stylebox_override("panel", confirm_style)
	_style_label(_clear_confirm_title, _scaled_px(15), COLOR_INK_HC if _high_contrast else COLOR_INK)
	_style_label(_clear_confirm_body, _scaled_px(13), COLOR_INK_HC if _high_contrast else COLOR_WALNUT)
	_apply_paper_secondary_button_style(_clear_confirm_no_btn, _scaled_px(13))
	_apply_cinnabar_button_style(_clear_confirm_yes_btn, _scaled_px(13), false)

	# 重温章节顶部柔和提示条
	var banner_style := StyleBoxFlat.new()
	banner_style.bg_color = COLOR_PAPER_HC if _high_contrast else COLOR_PAPER_BANNER
	banner_style.border_color = COLOR_BRASS_DARK
	banner_style.set_border_width_all(1)
	banner_style.border_width_left = 3
	banner_style.set_corner_radius_all(5)
	banner_style.content_margin_left = 12.0
	banner_style.content_margin_right = 12.0
	banner_style.content_margin_top = 8.0
	banner_style.content_margin_bottom = 8.0
	_replay_banner_panel.add_theme_stylebox_override("panel", banner_style)
	_style_label(_replay_banner_label, _scaled_px(13), COLOR_INK_HC if _high_contrast else COLOR_INK)


func _menu_px(base_px: int) -> int:
	if _font_scale >= 1.3:
		return base_px + 4
	if _font_scale >= 1.15:
		return base_px + 2
	return base_px


func _style_hero_label(lbl: Label, px: int, col: Color, shadow_px: int = 2) -> void:
	if lbl == null:
		return
	_style_label(lbl, px, col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.04, 0.03, 0.02, 0.72))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", shadow_px)
	lbl.add_theme_constant_override("shadow_outline_size", 2)


func _style_label(lbl: Label, px: int, col: Color) -> void:
	if lbl == null:
		return
	if _font != null:
		lbl.add_theme_font_override("font", _font)
	lbl.add_theme_font_size_override("font_size", px)
	lbl.add_theme_color_override("font_color", col)


func _apply_button_font(btn: Button, px: int) -> void:
	if _font != null:
		btn.add_theme_font_override("font", _font)
	btn.add_theme_font_size_override("font_size", px)


func _make_focus_style(radius: int = 4) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.98, 0.95, 0.88, 0.12)
	st.border_color = COLOR_FOCUS_GOLD
	st.border_width_left = 3
	st.border_width_top = 0
	st.border_width_right = 0
	st.border_width_bottom = 0
	st.set_corner_radius_all(radius)
	st.content_margin_left = 14.0
	st.content_margin_right = 18.0
	st.content_margin_top = 6.0
	st.content_margin_bottom = 6.0
	return st


func _apply_borderless_menu_button_style(btn: Button, px: int, is_primary: bool, is_active: bool = false, is_quiet: bool = false) -> void:
	if btn == null:
		return
	_apply_button_font(btn, px)

	# 常态完全无框透明；主入口带温润朱砂底晕，与左侧移动朱砂光标呼应而不相撞
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(COLOR_CINNABAR.r, COLOR_CINNABAR.g, COLOR_CINNABAR.b, 0.34 if _high_contrast else 0.24) if is_primary else (Color(0.98, 0.94, 0.86, 0.08) if is_active else Color(0.0, 0.0, 0.0, 0.0))
	normal.border_width_bottom = 1 if is_primary else 0
	normal.border_color = Color(COLOR_CINNABAR_HOVER.r, COLOR_CINNABAR_HOVER.g, COLOR_CINNABAR_HOVER.b, 0.82 if _high_contrast else 0.62)
	normal.set_corner_radius_all(4)
	normal.content_margin_left = 14.0
	normal.content_margin_right = 18.0
	normal.content_margin_top = 6.0
	normal.content_margin_bottom = 6.0

	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(COLOR_CINNABAR.r, COLOR_CINNABAR.g, COLOR_CINNABAR.b, (0.50 if is_primary else 0.24) if _high_contrast else (0.42 if is_primary else 0.14))
	hover.border_color = COLOR_CINNABAR_HOVER
	hover.content_margin_left = 16.0

	var pressed_st: StyleBoxFlat = hover.duplicate() as StyleBoxFlat
	pressed_st.bg_color = Color(0.98, 0.95, 0.88, 0.18)
	pressed_st.border_color = COLOR_CINNABAR

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed_st)
	btn.add_theme_stylebox_override("focus", _make_focus_style(4))

	var fg: Color
	if _high_contrast:
		fg = COLOR_HERO_TEXT_HC
	elif is_primary:
		fg = COLOR_HERO_TEXT
	elif is_quiet:
		fg = COLOR_HERO_TEXT if is_active else COLOR_MENU_QUIET
	else:
		fg = COLOR_MENU_SECONDARY

	var hover_fg: Color = COLOR_HERO_TEXT_HC if not is_primary else Color("FFFBF2")
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", hover_fg)
	btn.add_theme_color_override("font_pressed_color", COLOR_CINNABAR_WARM_TEXT)
	btn.add_theme_color_override("font_focus_color", COLOR_HERO_TEXT_HC)
	btn.add_theme_color_override("font_shadow_color", Color(0.03, 0.02, 0.02, 0.72))
	btn.add_theme_constant_override("shadow_offset_x", 0)
	btn.add_theme_constant_override("shadow_offset_y", 2)


func _apply_cinnabar_button_style(btn: Button, px: int, large_padding: bool = true) -> void:
	_apply_button_font(btn, px)
	var pad_h: float = 16.0 if large_padding else 12.0
	var pad_v: float = 10.0 if large_padding else 6.0

	var normal := StyleBoxFlat.new()
	normal.bg_color = COLOR_CINNABAR
	normal.border_color = Color("E6C18A") if _high_contrast else COLOR_BRASS
	normal.set_border_width_all(2 if _high_contrast else 1)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = pad_h
	normal.content_margin_right = pad_h
	normal.content_margin_top = pad_v
	normal.content_margin_bottom = pad_v

	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = COLOR_CINNABAR_HOVER
	hover.border_color = COLOR_FOCUS_GOLD

	var pressed_st: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed_st.bg_color = COLOR_CINNABAR_PRESSED

	var disabled_st: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	disabled_st.bg_color = Color(0.20, 0.16, 0.14, 0.72)
	disabled_st.border_color = Color(COLOR_BRASS.r, COLOR_BRASS.g, COLOR_BRASS.b, 0.25)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed_st)
	btn.add_theme_stylebox_override("disabled", disabled_st)
	btn.add_theme_stylebox_override("focus", _make_paper_focus_style(6))

	var fg: Color = COLOR_HERO_TEXT_HC
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_focus_color", fg)
	btn.add_theme_color_override("font_disabled_color", Color(0.75, 0.70, 0.64, 0.75))


func _make_paper_focus_style(radius: int = 5) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	st.border_color = COLOR_CINNABAR
	st.set_border_width_all(2)
	st.set_corner_radius_all(radius)
	return st


func _apply_paper_tab_button_style(btn: Button, active: bool) -> void:
	if btn == null:
		return
	var px: int = _scaled_px(14)
	_apply_button_font(btn, px)
	var ink: Color = COLOR_INK_HC if _high_contrast else COLOR_INK

	var normal := StyleBoxFlat.new()
	normal.bg_color = COLOR_CINNABAR if active else (COLOR_PAPER_HC if _high_contrast else COLOR_PAPER_CARD)
	normal.border_color = COLOR_CINNABAR if active else COLOR_BRASS_DARK
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(5)
	normal.content_margin_left = 12.0
	normal.content_margin_right = 12.0
	normal.content_margin_top = 6.0
	normal.content_margin_bottom = 6.0

	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = COLOR_CINNABAR_HOVER if active else Color("E6DBC8")

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", _make_paper_focus_style(5))

	var fg: Color = COLOR_HERO_TEXT_HC if active else ink
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_focus_color", fg)


func _apply_paper_secondary_button_style(btn: Button, px: int) -> void:
	_apply_button_font(btn, px)
	var ink: Color = COLOR_INK_HC if _high_contrast else COLOR_INK

	var normal := StyleBoxFlat.new()
	normal.bg_color = COLOR_PAPER_HC if _high_contrast else COLOR_PAPER
	normal.border_color = COLOR_INK_HC if _high_contrast else COLOR_BRASS_DARK
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(5)
	normal.content_margin_left = 10.0
	normal.content_margin_right = 10.0
	normal.content_margin_top = 5.0
	normal.content_margin_bottom = 5.0

	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = COLOR_PAPER_CARD
	hover.border_color = COLOR_CINNABAR

	var disabled_st: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	disabled_st.bg_color = Color("EFE8DC")
	disabled_st.border_color = Color(COLOR_BRASS.r, COLOR_BRASS.g, COLOR_BRASS.b, 0.45)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("disabled", disabled_st)
	btn.add_theme_stylebox_override("focus", _make_paper_focus_style(5))

	btn.add_theme_color_override("font_color", ink)
	btn.add_theme_color_override("font_hover_color", COLOR_CINNABAR if not _high_contrast else ink)
	btn.add_theme_color_override("font_pressed_color", ink)
	btn.add_theme_color_override("font_focus_color", ink)
	btn.add_theme_color_override("font_disabled_color", COLOR_INK_MUTED)


# ==============================================================================
# 数据驱动刷新：无框主菜单 / 手账存档 / 重温章节
# ==============================================================================

func _slot_display_name(slot_id: String) -> String:
	match slot_id:
		"slot_1":
			return "手账一"
		"slot_2":
			return "手账二"
		"slot_3":
			return "手账三"
		"p0_showcase":
			return "短笺页"
		_:
			return slot_id


func _node_display_title(node_id: String) -> String:
	if node_id.is_empty():
		return "尚未落笔"
	if _level_by_id.has(node_id):
		var d: Dictionary = _level_by_id[node_id] as Dictionary
		return str(d.get("title", "未命名夜页"))
	return "未命名夜页"


func _update_main_entry_buttons() -> void:
	# 每次刷新均保持侧支旧入口隐藏，维持首屏单线聚焦
	if _btn_short_letter != null:
		_btn_short_letter.visible = false
	if _btn_six_chapter != null:
		_btn_six_chapter.visible = false

	var active_info: Dictionary = _slots_cache.get(_active_slot_id, _make_empty_slot_summary(_active_slot_id)) as Dictionary
	var has_prog: bool = bool(active_info.get("has_progress", false))
	var day: int = int(active_info.get("calendar_day", 1))

	var primary_px: int = _menu_px(25)
	var secondary_px: int = _menu_px(23)

	if has_prog:
		_btn_continue.visible = true
		_btn_continue.disabled = false
		_btn_continue.text = "继续这一晚 · 第 %d 天" % day
		_apply_borderless_menu_button_style(_btn_continue, primary_px, true, false)
		_apply_borderless_menu_button_style(_btn_full_story, secondary_px, false, false)
	else:
		# 无进度时彻底隐藏「继续这一晚」，让「开始故事」成为唯一暖朱砂主入口
		_btn_continue.visible = false
		_btn_continue.disabled = true
		_apply_borderless_menu_button_style(_btn_full_story, primary_px, true, false)
	call_deferred("_sync_red_cursor_to_default", true)


func _rebuild_slots_list() -> void:
	if _slots_list_vbox == null:
		return
	for child: Node in _slots_list_vbox.get_children():
		_slots_list_vbox.remove_child(child)
		child.queue_free()

	var ink: Color = COLOR_INK_HC if _high_contrast else COLOR_INK
	var muted_ink: Color = COLOR_INK_HC if _high_contrast else COLOR_INK_MUTED

	for sid: String in SLOT_ORDER:
		var info: Dictionary = _slots_cache.get(sid, _make_empty_slot_summary(sid)) as Dictionary
		var is_active: bool = (sid == _active_slot_id)
		var has_prog: bool = bool(info.get("has_progress", false))
		var day: int = int(info.get("calendar_day", 1))
		var cur_node: String = str(info.get("current_node_id", ""))
		var entry_count: int = int(info.get("entry_count", 0))
		var is_p0: bool = (sid == "p0_showcase")

		var card := PanelContainer.new()
		card.name = "SlotCard_" + sid
		var card_st := StyleBoxFlat.new()
		card_st.bg_color = COLOR_PAPER_HC if _high_contrast else (Color("FBF7EE") if is_active else COLOR_PAPER_CARD)
		card_st.border_color = COLOR_CINNABAR if is_active else COLOR_BRASS_DARK
		card_st.set_border_width_all(2 if is_active else 1)
		if is_active:
			card_st.border_width_left = 4
		card_st.set_corner_radius_all(6)
		card_st.content_margin_left = 14.0
		card_st.content_margin_right = 14.0
		card_st.content_margin_top = 10.0
		card_st.content_margin_bottom = 10.0
		card.add_theme_stylebox_override("panel", card_st)
		_slots_list_vbox.add_child(card)

		var card_vbox := VBoxContainer.new()
		card_vbox.add_theme_constant_override("separation", 6)
		card.add_child(card_vbox)

		var title_row := HBoxContainer.new()
		title_row.add_theme_constant_override("separation", 8)
		card_vbox.add_child(title_row)

		var name_lbl := Label.new()
		name_lbl.text = _slot_display_name(sid)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_label(name_lbl, _scaled_px(15), ink)
		title_row.add_child(name_lbl)

		var badge_lbl := Label.new()
		badge_lbl.text = "正在翻阅" if is_active else ("三笔短笺" if is_p0 else "二十五天")
		_style_label(badge_lbl, _scaled_px(12), COLOR_CINNABAR if is_active else muted_ink)
		title_row.add_child(badge_lbl)

		var meta_lbl := Label.new()
		var node_desc: String = _node_display_title(cur_node)
		meta_lbl.text = "第 %d 天 · %s · 已写 %d 页" % [day, node_desc, entry_count] if has_prog else "空白新册"
		meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_label(meta_lbl, _scaled_px(13), muted_ink)
		card_vbox.add_child(meta_lbl)

		var action_row := HBoxContainer.new()
		action_row.add_theme_constant_override("separation", 8)
		card_vbox.add_child(action_row)

		var switch_btn := _make_interactive_button("Switch_" + sid)
		switch_btn.text = "当前这一册" if is_active else "换到这一册"
		switch_btn.disabled = is_active
		_apply_paper_secondary_button_style(switch_btn, _scaled_px(12))
		switch_btn.pressed.connect(_on_switch_slot_pressed.bind(sid))
		action_row.add_child(switch_btn)

		if has_prog:
			var cont_btn := _make_interactive_button("Continue_" + sid)
			cont_btn.text = "继续第 %d 天" % day
			_apply_cinnabar_button_style(cont_btn, _scaled_px(12), false)
			cont_btn.pressed.connect(_on_slot_continue_pressed.bind(sid))
			action_row.add_child(cont_btn)

		var start_btn := _make_interactive_button("Start_" + sid)
		start_btn.text = ("写三笔短笺" if is_p0 else ("新起一页" if has_prog else "开始写"))
		if has_prog:
			_apply_paper_secondary_button_style(start_btn, _scaled_px(12))
		else:
			_apply_cinnabar_button_style(start_btn, _scaled_px(12), false)
		start_btn.pressed.connect(_on_slot_start_new_pressed.bind(sid))
		action_row.add_child(start_btn)

		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action_row.add_child(spacer)

		var clear_btn := _make_interactive_button("Clear_" + sid)
		clear_btn.text = "擦净此册"
		clear_btn.disabled = not has_prog
		_apply_paper_secondary_button_style(clear_btn, _scaled_px(12))
		clear_btn.pressed.connect(_on_request_clear_slot.bind(sid))
		action_row.add_child(clear_btn)


func _rebuild_replay_slot_bar() -> void:
	if _replay_slot_bar == null:
		return
	for child: Node in _replay_slot_bar.get_children():
		_replay_slot_bar.remove_child(child)
		child.queue_free()

	var prefix_lbl := Label.new()
	prefix_lbl.text = "翻看册子："
	_style_label(prefix_lbl, _scaled_px(12), COLOR_INK_HC if _high_contrast else COLOR_WALNUT)
	_replay_slot_bar.add_child(prefix_lbl)

	for sid: String in SLOT_ORDER:
		var pill := _make_interactive_button("ReplaySlot_" + sid)
		pill.text = _slot_display_name(sid)
		var selected: bool = (sid == _replay_slot_id)
		_apply_paper_tab_button_style(pill, selected)
		pill.add_theme_font_size_override("font_size", _scaled_px(12))
		pill.pressed.connect(_on_select_replay_slot.bind(sid))
		_replay_slot_bar.add_child(pill)


func _is_node_unlocked_for_replay(slot_id: String, level_dict: Dictionary) -> bool:
	var nid: String = str(level_dict.get("node_id", ""))
	if nid == "LVL_01":
		return true
	if _codex_runs_completed > 0:
		return true

	var slices_var: Variant = level_dict.get("slices", [])
	if slot_id == "p0_showcase" and typeof(slices_var) == TYPE_ARRAY:
		var slices_arr: Array = slices_var as Array
		if ("P0_SHORT_LETTER" in slices_arr) or ("P0_SIX_LEVELS" in slices_arr):
			return true

	var info: Dictionary = _slots_cache.get(slot_id, _make_empty_slot_summary(slot_id)) as Dictionary
	var recorded: Array = info.get("recorded_nodes", []) as Array
	if nid in recorded:
		return true

	var cur_node: String = str(info.get("current_node_id", ""))
	if not cur_node.is_empty():
		if cur_node == nid:
			return true
		if _level_order_index.has(cur_node) and _level_order_index.has(nid):
			if int(_level_order_index[nid]) <= int(_level_order_index[cur_node]):
				return true

	var has_prog: bool = bool(info.get("has_progress", false))
	var slot_day: int = int(info.get("calendar_day", 1))
	var lvl_day: int = int(level_dict.get("day", 1))
	if has_prog and lvl_day <= slot_day:
		return true

	return false


func _rebuild_replay_list() -> void:
	if _replay_list_vbox == null:
		return
	for child: Node in _replay_list_vbox.get_children():
		_replay_list_vbox.remove_child(child)
		child.queue_free()

	var ink: Color = COLOR_INK_HC if _high_contrast else COLOR_INK
	var muted_ink: Color = COLOR_INK_HC if _high_contrast else COLOR_INK_MUTED

	for chap_var: Variant in _chapters:
		if typeof(chap_var) != TYPE_DICTIONARY:
			continue
		var chap: Dictionary = chap_var as Dictionary
		var chap_header := VBoxContainer.new()
		chap_header.add_theme_constant_override("separation", 2)
		_replay_list_vbox.add_child(chap_header)

		var chap_title := Label.new()
		chap_title.text = "%s（第 %d–%d 天）" % [
			str(chap.get("title", "")),
			int(chap.get("day_start", 1)),
			int(chap.get("day_end", 25)),
		]
		_style_label(chap_title, _scaled_px(14), COLOR_CINNABAR if not _high_contrast else ink)
		chap_header.add_child(chap_title)

		var chap_sub := Label.new()
		chap_sub.text = str(chap.get("subtitle", ""))
		_style_label(chap_sub, _scaled_px(12), muted_ink)
		chap_header.add_child(chap_sub)

		var node_ids_var: Variant = chap.get("node_ids", [])
		if typeof(node_ids_var) != TYPE_ARRAY:
			continue
		for nid_var: Variant in (node_ids_var as Array):
			var nid: String = str(nid_var)
			if not _level_by_id.has(nid):
				continue
			var lvl: Dictionary = _level_by_id[nid] as Dictionary
			var unlocked: bool = _is_node_unlocked_for_replay(_replay_slot_id, lvl)
			_add_replay_node_row(nid, lvl, unlocked, ink, muted_ink)


func _add_replay_node_row(nid: String, lvl: Dictionary, unlocked: bool, ink: Color, muted_ink: Color) -> void:
	var row_card := PanelContainer.new()
	row_card.name = "ReplayNode_" + nid
	var row_st := StyleBoxFlat.new()
	row_st.bg_color = COLOR_PAPER_HC if _high_contrast else (Color("FBF7EE") if unlocked else Color("EFE8DC"))
	row_st.border_color = COLOR_BRASS_DARK if unlocked else Color(COLOR_BRASS.r, COLOR_BRASS.g, COLOR_BRASS.b, 0.45)
	row_st.set_border_width_all(1)
	row_st.set_corner_radius_all(5)
	row_st.content_margin_left = 12.0
	row_st.content_margin_right = 12.0
	row_st.content_margin_top = 8.0
	row_st.content_margin_bottom = 8.0
	row_card.add_theme_stylebox_override("panel", row_st)
	_replay_list_vbox.add_child(row_card)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	row_card.add_child(hbox)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 2)
	hbox.add_child(text_col)

	var day_num: int = int(lvl.get("day", 1))
	var phase_key: String = str(lvl.get("light_phase", "lamp"))
	var phase_zh: String = str(LIGHT_PHASE_LABELS.get(phase_key, "台灯"))
	var is_interlude: bool = (str(lvl.get("node_type", "")) == "INTERLUDE")
	var kind_tag: String = "片刻" if is_interlude else "一页"

	var main_lbl := Label.new()
	main_lbl.text = "第 %d 天 · %s" % [day_num, str(lvl.get("title", "未命名夜页"))]
	main_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(main_lbl, _scaled_px(14), ink if unlocked else muted_ink)
	text_col.add_child(main_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "%s · %s" % [kind_tag, phase_zh]
	_style_label(sub_lbl, _scaled_px(11), muted_ink)
	text_col.add_child(sub_lbl)

	var replay_btn := _make_interactive_button("EnterReplay_" + nid)
	replay_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if unlocked:
		replay_btn.text = "重温"
		replay_btn.disabled = false
		_apply_cinnabar_button_style(replay_btn, _scaled_px(12), false)
		replay_btn.pressed.connect(_on_chapter_replay_node_pressed.bind(_replay_slot_id, nid))
	else:
		replay_btn.text = "尚未抵达"
		replay_btn.disabled = true
		_apply_paper_secondary_button_style(replay_btn, _scaled_px(12))
	hbox.add_child(replay_btn)


# ==============================================================================
# 交互与信号分发
# ==============================================================================

func _set_drawer_mode(mode: String) -> void:
	_active_drawer = mode
	if not _ui_built:
		return
	var quiet_px: int = _menu_px(19)
	_apply_borderless_menu_button_style(_btn_nav_slots, quiet_px, false, _active_drawer != "", true)
	_apply_paper_tab_button_style(_drawer_tab_slots_btn, _active_drawer == "slots")
	_apply_paper_tab_button_style(_drawer_tab_replay_btn, _active_drawer == "replay")
	_apply_paper_tab_button_style(_drawer_tab_codex_btn, false)

	_kill_drawer_tween()
	if _desk_whisper_host != null:
		_desk_whisper_host.visible = (_active_drawer == "")
	if _active_drawer == "":
		_drawer_panel.visible = false
		_drawer_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return

	_slots_view.visible = (_active_drawer == "slots")
	_replay_view.visible = (_active_drawer == "replay")
	_drawer_host.mouse_filter = Control.MOUSE_FILTER_STOP
	_drawer_panel.visible = true

	if _reduced_motion or not is_inside_tree():
		_drawer_panel.modulate.a = 1.0
	else:
		_drawer_panel.modulate.a = 0.0
		_drawer_tween = create_tween()
		_drawer_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_drawer_tween.tween_property(_drawer_panel, "modulate:a", 1.0, 0.18)

	if _active_drawer == "slots" and _drawer_tab_slots_btn != null:
		_drawer_tab_slots_btn.grab_focus()
	elif _active_drawer == "replay" and _drawer_tab_replay_btn != null:
		_drawer_tab_replay_btn.grab_focus()


func _kill_drawer_tween() -> void:
	if _drawer_tween != null and _drawer_tween.is_valid():
		_drawer_tween.kill()
	_drawer_tween = null


func _activate_slot_in_ledger(slot_id: String) -> void:
	if not (slot_id in SLOT_ORDER):
		return
	var ledger: Node = _get_ledger()
	if ledger != null:
		if ledger.has_method("exit_chapter_replay"):
			ledger.call("exit_chapter_replay")
		var state_dom: Variant = ledger.get("state")
		if state_dom != null and state_dom.has_method("set_active_slot"):
			state_dom.call("set_active_slot", slot_id)
	_active_slot_id = slot_id
	_replay_slot_id = slot_id


func _on_continue_story_pressed() -> void:
	_play_ui_sound("UI_BUTTON_WOOD_CLICK")
	var info: Dictionary = _slots_cache.get(_active_slot_id, _make_empty_slot_summary(_active_slot_id)) as Dictionary
	var node_id: String = str(info.get("current_node_id", ""))
	if node_id.is_empty():
		node_id = "LVL_01"
	var day: int = int(info.get("calendar_day", 1))
	_activate_slot_in_ledger(_active_slot_id)
	continue_story_requested.emit(_active_slot_id, node_id, day)


func _on_start_full_story_pressed() -> void:
	_play_ui_sound("UI_BUTTON_WOOD_CLICK")
	var target_slot: String = _active_slot_id
	if target_slot == "p0_showcase":
		target_slot = "slot_1"
	_activate_slot_in_ledger(target_slot)
	refresh_from_ledger()
	start_full_story_requested.emit(target_slot)


func _on_short_letter_pressed() -> void:
	_play_ui_sound("UI_BUTTON_WOOD_CLICK")
	start_short_letter_requested.emit()


func _on_six_chapter_pressed() -> void:
	_play_ui_sound("UI_BUTTON_WOOD_CLICK")
	start_six_chapter_requested.emit()


func _on_toggle_slots_drawer_pressed() -> void:
	_play_ui_sound("FOLEY_PAGE_TURN_JOURNAL")
	if _active_drawer != "":
		close_drawer()
	else:
		refresh_from_ledger()
		open_slots_drawer()


func _on_drawer_codex_tab_pressed() -> void:
	_play_ui_sound("UI_BUTTON_WOOD_CLICK")
	close_drawer()
	codex_requested.emit()


func _on_close_drawer_pressed() -> void:
	_play_ui_sound("UI_BUTTON_WOOD_CLICK")
	close_drawer()


func _on_codex_pressed() -> void:
	_play_ui_sound("UI_BUTTON_WOOD_CLICK")
	codex_requested.emit()


func _on_settings_pressed() -> void:
	_play_ui_sound("UI_BUTTON_WOOD_CLICK")
	settings_requested.emit()


func _on_switch_slot_pressed(slot_id: String) -> void:
	_play_ui_sound("UI_BUTTON_WOOD_CLICK")
	_hide_clear_confirm()
	_activate_slot_in_ledger(slot_id)
	refresh_from_ledger()
	slot_selected.emit(slot_id)


func _on_slot_continue_pressed(slot_id: String) -> void:
	_play_ui_sound("UI_BUTTON_WOOD_CLICK")
	_hide_clear_confirm()
	_activate_slot_in_ledger(slot_id)
	var info: Dictionary = _slots_cache.get(slot_id, _make_empty_slot_summary(slot_id)) as Dictionary
	var node_id: String = str(info.get("current_node_id", ""))
	if node_id.is_empty():
		node_id = "LVL_01"
	var day: int = int(info.get("calendar_day", 1))
	refresh_from_ledger()
	continue_story_requested.emit(slot_id, node_id, day)


func _on_slot_start_new_pressed(slot_id: String) -> void:
	_play_ui_sound("UI_BUTTON_WOOD_CLICK")
	_hide_clear_confirm()
	_activate_slot_in_ledger(slot_id)
	refresh_from_ledger()
	if slot_id == "p0_showcase":
		start_short_letter_requested.emit()
	else:
		start_full_story_requested.emit(slot_id)


func _on_request_clear_slot(slot_id: String) -> void:
	_play_ui_sound("UI_BUTTON_WOOD_CLICK")
	_pending_clear_slot_id = slot_id
	_clear_confirm_title.text = "要把「%s」擦净回到空白吗？" % _slot_display_name(slot_id)
	_clear_confirm_panel.visible = true
	if _clear_confirm_no_btn != null:
		_clear_confirm_no_btn.grab_focus()


func _hide_clear_confirm() -> void:
	_pending_clear_slot_id = ""
	if _clear_confirm_panel != null:
		_clear_confirm_panel.visible = false


func _on_confirm_clear_slot_pressed() -> void:
	if _pending_clear_slot_id.is_empty():
		return
	var target_slot: String = _pending_clear_slot_id
	_play_ui_sound("UI_ERASE_HARD_SWEEP")

	var run_mode: String = "p0_showcase" if target_slot == "p0_showcase" else "v1_full"
	var ledger: Node = _get_ledger()
	if ledger != null:
		if ledger.has_method("exit_chapter_replay"):
			ledger.call("exit_chapter_replay")
		var state_dom: Variant = ledger.get("state")
		if state_dom != null and state_dom.has_method("reset_slot"):
			state_dom.call("reset_slot", target_slot, run_mode)

	_hide_clear_confirm()
	refresh_from_ledger()
	slot_cleared.emit(target_slot)


func _on_select_replay_slot(slot_id: String) -> void:
	_play_ui_sound("UI_BUTTON_WOOD_CLICK")
	_replay_slot_id = slot_id
	_rebuild_replay_slot_bar()
	_rebuild_replay_list()


func _on_chapter_replay_node_pressed(slot_id: String, node_id: String) -> void:
	_play_ui_sound("FOLEY_PAGE_TURN_JOURNAL")
	var ledger: Node = _get_ledger()
	if ledger != null and ledger.has_method("enter_chapter_replay"):
		ledger.call("enter_chapter_replay", slot_id)
	chapter_replay_requested.emit(slot_id, node_id)


# ==============================================================================
# 柔和羽化暗幕与主视觉安全兜底生成
# ==============================================================================

func _make_horizontal_scrim(base: Color, hc: bool) -> GradientTexture2D:
	# 柔和羽化左 46% 暗幕（alpha 0.78 -> 0.42 -> 0.0），右侧热面与纸笺完全通透
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.24, 0.36, 0.46, 1.0])
	grad.colors = PackedColorArray([
		Color(base.r, base.g, base.b, 0.92 if hc else 0.78),
		Color(base.r, base.g, base.b, 0.84 if hc else 0.62),
		Color(base.r, base.g, base.b, 0.56 if hc else 0.42),
		Color(base.r, base.g, base.b, 0.08 if hc else 0.0),
		Color(base.r, base.g, base.b, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 256
	tex.height = 16
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.0, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex


func _make_vertical_bottom_scrim(base: Color, hc: bool) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.76, 1.0])
	grad.colors = PackedColorArray([
		Color(base.r, base.g, base.b, 0.0),
		Color(base.r, base.g, base.b, 0.0),
		Color(base.r, base.g, base.b, 0.42 if hc else 0.22),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 16
	tex.height = 256
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	return tex


func _make_procedural_hero_fallback() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([
		Color("181310"),
		Color("3A2A1F"),
		Color("6B4B35"),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 256
	tex.height = 256
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.74, 0.44)
	tex.fill_to = Vector2(0.10, 0.95)
	return tex
