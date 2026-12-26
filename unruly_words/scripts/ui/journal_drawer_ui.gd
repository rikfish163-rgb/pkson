class_name JournalDrawerUI
extends Control
## 侧滑白盒 soul.md 活页手账抽屉（v8.0.6）。
## 审美标杆：Florence × Assemble with Care × Unpacking × Strange Horticulture
## 手工暖棉纸 (#F7F1E5)、胡桃墨色 (#26211D / #4E3828)、细黄铜装订线 (#B89B6A / #8C7355)、朱砂印泥 (#B33727)。

signal inspect_prop_requested(prop_id: String, quadrant: String, entry_id: String)
signal drawer_opened()
signal drawer_closed()
signal entry_deleted(entry_id: String, affected_props: Array)
signal pass_phone_lock_blocked()

const TAB_ENTRIES: int = 0
const TAB_WHITEBOX: int = 1
const TAB_BOUNDARIES: int = 2

const FONT_PATH: String = "res://assets/fonts/PaperDesk.ttf"
const ENDPAPER_TEX_PATH: String = "res://assets/textures/editorial_2d/journal_endpaper_art.png"
const POSTMARK_TEX_PATH: String = "res://assets/textures/editorial_2d/postmark_stamp_alpha.png"
const EDITORIAL_THEME_PATH: String = "res://scripts/ui/editorial_theme.gd"
const LOCALIZATION_PATH: String = "res://data/localization_zh.json"
const PROPS_CATALOG_PATH: String = "res://data/props_catalog.json"
const SOUL_MD_USER_PATH: String = "user://soul.md"

const VALID_QUADRANTS: Array[String] = [
	"QUAD_DESK",
	"QUAD_WINDOW",
	"QUAD_KITCHEN_CORNER",
	"QUAD_SHELF",
]

const QUAD_CAMERA_MAP: Dictionary = {
	"QUAD_DESK": "CAM_DESK_EDIT",
	"QUAD_WINDOW": "CAM_WINDOW_GAZE",
	"QUAD_KITCHEN_CORNER": "CAM_KITCHEN_CORNER",
	"QUAD_SHELF": "CAM_SHELF_DISPLAY",
}

const QUAD_LABEL_FALLBACK: Dictionary = {
	"QUAD_DESK": "书桌",
	"QUAD_WINDOW": "雨窗",
	"QUAD_KITCHEN_CORNER": "餐角",
	"QUAD_SHELF": "陈列架",
}

const COLUMN_ORDER: Array[String] = [
	"self_care",
	"being_loved",
	"loving_others",
]

const TOPIC_LABELS_ZH: Dictionary = {
	"origin_family": "原生家庭",
	"work": "职场与学业",
	"medical": "医疗与身体",
	"general": "日常通用",
	"self_care": "自我照料",
}

const RULE_LABELS_ZH: Dictionary = {
	"do_not_prompt_reconcile": "不提示原生家庭和解",
}

const PROP_STATE_LABELS_ZH: Dictionary = {
	"default": "安静原位",
	"neutral_idle": "安静原位",
	"cold_oily": "放凉的面",
	"warm_double_egg": "热面与荷包蛋",
	"rinsed_clean": "洗净沥干",
	"rinsed_water_mark": "留着水痕",
	"half_soup_warm": "留了半碗热汤",
	"paired_empty_bowl": "并排空碗",
	"screen_lit_down": "反扣微亮",
	"screen_off_quiet": "反扣熄屏",
	"draft_folded": "草稿暂折",
	"cold_water": "凉水",
	"warm_tea": "温水在侧",
	"rinsed_coaster": "杯垫干爽",
	"unwritten": "空白便签",
	"inked_curled": "落笔微卷",
	"taped_border": "贴稳边角",
	"filament_dim": "微光",
	"warm_halo": "暖光常亮",
	"sealed_wrapper": "未拆纸封",
	"opened_beside_bowl": "搁在碗边",
	"unfolded": "展开信笺",
	"amber_sealed": "琥珀蜡封",
	"drawer_kept": "收进抽屉",
	"folded_away": "折好收起",
	"warm_meal_delivered": "门边热饭",
	"blank": "空白磁贴",
	"potato_shred_note": "夹着家常菜谱",
	"closed_tape": "未拆纸盒",
	"opened_shared": "揭开分享",
	"sealed_jar": "封口玻璃罐",
	"opened_side_dish": "佐餐小菜",
	"dormant_soil": "安静盆土",
	"single_leaf": "冒出新芽",
	"morning_dew_twin_leaf": "晨露双叶",
	"heavy_rain": "夜雨玻璃",
	"fog_corner": "擦开雾角",
	"clear_morning": "雨霁晨光",
	"ticking_late": "深夜走针",
	"morning_soft": "轻声晨铃",
	"facing_away": "背对书桌",
	"facing_desk_with_water": "转向书桌与清水",
	"fogged_empty": "微雾空框",
	"warm_snapshot_mounted": "夹着暖色街景",
	"pocketed": "收在口袋",
	"resting_on_shelf": "搁在架上",
	"alert_red": "心率提醒中",
	"resting_face_down": "摘下面朝下",
	"blank_corner": "空着联系人栏",
	"penciled_friend_name": "铅笔写下朋友名字",
	"empty_box": "空草稿盒",
	"folded_drafts_stored": "收着暂存折纸",
	"single_volume": "单册书卷",
	"stacked_codex": "叠放的生活切片",
}

const FALLBACK_STRINGS: Dictionary = {
	"hud.close": "合上",
	"hud.quad_desk": "书桌",
	"hud.quad_window": "雨窗",
	"hud.quad_kitchen": "餐角",
	"hud.quad_shelf": "陈列架",
	"journal.tab_entries": "活页记录",
	"journal.tab_whitebox": "soul.md 白盒",
	"journal.tab_boundaries": "边界与陈列",
	"journal.col_self": "没有把自己丢下",
	"journal.col_other": "有人为我留过位置",
	"journal.col_mutual": "我也想留一点位置",
	"journal.delete_entry": "抹去这一页",
	"journal.copy_path": "复制路径",
	"journal.whitebox_notice": "未记录你的犹豫时长、反向拖回次数或任何心理评估标签。",
	"journal.delete_confirm_title": "确认抹去这一页？",
	"journal.delete_confirm_body": "将从 soul_state.json、soul.md、桌面 3D 物件及本地未发送回执中彻底移除，不留副本。",
	"journal.delete_confirm_yes": "确认抹去",
	"journal.delete_confirm_no": "取消",
	"journal.save_error": "本地保存未成功，已保留原记录未作改动。",
	"settings.do_not_prompt_reconcile": "不提示原生家庭和解（do_not_prompt_reconcile）",
	"settings.do_not_prompt_reconcile_desc": "开启后，本局与后续节点不再出现原生家庭和解提示。",
}

@export var enable_shortcut_j: bool = false

var _strings: Dictionary = FALLBACK_STRINGS.duplicate()
var _props_catalog: Dictionary = {}
var _paper_font: Font = null
var _mono_font: Font = null
var _endpaper_tex: Texture2D = null
var _postmark_tex: Texture2D = null

var _font_scale: float = 1.0
var _high_contrast: bool = false
var _reduced_motion: bool = false
var _colorblind_dual: bool = false
var _do_not_prompt_reconcile: bool = false
var _light_phase: String = "lamp"

var _is_open: bool = false
var _pass_phone_locked: bool = false
var _active_tab: int = TAB_ENTRIES
var _active_column_filter: String = "all"
var _pending_delete_entry_id: String = ""
var _updating_reconcile_toggle: bool = false

var _mock_slot_override: Dictionary = {}
var _has_mock_slot_override: bool = false
var _force_read_only: bool = false

var _slide_tween: Tween = null
var _toast_tween: Tween = null
var _lock_pulse_tween: Tween = null
var _connected_bus: Node = null

# UI Node references
var _scrim: ColorRect
var _drawer_sheet: PanelContainer
var _endpaper_rect: TextureRect
var _endpaper_fallback: _EndpaperWatermark
var _brass_spine: _BrassBindingSpine
var _content_margin: MarginContainer
var _title_label: Label
var _slot_badge_label: Label
var _readonly_badge: PanelContainer
var _readonly_label: Label
var _close_btn: Button

var _tab_buttons: Array[Button] = []
var _tab_pages: Array[Control] = []

# Tab 1: Loose-leaf entries
var _filter_buttons: Dictionary = {}
var _entries_scroll: ScrollContainer
var _entries_root_vbox: VBoxContainer

# Tab 2: soul.md whitebox
var _whitebox_notice_card: PanelContainer
var _whitebox_notice_label: Label
var _whitebox_path_label: Label
var _copy_path_btn: Button
var _copy_toast_label: Label
var _whitebox_editor: TextEdit

# Tab 3: Boundaries & Props
var _boundaries_scroll: ScrollContainer
var _boundaries_vbox: VBoxContainer
var _reconcile_check: CheckButton
var _reconcile_desc_label: Label
var _safety_list_vbox: VBoxContainer
var _closed_list_vbox: VBoxContainer
var _props_list_vbox: VBoxContainer

# 5-step hard-delete confirmation overlay
var _confirm_overlay: ColorRect
var _confirm_card: PanelContainer
var _confirm_title_label: Label
var _confirm_entry_tag_label: Label
var _confirm_body_label: Label
var _confirm_error_label: Label
var _confirm_cancel_btn: Button
var _confirm_yes_btn: Button

# Pass-phone anti-peek lock notice pill
var _lock_pill: PanelContainer
var _lock_pill_label: Label


class _BrassBindingSpine extends Control:
	var high_contrast: bool = false

	func _draw() -> void:
		var h: float = size.y
		if h <= 4.0:
			return
		var outer_brass: Color = Color("8C7355") if high_contrast else Color("B89B6A")
		var inner_brass: Color = Color("6E573D") if high_contrast else Color("8C7355")
		var shadow_col: Color = Color(0.15, 0.12, 0.10, 0.14)
		draw_line(Vector2(2.0, 0.0), Vector2(2.0, h), shadow_col, 3.0)
		draw_line(Vector2(1.0, 0.0), Vector2(1.0, h), outer_brass, 1.5)
		draw_line(Vector2(11.0, 14.0), Vector2(11.0, h - 14.0), Color(inner_brass.r, inner_brass.g, inner_brass.b, 0.55), 1.0)

		var ring_count: int = 5
		var span: float = maxf(h - 120.0, 80.0)
		var start_y: float = (h - span) * 0.5
		for i: int in range(ring_count):
			var ry: float = start_y + span * (float(i) / float(maxi(ring_count - 1, 1)))
			draw_circle(Vector2(11.0, ry), 4.5, Color(0.15, 0.13, 0.11, 0.16))
			draw_arc(Vector2(11.0, ry), 4.2, 0.0, TAU, 20, inner_brass, 1.4)
			draw_line(Vector2(0.0, ry - 1.5), Vector2(9.0, ry - 1.5), outer_brass, 1.4)
			draw_line(Vector2(0.0, ry + 1.5), Vector2(9.0, ry + 1.5), inner_brass, 1.2)


class _EndpaperWatermark extends Control:
	var ink_tint: Color = Color(0.55, 0.45, 0.33, 0.06)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 16.0 or h <= 16.0:
			return
		var step: float = 34.0
		var y: float = 48.0
		while y < h - 24.0:
			draw_line(Vector2(28.0, y), Vector2(w - 24.0, y), ink_tint, 1.0)
			y += step
		var corner_c: Vector2 = Vector2(w - 56.0, h - 56.0)
		draw_arc(corner_c, 36.0, 0.0, TAU, 32, Color(ink_tint.r, ink_tint.g, ink_tint.b, ink_tint.a * 1.4), 1.1)
		draw_arc(corner_c, 26.0, 0.0, TAU, 24, ink_tint, 1.0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE

	if _drawer_sheet == null:
		_load_static_resources()
		_sync_initial_settings()
		_build_ui()
	_apply_visual_style()
	_connect_event_bus()

	if not resized.is_connected(_on_self_resized):
		resized.connect(_on_self_resized)

	_layout_drawer(true)
	refresh_entries()
	_set_closed_visual_state()


func _exit_tree() -> void:
	_kill_tween(_slide_tween)
	_kill_tween(_toast_tween)
	_kill_tween(_lock_pulse_tween)
	_slide_tween = null
	_toast_tween = null
	_lock_pulse_tween = null
	_disconnect_event_bus()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_evt: InputEventKey = event as InputEventKey
	if not key_evt.pressed or key_evt.echo:
		return

	if key_evt.keycode == KEY_ESCAPE:
		if _confirm_overlay != null and _confirm_overlay.visible:
			_dismiss_delete_confirm()
			accept_event()
			return
		if _is_open:
			close_drawer()
			accept_event()
			return

	if enable_shortcut_j and key_evt.keycode == KEY_J:
		toggle_drawer()
		accept_event()


# ==============================================================================
# Public API
# ==============================================================================

func open_drawer() -> void:
	if _pass_phone_locked:
		_pulse_pass_phone_lock_notice()
		pass_phone_lock_blocked.emit()
		return
	if _drawer_sheet == null:
		return

	var was_open: bool = _is_open
	_is_open = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_scrim.visible = true
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_drawer_sheet.visible = true

	refresh_entries()
	_layout_drawer(false)

	_kill_tween(_slide_tween)
	var target_left: float = -_compute_drawer_width()
	if _reduced_motion:
		_drawer_sheet.offset_left = target_left
		_drawer_sheet.offset_right = 0.0
		_scrim.modulate.a = 1.0
	else:
		if not was_open:
			_scrim.modulate.a = 0.0
		_slide_tween = create_tween()
		_slide_tween.set_parallel(true)
		_slide_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_slide_tween.tween_property(_drawer_sheet, "offset_left", target_left, 0.25)
		_slide_tween.tween_property(_drawer_sheet, "offset_right", 0.0, 0.25)
		_slide_tween.tween_property(_scrim, "modulate:a", 1.0, 0.20)

	if not was_open:
		_play_ui_cue("UI_JOURNAL_OPEN")
		if _close_btn != null and is_inside_tree():
			_close_btn.grab_focus()
		drawer_opened.emit()


func close_drawer() -> void:
	_dismiss_delete_confirm()
	if not _is_open:
		_set_closed_visual_state()
		return

	_is_open = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _scrim != null:
		_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_kill_tween(_slide_tween)
	var w: float = _compute_drawer_width()
	if _drawer_sheet == null or _reduced_motion or not is_inside_tree():
		_set_closed_visual_state()
	else:
		_slide_tween = create_tween()
		_slide_tween.set_parallel(true)
		_slide_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_slide_tween.tween_property(_drawer_sheet, "offset_left", 24.0, 0.20)
		_slide_tween.tween_property(_drawer_sheet, "offset_right", w + 24.0, 0.20)
		_slide_tween.tween_property(_scrim, "modulate:a", 0.0, 0.18)
		_slide_tween.chain().tween_callback(func() -> void:
			if not _is_open:
				_set_closed_visual_state()
		)

	_play_ui_cue("FOLEY_DESK_DRAWER_CLOSE")
	drawer_closed.emit()


func toggle_drawer() -> void:
	if _pass_phone_locked:
		_pulse_pass_phone_lock_notice()
		pass_phone_lock_blocked.emit()
		return
	if _is_open:
		close_drawer()
	else:
		open_drawer()


func is_drawer_open() -> bool:
	return _is_open


func set_pass_phone_locked(locked: bool) -> void:
	_pass_phone_locked = locked
	if _pass_phone_locked:
		_dismiss_delete_confirm()
		if _is_open:
			close_drawer()
		else:
			_set_closed_visual_state()
		if _lock_pill != null:
			_lock_pill.visible = true
			_lock_pill.modulate.a = 1.0
			_lock_pill_label.text = "递手机拆封中 · 私人手账已暂锁防窥"
	else:
		_kill_tween(_lock_pulse_tween)
		if _lock_pill != null:
			_lock_pill.visible = false


func is_pass_phone_locked() -> bool:
	return _pass_phone_locked


func select_tab(tab_index: int) -> void:
	_active_tab = clampi(tab_index, TAB_ENTRIES, TAB_BOUNDARIES)
	for i: int in range(_tab_pages.size()):
		_tab_pages[i].visible = (i == _active_tab)
	_style_tab_buttons()


func apply_settings(settings_dict: Dictionary) -> void:
	if settings_dict.has("font_scale"):
		var fs: float = float(settings_dict.get("font_scale", 1.0))
		if fs >= 1.30:
			_font_scale = 1.35
		elif fs >= 1.15:
			_font_scale = 1.2
		else:
			_font_scale = 1.0
	if settings_dict.has("high_contrast"):
		_high_contrast = bool(settings_dict.get("high_contrast", false))
	if settings_dict.has("reduced_motion"):
		_reduced_motion = bool(settings_dict.get("reduced_motion", false))
	if settings_dict.has("colorblind_dual_encoding"):
		_colorblind_dual = bool(settings_dict.get("colorblind_dual_encoding", false))
	if settings_dict.has("do_not_prompt_reconcile"):
		_do_not_prompt_reconcile = bool(settings_dict.get("do_not_prompt_reconcile", false))

	if _drawer_sheet != null:
		_apply_visual_style()
		_layout_drawer(not _is_open)
		refresh_entries()


func set_light_phase(phase_id: String) -> void:
	if phase_id in ArtPaletteTokens.PHASES:
		_light_phase = phase_id
		if _drawer_sheet != null:
			_apply_visual_style()
			refresh_entries()


func set_mock_slot_data(slot_dict: Dictionary, read_only: bool = false) -> void:
	_mock_slot_override = slot_dict.duplicate(true)
	_has_mock_slot_override = true
	_force_read_only = read_only
	refresh_entries()


func clear_mock_slot_data() -> void:
	_mock_slot_override.clear()
	_has_mock_slot_override = false
	_force_read_only = false
	refresh_entries()


func refresh_entries() -> void:
	if _drawer_sheet == null:
		return

	var slot_id: String = _get_active_slot_id()
	var slot_data: Dictionary = _get_active_slot_data()
	var read_only: bool = _is_read_only_mode()
	var day_num: int = clampi(int(slot_data.get("calendar_day", 1)), 1, 25)

	_slot_badge_label.text = "%s · Day %d" % [_format_slot_label(slot_id), day_num]
	_readonly_badge.visible = read_only
	_readonly_label.text = "只读回看"

	_rebuild_entries_tab(slot_data, read_only)
	_rebuild_whitebox_tab(slot_id, slot_data)
	_rebuild_boundaries_tab(slot_data, read_only)


# ==============================================================================
# Resource & Autoload Helpers (Safe dynamic loading & offline FileAccess)
# ==============================================================================

func _load_static_resources() -> void:
	if ResourceLoader.exists(FONT_PATH):
		var loaded_font: Resource = load(FONT_PATH)
		if loaded_font is Font:
			_paper_font = loaded_font as Font

	var sys_mono: SystemFont = SystemFont.new()
	sys_mono.font_names = PackedStringArray([
		"JetBrains Mono",
		"Cascadia Mono",
		"Noto Sans Mono CJK SC",
		"Source Han Sans SC",
		"DejaVu Sans Mono",
		"monospace",
	])
	if _paper_font != null:
		sys_mono.fallbacks = [_paper_font]
	_mono_font = sys_mono

	if ResourceLoader.exists(ENDPAPER_TEX_PATH):
		var loaded_endpaper: Resource = load(ENDPAPER_TEX_PATH)
		if loaded_endpaper is Texture2D:
			_endpaper_tex = loaded_endpaper as Texture2D

	if ResourceLoader.exists(POSTMARK_TEX_PATH):
		var loaded_postmark: Resource = load(POSTMARK_TEX_PATH)
		if loaded_postmark is Texture2D:
			_postmark_tex = loaded_postmark as Texture2D

	_load_localization_json()
	_load_props_catalog_json()


func _load_localization_json() -> void:
	_strings = FALLBACK_STRINGS.duplicate()
	if not FileAccess.file_exists(LOCALIZATION_PATH):
		return
	var f: FileAccess = FileAccess.open(LOCALIZATION_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var root_dict: Dictionary = parsed as Dictionary
	var str_block: Variant = root_dict.get("strings", {})
	if typeof(str_block) == TYPE_DICTIONARY:
		var sdict: Dictionary = str_block as Dictionary
		for k: Variant in sdict.keys():
			_strings[str(k)] = str(sdict[k])


func _load_props_catalog_json() -> void:
	_props_catalog.clear()
	if not FileAccess.file_exists(PROPS_CATALOG_PATH):
		return
	var f: FileAccess = FileAccess.open(PROPS_CATALOG_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var root_dict: Dictionary = parsed as Dictionary
	var props_raw: Variant = root_dict.get("props", {})
	if typeof(props_raw) == TYPE_DICTIONARY:
		_props_catalog = (props_raw as Dictionary).duplicate(true)


func _tr_key(key: String, fallback: String = "") -> String:
	if _strings.has(key):
		return str(_strings[key])
	if FALLBACK_STRINGS.has(key):
		return str(FALLBACK_STRINGS[key])
	return fallback if not fallback.is_empty() else key


func _get_event_bus() -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/EventBus")


func _get_soul_ledger() -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/SoulLedger")


func _get_audio_director() -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/AudioDirector")


func _play_ui_cue(cue_id: String) -> void:
	var audio: Node = _get_audio_director()
	if audio == null:
		return
	if audio.has_method("play_cue"):
		audio.call("play_cue", cue_id)
	elif audio.has_method("play"):
		audio.call("play", cue_id)


func _sync_initial_settings() -> void:
	var ledger: Node = _get_soul_ledger()
	if ledger == null:
		return
	var settings_dom: Variant = ledger.get("settings")
	if settings_dom is Object and (settings_dom as Object).has_method("get_all"):
		var all_cfg: Variant = (settings_dom as Object).call("get_all")
		if typeof(all_cfg) == TYPE_DICTIONARY:
			apply_settings(all_cfg as Dictionary)


func _connect_event_bus() -> void:
	_disconnect_event_bus()
	var bus: Node = _get_event_bus()
	if bus == null:
		return
	_connected_bus = bus
	if bus.has_signal("entry_recorded") and not bus.is_connected("entry_recorded", _on_bus_entry_recorded):
		bus.connect("entry_recorded", _on_bus_entry_recorded)
	if bus.has_signal("entry_hard_deleted") and not bus.is_connected("entry_hard_deleted", _on_bus_entry_hard_deleted):
		bus.connect("entry_hard_deleted", _on_bus_entry_hard_deleted)
	if bus.has_signal("settings_changed") and not bus.is_connected("settings_changed", _on_bus_settings_changed):
		bus.connect("settings_changed", _on_bus_settings_changed)
	if bus.has_signal("light_phase_changed") and not bus.is_connected("light_phase_changed", _on_bus_light_phase_changed):
		bus.connect("light_phase_changed", _on_bus_light_phase_changed)
	if bus.has_signal("prop_state_changed") and not bus.is_connected("prop_state_changed", _on_bus_prop_state_changed):
		bus.connect("prop_state_changed", _on_bus_prop_state_changed)


func _disconnect_event_bus() -> void:
	if _connected_bus == null or not is_instance_valid(_connected_bus):
		_connected_bus = null
		return
	if _connected_bus.has_signal("entry_recorded") and _connected_bus.is_connected("entry_recorded", _on_bus_entry_recorded):
		_connected_bus.disconnect("entry_recorded", _on_bus_entry_recorded)
	if _connected_bus.has_signal("entry_hard_deleted") and _connected_bus.is_connected("entry_hard_deleted", _on_bus_entry_hard_deleted):
		_connected_bus.disconnect("entry_hard_deleted", _on_bus_entry_hard_deleted)
	if _connected_bus.has_signal("settings_changed") and _connected_bus.is_connected("settings_changed", _on_bus_settings_changed):
		_connected_bus.disconnect("settings_changed", _on_bus_settings_changed)
	if _connected_bus.has_signal("light_phase_changed") and _connected_bus.is_connected("light_phase_changed", _on_bus_light_phase_changed):
		_connected_bus.disconnect("light_phase_changed", _on_bus_light_phase_changed)
	if _connected_bus.has_signal("prop_state_changed") and _connected_bus.is_connected("prop_state_changed", _on_bus_prop_state_changed):
		_connected_bus.disconnect("prop_state_changed", _on_bus_prop_state_changed)
	_connected_bus = null


func _on_bus_entry_recorded(_entry: Dictionary) -> void:
	refresh_entries()


func _on_bus_entry_hard_deleted(_entry_id: String, _state_epoch: int, _affected_props: Array) -> void:
	refresh_entries()


func _on_bus_settings_changed(settings_dict: Dictionary) -> void:
	apply_settings(settings_dict)


func _on_bus_light_phase_changed(phase: String, _duration: float) -> void:
	set_light_phase(phase)


func _on_bus_prop_state_changed(_prop_id: String, _state_name: String, _bound_entry_id: String) -> void:
	if _is_open:
		refresh_entries()


# ==============================================================================
# State Queries & Mutations (SoulLedger Safe Access)
# ==============================================================================

func _is_read_only_mode() -> bool:
	if _force_read_only:
		return true
	var ledger: Node = _get_soul_ledger()
	if ledger == null:
		return false
	if ledger.has_method("is_replay_mode") and bool(ledger.call("is_replay_mode")):
		return true
	var state_dom: Variant = ledger.get("state")
	if state_dom is Object and (state_dom as Object).has_method("is_read_only"):
		return bool((state_dom as Object).call("is_read_only"))
	return false


func _get_active_slot_id() -> String:
	if _has_mock_slot_override:
		return str(_mock_slot_override.get("slot_id", "slot_1"))
	var ledger: Node = _get_soul_ledger()
	if ledger == null:
		return "slot_1"
	if ledger.has_method("is_replay_mode") and bool(ledger.call("is_replay_mode")):
		if ledger.has_method("get_replay_snapshot"):
			var snap: Variant = ledger.call("get_replay_snapshot")
			if typeof(snap) == TYPE_DICTIONARY:
				return str((snap as Dictionary).get("slot_id", "slot_1"))
	var state_dom: Variant = ledger.get("state")
	if state_dom is Object and (state_dom as Object).has_method("get_active_slot_id"):
		return str((state_dom as Object).call("get_active_slot_id"))
	return "slot_1"


func _get_active_slot_data() -> Dictionary:
	if _has_mock_slot_override:
		return _mock_slot_override.duplicate(true)
	var ledger: Node = _get_soul_ledger()
	if ledger == null:
		return _empty_slot_fallback()
	if ledger.has_method("is_replay_mode") and bool(ledger.call("is_replay_mode")):
		if ledger.has_method("get_replay_snapshot"):
			var snap: Variant = ledger.call("get_replay_snapshot")
			if typeof(snap) == TYPE_DICTIONARY and not (snap as Dictionary).is_empty():
				return snap as Dictionary
	var state_dom: Variant = ledger.get("state")
	if state_dom is Object:
		var s_obj: Object = state_dom as Object
		var slot_id: String = "slot_1"
		if s_obj.has_method("get_active_slot_id"):
			slot_id = str(s_obj.call("get_active_slot_id"))
		if s_obj.has_method("get_slot"):
			var sl: Variant = s_obj.call("get_slot", slot_id)
			if typeof(sl) == TYPE_DICTIONARY and not (sl as Dictionary).is_empty():
				return sl as Dictionary
	return _empty_slot_fallback()


func _empty_slot_fallback() -> Dictionary:
	return {
		"run_mode": "v1_full",
		"state_epoch": 1,
		"calendar_day": 1,
		"current_node_id": "",
		"safety_boundaries": [],
		"story_fact": {
			"confirmed_facts": [],
			"counterpart_knows": [],
			"temporary_spaces": [],
			"closed_boundaries": [],
		},
		"player_action": {
			"entries": [],
			"withdrawn_drafts": [],
			"observed_kindness": [],
		},
		"room_props": {},
		"receipt_artifacts": [],
	}


func _compile_whitebox_markdown(slot_id: String, slot_data: Dictionary) -> String:
	var ledger: Node = _get_soul_ledger()
	if not _has_mock_slot_override and ledger != null:
		var is_replay: bool = ledger.has_method("is_replay_mode") and bool(ledger.call("is_replay_mode"))
		var state_dom: Variant = ledger.get("state")
		if not is_replay and state_dom is Object and (state_dom as Object).has_method("compile_soul_md"):
			return str((state_dom as Object).call("compile_soul_md", slot_id))

	var md: String = "# 字不听话\n\n> 由游戏单向生成，修改此文件不会影响存档。\n\n## 我划掉与留下的\n"
	if slot_data.is_empty():
		return md
	var pa: Dictionary = _as_dict(slot_data.get("player_action", {}))
	var sf: Dictionary = _as_dict(slot_data.get("story_fact", {}))
	var entries_arr: Array = _as_array(pa.get("entries", []))
	for raw_e: Variant in entries_arr:
		var e: Dictionary = _as_dict(raw_e)
		if e.is_empty():
			continue
		var eid: String = str(e.get("entry_id", ""))
		var day_val: int = int(e.get("day", 1))
		var struck_txt: String = _join_segments(e.get("struck_segments", []))
		var kept_txt: String = _join_segments(e.get("kept_segments", []))
		md += "\n### #%s · 第%d天\n- ~~%s~~\n- **%s**\n" % [eid, day_val, struck_txt, kept_txt]

	md += "\n## 已确认的事\n"
	for raw_f: Variant in _as_array(sf.get("confirmed_facts", [])):
		var f: Dictionary = _as_dict(raw_f)
		md += "- %s（#%s）\n" % [str(f.get("fact_id", "")), str(f.get("source_entry_id", ""))]
	for raw_ck: Variant in _as_array(sf.get("counterpart_knows", [])):
		var ck: Dictionary = _as_dict(raw_ck)
		md += "- %s 知道了 %s（#%s）\n" % [str(ck.get("target", "")), str(ck.get("fact_id", "")), str(ck.get("source_entry_id", ""))]

	md += "\n## 屋里的东西\n"
	var rprops: Dictionary = _as_dict(slot_data.get("room_props", {}))
	for pid_v: Variant in rprops.keys():
		var pid: String = str(pid_v)
		var pinfo: Dictionary = _as_dict(rprops[pid_v])
		md += "- %s：%s（#%s）\n" % [pid, str(pinfo.get("state", "default")), str(pinfo.get("bound_entry_id", ""))]

	md += "\n## 边界\n"
	for raw_b: Variant in _as_array(slot_data.get("safety_boundaries", [])):
		var b: Dictionary = _as_dict(raw_b)
		var suffix: String = "" if bool(b.get("enabled", true)) else "（已关闭）"
		md += "- %s：%s%s\n" % [str(b.get("topic", "")), str(b.get("rule", "")), suffix]
	for raw_cb: Variant in _as_array(sf.get("closed_boundaries", [])):
		var cb: Dictionary = _as_dict(raw_cb)
		md += "- 对 %s 关上了门（#%s）\n" % [str(cb.get("target", "")), str(cb.get("source_entry_id", ""))]
	for raw_ts: Variant in _as_array(sf.get("temporary_spaces", [])):
		var ts: Dictionary = _as_dict(raw_ts)
		md += "- 与 %s 的临时空间：%s（#%s）\n" % [str(ts.get("target", "")), str(ts.get("scope", "")), str(ts.get("source_entry_id", ""))]

	md += "\n## 没发出的话与看见的好\n"
	for raw_d: Variant in _as_array(pa.get("withdrawn_drafts", [])):
		var d: Dictionary = _as_dict(raw_d)
		md += "- %s（#%s）\n" % [str(d.get("text", "")), str(d.get("source_entry_id", ""))]
	for raw_k: Variant in _as_array(pa.get("observed_kindness", [])):
		var k: Dictionary = _as_dict(raw_k)
		md += "- %s：%s（#%s）\n" % [str(k.get("source", "")), str(k.get("fact", "")), str(k.get("source_entry_id", ""))]
	return md


func _resolve_soul_md_display_path() -> String:
	var user_dir: String = OS.get_user_data_dir()
	if not user_dir.is_empty():
		return user_dir.path_join("soul.md")
	return SOUL_MD_USER_PATH


# ==============================================================================
# UI Construction
# ==============================================================================

func _build_ui() -> void:
	_scrim = ColorRect.new()
	_scrim.name = "BackdropScrim"
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.color = Color(0.08, 0.11, 0.16, 0.36)
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scrim.gui_input.connect(_on_scrim_gui_input)
	add_child(_scrim)

	_drawer_sheet = PanelContainer.new()
	_drawer_sheet.name = "CottonDrawerSheet"
	_drawer_sheet.anchor_left = 1.0
	_drawer_sheet.anchor_right = 1.0
	_drawer_sheet.anchor_top = 0.0
	_drawer_sheet.anchor_bottom = 1.0
	_drawer_sheet.clip_contents = true
	_drawer_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_drawer_sheet)

	var overlay_stack: Control = Control.new()
	overlay_stack.name = "SheetBackgroundOverlay"
	overlay_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drawer_sheet.add_child(overlay_stack)

	_endpaper_fallback = _EndpaperWatermark.new()
	_endpaper_fallback.name = "EndpaperFallback"
	_endpaper_fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_endpaper_fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_stack.add_child(_endpaper_fallback)

	_endpaper_rect = TextureRect.new()
	_endpaper_rect.name = "EndpaperArt"
	_endpaper_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_endpaper_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_endpaper_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_endpaper_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_endpaper_rect.texture = _endpaper_tex
	_endpaper_rect.visible = (_endpaper_tex != null)
	overlay_stack.add_child(_endpaper_rect)

	_brass_spine = _BrassBindingSpine.new()
	_brass_spine.name = "BrassBindingSpine"
	_brass_spine.anchor_left = 0.0
	_brass_spine.anchor_right = 0.0
	_brass_spine.anchor_top = 0.0
	_brass_spine.anchor_bottom = 1.0
	_brass_spine.offset_left = 0.0
	_brass_spine.offset_right = 18.0
	_brass_spine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_stack.add_child(_brass_spine)

	_content_margin = MarginContainer.new()
	_content_margin.name = "SheetMargin"
	_content_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_drawer_sheet.add_child(_content_margin)

	var main_vbox: VBoxContainer = VBoxContainer.new()
	main_vbox.name = "MainVBox"
	main_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_theme_constant_override("separation", 10)
	_content_margin.add_child(main_vbox)

	_build_header(main_vbox)
	_build_tab_bar(main_vbox)

	var pages_host: Control = Control.new()
	pages_host.name = "TabPagesHost"
	pages_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(pages_host)

	var page_entries: Control = _build_entries_page()
	var page_whitebox: Control = _build_whitebox_page()
	var page_boundaries: Control = _build_boundaries_page()
	pages_host.add_child(page_entries)
	pages_host.add_child(page_whitebox)
	pages_host.add_child(page_boundaries)
	_tab_pages = [page_entries, page_whitebox, page_boundaries]

	_build_delete_confirm_overlay()
	_build_pass_phone_lock_pill()
	select_tab(TAB_ENTRIES)


func _build_header(parent_vbox: VBoxContainer) -> void:
	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.name = "HeaderRow"
	header_row.alignment = BoxContainer.ALIGNMENT_CENTER
	header_row.add_theme_constant_override("separation", 10)
	parent_vbox.add_child(header_row)

	if _postmark_tex != null:
		var stamp_icon: TextureRect = TextureRect.new()
		stamp_icon.texture = _postmark_tex
		stamp_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stamp_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		stamp_icon.custom_minimum_size = Vector2(28.0, 28.0)
		stamp_icon.modulate = Color(0.70, 0.22, 0.15, 0.72)
		stamp_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		header_row.add_child(stamp_icon)

	var title_col: VBoxContainer = VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 2)
	header_row.add_child(title_col)

	var title_line: HBoxContainer = HBoxContainer.new()
	title_line.add_theme_constant_override("separation", 8)
	title_col.add_child(title_line)

	_title_label = Label.new()
	_title_label.text = "soul.md · 活页手账"
	title_line.add_child(_title_label)

	_readonly_badge = PanelContainer.new()
	_readonly_badge.visible = false
	title_line.add_child(_readonly_badge)

	_readonly_label = Label.new()
	_readonly_label.text = "只读回看"
	_readonly_badge.add_child(_readonly_label)

	_slot_badge_label = Label.new()
	_slot_badge_label.text = "档案一 · Day 1"
	title_col.add_child(_slot_badge_label)

	_close_btn = Button.new()
	_close_btn.name = "CloseDrawerBtn"
	_close_btn.text = _tr_key("hud.close", "合上")
	_close_btn.focus_mode = Control.FOCUS_ALL
	_close_btn.custom_minimum_size = Vector2(68.0, 36.0)
	_close_btn.pressed.connect(func() -> void:
		_play_ui_cue("UI_BUTTON_WOOD_CLICK")
		close_drawer()
	)
	header_row.add_child(_close_btn)

	var brass_rule: ColorRect = ColorRect.new()
	brass_rule.custom_minimum_size = Vector2(0.0, 1.0)
	brass_rule.color = Color(0.72, 0.61, 0.42, 0.65)
	brass_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent_vbox.add_child(brass_rule)


func _build_tab_bar(parent_vbox: VBoxContainer) -> void:
	var tab_row: HBoxContainer = HBoxContainer.new()
	tab_row.name = "LooseLeafTabs"
	tab_row.add_theme_constant_override("separation", 6)
	parent_vbox.add_child(tab_row)

	_tab_buttons.clear()
	var tab_specs: Array = [
		[TAB_ENTRIES, _tr_key("journal.tab_entries", "活页记录")],
		[TAB_WHITEBOX, _tr_key("journal.tab_whitebox", "soul.md 白盒")],
		[TAB_BOUNDARIES, _tr_key("journal.tab_boundaries", "边界与陈列")],
	]
	for spec: Variant in tab_specs:
		var pair: Array = spec as Array
		var idx: int = int(pair[0])
		var label_txt: String = str(pair[1])
		var btn: Button = Button.new()
		btn.text = label_txt
		btn.focus_mode = Control.FOCUS_ALL
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 38.0)
		btn.clip_text = false
		btn.pressed.connect(func() -> void:
			_play_ui_cue("FOLEY_PAGE_TURN_JOURNAL")
			select_tab(idx)
		)
		tab_row.add_child(btn)
		_tab_buttons.append(btn)


func _build_entries_page() -> Control:
	var root: VBoxContainer = VBoxContainer.new()
	root.name = "EntriesPage"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 8)

	var filter_flow: HFlowContainer = HFlowContainer.new()
	filter_flow.name = "ColumnQuickFilter"
	filter_flow.add_theme_constant_override("h_separation", 6)
	filter_flow.add_theme_constant_override("v_separation", 6)
	root.add_child(filter_flow)

	_filter_buttons.clear()
	var filter_keys: Array[String] = ["all", "self_care", "being_loved", "loving_others"]
	for fkey: String in filter_keys:
		var fbtn: Button = Button.new()
		fbtn.focus_mode = Control.FOCUS_ALL
		fbtn.custom_minimum_size = Vector2(0.0, 30.0)
		fbtn.pressed.connect(func() -> void:
			_play_ui_cue("UI_BUTTON_WOOD_CLICK")
			_active_column_filter = fkey
			refresh_entries()
		)
		filter_flow.add_child(fbtn)
		_filter_buttons[fkey] = fbtn

	_entries_scroll = ScrollContainer.new()
	_entries_scroll.name = "EntriesScroll"
	_entries_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_entries_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_entries_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(_entries_scroll)

	_entries_root_vbox = VBoxContainer.new()
	_entries_root_vbox.name = "ThreeColumnsLedgerVBox"
	_entries_root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_entries_root_vbox.add_theme_constant_override("separation", 14)
	_entries_scroll.add_child(_entries_root_vbox)

	return root


func _build_whitebox_page() -> Control:
	var root: VBoxContainer = VBoxContainer.new()
	root.name = "WhiteboxPage"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 8)

	_whitebox_notice_card = PanelContainer.new()
	_whitebox_notice_card.name = "TransparencyDeclarationCard"
	root.add_child(_whitebox_notice_card)

	var notice_vbox: VBoxContainer = VBoxContainer.new()
	notice_vbox.add_theme_constant_override("separation", 6)
	_whitebox_notice_card.add_child(notice_vbox)

	_whitebox_notice_label = Label.new()
	_whitebox_notice_label.text = _tr_key("journal.whitebox_notice")
	_whitebox_notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice_vbox.add_child(_whitebox_notice_label)

	var path_flow: HFlowContainer = HFlowContainer.new()
	path_flow.add_theme_constant_override("h_separation", 8)
	path_flow.add_theme_constant_override("v_separation", 4)
	notice_vbox.add_child(path_flow)

	_whitebox_path_label = Label.new()
	_whitebox_path_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_whitebox_path_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_whitebox_path_label.text = _resolve_soul_md_display_path()
	path_flow.add_child(_whitebox_path_label)

	_copy_path_btn = Button.new()
	_copy_path_btn.name = "CopySoulPathBtn"
	_copy_path_btn.text = "复制路径"
	_copy_path_btn.focus_mode = Control.FOCUS_ALL
	_copy_path_btn.custom_minimum_size = Vector2(92.0, 32.0)
	_copy_path_btn.pressed.connect(_on_copy_soul_path_pressed)
	path_flow.add_child(_copy_path_btn)

	_copy_toast_label = Label.new()
	_copy_toast_label.visible = false
	_copy_toast_label.text = "路径已复制到剪贴板。"
	notice_vbox.add_child(_copy_toast_label)

	_whitebox_editor = TextEdit.new()
	_whitebox_editor.name = "SoulMdRawTextEdit"
	_whitebox_editor.editable = false
	_whitebox_editor.selecting_enabled = true
	_whitebox_editor.context_menu_enabled = false
	_whitebox_editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_whitebox_editor.focus_mode = Control.FOCUS_ALL
	_whitebox_editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_whitebox_editor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_whitebox_editor)

	return root


func _build_boundaries_page() -> Control:
	var root: Control = Control.new()
	root.name = "BoundariesPage"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_boundaries_scroll = ScrollContainer.new()
	_boundaries_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_boundaries_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(_boundaries_scroll)

	_boundaries_vbox = VBoxContainer.new()
	_boundaries_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boundaries_vbox.add_theme_constant_override("separation", 12)
	_boundaries_scroll.add_child(_boundaries_vbox)

	# Card 1: safety_boundaries + do_not_prompt_reconcile
	var safety_card: PanelContainer = PanelContainer.new()
	safety_card.set_meta("editorial_subcard", true)
	_boundaries_vbox.add_child(safety_card)

	var safety_inner: VBoxContainer = VBoxContainer.new()
	safety_inner.add_theme_constant_override("separation", 8)
	safety_card.add_child(safety_inner)

	var safety_heading: Label = Label.new()
	safety_heading.text = "安全边界（safety_boundaries）"
	safety_heading.set_meta("section_heading", true)
	safety_inner.add_child(safety_heading)

	_reconcile_check = CheckButton.new()
	_reconcile_check.text = _tr_key("settings.do_not_prompt_reconcile")
	_reconcile_check.focus_mode = Control.FOCUS_ALL
	_reconcile_check.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reconcile_check.toggled.connect(_on_reconcile_toggled)
	safety_inner.add_child(_reconcile_check)

	_reconcile_desc_label = Label.new()
	_reconcile_desc_label.text = _tr_key("settings.do_not_prompt_reconcile_desc")
	_reconcile_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reconcile_desc_label.set_meta("muted_note", true)
	safety_inner.add_child(_reconcile_desc_label)

	_safety_list_vbox = VBoxContainer.new()
	_safety_list_vbox.add_theme_constant_override("separation", 6)
	safety_inner.add_child(_safety_list_vbox)

	# Card 2: closed_boundaries
	var closed_card: PanelContainer = PanelContainer.new()
	closed_card.set_meta("editorial_subcard", true)
	_boundaries_vbox.add_child(closed_card)

	var closed_inner: VBoxContainer = VBoxContainer.new()
	closed_inner.add_theme_constant_override("separation", 8)
	closed_card.add_child(closed_inner)

	var closed_heading: Label = Label.new()
	closed_heading.text = "已合上的门（closed_boundaries）"
	closed_heading.set_meta("section_heading", true)
	closed_inner.add_child(closed_heading)

	_closed_list_vbox = VBoxContainer.new()
	_closed_list_vbox.add_theme_constant_override("separation", 6)
	closed_inner.add_child(_closed_list_vbox)

	# Card 3: room_props
	var props_card: PanelContainer = PanelContainer.new()
	props_card.set_meta("editorial_subcard", true)
	_boundaries_vbox.add_child(props_card)

	var props_inner: VBoxContainer = VBoxContainer.new()
	props_inner.add_theme_constant_override("separation", 8)
	props_card.add_child(props_inner)

	var props_heading: Label = Label.new()
	props_heading.text = "屋里的陈列（room_props）"
	props_heading.set_meta("section_heading", true)
	props_inner.add_child(props_heading)

	_props_list_vbox = VBoxContainer.new()
	_props_list_vbox.add_theme_constant_override("separation", 8)
	props_inner.add_child(_props_list_vbox)

	return root


func _build_delete_confirm_overlay() -> void:
	_confirm_overlay = ColorRect.new()
	_confirm_overlay.name = "HardDeleteConfirmOverlay"
	_confirm_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.color = Color(0.09, 0.11, 0.15, 0.56)
	_confirm_overlay.visible = false
	_confirm_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_confirm_overlay)

	var center_box: CenterContainer = CenterContainer.new()
	center_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_confirm_overlay.add_child(center_box)

	_confirm_card = PanelContainer.new()
	_confirm_card.name = "ConfirmPaperCard"
	_confirm_card.custom_minimum_size = Vector2(440.0, 0.0)
	_confirm_card.mouse_filter = Control.MOUSE_FILTER_STOP
	center_box.add_child(_confirm_card)

	var card_vbox: VBoxContainer = VBoxContainer.new()
	card_vbox.add_theme_constant_override("separation", 12)
	_confirm_card.add_child(card_vbox)

	_confirm_title_label = Label.new()
	_confirm_title_label.text = _tr_key("journal.delete_confirm_title")
	card_vbox.add_child(_confirm_title_label)

	_confirm_entry_tag_label = Label.new()
	_confirm_entry_tag_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_vbox.add_child(_confirm_entry_tag_label)

	_confirm_body_label = Label.new()
	_confirm_body_label.text = _tr_key("journal.delete_confirm_body")
	_confirm_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_vbox.add_child(_confirm_body_label)

	_confirm_error_label = Label.new()
	_confirm_error_label.text = _tr_key("journal.save_error")
	_confirm_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_error_label.visible = false
	card_vbox.add_child(_confirm_error_label)

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	btn_row.add_theme_constant_override("separation", 12)
	card_vbox.add_child(btn_row)

	_confirm_cancel_btn = Button.new()
	_confirm_cancel_btn.name = "ConfirmCancelBtn"
	_confirm_cancel_btn.text = _tr_key("journal.delete_confirm_no", "取消")
	_confirm_cancel_btn.focus_mode = Control.FOCUS_ALL
	_confirm_cancel_btn.custom_minimum_size = Vector2(104.0, 38.0)
	_confirm_cancel_btn.pressed.connect(func() -> void:
		_play_ui_cue("UI_BUTTON_WOOD_CLICK")
		_dismiss_delete_confirm()
	)
	btn_row.add_child(_confirm_cancel_btn)

	_confirm_yes_btn = Button.new()
	_confirm_yes_btn.name = "ConfirmEraseBtn"
	_confirm_yes_btn.text = _tr_key("journal.delete_confirm_yes", "确认抹去")
	_confirm_yes_btn.focus_mode = Control.FOCUS_ALL
	_confirm_yes_btn.custom_minimum_size = Vector2(124.0, 38.0)
	_confirm_yes_btn.pressed.connect(_confirm_delete_pending_entry)
	btn_row.add_child(_confirm_yes_btn)


func _build_pass_phone_lock_pill() -> void:
	_lock_pill = PanelContainer.new()
	_lock_pill.name = "PassPhoneLockPill"
	_lock_pill.visible = false
	_lock_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lock_pill.anchor_left = 1.0
	_lock_pill.anchor_right = 1.0
	_lock_pill.anchor_top = 0.0
	_lock_pill.anchor_bottom = 0.0
	_lock_pill.offset_left = -360.0
	_lock_pill.offset_right = -24.0
	_lock_pill.offset_top = 64.0
	_lock_pill.offset_bottom = 106.0
	add_child(_lock_pill)

	_lock_pill_label = Label.new()
	_lock_pill_label.text = "递手机拆封中 · 私人手账已暂锁防窥"
	_lock_pill_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lock_pill_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lock_pill_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lock_pill.add_child(_lock_pill_label)


# ==============================================================================
# Tab Population & Interactions
# ==============================================================================

func _rebuild_entries_tab(slot_data: Dictionary, read_only: bool) -> void:
	_clear_children(_entries_root_vbox)

	var pa: Dictionary = _as_dict(slot_data.get("player_action", {}))
	var rprops: Dictionary = _as_dict(slot_data.get("room_props", {}))
	var entries_arr: Array = _as_array(pa.get("entries", []))

	var grouped: Dictionary = {
		"self_care": [],
		"being_loved": [],
		"loving_others": [],
	}
	for raw_entry: Variant in entries_arr:
		var e: Dictionary = _as_dict(raw_entry)
		if e.is_empty():
			continue
		var col_id: String = _normalize_column_id(str(e.get("column", "self_care")))
		var bucket: Array = grouped[col_id] as Array
		bucket.append(e)

	var col_titles: Dictionary = {
		"self_care": _tr_key("journal.col_self", "没有把自己丢下"),
		"being_loved": _tr_key("journal.col_other", "有人为我留过位置"),
		"loving_others": _tr_key("journal.col_mutual", "我也想留一点位置"),
	}
	var col_empty_notes: Dictionary = {
		"self_care": "这一栏还空着也没关系，先照顾好手边的事。",
		"being_loved": "留着空页，等哪天想记下一句微小的善意。",
		"loving_others": "不着急，想写的时候再留下来。",
	}

	var total_count: int = entries_arr.size()
	var filter_labels: Dictionary = {
		"all": "三栏全览 (%d)" % total_count,
		"self_care": "① %s (%d)" % [str(col_titles["self_care"]), (grouped["self_care"] as Array).size()],
		"being_loved": "② %s (%d)" % [str(col_titles["being_loved"]), (grouped["being_loved"] as Array).size()],
		"loving_others": "③ %s (%d)" % [str(col_titles["loving_others"]), (grouped["loving_others"] as Array).size()],
	}
	for fkey_v: Variant in _filter_buttons.keys():
		var fkey: String = str(fkey_v)
		var fbtn: Button = _filter_buttons[fkey] as Button
		fbtn.text = str(filter_labels.get(fkey, fkey))
		_style_small_pill_button(fbtn, fkey == _active_column_filter)

	var col_num: int = 0
	for col_id: String in COLUMN_ORDER:
		col_num += 1
		if _active_column_filter != "all" and _active_column_filter != col_id:
			continue

		var section_card: PanelContainer = PanelContainer.new()
		section_card.add_theme_stylebox_override("panel", _make_column_section_style())
		_entries_root_vbox.add_child(section_card)

		var sec_vbox: VBoxContainer = VBoxContainer.new()
		sec_vbox.add_theme_constant_override("separation", 10)
		section_card.add_child(sec_vbox)

		var sec_header: HBoxContainer = HBoxContainer.new()
		sec_header.add_theme_constant_override("separation", 8)
		sec_vbox.add_child(sec_header)

		var col_title_lbl: Label = Label.new()
		col_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col_title_lbl.text = "%d · %s" % [col_num, str(col_titles[col_id])]
		_apply_label_font(col_title_lbl, _scaled_px(16), _ink_primary_color())
		sec_header.add_child(col_title_lbl)

		var col_items: Array = grouped[col_id] as Array
		var count_lbl: Label = Label.new()
		count_lbl.text = "%d 页" % col_items.size()
		_apply_label_font(count_lbl, _scaled_px(13), _ink_secondary_color())
		sec_header.add_child(count_lbl)

		var thin_sep: ColorRect = ColorRect.new()
		thin_sep.custom_minimum_size = Vector2(0.0, 1.0)
		thin_sep.color = Color(0.72, 0.61, 0.42, 0.45)
		thin_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sec_vbox.add_child(thin_sep)

		if col_items.is_empty():
			var empty_lbl: Label = Label.new()
			empty_lbl.text = str(col_empty_notes[col_id])
			empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_apply_label_font(empty_lbl, _scaled_px(14), _ink_secondary_color())
			sec_vbox.add_child(empty_lbl)
		else:
			for item_v: Variant in col_items:
				var entry_dict: Dictionary = _as_dict(item_v)
				sec_vbox.add_child(_build_single_entry_card(entry_dict, rprops, read_only))


func _build_single_entry_card(entry: Dictionary, room_props: Dictionary, read_only: bool) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_entry_card_style())

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	card.add_child(vbox)

	var entry_id: String = str(entry.get("entry_id", ""))
	var day_num: int = clampi(int(entry.get("day", 1)), 1, 25)
	var prop_id: String = _resolve_entry_prop_id(entry, room_props)
	var quadrant: String = _resolve_entry_quadrant(entry, prop_id)
	var quad_zh: String = _quadrant_label_zh(quadrant)
	var prop_zh: String = _prop_name_zh(prop_id)

	# Row 1: clickable #entry_id + Day + Quadrant / Bound Prop label
	var meta_flow: HFlowContainer = HFlowContainer.new()
	meta_flow.add_theme_constant_override("h_separation", 8)
	meta_flow.add_theme_constant_override("v_separation", 4)
	vbox.add_child(meta_flow)

	var id_btn: Button = Button.new()
	id_btn.text = "#%s" % entry_id
	id_btn.focus_mode = Control.FOCUS_ALL
	id_btn.tooltip_text = "点击切镜回看桌面关联纪念物"
	_style_id_badge_button(id_btn)
	id_btn.pressed.connect(func() -> void:
		_trigger_inspect_prop(prop_id, quadrant, entry_id)
	)
	meta_flow.add_child(id_btn)

	var day_lbl: Label = Label.new()
	day_lbl.text = "Day %d · %s" % [day_num, quad_zh]
	_apply_label_font(day_lbl, _scaled_px(13), _ink_secondary_color())
	meta_flow.add_child(day_lbl)

	if not prop_zh.is_empty():
		var prop_lbl: Label = Label.new()
		prop_lbl.text = "关联：%s" % prop_zh
		_apply_label_font(prop_lbl, _scaled_px(13), _ink_cinnabar_text_color())
		meta_flow.add_child(prop_lbl)

	# Row 2: struck_segments (strikethrough) & kept_segments (bold)
	var struck_text: String = _join_segments(entry.get("struck_segments", []))
	var kept_text: String = _join_segments(entry.get("kept_segments", []))
	var rich: RichTextLabel = RichTextLabel.new()
	rich.bbcode_enabled = true
	rich.fit_content = true
	rich.scroll_active = false
	rich.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rich.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _paper_font != null:
		rich.add_theme_font_override("normal_font", _paper_font)
		rich.add_theme_font_override("bold_font", _paper_font)
	rich.add_theme_font_size_override("normal_font_size", _scaled_px(15))
	rich.add_theme_font_size_override("bold_font_size", _scaled_px(16))
	rich.add_theme_color_override("default_color", _ink_primary_color())

	var strike_hex: String = _ink_cinnabar_text_color().to_html(false)
	var kept_hex: String = _ink_primary_color().to_html(false)
	var bb_lines: PackedStringArray = PackedStringArray()
	if not struck_text.is_empty():
		var prefix_strike: String = "[- 划去] " if _colorblind_dual else ""
		bb_lines.append("[color=#%s]%s[s]%s[/s][/color]" % [strike_hex, prefix_strike, _escape_bbcode(struck_text)])
	if not kept_text.is_empty():
		var prefix_kept: String = "[+ 留下] " if _colorblind_dual else ""
		bb_lines.append("[color=#%s]%s[b]%s[/b][/color]" % [kept_hex, prefix_kept, _escape_bbcode(kept_text)])
	if bb_lines.is_empty():
		bb_lines.append("[color=#%s]（静默留白）[/color]" % _ink_secondary_color().to_html(false))
	rich.text = "\n".join(bb_lines)
	vbox.add_child(rich)

	# Row 3: Inspect 3D prop button + 5-step hard-delete button
	var actions_flow: HFlowContainer = HFlowContainer.new()
	actions_flow.add_theme_constant_override("h_separation", 8)
	actions_flow.add_theme_constant_override("v_separation", 6)
	vbox.add_child(actions_flow)

	var inspect_btn: Button = Button.new()
	inspect_btn.text = "回看桌面物件" if prop_zh.is_empty() else "回看桌面物件 · %s" % prop_zh
	inspect_btn.focus_mode = Control.FOCUS_ALL
	inspect_btn.custom_minimum_size = Vector2(0.0, 32.0)
	_style_secondary_outline_button(inspect_btn)
	inspect_btn.pressed.connect(func() -> void:
		_trigger_inspect_prop(prop_id, quadrant, entry_id)
	)
	actions_flow.add_child(inspect_btn)

	var erase_btn: Button = Button.new()
	erase_btn.text = _tr_key("journal.delete_entry", "抹去这一页")
	erase_btn.focus_mode = Control.FOCUS_ALL
	erase_btn.custom_minimum_size = Vector2(0.0, 32.0)
	erase_btn.disabled = read_only
	if read_only:
		erase_btn.tooltip_text = "只读回看模式下不可抹去记录"
	_style_erase_outline_button(erase_btn)
	var summary_preview: String = "#%s · Day %d  %s" % [
		entry_id,
		day_num,
		kept_text if not kept_text.is_empty() else struck_text,
	]
	erase_btn.pressed.connect(func() -> void:
		_play_ui_cue("UI_BUTTON_WOOD_CLICK")
		_prompt_delete_entry(entry_id, summary_preview)
	)
	actions_flow.add_child(erase_btn)

	return card


func _rebuild_whitebox_tab(slot_id: String, slot_data: Dictionary) -> void:
	_whitebox_notice_label.text = _tr_key("journal.whitebox_notice")
	_whitebox_path_label.text = _resolve_soul_md_display_path()
	_whitebox_editor.text = _compile_whitebox_markdown(slot_id, slot_data)


func _rebuild_boundaries_tab(slot_data: Dictionary, read_only: bool) -> void:
	var safety_arr: Array = _as_array(slot_data.get("safety_boundaries", []))
	var sf: Dictionary = _as_dict(slot_data.get("story_fact", {}))
	var closed_arr: Array = _as_array(sf.get("closed_boundaries", []))
	var rprops: Dictionary = _as_dict(slot_data.get("room_props", {}))

	var rule_active_in_slot: bool = false
	for raw_b: Variant in safety_arr:
		var b: Dictionary = _as_dict(raw_b)
		if str(b.get("rule", "")) == "do_not_prompt_reconcile" and bool(b.get("enabled", true)):
			rule_active_in_slot = true
			break

	_updating_reconcile_toggle = true
	_reconcile_check.disabled = read_only
	_reconcile_check.button_pressed = _do_not_prompt_reconcile or rule_active_in_slot
	_updating_reconcile_toggle = false

	_clear_children(_safety_list_vbox)
	if safety_arr.is_empty():
		var fallback_msg: String = (
			"当前已开启「不提示原生家庭和解」保护。"
			if (_do_not_prompt_reconcile or rule_active_in_slot)
			else "当前未设置额外的槽位回避边界；可随时开启上方开关。"
		)
		_safety_list_vbox.add_child(_make_body_note_label(fallback_msg, _ink_secondary_color()))
	else:
		for raw_b: Variant in safety_arr:
			var b: Dictionary = _as_dict(raw_b)
			var topic_raw: String = str(b.get("topic", "general"))
			var rule_raw: String = str(b.get("rule", ""))
			var enabled_flag: bool = bool(b.get("enabled", true))
			var topic_zh: String = str(TOPIC_LABELS_ZH.get(topic_raw, topic_raw))
			var rule_zh: String = str(RULE_LABELS_ZH.get(rule_raw, rule_raw))
			var status_zh: String = "生效中" if enabled_flag else "已关闭"
			var line_txt: String = "• %s｜%s（%s）" % [topic_zh, rule_zh, status_zh]
			_safety_list_vbox.add_child(_make_body_note_label(line_txt, _ink_primary_color()))

	_clear_children(_closed_list_vbox)
	if closed_arr.is_empty():
		_closed_list_vbox.add_child(_make_body_note_label("目前还没有写下需要关上门的对象。", _ink_secondary_color()))
	else:
		for raw_cb: Variant in closed_arr:
			var cb: Dictionary = _as_dict(raw_cb)
			var target_name: String = str(cb.get("target", ""))
			var src_eid: String = str(cb.get("source_entry_id", ""))
			var cb_day: int = int(cb.get("day", 1))
			var perm_txt: String = "长期边界" if bool(cb.get("permanent", false)) else "阶段边界"
			var cb_txt: String = "• 对「%s」关上了门 · Day %d · %s（#%s）" % [target_name, cb_day, perm_txt, src_eid]
			_closed_list_vbox.add_child(_make_body_note_label(cb_txt, _ink_primary_color()))

	_clear_children(_props_list_vbox)
	if rprops.is_empty():
		_props_list_vbox.add_child(_make_body_note_label("桌边与架上的物件正安静待在原位，随每一晚落笔慢慢留下痕迹。", _ink_secondary_color()))
	else:
		var prop_ids: Array = rprops.keys()
		prop_ids.sort()
		for pid_v: Variant in prop_ids:
			var pid: String = str(pid_v)
			var pstate_dict: Dictionary = _as_dict(rprops[pid_v])
			var state_key: String = str(pstate_dict.get("state", "default"))
			var bound_raw: Variant = pstate_dict.get("bound_entry_id", null)
			var bound_eid: String = "" if bound_raw == null else str(bound_raw)
			var pname: String = _prop_name_zh(pid)
			if pname.is_empty():
				pname = pid
			var pquad: String = _prop_quadrant(pid)
			var state_zh: String = str(PROP_STATE_LABELS_ZH.get(state_key, state_key))

			var row_flow: HFlowContainer = HFlowContainer.new()
			row_flow.add_theme_constant_override("h_separation", 8)
			row_flow.add_theme_constant_override("v_separation", 4)
			_props_list_vbox.add_child(row_flow)

			var desc_lbl: Label = Label.new()
			desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			desc_lbl.text = "• %s（%s）— %s" % [pname, _quadrant_label_zh(pquad), state_zh]
			_apply_label_font(desc_lbl, _scaled_px(14), _ink_primary_color())
			row_flow.add_child(desc_lbl)

			var focus_btn: Button = Button.new()
			focus_btn.text = ("#%s · 回看" % bound_eid) if not bound_eid.is_empty() else "切镜查看"
			focus_btn.focus_mode = Control.FOCUS_ALL
			focus_btn.custom_minimum_size = Vector2(0.0, 28.0)
			_style_secondary_outline_button(focus_btn)
			focus_btn.pressed.connect(func() -> void:
				_trigger_inspect_prop(pid, pquad, bound_eid)
			)
			row_flow.add_child(focus_btn)


func _trigger_inspect_prop(prop_id: String, quadrant: String, entry_id: String) -> void:
	var safe_quad: String = quadrant if quadrant in VALID_QUADRANTS else "QUAD_DESK"
	_play_ui_cue("UI_BUTTON_WOOD_CLICK")

	inspect_prop_requested.emit(prop_id, safe_quad, entry_id)

	var bus: Node = _get_event_bus()
	if bus != null:
		var room_bridge: Variant = bus.get("room")
		var cam_id: String = str(QUAD_CAMERA_MAP.get(safe_quad, "CAM_DESK_EDIT"))
		if room_bridge is Object and (room_bridge as Object).has_signal("camera_focus_requested"):
			(room_bridge as Object).emit_signal("camera_focus_requested", cam_id, safe_quad, _reduced_motion)

	if _is_open:
		close_drawer()


func _prompt_delete_entry(entry_id: String, summary_preview: String) -> void:
	if _is_read_only_mode() or entry_id.is_empty():
		return
	_pending_delete_entry_id = entry_id
	_confirm_title_label.text = _tr_key("journal.delete_confirm_title", "确认抹去这一页？")
	_confirm_entry_tag_label.text = summary_preview
	_confirm_body_label.text = _tr_key("journal.delete_confirm_body")
	_confirm_error_label.visible = false
	_confirm_overlay.visible = true
	if _confirm_cancel_btn != null and is_inside_tree():
		_confirm_cancel_btn.grab_focus()


func _dismiss_delete_confirm() -> void:
	_pending_delete_entry_id = ""
	if _confirm_overlay != null:
		_confirm_overlay.visible = false
	if _confirm_error_label != null:
		_confirm_error_label.visible = false


func _confirm_delete_pending_entry() -> void:
	if _pending_delete_entry_id.is_empty() or _is_read_only_mode():
		_dismiss_delete_confirm()
		return

	var target_id: String = _pending_delete_entry_id
	var delete_ok: bool = false
	var affected_props: Array = []

	var ledger: Node = _get_soul_ledger()
	if not _has_mock_slot_override and ledger != null and ledger.has_method("delete_memory"):
		var res_v: Variant = ledger.call("delete_memory", target_id)
		if typeof(res_v) == TYPE_DICTIONARY:
			var res: Dictionary = res_v as Dictionary
			delete_ok = bool(res.get("ok", false))
			affected_props = _as_array(res.get("affected_props", []))
	elif _has_mock_slot_override:
		delete_ok = _delete_from_mock_slot(target_id, affected_props)

	if not delete_ok:
		_confirm_error_label.text = _tr_key("journal.save_error")
		_confirm_error_label.visible = true
		return

	_play_ui_cue("UI_ERASE_HARD_SWEEP")
	_dismiss_delete_confirm()
	entry_deleted.emit(target_id, affected_props)
	refresh_entries()


func _delete_from_mock_slot(target_id: String, out_affected: Array) -> bool:
	var pa: Dictionary = _as_dict(_mock_slot_override.get("player_action", {}))
	var entries_arr: Array = _as_array(pa.get("entries", []))
	var remaining: Array = []
	var found: bool = false
	for raw_e: Variant in entries_arr:
		var e: Dictionary = _as_dict(raw_e)
		if str(e.get("entry_id", "")) == target_id:
			found = true
		else:
			remaining.append(e)
	if not found:
		return false
	pa["entries"] = remaining
	_mock_slot_override["player_action"] = pa
	var rprops: Dictionary = _as_dict(_mock_slot_override.get("room_props", {}))
	for pid_v: Variant in rprops.keys():
		var pdict: Dictionary = _as_dict(rprops[pid_v])
		if str(pdict.get("bound_entry_id", "")) == target_id:
			rprops[pid_v] = {"state": "default", "bound_entry_id": null}
			out_affected.append(str(pid_v))
	_mock_slot_override["room_props"] = rprops
	_mock_slot_override["state_epoch"] = int(_mock_slot_override.get("state_epoch", 1)) + 1
	return true


func _on_copy_soul_path_pressed() -> void:
	_play_ui_cue("UI_BUTTON_WOOD_CLICK")
	var display_path: String = _resolve_soul_md_display_path()
	DisplayServer.clipboard_set(display_path)
	_copy_toast_label.text = "已复制路径：%s" % display_path
	_copy_toast_label.visible = true
	_copy_toast_label.modulate.a = 1.0

	_kill_tween(_toast_tween)
	if is_inside_tree() and not _reduced_motion:
		_toast_tween = create_tween()
		_toast_tween.tween_interval(1.8)
		_toast_tween.tween_property(_copy_toast_label, "modulate:a", 0.0, 0.35)
		_toast_tween.tween_callback(func() -> void:
			_copy_toast_label.visible = false
		)


func _on_reconcile_toggled(pressed: bool) -> void:
	if _updating_reconcile_toggle or _is_read_only_mode():
		return
	_play_ui_cue("UI_BUTTON_WOOD_CLICK")
	_do_not_prompt_reconcile = pressed
	var ledger: Node = _get_soul_ledger()
	if ledger != null and ledger.has_method("set_setting"):
		ledger.call("set_setting", "do_not_prompt_reconcile", pressed)
	var bus: Node = _get_event_bus()
	if bus != null:
		var ledger_bridge: Variant = bus.get("ledger")
		if ledger_bridge is Object and (ledger_bridge as Object).has_signal("safety_boundary_changed"):
			(ledger_bridge as Object).emit_signal("safety_boundary_changed", "do_not_prompt_reconcile", pressed)


func _on_scrim_gui_input(event: InputEvent) -> void:
	if _confirm_overlay != null and _confirm_overlay.visible:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _is_open:
			close_drawer()


func _pulse_pass_phone_lock_notice() -> void:
	_play_ui_cue("UI_BUTTON_WOOD_CLICK")
	if _lock_pill == null:
		return
	_lock_pill.visible = true
	_lock_pill_label.text = "递手机拆封期间，私人手账已暂时合上锁好。"
	_kill_tween(_lock_pulse_tween)
	_lock_pill.modulate.a = 1.0
	if is_inside_tree() and not _reduced_motion:
		_lock_pulse_tween = create_tween()
		_lock_pulse_tween.tween_property(_lock_pill, "modulate:a", 0.72, 0.12)
		_lock_pulse_tween.tween_property(_lock_pill, "modulate:a", 1.0, 0.16)


# ==============================================================================
# Layout, Responsive SafeArea & Handcrafted Cotton/Brass Styling
# ==============================================================================

func _on_self_resized() -> void:
	_layout_drawer(not _is_open)


func _compute_drawer_width() -> float:
	var vp_w: float = size.x
	if vp_w <= 64.0 and is_inside_tree():
		vp_w = get_viewport_rect().size.x
	if vp_w <= 64.0:
		vp_w = 1280.0

	var ratio: float = 0.46
	if _font_scale >= 1.30:
		ratio = 0.52
	elif _font_scale >= 1.15:
		ratio = 0.49
	var min_w: float = minf(520.0, vp_w - 36.0)
	var max_w: float = minf(840.0, vp_w - 36.0)
	return clampf(roundf(vp_w * ratio), min_w, maxf(min_w, max_w))


func _compute_safe_insets() -> Dictionary:
	var pad_top: int = 18
	var pad_bottom: int = 18
	var pad_right: int = 20
	if is_inside_tree():
		var win: Window = get_window()
		var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
		if win != null and win.size.x > 0 and win.size.y > 0 and safe_rect.size.x > 0 and safe_rect.size.y > 0:
			var vp_size: Vector2 = get_viewport_rect().size
			var sx: float = vp_size.x / float(win.size.x)
			var sy: float = vp_size.y / float(win.size.y)
			var inset_top: int = maxi(0, int(roundf(float(safe_rect.position.y) * sy)))
			var inset_bottom: int = maxi(0, int(roundf(float(win.size.y - (safe_rect.position.y + safe_rect.size.y)) * sy)))
			var inset_right: int = maxi(0, int(roundf(float(win.size.x - (safe_rect.position.x + safe_rect.size.x)) * sx)))
			pad_top = maxi(pad_top, inset_top + 10)
			pad_bottom = maxi(pad_bottom, inset_bottom + 10)
			pad_right = maxi(pad_right, inset_right + 14)
	return {"top": pad_top, "bottom": pad_bottom, "right": pad_right}


func _layout_drawer(snap_closed: bool) -> void:
	if _drawer_sheet == null:
		return
	var w: float = _compute_drawer_width()
	var insets: Dictionary = _compute_safe_insets()
	if _content_margin != null:
		_content_margin.add_theme_constant_override("margin_left", 24)
		_content_margin.add_theme_constant_override("margin_right", int(insets["right"]))
		_content_margin.add_theme_constant_override("margin_top", int(insets["top"]))
		_content_margin.add_theme_constant_override("margin_bottom", int(insets["bottom"]))

	if _confirm_card != null:
		_confirm_card.custom_minimum_size.x = clampf(w - 56.0, 320.0, 520.0)

	if _lock_pill != null:
		var pill_w: float = 340.0 if _font_scale < 1.25 else 410.0
		_lock_pill.offset_right = -float(insets["right"])
		_lock_pill.offset_left = -float(insets["right"]) - pill_w
		_lock_pill.offset_top = float(insets["top"]) + 42.0
		_lock_pill.offset_bottom = float(insets["top"]) + (86.0 if _font_scale < 1.25 else 96.0)

	if snap_closed:
		_drawer_sheet.offset_left = 24.0
		_drawer_sheet.offset_right = w + 24.0
	elif _is_open and (_slide_tween == null or not _slide_tween.is_valid()):
		_drawer_sheet.offset_left = -w
		_drawer_sheet.offset_right = 0.0


func _set_closed_visual_state() -> void:
	if _scrim != null:
		_scrim.visible = false
		_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _drawer_sheet != null:
		var w: float = _compute_drawer_width()
		_drawer_sheet.offset_left = 24.0
		_drawer_sheet.offset_right = w + 24.0
		_drawer_sheet.visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _apply_visual_style() -> void:
	if _drawer_sheet == null:
		return

	# Optional EditorialTheme integration if present on disk
	if ResourceLoader.exists(EDITORIAL_THEME_PATH):
		var ed_res: Resource = load(EDITORIAL_THEME_PATH)
		if ed_res is Script and (ed_res as Script).has_method("build_theme"):
			var built: Variant = (ed_res as Script).call("build_theme", _font_scale, _high_contrast, _light_phase)
			if built is Theme:
				theme = built as Theme

	var paper_col: Color = _paper_surface_color()
	var ink_primary: Color = _ink_primary_color()
	var ink_secondary: Color = _ink_secondary_color()

	_scrim.color = Color(0.06, 0.09, 0.13, 0.60 if _high_contrast else 0.36)

	var sheet_style: StyleBoxFlat = StyleBoxFlat.new()
	sheet_style.bg_color = paper_col
	sheet_style.border_width_left = 2
	sheet_style.border_width_top = 0
	sheet_style.border_width_right = 0
	sheet_style.border_width_bottom = 0
	sheet_style.border_color = Color("8C7355") if _high_contrast else Color("B89B6A")
	sheet_style.corner_radius_top_left = 6
	sheet_style.corner_radius_bottom_left = 6
	sheet_style.shadow_color = Color(0.08, 0.06, 0.05, 0.28)
	sheet_style.shadow_size = 14
	sheet_style.shadow_offset = Vector2(-4.0, 0.0)
	_drawer_sheet.add_theme_stylebox_override("panel", sheet_style)

	# Keep endpaper art very subtle so body contrast stays >= 12:1 (contract requires >= 10:1)
	if _endpaper_rect != null:
		_endpaper_rect.modulate = Color(1.0, 0.98, 0.95, 0.03 if _high_contrast else 0.08)
	if _endpaper_fallback != null:
		_endpaper_fallback.visible = (_endpaper_tex == null)
		_endpaper_fallback.ink_tint = Color(0.55, 0.45, 0.33, 0.03 if _high_contrast else 0.06)
		_endpaper_fallback.queue_redraw()
	if _brass_spine != null:
		_brass_spine.high_contrast = _high_contrast
		_brass_spine.queue_redraw()

	_apply_label_font(_title_label, _scaled_px(20), ink_primary)
	_apply_label_font(_slot_badge_label, _scaled_px(13), ink_secondary)

	var ro_style: StyleBoxFlat = StyleBoxFlat.new()
	ro_style.bg_color = Color("EFE6D4") if not _high_contrast else Color("26211D")
	ro_style.border_color = Color("8C7355")
	ro_style.set_border_width_all(1)
	ro_style.set_corner_radius_all(4)
	ro_style.content_margin_left = 8.0
	ro_style.content_margin_right = 8.0
	ro_style.content_margin_top = 2.0
	ro_style.content_margin_bottom = 2.0
	_readonly_badge.add_theme_stylebox_override("panel", ro_style)
	_apply_label_font(_readonly_label, _scaled_px(12), Color("FAF6EE") if _high_contrast else ink_secondary)

	_style_secondary_outline_button(_close_btn)
	_style_tab_buttons()

	# Tab 2 styling
	_whitebox_notice_card.add_theme_stylebox_override("panel", _make_entry_card_style())
	_apply_label_font(_whitebox_notice_label, _scaled_px(14), ink_primary)
	_apply_label_font(_whitebox_path_label, _scaled_px(12), ink_secondary)
	_apply_label_font(_copy_toast_label, _scaled_px(12), _ink_cinnabar_text_color())
	_style_secondary_outline_button(_copy_path_btn)

	var wb_bg: StyleBoxFlat = StyleBoxFlat.new()
	wb_bg.bg_color = Color("FFFFFF") if _high_contrast else Color("FAF6ED")
	wb_bg.border_color = Color("6E573D") if _high_contrast else Color("B89B6A")
	wb_bg.set_border_width_all(1)
	wb_bg.set_corner_radius_all(6)
	wb_bg.set_content_margin_all(12.0)
	_whitebox_editor.add_theme_stylebox_override("normal", wb_bg)
	_whitebox_editor.add_theme_stylebox_override("read_only", wb_bg)
	_whitebox_editor.add_theme_stylebox_override("focus", _make_focus_ring_style())
	if _mono_font != null:
		_whitebox_editor.add_theme_font_override("font", _mono_font)
	_whitebox_editor.add_theme_font_size_override("font_size", _scaled_px(14))
	_whitebox_editor.add_theme_color_override("font_color", ink_primary)
	_whitebox_editor.add_theme_color_override("font_readonly_color", ink_primary)
	_whitebox_editor.add_theme_color_override("selection_color", Color(0.72, 0.61, 0.42, 0.30))

	# Tab 3 styling
	if _boundaries_vbox != null:
		for child: Node in _boundaries_vbox.get_children():
			if child is PanelContainer and child.has_meta("editorial_subcard"):
				(child as PanelContainer).add_theme_stylebox_override("panel", _make_column_section_style())
				for sub: Node in child.get_children():
					if sub is VBoxContainer:
						for leaf: Node in sub.get_children():
							if leaf is Label and leaf.has_meta("section_heading"):
								_apply_label_font(leaf as Label, _scaled_px(16), ink_primary)
							elif leaf is Label and leaf.has_meta("muted_note"):
								_apply_label_font(leaf as Label, _scaled_px(13), ink_secondary)
	if _reconcile_check != null:
		if _paper_font != null:
			_reconcile_check.add_theme_font_override("font", _paper_font)
		_reconcile_check.add_theme_font_size_override("font_size", _scaled_px(14))
		_reconcile_check.add_theme_color_override("font_color", ink_primary)
		_reconcile_check.add_theme_color_override("font_pressed_color", ink_primary)
		_reconcile_check.add_theme_color_override("font_hover_color", ink_primary)
		_reconcile_check.add_theme_color_override("font_disabled_color", ink_secondary)

	# 5-step confirmation modal styling
	var confirm_style: StyleBoxFlat = StyleBoxFlat.new()
	confirm_style.bg_color = paper_col
	confirm_style.border_color = Color("8C7355")
	confirm_style.set_border_width_all(2 if _high_contrast else 1)
	confirm_style.set_corner_radius_all(6)
	confirm_style.set_content_margin_all(20.0)
	confirm_style.shadow_color = Color(0.06, 0.05, 0.04, 0.34)
	confirm_style.shadow_size = 16
	_confirm_card.add_theme_stylebox_override("panel", confirm_style)
	_apply_label_font(_confirm_title_label, _scaled_px(18), ink_primary)
	_apply_label_font(_confirm_entry_tag_label, _scaled_px(14), ink_secondary)
	_apply_label_font(_confirm_body_label, _scaled_px(15), ink_primary)
	_apply_label_font(_confirm_error_label, _scaled_px(14), _ink_cinnabar_text_color())
	_style_secondary_outline_button(_confirm_cancel_btn)
	_style_cinnabar_primary_button(_confirm_yes_btn)

	# Pass-phone lock pill styling (Dark ink pill #141D28 + warm cotton #F7F1E5 = 15.1:1 AAA)
	var pill_style: StyleBoxFlat = StyleBoxFlat.new()
	pill_style.bg_color = Color("141D28")
	pill_style.border_color = Color("B89B6A")
	pill_style.set_border_width_all(1)
	pill_style.set_corner_radius_all(6)
	pill_style.content_margin_left = 14.0
	pill_style.content_margin_right = 14.0
	pill_style.content_margin_top = 8.0
	pill_style.content_margin_bottom = 8.0
	_lock_pill.add_theme_stylebox_override("panel", pill_style)
	_apply_label_font(_lock_pill_label, _scaled_px(13), ArtPaletteTokens.COTTON_PAPER)


func _paper_surface_color() -> Color:
	if _high_contrast:
		return Color("FFFFFF")
	var ph_paper: Color = ArtPaletteTokens.color(_light_phase, "paper", ArtPaletteTokens.COTTON_PAPER)
	var blended: Color = ArtPaletteTokens.COTTON_PAPER.lerp(ph_paper, 0.22)
	if ArtPaletteTokens.contrast_ratio(_ink_primary_color(), blended) < 11.0:
		return ArtPaletteTokens.COTTON_PAPER
	return blended


func _ink_primary_color() -> Color:
	return Color("161311") if _high_contrast else Color("26211D")


func _ink_secondary_color() -> Color:
	return Color("2C221A") if _high_contrast else ArtPaletteTokens.WALNUT


func _ink_cinnabar_text_color() -> Color:
	return Color("7A1E14") if _high_contrast else Color("8F291D")


func _scaled_px(base_px: int) -> int:
	return maxi(11, int(roundf(float(base_px) * _font_scale)))


func _apply_label_font(lbl: Label, px: int, col: Color) -> void:
	if lbl == null:
		return
	if _paper_font != null:
		lbl.add_theme_font_override("font", _paper_font)
	lbl.add_theme_font_size_override("font_size", px)
	lbl.add_theme_color_override("font_color", col)


func _make_body_note_label(txt: String, col: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.text = txt
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_label_font(lbl, _scaled_px(14), col)
	return lbl


func _make_focus_ring_style() -> StyleBoxFlat:
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.draw_center = false
	st.border_color = Color("B33727") if _high_contrast else Color("8C7355")
	st.set_border_width_all(2)
	st.set_corner_radius_all(6)
	return st


func _make_column_section_style() -> StyleBoxFlat:
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color("FAF7F0") if not _high_contrast else Color("FFFFFF")
	st.border_color = Color("6E573D") if _high_contrast else Color("C8B089")
	st.set_border_width_all(1)
	st.set_corner_radius_all(6)
	st.set_content_margin_all(12.0)
	return st


func _make_entry_card_style() -> StyleBoxFlat:
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color("FFFFFF") if _high_contrast else Color("F3ECDD")
	st.border_color = Color("6E573D") if _high_contrast else Color("B89B6A")
	st.set_border_width_all(1)
	st.set_corner_radius_all(5)
	st.set_content_margin_all(10.0)
	return st


func _style_tab_buttons() -> void:
	for i: int in range(_tab_buttons.size()):
		var btn: Button = _tab_buttons[i]
		var active: bool = (i == _active_tab)
		if _paper_font != null:
			btn.add_theme_font_override("font", _paper_font)
		btn.add_theme_font_size_override("font_size", _scaled_px(14))

		var normal_st: StyleBoxFlat = StyleBoxFlat.new()
		normal_st.bg_color = (Color("FFFFFF") if _high_contrast else Color("FAF6EC")) if active else (Color("EFE8DA") if not _high_contrast else Color("F2EFE9"))
		normal_st.border_color = ArtPaletteTokens.CINNABAR if active else Color("B89B6A")
		normal_st.border_width_top = 2 if active else 1
		normal_st.border_width_left = 1
		normal_st.border_width_right = 1
		normal_st.border_width_bottom = 3 if active else 1
		normal_st.corner_radius_top_left = 6
		normal_st.corner_radius_top_right = 6
		normal_st.content_margin_left = 8.0
		normal_st.content_margin_right = 8.0
		normal_st.content_margin_top = 6.0
		normal_st.content_margin_bottom = 6.0

		var hover_st: StyleBoxFlat = normal_st.duplicate() as StyleBoxFlat
		hover_st.bg_color = Color("FAF6EC")

		btn.add_theme_stylebox_override("normal", normal_st)
		btn.add_theme_stylebox_override("hover", hover_st)
		btn.add_theme_stylebox_override("pressed", normal_st)
		btn.add_theme_stylebox_override("focus", _make_focus_ring_style())
		var txt_col: Color = _ink_primary_color() if active else _ink_secondary_color()
		btn.add_theme_color_override("font_color", txt_col)
		btn.add_theme_color_override("font_hover_color", _ink_primary_color())
		btn.add_theme_color_override("font_pressed_color", _ink_primary_color())
		btn.add_theme_color_override("font_focus_color", _ink_primary_color())


func _style_small_pill_button(btn: Button, active: bool) -> void:
	if _paper_font != null:
		btn.add_theme_font_override("font", _paper_font)
	btn.add_theme_font_size_override("font_size", _scaled_px(12))

	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = (Color("26211D") if active else (Color("FFFFFF") if _high_contrast else Color("EFE7D6")))
	st.border_color = Color("26211D") if active else Color("B89B6A")
	st.set_border_width_all(1)
	st.set_corner_radius_all(4)
	st.content_margin_left = 8.0
	st.content_margin_right = 8.0
	st.content_margin_top = 3.0
	st.content_margin_bottom = 3.0

	var hov: StyleBoxFlat = st.duplicate() as StyleBoxFlat
	if not active:
		hov.bg_color = Color("FAF5E8")

	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", st)
	btn.add_theme_stylebox_override("focus", _make_focus_ring_style())
	var fg: Color = ArtPaletteTokens.COTTON_PAPER if active else _ink_primary_color()
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_focus_color", fg)


func _style_id_badge_button(btn: Button) -> void:
	if _mono_font != null:
		btn.add_theme_font_override("font", _mono_font)
	btn.add_theme_font_size_override("font_size", _scaled_px(12))

	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color("EAE0CC") if not _high_contrast else Color("26211D")
	st.border_color = Color("8C7355")
	st.set_border_width_all(1)
	st.set_corner_radius_all(4)
	st.content_margin_left = 7.0
	st.content_margin_right = 7.0
	st.content_margin_top = 2.0
	st.content_margin_bottom = 2.0

	var hov: StyleBoxFlat = st.duplicate() as StyleBoxFlat
	hov.border_color = ArtPaletteTokens.CINNABAR

	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	btn.add_theme_stylebox_override("focus", _make_focus_ring_style())
	var fg: Color = ArtPaletteTokens.COTTON_PAPER if _high_contrast else _ink_primary_color()
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_focus_color", fg)


func _style_secondary_outline_button(btn: Button) -> void:
	if btn == null:
		return
	if _paper_font != null:
		btn.add_theme_font_override("font", _paper_font)
	btn.add_theme_font_size_override("font_size", _scaled_px(13))

	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color("FFFFFF") if _high_contrast else Color("FAF5EA")
	st.border_color = Color("6E573D") if _high_contrast else Color("8C7355")
	st.set_border_width_all(1)
	st.set_corner_radius_all(5)
	st.content_margin_left = 10.0
	st.content_margin_right = 10.0
	st.content_margin_top = 5.0
	st.content_margin_bottom = 5.0

	var hov: StyleBoxFlat = st.duplicate() as StyleBoxFlat
	hov.bg_color = Color("EFE6D4")
	hov.border_color = _ink_primary_color()

	var dis: StyleBoxFlat = st.duplicate() as StyleBoxFlat
	dis.bg_color = Color("EFEAE0")
	dis.border_color = Color("C8BCA8")

	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	btn.add_theme_stylebox_override("disabled", dis)
	btn.add_theme_stylebox_override("focus", _make_focus_ring_style())
	var fg: Color = _ink_primary_color()
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_focus_color", fg)
	btn.add_theme_color_override("font_disabled_color", Color("7A6A58"))


func _style_erase_outline_button(btn: Button) -> void:
	_style_secondary_outline_button(btn)
	var c_ink: Color = _ink_cinnabar_text_color()
	btn.add_theme_color_override("font_color", c_ink)
	btn.add_theme_color_override("font_hover_color", c_ink)
	btn.add_theme_color_override("font_pressed_color", c_ink)
	btn.add_theme_color_override("font_focus_color", c_ink)


func _style_cinnabar_primary_button(btn: Button) -> void:
	if btn == null:
		return
	if _paper_font != null:
		btn.add_theme_font_override("font", _paper_font)
	btn.add_theme_font_size_override("font_size", _scaled_px(14))

	var normal_st: StyleBoxFlat = StyleBoxFlat.new()
	normal_st.bg_color = Color("8F2418") if _high_contrast else ArtPaletteTokens.CINNABAR
	normal_st.border_color = Color("6E1A10")
	normal_st.set_border_width_all(1)
	normal_st.set_corner_radius_all(5)
	normal_st.content_margin_left = 14.0
	normal_st.content_margin_right = 14.0
	normal_st.content_margin_top = 6.0
	normal_st.content_margin_bottom = 6.0

	var hover_st: StyleBoxFlat = normal_st.duplicate() as StyleBoxFlat
	hover_st.bg_color = Color("C94332")

	var pressed_st: StyleBoxFlat = normal_st.duplicate() as StyleBoxFlat
	pressed_st.bg_color = Color("942B1E")

	btn.add_theme_stylebox_override("normal", normal_st)
	btn.add_theme_stylebox_override("hover", hover_st)
	btn.add_theme_stylebox_override("pressed", pressed_st)
	btn.add_theme_stylebox_override("focus", _make_focus_ring_style())
	var cream: Color = ArtPaletteTokens.COTTON_PAPER
	btn.add_theme_color_override("font_color", cream)
	btn.add_theme_color_override("font_hover_color", cream)
	btn.add_theme_color_override("font_pressed_color", cream)
	btn.add_theme_color_override("font_focus_color", cream)


# ==============================================================================
# Formatting & Structural Utilities
# ==============================================================================

func _normalize_column_id(raw_col: String) -> String:
	var c: String = raw_col.strip_edges().to_lower()
	match c:
		"self_care", "self_love", "col_self", "self":
			return "self_care"
		"being_loved", "other_care", "received_love", "other", "col_other":
			return "being_loved"
		"loving_others", "giving_love", "mutual", "to_love", "col_mutual":
			return "loving_others"
		_:
			return "self_care"


func _resolve_entry_prop_id(entry: Dictionary, room_props: Dictionary) -> String:
	var raw_bp: Variant = entry.get("bound_prop_id", null)
	if raw_bp != null and not str(raw_bp).strip_edges().is_empty():
		return str(raw_bp).strip_edges()
	var eid: String = str(entry.get("entry_id", ""))
	if not eid.is_empty():
		for pid_v: Variant in room_props.keys():
			var pdict: Dictionary = _as_dict(room_props[pid_v])
			if str(pdict.get("bound_entry_id", "")) == eid:
				return str(pid_v)
	return ""


func _resolve_entry_quadrant(entry: Dictionary, prop_id: String) -> String:
	if not prop_id.is_empty() and _props_catalog.has(prop_id):
		var pinfo: Dictionary = _as_dict(_props_catalog[prop_id])
		var pquad: String = str(pinfo.get("quadrant", ""))
		if pquad in VALID_QUADRANTS:
			return pquad
	var equad: String = str(entry.get("quadrant", "QUAD_DESK"))
	return equad if equad in VALID_QUADRANTS else "QUAD_DESK"


func _prop_name_zh(prop_id: String) -> String:
	if prop_id.is_empty() or not _props_catalog.has(prop_id):
		return ""
	var pinfo: Dictionary = _as_dict(_props_catalog[prop_id])
	return str(pinfo.get("name_zh", prop_id))


func _prop_quadrant(prop_id: String) -> String:
	if not prop_id.is_empty() and _props_catalog.has(prop_id):
		var pinfo: Dictionary = _as_dict(_props_catalog[prop_id])
		var q: String = str(pinfo.get("quadrant", "QUAD_DESK"))
		if q in VALID_QUADRANTS:
			return q
	return "QUAD_DESK"


func _quadrant_label_zh(quadrant: String) -> String:
	match quadrant:
		"QUAD_DESK":
			return _tr_key("hud.quad_desk", "书桌")
		"QUAD_WINDOW":
			return _tr_key("hud.quad_window", "雨窗")
		"QUAD_KITCHEN_CORNER":
			return _tr_key("hud.quad_kitchen", "餐角")
		"QUAD_SHELF":
			return _tr_key("hud.quad_shelf", "陈列架")
		_:
			return str(QUAD_LABEL_FALLBACK.get(quadrant, "书桌"))


func _format_slot_label(slot_id: String) -> String:
	match slot_id:
		"slot_1":
			return "档案一"
		"slot_2":
			return "档案二"
		"slot_3":
			return "档案三"
		"p0_showcase":
			return "三笔短笺"
		_:
			return slot_id


func _join_segments(raw_segments: Variant) -> String:
	if typeof(raw_segments) == TYPE_STRING:
		return str(raw_segments)
	if typeof(raw_segments) != TYPE_ARRAY:
		return ""
	var parts: PackedStringArray = PackedStringArray()
	for seg: Variant in (raw_segments as Array):
		parts.append(str(seg))
	return "".join(parts)


func _escape_bbcode(raw: String) -> String:
	return raw.replace("[", "[lb]").replace("]", "[rb]")


func _as_dict(v: Variant) -> Dictionary:
	if typeof(v) == TYPE_DICTIONARY:
		return v as Dictionary
	return {}


func _as_array(v: Variant) -> Array:
	if typeof(v) == TYPE_ARRAY:
		return v as Array
	return []


func _clear_children(container: Node) -> void:
	if container == null:
		return
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _kill_tween(tw: Tween) -> void:
	if tw != null and tw.is_valid():
		tw.kill()
