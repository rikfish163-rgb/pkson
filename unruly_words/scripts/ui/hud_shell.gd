class_name HudShell
extends CanvasLayer
## 《字不听话》v8.0.6 游玩态极简克制 HUD（SafeArea 留白，视觉占比 ≤ 10%）。
## 美学标杆：Florence × Assemble with Care × Unpacking × Strange Horticulture。
## 左上复古日历轻徽标（#141D28 + #F7F1E5 对比度 15.10:1 ≥ 15:1 + 只读回顾角标）、
## 右上轻量工具栏、顶部中段 3 层非剧透微提示纸条、底侧静音视觉字幕纸签与边缘微光波纹、底部居中四象限切换条。

signal journal_requested()
signal hint_requested(tier: int)
signal mute_toggled(muted: bool)
signal settings_requested()
signal quadrant_selected(quad_id: String)

const QUADRANTS: Array[String] = [
	"QUAD_DESK",
	"QUAD_WINDOW",
	"QUAD_KITCHEN_CORNER",
	"QUAD_SHELF",
]

const QUADRANT_DISPLAY_NAMES: Dictionary = {
	"QUAD_DESK": "书桌",
	"QUAD_WINDOW": "窗边",
	"QUAD_KITCHEN_CORNER": "餐角",
	"QUAD_SHELF": "书架",
}

const PHASE_MOOD_ZH: Dictionary = {
	"night": "夜雨",
	"lamp": "台灯下",
	"overcast": "阴窗",
	"dusk": "黄昏",
	"morning": "晨光",
}

const QUADRANT_LOC_KEYS: Dictionary = {
	"QUAD_DESK": "hud.quad_desk",
	"QUAD_WINDOW": "hud.quad_window",
	"QUAD_KITCHEN_CORNER": "hud.quad_kitchen",
	"QUAD_SHELF": "hud.quad_shelf",
}

const QUADRANT_EDGES: Dictionary = {
	"QUAD_DESK": "bottom",
	"QUAD_WINDOW": "top",
	"QUAD_KITCHEN_CORNER": "right",
	"QUAD_SHELF": "left",
}

const QUADRANT_DIRECTION_GLYPHS: Dictionary = {
	"QUAD_DESK": "·",
	"QUAD_WINDOW": "↑",
	"QUAD_KITCHEN_CORNER": "→",
	"QUAD_SHELF": "←",
}

# 核心色彩令牌（对齐 ArtPaletteTokens 单一真相源，#F7F1E5 on #141D28 对比度 = 15.10:1）
const COL_HUD_INK_BG := Color("141D28")
const COL_COTTON_PAPER := ArtPaletteTokens.COTTON_PAPER # #F7F1E5
const COL_WALNUT := ArtPaletteTokens.WALNUT             # #4E3828
const COL_DEEP_INK := Color("26211D")                   # 14.17:1 on #F7F1E5
const COL_BRASS_LINE := Color("B89B6A")
const COL_BRASS_DARK := Color("8C7355")
const COL_WARM_GOLD := Color("F2BE5A")                  # 9.94:1 on #141D28
const COL_CINNABAR := ArtPaletteTokens.CINNABAR         # #B33727
const COL_CURSOR_RED := ArtPaletteTokens.CURSOR         # #DC4233
const COL_REPLAY_BG := Color("1B2736")

const FONT_PATH := "res://assets/fonts/PaperDesk.ttf"
const EDITORIAL_THEME_PATH := "res://scripts/ui/editorial_theme.gd"
const PAPER_TILE_TEX_PATH := "res://assets/textures/editorial_2d/paper_cotton_tile.png"
const POSTMARK_TEX_PATH := "res://assets/textures/editorial_2d/postmark_stamp_alpha.png"
const LOCALIZATION_PATH := "res://data/localization_zh.json"
const LEVELS_PATH := "res://data/levels.json"
const CHAPTERS_PATH := "res://data/chapters.json"

const BASE_SAFE_MARGIN_H := 20
const BASE_SAFE_MARGIN_V := 14
const MAX_VISIBLE_CAPTIONS := 2
const MAX_QUEUED_CAPTIONS := 6

const DEFAULT_STRINGS: Dictionary = {
	"hud.day_badge": "第 %d 天",
	"hud.journal": "手账",
	"hud.hint": "提示",
	"hud.sound_on": "声音",
	"hud.sound_off": "静音",
	"hud.quad_desk": "书桌",
	"hud.quad_window": "窗边",
	"hud.quad_kitchen": "餐角",
	"hud.quad_shelf": "书架",
	"hud.replay_badge": "重温中",
	"settings.title": "设置",
	"captions.rain_forecast": "更晚可能会有更大的雨势",
	"captions.rain_forecast_tagged": "[天气预报] 更晚可能会有更大的雨势",
	"captions.ambience_rain": "♪ 雨声渐缓",
	"captions.ambience_lamp": "♪ 暖灯微嗡",
	"captions.ambience_morning": "♪ 晨风入窗",
	"captions.sfx_bolt": "[咚 · 铁钉卡住]",
	"captions.sfx_marquee": "[咔嚓 · 线断了]",
	"captions.sfx_phone": "[叮 · 消息来了]",
	"captions.sfx_ceramic": "[叩 · 瓷碗轻响]",
}

const HINT_TIER_LABELS: Dictionary = {
	1: "微风 · 壹",
	2: "指尖 · 贰",
	3: "落笔 · 叁",
}

const HINT_TIER_ACCENTS: Dictionary = {
	1: Color("8C7355"),
	2: Color("6E472B"),
	3: Color("A83124"),
}


class _EdgeGlowCanvas extends Control:
	## 静音视觉字幕边缘微光波纹层：标准模式绘制柔和扩散波纹，减动效模式降级为静态轻亮边。
	var _cues: Array[Dictionary] = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(false)

	func trigger_edge(edge: String, reduced_motion: bool, high_contrast: bool, accent: Color) -> void:
		for existing: Dictionary in _cues:
			if String(existing.get("edge", "")) == edge and bool(existing.get("static_mode", false)) == reduced_motion:
				existing["elapsed"] = 0.0
				existing["high_contrast"] = high_contrast
				queue_redraw()
				set_process(true)
				return
		_cues.append({
			"edge": edge,
			"elapsed": 0.0,
			"duration": 0.90 if reduced_motion else 1.10,
			"static_mode": reduced_motion,
			"high_contrast": high_contrast,
			"color": accent,
		})
		if _cues.size() > 4:
			_cues.pop_front()
		set_process(true)
		queue_redraw()

	func clear_all() -> void:
		_cues.clear()
		set_process(false)
		queue_redraw()

	func convert_active_to_static() -> void:
		for item: Dictionary in _cues:
			item["static_mode"] = true
		queue_redraw()

	func has_active_cues() -> bool:
		return not _cues.is_empty()

	func is_all_static() -> bool:
		for item: Dictionary in _cues:
			if not bool(item.get("static_mode", false)):
				return false
		return true

	func _process(delta: float) -> void:
		if _cues.is_empty():
			set_process(false)
			return
		var idx: int = _cues.size() - 1
		while idx >= 0:
			var item: Dictionary = _cues[idx]
			var next_t: float = float(item.get("elapsed", 0.0)) + delta
			var dur: float = maxf(float(item.get("duration", 1.0)), 0.05)
			if next_t >= dur:
				_cues.remove_at(idx)
			else:
				item["elapsed"] = next_t
			idx -= 1
		queue_redraw()
		if _cues.is_empty():
			set_process(false)

	func _draw() -> void:
		var rect_size: Vector2 = size
		if rect_size.x <= 4.0 or rect_size.y <= 4.0:
			return
		for item: Dictionary in _cues:
			var edge: String = String(item.get("edge", "bottom"))
			var elapsed: float = float(item.get("elapsed", 0.0))
			var dur: float = maxf(float(item.get("duration", 1.0)), 0.05)
			var progress: float = clampf(elapsed / dur, 0.0, 1.0)
			var base_col: Color = item.get("color", COL_WARM_GOLD)
			var hc: bool = bool(item.get("high_contrast", false))
			if bool(item.get("static_mode", false)):
				var static_alpha: float = 0.88 if hc else 0.62
				_draw_static_edge(rect_size, edge, Color(base_col.r, base_col.g, base_col.b, static_alpha), hc)
			else:
				var wave_env: float = sin(progress * PI)
				var base_alpha: float = (0.72 if hc else 0.48) * wave_env
				_draw_ripple_edge(rect_size, edge, progress, Color(base_col.r, base_col.g, base_col.b, base_alpha))

	func _draw_static_edge(vp: Vector2, edge: String, col: Color, hc: bool) -> void:
		var thickness: float = 4.0 if hc else 3.0
		var span_ratio: float = 0.44
		match edge:
			"left":
				var h: float = vp.y * span_ratio
				draw_rect(Rect2(0.0, (vp.y - h) * 0.5, thickness, h), col, true)
			"right":
				var h_r: float = vp.y * span_ratio
				draw_rect(Rect2(vp.x - thickness, (vp.y - h_r) * 0.5, thickness, h_r), col, true)
			"top":
				var w_t: float = vp.x * span_ratio
				draw_rect(Rect2((vp.x - w_t) * 0.5, 0.0, w_t, thickness), col, true)
			_:
				var w_b: float = vp.x * span_ratio
				draw_rect(Rect2((vp.x - w_b) * 0.5, vp.y - thickness, w_b, thickness), col, true)

	func _draw_ripple_edge(vp: Vector2, edge: String, progress: float, col: Color) -> void:
		var band_alpha: float = col.a * 0.42
		var soft_col := Color(col.r, col.g, col.b, band_alpha)
		var faint_col := Color(col.r, col.g, col.b, band_alpha * 0.45)
		var span_ratio: float = 0.48
		var reach: float = 8.0 + 18.0 * progress
		var reach2: float = 4.0 + 11.0 * progress
		match edge:
			"left":
				var h: float = vp.y * span_ratio
				var y0: float = (vp.y - h) * 0.5
				draw_rect(Rect2(0.0, y0, 3.0, h), col, true)
				draw_rect(Rect2(3.0, y0 + h * 0.08, reach2, h * 0.84), faint_col, true)
				draw_arc(Vector2(0.0, vp.y * 0.5), reach * 2.2, -PI * 0.42, PI * 0.42, 24, soft_col, 2.0, true)
			"right":
				var h_r: float = vp.y * span_ratio
				var y0_r: float = (vp.y - h_r) * 0.5
				draw_rect(Rect2(vp.x - 3.0, y0_r, 3.0, h_r), col, true)
				draw_rect(Rect2(vp.x - 3.0 - reach2, y0_r + h_r * 0.08, reach2, h_r * 0.84), faint_col, true)
				draw_arc(Vector2(vp.x, vp.y * 0.5), reach * 2.2, PI * 0.58, PI * 1.42, 24, soft_col, 2.0, true)
			"top":
				var w_t: float = vp.x * span_ratio
				var x0_t: float = (vp.x - w_t) * 0.5
				draw_rect(Rect2(x0_t, 0.0, w_t, 3.0), col, true)
				draw_rect(Rect2(x0_t + w_t * 0.08, 3.0, w_t * 0.84, reach2), faint_col, true)
				draw_arc(Vector2(vp.x * 0.5, 0.0), reach * 2.4, PI * 0.08, PI * 0.92, 24, soft_col, 2.0, true)
			_:
				var w_b: float = vp.x * span_ratio
				var x0_b: float = (vp.x - w_b) * 0.5
				draw_rect(Rect2(x0_b, vp.y - 3.0, w_b, 3.0), col, true)
				draw_rect(Rect2(x0_b + w_b * 0.08, vp.y - 3.0 - reach2, w_b * 0.84, reach2), faint_col, true)
				draw_arc(Vector2(vp.x * 0.5, vp.y), reach * 2.4, PI * 1.08, PI * 1.92, 24, soft_col, 2.0, true)


var enable_shortcuts: bool = true

var _loc_strings: Dictionary = {}
var _levels_meta: Dictionary = {}
var _chapters_meta: Dictionary = {}

var _paper_font: Font = null
var _paper_tile_tex: Texture2D = null
var _postmark_tex: Texture2D = null
var _editorial_theme_script: Script = null

var _current_day: int = 1
var _current_title: String = ""
var _current_node_id: String = ""
var _current_phase: String = "lamp"
var _active_quadrant: String = "QUAD_DESK"
var _replay_active: bool = false
var _hud_visible: bool = true

var _font_scale: float = 1.0
var _high_contrast: bool = false
var _reduced_motion: bool = false
var _muted: bool = false
var _mute_captions: bool = false
var _subtitles: bool = true
var _colorblind_dual: bool = false

var _hint_tier_cursor: int = 0
var _current_hint_tier: int = 1
var _emitting_quadrant: bool = false

# UI 节点引用
var _hud_root: Control = null
var _edge_glow: _EdgeGlowCanvas = null
var _safe_margin: MarginContainer = null
var _frame: Control = null

var _day_badge_panel: PanelContainer = null
var _day_seal_bar: ColorRect = null
var _day_postmark_icon: TextureRect = null
var _day_label: Label = null
var _replay_badge: PanelContainer = null
var _replay_label: Label = null
var _subtitle_label: Label = null

var _toolbar_panel: PanelContainer = null
var _journal_btn: Button = null
var _hint_btn: Button = null
var _mute_btn: Button = null
var _settings_btn: Button = null

var _hint_strip: PanelContainer = null
var _hint_grain_rect: TextureRect = null
var _hint_accent_bar: ColorRect = null
var _hint_tier_label: Label = null
var _hint_text_label: Label = null
var _hint_tween: Tween = null

var _caption_anchor: VBoxContainer = null
var _active_captions: Array[Dictionary] = []
var _caption_queue: Array[Dictionary] = []

var _quadrant_bar_panel: PanelContainer = null
var _quadrant_buttons: Dictionary = {}
var _quadrant_underlines: Dictionary = {}


func _init() -> void:
	layer = 10
	name = "HudShell"


func _ready() -> void:
	if _hud_root == null:
		_load_optional_assets()
		_load_static_tables()
		_build_ui_tree()
	_sync_initial_state_from_autoloads()
	set_day(_current_day, _current_title)
	set_replay_badge(_replay_active)
	if not _hud_visible:
		set_hud_visible(false)
	_connect_event_bus()
	_refresh_all_visuals()
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_size_changed):
		vp.size_changed.connect(_on_viewport_size_changed)


func _exit_tree() -> void:
	_disconnect_event_bus()
	var vp: Viewport = get_viewport()
	if vp != null and vp.size_changed.is_connected(_on_viewport_size_changed):
		vp.size_changed.disconnect(_on_viewport_size_changed)
	_kill_all_tweens()


func _unhandled_key_input(event: InputEvent) -> void:
	if not enable_shortcuts or not _hud_visible or not visible:
		return
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	var vp: Viewport = get_viewport()
	if vp != null:
		var focused: Control = vp.gui_get_focus_owner()
		if focused is LineEdit or focused is TextEdit:
			return
	if _has_active_input_router():
		return
	if key_event.keycode == KEY_J and not key_event.ctrl_pressed and not key_event.alt_pressed:
		journal_requested.emit()
		if vp != null and get_signal_connection_list("journal_requested").size() > 0:
			vp.set_input_as_handled()
	elif key_event.keycode == KEY_ESCAPE:
		settings_requested.emit()
		if vp != null and get_signal_connection_list("settings_requested").size() > 0:
			vp.set_input_as_handled()


# ============================================================================
# 公开接口（Public API）
# ============================================================================

func set_day(day: int, title: String = "") -> void:
	_current_day = clampi(day, 1, 25)
	_current_title = title.strip_edges()
	if _day_label != null:
		_day_label.text = "第 %d 天" % _current_day
	if _subtitle_label != null:
		var mood: String = String(PHASE_MOOD_ZH.get(_current_phase, "台灯下"))
		if _current_title.is_empty():
			_subtitle_label.text = mood
			_subtitle_label.visible = true
		else:
			_subtitle_label.text = "%s · %s" % [mood, _current_title]
			_subtitle_label.visible = true
	_layout_responsive_elements()


func set_replay_badge(active: bool) -> void:
	_replay_active = active
	if _replay_badge != null:
		_replay_badge.visible = _replay_active
	_layout_responsive_elements()


func is_replay_badge_active() -> bool:
	return _replay_active


func set_hud_visible(v: bool) -> void:
	_hud_visible = v
	visible = v
	if _hud_root != null:
		_hud_root.visible = v
	if not v:
		clear_hint()
		clear_captions()
		if _edge_glow != null:
			_edge_glow.clear_all()


func is_hud_visible() -> bool:
	return _hud_visible


func show_hint(tier: int, text: String) -> void:
	var clamped_tier: int = clampi(tier, 1, 3)
	var clean_text: String = text.strip_edges()
	if clean_text.is_empty():
		clean_text = _resolve_level_hint(_current_node_id, clamped_tier)
	if clean_text.is_empty() or _hint_strip == null:
		return

	_current_hint_tier = clamped_tier
	_hint_tier_cursor = clamped_tier
	var tier_tag: String = String(HINT_TIER_LABELS.get(clamped_tier, "提示"))
	var accent_col: Color = HINT_TIER_ACCENTS.get(clamped_tier, COL_BRASS_DARK)

	if _hint_tier_label != null:
		_hint_tier_label.text = "〔%s〕" % tier_tag
		_hint_tier_label.add_theme_color_override("font_color", COL_DEEP_INK if _high_contrast else accent_col)
	if _hint_accent_bar != null:
		_hint_accent_bar.color = accent_col
	if _hint_text_label != null:
		_hint_text_label.text = clean_text

	_apply_hint_strip_style(accent_col)
	_kill_hint_tween()

	_hint_strip.visible = true
	_layout_responsive_elements()

	var hold_sec: float = clampf(4.2 + float(clean_text.length()) * 0.06, 4.2, 7.2)
	if _reduced_motion or not is_inside_tree():
		_hint_strip.modulate.a = 1.0
		if is_inside_tree():
			_hint_tween = create_tween()
			_hint_tween.tween_interval(hold_sec)
			_hint_tween.tween_callback(clear_hint)
	else:
		_hint_strip.modulate.a = 0.05
		_hint_tween = create_tween()
		_hint_tween.tween_property(_hint_strip, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_hint_tween.tween_interval(hold_sec)
		_hint_tween.tween_property(_hint_strip, "modulate:a", 0.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_hint_tween.tween_callback(func() -> void:
			if _hint_strip != null:
				_hint_strip.visible = false
		)


func clear_hint() -> void:
	_kill_hint_tween()
	if _hint_strip != null:
		_hint_strip.modulate.a = 0.0
		_hint_strip.visible = false


func is_hint_visible() -> bool:
	return _hint_strip != null and _hint_strip.visible and _hint_strip.modulate.a > 0.01


func set_active_quadrant(quad_id: String, sync_event_bus: bool = false) -> void:
	if not (quad_id in QUADRANTS):
		return
	_active_quadrant = quad_id
	_refresh_quadrant_bar_styles()
	if sync_event_bus:
		_emit_quadrant_to_bus(quad_id)


func get_active_quadrant() -> String:
	return _active_quadrant


func set_muted_state(muted: bool, emit_sig: bool = false) -> void:
	_muted = muted
	_refresh_toolbar_texts_and_styles()
	if emit_sig:
		mute_toggled.emit(_muted)


func is_muted_state() -> bool:
	return _muted


func apply_settings(settings: Dictionary) -> void:
	if settings.has("font_scale"):
		var raw_scale: float = float(settings.get("font_scale", 1.0))
		_font_scale = clampf(raw_scale, 1.0, 1.35)
	if settings.has("high_contrast"):
		_high_contrast = bool(settings.get("high_contrast", false))
	if settings.has("reduced_motion"):
		_reduced_motion = bool(settings.get("reduced_motion", false))
		if _reduced_motion and _edge_glow != null:
			_edge_glow.convert_active_to_static()
	if settings.has("muted"):
		_muted = bool(settings.get("muted", false))
	if settings.has("mute_captions"):
		_mute_captions = bool(settings.get("mute_captions", false))
	if settings.has("subtitles"):
		_subtitles = bool(settings.get("subtitles", true))
	if settings.has("colorblind_dual_encoding"):
		_colorblind_dual = bool(settings.get("colorblind_dual_encoding", false))
	_refresh_all_visuals()


func push_visual_audio_cue(cue_id: String, caption_text: String, quad_id: String = "QUAD_DESK", world_pos: Vector3 = Vector3.ZERO) -> void:
	if not _hud_visible or not _should_show_visual_cues():
		return
	var clean_caption: String = _resolve_caption_text(cue_id, caption_text)
	var edge: String = _resolve_cue_edge(quad_id, world_pos)
	if _edge_glow != null:
		var glow_col: Color = COL_WARM_GOLD if not cue_id.begins_with("VOICE_") else COL_COTTON_PAPER
		_edge_glow.trigger_edge(edge, _reduced_motion, _high_contrast, glow_col)

	if clean_caption.is_empty():
		return

	# 同文案已在屏上展示时仅刷新停留时长，避免快速拟音堆叠遮屏
	for active_item: Dictionary in _active_captions:
		if String(active_item.get("caption", "")) == clean_caption:
			_refresh_caption_lifetime(active_item)
			return

	for queued_item: Dictionary in _caption_queue:
		if String(queued_item.get("caption", "")) == clean_caption:
			return

	var payload: Dictionary = {
		"cue_id": cue_id,
		"caption": clean_caption,
		"quad_id": quad_id if (quad_id in QUADRANTS) else _active_quadrant,
		"edge": edge,
	}
	if _active_captions.size() < MAX_VISIBLE_CAPTIONS:
		_spawn_caption_bubble(payload)
	else:
		if _caption_queue.size() >= MAX_QUEUED_CAPTIONS:
			_caption_queue.pop_front()
		_caption_queue.append(payload)


func clear_captions() -> void:
	_caption_queue.clear()
	for item: Dictionary in _active_captions:
		var tw: Variant = item.get("tween", null)
		if tw is Tween and (tw as Tween).is_valid():
			(tw as Tween).kill()
		var node_var: Variant = item.get("panel", null)
		if node_var is Node and is_instance_valid(node_var):
			(node_var as Node).queue_free()
	_active_captions.clear()


func get_active_caption_count() -> int:
	return _active_captions.size()


func get_day_badge_contrast_ratio() -> float:
	return ArtPaletteTokens.contrast_ratio(COL_COTTON_PAPER, COL_HUD_INK_BG)


func get_occupied_area_ratio() -> float:
	## 计算当前可见 HUD 控件包围盒总面积占视口面积比例（设计契约 ≤ 0.10）。
	var vp_size: Vector2 = _get_viewport_size()
	var total_vp_area: float = maxf(vp_size.x * vp_size.y, 1.0)
	var used_area: float = 0.0
	for panel: Control in [_day_badge_panel, _toolbar_panel, _quadrant_bar_panel, _hint_strip]:
		if panel != null and panel.visible:
			var s: Vector2 = panel.size
			if s.x <= 1.0 or s.y <= 1.0:
				s = panel.get_combined_minimum_size()
			used_area += s.x * s.y
	for item: Dictionary in _active_captions:
		var p: Variant = item.get("panel", null)
		if p is Control and is_instance_valid(p) and (p as Control).visible:
			var cs: Vector2 = (p as Control).size
			if cs.x <= 1.0 or cs.y <= 1.0:
				cs = (p as Control).get_combined_minimum_size()
			used_area += cs.x * cs.y
	return used_area / total_vp_area


# ============================================================================
# 资源与静态配置安全加载（零裸 preload，全离线回退）
# ============================================================================

func _load_optional_assets() -> void:
	if ResourceLoader.exists(FONT_PATH):
		var loaded_font: Resource = load(FONT_PATH)
		if loaded_font is Font:
			_paper_font = loaded_font as Font
	if ResourceLoader.exists(EDITORIAL_THEME_PATH):
		var loaded_theme_script: Resource = load(EDITORIAL_THEME_PATH)
		if loaded_theme_script is Script:
			_editorial_theme_script = loaded_theme_script as Script
	if ResourceLoader.exists(PAPER_TILE_TEX_PATH):
		var tex: Resource = load(PAPER_TILE_TEX_PATH)
		if tex is Texture2D:
			_paper_tile_tex = tex as Texture2D
	if ResourceLoader.exists(POSTMARK_TEX_PATH):
		var pm_tex: Resource = load(POSTMARK_TEX_PATH)
		if pm_tex is Texture2D:
			_postmark_tex = pm_tex as Texture2D


func _load_static_tables() -> void:
	_loc_strings = DEFAULT_STRINGS.duplicate()
	var loc_json: Dictionary = _read_json_dict(LOCALIZATION_PATH)
	var strings_var: Variant = loc_json.get("strings", null)
	if strings_var is Dictionary:
		var s_dict: Dictionary = strings_var
		for k: Variant in s_dict.keys():
			if s_dict[k] is String:
				_loc_strings[String(k)] = String(s_dict[k])

	var chapters_json: Dictionary = _read_json_dict(CHAPTERS_PATH)
	var chapters_arr: Variant = chapters_json.get("chapters", [])
	if chapters_arr is Array:
		for c_item: Variant in chapters_arr:
			if c_item is Dictionary:
				var c_dict: Dictionary = c_item
				var act_idx: int = int(c_dict.get("act", -1))
				if act_idx >= 0:
					_chapters_meta[act_idx] = c_dict

	var levels_json: Dictionary = _read_json_dict(LEVELS_PATH)
	var levels_arr: Variant = levels_json.get("levels", [])
	if levels_arr is Array:
		for l_item: Variant in levels_arr:
			if l_item is Dictionary:
				var l_dict: Dictionary = l_item
				var nid: String = String(l_dict.get("node_id", ""))
				if not nid.is_empty():
					_levels_meta[nid] = l_dict


func _read_json_dict(res_path: String) -> Dictionary:
	if not FileAccess.file_exists(res_path):
		return {}
	var f: FileAccess = FileAccess.open(res_path, FileAccess.READ)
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


func _tr(key: String, fallback: String = "") -> String:
	var ledger: Node = _get_soul_ledger()
	if ledger != null:
		var cfg: Variant = ledger.get("config")
		if cfg != null and cfg is Object and (cfg as Object).has_method("tr_zh"):
			var res: Variant = (cfg as Object).call("tr_zh", key, "")
			if res is String and not String(res).is_empty():
				return String(res)
	if _loc_strings.has(key):
		return String(_loc_strings[key])
	return fallback


# ============================================================================
# UI 节点树构建（≤10% 紧凑布局，中央完全穿透 MOUSE_FILTER_IGNORE）
# ============================================================================

func _build_ui_tree() -> void:
	_hud_root = Control.new()
	_hud_root.name = "HudRoot"
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_root)

	_edge_glow = _EdgeGlowCanvas.new()
	_edge_glow.name = "EdgeGlowCanvas"
	_edge_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	_edge_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_edge_glow)

	_safe_margin = MarginContainer.new()
	_safe_margin.name = "SafeAreaMargin"
	_safe_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_safe_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_safe_margin)

	_frame = Control.new()
	_frame.name = "SafeFrame"
	_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe_margin.add_child(_frame)

	_build_top_left_day_badge()
	_build_top_right_toolbar()
	_build_top_center_hint_strip()
	_build_bottom_caption_stack()
	_build_bottom_quadrant_bar()


func _build_top_left_day_badge() -> void:
	_day_badge_panel = PanelContainer.new()
	_day_badge_panel.name = "DayBadgePill"
	_day_badge_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_day_badge_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	_frame.add_child(_day_badge_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_day_badge_panel.add_child(hbox)

	_day_seal_bar = ColorRect.new()
	_day_seal_bar.custom_minimum_size = Vector2(2.0, 20.0)
	_day_seal_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_day_seal_bar.color = Color(COL_BRASS_LINE.r, COL_BRASS_LINE.g, COL_BRASS_LINE.b, 0.72)
	_day_seal_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_day_seal_bar)

	if _postmark_tex != null:
		_day_postmark_icon = TextureRect.new()
		_day_postmark_icon.texture = _postmark_tex
		_day_postmark_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_day_postmark_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_day_postmark_icon.custom_minimum_size = Vector2(14.0, 14.0)
		_day_postmark_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_day_postmark_icon.modulate = Color(0.97, 0.94, 0.89, 0.55)
		_day_postmark_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_day_postmark_icon.visible = false
		hbox.add_child(_day_postmark_icon)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 1)
	vbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(vbox)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 6)
	top_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(top_row)

	_day_label = Label.new()
	_day_label.name = "DayLabel"
	_day_label.text = "第 1 天"
	_day_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_day_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(_day_label)

	_replay_badge = PanelContainer.new()
	_replay_badge.name = "ReplayReadonlyBadge"
	_replay_badge.visible = _replay_active
	_replay_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_replay_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(_replay_badge)

	_replay_label = Label.new()
	_replay_label.name = "ReplayLabel"
	_replay_label.text = "重温中"
	_replay_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_replay_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_replay_badge.add_child(_replay_label)

	_subtitle_label = Label.new()
	_subtitle_label.name = "ActSubtitleLabel"
	_subtitle_label.text = ""
	_subtitle_label.visible = false
	_subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_subtitle_label)


func _build_top_right_toolbar() -> void:
	_toolbar_panel = PanelContainer.new()
	_toolbar_panel.name = "TopRightToolbar"
	_toolbar_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_toolbar_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_toolbar_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	_frame.add_child(_toolbar_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 4)
	hbox.alignment = BoxContainer.ALIGNMENT_END
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toolbar_panel.add_child(hbox)

	_journal_btn = _create_hud_button("JournalButton", "手账", _on_journal_pressed)
	_journal_btn.tooltip_text = "手账 (J)"
	_hint_btn = _create_hud_button("HintButton", "提示", _on_hint_pressed)
	_hint_btn.tooltip_text = "轻提示"
	_mute_btn = _create_hud_button("MuteButton", "静音", _on_mute_pressed)
	_settings_btn = _create_hud_button("SettingsButton", "设置", _on_settings_pressed)
	_settings_btn.tooltip_text = "设置 (Esc)"

	hbox.add_child(_journal_btn)
	hbox.add_child(_hint_btn)
	hbox.add_child(_mute_btn)
	hbox.add_child(_settings_btn)


func _build_top_center_hint_strip() -> void:
	_hint_strip = PanelContainer.new()
	_hint_strip.name = "MicroHintStrip"
	_hint_strip.visible = false
	_hint_strip.modulate.a = 0.0
	_hint_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_hint_strip)

	if _paper_tile_tex != null:
		_hint_grain_rect = TextureRect.new()
		_hint_grain_rect.texture = _paper_tile_tex
		_hint_grain_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_hint_grain_rect.stretch_mode = TextureRect.STRETCH_TILE
		_hint_grain_rect.modulate = Color(1.0, 1.0, 1.0, 0.05)
		_hint_grain_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hint_strip.add_child(_hint_grain_rect)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_strip.add_child(hbox)

	_hint_accent_bar = ColorRect.new()
	_hint_accent_bar.custom_minimum_size = Vector2(3.0, 16.0)
	_hint_accent_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hint_accent_bar.color = COL_BRASS_DARK
	_hint_accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_hint_accent_bar)

	_hint_tier_label = Label.new()
	_hint_tier_label.name = "HintTierTag"
	_hint_tier_label.text = "〔微风 · 壹〕"
	_hint_tier_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint_tier_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_hint_tier_label)

	_hint_text_label = Label.new()
	_hint_text_label.name = "HintBodyLabel"
	_hint_text_label.text = ""
	_hint_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_text_label.custom_minimum_size = Vector2(220.0, 0.0)
	_hint_text_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint_text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_hint_text_label)


func _build_bottom_caption_stack() -> void:
	_caption_anchor = VBoxContainer.new()
	_caption_anchor.name = "VisualAudioCaptionStack"
	_caption_anchor.alignment = BoxContainer.ALIGNMENT_BEGIN
	_caption_anchor.add_theme_constant_override("separation", 5)
	_caption_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_caption_anchor)


func _build_bottom_quadrant_bar() -> void:
	_quadrant_bar_panel = PanelContainer.new()
	_quadrant_bar_panel.name = "QuadrantSwitcherBar"
	_quadrant_bar_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	_frame.add_child(_quadrant_bar_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 4)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quadrant_bar_panel.add_child(hbox)

	_quadrant_buttons.clear()
	_quadrant_underlines.clear()

	for idx: int in range(QUADRANTS.size()):
		var quad_id: String = QUADRANTS[idx]
		if idx > 0:
			var sep_dot := Label.new()
			sep_dot.text = "·"
			sep_dot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			sep_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sep_dot.add_theme_color_override("font_color", Color(COL_BRASS_LINE.r, COL_BRASS_LINE.g, COL_BRASS_LINE.b, 0.55))
			hbox.add_child(sep_dot)

		var slot := VBoxContainer.new()
		slot.add_theme_constant_override("separation", 2)
		slot.alignment = BoxContainer.ALIGNMENT_CENTER
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(slot)

		var display_name: String = String(QUADRANT_DISPLAY_NAMES.get(quad_id, quad_id))
		var btn: Button = _create_hud_button("Quad_" + quad_id, display_name, func() -> void:
			_on_quadrant_button_pressed(quad_id)
		)
		slot.add_child(btn)

		var underline := ColorRect.new()
		underline.name = "CinnabarUnderline"
		underline.custom_minimum_size = Vector2(22.0, 2.0)
		underline.color = Color("C23B2B")
		underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
		underline.visible = (quad_id == _active_quadrant)
		slot.add_child(underline)

		_quadrant_buttons[quad_id] = btn
		_quadrant_underlines[quad_id] = underline


func _create_hud_button(node_name: String, label_text: String, callback: Callable) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.text = label_text
	btn.flat = false
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.pressed.connect(callback)
	return btn


# ============================================================================
# 主题样式与大字响应式排版（1.0x / 1.2x / 1.35x 零裁切零重叠）
# ============================================================================

func _scaled_px(base_px: int) -> int:
	if _editorial_theme_script != null and _editorial_theme_script.has_method("scaled_font_size"):
		var res: Variant = _editorial_theme_script.call("scaled_font_size", base_px, _font_scale)
		if res is int:
			return int(res)
	return maxi(10, int(round(float(base_px) * _font_scale)))


func _refresh_all_visuals() -> void:
	if _hud_root == null:
		return

	# 若 EditorialTheme 已就位，挂载基础手工纸墨 Theme
	if _editorial_theme_script != null and _editorial_theme_script.has_method("build_theme"):
		var built: Variant = _editorial_theme_script.call("build_theme", _font_scale, _high_contrast, _current_phase)
		if built is Theme:
			_hud_root.theme = built as Theme

	_update_safe_area_margins()
	_refresh_day_badge_styles()
	_refresh_toolbar_texts_and_styles()
	_refresh_quadrant_bar_styles()
	_apply_hint_strip_style(HINT_TIER_ACCENTS.get(_current_hint_tier, COL_BRASS_DARK))
	_refresh_active_caption_styles()
	_layout_responsive_elements()


func _update_safe_area_margins() -> void:
	if _safe_margin == null:
		return
	var left_m: int = BASE_SAFE_MARGIN_H
	var right_m: int = BASE_SAFE_MARGIN_H
	var top_m: int = BASE_SAFE_MARGIN_V
	var bottom_m: int = BASE_SAFE_MARGIN_V

	# 安全合并移动设备刘海/底栏硬件 SafeArea（桌面与无头环境下保持紧凑留边）
	if DisplayServer.get_name() != "headless":
		var win_size: Vector2i = DisplayServer.window_get_size()
		var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
		if win_size.x > 0 and win_size.y > 0 and safe_rect.size.x > 0 and safe_rect.size.y > 0:
			if safe_rect.size.x <= win_size.x and safe_rect.size.y <= win_size.y:
				var vp_size: Vector2 = _get_viewport_size()
				var sx: float = vp_size.x / float(win_size.x)
				var sy: float = vp_size.y / float(win_size.y)
				left_m = maxi(left_m, clampi(int(round(float(safe_rect.position.x) * sx)), 0, 64))
				top_m = maxi(top_m, clampi(int(round(float(safe_rect.position.y) * sy)), 0, 48))
				var r_inset: int = win_size.x - (safe_rect.position.x + safe_rect.size.x)
				var b_inset: int = win_size.y - (safe_rect.position.y + safe_rect.size.y)
				right_m = maxi(right_m, clampi(int(round(float(r_inset) * sx)), 0, 64))
				bottom_m = maxi(bottom_m, clampi(int(round(float(b_inset) * sy)), 0, 48))

	_safe_margin.add_theme_constant_override("margin_left", left_m)
	_safe_margin.add_theme_constant_override("margin_right", right_m)
	_safe_margin.add_theme_constant_override("margin_top", top_m)
	_safe_margin.add_theme_constant_override("margin_bottom", bottom_m)


func _make_dark_pill_style(pad_h: int, pad_v: int, radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	# 极简半透暖炭墨薄纱（alpha=0.52）+ 细微黄铜底边，去除厚重网页药丸边框
	sb.bg_color = Color(COL_HUD_INK_BG.r, COL_HUD_INK_BG.g, COL_HUD_INK_BG.b, 0.92 if _high_contrast else 0.52)
	var border_col: Color = COL_WARM_GOLD if _high_contrast else Color(COL_BRASS_LINE.r, COL_BRASS_LINE.g, COL_BRASS_LINE.b, 0.28)
	sb.border_width_left = 1 if _high_contrast else 0
	sb.border_width_top = 1 if _high_contrast else 0
	sb.border_width_right = 1 if _high_contrast else 0
	sb.border_width_bottom = 2 if _high_contrast else 1
	sb.border_color = border_col
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_v)
	sb.content_margin_bottom = float(pad_v)
	sb.shadow_color = Color(0.03, 0.04, 0.06, 0.14)
	sb.shadow_size = 0 if _high_contrast else 4
	sb.shadow_offset = Vector2(0.0, 1.0)
	return sb


func _make_paper_strip_style(accent_col: Color, pad_h: int = 12, pad_v: int = 6) -> StyleBoxFlat:
	var sb: StyleBoxFlat = null
	if _editorial_theme_script != null and _editorial_theme_script.has_method("make_paper_card_style"):
		var candidate: Variant = _editorial_theme_script.call("make_paper_card_style", _high_contrast, _current_phase)
		if candidate is StyleBoxFlat:
			sb = (candidate as StyleBoxFlat).duplicate() as StyleBoxFlat
	if sb == null:
		sb = StyleBoxFlat.new()

	var phase_paper: Color = ArtPaletteTokens.color(_current_phase, "paper", COL_COTTON_PAPER)
	var paper_col: Color = COL_COTTON_PAPER if _high_contrast else phase_paper.lerp(COL_COTTON_PAPER, 0.65)
	sb.bg_color = Color(paper_col.r, paper_col.g, paper_col.b, 0.99 if _high_contrast else 0.95)
	var bw: int = 2 if _high_contrast else 1
	sb.border_width_left = maxi(bw, 2)
	sb.border_width_top = bw
	sb.border_width_right = bw
	sb.border_width_bottom = bw
	sb.border_color = COL_WALNUT if _high_contrast else Color(accent_col.r, accent_col.g, accent_col.b, 0.72)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_v)
	sb.content_margin_bottom = float(pad_v)
	sb.shadow_color = Color(0.08, 0.06, 0.05, 0.18)
	sb.shadow_size = 0 if _high_contrast else 3
	sb.shadow_offset = Vector2(0.0, 1.0)
	return sb


func _make_toolbar_button_style(state: String, active_highlight: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0

	match state:
		"hover":
			sb.bg_color = Color(0.97, 0.94, 0.89, 0.14)
			sb.set_border_width_all(0)
		"pressed":
			sb.bg_color = Color(COL_CINNABAR.r, COL_CINNABAR.g, COL_CINNABAR.b, 0.42)
			sb.set_border_width_all(0)
		"focus":
			sb.bg_color = Color(0.97, 0.94, 0.89, 0.12)
			sb.border_width_bottom = 2
			sb.border_color = COL_WARM_GOLD
		_:
			if active_highlight:
				sb.bg_color = Color(0.97, 0.94, 0.89, 0.09)
				sb.set_border_width_all(0)
			else:
				sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
				sb.set_border_width_all(0)
	return sb


func _apply_label_font(lbl: Label, base_px: int, font_col: Color) -> void:
	if lbl == null:
		return
	if _paper_font != null:
		lbl.add_theme_font_override("font", _paper_font)
	lbl.add_theme_font_size_override("font_size", _scaled_px(base_px))
	lbl.add_theme_color_override("font_color", font_col)


func _apply_button_theme(btn: Button, base_px: int, active_highlight: bool = false) -> void:
	if btn == null:
		return
	if _paper_font != null:
		btn.add_theme_font_override("font", _paper_font)
	btn.add_theme_font_size_override("font_size", _scaled_px(base_px))
	var text_col: Color = COL_WARM_GOLD if (active_highlight and _high_contrast) else (COL_COTTON_PAPER if active_highlight else Color("EAE1D1"))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", COL_COTTON_PAPER)
	btn.add_theme_color_override("font_pressed_color", COL_COTTON_PAPER)
	btn.add_theme_color_override("font_focus_color", COL_WARM_GOLD)
	btn.add_theme_color_override("font_shadow_color", Color(0.03, 0.03, 0.03, 0.65))
	btn.add_theme_constant_override("shadow_offset_x", 0)
	btn.add_theme_constant_override("shadow_offset_y", 1)
	btn.add_theme_stylebox_override("normal", _make_toolbar_button_style("normal", active_highlight))
	btn.add_theme_stylebox_override("hover", _make_toolbar_button_style("hover", active_highlight))
	btn.add_theme_stylebox_override("pressed", _make_toolbar_button_style("pressed", active_highlight))
	btn.add_theme_stylebox_override("focus", _make_toolbar_button_style("focus", active_highlight))


func _refresh_day_badge_styles() -> void:
	if _day_badge_panel == null:
		return
	_day_badge_panel.add_theme_stylebox_override("panel", _make_dark_pill_style(12, 5, 6))
	_apply_label_font(_day_label, 14, COL_COTTON_PAPER)
	_apply_label_font(_subtitle_label, 11, Color("DDD3C2") if not _high_contrast else COL_COTTON_PAPER)
	for lbl: Label in [_day_label, _subtitle_label]:
		if lbl != null:
			lbl.add_theme_color_override("font_shadow_color", Color(0.03, 0.03, 0.03, 0.68))
			lbl.add_theme_constant_override("shadow_offset_x", 0)
			lbl.add_theme_constant_override("shadow_offset_y", 1)

	if _replay_badge != null:
		var r_sb := StyleBoxFlat.new()
		r_sb.bg_color = Color(COL_HUD_INK_BG.r, COL_HUD_INK_BG.g, COL_HUD_INK_BG.b, 0.82 if _high_contrast else 0.45)
		r_sb.set_border_width_all(0)
		r_sb.border_width_bottom = 1
		r_sb.border_color = Color(COL_WARM_GOLD.r, COL_WARM_GOLD.g, COL_WARM_GOLD.b, 0.68)
		r_sb.set_corner_radius_all(4)
		r_sb.content_margin_left = 6.0
		r_sb.content_margin_right = 6.0
		r_sb.content_margin_top = 1.0
		r_sb.content_margin_bottom = 1.0
		_replay_badge.add_theme_stylebox_override("panel", r_sb)
		_apply_label_font(_replay_label, 10, COL_WARM_GOLD)
		_replay_label.text = "重温中"


func _refresh_toolbar_texts_and_styles() -> void:
	if _toolbar_panel == null:
		return
	_toolbar_panel.add_theme_stylebox_override("panel", _make_dark_pill_style(8, 4, 6))

	if _journal_btn != null:
		_journal_btn.text = "手账"
		_apply_button_theme(_journal_btn, 13, false)
	if _hint_btn != null:
		_hint_btn.text = "提示"
		_apply_button_theme(_hint_btn, 13, false)
	if _mute_btn != null:
		_mute_btn.text = "已静音" if _muted else "静音"
		_apply_button_theme(_mute_btn, 13, _muted)
	if _settings_btn != null:
		_settings_btn.text = "设置"
		_apply_button_theme(_settings_btn, 13, false)


func _refresh_quadrant_bar_styles() -> void:
	if _quadrant_bar_panel == null:
		return
	_quadrant_bar_panel.add_theme_stylebox_override("panel", _make_dark_pill_style(10, 4, 6))

	for quad_id: String in QUADRANTS:
		var btn_var: Variant = _quadrant_buttons.get(quad_id, null)
		var ul_var: Variant = _quadrant_underlines.get(quad_id, null)
		var is_active: bool = (quad_id == _active_quadrant)
		var base_name: String = String(QUADRANT_DISPLAY_NAMES.get(quad_id, quad_id))

		if btn_var is Button:
			var btn: Button = btn_var as Button
			if _colorblind_dual:
				btn.text = ("◆ " + base_name) if is_active else ("· " + base_name)
			else:
				btn.text = base_name
			_apply_button_theme(btn, 13, is_active)

		if ul_var is ColorRect:
			var ul: ColorRect = ul_var as ColorRect
			ul.visible = is_active
			ul.color = Color("C23B2B")


func _apply_hint_strip_style(accent_col: Color) -> void:
	if _hint_strip == null:
		return
	_hint_strip.add_theme_stylebox_override("panel", _make_paper_strip_style(accent_col, 11, 5))
	if _hint_grain_rect != null:
		_hint_grain_rect.visible = not _high_contrast
	var phase_ink: Color = COL_DEEP_INK if _high_contrast else ArtPaletteTokens.color(_current_phase, "ink", COL_DEEP_INK)
	if ArtPaletteTokens.contrast_ratio(phase_ink, COL_COTTON_PAPER) < 7.0:
		phase_ink = COL_DEEP_INK
	_apply_label_font(_hint_tier_label, 11, COL_DEEP_INK if _high_contrast else accent_col)
	_apply_label_font(_hint_text_label, 12, phase_ink)


func _refresh_active_caption_styles() -> void:
	var phase_ink: Color = COL_DEEP_INK if _high_contrast else ArtPaletteTokens.color(_current_phase, "ink", COL_DEEP_INK)
	if ArtPaletteTokens.contrast_ratio(phase_ink, COL_COTTON_PAPER) < 7.0:
		phase_ink = COL_DEEP_INK
	for item: Dictionary in _active_captions:
		var p_var: Variant = item.get("panel", null)
		var l_var: Variant = item.get("label", null)
		var g_var: Variant = item.get("grain", null)
		if p_var is PanelContainer and is_instance_valid(p_var):
			(p_var as PanelContainer).add_theme_stylebox_override("panel", _make_paper_strip_style(COL_BRASS_LINE, 10, 4))
		if l_var is Label and is_instance_valid(l_var):
			_apply_label_font(l_var as Label, 12, phase_ink)
		if g_var is TextureRect and is_instance_valid(g_var):
			(g_var as TextureRect).visible = not _high_contrast


func _layout_responsive_elements() -> void:
	if _frame == null:
		return
	var vp_size: Vector2 = _get_viewport_size()
	var left_m: int = _safe_margin.get_theme_constant("margin_left") if _safe_margin != null else BASE_SAFE_MARGIN_H
	var right_m: int = _safe_margin.get_theme_constant("margin_right") if _safe_margin != null else BASE_SAFE_MARGIN_H
	var top_m: int = _safe_margin.get_theme_constant("margin_top") if _safe_margin != null else BASE_SAFE_MARGIN_V
	var bottom_m: int = _safe_margin.get_theme_constant("margin_bottom") if _safe_margin != null else BASE_SAFE_MARGIN_V

	var avail_w: float = maxf(vp_size.x - float(left_m + right_m), 320.0)
	var avail_h: float = maxf(vp_size.y - float(top_m + bottom_m), 240.0)

	# 左上徽标与右上工具栏贴角排布
	var left_size: Vector2 = Vector2.ZERO
	if _day_badge_panel != null:
		_day_badge_panel.reset_size()
		left_size = _day_badge_panel.get_combined_minimum_size()
		_day_badge_panel.position = Vector2.ZERO

	var right_size: Vector2 = Vector2.ZERO
	if _toolbar_panel != null:
		_toolbar_panel.reset_size()
		right_size = _toolbar_panel.get_combined_minimum_size()
		_toolbar_panel.position = Vector2(avail_w - right_size.x, 0.0)

	# 顶部中段微提示条：优先嵌入左右徽标之间空隙；大字号或窄视口下自动下移一行避免任何重叠
	if _hint_strip != null:
		var gap_start: float = left_size.x + 12.0
		var gap_end: float = avail_w - right_size.x - 12.0
		var mid_gap: float = gap_end - gap_start
		var target_w: float = clampf(minf(440.0 * _font_scale, avail_w * 0.44), 280.0, 520.0)
		var hint_y: float = 2.0
		if _hint_text_label != null:
			var tier_w: float = _hint_tier_label.get_combined_minimum_size().x if _hint_tier_label != null else 72.0
			_hint_text_label.custom_minimum_size = Vector2(maxf(target_w - tier_w - 42.0, 160.0), 0.0)
		if mid_gap >= 300.0:
			target_w = minf(target_w, mid_gap)
			if _hint_text_label != null:
				var tier_w2: float = _hint_tier_label.get_combined_minimum_size().x if _hint_tier_label != null else 72.0
				_hint_text_label.custom_minimum_size = Vector2(maxf(target_w - tier_w2 - 42.0, 150.0), 0.0)
			var centered_x: float = (avail_w - target_w) * 0.5
			centered_x = clampf(centered_x, gap_start, gap_end - target_w)
			_hint_strip.custom_minimum_size = Vector2(target_w, 0.0)
			_hint_strip.reset_size()
			var hs: Vector2 = _hint_strip.get_combined_minimum_size()
			_hint_strip.size = Vector2(target_w, hs.y)
			_hint_strip.position = Vector2(centered_x, hint_y)
		else:
			hint_y = maxf(left_size.y, right_size.y) + 6.0
			target_w = minf(target_w, avail_w - 24.0)
			if _hint_text_label != null:
				var tier_w3: float = _hint_tier_label.get_combined_minimum_size().x if _hint_tier_label != null else 72.0
				_hint_text_label.custom_minimum_size = Vector2(maxf(target_w - tier_w3 - 42.0, 150.0), 0.0)
			_hint_strip.custom_minimum_size = Vector2(target_w, 0.0)
			_hint_strip.reset_size()
			var hs_below: Vector2 = _hint_strip.get_combined_minimum_size()
			_hint_strip.size = Vector2(target_w, hs_below.y)
			_hint_strip.position = Vector2((avail_w - target_w) * 0.5, hint_y)

	# 底部居中四象限切换条
	var quad_size: Vector2 = Vector2.ZERO
	if _quadrant_bar_panel != null:
		_quadrant_bar_panel.reset_size()
		quad_size = _quadrant_bar_panel.get_combined_minimum_size()
		_quadrant_bar_panel.size = quad_size
		_quadrant_bar_panel.position = Vector2((avail_w - quad_size.x) * 0.5, avail_h - quad_size.y)

	# 右上工具栏下方静音视觉字幕栈（与底部交互纸签与中央书桌完全零重叠）
	if _caption_anchor != null:
		var cap_w: float = clampf(300.0 * _font_scale, 220.0, minf(380.0, avail_w * 0.34))
		_caption_anchor.custom_minimum_size = Vector2(cap_w, 0.0)
		_caption_anchor.reset_size()
		var cap_size: Vector2 = _caption_anchor.get_combined_minimum_size()
		var cap_h: float = maxf(cap_size.y, 1.0)
		_caption_anchor.size = Vector2(cap_w, cap_h)
		_caption_anchor.position = Vector2(avail_w - cap_w, right_size.y + 8.0)


func _on_viewport_size_changed() -> void:
	_update_safe_area_margins()
	_layout_responsive_elements()


func _get_viewport_size() -> Vector2:
	var vp: Viewport = get_viewport()
	if vp != null:
		var r: Rect2 = vp.get_visible_rect()
		if r.size.x > 1.0 and r.size.y > 1.0:
			return r.size
	return Vector2(1280.0, 720.0)


# ============================================================================
# 静音视觉字幕纸签气泡系统
# ============================================================================

func _should_show_visual_cues() -> bool:
	return _muted or _mute_captions or _subtitles


func _resolve_caption_text(cue_id: String, raw_caption: String) -> String:
	var txt: String = raw_caption.strip_edges()
	if txt.is_empty():
		return ""
	# 若传入的是 localization key（如 captions.sfx_bolt），优先转中文文案
	if txt.begins_with("captions.") or _loc_strings.has(txt):
		txt = _tr(txt, txt)
	# 过滤纯内部未翻译的 UI 点击代号，避免每次点击按钮弹出英文字母
	if txt == cue_id and (txt.begins_with("UI_") or txt.begins_with("FOLEY_") or txt.begins_with("VOICE_")):
		var audio_dir: Node = _get_audio_director()
		if audio_dir == null:
			var ledger: Node = _get_soul_ledger()
			if ledger != null:
				var cfg: Variant = ledger.get("config")
				if cfg != null and cfg is Object and (cfg as Object).has_method("get_audio_cue"):
					var meta: Variant = (cfg as Object).call("get_audio_cue", cue_id)
					if meta is Dictionary and (meta as Dictionary).has("caption"):
						txt = String((meta as Dictionary).get("caption", ""))
		if txt == cue_id and txt.begins_with("UI_"):
			return ""
	return txt


func _resolve_cue_edge(quad_id: String, world_pos: Vector3) -> String:
	if world_pos.length_squared() > 0.04:
		if absf(world_pos.x) >= absf(world_pos.z) and absf(world_pos.x) > 0.42:
			return "left" if world_pos.x < 0.0 else "right"
		if absf(world_pos.z) > 0.42:
			return "top" if world_pos.z < 0.0 else "bottom"
	if QUADRANT_EDGES.has(quad_id):
		return String(QUADRANT_EDGES[quad_id])
	return "bottom"


func _spawn_caption_bubble(payload: Dictionary) -> void:
	if _caption_anchor == null:
		return
	var quad_id: String = String(payload.get("quad_id", "QUAD_DESK"))
	var caption: String = String(payload.get("caption", ""))
	var loc_key: String = String(QUADRANT_LOC_KEYS.get(quad_id, "hud.quad_desk"))
	var quad_name: String = _tr(loc_key, String(DEFAULT_STRINGS.get(loc_key, "书桌")))
	var dir_glyph: String = String(QUADRANT_DIRECTION_GLYPHS.get(quad_id, "·"))

	var bubble := PanelContainer.new()
	bubble.size_flags_horizontal = Control.SIZE_SHRINK_END
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_theme_stylebox_override("panel", _make_paper_strip_style(COL_BRASS_LINE, 10, 4))

	var grain: TextureRect = null
	if _paper_tile_tex != null:
		grain = TextureRect.new()
		grain.texture = _paper_tile_tex
		grain.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		grain.stretch_mode = TextureRect.STRETCH_TILE
		grain.modulate = Color(1.0, 1.0, 1.0, 0.05)
		grain.visible = not _high_contrast
		grain.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bubble.add_child(grain)

	var lbl := Label.new()
	var prefix: String = ("%s %s · " % [dir_glyph, quad_name]) if quad_id != _active_quadrant else "♪ "
	lbl.text = prefix + caption
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var phase_ink: Color = COL_DEEP_INK if _high_contrast else ArtPaletteTokens.color(_current_phase, "ink", COL_DEEP_INK)
	if ArtPaletteTokens.contrast_ratio(phase_ink, COL_COTTON_PAPER) < 7.0:
		phase_ink = COL_DEEP_INK
	_apply_label_font(lbl, 12, phase_ink)
	bubble.add_child(lbl)

	_caption_anchor.add_child(bubble)

	var record: Dictionary = {
		"caption": caption,
		"panel": bubble,
		"label": lbl,
		"grain": grain,
		"tween": null,
	}
	_active_captions.append(record)
	_layout_responsive_elements()
	_refresh_caption_lifetime(record)


func _refresh_caption_lifetime(record: Dictionary) -> void:
	var old_tw: Variant = record.get("tween", null)
	if old_tw is Tween and (old_tw as Tween).is_valid():
		(old_tw as Tween).kill()

	var panel_var: Variant = record.get("panel", null)
	if not (panel_var is PanelContainer) or not is_instance_valid(panel_var):
		return
	var bubble: PanelContainer = panel_var as PanelContainer

	if not is_inside_tree():
		bubble.modulate.a = 1.0
		return

	var hold_sec: float = 2.6
	var tw: Tween = create_tween()
	record["tween"] = tw
	if _reduced_motion:
		bubble.modulate.a = 1.0
		tw.tween_interval(hold_sec)
		tw.tween_callback(func() -> void:
			_retire_caption_record(record)
		)
	else:
		if bubble.modulate.a < 0.95:
			bubble.modulate.a = 0.0
			tw.tween_property(bubble, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_interval(hold_sec)
		tw.tween_property(bubble, "modulate:a", 0.0, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			_retire_caption_record(record)
		)


func _retire_caption_record(record: Dictionary) -> void:
	var idx: int = _active_captions.find(record)
	if idx >= 0:
		_active_captions.remove_at(idx)
	var panel_var: Variant = record.get("panel", null)
	if panel_var is Node and is_instance_valid(panel_var):
		(panel_var as Node).queue_free()
	if not _caption_queue.is_empty() and _active_captions.size() < MAX_VISIBLE_CAPTIONS:
		var next_payload: Dictionary = _caption_queue.pop_front()
		_spawn_caption_bubble(next_payload)
	else:
		_layout_responsive_elements()


# ============================================================================
# 按钮交互与 EventBus 跨层桥接（_exit_tree 100% 断开防泄漏）
# ============================================================================

func _has_active_input_router() -> bool:
	if not is_inside_tree() or get_tree() == null or get_tree().root == null:
		return false
	var router: Node = get_tree().root.find_child("InputRouter", true, false)
	if router == null:
		return false
	var native_on: Variant = router.get("enable_native_input")
	if native_on is bool and not bool(native_on):
		return false
	return true


func _on_journal_pressed() -> void:
	journal_requested.emit()


func _on_hint_pressed() -> void:
	_hint_tier_cursor = (_hint_tier_cursor % 3) + 1
	var has_direct_listener: bool = not get_signal_connection_list("hint_requested").is_empty()
	hint_requested.emit(_hint_tier_cursor)
	if not has_direct_listener:
		var bus: Node = _get_event_bus()
		if bus != null and bus.has_signal("hint_requested"):
			bus.emit_signal("hint_requested", _hint_tier_cursor)


func _on_mute_pressed() -> void:
	_muted = not _muted
	var audio_dir: Node = _get_audio_director()
	if audio_dir != null and audio_dir.has_method("set_muted"):
		audio_dir.call("set_muted", _muted)
	var ledger: Node = _get_soul_ledger()
	if ledger != null and ledger.has_method("set_setting"):
		var in_replay: bool = bool(ledger.call("is_replay_mode")) if ledger.has_method("is_replay_mode") else false
		if not in_replay:
			ledger.call("set_setting", "muted", _muted)
	_refresh_toolbar_texts_and_styles()
	mute_toggled.emit(_muted)


func _on_settings_pressed() -> void:
	settings_requested.emit()


func _on_quadrant_button_pressed(quad_id: String) -> void:
	if not (quad_id in QUADRANTS):
		return
	_active_quadrant = quad_id
	_refresh_quadrant_bar_styles()
	quadrant_selected.emit(quad_id)
	_emit_quadrant_to_bus(quad_id)


func _emit_quadrant_to_bus(quad_id: String) -> void:
	var bus: Node = _get_event_bus()
	if bus != null and bus.has_signal("quadrant_changed"):
		_emitting_quadrant = true
		bus.emit_signal("quadrant_changed", quad_id, _reduced_motion)
		_emitting_quadrant = false


func _sync_initial_state_from_autoloads() -> void:
	var audio_dir: Node = _get_audio_director()
	if audio_dir != null and audio_dir.has_method("is_muted"):
		_muted = bool(audio_dir.call("is_muted"))

	var ledger: Node = _get_soul_ledger()
	if ledger != null:
		if ledger.has_method("is_replay_mode") and bool(ledger.call("is_replay_mode")):
			_replay_active = true
			if _replay_badge != null:
				_replay_badge.visible = true
		var settings_obj: Variant = ledger.get("settings")
		if settings_obj != null and settings_obj is Object and (settings_obj as Object).has_method("get_all"):
			var all_settings: Variant = (settings_obj as Object).call("get_all")
			if all_settings is Dictionary:
				apply_settings(all_settings as Dictionary)


func _connect_event_bus() -> void:
	var bus: Node = _get_event_bus()
	if bus == null:
		return
	if bus.has_signal("node_loaded") and not bus.is_connected("node_loaded", _on_bus_node_loaded):
		bus.connect("node_loaded", _on_bus_node_loaded)
	if bus.has_signal("quadrant_changed") and not bus.is_connected("quadrant_changed", _on_bus_quadrant_changed):
		bus.connect("quadrant_changed", _on_bus_quadrant_changed)
	if bus.has_signal("settings_changed") and not bus.is_connected("settings_changed", _on_bus_settings_changed):
		bus.connect("settings_changed", _on_bus_settings_changed)
	if bus.has_signal("light_phase_changed") and not bus.is_connected("light_phase_changed", _on_bus_light_phase_changed):
		bus.connect("light_phase_changed", _on_bus_light_phase_changed)
	if bus.has_signal("visual_audio_cue") and not bus.is_connected("visual_audio_cue", _on_bus_visual_audio_cue):
		bus.connect("visual_audio_cue", _on_bus_visual_audio_cue)


func _disconnect_event_bus() -> void:
	var bus: Node = _get_event_bus()
	if bus == null:
		return
	if bus.has_signal("node_loaded") and bus.is_connected("node_loaded", _on_bus_node_loaded):
		bus.disconnect("node_loaded", _on_bus_node_loaded)
	if bus.has_signal("quadrant_changed") and bus.is_connected("quadrant_changed", _on_bus_quadrant_changed):
		bus.disconnect("quadrant_changed", _on_bus_quadrant_changed)
	if bus.has_signal("settings_changed") and bus.is_connected("settings_changed", _on_bus_settings_changed):
		bus.disconnect("settings_changed", _on_bus_settings_changed)
	if bus.has_signal("light_phase_changed") and bus.is_connected("light_phase_changed", _on_bus_light_phase_changed):
		bus.disconnect("light_phase_changed", _on_bus_light_phase_changed)
	if bus.has_signal("visual_audio_cue") and bus.is_connected("visual_audio_cue", _on_bus_visual_audio_cue):
		bus.disconnect("visual_audio_cue", _on_bus_visual_audio_cue)


func _on_bus_node_loaded(node_id: String, day: int) -> void:
	_current_node_id = node_id
	_hint_tier_cursor = 0
	clear_hint()

	var ledger: Node = _get_soul_ledger()
	if ledger != null and ledger.has_method("is_replay_mode"):
		set_replay_badge(bool(ledger.call("is_replay_mode")))

	var subtitle: String = _resolve_node_subtitle(node_id)
	var level_meta: Dictionary = _resolve_level_meta(node_id)
	if not level_meta.is_empty():
		var phase_str: String = String(level_meta.get("light_phase", ""))
		if phase_str in ArtPaletteTokens.PHASES:
			_current_phase = phase_str
	set_day(day, subtitle)


func _on_bus_quadrant_changed(quad_id: String, _instant: bool) -> void:
	if _emitting_quadrant:
		return
	if quad_id in QUADRANTS:
		_active_quadrant = quad_id
		_refresh_quadrant_bar_styles()


func _on_bus_settings_changed(settings: Dictionary) -> void:
	apply_settings(settings)


func _on_bus_light_phase_changed(phase: String, _duration: float) -> void:
	if phase in ArtPaletteTokens.PHASES:
		_current_phase = phase
	else:
		_current_phase = "night"
	set_day(_current_day, _current_title)
	_refresh_all_visuals()


func _on_bus_visual_audio_cue(cue_id: String, caption_text: String, quad_id: String, world_pos: Vector3) -> void:
	push_visual_audio_cue(cue_id, caption_text, quad_id, world_pos)


func _resolve_level_meta(node_id: String) -> Dictionary:
	if node_id.is_empty():
		return {}
	var ledger: Node = _get_soul_ledger()
	if ledger != null:
		var cfg: Variant = ledger.get("config")
		if cfg != null and cfg is Object and (cfg as Object).has_method("get_level"):
			var found: Variant = (cfg as Object).call("get_level", node_id)
			if found is Dictionary and not (found as Dictionary).is_empty():
				return found as Dictionary
	var local: Variant = _levels_meta.get(node_id, {})
	if local is Dictionary:
		return local as Dictionary
	return {}


func _resolve_node_subtitle(node_id: String) -> String:
	var lvl: Dictionary = _resolve_level_meta(node_id)
	if lvl.is_empty():
		return _current_title
	var lvl_title: String = String(lvl.get("title", "")).strip_edges()
	var act_idx: int = int(lvl.get("act", -1))
	var act_prefix: String = ""
	if _chapters_meta.has(act_idx):
		var chap: Dictionary = _chapters_meta[act_idx]
		var chap_title: String = String(chap.get("title", "")).strip_edges()
		if chap_title.contains("·"):
			act_prefix = chap_title.split("·")[0].strip_edges()
		else:
			act_prefix = chap_title
	if not act_prefix.is_empty() and not lvl_title.is_empty():
		return "%s · %s" % [act_prefix, lvl_title]
	if not lvl_title.is_empty():
		return lvl_title
	return act_prefix


func _resolve_level_hint(node_id: String, tier: int) -> String:
	var lvl: Dictionary = _resolve_level_meta(node_id)
	var hints_var: Variant = lvl.get("hints", [])
	if hints_var is Array:
		var arr: Array = hints_var as Array
		var idx: int = clampi(tier - 1, 0, maxi(arr.size() - 1, 0))
		if idx < arr.size() and arr[idx] is String:
			return String(arr[idx]).strip_edges()
	return ""


func _find_autoload(node_name: String) -> Node:
	if is_inside_tree():
		return get_node_or_null("/root/" + node_name)
	if get_parent() != null:
		var loop: MainLoop = Engine.get_main_loop()
		if loop is SceneTree and (loop as SceneTree).root != null:
			return (loop as SceneTree).root.get_node_or_null(node_name)
	return null


func _get_event_bus() -> Node:
	return _find_autoload("EventBus")


func _get_soul_ledger() -> Node:
	var node: Node = _find_autoload("SoulLedger")
	if node != null:
		return node
	return _find_autoload("SoulJournal")


func _get_audio_director() -> Node:
	var node: Node = _find_autoload("AudioDirector")
	if node != null:
		return node
	return _find_autoload("Sfx")


func _kill_hint_tween() -> void:
	if _hint_tween != null and _hint_tween.is_valid():
		_hint_tween.kill()
	_hint_tween = null


func _kill_all_tweens() -> void:
	_kill_hint_tween()
	for item: Dictionary in _active_captions:
		var tw: Variant = item.get("tween", null)
		if tw is Tween and (tw as Tween).is_valid():
			(tw as Tween).kill()
	if _edge_glow != null:
		_edge_glow.clear_all()
