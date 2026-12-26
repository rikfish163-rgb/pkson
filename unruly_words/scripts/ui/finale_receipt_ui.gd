class_name FinaleReceiptUI
extends Control
## 终幕回执、DESK-XXXX 20-bit 书桌口令与双人同机递手机拆火漆封系统（M10 / M16）。
## 严守零水印导出、Stage 0 离线 CrisisSafetyGate 短路不落盘、手账防窥硬锁与 WCAG AAA/AA 纸墨对比度。

@warning_ignore("unused_signal")
signal linger_on_desk_requested()
@warning_ignore("unused_signal")
signal close_journal_exit_requested()
@warning_ignore("unused_signal")
signal pass_phone_mode_changed(active: bool)
@warning_ignore("unused_signal")
signal desk_code_imported(decoded: Dictionary)
@warning_ignore("unused_signal")
signal plain_text_copied(clean_text: String, track: String)
@warning_ignore("unused_signal")
signal postcard_saved(file_path: String, ok: bool)
@warning_ignore("unused_signal")
signal wax_seal_opened()

const POSTCARD_SIZE := Vector2i(1024, 1360)
const TRACK_SOMEONE := "someone"
const TRACK_SELF := "self"
const CROCKFORD_ALPHABET := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const SWIPE_UNSEAL_THRESHOLD_PX := 136.0

const ENDING_ORDER: Array[String] = [
	"END_UNSPOKEN_WARMTH",
	"END_CANDID_GIFT",
	"END_SELF_CARE_ANCHOR",
	"END_FIRM_BOUNDARY",
	"END_FOLDED_DRAWER",
	"END_QUIET_PRESENCE",
]
const LIFE_PACK_ORDER: Array[String] = ["L1", "L2", "L3", "L4", "L5", "L6"]
const ARC_ORDER: Array[String] = ["A", "B", "C", "D", "E", "F", "G", "M"]
const LIGHT_PHASE_ORDER: Array[String] = ["night", "lamp", "overcast", "dusk", "morning"]

const ENDING_TITLES_ZH: Dictionary = {
	"END_FIRM_BOUNDARY": "安全边界",
	"END_FOLDED_DRAWER": "暂存抽屉",
	"END_QUIET_PRESENCE": "静音在场",
	"END_SELF_CARE_ANCHOR": "自我照料",
	"END_CANDID_GIFT": "赤诚落笔",
	"END_UNSPOKEN_WARMTH": "含蓄留白",
}
const PHASE_NAMES_ZH: Dictionary = {
	"night": "深夜静雨",
	"lamp": "琥珀台灯",
	"overcast": "阴雨柔窗",
	"dusk": "蜜橘黄昏",
	"morning": "晨光青金",
}

const POETIC_PHASE_MOODS: Dictionary = {
	"night": "深夜",
	"lamp": "灯下",
	"overcast": "阴窗",
	"dusk": "黄昏",
	"morning": "晨光",
}
const POETIC_ENDING_MOODS: Dictionary = {
	"END_SELF_CARE_ANCHOR": "留给明早的自己",
	"END_UNSPOKEN_WARMTH": "留在纸边的暖意",
	"END_CANDID_GIFT": "终于说出口的话",
	"END_FIRM_BOUNDARY": "安稳守住的边界",
	"END_FOLDED_DRAWER": "轻轻折好收起",
	"END_QUIET_PRESENCE": "安静陪在身旁",
}

const FALLBACK_LOCALE: Dictionary = {
	"finale.title_v1": "《二十五天，留下来的三样东西》",
	"finale.title_p0": "《这几晚，留下来的三样东西》",
	"finale.track_someone": "发给现实里的某个人",
	"finale.track_self": "留给明早的自己",
	"finale.opt_in_edit": "改成适合自己生活的话",
	"finale.copy_plain_text": "仅复制纯文本",
	"finale.save_png": "保存无水印明信片 PNG",
	"finale.include_date_stamp": "包含极淡日期微戳",
	"finale.low_pressure_suffix_toggle": "附加低压力后缀（“不用急着回”）",
	"finale.low_pressure_suffix_text": "不用急着回",
	"finale.close_journal": "合上手账",
	"finale.copied_toast": "纯文本已复制到剪贴板。",
	"finale.saved_toast": "无水印明信片已保存至本地。",
}

const FALLBACK_CRISIS_KEYWORDS: Array[String] = [
	"不想活", "想自杀", "去自杀", "自杀", "割腕", "跳楼",
	"结束生命", "离开这个世界", "活着没意思", "不如死了", "轻生", "寻死", "自残", "自伤",
]
const FALLBACK_CRISIS_WHITELIST: Array[String] = [
	"笑死", "累死了", "烦死了", "饿死了", "困死了", "吓死了",
	"热死了", "冷死了", "气死了", "急死了", "忙死了", "好死不死",
]

@export var quit_tree_on_close: bool = false

var _locale: Dictionary = FALLBACK_LOCALE.duplicate()
var _font_main: Font = null
var _tex_paper_tile: Texture2D = null
var _tex_polaroid: Texture2D = null
var _tex_postmark: Texture2D = null
var _tex_wax_seal: Texture2D = null

var _font_scale: float = 1.0
var _high_contrast: bool = false
var _reduced_motion: bool = false
var _tap_replace_drag: bool = false
var _do_not_prompt_reconcile: bool = false
var _phase_id: String = "morning"

var _current_track: String = TRACK_SOMEONE
var _include_date_stamp: bool = true
var _include_low_pressure_suffix: bool = true
var _is_p0_mode: bool = false
var _pronoun: String = "TA"
var _ending_id: String = "END_UNSPOKEN_WARMTH"
var _life_pack_id: String = "L2"
var _arc_id: String = "B"

var _base_someone_text: String = "这几天忙完了，想起了你。天冷记得添件外套。"
var _base_self_text: String = "明早起来先喝半杯温水，不用一睁眼就赶着回所有消息。"
var _custom_opt_in_text: String = ""
var _trio_kept_lines: Array[String] = [
	"先把凉了的面热好，再决定要不要回那条消息。",
	"有人替你留了一盏走廊的暖灯。",
	"有些话划掉一半，剩下的才是真正在意的事。",
]
var _current_desk_code: String = "DESK-0000"
var _last_saved_png_path: String = ""

var _pass_phone_active: bool = false
var _seal_unsealed: bool = false
var _seal_swipe_progress: float = 0.0
var _swipe_dragging: bool = false
var _swipe_last_x: float = 0.0
var _codec_instance: RefCounted = null
var _active_tween: Tween = null

# --- UI Nodes ---
var _backdrop: ColorRect = null
var _safe_margin: MarginContainer = null
var _main_split: HBoxContainer = null
var _postcard_vp: SubViewport = null
var _preview_frame: PanelContainer = null
var _preview_tex_rect: TextureRect = null
var _preview_caption_lbl: Label = null

var _folio_panel: PanelContainer = null
var _eyebrow_lbl: Label = null
var _title_lbl: Label = null
var _btn_track_someone: Button = null
var _btn_track_self: Button = null
var _live_quote_panel: PanelContainer = null
var _live_quote_lbl: Label = null
var _opt_in_lbl: Label = null
var _custom_edit: LineEdit = null
var _btn_apply_edit: Button = null
var _btn_clear_edit: Button = null
var _chk_date_stamp: CheckBox = null
var _chk_low_pressure: CheckBox = null
var _btn_copy_text: Button = null
var _btn_save_png: Button = null

var _desk_code_box: PanelContainer = null
var _desk_code_badge_lbl: Label = null
var _btn_copy_code: Button = null
var _btn_pass_phone: Button = null
var _import_code_edit: LineEdit = null
var _btn_import_code: Button = null
var _decoded_info_lbl: Label = null

var _toast_lbl: Label = null
var _btn_linger_desk: Button = null
var _btn_close_journal: Button = null

# --- Co-Play Pass-Phone Wax Seal Overlay Nodes ---
var _pass_phone_overlay: CenterContainer = null
var _envelope_card: PanelContainer = null
var _lock_notice_lbl: Label = null
var _sealed_stage_box: VBoxContainer = null
var _envelope_art: _EnvelopeSealArt = null
var _swipe_hint_lbl: Label = null
var _btn_tap_unseal: Button = null
var _unsealed_stage_box: VBoxContainer = null
var _recipient_thumb_rect: TextureRect = null
var _recipient_note_lbl: Label = null
var _recipient_date_lbl: Label = null
var _btn_recipient_copy: Button = null
var _btn_exit_pass_phone: Button = null


class _ThermalPerfBar extends Control:
	var rule_color: Color = Color("B89B6A")
	var accent_color: Color = Color("B33727")
	var show_diamond: bool = true

	func _init() -> void:
		custom_minimum_size = Vector2(0, 18)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var mid_y: float = size.y * 0.5
		var pad: float = 4.0
		var usable_w: float = maxf(0.0, size.x - pad * 2.0)
		if usable_w <= 8.0:
			return
		var center_x: float = size.x * 0.5
		if show_diamond:
			draw_line(Vector2(pad, mid_y), Vector2(center_x - 16.0, mid_y), Color(rule_color, 0.72), 1.5)
			draw_line(Vector2(center_x + 16.0, mid_y), Vector2(size.x - pad, mid_y), Color(rule_color, 0.72), 1.5)
			var pts := PackedVector2Array([
				Vector2(center_x, mid_y - 4.5),
				Vector2(center_x + 5.5, mid_y),
				Vector2(center_x, mid_y + 4.5),
				Vector2(center_x - 5.5, mid_y),
			])
			draw_colored_polygon(pts, accent_color)
		else:
			var step: float = 14.0
			var x: float = pad
			while x < size.x - pad:
				draw_circle(Vector2(x, mid_y), 2.0, Color(rule_color, 0.55))
				x += step


class _EnvelopeSealArt extends Control:
	var paper_color: Color = Color("F7F1E5")
	var flap_color: Color = Color("EDE3D1")
	var brass_color: Color = Color("8C7355")
	var cinnabar_color: Color = Color("B33727")
	var seal_texture: Texture2D = null
	var swipe_ratio: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(520, 236)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 10.0 or h <= 10.0:
			return
		var rect := Rect2(Vector2.ZERO, size)
		draw_rect(rect, paper_color, true)

		# 信封三角折盖与黄铜细折线
		var center := Vector2(w * 0.5, h * 0.54)
		var top_flap := PackedVector2Array([
			Vector2(2.0, 2.0),
			Vector2(w - 2.0, 2.0),
			center,
		])
		draw_colored_polygon(top_flap, flap_color)
		draw_line(Vector2(2.0, h - 2.0), Vector2(w * 0.36, h * 0.48), Color(brass_color, 0.38), 1.4)
		draw_line(Vector2(w - 2.0, h - 2.0), Vector2(w * 0.64, h * 0.48), Color(brass_color, 0.38), 1.4)
		draw_line(Vector2(2.0, 2.0), center, Color(brass_color, 0.65), 1.8)
		draw_line(Vector2(w - 2.0, 2.0), center, Color(brass_color, 0.65), 1.8)
		draw_rect(rect.grow(-1.0), Color(brass_color, 0.78), false, 1.8)
		draw_rect(rect.grow(-7.0), Color(brass_color, 0.28), false, 1.0)

		# 横划拆封虚线轨道与已撕开朱砂金线进度
		var track_x0: float = 44.0
		var track_x1: float = w - 44.0
		var track_y: float = center.y
		var dash_x: float = track_x0
		while dash_x < track_x1:
			var seg_end: float = minf(dash_x + 10.0, track_x1)
			draw_line(Vector2(dash_x, track_y), Vector2(seg_end, track_y), Color(brass_color, 0.45), 1.5)
			dash_x += 18.0

		if swipe_ratio > 0.005:
			var tear_end_x: float = lerpf(track_x0, track_x1, clampf(swipe_ratio, 0.0, 1.0))
			draw_line(Vector2(track_x0, track_y), Vector2(tear_end_x, track_y), cinnabar_color, 3.2)
			draw_circle(Vector2(tear_end_x, track_y), 4.5, cinnabar_color)

		# 中央朱砂火漆印章（安全加载贴图 + 程序化浮雕圆印兜底）
		var seal_radius: float = 56.0
		var tilt_offset := Vector2(swipe_ratio * 12.0, -swipe_ratio * 4.0)
		var seal_center: Vector2 = center + tilt_offset
		draw_circle(seal_center + Vector2(0.0, 4.0), seal_radius + 2.0, Color(0.12, 0.08, 0.06, 0.22))
		if seal_texture != null:
			var d: float = seal_radius * 2.25
			var dst := Rect2(seal_center - Vector2(d * 0.5, d * 0.5), Vector2(d, d))
			draw_texture_rect(seal_texture, dst, false, Color(1.0, 1.0, 1.0, 1.0 - swipe_ratio * 0.18))
		else:
			draw_circle(seal_center, seal_radius, cinnabar_color)
			draw_circle(seal_center, seal_radius - 7.0, Color("942B1E"))
			draw_arc(seal_center, seal_radius - 10.0, 0.0, TAU, 48, Color("E8C79B"), 1.8)
			draw_circle(seal_center, 16.0, Color("B83A2A"))


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_load_locale()
	_load_assets()
	_sync_settings_from_ledger()
	_init_codec()
	_build_postcard_viewport()
	_build_ui()
	_connect_event_bus()
	_recompute_desk_code()
	_apply_visual_theme()
	_refresh_all_views()


func _exit_tree() -> void:
	_disconnect_event_bus()
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null
	_codec_instance = null


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
			if _pass_phone_active:
				exit_pass_phone_mode()
				accept_event()


# ==============================================================================
# 公开 API（供 AppRootV8 / LevelRunnerV8 / Gallery / 单元测试调用）
# ==============================================================================

func open_finale(summary: Dictionary = {}) -> void:
	show()
	if _pass_phone_active:
		exit_pass_phone_mode()
	_sync_settings_from_ledger()
	_ingest_summary(summary)

	# 若外部 summary 携带可选玩家改写文本，先过 Stage 0 离线危机安全网，命中则绝不落盘
	if summary.has("custom_text"):
		var raw_custom: String = str(summary.get("custom_text", "")).strip_edges()
		if not raw_custom.is_empty():
			var gate: Dictionary = evaluate_custom_text(raw_custom)
			if not bool(gate.get("triggered", false)):
				_custom_opt_in_text = raw_custom
				if _custom_edit != null:
					_custom_edit.text = raw_custom

	_recompute_desk_code()
	_apply_visual_theme()
	_refresh_all_views()
	if _btn_save_png != null and is_inside_tree():
		_btn_save_png.grab_focus()


func close_finale() -> void:
	if _pass_phone_active:
		exit_pass_phone_mode()
	hide()


## Stage 0 同步离线危机安全网：命中时触发 EventBus.crisis_gate_triggered，绝不写入存档或剪贴板。
func evaluate_custom_text(candidate_text: String) -> Dictionary:
	var res: Dictionary = _run_crisis_gate(candidate_text)
	if bool(res.get("triggered", false)):
		_custom_opt_in_text = ""
		if _custom_edit != null:
			_custom_edit.text = ""
		_show_toast("先停一下也没关系，这句话不会写入本地文件。", true)
		var bus: Node = _get_event_bus()
		if bus != null and bus.has_signal("crisis_gate_triggered"):
			bus.emit_signal("crisis_gate_triggered", "finale_receipt_ui")
	return res


func set_track(track_id: String) -> void:
	if track_id != TRACK_SOMEONE and track_id != TRACK_SELF:
		return
	_current_track = track_id
	_play_ui_sfx("UI_BUTTON_WOOD_CLICK")
	_refresh_track_buttons()
	_refresh_live_quote_and_postcard()


func get_export_plain_text() -> String:
	var core: String = _custom_opt_in_text.strip_edges()
	if core.is_empty():
		core = _base_someone_text if _current_track == TRACK_SOMEONE else _base_self_text
	core = _sanitize_zero_watermark(core)
	if _include_low_pressure_suffix:
		var suffix: String = _tr("finale.low_pressure_suffix_text", "不用急着回")
		if not suffix.is_empty() and core.find(suffix) == -1:
			if core.ends_with("。") or core.ends_with("！") or core.ends_with("？") or core.ends_with("."):
				core = "%s（%s。）" % [core, suffix]
			else:
				core = "%s。（%s。）" % [core, suffix]
	return core


func copy_plain_text() -> String:
	if not _custom_opt_in_text.is_empty():
		var gate: Dictionary = evaluate_custom_text(_custom_opt_in_text)
		if bool(gate.get("triggered", false)):
			return ""
	var clean_text: String = get_export_plain_text()
	DisplayServer.clipboard_set(clean_text)
	_play_ui_sfx("UI_BUTTON_WOOD_CLICK")
	_show_toast(_tr("finale.copied_toast", "纯文本已复制到剪贴板。"), false)
	plain_text_copied.emit(clean_text, _current_track)
	return clean_text


func save_postcard_png(custom_path: String = "") -> String:
	if not _custom_opt_in_text.is_empty():
		var gate: Dictionary = evaluate_custom_text(_custom_opt_in_text)
		if bool(gate.get("triggered", false)):
			postcard_saved.emit("", false)
			return ""

	_render_postcard_viewport()
	if is_inside_tree() and get_tree() != null:
		await get_tree().process_frame
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw

	var dir_err: Error = DirAccess.make_dir_recursive_absolute("user://receipts")
	if dir_err != OK and not DirAccess.dir_exists_absolute("user://receipts"):
		_show_toast("无法创建本地目录 user://receipts。", true)
		postcard_saved.emit("", false)
		return ""

	var ts: String = _build_timestamp_slug()
	var target_path: String = custom_path.strip_edges()
	if target_path.is_empty():
		target_path = "user://receipts/receipt_%s.png" % ts

	var img: Image = null
	var has_gpu_renderer: bool = (DisplayServer.get_name() != "headless") and (not RenderingServer.get_video_adapter_name().is_empty())
	if has_gpu_renderer and _postcard_vp != null and _postcard_vp.get_texture() != null:
		img = _postcard_vp.get_texture().get_image()
	if img == null or img.is_empty() or img.get_width() <= 0:
		img = _bake_headless_fallback_image()

	var save_err: Error = img.save_png(target_path)
	if save_err != OK:
		_show_toast("保存明信片未成功（错误码 %d）。" % int(save_err), true)
		postcard_saved.emit(target_path, false)
		return ""

	_last_saved_png_path = target_path
	_play_ui_sfx("FOLEY_PRINTER_RECEIPT")
	_show_toast("%s (%s)" % [_tr("finale.saved_toast", "无水印明信片已保存至本地。"), target_path.get_file()], false)
	postcard_saved.emit(target_path, true)
	return target_path


func generate_desk_code(payload: Dictionary = {}) -> String:
	var src: Dictionary = _build_current_codec_payload()
	for k: Variant in payload.keys():
		src[k] = payload[k]
	_current_desk_code = _encode_desk_code(src)
	if _desk_code_badge_lbl != null:
		_desk_code_badge_lbl.text = "桌灯暗号  %s" % _current_desk_code
	return _current_desk_code


func copy_desk_code() -> String:
	if _current_desk_code.is_empty():
		_recompute_desk_code()
	DisplayServer.clipboard_set(_current_desk_code)
	_play_ui_sfx("UI_BUTTON_WOOD_CLICK")
	_show_toast("桌灯暗号 %s 已复制。" % _current_desk_code, false)
	return _current_desk_code


func import_desk_code(code_raw: String) -> Dictionary:
	var decoded: Dictionary = _decode_desk_code(code_raw)
	if not bool(decoded.get("ok", false)):
		var err_reason: String = str(decoded.get("error", "invalid_format"))
		var msg: String = "这个灯号似乎有一位没对上，请再核对一下。" if err_reason == "crc_mismatch" else "请输入朋友留下的灯号（如 DESK-XXXX）。"
		if _decoded_info_lbl != null:
			_decoded_info_lbl.text = msg
		_show_toast(msg, true)
		return decoded

	var e_idx: int = clampi(int(decoded.get("ending_idx", 0)), 0, ENDING_ORDER.size() - 1)
	var lp_idx: int = clampi(int(decoded.get("life_pack_idx", 0)), 0, LIFE_PACK_ORDER.size() - 1)
	var arc_idx: int = clampi(int(decoded.get("arc_idx", 0)), 0, ARC_ORDER.size() - 1)
	var ph_idx: int = clampi(int(decoded.get("light_phase_idx", 4)), 0, LIGHT_PHASE_ORDER.size() - 1)

	var e_id: String = str(decoded.get("ending_id", ENDING_ORDER[e_idx]))
	if not ENDING_TITLES_ZH.has(e_id):
		e_id = ENDING_ORDER[e_idx]
	var ph_id: String = str(decoded.get("light_phase", LIGHT_PHASE_ORDER[ph_idx]))
	if not PHASE_NAMES_ZH.has(ph_id):
		ph_id = LIGHT_PHASE_ORDER[ph_idx]

	var enriched: Dictionary = decoded.duplicate(true)
	enriched["ending_id"] = e_id
	enriched["ending_title_zh"] = str(ENDING_TITLES_ZH.get(e_id, "含蓄留白"))
	enriched["life_pack"] = str(decoded.get("life_pack", LIFE_PACK_ORDER[lp_idx]))
	enriched["conflict_arc"] = str(decoded.get("conflict_arc", ARC_ORDER[arc_idx]))
	enriched["light_phase"] = ph_id
	enriched["light_phase_zh"] = str(PHASE_NAMES_ZH.get(ph_id, "晨光青金"))

	_phase_id = ph_id
	_ending_id = e_id
	if _decoded_info_lbl != null:
		var mood_ph: String = str(POETIC_PHASE_MOODS.get(ph_id, "晨光"))
		var mood_end: String = str(POETIC_ENDING_MOODS.get(e_id, "留在纸边的暖意"))
		_decoded_info_lbl.text = "已点亮这盏桌灯：%s · %s" % [mood_ph, mood_end]
	_play_ui_sfx("FOLEY_PAGE_TURN_JOURNAL")
	_apply_visual_theme()
	_render_postcard_viewport()
	_show_toast("已按灯号点亮桌面微景。", false)
	desk_code_imported.emit(enriched)
	return enriched


func enter_pass_phone_mode(custom_note: String = "") -> void:
	if not custom_note.strip_edges().is_empty():
		var gate: Dictionary = evaluate_custom_text(custom_note)
		if bool(gate.get("triggered", false)):
			return
		_custom_opt_in_text = custom_note.strip_edges()

	_pass_phone_active = true
	_seal_unsealed = false
	_seal_swipe_progress = 0.0
	_swipe_dragging = false
	if _codec_instance != null and _codec_instance.has_method("begin_handoff"):
		_codec_instance.call("begin_handoff", _current_desk_code)

	pass_phone_mode_changed.emit(true)
	_play_ui_sfx("FOLEY_PAPER_FOLD_CREASE")
	_refresh_pass_phone_view()
	if _btn_tap_unseal != null and is_inside_tree():
		_btn_tap_unseal.grab_focus()


func set_pass_phone_mode(active: bool) -> void:
	if active:
		enter_pass_phone_mode()
	else:
		exit_pass_phone_mode()


## 供 capture_v8_gallery.gd (`14_coplay_wax_seal.png`) 或外部快捷唤起双人拆蜡封界面。
func show_coplay_wax_seal() -> void:
	show()
	enter_pass_phone_mode()


func exit_pass_phone_mode() -> void:
	var was_active: bool = _pass_phone_active
	_pass_phone_active = false
	_seal_unsealed = false
	_seal_swipe_progress = 0.0
	_swipe_dragging = false
	if _codec_instance != null and _codec_instance.has_method("exit_handoff"):
		_codec_instance.call("exit_handoff")
	if was_active:
		pass_phone_mode_changed.emit(false)
	_refresh_pass_phone_view()
	if _btn_pass_phone != null and is_inside_tree():
		_btn_pass_phone.grab_focus()


func update_wax_swipe(dx_ratio: float) -> void:
	if not _pass_phone_active or _seal_unsealed:
		return
	var delta: float = maxf(0.0, dx_ratio)
	_seal_swipe_progress = clampf(_seal_swipe_progress + delta, 0.0, 1.0)
	if _codec_instance != null and _codec_instance.has_method("update_horizontal_swipe"):
		var res: Variant = _codec_instance.call("update_horizontal_swipe", delta)
		if typeof(res) == TYPE_DICTIONARY:
			var rd: Dictionary = res as Dictionary
			if rd.has("progress"):
				_seal_swipe_progress = clampf(float(rd.get("progress", _seal_swipe_progress)), 0.0, 1.0)
			if str(rd.get("state", "")) == "UNSEALED" or bool(rd.get("unsealed", false)):
				unseal_wax_envelope()
				return
	if _envelope_art != null:
		_envelope_art.swipe_ratio = _seal_swipe_progress
		_envelope_art.queue_redraw()
	if _swipe_hint_lbl != null:
		_swipe_hint_lbl.text = "向右轻划拆开火漆（%d%%）" % int(round(_seal_swipe_progress * 100.0))
	if _seal_swipe_progress >= 0.98:
		unseal_wax_envelope()


func unseal_wax_envelope() -> void:
	if not _pass_phone_active or _seal_unsealed:
		return
	_seal_swipe_progress = 1.0
	_seal_unsealed = true
	if _codec_instance != null and _codec_instance.has_method("update_horizontal_swipe"):
		_codec_instance.call("update_horizontal_swipe", 1.0)
	_play_ui_sfx("FOLEY_IMPRINT_STAMP_RESONANCE")
	_render_postcard_viewport()
	_refresh_pass_phone_view()
	if not _reduced_motion and _unsealed_stage_box != null and is_inside_tree():
		_unsealed_stage_box.modulate.a = 0.0
		if _active_tween != null and _active_tween.is_valid():
			_active_tween.kill()
		_active_tween = create_tween()
		_active_tween.tween_property(_unsealed_stage_box, "modulate:a", 1.0, 0.34).set_trans(Tween.TRANS_SINE)
	wax_seal_opened.emit()


# ==============================================================================
# UI 构建（1280×720 横屏 SafeArea + 1.0x/1.2x/1.35x 流式自适应零裁切）
# ==============================================================================

func _build_postcard_viewport() -> void:
	_postcard_vp = SubViewport.new()
	_postcard_vp.name = "PostcardSubViewport"
	_postcard_vp.size = POSTCARD_SIZE
	_postcard_vp.transparent_bg = false
	_postcard_vp.gui_disable_input = true
	_postcard_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_postcard_vp)


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "Backdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.08, 0.10, 0.13, 0.78)
	add_child(_backdrop)

	_safe_margin = MarginContainer.new()
	_safe_margin.name = "SafeAreaMargin"
	_safe_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_update_safe_area_margins()
	add_child(_safe_margin)

	var root_stack := Control.new()
	root_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_safe_margin.add_child(root_stack)

	_main_split = HBoxContainer.new()
	_main_split.name = "MainWorkbench"
	_main_split.set_anchors_preset(Control.PRESET_FULL_RECT)
	_main_split.add_theme_constant_override("separation", 24)
	root_stack.add_child(_main_split)

	_build_left_preview_column(_main_split)
	_build_right_folio_column(_main_split)
	_build_pass_phone_overlay(root_stack)


func _build_left_preview_column(parent: Control) -> void:
	var left_col := VBoxContainer.new()
	left_col.name = "LeftPreviewColumn"
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 0.74
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	left_col.add_theme_constant_override("separation", 10)
	parent.add_child(left_col)

	var aspect := AspectRatioContainer.new()
	aspect.ratio = float(POSTCARD_SIZE.x) / float(POSTCARD_SIZE.y)
	aspect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aspect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_child(aspect)

	_preview_frame = PanelContainer.new()
	_preview_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	aspect.add_child(_preview_frame)

	_preview_tex_rect = TextureRect.new()
	_preview_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_tex_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_tex_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if _postcard_vp != null:
		_preview_tex_rect.texture = _postcard_vp.get_texture()
	_preview_frame.add_child(_preview_tex_rect)

	_preview_caption_lbl = Label.new()
	_preview_caption_lbl.text = "可保存为干净的纸面明信片"
	_preview_caption_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_col.add_child(_preview_caption_lbl)


func _build_right_folio_column(parent: Control) -> void:
	_folio_panel = PanelContainer.new()
	_folio_panel.name = "RightFolioCard"
	_folio_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_folio_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_folio_panel.size_flags_stretch_ratio = 1.18
	parent.add_child(_folio_panel)

	var outer_vbox := VBoxContainer.new()
	outer_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_vbox.add_theme_constant_override("separation", 10)
	_folio_panel.add_child(outer_vbox)

	# 顶部标题区
	var header_box := VBoxContainer.new()
	header_box.add_theme_constant_override("separation", 2)
	outer_vbox.add_child(header_box)

	_eyebrow_lbl = Label.new()
	_eyebrow_lbl.text = "晨光 · 留给明早的自己"
	header_box.add_child(_eyebrow_lbl)

	_title_lbl = Label.new()
	_title_lbl.text = _tr("finale.title_v1", "《二十五天，留下来的三样东西》")
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header_box.add_child(_title_lbl)

	var top_rule := _ThermalPerfBar.new()
	outer_vbox.add_child(top_rule)

	# 中部可滚动区（保证 1.35x 大字缩放绝不溢出或遮挡底部出口按钮）
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer_vbox.add_child(scroll)

	var body_vbox := VBoxContainer.new()
	body_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_vbox.add_theme_constant_override("separation", 12)
	scroll.add_child(body_vbox)

	# 1. 双轨平权切换
	var track_row := HBoxContainer.new()
	track_row.add_theme_constant_override("separation", 10)
	body_vbox.add_child(track_row)

	_btn_track_someone = _make_button(_tr("finale.track_someone", "发给现实里的某个人"), func() -> void: set_track(TRACK_SOMEONE))
	_btn_track_someone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_row.add_child(_btn_track_someone)

	_btn_track_self = _make_button(_tr("finale.track_self", "留给明早的自己"), func() -> void: set_track(TRACK_SELF))
	_btn_track_self.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_row.add_child(_btn_track_self)

	# 当前净句实时预览框
	_live_quote_panel = PanelContainer.new()
	body_vbox.add_child(_live_quote_panel)

	_live_quote_lbl = Label.new()
	_live_quote_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_live_quote_panel.add_child(_live_quote_lbl)

	# 自愿认领微调行（内置 Stage 0 CrisisSafetyGate）
	var edit_box := VBoxContainer.new()
	edit_box.add_theme_constant_override("separation", 6)
	body_vbox.add_child(edit_box)

	_opt_in_lbl = Label.new()
	_opt_in_lbl.text = _tr("finale.opt_in_edit", "改成适合自己生活的话") + "（可选，绝不上传或外发）"
	edit_box.add_child(_opt_in_lbl)

	var edit_row := HBoxContainer.new()
	edit_row.add_theme_constant_override("separation", 8)
	edit_box.add_child(edit_row)

	_custom_edit = LineEdit.new()
	_custom_edit.placeholder_text = "输入想留下的那句话，留空则使用本局原句……"
	_custom_edit.max_length = 96
	_custom_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_custom_edit.focus_mode = Control.FOCUS_ALL
	_custom_edit.text_submitted.connect(_on_custom_edit_submitted)
	edit_row.add_child(_custom_edit)

	_btn_apply_edit = _make_button("填入纸面", _on_apply_custom_edit_pressed)
	edit_row.add_child(_btn_apply_edit)

	_btn_clear_edit = _make_button("还原原句", _on_clear_custom_edit_pressed)
	edit_row.add_child(_btn_clear_edit)

	# 勾选开关：极淡日期微戳 & 低压力后缀
	var toggles_row := HBoxContainer.new()
	toggles_row.add_theme_constant_override("separation", 18)
	body_vbox.add_child(toggles_row)

	_chk_date_stamp = CheckBox.new()
	_chk_date_stamp.text = _tr("finale.include_date_stamp", "包含极淡日期微戳")
	_chk_date_stamp.button_pressed = _include_date_stamp
	_chk_date_stamp.focus_mode = Control.FOCUS_ALL
	_chk_date_stamp.toggled.connect(_on_date_stamp_toggled)
	toggles_row.add_child(_chk_date_stamp)

	_chk_low_pressure = CheckBox.new()
	_chk_low_pressure.text = _tr("finale.low_pressure_suffix_toggle", "附加低压力后缀（“不用急着回”）")
	_chk_low_pressure.button_pressed = _include_low_pressure_suffix
	_chk_low_pressure.focus_mode = Control.FOCUS_ALL
	_chk_low_pressure.toggled.connect(_on_low_pressure_toggled)
	toggles_row.add_child(_chk_low_pressure)

	# 无水印导出按钮组
	var export_row := HBoxContainer.new()
	export_row.add_theme_constant_override("separation", 10)
	body_vbox.add_child(export_row)

	_btn_copy_text = _make_button(_tr("finale.copy_plain_text", "仅复制纯文本"), func() -> void: copy_plain_text())
	_btn_copy_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	export_row.add_child(_btn_copy_text)

	_btn_save_png = _make_button(_tr("finale.save_png", "保存无水印明信片 PNG"), _on_save_png_pressed)
	_btn_save_png.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	export_row.add_child(_btn_save_png)

	# 2. DESK-XXXX 20-bit 书桌口令 & 同机递手机拆火漆封卡片
	_desk_code_box = PanelContainer.new()
	body_vbox.add_child(_desk_code_box)

	var code_vbox := VBoxContainer.new()
	code_vbox.add_theme_constant_override("separation", 8)
	_desk_code_box.add_child(code_vbox)

	var code_top_row := HBoxContainer.new()
	code_top_row.add_theme_constant_override("separation", 8)
	code_vbox.add_child(code_top_row)

	_desk_code_badge_lbl = Label.new()
	_desk_code_badge_lbl.text = "桌灯暗号  DESK-0000"
	_desk_code_badge_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_top_row.add_child(_desk_code_badge_lbl)

	_btn_copy_code = _make_button("复制暗号", func() -> void: copy_desk_code())
	code_top_row.add_child(_btn_copy_code)

	_btn_pass_phone = _make_button("递给 TA 拆封", func() -> void: enter_pass_phone_mode())
	code_top_row.add_child(_btn_pass_phone)

	var code_import_row := HBoxContainer.new()
	code_import_row.add_theme_constant_override("separation", 8)
	code_vbox.add_child(code_import_row)

	_import_code_edit = LineEdit.new()
	_import_code_edit.placeholder_text = "输入朋友留下的灯号（如 DESK-XXXX）"
	_import_code_edit.max_length = 16
	_import_code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_import_code_edit.focus_mode = Control.FOCUS_ALL
	_import_code_edit.text_submitted.connect(func(txt: String) -> void: import_desk_code(txt))
	code_import_row.add_child(_import_code_edit)

	_btn_import_code = _make_button("点亮看看", func() -> void: import_desk_code(_import_code_edit.text))
	code_import_row.add_child(_btn_import_code)

	_decoded_info_lbl = Label.new()
	_decoded_info_lbl.text = "把这盏桌灯留给朋友，不会带走你的手账内容。"
	_decoded_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	code_vbox.add_child(_decoded_info_lbl)

	# 温和反馈行
	_toast_lbl = Label.new()
	_toast_lbl.text = ""
	_toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	outer_vbox.add_child(_toast_lbl)

	# 底部固定终幕双出口
	var footer_row := HBoxContainer.new()
	footer_row.add_theme_constant_override("separation", 12)
	outer_vbox.add_child(footer_row)

	_btn_linger_desk = _make_button("把回执放回桌面", _on_linger_on_desk_pressed)
	_btn_linger_desk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_row.add_child(_btn_linger_desk)

	_btn_close_journal = _make_button(_tr("finale.close_journal", "合上手账"), _on_close_journal_pressed)
	_btn_close_journal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_row.add_child(_btn_close_journal)


func _build_pass_phone_overlay(parent: Control) -> void:
	_pass_phone_overlay = CenterContainer.new()
	_pass_phone_overlay.name = "PassPhoneWaxOverlay"
	_pass_phone_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pass_phone_overlay.visible = false
	parent.add_child(_pass_phone_overlay)

	_envelope_card = PanelContainer.new()
	_envelope_card.custom_minimum_size = Vector2(720, 460)
	_pass_phone_overlay.add_child(_envelope_card)

	var env_vbox := VBoxContainer.new()
	env_vbox.add_theme_constant_override("separation", 14)
	_envelope_card.add_child(env_vbox)

	_lock_notice_lbl = Label.new()
	_lock_notice_lbl.text = "手账已锁定防窥 · 这里只放着留给你的一张短笺"
	_lock_notice_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	env_vbox.add_child(_lock_notice_lbl)

	# 阶段 A：未拆封信封 + 朱砂火漆印
	_sealed_stage_box = VBoxContainer.new()
	_sealed_stage_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_sealed_stage_box.add_theme_constant_override("separation", 12)
	env_vbox.add_child(_sealed_stage_box)

	_envelope_art = _EnvelopeSealArt.new()
	_envelope_art.seal_texture = _tex_wax_seal
	_envelope_art.gui_input.connect(_on_envelope_seal_gui_input)
	_sealed_stage_box.add_child(_envelope_art)

	_swipe_hint_lbl = Label.new()
	_swipe_hint_lbl.text = "向右轻划拆开火漆，或轻点下方拆封"
	_swipe_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sealed_stage_box.add_child(_swipe_hint_lbl)

	var tap_row := HBoxContainer.new()
	tap_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_sealed_stage_box.add_child(tap_row)

	_btn_tap_unseal = _make_button("轻点拆开火漆封", unseal_wax_envelope)
	tap_row.add_child(_btn_tap_unseal)

	# 阶段 B：已拆封温暖短笺与明信片回执（绝不暴露手账历史）
	_unsealed_stage_box = VBoxContainer.new()
	_unsealed_stage_box.visible = false
	_unsealed_stage_box.add_theme_constant_override("separation", 14)
	env_vbox.add_child(_unsealed_stage_box)

	var card_split := HBoxContainer.new()
	card_split.add_theme_constant_override("separation", 18)
	card_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_unsealed_stage_box.add_child(card_split)

	var thumb_aspect := AspectRatioContainer.new()
	thumb_aspect.ratio = float(POSTCARD_SIZE.x) / float(POSTCARD_SIZE.y)
	thumb_aspect.custom_minimum_size = Vector2(180, 240)
	card_split.add_child(thumb_aspect)

	_recipient_thumb_rect = TextureRect.new()
	_recipient_thumb_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_recipient_thumb_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if _postcard_vp != null:
		_recipient_thumb_rect.texture = _postcard_vp.get_texture()
	thumb_aspect.add_child(_recipient_thumb_rect)

	var note_col := VBoxContainer.new()
	note_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note_col.alignment = BoxContainer.ALIGNMENT_CENTER
	note_col.add_theme_constant_override("separation", 12)
	card_split.add_child(note_col)

	_recipient_note_lbl = Label.new()
	_recipient_note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_col.add_child(_recipient_note_lbl)

	_recipient_date_lbl = Label.new()
	_recipient_date_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	note_col.add_child(_recipient_date_lbl)

	var rec_btn_row := HBoxContainer.new()
	rec_btn_row.alignment = BoxContainer.ALIGNMENT_END
	rec_btn_row.add_theme_constant_override("separation", 10)
	note_col.add_child(rec_btn_row)

	_btn_recipient_copy = _make_button("收下这句话（复制文本）", func() -> void: copy_plain_text())
	rec_btn_row.add_child(_btn_recipient_copy)

	var bottom_rule := _ThermalPerfBar.new()
	bottom_rule.show_diamond = false
	env_vbox.add_child(bottom_rule)

	var return_row := HBoxContainer.new()
	return_row.alignment = BoxContainer.ALIGNMENT_CENTER
	env_vbox.add_child(return_row)

	_btn_exit_pass_phone = _make_button("把手机交还桌主 · 返回终幕", exit_pass_phone_mode)
	return_row.add_child(_btn_exit_pass_phone)


func _make_button(label_text: String, callback: Callable) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.custom_minimum_size = Vector2(0, 42)
	btn.pressed.connect(callback)
	return btn


# ==============================================================================
# SubViewport 1024×1360 无水印拍立得/热敏棉纸明信片高清离线渲染
# ==============================================================================

func _render_postcard_viewport() -> void:
	if _postcard_vp == null:
		return
	for child: Node in _postcard_vp.get_children():
		_postcard_vp.remove_child(child)
		child.free()

	var paper_col: Color = ArtPaletteTokens.COTTON_PAPER
	var ink_col := Color("26211D")
	var muted_col := Color("5C4738")
	var brass_col := Color("B89B6A")
	var cinnabar_col: Color = ArtPaletteTokens.CINNABAR

	var root := Control.new()
	root.position = Vector2.ZERO
	root.size = Vector2(POSTCARD_SIZE)
	_postcard_vp.add_child(root)

	var bg := ColorRect.new()
	bg.color = paper_col
	bg.size = Vector2(POSTCARD_SIZE)
	root.add_child(bg)

	if _tex_paper_tile != null:
		var grain := TextureRect.new()
		grain.texture = _tex_paper_tile
		grain.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		grain.stretch_mode = TextureRect.STRETCH_TILE
		grain.size = Vector2(POSTCARD_SIZE)
		grain.modulate = Color(1.0, 1.0, 1.0, 0.22)
		root.add_child(grain)

	# 细线黄铜双层纸卡描边
	var card_frame := Panel.new()
	card_frame.position = Vector2(36, 36)
	card_frame.size = Vector2(952, 1288)
	var frame_sb := StyleBoxFlat.new()
	frame_sb.bg_color = Color(1.0, 0.985, 0.955, 0.55)
	frame_sb.border_color = brass_col
	frame_sb.set_border_width_all(2)
	frame_sb.set_corner_radius_all(10)
	card_frame.add_theme_stylebox_override("panel", frame_sb)
	root.add_child(card_frame)

	# 顶部复古热敏齿孔细线
	var top_perf := _ThermalPerfBar.new()
	top_perf.show_diamond = false
	top_perf.rule_color = brass_col
	top_perf.position = Vector2(68, 52)
	top_perf.size = Vector2(888, 16)
	root.add_child(top_perf)

	# 拍立得晨光新芽画幅框（安全融接 polaroid_04_morning_sprout.png）
	var photo_mount := Panel.new()
	photo_mount.position = Vector2(92, 84)
	photo_mount.size = Vector2(840, 616)
	photo_mount.clip_contents = true
	var mount_sb := StyleBoxFlat.new()
	mount_sb.bg_color = Color("FCF8F0")
	mount_sb.border_color = Color(brass_col, 0.68)
	mount_sb.set_border_width_all(2)
	mount_sb.set_corner_radius_all(6)
	mount_sb.shadow_color = Color(0.15, 0.10, 0.07, 0.12)
	mount_sb.shadow_size = 10
	mount_sb.shadow_offset = Vector2(0, 4)
	photo_mount.add_theme_stylebox_override("panel", mount_sb)
	root.add_child(photo_mount)

	if _tex_polaroid != null:
		var photo := TextureRect.new()
		photo.texture = _tex_polaroid
		photo.position = Vector2(22, 22)
		photo.size = Vector2(796, 572)
		photo.clip_contents = true
		photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		photo_mount.add_child(photo)
	else:
		var fallback_sky := ColorRect.new()
		fallback_sky.color = ArtPaletteTokens.color(_phase_id, "bg", Color("9FB4BA")).lerp(paper_col, 0.42)
		fallback_sky.position = Vector2(22, 22)
		fallback_sky.size = Vector2(796, 572)
		photo_mount.add_child(fallback_sky)

	# 右上角柔和邮戳纹样（postmark_stamp.png，严格零文字水印）
	if _tex_postmark != null:
		var stamp := TextureRect.new()
		stamp.texture = _tex_postmark
		stamp.position = Vector2(728, 56)
		stamp.size = Vector2(196, 196)
		stamp.pivot_offset = Vector2(98, 98)
		stamp.rotation = 0.11
		stamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stamp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		stamp.modulate = Color(0.76, 0.30, 0.22, 0.66)
		root.add_child(stamp)

	# 中段黄铜菱形分割线
	var mid_rule := _ThermalPerfBar.new()
	mid_rule.rule_color = brass_col
	mid_rule.accent_color = cinnabar_col
	mid_rule.position = Vector2(92, 722)
	mid_rule.size = Vector2(840, 22)
	root.add_child(mid_rule)

	# 核心玩家净句（绝对零游戏标题、零手账字样、零广告水印）
	var clean_sentence: String = get_export_plain_text()
	var main_lbl := Label.new()
	main_lbl.text = clean_sentence
	main_lbl.position = Vector2(96, 764)
	main_lbl.size = Vector2(832, 220)
	main_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	main_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	if _font_main != null:
		main_lbl.add_theme_font_override("font", _font_main)
	main_lbl.add_theme_font_size_override("font_size", 40)
	main_lbl.add_theme_color_override("font_color", ink_col)
	main_lbl.add_theme_constant_override("line_spacing", 12)
	root.add_child(main_lbl)

	# 本局留下的最多三条真实短句回响（同样严格过无水印清洗）
	var y_cursor: float = 1008.0
	var max_trio: int = mini(_trio_kept_lines.size(), 3)
	for i: int in range(max_trio):
		var line_txt: String = _sanitize_zero_watermark(_trio_kept_lines[i]).strip_edges()
		if line_txt.is_empty():
			continue
		var item_lbl := Label.new()
		item_lbl.text = "·  " + line_txt
		item_lbl.position = Vector2(104, y_cursor)
		item_lbl.size = Vector2(816, 62)
		item_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if _font_main != null:
			item_lbl.add_theme_font_override("font", _font_main)
		item_lbl.add_theme_font_size_override("font_size", 25)
		item_lbl.add_theme_color_override("font_color", muted_col)
		root.add_child(item_lbl)
		y_cursor += 68.0

	# 可选极淡日期微戳（仅显示纯数字日期 YYYY.MM.DD，关闭时完全不渲染）
	if _include_date_stamp:
		var dt: Dictionary = Time.get_date_dict_from_system()
		var date_lbl := Label.new()
		date_lbl.text = "%04d.%02d.%02d" % [
			int(dt.get("year", 2026)),
			int(dt.get("month", 12)),
			int(dt.get("day", 26)),
		]
		date_lbl.position = Vector2(620, 1258)
		date_lbl.size = Vector2(304, 38)
		date_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if _font_main != null:
			date_lbl.add_theme_font_override("font", _font_main)
		date_lbl.add_theme_font_size_override("font_size", 23)
		date_lbl.add_theme_color_override("font_color", Color(muted_col, 0.62))
		root.add_child(date_lbl)

	_postcard_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _bake_headless_fallback_image() -> Image:
	var img: Image = Image.create(POSTCARD_SIZE.x, POSTCARD_SIZE.y, false, Image.FORMAT_RGBA8)
	img.fill(ArtPaletteTokens.COTTON_PAPER)
	var border_col := Color("B89B6A")
	img.fill_rect(Rect2i(36, 36, 952, 2), border_col)
	img.fill_rect(Rect2i(36, 1322, 952, 2), border_col)
	img.fill_rect(Rect2i(36, 36, 2, 1288), border_col)
	img.fill_rect(Rect2i(986, 36, 2, 1288), border_col)
	if _tex_polaroid != null:
		var p_img: Image = _tex_polaroid.get_image()
		if p_img != null and not p_img.is_empty():
			var copy_img: Image = p_img.duplicate() as Image
			copy_img.convert(Image.FORMAT_RGBA8)
			copy_img.resize(796, 572, Image.INTERPOLATE_BILINEAR)
			img.blit_rect(copy_img, Rect2i(0, 0, 796, 572), Vector2i(114, 106))
	return img


# ==============================================================================
# 主题样式与 WCAG AAA/AA 对比度自适应
# ==============================================================================

func _apply_visual_theme() -> void:
	_update_safe_area_margins()
	if ResourceLoader.exists("res://scripts/ui/editorial_theme.gd"):
		var theme_res: Resource = load("res://scripts/ui/editorial_theme.gd")
		if theme_res is Script:
			var ts: Script = theme_res as Script
			if ts.has_method("apply_to_control"):
				ts.call("apply_to_control", self, {
					"font_scale": _font_scale,
					"high_contrast": _high_contrast,
					"phase_id": _phase_id,
				})
			elif ts.has_method("build_theme"):
				var built: Variant = ts.call("build_theme", _font_scale, _high_contrast, _phase_id)
				if built is Theme:
					theme = built as Theme

	var paper_bg: Color = Color("FAF6EE") if _high_contrast else ArtPaletteTokens.COTTON_PAPER
	var sub_paper_bg: Color = Color("F2ECE0") if _high_contrast else Color("EFE7D8")
	var ink_col: Color = Color("141210") if _high_contrast else Color("26211D")
	var sub_ink_col: Color = Color("241D17") if _high_contrast else ArtPaletteTokens.WALNUT
	var brass_col: Color = Color("5E4933") if _high_contrast else Color("8C7355")
	var cinnabar_col: Color = Color("992719") if _high_contrast else ArtPaletteTokens.CINNABAR

	if _backdrop != null:
		_backdrop.color = Color(0.05, 0.07, 0.09, 0.94) if _high_contrast else Color(0.08, 0.11, 0.15, 0.76)

	var border_w: int = 2 if _high_contrast else 1
	if _folio_panel != null:
		_folio_panel.add_theme_stylebox_override("panel", _make_card_style(paper_bg, brass_col, border_w, 22))
	if _envelope_card != null:
		_envelope_card.add_theme_stylebox_override("panel", _make_card_style(paper_bg, brass_col, border_w + 1, 26))
	if _live_quote_panel != null:
		_live_quote_panel.add_theme_stylebox_override("panel", _make_card_style(sub_paper_bg, Color(brass_col, 0.65), border_w, 14))
	if _desk_code_box != null:
		_desk_code_box.add_theme_stylebox_override("panel", _make_card_style(sub_paper_bg, Color(brass_col, 0.75), border_w, 14))
	if _preview_frame != null:
		var pf_sb := _make_card_style(paper_bg, brass_col, border_w + 1, 4)
		pf_sb.shadow_color = Color(0.05, 0.04, 0.03, 0.36)
		pf_sb.shadow_size = 16
		pf_sb.shadow_offset = Vector2(0, 6)
		_preview_frame.add_theme_stylebox_override("panel", pf_sb)

	_style_label(_preview_caption_lbl, 14, Color("F7F1E5"))
	_style_label(_eyebrow_lbl, 14, cinnabar_col)
	_style_label(_title_lbl, 24, ink_col)
	_style_label(_live_quote_lbl, 19, ink_col)
	_style_label(_opt_in_lbl, 14, sub_ink_col)
	_style_label(_desk_code_badge_lbl, 17, ink_col)
	_style_label(_decoded_info_lbl, 14, sub_ink_col)
	_style_label(_toast_lbl, 15, cinnabar_col)
	_style_label(_lock_notice_lbl, 15, sub_ink_col)
	_style_label(_swipe_hint_lbl, 17, ink_col)
	_style_label(_recipient_note_lbl, 22, ink_col)
	_style_label(_recipient_date_lbl, 15, sub_ink_col)

	_style_primary_button(_btn_save_png, cinnabar_col)
	_style_primary_button(_btn_close_journal, cinnabar_col)
	_style_primary_button(_btn_tap_unseal, cinnabar_col)
	_style_primary_button(_btn_recipient_copy, cinnabar_col)

	_style_secondary_button(_btn_copy_text, paper_bg, ink_col, brass_col)
	_style_secondary_button(_btn_apply_edit, paper_bg, ink_col, brass_col)
	_style_secondary_button(_btn_clear_edit, paper_bg, sub_ink_col, brass_col)
	_style_secondary_button(_btn_copy_code, paper_bg, ink_col, brass_col)
	_style_secondary_button(_btn_pass_phone, paper_bg, cinnabar_col, cinnabar_col)
	_style_secondary_button(_btn_import_code, paper_bg, ink_col, brass_col)
	_style_secondary_button(_btn_linger_desk, paper_bg, ink_col, brass_col)
	_style_secondary_button(_btn_exit_pass_phone, paper_bg, ink_col, brass_col)

	for chk: CheckBox in [_chk_date_stamp, _chk_low_pressure]:
		if chk != null:
			if _font_main != null:
				chk.add_theme_font_override("font", _font_main)
			chk.add_theme_font_size_override("font_size", _scaled_px(15))
			chk.add_theme_color_override("font_color", ink_col)
			chk.add_theme_color_override("font_pressed_color", ink_col)
			chk.add_theme_color_override("font_hover_color", ink_col)
			chk.add_theme_color_override("font_focus_color", ink_col)

	for le: LineEdit in [_custom_edit, _import_code_edit]:
		if le != null:
			if _font_main != null:
				le.add_theme_font_override("font", _font_main)
			le.add_theme_font_size_override("font_size", _scaled_px(15))
			le.add_theme_color_override("font_color", ink_col)
			le.add_theme_color_override("font_placeholder_color", Color(sub_ink_col, 0.72))
			le.add_theme_color_override("caret_color", cinnabar_col)
			le.add_theme_stylebox_override("normal", _make_card_style(Color("FDFBF6"), brass_col, border_w, 10))
			le.add_theme_stylebox_override("focus", _make_card_style(Color("FFFFFF"), cinnabar_col, 2, 10))

	_refresh_track_buttons()


func _refresh_track_buttons() -> void:
	var paper_bg: Color = Color("FAF6EE") if _high_contrast else ArtPaletteTokens.COTTON_PAPER
	var ink_col: Color = Color("141210") if _high_contrast else Color("26211D")
	var brass_col: Color = Color("5E4933") if _high_contrast else Color("8C7355")
	var cinnabar_col: Color = Color("992719") if _high_contrast else ArtPaletteTokens.CINNABAR
	if _current_track == TRACK_SOMEONE:
		_style_primary_button(_btn_track_someone, cinnabar_col)
		_style_secondary_button(_btn_track_self, paper_bg, ink_col, brass_col)
	else:
		_style_secondary_button(_btn_track_someone, paper_bg, ink_col, brass_col)
		_style_primary_button(_btn_track_self, cinnabar_col)


func _make_card_style(bg: Color, border: Color, border_px: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_px)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(float(pad))
	return sb


func _style_label(lbl: Label, base_px: int, col: Color) -> void:
	if lbl == null:
		return
	if _font_main != null:
		lbl.add_theme_font_override("font", _font_main)
	lbl.add_theme_font_size_override("font_size", _scaled_px(base_px))
	lbl.add_theme_color_override("font_color", col)


func _style_primary_button(btn: Button, cinnabar: Color) -> void:
	if btn == null:
		return
	var text_col := Color("FAF6EE")
	if _font_main != null:
		btn.add_theme_font_override("font", _font_main)
	btn.add_theme_font_size_override("font_size", _scaled_px(16))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_focus_color", text_col)
	btn.add_theme_stylebox_override("normal", _make_card_style(cinnabar, Color("7D2217"), 1, 10))
	btn.add_theme_stylebox_override("hover", _make_card_style(cinnabar.lightened(0.08), Color("F2BE5A"), 1, 10))
	btn.add_theme_stylebox_override("pressed", _make_card_style(cinnabar.darkened(0.14), Color("6E1D14"), 1, 10))
	btn.add_theme_stylebox_override("focus", _make_card_style(cinnabar, Color("F2BE5A"), 2, 10))


func _style_secondary_button(btn: Button, bg: Color, fg: Color, border: Color) -> void:
	if btn == null:
		return
	if _font_main != null:
		btn.add_theme_font_override("font", _font_main)
	btn.add_theme_font_size_override("font_size", _scaled_px(15))
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_focus_color", fg)
	btn.add_theme_stylebox_override("normal", _make_card_style(bg, border, 1, 10))
	btn.add_theme_stylebox_override("hover", _make_card_style(bg.darkened(0.04), border.darkened(0.15), 1, 10))
	btn.add_theme_stylebox_override("pressed", _make_card_style(bg.darkened(0.09), border.darkened(0.25), 1, 10))
	btn.add_theme_stylebox_override("focus", _make_card_style(bg, ArtPaletteTokens.CINNABAR, 2, 10))


func _scaled_px(base_px: int) -> int:
	return maxi(12, int(round(float(base_px) * clampf(_font_scale, 1.0, 1.35))))


func _update_safe_area_margins() -> void:
	if _safe_margin == null:
		return
	var pad_l: int = 28
	var pad_r: int = 28
	var pad_t: int = 20
	var pad_b: int = 20
	if is_inside_tree() and get_window() != null and DisplayServer.get_name() != "headless":
		var win_sz: Vector2i = get_window().size
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		if win_sz.x > 0 and win_sz.y > 0 and safe.size.x > 0 and safe.size.y > 0:
			var sx: float = 1280.0 / float(win_sz.x)
			var sy: float = 720.0 / float(win_sz.y)
			pad_l = maxi(pad_l, int(round(float(maxi(0, safe.position.x)) * sx)) + 16)
			pad_t = maxi(pad_t, int(round(float(maxi(0, safe.position.y)) * sy)) + 14)
			var right_gap: int = maxi(0, win_sz.x - (safe.position.x + safe.size.x))
			var bottom_gap: int = maxi(0, win_sz.y - (safe.position.y + safe.size.y))
			pad_r = maxi(pad_r, int(round(float(right_gap) * sx)) + 16)
			pad_b = maxi(pad_b, int(round(float(bottom_gap) * sy)) + 14)
	_safe_margin.add_theme_constant_override("margin_left", pad_l)
	_safe_margin.add_theme_constant_override("margin_right", pad_r)
	_safe_margin.add_theme_constant_override("margin_top", pad_t)
	_safe_margin.add_theme_constant_override("margin_bottom", pad_b)


# ==============================================================================
# 20-bit Crockford Base32 + CRC-8 (0x07) DESK-XXXX 编解码与兼容桥接
# ==============================================================================

func _init_codec() -> void:
	_codec_instance = null
	var codec_path := "res://scripts/mechanics/desk_code_codec.gd"
	if ResourceLoader.exists(codec_path):
		var res: Resource = load(codec_path)
		if res is Script:
			var sc: Script = res as Script
			if sc.can_instantiate():
				var inst: Variant = sc.new()
				if inst is RefCounted:
					_codec_instance = inst as RefCounted


func _build_current_codec_payload() -> Dictionary:
	var e_idx: int = maxi(0, ENDING_ORDER.find(_ending_id))
	var lp_idx: int = maxi(0, LIFE_PACK_ORDER.find(_life_pack_id))
	var a_idx: int = maxi(0, ARC_ORDER.find(_arc_id))
	var ph_idx: int = maxi(0, LIGHT_PHASE_ORDER.find(_phase_id))
	return {
		"ending_idx": e_idx,
		"life_pack_idx": lp_idx,
		"arc_idx": a_idx,
		"light_phase_idx": ph_idx,
		"ending_id": _ending_id,
		"life_pack": _life_pack_id,
		"conflict_arc": _arc_id,
		"light_phase": _phase_id,
	}


func _encode_desk_code(payload: Dictionary) -> String:
	var codec_path := "res://scripts/mechanics/desk_code_codec.gd"
	if ResourceLoader.exists(codec_path):
		var res: Resource = load(codec_path)
		if res is Script and (res as Script).has_method("encode"):
			var out: Variant = (res as Script).call("encode", payload)
			var out_str: String = str(out).strip_edges()
			if out_str.begins_with("DESK-") and out_str.length() == 9:
				return out_str
	return _fallback_encode_desk_code(payload)


func _decode_desk_code(code_raw: String) -> Dictionary:
	var codec_path := "res://scripts/mechanics/desk_code_codec.gd"
	if ResourceLoader.exists(codec_path):
		var res: Resource = load(codec_path)
		if res is Script and (res as Script).has_method("decode"):
			var out: Variant = (res as Script).call("decode", code_raw)
			if typeof(out) == TYPE_DICTIONARY:
				return out as Dictionary
	return _fallback_decode_desk_code(code_raw)


static func _fallback_encode_desk_code(payload: Dictionary) -> String:
	var e_idx: int = clampi(int(payload.get("ending_idx", 0)), 0, 7)
	var lp_idx: int = clampi(int(payload.get("life_pack_idx", 0)), 0, 7)
	var a_idx: int = clampi(int(payload.get("arc_idx", 0)), 0, 7)
	var ph_idx: int = clampi(int(payload.get("light_phase_idx", 0)), 0, 7)
	var payload12: int = ((e_idx & 0x7) << 9) | ((lp_idx & 0x7) << 6) | ((a_idx & 0x7) << 3) | (ph_idx & 0x7)
	var data := PackedByteArray([(payload12 >> 8) & 0xFF, payload12 & 0xFF])
	var crc: int = _fallback_crc8(data)
	var packed20: int = (payload12 << 8) | (crc & 0xFF)
	var chars := ""
	for shift: int in [15, 10, 5, 0]:
		var idx: int = (packed20 >> shift) & 0x1F
		chars += CROCKFORD_ALPHABET.substr(idx, 1)
	return "DESK-" + chars


static func _fallback_decode_desk_code(code_raw: String) -> Dictionary:
	var compact := ""
	for i: int in range(code_raw.length()):
		var ch: String = code_raw.substr(i, 1).to_upper()
		if ch == " " or ch == "\t" or ch == "\n" or ch == "\r" or ch == "-":
			continue
		if ch == "O":
			ch = "0"
		elif ch == "I" or ch == "L":
			ch = "1"
		compact += ch

	if not compact.begins_with("DESK") or compact.length() != 8:
		return {"ok": false, "error": "invalid_format"}

	var body: String = compact.substr(4, 4)
	var packed20: int = 0
	for i: int in range(4):
		var c: String = body.substr(i, 1)
		var val: int = CROCKFORD_ALPHABET.find(c)
		if val < 0:
			return {"ok": false, "error": "invalid_format"}
		packed20 = (packed20 << 5) | val

	var payload12: int = (packed20 >> 8) & 0xFFF
	var recv_crc: int = packed20 & 0xFF
	var data := PackedByteArray([(payload12 >> 8) & 0xFF, payload12 & 0xFF])
	var want_crc: int = _fallback_crc8(data)
	if recv_crc != want_crc:
		return {"ok": false, "error": "crc_mismatch"}

	return {
		"ok": true,
		"code": "DESK-" + body,
		"ending_idx": (payload12 >> 9) & 0x7,
		"life_pack_idx": (payload12 >> 6) & 0x7,
		"arc_idx": (payload12 >> 3) & 0x7,
		"light_phase_idx": payload12 & 0x7,
		"crc8": recv_crc,
	}


static func _fallback_crc8(data: PackedByteArray) -> int:
	var crc: int = 0
	for b: int in data:
		crc ^= (b & 0xFF)
		for _bit: int in range(8):
			if (crc & 0x80) != 0:
				crc = ((crc << 1) ^ 0x07) & 0xFF
			else:
				crc = (crc << 1) & 0xFF
	return crc


# ==============================================================================
# 数据归集、Stage 0 危机过滤、手势与事件回调
# ==============================================================================

func _ingest_summary(summary: Dictionary) -> void:
	var ledger: Node = _get_soul_ledger()
	var soul_state: Dictionary = {}
	if ledger != null and ledger.get("state") != null:
		var st_dom: Variant = ledger.get("state")
		if st_dom is Object and (st_dom as Object).has_method("get_state"):
			var raw_st: Variant = (st_dom as Object).call("get_state")
			if typeof(raw_st) == TYPE_DICTIONARY:
				soul_state = raw_st as Dictionary

	if summary.has("quit_on_close"):
		quit_tree_on_close = bool(summary.get("quit_on_close", false))
	var run_mode: String = str(summary.get("run_mode", ""))
	if run_mode.is_empty() and soul_state.has("active_slot_id"):
		if str(soul_state.get("active_slot_id", "")) == "p0_showcase":
			run_mode = "p0_showcase"
	_is_p0_mode = (run_mode == "p0_showcase") or bool(summary.get("is_p0", false))

	var p_raw: String = str(summary.get("pronoun", _pronoun)).strip_edges()
	if p_raw in ["TA", "她", "他"]:
		_pronoun = p_raw

	if summary.has("ending_id") or summary.has("variant_id"):
		var eid: String = str(summary.get("ending_id", summary.get("variant_id", _ending_id)))
		if ENDING_TITLES_ZH.has(eid):
			_ending_id = eid
	elif not soul_state.is_empty() and ResourceLoader.exists("res://scripts/domain/safety_guardrails.gd"):
		var sg_res: Resource = load("res://scripts/domain/safety_guardrails.gd")
		if sg_res is Script and (sg_res as Script).has_method("resolve_ending"):
			var resolved: Variant = (sg_res as Script).call("resolve_ending", soul_state, {})
			if typeof(resolved) == TYPE_DICTIONARY:
				var rd: Dictionary = resolved as Dictionary
				var rid: String = str(rd.get("ending_id", _ending_id))
				if ENDING_TITLES_ZH.has(rid):
					_ending_id = rid

	if summary.has("life_pack"):
		var lp: String = str(summary.get("life_pack", _life_pack_id))
		if lp in LIFE_PACK_ORDER:
			_life_pack_id = lp
	if summary.has("conflict_arc"):
		var arc: String = str(summary.get("conflict_arc", _arc_id))
		if arc in ARC_ORDER:
			_arc_id = arc
	if summary.has("light_phase"):
		var ph: String = str(summary.get("light_phase", _phase_id))
		if ph in LIGHT_PHASE_ORDER:
			_phase_id = ph

	# 提取玩家真实落笔句与三条留存记忆
	var collected_kept: Array[String] = []
	var entries_arr: Array = []
	if summary.has("entries") and typeof(summary["entries"]) == TYPE_ARRAY:
		entries_arr = summary["entries"] as Array
	elif not soul_state.is_empty():
		var slots_v: Variant = soul_state.get("slots", {})
		var active_id: String = str(soul_state.get("active_slot_id", "slot_1"))
		if typeof(slots_v) == TYPE_DICTIONARY and (slots_v as Dictionary).has(active_id):
			var slot_d: Dictionary = (slots_v as Dictionary)[active_id] as Dictionary
			var pa: Dictionary = slot_d.get("player_action", {}) as Dictionary
			if typeof(pa.get("entries", null)) == TYPE_ARRAY:
				entries_arr = pa["entries"] as Array

	for item: Variant in entries_arr:
		if typeof(item) == TYPE_DICTIONARY:
			var ed: Dictionary = item as Dictionary
			var kept_v: Variant = ed.get("kept_segments", [])
			if typeof(kept_v) == TYPE_ARRAY:
				var joined := ""
				for seg: Variant in (kept_v as Array):
					joined += str(seg)
				joined = _sanitize_zero_watermark(joined).strip_edges()
				if not joined.is_empty():
					collected_kept.append(joined)
			elif ed.has("kept"):
				var legacy_k: String = _sanitize_zero_watermark(str(ed.get("kept", ""))).strip_edges()
				if not legacy_k.is_empty():
					collected_kept.append(legacy_k)

	if summary.has("kept_lines") and typeof(summary["kept_lines"]) == TYPE_ARRAY:
		collected_kept.clear()
		for raw_line: Variant in (summary["kept_lines"] as Array):
			var clean_l: String = _sanitize_zero_watermark(str(raw_line)).strip_edges()
			if not clean_l.is_empty():
				collected_kept.append(clean_l)

	if not collected_kept.is_empty():
		_trio_kept_lines.clear()
		var start_idx: int = maxi(0, collected_kept.size() - 3)
		for idx: int in range(start_idx, collected_kept.size()):
			_trio_kept_lines.append(collected_kept[idx])
		_base_someone_text = collected_kept[collected_kept.size() - 1]

	for s_key: String in ["someone_text", "clean_text", "final_sentence", "act3_text"]:
		if summary.has(s_key):
			var cand: String = _sanitize_zero_watermark(str(summary.get(s_key, ""))).strip_edges()
			if not cand.is_empty():
				_base_someone_text = cand
				break

	for self_key: String in ["self_text", "morning_note"]:
		if summary.has(self_key):
			var cand_self: String = _sanitize_zero_watermark(str(summary.get(self_key, ""))).strip_edges()
			if not cand_self.is_empty():
				_base_self_text = cand_self
				break

	if _do_not_prompt_reconcile:
		_base_someone_text = _filter_reconcile_text(_base_someone_text, summary)

	# 根据平权结局默认高亮最温和贴合的轨道（玩家可随时一键切换）
	if _ending_id in ["END_SELF_CARE_ANCHOR", "END_FOLDED_DRAWER", "END_FIRM_BOUNDARY"]:
		_current_track = TRACK_SELF
	else:
		_current_track = TRACK_SOMEONE


func _filter_reconcile_text(text: String, summary: Dictionary) -> String:
	if ResourceLoader.exists("res://scripts/domain/safety_guardrails.gd"):
		var sg_res: Resource = load("res://scripts/domain/safety_guardrails.gd")
		if sg_res is Script and (sg_res as Script).has_method("apply_reconcile_filter"):
			var item := {
				"text": text,
				"topic": str(summary.get("topic", "")),
				"reconcile_safe": bool(summary.get("reconcile_safe", true)),
			}
			var filtered: Variant = (sg_res as Script).call(
				"apply_reconcile_filter",
				item,
				{"do_not_prompt_reconcile": true},
				{}
			)
			if typeof(filtered) == TYPE_DICTIONARY:
				return str((filtered as Dictionary).get("text", text))
	return text


func _run_crisis_gate(input_text: String) -> Dictionary:
	var cleaned: String = input_text.strip_edges()
	if cleaned.is_empty():
		return {"triggered": false, "ephemeral_only": true}

	if ResourceLoader.exists("res://scripts/domain/safety_guardrails.gd"):
		var sg_res: Resource = load("res://scripts/domain/safety_guardrails.gd")
		if sg_res is Script and (sg_res as Script).has_method("evaluate_crisis_gate"):
			var out: Variant = (sg_res as Script).call("evaluate_crisis_gate", cleaned, {})
			if typeof(out) == TYPE_DICTIONARY:
				return out as Dictionary

	var normalized: String = cleaned
	for w: String in FALLBACK_CRISIS_WHITELIST:
		normalized = normalized.replace(w, "")
	normalized = normalized.strip_edges()
	if normalized.is_empty():
		return {"triggered": false, "ephemeral_only": true}
	for kw: String in FALLBACK_CRISIS_KEYWORDS:
		if normalized.find(kw) != -1:
			return {
				"triggered": true,
				"ephemeral_only": true,
				"never_persist": true,
				"matched_rule": kw,
			}
	return {"triggered": false, "ephemeral_only": true}


func _sanitize_zero_watermark(raw_text: String) -> String:
	var s: String = raw_text.replace("字不听话", "").replace("字 不 听 话", "")
	s = s.replace("私人手账", "").replace("私 人 手 账", "").replace("爱意回执单", "")
	return s.strip_edges()


func _recompute_desk_code() -> void:
	generate_desk_code(_build_current_codec_payload())


func _refresh_all_views() -> void:
	if _eyebrow_lbl != null:
		var ph_mood: String = str(POETIC_PHASE_MOODS.get(_phase_id, "晨光"))
		var end_mood: String = str(POETIC_ENDING_MOODS.get(_ending_id, "留给明早的自己"))
		_eyebrow_lbl.text = "%s · %s" % [ph_mood, end_mood]
	if _title_lbl != null:
		_title_lbl.text = _tr("finale.title_p0", "《这几晚，留下来的三样东西》") if _is_p0_mode else _tr("finale.title_v1", "《二十五天，留下来的三样东西》")
	if _btn_pass_phone != null:
		_btn_pass_phone.text = "递给 %s 拆封" % _pronoun
	if _desk_code_badge_lbl != null:
		_desk_code_badge_lbl.text = "桌灯暗号  %s" % _current_desk_code
	_refresh_track_buttons()
	_refresh_live_quote_and_postcard()
	_refresh_pass_phone_view()


func _refresh_live_quote_and_postcard() -> void:
	var clean_text: String = get_export_plain_text()
	if _live_quote_lbl != null:
		_live_quote_lbl.text = clean_text
	if _recipient_note_lbl != null:
		_recipient_note_lbl.text = clean_text
	if _recipient_date_lbl != null:
		if _include_date_stamp:
			var dt: Dictionary = Time.get_date_dict_from_system()
			_recipient_date_lbl.text = "%04d.%02d.%02d" % [
				int(dt.get("year", 2026)),
				int(dt.get("month", 12)),
				int(dt.get("day", 26)),
			]
			_recipient_date_lbl.visible = true
		else:
			_recipient_date_lbl.visible = false
	_render_postcard_viewport()


func _refresh_pass_phone_view() -> void:
	if _main_split != null:
		_main_split.visible = not _pass_phone_active
	if _pass_phone_overlay != null:
		_pass_phone_overlay.visible = _pass_phone_active
	if not _pass_phone_active:
		return
	if _sealed_stage_box != null:
		_sealed_stage_box.visible = not _seal_unsealed
	if _unsealed_stage_box != null:
		_unsealed_stage_box.visible = _seal_unsealed
	if _envelope_art != null:
		_envelope_art.swipe_ratio = _seal_swipe_progress
		_envelope_art.queue_redraw()
	if _swipe_hint_lbl != null:
		if _tap_replace_drag:
			_swipe_hint_lbl.text = "轻点下方即可拆开火漆"
		else:
			_swipe_hint_lbl.text = "向右轻划拆开火漆，或轻点下方拆封"


func _on_envelope_seal_gui_input(event: InputEvent) -> void:
	if not _pass_phone_active or _seal_unsealed:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if _tap_replace_drag:
					unseal_wax_envelope()
					return
				_swipe_dragging = true
				_swipe_last_x = mb.position.x
			else:
				_swipe_dragging = false
	elif event is InputEventMouseMotion and _swipe_dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var dx: float = mm.position.x - _swipe_last_x
		_swipe_last_x = mm.position.x
		if dx > 0.0:
			update_wax_swipe(dx / SWIPE_UNSEAL_THRESHOLD_PX)
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			if _tap_replace_drag:
				unseal_wax_envelope()
				return
			_swipe_dragging = true
			_swipe_last_x = st.position.x
		else:
			_swipe_dragging = false
	elif event is InputEventScreenDrag and _swipe_dragging:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		var sdx: float = sd.position.x - _swipe_last_x
		_swipe_last_x = sd.position.x
		if sdx > 0.0:
			update_wax_swipe(sdx / SWIPE_UNSEAL_THRESHOLD_PX)


func _on_custom_edit_submitted(submitted_text: String) -> void:
	_apply_custom_edit_text(submitted_text)


func _on_apply_custom_edit_pressed() -> void:
	if _custom_edit == null:
		return
	_apply_custom_edit_text(_custom_edit.text)


func _apply_custom_edit_text(raw_text: String) -> void:
	var trimmed: String = raw_text.strip_edges()
	if trimmed.is_empty():
		_custom_opt_in_text = ""
		_refresh_live_quote_and_postcard()
		_show_toast("已恢复使用本局原句。", false)
		return
	var gate: Dictionary = evaluate_custom_text(trimmed)
	if bool(gate.get("triggered", false)):
		return
	_custom_opt_in_text = _sanitize_zero_watermark(trimmed)
	_play_ui_sfx("FOLEY_PEN_STRIKE_COMMIT")
	_refresh_live_quote_and_postcard()
	_show_toast("已将这句话填入明信片纸面。", false)


func _on_clear_custom_edit_pressed() -> void:
	_custom_opt_in_text = ""
	if _custom_edit != null:
		_custom_edit.text = ""
	_play_ui_sfx("UI_BUTTON_WOOD_CLICK")
	_refresh_live_quote_and_postcard()
	_show_toast("已还原为本局原句。", false)


func _on_date_stamp_toggled(pressed: bool) -> void:
	_include_date_stamp = pressed
	_play_ui_sfx("UI_BUTTON_WOOD_CLICK")
	_refresh_live_quote_and_postcard()


func _on_low_pressure_toggled(pressed: bool) -> void:
	_include_low_pressure_suffix = pressed
	_play_ui_sfx("UI_BUTTON_WOOD_CLICK")
	_refresh_live_quote_and_postcard()


func _on_save_png_pressed() -> void:
	await save_postcard_png()


func _on_linger_on_desk_pressed() -> void:
	if _pass_phone_active:
		exit_pass_phone_mode()
	_play_ui_sfx("FOLEY_PAPER_FOLD_CREASE")
	linger_on_desk_requested.emit()


func _on_close_journal_pressed() -> void:
	if _pass_phone_active:
		exit_pass_phone_mode()
	_play_ui_sfx("FOLEY_DESK_DRAWER_CLOSE")
	var ledger: Node = _get_soul_ledger()
	if ledger != null and ledger.has_method("prepare_shutdown"):
		ledger.call("prepare_shutdown")
	close_journal_exit_requested.emit()
	if quit_tree_on_close and is_inside_tree() and get_tree() != null:
		get_tree().quit()


func _show_toast(msg: String, is_alert: bool = false) -> void:
	if _toast_lbl == null:
		return
	_toast_lbl.text = msg
	var col: Color = ArtPaletteTokens.CINNABAR if is_alert else Color("4E3828")
	if _high_contrast:
		col = Color("8C1F14") if is_alert else Color("141210")
	_toast_lbl.add_theme_color_override("font_color", col)


# ==============================================================================
# 资源安全加载、Autoload 访问与 EventBus 零泄漏解绑
# ==============================================================================

func _load_locale() -> void:
	_locale = FALLBACK_LOCALE.duplicate()
	var loc_path := "res://data/localization_zh.json"
	if not FileAccess.file_exists(loc_path):
		return
	var f: FileAccess = FileAccess.open(loc_path, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		var root_d: Dictionary = parsed as Dictionary
		var strings_v: Variant = root_d.get("strings", {})
		if typeof(strings_v) == TYPE_DICTIONARY:
			var sd: Dictionary = strings_v as Dictionary
			for k: Variant in sd.keys():
				_locale[str(k)] = str(sd[k])


func _tr(key: String, fallback: String) -> String:
	return str(_locale.get(key, fallback))


func _load_assets() -> void:
	var font_path := "res://assets/fonts/PaperDesk.ttf"
	if ResourceLoader.exists(font_path):
		var fres: Resource = load(font_path)
		if fres is Font:
			_font_main = fres as Font

	_tex_paper_tile = _safe_load_texture([
		"res://assets/textures/editorial_2d/paper_cotton_tile.png",
	])
	_tex_polaroid = _safe_load_texture([
		"res://assets/textures/editorial_2d/polaroid_04_morning_sprout.png",
		"res://assets/textures/editorial_2d/polaroid_04_morning_sprout_framed.png",
	])
	_tex_postmark = _safe_load_texture([
		"res://assets/textures/editorial_2d/postmark_stamp_alpha.png",
		"res://assets/textures/editorial_2d/postmark_stamp.png",
	])
	_tex_wax_seal = _safe_load_texture([
		"res://assets/textures/editorial_2d/wax_seal_emblem_alpha.png",
		"res://assets/textures/editorial_2d/wax_seal_emblem.png",
	])


func _safe_load_texture(paths: Array[String]) -> Texture2D:
	for p: String in paths:
		var can_use_loader: bool = ResourceLoader.exists(p)
		if can_use_loader and FileAccess.file_exists(p + ".import"):
			var imp_txt: String = FileAccess.get_file_as_string(p + ".import")
			if imp_txt.find("valid=false") != -1:
				can_use_loader = false
		if can_use_loader:
			var res: Resource = load(p)
			if res is Texture2D:
				return res as Texture2D
		if FileAccess.file_exists(p):
			var raw_bytes: PackedByteArray = FileAccess.get_file_as_bytes(p)
			if not raw_bytes.is_empty():
				var raw_img := Image.new()
				if raw_img.load_png_from_buffer(raw_bytes) == OK and not raw_img.is_empty():
					return ImageTexture.create_from_image(raw_img)
	return null


func _sync_settings_from_ledger() -> void:
	var ledger: Node = _get_soul_ledger()
	if ledger == null or ledger.get("settings") == null:
		return
	var s_dom: Variant = ledger.get("settings")
	if s_dom is Object and (s_dom as Object).has_method("get_all"):
		var raw: Variant = (s_dom as Object).call("get_all")
		if typeof(raw) == TYPE_DICTIONARY:
			_apply_settings_dict(raw as Dictionary)


func _apply_settings_dict(settings: Dictionary) -> void:
	_font_scale = clampf(float(settings.get("font_scale", _font_scale)), 1.0, 1.35)
	_high_contrast = bool(settings.get("high_contrast", _high_contrast))
	_reduced_motion = bool(settings.get("reduced_motion", _reduced_motion))
	_tap_replace_drag = bool(settings.get("tap_replace_drag", _tap_replace_drag))
	_do_not_prompt_reconcile = bool(settings.get("do_not_prompt_reconcile", _do_not_prompt_reconcile))


func _connect_event_bus() -> void:
	var bus: Node = _get_event_bus()
	if bus == null:
		return
	if bus.has_signal("settings_changed") and not bus.is_connected("settings_changed", _on_bus_settings_changed):
		bus.connect("settings_changed", _on_bus_settings_changed)
	if bus.has_signal("light_phase_changed") and not bus.is_connected("light_phase_changed", _on_bus_light_phase_changed):
		bus.connect("light_phase_changed", _on_bus_light_phase_changed)


func _disconnect_event_bus() -> void:
	var bus: Node = _get_event_bus()
	if bus == null:
		return
	if bus.has_signal("settings_changed") and bus.is_connected("settings_changed", _on_bus_settings_changed):
		bus.disconnect("settings_changed", _on_bus_settings_changed)
	if bus.has_signal("light_phase_changed") and bus.is_connected("light_phase_changed", _on_bus_light_phase_changed):
		bus.disconnect("light_phase_changed", _on_bus_light_phase_changed)


func _on_bus_settings_changed(settings: Dictionary) -> void:
	_apply_settings_dict(settings)
	_apply_visual_theme()
	_refresh_pass_phone_view()


func _on_bus_light_phase_changed(phase: String, _duration: float) -> void:
	if phase in LIGHT_PHASE_ORDER:
		_phase_id = phase
		_recompute_desk_code()
		_apply_visual_theme()


func _get_event_bus() -> Node:
	return get_node_or_null("/root/EventBus") if is_inside_tree() else null


func _get_soul_ledger() -> Node:
	return get_node_or_null("/root/SoulLedger") if is_inside_tree() else null


func _play_ui_sfx(cue_id: String) -> void:
	if not is_inside_tree():
		return
	var audio: Node = get_node_or_null("/root/AudioDirector")
	if audio == null:
		return
	if audio.has_method("play_cue"):
		audio.call("play_cue", cue_id)
	elif audio.has_method("play"):
		audio.call("play", cue_id)


static func _build_timestamp_slug() -> String:
	var dt: Dictionary = Time.get_datetime_dict_from_system()
	return "%04d%02d%02d_%02d%02d%02d" % [
		int(dt.get("year", 2026)),
		int(dt.get("month", 12)),
		int(dt.get("day", 26)),
		int(dt.get("hour", 12)),
		int(dt.get("minute", 0)),
		int(dt.get("second", 0)),
	]
