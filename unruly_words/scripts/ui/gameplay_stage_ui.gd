class_name GameplayStageUI
extends CanvasLayer
## 《字不听话》游玩舞台叙事与触感交互层（layer = 12）。
## 极简手作绘本美学（Florence × Unpacking × Assemble with Care × Gris）：
## 零盒状表单外框，顶部采用柔雾渐变衬托温润墨字，底部以轻盈棉纸签与无框墨字浮于桌沿，
## 中央 65% 书桌区域完全穿透（MOUSE_FILTER_IGNORE），所有文本满足高对比清晰可读。

signal insert_chip_toggled(text: String)
signal inspect_evidence_requested()
signal route_keep_requested()
signal commit_enter_requested()
signal undo_requested()
signal reset_requested()
signal marquee_mode_toggled(active: bool)
signal ritual_hold_changed(ritual_id: String, holding: bool)
signal ritual_tap_advance(ritual_id: String)
signal advance_next_requested()
signal open_journal_requested()
signal back_to_title_requested()

const FONT_PATH := "res://assets/fonts/PaperDesk.ttf"
const EDITORIAL_THEME_PATH := "res://scripts/ui/editorial_theme.gd"

# 手工棉纸与深墨色板（正文对比度 >= 10:1）
const COL_COTTON_PAPER := Color("F7F1E5")       # 15.10:1 on #141D28
const COL_PAPER_SOFT := Color("F3EBDC")
const COL_PAPER_HOVER := Color("ECE2CE")
const COL_PAPER_PRESSED := Color("E2D4BA")
const COL_INK_DEEP := Color("231E1A")           # 14.50:1 on #F7F1E5
const COL_INK_WALNUT := Color("3D2B1F")         # 11.90:1 on #F7F1E5
const COL_INK_WASH := Color("141D28")           # 顶部/底部柔雾底墨
const COL_BRASS := Color("C49A58")
const COL_BRASS_DARK := Color("7A5E34")
const COL_SECOND_PEN_GOLD := Color("E6B86A")    # 10.10:1 on #141D28
const COL_VERMILION := Color("B33727")
const COL_VERMILION_HOVER := Color("C94332")
const COL_VERMILION_PRESSED := Color("942B1E")
const COL_VERMILION_HC := Color("8E2216")
const COL_STRUCK_MIST := Color("B8AE9E")
const COL_CREAM_WHISPER := Color("EBE3D4")      # 13.60:1 on #141D28

const HC_PAPER := Color("FFFDF8")
const HC_INK := Color("14110F")
const HC_INK_BG := Color("0D131A")
const HC_GOLD := Color("F5C96B")

const RITUAL_GENTLE_CATCH_TEXT := "慢慢来，随时可以接着做"
const RITUAL_QUIET_STAY_TEXT := "静静待几秒也可以自然推进"


class _SoftVignetteBand extends Control:
	## 顶部/底部无边框柔雾托底：将温润深墨羽化融入 3D 桌面，彻底消除盒状矩形边界。
	var fade_from_top: bool = true
	var tint_color: Color = Color("141D28")
	var peak_alpha: float = 0.72
	var solid_high_contrast: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func configure(from_top: bool, col: Color, alpha_val: float, hc_solid: bool) -> void:
		fade_from_top = from_top
		tint_color = col
		peak_alpha = clampf(alpha_val, 0.0, 0.96)
		solid_high_contrast = hc_solid
		queue_redraw()

	func _draw() -> void:
		var sz: Vector2 = size
		if sz.x <= 2.0 or sz.y <= 2.0:
			return
		var steps: int = 14
		var slice_h: float = sz.y / float(steps)
		for i in range(steps):
			var t: float = float(i) / float(steps - 1)
			var weight: float = (1.0 - t) if fade_from_top else t
			var eased: float = pow(weight, 1.35)
			var a: float = (peak_alpha * (0.94 if weight > 0.25 else eased)) if solid_high_contrast else (peak_alpha * eased)
			var c := Color(tint_color.r, tint_color.g, tint_color.b, a)
			draw_rect(Rect2(0.0, float(i) * slice_h, sz.x, slice_h + 1.0), c, true)


# 资源缓存（在 _exit_tree 中清空）
var _paper_font: Font = null
var _editorial_theme_script: Script = null
var _ui_built: bool = false
var _viewport_connected: bool = false

# 偏好设置
var _font_scale: float = 1.0
var _high_contrast: bool = false
var _reduced_motion: bool = false
var _tap_replace_drag: bool = false
var _do_not_prompt_reconcile: bool = false

# 当前这一页的上下文
var _node_id: String = ""
var _node_type: String = "MAIN_PUZZLE"
var _act: int = 0
var _chapter_title: String = ""
var _day: int = 1
var _time_text: String = ""
var _node_title: String = ""
var _life_context: String = ""
var _prop_clues: String = ""
var _verbs: Array = []
var _obstacles: Array = []
var _insert_pool: Array = []
var _supports_route_keep: bool = true
var _route_keep_echo: String = ""
var _progress_index: int = 1
var _progress_total: int = 22

# 草稿与交互态
var _active_insert_text: String = ""
var _marquee_active: bool = false
var _can_commit: bool = false
var _can_undo: bool = false
var _evidence_pinned: bool = false
var _last_snapshot: Dictionary = {}

# 触感仪式态
var _active_ritual_id: String = ""
var _active_ritual_label: String = ""
var _active_ritual_desc: String = ""
var _ritual_progress: float = 0.0
var _ritual_holding: bool = false
var _ritual_status_override: String = ""

# 根节点与柔雾层
var _stage_root: Control = null
var _top_mist_band: _SoftVignetteBand = null
var _bottom_mist_band: _SoftVignetteBand = null

# 1. 顶部浮动叙事与实时草稿（无方框外缘）
var _context_box: VBoxContainer = null
var _context_eyebrow_label: Label = null
var _context_life_label: Label = null
var _context_draft_rtl: RichTextLabel = null
var _context_cue_label: Label = null

# 2. 第二支笔暖金轻语（左缘一笔暖金细线，无盒框）
var _second_pen_banner: PanelContainer = null
var _second_pen_header_label: Label = null
var _second_pen_body_rtl: RichTextLabel = null
var _second_pen_note_label: Label = null

# 3. 轻声提示（浮字，无重边框）
var _feedback_toast: PanelContainer = null
var _feedback_toast_label: Label = null

# 4. 非阻塞桌边棉纸签（照见细节）
var _evidence_card: PanelContainer = null
var _evidence_title_label: Label = null
var _evidence_body_label: Label = null
var _evidence_close_btn: Button = null

# 5. 片刻触感仪式纸页
var _ritual_panel: PanelContainer = null
var _ritual_eyebrow_label: Label = null
var _ritual_title_label: Label = null
var _ritual_desc_label: Label = null
var _ritual_progress_bar: ProgressBar = null
var _ritual_percent_label: Label = null
var _ritual_action_btn: Button = null
var _ritual_whisper_label: Label = null
var _ritual_quiet_label: Label = null

# 6. 底部浮动纸签与无框墨字控件（无大黑底框）
var _action_dock: HBoxContainer = null
var _evidence_btn: Button = null
var _insert_chips_box: HBoxContainer = null
var _insert_chip_buttons: Dictionary = {}
var _marquee_btn: Button = null
var _undo_btn: Button = null
var _reset_btn: Button = null
var _route_keep_btn: Button = null
var _commit_btn: Button = null

# 7. 左下轻语返回标题
var _title_back_btn: Button = null

# 8. 落笔回甘手账纸页
var _aftermath_backdrop: ColorRect = null
var _aftermath_card: PanelContainer = null
var _aftermath_header_label: Label = null
var _aftermath_divider_top: ColorRect = null
var _aftermath_struck_rtl: RichTextLabel = null
var _aftermath_kept_label: Label = null
var _aftermath_divider_mid: ColorRect = null
var _aftermath_echo_label: Label = null
var _aftermath_prop_label: Label = null
var _aftermath_journal_btn: Button = null
var _aftermath_next_btn: Button = null
var _aftermath_title_btn: Button = null

# 动效 Tween（安全回收）
var _commit_pulse_tween: Tween = null
var _toast_tween: Tween = null
var _evidence_tween: Tween = null
var _ritual_bar_tween: Tween = null
var _second_pen_tween: Tween = null
var _aftermath_tween: Tween = null


func _init() -> void:
	layer = 12


func _ready() -> void:
	layer = 12
	_ensure_built()
	_connect_viewport_resize()
	_refresh_all_styles()
	_layout_all()


func _exit_tree() -> void:
	_kill_all_tweens()
	_disconnect_viewport_resize()
	_insert_chip_buttons.clear()
	_paper_font = null
	_editorial_theme_script = null


# ============================================================================
# 公共方法
# ============================================================================

func set_stage_visible(v: bool) -> void:
	visible = v
	if _stage_root != null:
		_stage_root.visible = v
	if not v:
		_stop_commit_pulse()
		if _ritual_holding and not _active_ritual_id.is_empty():
			_ritual_holding = false
			ritual_hold_changed.emit(_active_ritual_id, false)


func apply_settings(settings: Dictionary) -> void:
	_ensure_built()
	if settings.has("font_scale"):
		_font_scale = clampf(float(settings.get("font_scale", 1.0)), 0.9, 1.5)
	if settings.has("high_contrast"):
		_high_contrast = bool(settings.get("high_contrast", false))
	if settings.has("reduced_motion"):
		_reduced_motion = bool(settings.get("reduced_motion", false))
	if settings.has("tap_replace_drag"):
		_tap_replace_drag = bool(settings.get("tap_replace_drag", false))
	if settings.has("do_not_prompt_reconcile"):
		_do_not_prompt_reconcile = bool(settings.get("do_not_prompt_reconcile", false))

	if _reduced_motion:
		_stop_commit_pulse()
	_rebuild_insert_chips()
	_update_marquee_visibility()
	_update_ritual_button_copy()
	_update_control_cue_text()
	_refresh_all_styles()
	_update_commit_button_state()
	_layout_all()


func load_node_context(ctx: Dictionary) -> void:
	_ensure_built()
	_node_id = String(ctx.get("node_id", "")).strip_edges()
	_node_type = String(ctx.get("node_type", "MAIN_PUZZLE")).strip_edges().to_upper()
	if _node_type.is_empty():
		_node_type = "MAIN_PUZZLE"
	_act = int(ctx.get("act", 0))
	_chapter_title = String(ctx.get("chapter_title", "")).strip_edges()
	_day = maxi(1, int(ctx.get("day", 1)))
	_time_text = String(ctx.get("time", "")).strip_edges()
	_node_title = String(ctx.get("title", "")).strip_edges()
	_life_context = String(ctx.get("life_context", "")).strip_edges()
	_prop_clues = String(ctx.get("prop_clues", "")).strip_edges()

	var raw_verbs: Variant = ctx.get("verbs", [])
	_verbs = raw_verbs.duplicate(true) if raw_verbs is Array else []
	var raw_obstacles: Variant = ctx.get("obstacles", [])
	_obstacles = raw_obstacles.duplicate(true) if raw_obstacles is Array else []
	var raw_pool: Variant = ctx.get("insert_pool", [])
	_insert_pool = raw_pool.duplicate(true) if raw_pool is Array else []

	_supports_route_keep = bool(ctx.get("supports_route_keep", true))
	_route_keep_echo = String(ctx.get("route_keep_echo", "")).strip_edges()
	_progress_index = maxi(1, int(ctx.get("progress_index", 1)))
	_progress_total = maxi(_progress_index, int(ctx.get("progress_total", 22)))

	_active_insert_text = ""
	_marquee_active = false
	_can_commit = false
	_can_undo = false
	_evidence_pinned = false
	_last_snapshot = {}

	hide_aftermath_card()
	hide_second_pen_banner()
	_hide_evidence_card_internal()
	_hide_feedback_toast_internal()

	_refresh_context_header()
	_context_life_label.text = _life_context if not _life_context.is_empty() else _fallback_life_context()
	_context_life_label.visible = not _context_life_label.text.is_empty()

	var initial_draft: String = String(ctx.get("draft_text", ctx.get("built_text", ""))).strip_edges()
	if not initial_draft.is_empty():
		_render_draft_bbcode(initial_draft, [], [], "")
	elif ctx.has("tokens") and ctx.get("tokens") is Array:
		var tok_arr: Array = ctx.get("tokens") as Array
		var joined: String = ""
		for t: Variant in tok_arr:
			joined += String(t)
		_render_draft_bbcode(joined, [], [], "")
	else:
		_render_draft_bbcode("", [], [], "")

	_update_control_cue_text()

	var is_interlude: bool = (_node_type == "INTERLUDE")
	if _evidence_btn != null:
		_evidence_btn.visible = not is_interlude
		_evidence_btn.set_pressed_no_signal(false)
		_evidence_btn.tooltip_text = _prop_clues if not _prop_clues.is_empty() else "看看桌边的日常细节"
	_rebuild_insert_chips()
	_update_marquee_visibility()
	if _marquee_btn != null:
		_marquee_btn.set_pressed_no_signal(false)
	if _undo_btn != null:
		_undo_btn.disabled = true
		_undo_btn.visible = not is_interlude
	if _reset_btn != null:
		_reset_btn.visible = not is_interlude
	if _route_keep_btn != null:
		_route_keep_btn.visible = _supports_route_keep and (not is_interlude)
	if _commit_btn != null:
		_commit_btn.visible = not is_interlude

	_update_commit_button_state()

	var ritual_id: String = String(ctx.get("ritual_id", "")).strip_edges()
	var ritual_label: String = String(ctx.get("ritual_label", "")).strip_edges()
	var ritual_desc: String = String(ctx.get("ritual_desc", "")).strip_edges()
	if is_interlude:
		var eff_rid: String = ritual_id if not ritual_id.is_empty() else "ritual_window_wipe"
		var eff_label: String = ritual_label if not ritual_label.is_empty() else (_node_title if not _node_title.is_empty() else "片刻呼吸")
		var eff_desc: String = ritual_desc if not ritual_desc.is_empty() else (_prop_clues if not _prop_clues.is_empty() else "按住停一会儿，听听此刻的光线与雨声。")
		show_ritual_card(eff_rid, eff_label, eff_desc, 0.0)
	elif not ritual_id.is_empty():
		show_ritual_card(ritual_id, ritual_label, ritual_desc, 0.0)
	else:
		hide_ritual_card()

	_refresh_all_styles()
	_layout_all()


func update_draft_state(snapshot: Dictionary) -> void:
	_ensure_built()
	_last_snapshot = snapshot.duplicate(true)

	var built_text: String = String(snapshot.get("built_text", snapshot.get("current_text", ""))).strip_edges()
	var ins_text: String = String(snapshot.get("insert_text", "")).strip_edges()
	_active_insert_text = ins_text

	var kept_segments: Array[String] = []
	var struck_segments: Array[String] = []
	var board_tokens_v: Variant = snapshot.get("board_tokens", null)
	if board_tokens_v is Array and not (board_tokens_v as Array).is_empty():
		for item: Variant in (board_tokens_v as Array):
			if item is Dictionary:
				var d: Dictionary = item as Dictionary
				var seg: String = String(d.get("active_text", d.get("text", "")))
				var is_struck: bool = bool(d.get("struck", d.get("is_struck", false))) or String(d.get("state", "")).to_upper() == "STRUCK"
				if is_struck:
					struck_segments.append(seg)
				else:
					kept_segments.append(seg)
	else:
		var ks_v: Variant = snapshot.get("kept_segments", null)
		var ss_v: Variant = snapshot.get("struck_segments", null)
		if ks_v is Array:
			for s: Variant in (ks_v as Array):
				kept_segments.append(String(s))
		if ss_v is Array:
			for s: Variant in (ss_v as Array):
				struck_segments.append(String(s))
		if kept_segments.is_empty() and struck_segments.is_empty():
			var toks_v: Variant = snapshot.get("tokens", null)
			var keep_idx_v: Variant = snapshot.get("keep_indices", null)
			if toks_v is Array and keep_idx_v is Array:
				var toks: Array = toks_v as Array
				var keep_set: Dictionary = {}
				for idx_v: Variant in (keep_idx_v as Array):
					keep_set[int(idx_v)] = true
				for i in range(toks.size()):
					var t_str: String = String(toks[i])
					if keep_set.has(i):
						kept_segments.append(t_str)
					else:
						struck_segments.append(t_str)

	_render_draft_bbcode(built_text, kept_segments, struck_segments, ins_text)

	if snapshot.has("can_undo"):
		_can_undo = bool(snapshot.get("can_undo", false))
	else:
		_can_undo = int(snapshot.get("undo_depth", 0)) > 0
	if _undo_btn != null:
		_undo_btn.disabled = not _can_undo

	if snapshot.has("marquee_active"):
		_marquee_active = bool(snapshot.get("marquee_active", false))
		if _marquee_btn != null:
			_marquee_btn.set_pressed_no_signal(_marquee_active)
			_style_paper_tag(_marquee_btn, _marquee_active, false)

	if snapshot.has("can_commit"):
		_can_commit = bool(snapshot.get("can_commit", false))
	else:
		var edited: bool = (not struck_segments.is_empty()) or (not ins_text.is_empty()) or _can_undo
		_can_commit = edited or bool(snapshot.get("has_valid_path", false))

	if snapshot.has("control_hint"):
		var custom_cue: String = String(snapshot.get("control_hint", "")).strip_edges()
		if not custom_cue.is_empty() and _context_cue_label != null:
			_context_cue_label.text = custom_cue

	_refresh_insert_chip_highlights()
	_update_commit_button_state()
	_layout_all()


func show_evidence_whisper(text: String) -> void:
	_ensure_built()
	var msg: String = text.strip_edges()
	if msg.is_empty():
		msg = _prop_clues if not _prop_clues.is_empty() else "桌边的物件静静陪着你，不必急着作答。"
	_evidence_body_label.text = msg
	_evidence_card.visible = true
	_kill_tween(_evidence_tween)
	_evidence_tween = null
	if _reduced_motion or not is_inside_tree():
		_evidence_card.modulate.a = 1.0
	else:
		_evidence_card.modulate.a = 0.0
		_evidence_tween = create_tween()
		_evidence_tween.tween_property(_evidence_card, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if not _evidence_pinned:
			_evidence_tween.tween_interval(5.2)
			_evidence_tween.tween_property(_evidence_card, "modulate:a", 0.0, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			_evidence_tween.tween_callback(_hide_evidence_card_internal)
	_layout_all()
	call_deferred("_layout_all")


func show_feedback_toast(text: String, tone: String = "warm") -> void:
	_ensure_built()
	var msg: String = text.strip_edges()
	if msg.is_empty():
		return
	_feedback_toast_label.text = msg
	_apply_toast_style(tone)
	_feedback_toast.visible = true
	_kill_tween(_toast_tween)
	_toast_tween = null
	if _reduced_motion or not is_inside_tree():
		_feedback_toast.modulate.a = 1.0
		if is_inside_tree():
			_toast_tween = create_tween()
			_toast_tween.tween_interval(3.0)
			_toast_tween.tween_callback(_hide_feedback_toast_internal)
	else:
		_feedback_toast.modulate.a = 0.0
		_toast_tween = create_tween()
		_toast_tween.tween_property(_feedback_toast, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_toast_tween.tween_interval(2.8)
		_toast_tween.tween_property(_feedback_toast, "modulate:a", 0.0, 0.30).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_toast_tween.tween_callback(_hide_feedback_toast_internal)
	_layout_all()


func show_ritual_card(ritual_id: String, label: String, desc: String, progress: float = 0.0) -> void:
	_ensure_built()
	_active_ritual_id = ritual_id.strip_edges()
	_active_ritual_label = label.strip_edges()
	_active_ritual_desc = desc.strip_edges()
	_ritual_progress = clampf(progress, 0.0, 1.0)
	_ritual_holding = false
	_ritual_status_override = ""

	_ritual_title_label.text = _active_ritual_label if not _active_ritual_label.is_empty() else "片刻呼吸"
	_ritual_desc_label.text = _active_ritual_desc if not _active_ritual_desc.is_empty() else "按住停一会儿，让手里的节奏慢下来。"
	_ritual_whisper_label.text = ""
	_ritual_whisper_label.visible = false
	_ritual_quiet_label.text = RITUAL_QUIET_STAY_TEXT
	_ritual_progress_bar.value = _ritual_progress * 100.0
	_ritual_percent_label.text = "%d%%" % int(round(_ritual_progress * 100.0))
	_update_ritual_button_copy()

	_ritual_panel.visible = true
	_ritual_panel.modulate.a = 1.0
	_layout_all()
	call_deferred("_layout_all")


func update_ritual_progress(ritual_id: String, progress: float, status_text: String = "") -> void:
	_ensure_built()
	if not ritual_id.strip_edges().is_empty() and _active_ritual_id.is_empty():
		_active_ritual_id = ritual_id.strip_edges()
	if not _active_ritual_id.is_empty() and not ritual_id.strip_edges().is_empty() and ritual_id != _active_ritual_id:
		return

	_ritual_progress = clampf(progress, 0.0, 1.0)
	var target_pct: float = _ritual_progress * 100.0
	_ritual_percent_label.text = "%d%%" % int(round(target_pct))

	_kill_tween(_ritual_bar_tween)
	_ritual_bar_tween = null
	if _reduced_motion or not is_inside_tree():
		_ritual_progress_bar.value = target_pct
	else:
		_ritual_bar_tween = create_tween()
		_ritual_bar_tween.tween_property(_ritual_progress_bar, "value", target_pct, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	var clean_status: String = status_text.strip_edges()
	if not clean_status.is_empty():
		_ritual_status_override = clean_status
		_ritual_whisper_label.text = clean_status
		_ritual_whisper_label.visible = true
	elif _ritual_progress >= 1.0:
		_ritual_whisper_label.text = "这一刻已经接住了。"
		_ritual_whisper_label.visible = true
		_ritual_quiet_label.text = "可以继续往前走。"
		_ritual_holding = false
	_update_ritual_button_copy()
	_layout_all()


func hide_ritual_card() -> void:
	if _ritual_holding and not _active_ritual_id.is_empty():
		_ritual_holding = false
		ritual_hold_changed.emit(_active_ritual_id, false)
	_kill_tween(_ritual_bar_tween)
	_ritual_bar_tween = null
	_active_ritual_id = ""
	if _ritual_panel != null:
		_ritual_panel.visible = false


func show_second_pen_banner(before_text: String, struck_part: String, after_text: String, signer: String) -> void:
	_ensure_built()
	var clean_signer: String = signer.strip_edges()
	_second_pen_header_label.text = ("第二支笔 · %s" % clean_signer) if not clean_signer.is_empty() else "第二支笔"
	_second_pen_body_rtl.text = _compose_second_pen_bbcode(before_text.strip_edges(), struck_part.strip_edges(), after_text.strip_edges())
	_second_pen_note_label.text = "桌面自己落下了一笔，你不用先急着解释。"

	_second_pen_banner.visible = true
	_kill_tween(_second_pen_tween)
	_second_pen_tween = null
	if _reduced_motion or not is_inside_tree():
		_second_pen_banner.modulate.a = 1.0
	else:
		_second_pen_banner.modulate.a = 0.0
		_second_pen_tween = create_tween()
		_second_pen_tween.tween_property(_second_pen_banner, "modulate:a", 1.0, 0.34).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_layout_all()
	call_deferred("_layout_all")


func hide_second_pen_banner() -> void:
	_kill_tween(_second_pen_tween)
	_second_pen_tween = null
	if _second_pen_banner != null:
		_second_pen_banner.visible = false


func show_aftermath_card(payload: Dictionary) -> void:
	_ensure_built()
	_stop_commit_pulse()
	_hide_feedback_toast_internal()
	_hide_evidence_card_internal()

	var is_route_keep: bool = (
		bool(payload.get("is_route_keep", false))
		or String(payload.get("mode", "")).to_upper() == "ROUTE_KEEP"
		or String(payload.get("state_type", "")).to_upper() == "ROUTE_KEEP"
		or String(payload.get("delivery", "")).to_lower() == "kept"
	)

	var custom_header: String = String(payload.get("header", "")).strip_edges()
	if not custom_header.is_empty():
		_aftermath_header_label.text = custom_header
	else:
		_aftermath_header_label.text = "原样留在了桌上" if is_route_keep else "这一页，已收进手账"

	var struck_text: String = String(payload.get("struck_text", "")).strip_edges()
	if struck_text.is_empty() and payload.has("struck_segments") and payload.get("struck_segments") is Array:
		var s_parts: Array[String] = []
		for item: Variant in (payload.get("struck_segments") as Array):
			var txt: String = String(item).strip_edges()
			if not txt.is_empty():
				s_parts.append(txt)
		struck_text = " / ".join(s_parts)

	var kept_text: String = String(payload.get("kept_text", payload.get("built_text", payload.get("current_text", "")))).strip_edges()
	if kept_text.is_empty() and payload.has("kept_segments") and payload.get("kept_segments") is Array:
		var k_parts: Array[String] = []
		for item: Variant in (payload.get("kept_segments") as Array):
			k_parts.append(String(item))
		kept_text = "".join(k_parts).strip_edges()

	var struck_hex: String = _color_hex(HC_INK if _high_contrast else COL_INK_WALNUT)
	if is_route_keep and struck_text.is_empty():
		_aftermath_struck_rtl.text = "[color=#%s]划去：无（原样留白，未作删改）[/color]" % struck_hex
	elif not struck_text.is_empty():
		_aftermath_struck_rtl.text = "[color=#%s]划去：[s]%s[/s][/color]" % [struck_hex, _escape_bbcode(struck_text)]
	else:
		_aftermath_struck_rtl.text = "[color=#%s]划去：已轻轻收起[/color]" % struck_hex

	_aftermath_kept_label.text = "留下：%s" % (kept_text if not kept_text.is_empty() else "这一刻的安静")

	var echo_text: String = String(payload.get("echo_text", payload.get("echo", ""))).strip_edges()
	if echo_text.is_empty() and is_route_keep and not _route_keep_echo.is_empty():
		echo_text = _route_keep_echo
	if echo_text.is_empty():
		echo_text = "不急着给这句话定论，桌灯还亮着。"
	_aftermath_echo_label.text = echo_text

	var prop_notice: String = String(
		payload.get("prop_notice", payload.get("prop_update", payload.get("bound_prop_notice", "")))
	).strip_edges()
	_aftermath_prop_label.visible = not prop_notice.is_empty()
	if not prop_notice.is_empty():
		_aftermath_prop_label.text = "· %s" % prop_notice

	var is_final: bool = (
		bool(payload.get("is_final_node", false))
		or bool(payload.get("is_finale", false))
		or String(payload.get("node_id", _node_id)) == "LVL_18"
		or (_progress_total > 0 and _progress_index >= _progress_total)
	)
	var custom_next: String = String(payload.get("next_label", "")).strip_edges()
	if not custom_next.is_empty():
		_aftermath_next_btn.text = custom_next
	else:
		_aftermath_next_btn.text = "走向终幕回响 →" if is_final else "进入下一天 →"

	_aftermath_backdrop.visible = true
	_aftermath_card.visible = true
	_kill_tween(_aftermath_tween)
	_aftermath_tween = null
	if _reduced_motion or not is_inside_tree():
		_aftermath_backdrop.modulate.a = 1.0
		_aftermath_card.modulate.a = 1.0
	else:
		_aftermath_backdrop.modulate.a = 0.0
		_aftermath_card.modulate.a = 0.0
		_aftermath_tween = create_tween().set_parallel(true)
		_aftermath_tween.tween_property(_aftermath_backdrop, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_aftermath_tween.tween_property(_aftermath_card, "modulate:a", 1.0, 0.30).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_layout_all()
	call_deferred("_layout_all")


func hide_aftermath_card() -> void:
	_kill_tween(_aftermath_tween)
	_aftermath_tween = null
	if _aftermath_backdrop != null:
		_aftermath_backdrop.visible = false
	if _aftermath_card != null:
		_aftermath_card.visible = false


# ============================================================================
# 构建极简手作界面树（中央 65% 完全穿透）
# ============================================================================

func _ensure_built() -> void:
	if _ui_built:
		return
	_ui_built = true
	_load_optional_assets()
	_build_tree()
	_refresh_all_styles()
	_layout_all()


func _load_optional_assets() -> void:
	if ResourceLoader.exists(EDITORIAL_THEME_PATH):
		var res: Resource = load(EDITORIAL_THEME_PATH)
		if res is Script:
			_editorial_theme_script = res as Script
	if _editorial_theme_script != null and _editorial_theme_script.has_method("get_editorial_font"):
		var f: Variant = _editorial_theme_script.call("get_editorial_font")
		if f is Font:
			_paper_font = f as Font
	if _paper_font == null and ResourceLoader.exists(FONT_PATH):
		var loaded: Resource = load(FONT_PATH)
		if loaded is Font:
			_paper_font = loaded as Font


func _build_tree() -> void:
	_stage_root = Control.new()
	_stage_root.name = "GameplayStageRoot"
	_stage_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage_root)

	# 顶部与底部无边框柔雾托底（隐入桌面，确保浅色光相下浮字依旧清澈可读）
	_top_mist_band = _SoftVignetteBand.new()
	_top_mist_band.name = "TopMistVignette"
	_stage_root.add_child(_top_mist_band)

	_bottom_mist_band = _SoftVignetteBand.new()
	_bottom_mist_band.name = "BottomMistVignette"
	_stage_root.add_child(_bottom_mist_band)

	_build_top_narrative_whisper()
	_build_second_pen_banner()
	_build_feedback_toast()
	_build_evidence_slip()
	_build_ritual_sheet()
	_build_bottom_floating_controls()
	_build_corner_back_link()
	_build_aftermath_page()


func _build_top_narrative_whisper() -> void:
	_context_box = VBoxContainer.new()
	_context_box.name = "TopNarrativeWhisper"
	_context_box.add_theme_constant_override("separation", 4)
	_context_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_root.add_child(_context_box)

	_context_eyebrow_label = Label.new()
	_context_eyebrow_label.name = "PoeticDateLine"
	_context_eyebrow_label.text = "第 1 天"
	_context_eyebrow_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_context_eyebrow_label.clip_text = true
	_context_eyebrow_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_context_box.add_child(_context_eyebrow_label)

	_context_life_label = Label.new()
	_context_life_label.name = "LifeSentenceLine"
	_context_life_label.text = ""
	_context_life_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_context_life_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_context_life_label.max_lines_visible = 2
	_context_life_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_context_box.add_child(_context_life_label)

	_context_draft_rtl = RichTextLabel.new()
	_context_draft_rtl.name = "LiveDraftWhisper"
	_context_draft_rtl.bbcode_enabled = true
	_context_draft_rtl.fit_content = true
	_context_draft_rtl.scroll_active = false
	_context_draft_rtl.selection_enabled = false
	_context_draft_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_context_box.add_child(_context_draft_rtl)

	_context_cue_label = Label.new()
	_context_cue_label.name = "GentleCueLine"
	_context_cue_label.text = "按住横划词块删去苛责 · 拖回可收回 · 点落笔收进手账"
	_context_cue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_context_cue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_context_cue_label.max_lines_visible = 1
	_context_cue_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_context_box.add_child(_context_cue_label)


func _build_second_pen_banner() -> void:
	_second_pen_banner = PanelContainer.new()
	_second_pen_banner.name = "SecondPenWhisper"
	_second_pen_banner.visible = false
	_second_pen_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_root.add_child(_second_pen_banner)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_second_pen_banner.add_child(vbox)

	_second_pen_header_label = Label.new()
	_second_pen_header_label.name = "SecondPenHeader"
	_second_pen_header_label.text = "第二支笔"
	_second_pen_header_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_second_pen_header_label)

	_second_pen_body_rtl = RichTextLabel.new()
	_second_pen_body_rtl.name = "SecondPenBody"
	_second_pen_body_rtl.bbcode_enabled = true
	_second_pen_body_rtl.fit_content = true
	_second_pen_body_rtl.scroll_active = false
	_second_pen_body_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_second_pen_body_rtl)

	_second_pen_note_label = Label.new()
	_second_pen_note_label.name = "SecondPenNote"
	_second_pen_note_label.text = ""
	_second_pen_note_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_second_pen_note_label)


func _build_feedback_toast() -> void:
	_feedback_toast = PanelContainer.new()
	_feedback_toast.name = "FeedbackWhisper"
	_feedback_toast.visible = false
	_feedback_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_root.add_child(_feedback_toast)

	_feedback_toast_label = Label.new()
	_feedback_toast_label.name = "FeedbackWhisperLabel"
	_feedback_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feedback_toast.add_child(_feedback_toast_label)


func _build_evidence_slip() -> void:
	_evidence_card = PanelContainer.new()
	_evidence_card.name = "EvidencePaperSlip"
	_evidence_card.visible = false
	_evidence_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_stage_root.add_child(_evidence_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_evidence_card.add_child(vbox)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 8)
	header_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(header_row)

	_evidence_title_label = Label.new()
	_evidence_title_label.name = "EvidenceTitle"
	_evidence_title_label.text = "桌边记事"
	_evidence_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_evidence_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.add_child(_evidence_title_label)

	_evidence_close_btn = _make_button("EvidenceCloseBtn", "×", _on_evidence_close_pressed)
	_evidence_close_btn.custom_minimum_size = Vector2(22.0, 22.0)
	header_row.add_child(_evidence_close_btn)

	_evidence_body_label = Label.new()
	_evidence_body_label.name = "EvidenceBody"
	_evidence_body_label.text = ""
	_evidence_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_evidence_body_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_evidence_body_label)


func _build_ritual_sheet() -> void:
	_ritual_panel = PanelContainer.new()
	_ritual_panel.name = "TactileRitualSheet"
	_ritual_panel.visible = false
	_ritual_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_stage_root.add_child(_ritual_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 7)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ritual_panel.add_child(vbox)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(top_row)

	_ritual_eyebrow_label = Label.new()
	_ritual_eyebrow_label.name = "RitualEyebrow"
	_ritual_eyebrow_label.text = "片刻"
	_ritual_eyebrow_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(_ritual_eyebrow_label)

	_ritual_title_label = Label.new()
	_ritual_title_label.name = "RitualTitle"
	_ritual_title_label.text = "雨窗擦雾"
	_ritual_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ritual_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(_ritual_title_label)

	_ritual_percent_label = Label.new()
	_ritual_percent_label.name = "RitualPercent"
	_ritual_percent_label.text = "0%"
	_ritual_percent_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(_ritual_percent_label)

	_ritual_desc_label = Label.new()
	_ritual_desc_label.name = "RitualDesc"
	_ritual_desc_label.text = ""
	_ritual_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ritual_desc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_ritual_desc_label)

	_ritual_progress_bar = ProgressBar.new()
	_ritual_progress_bar.name = "RitualProgressLine"
	_ritual_progress_bar.min_value = 0.0
	_ritual_progress_bar.max_value = 100.0
	_ritual_progress_bar.value = 0.0
	_ritual_progress_bar.show_percentage = false
	_ritual_progress_bar.custom_minimum_size = Vector2(280.0, 5.0)
	_ritual_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_ritual_progress_bar)

	var action_row := HBoxContainer.new()
	action_row.alignment = BoxContainer.ALIGNMENT_CENTER
	action_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(action_row)

	_ritual_action_btn = Button.new()
	_ritual_action_btn.name = "RitualActionBtn"
	_ritual_action_btn.text = "按住感受这一刻"
	_ritual_action_btn.focus_mode = Control.FOCUS_ALL
	_ritual_action_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_ritual_action_btn.button_down.connect(_on_ritual_action_down)
	_ritual_action_btn.button_up.connect(_on_ritual_action_up)
	_ritual_action_btn.pressed.connect(_on_ritual_action_pressed)
	action_row.add_child(_ritual_action_btn)

	_ritual_whisper_label = Label.new()
	_ritual_whisper_label.name = "RitualGentleWhisper"
	_ritual_whisper_label.text = ""
	_ritual_whisper_label.visible = false
	_ritual_whisper_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ritual_whisper_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ritual_whisper_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_ritual_whisper_label)

	_ritual_quiet_label = Label.new()
	_ritual_quiet_label.name = "RitualQuietNote"
	_ritual_quiet_label.text = RITUAL_QUIET_STAY_TEXT
	_ritual_quiet_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ritual_quiet_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_ritual_quiet_label)


func _build_bottom_floating_controls() -> void:
	# 零外层工具栏方框：让棉纸小签与无框墨字自由浮于底缘之上
	_action_dock = HBoxContainer.new()
	_action_dock.name = "BottomFloatingControls"
	_action_dock.add_theme_constant_override("separation", 10)
	_action_dock.alignment = BoxContainer.ALIGNMENT_CENTER
	_action_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_root.add_child(_action_dock)

	_evidence_btn = _make_button("InspectEvidenceBtn", "桌边细节", _on_evidence_btn_pressed)
	_evidence_btn.toggle_mode = true
	_action_dock.add_child(_evidence_btn)

	_insert_chips_box = HBoxContainer.new()
	_insert_chips_box.name = "InsertPaperTags"
	_insert_chips_box.add_theme_constant_override("separation", 8)
	_insert_chips_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_dock.add_child(_insert_chips_box)

	_marquee_btn = _make_button("MarqueeToggleBtn", "框选", _on_marquee_btn_toggled)
	_marquee_btn.toggle_mode = true
	_marquee_btn.visible = false
	_action_dock.add_child(_marquee_btn)

	_undo_btn = _make_button("UndoBtn", "撤回", _on_undo_pressed)
	_undo_btn.disabled = true
	_action_dock.add_child(_undo_btn)

	_reset_btn = _make_button("ResetBtn", "重置", _on_reset_pressed)
	_action_dock.add_child(_reset_btn)

	_route_keep_btn = _make_button("RouteKeepBtn", "先留着", _on_route_keep_pressed)
	_action_dock.add_child(_route_keep_btn)

	_commit_btn = _make_button("CommitEnterBtn", "落笔 · 回车", _on_commit_pressed)
	_action_dock.add_child(_commit_btn)


func _build_corner_back_link() -> void:
	_title_back_btn = _make_button("BackToTitleBtn", "← 返回", _on_back_to_title_pressed)
	_stage_root.add_child(_title_back_btn)


func _build_aftermath_page() -> void:
	_aftermath_backdrop = ColorRect.new()
	_aftermath_backdrop.name = "AftermathVeil"
	_aftermath_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_aftermath_backdrop.color = Color(0.07, 0.08, 0.10, 0.44)
	_aftermath_backdrop.visible = false
	_aftermath_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_stage_root.add_child(_aftermath_backdrop)

	_aftermath_card = PanelContainer.new()
	_aftermath_card.name = "AftermathJournalPage"
	_aftermath_card.visible = false
	_aftermath_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_stage_root.add_child(_aftermath_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aftermath_card.add_child(vbox)

	_aftermath_header_label = Label.new()
	_aftermath_header_label.name = "AftermathHeader"
	_aftermath_header_label.text = "这一页，已收进手账"
	_aftermath_header_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_aftermath_header_label)

	_aftermath_divider_top = ColorRect.new()
	_aftermath_divider_top.custom_minimum_size = Vector2(0.0, 1.0)
	_aftermath_divider_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_aftermath_divider_top)

	var cmp_vbox := VBoxContainer.new()
	cmp_vbox.add_theme_constant_override("separation", 6)
	cmp_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(cmp_vbox)

	_aftermath_struck_rtl = RichTextLabel.new()
	_aftermath_struck_rtl.name = "AftermathStruck"
	_aftermath_struck_rtl.bbcode_enabled = true
	_aftermath_struck_rtl.fit_content = true
	_aftermath_struck_rtl.scroll_active = false
	_aftermath_struck_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cmp_vbox.add_child(_aftermath_struck_rtl)

	_aftermath_kept_label = Label.new()
	_aftermath_kept_label.name = "AftermathKept"
	_aftermath_kept_label.text = "留下："
	_aftermath_kept_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_aftermath_kept_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cmp_vbox.add_child(_aftermath_kept_label)

	_aftermath_divider_mid = ColorRect.new()
	_aftermath_divider_mid.custom_minimum_size = Vector2(0.0, 1.0)
	_aftermath_divider_mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_aftermath_divider_mid)

	_aftermath_echo_label = Label.new()
	_aftermath_echo_label.name = "AftermathEcho"
	_aftermath_echo_label.text = ""
	_aftermath_echo_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_aftermath_echo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_aftermath_echo_label)

	_aftermath_prop_label = Label.new()
	_aftermath_prop_label.name = "AftermathPropWhisper"
	_aftermath_prop_label.text = ""
	_aftermath_prop_label.visible = false
	_aftermath_prop_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_aftermath_prop_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_aftermath_prop_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	btn_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(btn_row)

	_aftermath_title_btn = _make_button("AftermathTitleBtn", "返回标题", _on_back_to_title_pressed)
	btn_row.add_child(_aftermath_title_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn_row.add_child(spacer)

	_aftermath_journal_btn = _make_button("AftermathJournalBtn", "翻看手账", _on_open_journal_pressed)
	btn_row.add_child(_aftermath_journal_btn)

	_aftermath_next_btn = _make_button("AftermathNextBtn", "进入下一天 →", _on_advance_next_pressed)
	btn_row.add_child(_aftermath_next_btn)


func _make_button(node_name: String, label_text: String, cb: Callable) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.text = label_text
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.pressed.connect(cb)
	return btn


# ============================================================================
# 文学化文案与状态同步
# ============================================================================

func _refresh_context_header() -> void:
	var parts: Array[String] = []
	if not _time_text.is_empty():
		parts.append(_time_text)
	if not _chapter_title.is_empty():
		parts.append(_chapter_title)
	if not _node_title.is_empty():
		parts.append(_node_title)
	if parts.is_empty():
		parts.append("第 %d 天" % _day)
	_context_eyebrow_label.text = " · ".join(parts)


func _fallback_life_context() -> String:
	if _node_type == "INTERLUDE":
		return "暂时把字句放一旁，先和屋里的光影安静待一会儿。"
	if not _node_title.is_empty():
		return _node_title
	return "台灯亮着，桌上的字句正等着你按此刻的心情整理。"


func _render_draft_bbcode(
	built_text: String,
	kept_segments: Array[String],
	struck_segments: Array[String],
	ins_text: String
) -> void:
	if _context_draft_rtl == null:
		return
	var paper_hex: String = _color_hex(HC_PAPER if _high_contrast else COL_COTTON_PAPER)
	var struck_hex: String = _color_hex(Color("CFC5B4") if _high_contrast else COL_STRUCK_MIST)
	var gold_hex: String = _color_hex(HC_GOLD if _high_contrast else COL_SECOND_PEN_GOLD)

	if _node_type == "INTERLUDE":
		_context_draft_rtl.visible = false
		return

	_context_draft_rtl.visible = true
	var body_parts: Array[String] = []

	if not built_text.is_empty():
		if not ins_text.is_empty() and built_text.find(ins_text) >= 0:
			var idx: int = built_text.find(ins_text)
			var pre: String = built_text.substr(0, idx)
			var post: String = built_text.substr(idx + ins_text.length())
			body_parts.append(
				"[color=#%s]%s[/color][color=#%s]%s[/color][color=#%s]%s[/color]" % [
					paper_hex, _escape_bbcode(pre),
					gold_hex, _escape_bbcode(ins_text),
					paper_hex, _escape_bbcode(post),
				]
			)
		else:
			body_parts.append("[color=#%s]%s[/color]" % [paper_hex, _escape_bbcode(built_text)])
	elif not kept_segments.is_empty():
		body_parts.append("[color=#%s]%s[/color]" % [paper_hex, _escape_bbcode("".join(kept_segments))])
	else:
		body_parts.append("[color=#%s]等待落笔…[/color]" % struck_hex)

	if not struck_segments.is_empty():
		var struck_joined: String = " / ".join(struck_segments)
		body_parts.append("   [color=#%s][s]%s[/s][/color]" % [struck_hex, _escape_bbcode(struck_joined)])

	_context_draft_rtl.text = "[center]%s[/center]" % "".join(body_parts)


func _update_control_cue_text() -> void:
	if _context_cue_label == null:
		return
	if _node_type == "INTERLUDE":
		_context_cue_label.text = "按住下方感受片刻，或静静停留几秒自然推进"
		return
	var verb_strs: Array[String] = []
	for v: Variant in _verbs:
		verb_strs.append(String(v).to_upper())

	if _tap_replace_drag:
		_context_cue_label.text = "轻点字块删改或换位 · 也可贴入纸签 · 点落笔收进手账"
	elif verb_strs.has("VERB_IMPRINT"):
		_context_cue_label.text = "长按落印完成这一笔 · 随时可撤回 · 点落笔收进手账"
	elif verb_strs.has("VERB_MARQUEE") or verb_strs.has("VERB_CORRAL"):
		_context_cue_label.text = "点框选围住字块 · 拖回可收回 · 点落笔收进手账"
	elif verb_strs.has("VERB_WEDGE"):
		_context_cue_label.text = "按住拉开字缝 · 也可贴入纸签 · 点落笔收进手账"
	elif verb_strs.has("VERB_REORDER"):
		_context_cue_label.text = "横划删去苛责，或轻挪字块换位 · 点落笔收进手账"
	else:
		_context_cue_label.text = "按住横划词块删去苛责 · 拖回可收回 · 点落笔收进手账"


func _rebuild_insert_chips() -> void:
	if _insert_chips_box == null:
		return
	for child: Node in _insert_chips_box.get_children():
		_insert_chips_box.remove_child(child)
		child.free()
	_insert_chip_buttons.clear()

	if _node_type == "INTERLUDE":
		_insert_chips_box.visible = false
		return

	var shown_count: int = 0
	for item: Variant in _insert_pool:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item as Dictionary
		var chip_text: String = String(d.get("text", "")).strip_edges()
		if chip_text.is_empty():
			continue
		var reconcile_safe: bool = bool(d.get("reconcile_safe", true))
		if _do_not_prompt_reconcile and not reconcile_safe:
			continue

		var btn := Button.new()
		btn.name = "InsertTag_%d" % shown_count
		btn.text = "+ %s" % chip_text
		btn.toggle_mode = true
		btn.focus_mode = Control.FOCUS_ALL
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var captured_text: String = chip_text
		btn.pressed.connect(func() -> void:
			_on_insert_chip_pressed(captured_text)
		)
		_insert_chips_box.add_child(btn)
		_insert_chip_buttons[chip_text] = btn
		shown_count += 1

	_insert_chips_box.visible = shown_count > 0
	_refresh_insert_chip_highlights()


func _refresh_insert_chip_highlights() -> void:
	for chip_text: Variant in _insert_chip_buttons.keys():
		var btn_v: Variant = _insert_chip_buttons[chip_text]
		if btn_v is Button and is_instance_valid(btn_v):
			var btn: Button = btn_v as Button
			var is_active: bool = (String(chip_text) == _active_insert_text and not _active_insert_text.is_empty())
			btn.set_pressed_no_signal(is_active)
			_style_paper_tag(btn, is_active, true)


func _update_marquee_visibility() -> void:
	if _marquee_btn == null:
		return
	if _node_type == "INTERLUDE":
		_marquee_btn.visible = false
		return
	var needs_marquee: bool = _tap_replace_drag
	for v: Variant in _verbs:
		var vu: String = String(v).to_upper()
		if vu == "VERB_MARQUEE" or vu == "VERB_CORRAL":
			needs_marquee = true
			break
	_marquee_btn.visible = needs_marquee


func _update_ritual_button_copy() -> void:
	if _ritual_action_btn == null:
		return
	if _ritual_progress >= 1.0:
		_ritual_action_btn.text = "已完成这一刻"
		_ritual_action_btn.disabled = true
	else:
		_ritual_action_btn.disabled = false
		if _tap_replace_drag:
			_ritual_action_btn.text = "轻点推进这一刻"
		elif _ritual_holding:
			_ritual_action_btn.text = "正在感受这一刻…"
		else:
			_ritual_action_btn.text = "按住感受这一刻"


func _update_commit_button_state() -> void:
	if _commit_btn == null:
		return
	_style_vermilion_seal(_commit_btn, _can_commit)
	if _can_commit and visible and not _reduced_motion and is_inside_tree() and (_aftermath_card == null or not _aftermath_card.visible):
		_start_commit_pulse()
	else:
		_stop_commit_pulse()


func _start_commit_pulse() -> void:
	if _commit_btn == null or _reduced_motion or not is_inside_tree():
		return
	if _commit_pulse_tween != null and _commit_pulse_tween.is_valid():
		return
	_commit_btn.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_commit_pulse_tween = create_tween().set_loops()
	_commit_pulse_tween.tween_property(_commit_btn, "modulate", Color(1.07, 1.03, 0.98, 1.0), 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_commit_pulse_tween.tween_property(_commit_btn, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _stop_commit_pulse() -> void:
	_kill_tween(_commit_pulse_tween)
	_commit_pulse_tween = null
	if _commit_btn != null:
		_commit_btn.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _compose_second_pen_bbcode(before_text: String, struck_part: String, after_text: String) -> String:
	var cream_hex: String = _color_hex(HC_PAPER if _high_contrast else COL_COTTON_PAPER)
	var gold_hex: String = _color_hex(HC_GOLD if _high_contrast else COL_SECOND_PEN_GOLD)
	var muted_hex: String = _color_hex(Color("CFC5B4") if _high_contrast else COL_STRUCK_MIST)

	var line_1: String = ""
	if not before_text.is_empty():
		if not struck_part.is_empty() and before_text.find(struck_part) >= 0:
			var idx: int = before_text.find(struck_part)
			var pre: String = before_text.substr(0, idx)
			var post: String = before_text.substr(idx + struck_part.length())
			line_1 = "[color=#%s]%s[/color][color=#%s][s]%s[/s][/color][color=#%s]%s[/color]" % [
				cream_hex, _escape_bbcode(pre),
				muted_hex, _escape_bbcode(struck_part),
				cream_hex, _escape_bbcode(post),
			]
		else:
			line_1 = "[color=#%s]%s[/color]" % [cream_hex, _escape_bbcode(before_text)]
	elif not struck_part.is_empty():
		line_1 = "[color=#%s][s]%s[/s][/color]" % [muted_hex, _escape_bbcode(struck_part)]

	if not after_text.is_empty():
		if not line_1.is_empty():
			return "%s   [color=#%s]→ %s[/color]" % [line_1, gold_hex, _escape_bbcode(after_text)]
		return "[color=#%s]%s[/color]" % [gold_hex, _escape_bbcode(after_text)]
	return line_1


# ============================================================================
# 交互回调
# ============================================================================

func _on_evidence_btn_pressed() -> void:
	if _evidence_card != null and _evidence_card.visible and _evidence_pinned:
		_evidence_pinned = false
		_hide_evidence_card_internal()
		if _evidence_btn != null:
			_evidence_btn.set_pressed_no_signal(false)
			_style_paper_tag(_evidence_btn, false, false)
	else:
		_evidence_pinned = true
		if _evidence_btn != null:
			_evidence_btn.set_pressed_no_signal(true)
			_style_paper_tag(_evidence_btn, true, false)
		show_evidence_whisper(_prop_clues)
	inspect_evidence_requested.emit()


func _on_evidence_close_pressed() -> void:
	_evidence_pinned = false
	_hide_evidence_card_internal()
	if _evidence_btn != null:
		_evidence_btn.set_pressed_no_signal(false)
		_style_paper_tag(_evidence_btn, false, false)


func _on_insert_chip_pressed(text: String) -> void:
	if _active_insert_text == text:
		_active_insert_text = ""
	else:
		_active_insert_text = text
	_refresh_insert_chip_highlights()
	insert_chip_toggled.emit(text)


func _on_marquee_btn_toggled() -> void:
	_marquee_active = _marquee_btn.button_pressed if _marquee_btn != null else not _marquee_active
	if _marquee_btn != null:
		_style_paper_tag(_marquee_btn, _marquee_active, false)
	marquee_mode_toggled.emit(_marquee_active)


func _on_undo_pressed() -> void:
	undo_requested.emit()


func _on_reset_pressed() -> void:
	reset_requested.emit()


func _on_route_keep_pressed() -> void:
	route_keep_requested.emit()


func _on_commit_pressed() -> void:
	commit_enter_requested.emit()


func _on_ritual_action_down() -> void:
	if _tap_replace_drag or _ritual_progress >= 1.0 or _active_ritual_id.is_empty():
		return
	_ritual_holding = true
	_ritual_whisper_label.visible = false
	_update_ritual_button_copy()
	ritual_hold_changed.emit(_active_ritual_id, true)


func _on_ritual_action_up() -> void:
	if _tap_replace_drag or not _ritual_holding:
		return
	_ritual_holding = false
	_update_ritual_button_copy()
	if not _active_ritual_id.is_empty():
		ritual_hold_changed.emit(_active_ritual_id, false)
	if _ritual_progress < 1.0:
		_ritual_whisper_label.text = RITUAL_GENTLE_CATCH_TEXT
		_ritual_whisper_label.visible = true
		_layout_all()


func _on_ritual_action_pressed() -> void:
	if not _tap_replace_drag or _ritual_progress >= 1.0 or _active_ritual_id.is_empty():
		return
	ritual_tap_advance.emit(_active_ritual_id)


func _on_open_journal_pressed() -> void:
	open_journal_requested.emit()


func _on_advance_next_pressed() -> void:
	advance_next_requested.emit()


func _on_back_to_title_pressed() -> void:
	back_to_title_requested.emit()


func _hide_evidence_card_internal() -> void:
	_kill_tween(_evidence_tween)
	_evidence_tween = null
	if _evidence_card != null:
		_evidence_card.visible = false
		_evidence_card.modulate.a = 1.0


func _hide_feedback_toast_internal() -> void:
	_kill_tween(_toast_tween)
	_toast_tween = null
	if _feedback_toast != null:
		_feedback_toast.visible = false
		_feedback_toast.modulate.a = 1.0


# ============================================================================
# 手作绘本视觉样式（零盒状重边框 · 柔雾浮字 · 棉纸小签 · 朱砂小印）
# ============================================================================

func _scaled_px(base_px: int) -> int:
	if _editorial_theme_script != null and _editorial_theme_script.has_method("scaled_font_size"):
		var res: Variant = _editorial_theme_script.call("scaled_font_size", base_px, _font_scale)
		if res is int:
			return int(res)
	return maxi(11, int(round(float(base_px) * _font_scale)))


func _refresh_all_styles() -> void:
	if _stage_root == null:
		return
	var wash_col: Color = HC_INK_BG if _high_contrast else COL_INK_WASH
	var paper_bg: Color = HC_PAPER if _high_contrast else COL_COTTON_PAPER
	var ink_col: Color = HC_INK if _high_contrast else COL_INK_DEEP
	var walnut_col: Color = HC_INK if _high_contrast else COL_INK_WALNUT
	var gold_col: Color = HC_GOLD if _high_contrast else COL_SECOND_PEN_GOLD
	var cream_col: Color = HC_PAPER if _high_contrast else COL_COTTON_PAPER
	var cue_col: Color = HC_PAPER if _high_contrast else COL_CREAM_WHISPER

	# 顶部与底部无边框柔雾渐变
	if _top_mist_band != null:
		_top_mist_band.configure(true, wash_col, 0.90 if _high_contrast else 0.72, _high_contrast)
	if _bottom_mist_band != null:
		_bottom_mist_band.configure(false, wash_col, 0.88 if _high_contrast else 0.66, _high_contrast)

	# 1. 顶部浮动叙事（纯文字 + 柔和墨影，零外框）
	_style_floating_label(_context_eyebrow_label, 12, gold_col)
	_style_floating_label(_context_life_label, 16, cream_col)
	_style_rtl(_context_draft_rtl, 15, cream_col, true)
	_style_floating_label(_context_cue_label, 12, cue_col)

	# 2. 第二支笔轻语（左缘一笔 3px 暖金细线 + 轻薄半透墨雾，无四边方框）
	if _second_pen_banner != null:
		var sp_sb := StyleBoxFlat.new()
		sp_sb.bg_color = Color(wash_col.r, wash_col.g, wash_col.b, 0.92 if _high_contrast else 0.68)
		sp_sb.border_width_left = 3
		sp_sb.border_width_top = 0
		sp_sb.border_width_right = 0
		sp_sb.border_width_bottom = 0
		sp_sb.border_color = gold_col
		sp_sb.set_corner_radius_all(2)
		sp_sb.content_margin_left = 14.0
		sp_sb.content_margin_right = 12.0
		sp_sb.content_margin_top = 8.0
		sp_sb.content_margin_bottom = 8.0
		_second_pen_banner.add_theme_stylebox_override("panel", sp_sb)
	_style_floating_label(_second_pen_header_label, 13, gold_col)
	_style_rtl(_second_pen_body_rtl, 15, cream_col, true)
	_style_floating_label(_second_pen_note_label, 12, cue_col)

	# 3. 桌边棉纸签（手裁纸条质感：左缘 2px 黄铜书线，极轻纸影）
	if _evidence_card != null:
		_evidence_card.add_theme_stylebox_override("panel", _make_paper_slip_style(paper_bg, COL_BRASS_DARK if _high_contrast else COL_BRASS, 14, 10))
	_style_paper_label(_evidence_title_label, 12, walnut_col)
	_style_paper_label(_evidence_body_label, 14, ink_col)
	_style_ghost_on_paper(_evidence_close_btn, 14, walnut_col)

	# 4. 片刻触感仪式纸页
	if _ritual_panel != null:
		_ritual_panel.add_theme_stylebox_override("panel", _make_paper_slip_style(paper_bg, COL_VERMILION_HC if _high_contrast else COL_BRASS, 18, 14))
	_style_paper_label(_ritual_eyebrow_label, 11, COL_VERMILION_HC if _high_contrast else COL_VERMILION)
	_style_paper_label(_ritual_title_label, 17, ink_col)
	_style_paper_label(_ritual_percent_label, 13, walnut_col)
	_style_paper_label(_ritual_desc_label, 14, walnut_col)
	_style_paper_label(_ritual_whisper_label, 13, COL_VERMILION_HC if _high_contrast else COL_VERMILION)
	_style_paper_label(_ritual_quiet_label, 12, walnut_col)
	if _ritual_progress_bar != null:
		var track_sb := StyleBoxFlat.new()
		track_sb.bg_color = Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.30)
		track_sb.set_corner_radius_all(3)
		var fill_sb := StyleBoxFlat.new()
		fill_sb.bg_color = COL_VERMILION_HC if _high_contrast else COL_VERMILION
		fill_sb.set_corner_radius_all(3)
		_ritual_progress_bar.add_theme_stylebox_override("background", track_sb)
		_ritual_progress_bar.add_theme_stylebox_override("fill", fill_sb)
	_style_vermilion_seal(_ritual_action_btn, true)

	# 5. 底部浮动控件：轻棉纸签 + 无框轻墨字 + 朱砂小印
	_style_paper_tag(_evidence_btn, _evidence_pinned, false)
	_style_paper_tag(_marquee_btn, _marquee_active, false)
	_refresh_insert_chip_highlights()
	_style_borderless_ink_btn(_undo_btn, 13)
	_style_borderless_ink_btn(_reset_btn, 13)
	_style_borderless_ink_btn(_route_keep_btn, 14, true)
	_style_vermilion_seal(_commit_btn, _can_commit)
	_style_borderless_ink_btn(_title_back_btn, 12)

	# 6. 落笔回甘手账纸页（暖棉纸 + 左缘朱砂装订线 + 极细黄铜分界线）
	if _aftermath_card != null:
		var page_sb := _make_paper_slip_style(paper_bg, COL_VERMILION_HC if _high_contrast else COL_VERMILION, 24, 18)
		page_sb.border_width_left = 3
		page_sb.set_corner_radius_all(4)
		_aftermath_card.add_theme_stylebox_override("panel", page_sb)
	var rule_col: Color = Color(COL_BRASS_DARK.r, COL_BRASS_DARK.g, COL_BRASS_DARK.b, 0.55 if _high_contrast else 0.35)
	if _aftermath_divider_top != null:
		_aftermath_divider_top.color = rule_col
	if _aftermath_divider_mid != null:
		_aftermath_divider_mid.color = rule_col
	_style_paper_label(_aftermath_header_label, 19, ink_col)
	_style_rtl(_aftermath_struck_rtl, 14, walnut_col, false)
	_style_paper_label(_aftermath_kept_label, 16, ink_col)
	_style_paper_label(_aftermath_echo_label, 14, walnut_col)
	_style_paper_label(_aftermath_prop_label, 13, COL_BRASS_DARK if _high_contrast else COL_INK_WALNUT)
	_style_ghost_on_paper(_aftermath_title_btn, 13, walnut_col)
	_style_paper_tag(_aftermath_journal_btn, false, false)
	_style_vermilion_seal(_aftermath_next_btn, true)


func _apply_toast_style(tone: String) -> void:
	if _feedback_toast == null or _feedback_toast_label == null:
		return
	var key: String = tone.strip_edges().to_lower()
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	sb.border_width_top = 0
	sb.border_width_right = 0
	sb.border_width_bottom = 0

	if key == "bolt" or key == "caution" or key == "warn":
		var wash_col: Color = HC_INK_BG if _high_contrast else COL_INK_WASH
		sb.bg_color = Color(wash_col.r, wash_col.g, wash_col.b, 0.92 if _high_contrast else 0.78)
		sb.border_width_left = 2
		sb.border_color = HC_GOLD if _high_contrast else COL_SECOND_PEN_GOLD
		_feedback_toast.add_theme_stylebox_override("panel", sb)
		_style_floating_label(_feedback_toast_label, 13, HC_PAPER if _high_contrast else COL_COTTON_PAPER)
	elif key == "vermilion" or key == "accent":
		sb.bg_color = HC_PAPER if _high_contrast else COL_COTTON_PAPER
		sb.border_width_left = 3
		sb.border_color = COL_VERMILION_HC if _high_contrast else COL_VERMILION
		_feedback_toast.add_theme_stylebox_override("panel", sb)
		_style_paper_label(_feedback_toast_label, 13, HC_INK if _high_contrast else COL_INK_DEEP)
	else:
		sb.bg_color = HC_PAPER if _high_contrast else Color(COL_COTTON_PAPER.r, COL_COTTON_PAPER.g, COL_COTTON_PAPER.b, 0.96)
		sb.border_width_left = 2
		sb.border_color = COL_BRASS_DARK if _high_contrast else COL_BRASS
		_feedback_toast.add_theme_stylebox_override("panel", sb)
		_style_paper_label(_feedback_toast_label, 13, HC_INK if _high_contrast else COL_INK_DEEP)


func _style_floating_label(lbl: Label, base_px: int, col: Color) -> void:
	if lbl == null:
		return
	if _paper_font != null:
		lbl.add_theme_font_override("font", _paper_font)
	lbl.add_theme_font_size_override("font_size", _scaled_px(base_px))
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.04, 0.06, 0.09, 0.78))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	lbl.add_theme_constant_override("shadow_outline_size", 2)


func _style_paper_label(lbl: Label, base_px: int, col: Color) -> void:
	if lbl == null:
		return
	if _paper_font != null:
		lbl.add_theme_font_override("font", _paper_font)
	lbl.add_theme_font_size_override("font_size", _scaled_px(base_px))
	lbl.add_theme_color_override("font_color", col)


func _style_rtl(rtl: RichTextLabel, base_px: int, col: Color, with_shadow: bool) -> void:
	if rtl == null:
		return
	if _paper_font != null:
		rtl.add_theme_font_override("normal_font", _paper_font)
		rtl.add_theme_font_override("bold_font", _paper_font)
	var px: int = _scaled_px(base_px)
	rtl.add_theme_font_size_override("normal_font_size", px)
	rtl.add_theme_font_size_override("bold_font_size", px)
	rtl.add_theme_color_override("default_color", col)
	if with_shadow:
		rtl.add_theme_color_override("font_shadow_color", Color(0.04, 0.06, 0.09, 0.78))
		rtl.add_theme_constant_override("shadow_offset_x", 0)
		rtl.add_theme_constant_override("shadow_offset_y", 1)
		rtl.add_theme_constant_override("shadow_outline_size", 2)


func _style_paper_tag(btn: Button, active: bool, is_insert_chip: bool) -> void:
	## 温润手裁棉纸小签：微圆角 3px、细黄铜底线（激活时朱砂左缘印痕），无厚重软件按钮框。
	if btn == null:
		return
	if _paper_font != null:
		btn.add_theme_font_override("font", _paper_font)
	btn.add_theme_font_size_override("font_size", _scaled_px(13))
	var paper: Color = HC_PAPER if _high_contrast else (Color("FFF9EC") if active else COL_COTTON_PAPER)
	var ink: Color = HC_INK if _high_contrast else COL_INK_DEEP
	var accent: Color = (COL_VERMILION_HC if _high_contrast else COL_VERMILION) if (active and is_insert_chip) else (COL_BRASS_DARK if _high_contrast else COL_BRASS)

	var normal_sb := _make_paper_tag_box(paper, accent, active, _high_contrast)
	var hover_sb := _make_paper_tag_box(COL_PAPER_HOVER, COL_BRASS_DARK, true, _high_contrast)
	var pressed_sb := _make_paper_tag_box(COL_PAPER_PRESSED, COL_VERMILION, true, true)
	var focus_sb := _make_paper_tag_box(paper, COL_SECOND_PEN_GOLD, true, true)

	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("focus", focus_sb)
	btn.add_theme_stylebox_override("disabled", _make_paper_tag_box(COL_PAPER_SOFT, Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.35), false, false))

	btn.add_theme_color_override("font_color", (COL_VERMILION_HC if _high_contrast else COL_VERMILION) if (active and is_insert_chip) else ink)
	btn.add_theme_color_override("font_hover_color", ink)
	btn.add_theme_color_override("font_pressed_color", ink)
	btn.add_theme_color_override("font_focus_color", ink)
	btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.40, 0.35, 0.6))


func _style_borderless_ink_btn(btn: Button, base_px: int, warm_highlight: bool = false) -> void:
	## 柔和无框墨字按钮：平时仅见清澈奶白字与微弱底线，悬停时浮现极轻暖雾。
	if btn == null:
		return
	if _paper_font != null:
		btn.add_theme_font_override("font", _paper_font)
	btn.add_theme_font_size_override("font_size", _scaled_px(base_px))

	var wash_col: Color = HC_INK_BG if _high_contrast else COL_INK_WASH
	var normal_sb := StyleBoxFlat.new()
	normal_sb.bg_color = Color(wash_col.r, wash_col.g, wash_col.b, 0.72 if _high_contrast else 0.0)
	normal_sb.draw_center = _high_contrast
	normal_sb.set_corner_radius_all(3)
	normal_sb.border_width_bottom = 1 if (warm_highlight or _high_contrast) else 0
	normal_sb.border_color = HC_GOLD if _high_contrast else Color(COL_SECOND_PEN_GOLD.r, COL_SECOND_PEN_GOLD.g, COL_SECOND_PEN_GOLD.b, 0.55)
	normal_sb.content_margin_left = 8.0
	normal_sb.content_margin_right = 8.0
	normal_sb.content_margin_top = 5.0
	normal_sb.content_margin_bottom = 5.0

	var hover_sb := StyleBoxFlat.new()
	hover_sb.bg_color = Color(wash_col.r, wash_col.g, wash_col.b, 0.85 if _high_contrast else 0.42)
	hover_sb.set_corner_radius_all(3)
	hover_sb.border_width_bottom = 1
	hover_sb.border_color = HC_GOLD if _high_contrast else COL_SECOND_PEN_GOLD
	hover_sb.content_margin_left = 8.0
	hover_sb.content_margin_right = 8.0
	hover_sb.content_margin_top = 5.0
	hover_sb.content_margin_bottom = 5.0

	var pressed_sb := StyleBoxFlat.new()
	pressed_sb.bg_color = Color(wash_col.r, wash_col.g, wash_col.b, 0.72)
	pressed_sb.set_corner_radius_all(3)
	pressed_sb.border_width_bottom = 2
	pressed_sb.border_color = COL_SECOND_PEN_GOLD
	pressed_sb.content_margin_left = 8.0
	pressed_sb.content_margin_right = 8.0
	pressed_sb.content_margin_top = 5.0
	pressed_sb.content_margin_bottom = 5.0

	var focus_sb := hover_sb.duplicate() as StyleBoxFlat
	focus_sb.set_border_width_all(1)
	focus_sb.border_color = HC_GOLD if _high_contrast else COL_SECOND_PEN_GOLD

	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("focus", focus_sb)
	btn.add_theme_stylebox_override("disabled", normal_sb)

	var text_col: Color = HC_PAPER if _high_contrast else (COL_COTTON_PAPER if warm_highlight else COL_CREAM_WHISPER)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", HC_GOLD if _high_contrast else COL_SECOND_PEN_GOLD)
	btn.add_theme_color_override("font_pressed_color", COL_COTTON_PAPER)
	btn.add_theme_color_override("font_focus_color", HC_GOLD if _high_contrast else COL_SECOND_PEN_GOLD)
	btn.add_theme_color_override("font_disabled_color", Color(0.84, 0.80, 0.74, 0.42))


func _style_ghost_on_paper(btn: Button, base_px: int, ink: Color) -> void:
	if btn == null:
		return
	if _paper_font != null:
		btn.add_theme_font_override("font", _paper_font)
	btn.add_theme_font_size_override("font_size", _scaled_px(base_px))
	var empty_sb := StyleBoxEmpty.new()
	var hover_sb := StyleBoxFlat.new()
	hover_sb.bg_color = Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.16)
	hover_sb.set_corner_radius_all(3)
	hover_sb.content_margin_left = 6.0
	hover_sb.content_margin_right = 6.0
	hover_sb.content_margin_top = 3.0
	hover_sb.content_margin_bottom = 3.0

	btn.add_theme_stylebox_override("normal", empty_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", hover_sb)
	btn.add_theme_stylebox_override("focus", hover_sb)

	btn.add_theme_color_override("font_color", ink)
	btn.add_theme_color_override("font_hover_color", COL_VERMILION)
	btn.add_theme_color_override("font_pressed_color", COL_VERMILION_PRESSED)
	btn.add_theme_color_override("font_focus_color", COL_VERMILION)


func _style_vermilion_seal(btn: Button, ready_glow: bool) -> void:
	## 朱砂落笔小印：手刻印泥质感，微圆角 4px，轻盈无厚重网页阴影。
	if btn == null:
		return
	if _paper_font != null:
		btn.add_theme_font_override("font", _paper_font)
	btn.add_theme_font_size_override("font_size", _scaled_px(14))
	var bg: Color = COL_VERMILION_HC if _high_contrast else (COL_VERMILION if ready_glow else Color("8A382E"))
	var cream: Color = HC_PAPER if _high_contrast else COL_COTTON_PAPER

	var normal_sb := StyleBoxFlat.new()
	normal_sb.bg_color = bg
	normal_sb.set_corner_radius_all(4)
	normal_sb.set_border_width_all(1 if (_high_contrast or ready_glow) else 0)
	normal_sb.border_color = HC_GOLD if _high_contrast else Color(COL_SECOND_PEN_GOLD.r, COL_SECOND_PEN_GOLD.g, COL_SECOND_PEN_GOLD.b, 0.72)
	normal_sb.content_margin_left = 14.0
	normal_sb.content_margin_right = 14.0
	normal_sb.content_margin_top = 6.0
	normal_sb.content_margin_bottom = 6.0
	normal_sb.shadow_color = Color(0.12, 0.04, 0.03, 0.18)
	normal_sb.shadow_size = 0 if _high_contrast else 3
	normal_sb.shadow_offset = Vector2(0.0, 1.0)

	var hover_sb := normal_sb.duplicate() as StyleBoxFlat
	hover_sb.bg_color = COL_VERMILION_HOVER
	hover_sb.set_border_width_all(1)
	hover_sb.border_color = HC_GOLD if _high_contrast else COL_SECOND_PEN_GOLD

	var pressed_sb := normal_sb.duplicate() as StyleBoxFlat
	pressed_sb.bg_color = COL_VERMILION_PRESSED
	pressed_sb.shadow_size = 0

	var focus_sb := normal_sb.duplicate() as StyleBoxFlat
	focus_sb.set_border_width_all(2)
	focus_sb.border_color = HC_GOLD

	var disabled_sb := normal_sb.duplicate() as StyleBoxFlat
	disabled_sb.bg_color = Color("7A5850")
	disabled_sb.shadow_size = 0

	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("focus", focus_sb)
	btn.add_theme_stylebox_override("disabled", disabled_sb)

	btn.add_theme_color_override("font_color", cream)
	btn.add_theme_color_override("font_hover_color", cream)
	btn.add_theme_color_override("font_pressed_color", cream)
	btn.add_theme_color_override("font_focus_color", cream)
	btn.add_theme_color_override("font_disabled_color", Color(0.94, 0.90, 0.85, 0.70))


func _make_paper_slip_style(paper_col: Color, accent_col: Color, pad_h: int, pad_v: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = paper_col
	sb.set_corner_radius_all(3)
	sb.border_width_left = 2
	sb.border_width_top = 0
	sb.border_width_right = 0
	sb.border_width_bottom = 1
	sb.border_color = accent_col
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_v)
	sb.content_margin_bottom = float(pad_v)
	sb.shadow_color = Color(0.06, 0.05, 0.04, 0.16)
	sb.shadow_size = 0 if _high_contrast else 6
	sb.shadow_offset = Vector2(0.0, 2.0)
	return sb


func _make_paper_tag_box(paper_col: Color, accent_col: Color, emphasized: bool, hc_border: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = paper_col
	sb.set_corner_radius_all(3)
	sb.border_width_left = 3 if emphasized else (1 if hc_border else 0)
	sb.border_width_bottom = 2 if (emphasized or hc_border) else 1
	sb.border_width_top = 1 if hc_border else 0
	sb.border_width_right = 1 if hc_border else 0
	sb.border_color = accent_col
	sb.content_margin_left = 11.0
	sb.content_margin_right = 11.0
	sb.content_margin_top = 5.0
	sb.content_margin_bottom = 5.0
	sb.shadow_color = Color(0.05, 0.04, 0.03, 0.16)
	sb.shadow_size = 0 if _high_contrast else 3
	sb.shadow_offset = Vector2(0.0, 1.0)
	return sb


# ============================================================================
# 响应式留白排版（保护中央 65% 书桌与四角区域零重叠）
# ============================================================================

func _layout_all() -> void:
	if _stage_root == null:
		return
	var vp: Vector2 = _get_viewport_size()

	# 1. 顶部浮动叙事（Y=14，居于左上日历与右上工具栏之间）
	var ctx_bottom: float = 104.0
	if _context_box != null:
		var left_reserve: float = 228.0
		var right_reserve: float = 360.0
		var safe_span: float = maxf(vp.x - left_reserve - right_reserve, 420.0)
		var card_w: float = clampf(minf(620.0, safe_span), 400.0, vp.x - 40.0)
		_context_box.custom_minimum_size = Vector2(card_w, 0.0)
		if _context_life_label != null:
			_context_life_label.custom_minimum_size = Vector2(card_w, 0.0)
		if _context_draft_rtl != null:
			_context_draft_rtl.custom_minimum_size = Vector2(card_w, 0.0)
		if _context_cue_label != null:
			_context_cue_label.custom_minimum_size = Vector2(card_w, 0.0)
		_context_box.reset_size()
		var cs: Vector2 = _context_box.get_combined_minimum_size()
		_context_box.size = Vector2(card_w, cs.y)
		var ideal_x: float = (vp.x - card_w) * 0.5
		if left_reserve + card_w + right_reserve <= vp.x:
			ideal_x = clampf(ideal_x, left_reserve, vp.x - right_reserve - card_w)
		_context_box.position = Vector2(ideal_x, 14.0)
		ctx_bottom = _context_box.position.y + _context_box.size.y

	if _top_mist_band != null:
		_top_mist_band.position = Vector2.ZERO
		_top_mist_band.size = Vector2(vp.x, minf(ctx_bottom + 36.0, vp.y * 0.24))

	# 2. 第二支笔暖金轻语（叙事下方 10px，非阻塞）
	if _second_pen_banner != null:
		var sp_w: float = clampf(540.0, 360.0, vp.x - 48.0)
		var sp_inner_w: float = maxf(sp_w - 30.0, 260.0)
		if _second_pen_body_rtl != null:
			_second_pen_body_rtl.custom_minimum_size = Vector2(sp_inner_w, 0.0)
		if _second_pen_note_label != null:
			_second_pen_note_label.custom_minimum_size = Vector2(sp_inner_w, 0.0)
		_second_pen_banner.custom_minimum_size = Vector2(sp_w, 0.0)
		_second_pen_banner.reset_size()
		var sps: Vector2 = _second_pen_banner.get_combined_minimum_size()
		var sp_h: float = clampf(sps.y, 68.0, 148.0)
		_second_pen_banner.size = Vector2(sp_w, sp_h)
		_second_pen_banner.position = Vector2((vp.x - sp_w) * 0.5, ctx_bottom + 10.0)

	# 3. 底部浮动控件（Y=594 基准，居于四象限切换条 Y=666 上方）
	var dock_top: float = vp.y - 126.0
	if _action_dock != null:
		_action_dock.reset_size()
		var ds: Vector2 = _action_dock.get_combined_minimum_size()
		var dock_w: float = minf(ds.x, vp.x - 32.0)
		var dock_h: float = ds.y
		var max_bottom: float = vp.y - 68.0
		var target_y: float = minf(vp.y - 126.0, max_bottom - dock_h)
		_action_dock.size = Vector2(dock_w, dock_h)
		_action_dock.position = Vector2((vp.x - dock_w) * 0.5, target_y)
		dock_top = target_y

	if _bottom_mist_band != null:
		var mist_h: float = minf(vp.y - dock_top + 28.0, vp.y * 0.22)
		_bottom_mist_band.position = Vector2(0.0, vp.y - mist_h)
		_bottom_mist_band.size = Vector2(vp.x, mist_h)

	# 4. 左下轻语返回标题
	if _title_back_btn != null:
		_title_back_btn.reset_size()
		var bs: Vector2 = _title_back_btn.get_combined_minimum_size()
		_title_back_btn.size = bs
		_title_back_btn.position = Vector2(20.0, vp.y - bs.y - 16.0)

	# 5. 非阻塞桌边棉纸签（紧贴底部控件上方 12px，绝不遮挡中央 3D 词块）
	var lower_stack_top: float = dock_top - 12.0
	if _evidence_card != null:
		var ev_w: float = clampf(500.0, 340.0, vp.x - 48.0)
		var ev_inner_w: float = maxf(ev_w - 32.0, 260.0)
		if _evidence_body_label != null:
			_evidence_body_label.custom_minimum_size = Vector2(ev_inner_w, 0.0)
		_evidence_card.custom_minimum_size = Vector2(ev_w, 0.0)
		_evidence_card.reset_size()
		var evs: Vector2 = _evidence_card.get_combined_minimum_size()
		var ev_h: float = clampf(evs.y, 64.0, 136.0)
		_evidence_card.size = Vector2(ev_w, ev_h)
		_evidence_card.position = Vector2((vp.x - ev_w) * 0.5, dock_top - ev_h - 12.0)
		if _evidence_card.visible:
			lower_stack_top = _evidence_card.position.y - 10.0

	# 6. 片刻触感仪式纸页
	if _ritual_panel != null:
		var rp_w: float = clampf(480.0, 340.0, vp.x - 48.0)
		var rp_inner_w: float = maxf(rp_w - 40.0, 260.0)
		if _ritual_desc_label != null:
			_ritual_desc_label.custom_minimum_size = Vector2(rp_inner_w, 0.0)
		if _ritual_whisper_label != null:
			_ritual_whisper_label.custom_minimum_size = Vector2(rp_inner_w, 0.0)
		if _ritual_quiet_label != null:
			_ritual_quiet_label.custom_minimum_size = Vector2(rp_inner_w, 0.0)
		_ritual_panel.custom_minimum_size = Vector2(rp_w, 0.0)
		_ritual_panel.reset_size()
		var rps: Vector2 = _ritual_panel.get_combined_minimum_size()
		var rp_h: float = clampf(rps.y, 148.0, 260.0)
		_ritual_panel.size = Vector2(rp_w, rp_h)
		var rp_y: float = (vp.y - 76.0) - rp_h
		_ritual_panel.position = Vector2((vp.x - rp_w) * 0.5, maxf(ctx_bottom + 24.0, rp_y))
		if _ritual_panel.visible:
			lower_stack_top = _ritual_panel.position.y - 10.0

	# 7. 柔声提示条
	if _feedback_toast != null:
		_feedback_toast.reset_size()
		var ts: Vector2 = _feedback_toast.get_combined_minimum_size()
		var toast_w: float = clampf(ts.x, 160.0, minf(500.0, vp.x - 48.0))
		_feedback_toast.size = Vector2(toast_w, ts.y)
		_feedback_toast.position = Vector2((vp.x - toast_w) * 0.5, maxf(ctx_bottom + 14.0, lower_stack_top - ts.y))

	# 8. 落笔回甘手账纸页（紧凑居中，零多余留白与裁切）
	if _aftermath_card != null:
		var am_w: float = clampf(540.0, 380.0, vp.x - 48.0)
		var am_inner_w: float = maxf(am_w - 52.0, 280.0)
		for am_lbl: Label in [_aftermath_header_label, _aftermath_kept_label, _aftermath_echo_label, _aftermath_prop_label]:
			if am_lbl != null:
				am_lbl.custom_minimum_size = Vector2(am_inner_w, 0.0)
		if _aftermath_struck_rtl != null:
			_aftermath_struck_rtl.custom_minimum_size = Vector2(am_inner_w, 0.0)
		_aftermath_card.custom_minimum_size = Vector2(am_w, 0.0)
		_aftermath_card.reset_size()
		var ams: Vector2 = _aftermath_card.get_combined_minimum_size()
		var am_h: float = clampf(ams.y, 210.0, vp.y - 120.0)
		_aftermath_card.size = Vector2(am_w, am_h)
		_aftermath_card.position = Vector2((vp.x - am_w) * 0.5, (vp.y - am_h) * 0.5)


func _get_viewport_size() -> Vector2:
	var vp: Viewport = get_viewport()
	if vp != null:
		var r: Rect2 = vp.get_visible_rect()
		if r.size.x > 1.0 and r.size.y > 1.0:
			return r.size
	return Vector2(1280.0, 720.0)


func _connect_viewport_resize() -> void:
	if _viewport_connected:
		return
	var vp: Viewport = get_viewport()
	if vp != null and vp.has_signal("size_changed"):
		if not vp.size_changed.is_connected(_on_viewport_size_changed):
			vp.size_changed.connect(_on_viewport_size_changed)
		_viewport_connected = true


func _disconnect_viewport_resize() -> void:
	if not _viewport_connected:
		return
	var vp: Viewport = get_viewport()
	if vp != null and vp.has_signal("size_changed") and vp.size_changed.is_connected(_on_viewport_size_changed):
		vp.size_changed.disconnect(_on_viewport_size_changed)
	_viewport_connected = false


func _on_viewport_size_changed() -> void:
	_layout_all()


# ============================================================================
# 工具函数与零泄漏清理
# ============================================================================

func _kill_tween(tw: Tween) -> void:
	if tw != null and tw.is_valid():
		tw.kill()


func _kill_all_tweens() -> void:
	_kill_tween(_commit_pulse_tween)
	_commit_pulse_tween = null
	_kill_tween(_toast_tween)
	_toast_tween = null
	_kill_tween(_evidence_tween)
	_evidence_tween = null
	_kill_tween(_ritual_bar_tween)
	_ritual_bar_tween = null
	_kill_tween(_second_pen_tween)
	_second_pen_tween = null
	_kill_tween(_aftermath_tween)
	_aftermath_tween = null


func _color_hex(c: Color) -> String:
	return c.to_html(false).to_upper()


func _escape_bbcode(raw: String) -> String:
	return raw.replace("[", "[lb]")
