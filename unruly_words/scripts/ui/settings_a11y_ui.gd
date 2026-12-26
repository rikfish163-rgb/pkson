class_name SettingsA11yUI
extends Control
## 《字不听话》v8.0.6 全功能设置与无障碍中心（手工棉纸活页信笺风格）。
## 完整对接 SoulLedger.settings (SettingsDomain)、AudioDirector (6 总线) 与离线开源许可查阅。

signal closed()
signal restart_node_requested()
signal back_to_title_requested()
signal setting_updated(key: String, value: Variant)

const FONT_PATH := "res://assets/fonts/PaperDesk.ttf"
const EDITORIAL_THEME_PATH := "res://scripts/ui/editorial_theme.gd"
const PAPER_TILE_PATH := "res://assets/textures/editorial_2d/paper_cotton_tile.png"
const STAMP_ICON_PATH := "res://assets/textures/editorial_2d/postmark_stamp_alpha.png"
const WAX_SEAL_ICON_PATH := "res://assets/textures/editorial_2d/wax_seal_emblem_alpha.png"
const LOCALIZATION_PATH := "res://data/localization_zh.json"

const LICENSE_PATH := "res://LICENSE"
const AI_DISCLOSURE_PATH := "res://AI_DISCLOSURE.md"
const OFL_PATH := "res://assets/fonts/OFL.txt"
const SOURCES_PATH := "res://assets/external/SOURCES.md"

const FONT_SCALES: Array[float] = [1.0, 1.2, 1.35]
const BUS_ORDER: Array[String] = ["Master", "BGM", "Ambience", "SFX", "UI", "Voice"]
const DEFAULT_BUS_DB: Dictionary = {
	"Master": 0.0,
	"BGM": -6.0,
	"Ambience": -10.0,
	"SFX": -2.0,
	"UI": -4.0,
	"Voice": -5.0,
}
const BUS_TO_SETTINGS_KEY: Dictionary = {
	"Master": "master_vol_db",
	"SFX": "sfx_vol_db",
	"Ambience": "ambience_vol_db",
}

const DEFAULT_SETTINGS: Dictionary = {
	"font_scale": 1.0,
	"colorblind_dual_encoding": false,
	"high_contrast": false,
	"reduced_motion": false,
	"mute_captions": false,
	"subtitles": true,
	"tap_replace_drag": false,
	"do_not_prompt_reconcile": false,
	"master_vol_db": 0.0,
	"sfx_vol_db": 0.0,
	"ambience_vol_db": 0.0,
	"muted": false,
	"haptics_enabled": true,
	"language": "zh_CN",
	"offline_only": true,
	"last_active_slot_id": "",
}

const FALLBACK_STRINGS: Dictionary = {
	"settings.title": "设置中心",
	"settings.resume": "继续回到桌边",
	"settings.restart_node": "重开本节",
	"settings.back_to_title": "返回标题页",
	"settings.section_audio": "声音与混音",
	"settings.vol_master": "主音量",
	"settings.vol_bgm": "背景音乐",
	"settings.vol_ambience": "环境雨声与风声",
	"settings.vol_sfx": "桌面拟音",
	"settings.vol_ui": "界面音效",
	"settings.vol_voice": "语音播报",
	"settings.mute_all": "一键静音",
	"settings.section_visual": "字号与护眼",
	"settings.font_scale": "字号缩放",
	"settings.font_scale_100": "1.0x 标准",
	"settings.font_scale_120": "1.2x 大字",
	"settings.font_scale_135": "1.35x 清晰大字",
	"settings.colorblind_dual_encode": "色盲安全双编码（色彩 + 图标 + 线型）",
	"settings.high_contrast_paper": "高对比度护眼底衬（WCAG AAA）",
	"settings.reduce_motion": "减少动态与防眩晕",
	"settings.visual_audio_cues": "静音视觉拟音字幕",
	"settings.subtitles_toggle": "环境与语音文本字幕",
	"settings.haptics_tier": "触觉反馈",
	"settings.section_input": "操控与无障碍",
	"settings.tap_replace_drag": "单手纯点击替代拖拽",
	"settings.section_safety": "家庭安全边界",
	"settings.do_not_prompt_reconcile": "不提示原生家庭和解",
	"settings.do_not_prompt_reconcile_desc": "开启后，本局与后续节点不再出现原生家庭和解提示。",
	"a11y_keys.title": "键盘快捷键速查表",
	"a11y_keys.tab": "切换下一个 / 上一个可交互词块或桌面物件焦点",
	"a11y_keys.space": "主动词操作（在当前焦点词块上划删 / 撑开 / 落笔）",
	"a11y_keys.enter": "显式提交 / 盖章确认当前草稿",
	"a11y_keys.backspace": "反向拖回 / 撤回当前草稿改动",
	"a11y_keys.marquee": "切换框选模式",
	"a11y_keys.quadrant": "切换上一个 / 下一个房间象限",
	"a11y_keys.journal": "打开 / 收起 soul.md 手账抽屉",
	"a11y_keys.escape": "暂停与设置菜单",
	"compliance.title": "离线合规与开源许可",
	"compliance.offline_policy": "本作品 100% 纯离线本地运行，无任何联网权限，不调用云端大模型，不采集或上传任何个人数据。",
	"compliance.ai_disclosure": "开发期曾使用 AI 辅助代码与文本校对；运行时 0% 生成式 AI，所有剧情与回应均为本地确定性执行。",
	"compliance.oss_licenses": "游戏引擎：Godot 4.8.stable（MIT）；自研代码与脚本：MIT；中文字体：Paper Desk / 霞鹜文楷（SIL OFL 1.1）；3D 模型与贴图：Poly Haven / Kenney（CC0 1.0）；人声与拟音：Mozilla Common Voice CC0 1.0 / 自研 CC0 拟音。",
}

const FALLBACK_LICENSE_TEXT := """MIT License

Copyright (c) 2026 《字不听话》 (Unruly Words) contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

说明：原创代码与脚本采用 MIT 许可；第三方字体、3D 模型与音频各自保留其开源/CC0 许可（详见 AI_DISCLOSURE.md 与 OFL.txt）。"""

const FALLBACK_AI_DISCLOSURE_TEXT := """# AI 使用披露 / AI Disclosure — 《字不听话》v8.0.6

1. 运行期零联网与零生成式 AI：
   - 客户端 100% 纯离线本地运行（permissions/internet = false）。
   - 运行时 0% 云端请求、0% 大模型推理、0% 用户遥测或心理画像上传。
   - 所有叙事文本、词块代数与手账编译均为本地确定性执行。

2. 开发期辅助披露：
   - 代码与文档：GDScript、着色器与工程工具由开发者与 AI 编码代理协作编写并经本地自动化测试核验。
   - 3D 与音频：Blender Python 脚本建模结合 Poly Haven / Kenney CC0 资产；环境音与拟音由 Python DSP + FFmpeg 离线合成；天气播报语音来自 Mozilla Common Voice CC0 真人录音（非克隆、非合成）。
   - 2D 纸面视觉：经本地色彩协调管线（Harmony Pass 饱和度钳制与暖棉纸肌理融合）离线生成。"""

const FALLBACK_OFL_TEXT := """Copyright 2021-2026 LXGW (https://github.com/lxgw/LxgwWenKai), with Reserved Font Name '霞鹜', 'LXGW'.
Copyright 2020 The Klee Project Authors (https://github.com/fontworks-fonts/Klee)

This Font Software (subsetted as PaperDesk.ttf) is licensed under the SIL Open Font License, Version 1.1.
https://openfontlicense.org

SIL OPEN FONT LICENSE Version 1.1 - 26 February 2007

Permission is hereby granted, free of charge, to any person obtaining a copy of the Font Software,
to use, study, copy, merge, embed, modify, redistribute, and sell modified and unmodified copies
of the Font Software, subject to the following conditions:
1) Neither the Font Software nor any of its individual components, in Original or Modified Versions, may be sold by itself.
2) Original or Modified Versions of the Font Software may be bundled, redistributed and/or sold with any software, provided that each copy contains the above copyright notice and this license.
3) No Modified Version of the Font Software may use the Reserved Font Name(s) unless explicit written permission is granted by the corresponding Copyright Holder.
4) The name(s) of the Copyright Holder(s) or the Author(s) of the Font Software shall not be used to promote, endorse or advertise any Modified Version, except to acknowledge their contribution(s).
5) The Font Software, modified or unmodified, in part or in whole, must be distributed entirely under this license.

THE FONT SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND."""

const FALLBACK_SOURCES_TEXT := """# 《字不听话》第三方开源素材与离线合规摘要

- 游戏引擎：Godot Engine 4.8.stable（MIT License）
- 中文字体：PaperDesk.ttf — 源自霞鹜文楷 LXGW WenKai Regular / Klee（SIL Open Font License 1.1）
- 3D 静态资产、HDRI 与 PBR 贴图：Poly Haven & Kenney（CC0 1.0 Public Domain）
- 真人语音采样：Mozilla Common Voice zh-TW（CC0 1.0，本地天气播报单句，无语音克隆）
- 桌面拟音与环境声景：Python SciPy / NumPy + FFmpeg 纯离线程序化合成（CC0 / MIT）"""

var _i18n: Dictionary = {}
var _font: Font = null
var _local_settings: Dictionary = DEFAULT_SETTINGS.duplicate(true)
var _bus_linear: Dictionary = {}
var _current_phase: String = "lamp"
var _in_gameplay: bool = true
var _active_tab: int = 0
var _active_doc_key: String = "license"
var _updating_ui: bool = false
var _fade_tween: Tween = null

# EventBus 连接追踪（确保 _exit_tree 100% 干净解绑）
var _cb_settings_changed: Callable
var _cb_light_phase_changed: Callable
var _cb_bus_config_changed: Callable

# 核心节点引用
var _backdrop: ColorRect
var _outer_margin: MarginContainer
var _sheet_panel: PanelContainer
var _paper_tex_overlay: TextureRect
var _header_seal_icon: TextureRect
var _header_seal_fallback: PanelContainer
var _title_label: Label
var _subtitle_label: Label
var _btn_top_resume: Button

var _tab_buttons: Array[Button] = []
var _tab_pages: Array[Control] = []

# Tab 0: 字号与护眼
var _font_scale_buttons: Dictionary = {} # float -> Button
var _toggle_buttons: Dictionary = {}     # setting_key -> Button
var _toggle_cards: Array[PanelContainer] = []

# Tab 1: 操控与无障碍
var _shortcut_rows: Array[PanelContainer] = []
var _shortcut_key_labels: Array[Label] = []
var _shortcut_desc_labels: Array[Label] = []

# Tab 2: 家庭安全硬锁
var _safety_card: PanelContainer
var _safety_status_pill: Label
var _safety_desc_label: Label
var _safety_note_label: Label

# Tab 3: 声音与 6 总线混音
var _btn_reset_audio: Button
var _bus_sliders: Dictionary = {}        # bus_name -> HSlider
var _bus_value_labels: Dictionary = {}   # bus_name -> Label
var _bus_title_labels: Dictionary = {}   # bus_name -> Label
var _bus_cards: Array[PanelContainer] = []
var _slider_knob_normal: Texture2D
var _slider_knob_hover: Texture2D

# Tab 4: 离线合规与开源许可
var _compliance_summary_card: PanelContainer
var _compliance_badge_label: Label
var _compliance_summary_label: Label
var _doc_buttons: Dictionary = {}        # doc_key -> Button
var _doc_path_label: Label
var _doc_viewer_panel: PanelContainer
var _doc_rich_text: RichTextLabel

# 底部操作栏
var _footer_badge_label: Label
var _btn_back_title: Button
var _btn_restart_node: Button
var _btn_resume: Button

# 统一字体层级登记表：[{node: Control, role: String}]
var _styled_text_nodes: Array[Dictionary] = []
var _dividers: Array[ColorRect] = []
var _sub_cards: Array[PanelContainer] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS

	_init_default_bus_linear()
	_load_localization()
	_load_safe_assets()
	_build_knob_textures()
	_build_ui()
	_connect_event_bus()
	refresh_from_domains()
	_apply_visual_style()
	_select_doc(_active_doc_key)
	switch_tab(0)


func _exit_tree() -> void:
	_kill_fade_tween()
	_disconnect_event_bus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close_settings()
		if get_viewport() != null:
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var ke: InputEventKey = event
		if ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
			close_settings()
			if get_viewport() != null:
				get_viewport().set_input_as_handled()


# ==============================================================================
# 公开接口（Public API）
# ==============================================================================

func open_settings(in_gameplay: bool = true) -> void:
	_in_gameplay = in_gameplay
	if _btn_restart_node != null:
		_btn_restart_node.visible = _in_gameplay
	if _btn_back_title != null:
		_btn_back_title.visible = _in_gameplay

	refresh_from_domains()
	_apply_visual_style()
	_kill_fade_tween()
	visible = true

	var reduce_motion: bool = bool(_local_settings.get("reduced_motion", false))
	if reduce_motion or not is_inside_tree():
		modulate.a = 1.0
	else:
		modulate.a = 0.0
		_fade_tween = create_tween()
		_fade_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_fade_tween.tween_property(self, "modulate:a", 1.0, 0.16)

	if _btn_resume != null and _btn_resume.is_inside_tree():
		_btn_resume.grab_focus()


func close_settings(emit_closed: bool = true) -> void:
	_kill_fade_tween()
	visible = false
	modulate.a = 1.0
	if emit_closed:
		closed.emit()


func open_compliance_tab(doc_key: String = "license", in_gameplay: bool = false) -> void:
	open_settings(in_gameplay)
	switch_tab(4)
	_select_doc(doc_key)


func switch_tab(tab_idx: int) -> void:
	if _tab_pages.is_empty():
		return
	_active_tab = clampi(tab_idx, 0, _tab_pages.size() - 1)
	for i: int in range(_tab_pages.size()):
		_tab_pages[i].visible = (i == _active_tab)
	_refresh_tab_button_styles()


func refresh_from_domains() -> void:
	_updating_ui = true

	# 1. 同步 SettingsDomain (通过 SoulLedger.settings)
	var ledger: Node = _get_soul_ledger()
	if ledger != null:
		var s_dom: Variant = ledger.get("settings")
		if s_dom != null and s_dom.has_method("get_all"):
			var loaded: Variant = s_dom.call("get_all")
			if loaded is Dictionary:
				for k: Variant in (loaded as Dictionary).keys():
					_local_settings[String(k)] = (loaded as Dictionary)[k]

	# 从持久化 dB 推导默认线性音量（当无 AudioDirector 时兜底）
	for bus_name: String in BUS_TO_SETTINGS_KEY.keys():
		var skey: String = String(BUS_TO_SETTINGS_KEY[bus_name])
		var db_val: float = float(_local_settings.get(skey, DEFAULT_BUS_DB.get(bus_name, 0.0)))
		_bus_linear[bus_name] = 0.0 if db_val <= -79.0 else clampf(db_to_linear(db_val), 0.0, 1.0)

	# 2. 同步 AudioDirector 实时 6 总线与静音状态
	var audio: Node = _get_audio_director()
	if audio != null:
		if audio.has_method("get_bus_volumes"):
			var vols: Variant = audio.call("get_bus_volumes")
			if vols is Dictionary:
				var vdict: Dictionary = vols
				for bus_name: String in BUS_ORDER:
					if vdict.has(bus_name):
						_bus_linear[bus_name] = clampf(float(vdict[bus_name]), 0.0, 1.0)
		if audio.has_method("is_muted"):
			_local_settings["muted"] = bool(audio.call("is_muted"))

	_sync_controls_from_state()
	_updating_ui = false


func get_current_settings() -> Dictionary:
	return _local_settings.duplicate(true)


func set_bus_volume_percent(bus_name: String, percent: float) -> void:
	if not (bus_name in BUS_ORDER):
		return
	var clamped_pct: float = clampf(percent, 0.0, 100.0)
	_apply_bus_change(bus_name, clamped_pct / 100.0, true)
	_updating_ui = true
	if _bus_sliders.has(bus_name):
		var slider: HSlider = _bus_sliders[bus_name]
		slider.value = roundf(clamped_pct)
	_update_bus_label(bus_name)
	_updating_ui = false


func set_bus_volume_db(bus_name: String, db: float) -> void:
	if not (bus_name in BUS_ORDER):
		return
	var clamped_db: float = clampf(db, -80.0, 6.0)
	var lin: float = 0.0 if clamped_db <= -79.0 else clampf(db_to_linear(clamped_db), 0.0, 1.0)
	set_bus_volume_percent(bus_name, lin * 100.0)


# ==============================================================================
# 资源安全加载与本地化
# ==============================================================================

func _init_default_bus_linear() -> void:
	for bus_name: String in BUS_ORDER:
		var def_db: float = float(DEFAULT_BUS_DB.get(bus_name, 0.0))
		_bus_linear[bus_name] = clampf(db_to_linear(def_db), 0.0, 1.0)


func _load_localization() -> void:
	_i18n = FALLBACK_STRINGS.duplicate()
	if not FileAccess.file_exists(LOCALIZATION_PATH):
		return
	var f: FileAccess = FileAccess.open(LOCALIZATION_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		var strings_var: Variant = (parsed as Dictionary).get("strings", {})
		if strings_var is Dictionary:
			var sdict: Dictionary = strings_var
			for k: Variant in sdict.keys():
				_i18n[String(k)] = String(sdict[k])


func _tr_key(key: String, fallback: String = "") -> String:
	if _i18n.has(key):
		return String(_i18n[key])
	if not fallback.is_empty():
		return fallback
	return String(FALLBACK_STRINGS.get(key, key))


func _load_safe_assets() -> void:
	if ResourceLoader.exists(FONT_PATH):
		var loaded_font: Resource = load(FONT_PATH)
		if loaded_font is Font:
			_font = loaded_font


func _safe_load_texture(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var res: Resource = load(path)
	if res is Texture2D:
		return res
	return null


func _read_offline_text_file(res_path: String, fallback_text: String) -> Dictionary:
	if FileAccess.file_exists(res_path):
		var f: FileAccess = FileAccess.open(res_path, FileAccess.READ)
		if f != null:
			var txt: String = f.get_as_text().strip_edges()
			f.close()
			if not txt.is_empty():
				return {"text": txt, "from_disk": true}
	return {"text": fallback_text, "from_disk": false}


func _build_knob_textures() -> void:
	_slider_knob_normal = _make_disc_texture(20, Color("F7F1E5"), Color("8C7355"), Color("B33727"))
	_slider_knob_hover = _make_disc_texture(22, Color("FFFDF8"), Color("B33727"), Color("DC4233"))


func _make_disc_texture(px: int, fill_col: Color, ring_col: Color, core_col: Color) -> Texture2D:
	var img: Image = Image.create(px, px, false, Image.FORMAT_RGBA8)
	var center: float = (float(px) - 1.0) * 0.5
	var radius: float = float(px) * 0.46
	for y: int in range(px):
		for x: int in range(px):
			var d: float = Vector2(float(x) - center, float(y) - center).length()
			if d > radius + 0.8:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			elif d > radius - 1.8:
				var alpha: float = clampf(radius + 0.8 - d, 0.0, 1.0)
				img.set_pixel(x, y, Color(ring_col.r, ring_col.g, ring_col.b, alpha))
			elif d < radius * 0.36:
				img.set_pixel(x, y, core_col)
			else:
				img.set_pixel(x, y, fill_col)
	return ImageTexture.create_from_image(img)


# ==============================================================================
# Autoload 安全桥接与 EventBus 生命周期
# ==============================================================================

func _get_event_bus() -> Node:
	return get_node_or_null("/root/EventBus") if is_inside_tree() else null


func _get_soul_ledger() -> Node:
	return get_node_or_null("/root/SoulLedger") if is_inside_tree() else null


func _get_audio_director() -> Node:
	return get_node_or_null("/root/AudioDirector") if is_inside_tree() else null


func _play_ui_click() -> void:
	if _updating_ui:
		return
	if bool(_local_settings.get("muted", false)):
		return
	var audio: Node = _get_audio_director()
	if audio != null and audio.has_method("play"):
		audio.call("play", "click")


func _connect_event_bus() -> void:
	var bus: Node = _get_event_bus()
	if bus == null:
		return
	_cb_settings_changed = _on_external_settings_changed
	if bus.has_signal("settings_changed") and not bus.is_connected("settings_changed", _cb_settings_changed):
		bus.connect("settings_changed", _cb_settings_changed)

	_cb_light_phase_changed = _on_light_phase_changed
	if bus.has_signal("light_phase_changed") and not bus.is_connected("light_phase_changed", _cb_light_phase_changed):
		bus.connect("light_phase_changed", _cb_light_phase_changed)

	var audio_bridge: Variant = bus.get("audio")
	if audio_bridge != null and audio_bridge.has_signal("bus_config_changed"):
		_cb_bus_config_changed = _on_external_bus_config_changed
		if not audio_bridge.is_connected("bus_config_changed", _cb_bus_config_changed):
			audio_bridge.connect("bus_config_changed", _cb_bus_config_changed)


func _disconnect_event_bus() -> void:
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus == null:
		return
	if _cb_settings_changed.is_valid() and bus.has_signal("settings_changed") and bus.is_connected("settings_changed", _cb_settings_changed):
		bus.disconnect("settings_changed", _cb_settings_changed)
	if _cb_light_phase_changed.is_valid() and bus.has_signal("light_phase_changed") and bus.is_connected("light_phase_changed", _cb_light_phase_changed):
		bus.disconnect("light_phase_changed", _cb_light_phase_changed)
	var audio_bridge: Variant = bus.get("audio")
	if audio_bridge != null and _cb_bus_config_changed.is_valid() and audio_bridge.has_signal("bus_config_changed"):
		if audio_bridge.is_connected("bus_config_changed", _cb_bus_config_changed):
			audio_bridge.disconnect("bus_config_changed", _cb_bus_config_changed)


func _on_external_settings_changed(new_settings: Dictionary) -> void:
	if _updating_ui:
		return
	_updating_ui = true
	for k: Variant in new_settings.keys():
		_local_settings[String(k)] = new_settings[k]
	_sync_controls_from_state()
	_apply_visual_style()
	_updating_ui = false


func _on_light_phase_changed(phase_id: String, _duration: float) -> void:
	if phase_id in ArtPaletteTokens.PHASES:
		_current_phase = phase_id
		_apply_visual_style()


func _on_external_bus_config_changed(bus_name: String, db: float, muted: bool) -> void:
	if _updating_ui:
		return
	_updating_ui = true
	_local_settings["muted"] = muted
	if bus_name in BUS_ORDER:
		_bus_linear[bus_name] = 0.0 if db <= -79.0 else clampf(db_to_linear(db), 0.0, 1.0)
	_sync_controls_from_state()
	_updating_ui = false


# ==============================================================================
# UI 构建（手工棉纸活页信笺布局 · 1280x720 & 1.35x 自适应零裁切）
# ==============================================================================

func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "Backdrop"
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.07, 0.10, 0.14, 0.76)
	add_child(_backdrop)

	_outer_margin = MarginContainer.new()
	_outer_margin.name = "OuterMargin"
	_outer_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_outer_margin.add_theme_constant_override("margin_left", 44)
	_outer_margin.add_theme_constant_override("margin_right", 44)
	_outer_margin.add_theme_constant_override("margin_top", 24)
	_outer_margin.add_theme_constant_override("margin_bottom", 24)
	add_child(_outer_margin)

	_sheet_panel = PanelContainer.new()
	_sheet_panel.name = "StationerySheet"
	_sheet_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sheet_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_outer_margin.add_child(_sheet_panel)

	# 棉纸肌理轻叠层（存在则启用，低不透明度保持 WCAG AAA >= 13:1 对比度）
	var paper_tex: Texture2D = _safe_load_texture(PAPER_TILE_PATH)
	if paper_tex != null:
		_paper_tex_overlay = TextureRect.new()
		_paper_tex_overlay.name = "CottonPaperGrain"
		_paper_tex_overlay.texture = paper_tex
		_paper_tex_overlay.stretch_mode = TextureRect.STRETCH_TILE
		_paper_tex_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_paper_tex_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_paper_tex_overlay.modulate = Color(1.0, 0.98, 0.95, 0.08)
		_sheet_panel.add_child(_paper_tex_overlay)

	var inner_margin := MarginContainer.new()
	inner_margin.name = "SheetPadding"
	inner_margin.add_theme_constant_override("margin_left", 26)
	inner_margin.add_theme_constant_override("margin_right", 26)
	inner_margin.add_theme_constant_override("margin_top", 18)
	inner_margin.add_theme_constant_override("margin_bottom", 16)
	_sheet_panel.add_child(inner_margin)

	var main_vbox := VBoxContainer.new()
	main_vbox.name = "MainVBox"
	main_vbox.add_theme_constant_override("separation", 10)
	inner_margin.add_child(main_vbox)

	_build_header(main_vbox)
	_add_brass_divider(main_vbox)
	_build_tab_bar(main_vbox)

	var pages_host := Control.new()
	pages_host.name = "TabPagesHost"
	pages_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(pages_host)

	_tab_pages.clear()
	_tab_pages.append(_build_tab_visual_eyecare(pages_host))
	_tab_pages.append(_build_tab_input_a11y(pages_host))
	_tab_pages.append(_build_tab_family_safety(pages_host))
	_tab_pages.append(_build_tab_audio_mixer(pages_host))
	_tab_pages.append(_build_tab_offline_compliance(pages_host))

	_add_brass_divider(main_vbox)
	_build_footer(main_vbox)


func _build_header(parent: VBoxContainer) -> void:
	var header_hbox := HBoxContainer.new()
	header_hbox.name = "HeaderBar"
	header_hbox.add_theme_constant_override("separation", 14)
	header_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(header_hbox)

	var stamp_tex: Texture2D = _safe_load_texture(WAX_SEAL_ICON_PATH)
	if stamp_tex == null:
		stamp_tex = _safe_load_texture(STAMP_ICON_PATH)

	if stamp_tex != null:
		_header_seal_icon = TextureRect.new()
		_header_seal_icon.texture = stamp_tex
		_header_seal_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_header_seal_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_header_seal_icon.custom_minimum_size = Vector2(36, 36)
		_header_seal_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		header_hbox.add_child(_header_seal_icon)
	else:
		_header_seal_fallback = PanelContainer.new()
		_header_seal_fallback.custom_minimum_size = Vector2(34, 34)
		var seal_lbl := Label.new()
		seal_lbl.text = "印"
		seal_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		seal_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_register_text(seal_lbl, "seal")
		_header_seal_fallback.add_child(seal_lbl)
		header_hbox.add_child(_header_seal_fallback)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 2)
	header_hbox.add_child(title_box)

	_title_label = Label.new()
	_title_label.name = "TitleLabel"
	_title_label.text = _tr_key("settings.title", "设置中心")
	_register_text(_title_label, "title")
	title_box.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.name = "SubtitleLabel"
	_subtitle_label.text = "护眼字号 · 单手与全键盘无障碍 · 叙事安全边界 · 六总线混音 · 纯离线开源透明"
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_register_text(_subtitle_label, "caption")
	title_box.add_child(_subtitle_label)

	_btn_top_resume = Button.new()
	_btn_top_resume.name = "TopResumeButton"
	_btn_top_resume.text = _tr_key("settings.resume", "继续回到桌边") + " (Esc)"
	_btn_top_resume.focus_mode = Control.FOCUS_ALL
	_btn_top_resume.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_btn_top_resume.pressed.connect(func() -> void:
		_play_ui_click()
		close_settings()
	)
	_register_text(_btn_top_resume, "button")
	header_hbox.add_child(_btn_top_resume)


func _build_tab_bar(parent: VBoxContainer) -> void:
	var tab_hbox := HBoxContainer.new()
	tab_hbox.name = "LooseLeafTabBar"
	tab_hbox.add_theme_constant_override("separation", 8)
	parent.add_child(tab_hbox)

	var tab_titles: Array[String] = [
		"1. 字号与护眼",
		"2. 操控与无障碍",
		"3. 家庭安全硬锁",
		"4. 声音与混音",
		"5. 离线与开源许可",
	]
	_tab_buttons.clear()
	for idx: int in range(tab_titles.size()):
		var btn := Button.new()
		btn.name = "TabBtn_%d" % idx
		btn.text = tab_titles[idx]
		btn.focus_mode = Control.FOCUS_ALL
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var captured_idx: int = idx
		btn.pressed.connect(func() -> void:
			_play_ui_click()
			switch_tab(captured_idx)
		)
		_register_text(btn, "tab")
		tab_hbox.add_child(btn)
		_tab_buttons.append(btn)


func _make_scrollable_page(host: Control, page_name: String) -> Array:
	var sc := ScrollContainer.new()
	sc.name = page_name
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	host.add_child(sc)

	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 4)
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_top", 4)
	pad.add_theme_constant_override("margin_bottom", 6)
	sc.add_child(pad)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 10)
	pad.add_child(vbox)
	return [sc, vbox]


# --- Tab 0: 字号与护眼 ---
func _build_tab_visual_eyecare(host: Control) -> Control:
	var pair: Array = _make_scrollable_page(host, "PageVisualEyecare")
	var page: Control = pair[0]
	var vbox: VBoxContainer = pair[1]

	# 字号三档分段选择卡
	var font_card := _make_sub_card()
	font_card.name = "FontScaleCard"
	vbox.add_child(font_card)

	var f_vbox := VBoxContainer.new()
	f_vbox.add_theme_constant_override("separation", 8)
	font_card.add_child(f_vbox)

	var f_header := HBoxContainer.new()
	f_header.add_theme_constant_override("separation", 12)
	f_vbox.add_child(f_header)

	var f_title := Label.new()
	f_title.text = _tr_key("settings.font_scale", "字号缩放")
	f_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_register_text(f_title, "section")
	f_header.add_child(f_title)

	var f_hint := Label.new()
	f_hint.text = "实时缩放全界面字号（适配 1280×720 无裁切）"
	_register_text(f_hint, "caption")
	f_header.add_child(f_hint)

	var seg_hbox := HBoxContainer.new()
	seg_hbox.name = "FontScaleSegments"
	seg_hbox.add_theme_constant_override("separation", 10)
	f_vbox.add_child(seg_hbox)

	var scale_specs: Array[Dictionary] = [
		{"scale": 1.0, "label": _tr_key("settings.font_scale_100", "1.0x 标准")},
		{"scale": 1.2, "label": _tr_key("settings.font_scale_120", "1.2x 大字")},
		{"scale": 1.35, "label": _tr_key("settings.font_scale_135", "1.35x 清晰大字")},
	]
	for spec: Dictionary in scale_specs:
		var s_val: float = float(spec["scale"])
		var s_btn := Button.new()
		s_btn.name = "FontScaleBtn_%d" % int(roundf(s_val * 100.0))
		s_btn.text = String(spec["label"])
		s_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s_btn.focus_mode = Control.FOCUS_ALL
		s_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var captured_scale: float = s_val
		s_btn.pressed.connect(func() -> void:
			if _updating_ui:
				return
			_play_ui_click()
			_on_font_scale_selected(captured_scale)
		)
		_register_text(s_btn, "button")
		seg_hbox.add_child(s_btn)
		_font_scale_buttons[s_val] = s_btn

	# 护眼与视觉无障碍开关组
	_add_toggle_row(
		vbox,
		"high_contrast",
		_tr_key("settings.high_contrast_paper", "高对比度护眼底衬"),
		"将棉纸与墨色拉升至 WCAG AAA 纯净高对比（正文 ≥ 14:1，按钮与边线加粗清晰）。"
	)
	_add_toggle_row(
		vbox,
		"colorblind_dual_encoding",
		_tr_key("settings.colorblind_dual_encode", "色盲安全双编码（色彩 + 图标 + 线型）"),
		"所有词块状态、开关与交互提示同时以几何符号、文字标签与边框线型区分，不依赖单一红绿辨色。"
	)
	_add_toggle_row(
		vbox,
		"reduced_motion",
		_tr_key("settings.reduce_motion", "减少动态与防眩晕"),
		"关闭微震屏、镜头摇摆与界面过渡渐变，静音波纹降级为柔和静态亮边。"
	)
	_add_toggle_row(
		vbox,
		"mute_captions",
		_tr_key("settings.visual_audio_cues", "静音视觉字幕") + "（拟音与方位提示）",
		"在屏幕底部展示桌面拟音纸签气泡（如「[叩 · 瓷碗轻响]」）与声音来源边缘微光。"
	)
	_add_toggle_row(
		vbox,
		"subtitles",
		"环境与语音文本字幕",
		"始终展示电台天气播报与环境声景的同步中文字幕。"
	)

	return page


# --- Tab 1: 操控与无障碍 ---
func _build_tab_input_a11y(host: Control) -> Control:
	var pair: Array = _make_scrollable_page(host, "PageInputA11y")
	var page: Control = pair[0]
	var vbox: VBoxContainer = pair[1]

	_add_toggle_row(
		vbox,
		"tap_replace_drag",
		"单手纯点击替代拖拽",
		"开启后无需按住拖拽：点击词块即可选中/划除/落槽，拆火漆封等手势均提供一键无障碍完成。"
	)
	_add_toggle_row(
		vbox,
		"haptics_enabled",
		_tr_key("settings.haptics_tier", "触觉反馈"),
		"在支持震动的手柄或触控设备上，为敲击回车、盖下印泥与词块落槽提供柔和物理震感。"
	)

	# 键盘快捷键速查表
	var keys_card := _make_sub_card()
	keys_card.name = "KeyboardShortcutsCard"
	vbox.add_child(keys_card)

	var k_vbox := VBoxContainer.new()
	k_vbox.add_theme_constant_override("separation", 8)
	keys_card.add_child(k_vbox)

	var k_header := HBoxContainer.new()
	k_header.add_theme_constant_override("separation", 10)
	k_vbox.add_child(k_header)

	var k_title := Label.new()
	k_title.text = _tr_key("a11y_keys.title", "键盘快捷键") + "速查表"
	k_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_register_text(k_title, "section")
	k_header.add_child(k_title)

	var k_badge := Label.new()
	k_badge.text = "支持 100% 纯键盘无鼠通关"
	_register_text(k_badge, "accent_caption")
	k_header.add_child(k_badge)

	var shortcuts: Array[Dictionary] = [
		{"key": "Tab / Shift+Tab", "desc": _strip_key_prefix(_tr_key("a11y_keys.tab"))},
		{"key": "Space", "desc": _strip_key_prefix(_tr_key("a11y_keys.space"))},
		{"key": "Enter", "desc": _strip_key_prefix(_tr_key("a11y_keys.enter"))},
		{"key": "Backspace", "desc": _strip_key_prefix(_tr_key("a11y_keys.backspace"))},
		{"key": "M", "desc": _strip_key_prefix(_tr_key("a11y_keys.marquee"))},
		{"key": "Q / R", "desc": _strip_key_prefix(_tr_key("a11y_keys.quadrant"))},
		{"key": "J", "desc": _strip_key_prefix(_tr_key("a11y_keys.journal"))},
		{"key": "Esc", "desc": _strip_key_prefix(_tr_key("a11y_keys.escape"))},
	]

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	k_vbox.add_child(grid)

	for item: Dictionary in shortcuts:
		var row_card := PanelContainer.new()
		row_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(row_card)
		_shortcut_rows.append(row_card)

		var r_hbox := HBoxContainer.new()
		r_hbox.add_theme_constant_override("separation", 10)
		row_card.add_child(r_hbox)

		var key_cap := PanelContainer.new()
		key_cap.name = "Keycap"
		key_cap.custom_minimum_size = Vector2(126, 28)
		key_cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r_hbox.add_child(key_cap)

		var key_lbl := Label.new()
		key_lbl.text = String(item["key"])
		key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_register_text(key_lbl, "keycap")
		key_cap.add_child(key_lbl)
		_shortcut_key_labels.append(key_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = String(item["desc"])
		desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_register_text(desc_lbl, "caption")
		r_hbox.add_child(desc_lbl)
		_shortcut_desc_labels.append(desc_lbl)

	return page


# --- Tab 2: 家庭安全硬锁 ---
func _build_tab_family_safety(host: Control) -> Control:
	var pair: Array = _make_scrollable_page(host, "PageFamilySafety")
	var page: Control = pair[0]
	var vbox: VBoxContainer = pair[1]

	_safety_card = PanelContainer.new()
	_safety_card.name = "FamilySafetyHardLockCard"
	_safety_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(_safety_card)

	var s_vbox := VBoxContainer.new()
	s_vbox.add_theme_constant_override("separation", 14)
	_safety_card.add_child(s_vbox)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	s_vbox.add_child(top_row)

	var badge_title := Label.new()
	badge_title.text = "叙事安全边界硬锁 · 原生家庭议题保护"
	badge_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_register_text(badge_title, "section")
	top_row.add_child(badge_title)

	_safety_status_pill = Label.new()
	_safety_status_pill.name = "SafetyLockStatus"
	_safety_status_pill.text = "当前状态：未开启硬锁"
	_register_text(_safety_status_pill, "accent_caption")
	top_row.add_child(_safety_status_pill)

	# 醒目温和开关行
	var switch_row := HBoxContainer.new()
	switch_row.add_theme_constant_override("separation", 16)
	s_vbox.add_child(switch_row)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 6)
	switch_row.add_child(text_col)

	var main_switch_title := Label.new()
	main_switch_title.text = "不提示原生家庭和解"
	_register_text(main_switch_title, "title_sub")
	text_col.add_child(main_switch_title)

	_safety_desc_label = Label.new()
	_safety_desc_label.name = "SafetyBoundaryDesc"
	_safety_desc_label.text = _tr_key(
		"settings.do_not_prompt_reconcile_desc",
		"开启后，本局与后续节点不再出现原生家庭和解提示。"
	)
	_safety_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_register_text(_safety_desc_label, "body")
	text_col.add_child(_safety_desc_label)

	var lock_btn := _create_toggle_pill_button("do_not_prompt_reconcile")
	lock_btn.name = "ReconcileHardLockToggle"
	lock_btn.custom_minimum_size = Vector2(148, 42)
	switch_row.add_child(lock_btn)

	_add_brass_divider(s_vbox)

	_safety_note_label = Label.new()
	_safety_note_label.text = (
		"边界承诺：\n"
		+ "• 并非所有关系都需要走向和解。开启此开关后，后续全部日程与信笺节点将自动屏蔽原生家庭和解试探与劝解分支。\n"
		+ "• 切换即刻写入本地设置（do_not_prompt_reconcile）并广播至全局叙事边界守卫（EventBus.ledger.safety_boundary_changed）。\n"
		+ "• 保持边界与选择不和解，享有与其他路线完全同等的终幕尊严、纪念物陈列与完整故事收束。"
	)
	_safety_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_register_text(_safety_note_label, "caption")
	s_vbox.add_child(_safety_note_label)

	return page


# --- Tab 3: 声音与 6 总线混音 ---
func _build_tab_audio_mixer(host: Control) -> Control:
	var pair: Array = _make_scrollable_page(host, "PageAudioMixer")
	var page: Control = pair[0]
	var vbox: VBoxContainer = pair[1]

	# 顶部：一键静音 + 恢复默认混音
	var mute_card := _make_sub_card()
	mute_card.name = "MasterMuteCard"
	vbox.add_child(mute_card)

	var m_hbox := HBoxContainer.new()
	m_hbox.add_theme_constant_override("separation", 14)
	mute_card.add_child(m_hbox)

	var m_info := VBoxContainer.new()
	m_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_info.add_theme_constant_override("separation", 3)
	m_hbox.add_child(m_info)

	var m_title := Label.new()
	m_title.text = _tr_key("settings.mute_all", "一键静音")
	_register_text(m_title, "section")
	m_info.add_child(m_title)

	var m_desc := Label.new()
	m_desc.text = "静音全部六路音频总线；配合「静音视觉字幕」可在无声环境下感知完整房间拟音。"
	m_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_register_text(m_desc, "caption")
	m_info.add_child(m_desc)

	_btn_reset_audio = Button.new()
	_btn_reset_audio.name = "ResetAudioMixBtn"
	_btn_reset_audio.text = "恢复默认混音"
	_btn_reset_audio.focus_mode = Control.FOCUS_ALL
	_btn_reset_audio.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_btn_reset_audio.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_btn_reset_audio.pressed.connect(_on_reset_default_mix)
	_register_text(_btn_reset_audio, "button")
	m_hbox.add_child(_btn_reset_audio)

	var mute_btn := _create_toggle_pill_button("muted")
	mute_btn.name = "MuteAllToggle"
	m_hbox.add_child(mute_btn)

	# 6 路总线滑条：Master / BGM / Ambience / SFX / UI / Voice
	var bus_specs: Array[Dictionary] = [
		{"bus": "Master", "label": _tr_key("settings.vol_master", "主音量"), "note": "全局总输出 · 持久化"},
		{"bus": "BGM", "label": _tr_key("settings.vol_bgm", "背景音乐"), "note": "四轨叙事器乐"},
		{"bus": "Ambience", "label": _tr_key("settings.vol_ambience", "环境雨声与风声"), "note": "五相房间环境 · 持久化"},
		{"bus": "SFX", "label": _tr_key("settings.vol_sfx", "桌面拟音"), "note": "纸笔木块印章 · 持久化"},
		{"bus": "UI", "label": _tr_key("settings.vol_ui", "界面音效"), "note": "活页翻动与轻触"},
		{"bus": "Voice", "label": _tr_key("settings.vol_voice", "语音播报"), "note": "窗边电台人声"},
	]

	var mixer_grid := GridContainer.new()
	mixer_grid.name = "SixBusGrid"
	mixer_grid.columns = 2
	mixer_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mixer_grid.add_theme_constant_override("h_separation", 12)
	mixer_grid.add_theme_constant_override("v_separation", 10)
	vbox.add_child(mixer_grid)

	for spec: Dictionary in bus_specs:
		var bus_name: String = String(spec["bus"])
		var b_card := _make_sub_card()
		b_card.name = "BusCard_%s" % bus_name
		b_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mixer_grid.add_child(b_card)
		_bus_cards.append(b_card)

		var b_vbox := VBoxContainer.new()
		b_vbox.add_theme_constant_override("separation", 6)
		b_card.add_child(b_vbox)

		var top_line := HBoxContainer.new()
		top_line.add_theme_constant_override("separation", 8)
		b_vbox.add_child(top_line)

		var b_title := Label.new()
		b_title.text = "%s (%s)" % [String(spec["label"]), bus_name]
		b_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_register_text(b_title, "body_bold")
		top_line.add_child(b_title)
		_bus_title_labels[bus_name] = b_title

		var val_lbl := Label.new()
		val_lbl.name = "BusValue_%s" % bus_name
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_register_text(val_lbl, "mono_caption")
		top_line.add_child(val_lbl)
		_bus_value_labels[bus_name] = val_lbl

		var slider := HSlider.new()
		slider.name = "BusSlider_%s" % bus_name
		slider.min_value = 0.0
		slider.max_value = 100.0
		slider.step = 1.0
		slider.focus_mode = Control.FOCUS_ALL
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.custom_minimum_size = Vector2(180, 26)
		slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var captured_bus: String = bus_name
		slider.value_changed.connect(func(new_val: float) -> void:
			if _updating_ui:
				return
			_apply_bus_change(captured_bus, clampf(new_val / 100.0, 0.0, 1.0), true)
			_update_bus_label(captured_bus)
		)
		b_vbox.add_child(slider)
		_bus_sliders[bus_name] = slider

		var note_lbl := Label.new()
		note_lbl.text = String(spec["note"])
		_register_text(note_lbl, "caption")
		b_vbox.add_child(note_lbl)

	return page


# --- Tab 4: 离线合规与开源许可透明查阅页 ---
func _build_tab_offline_compliance(host: Control) -> Control:
	var pair: Array = _make_scrollable_page(host, "PageOfflineCompliance")
	var page: Control = pair[0]
	var vbox: VBoxContainer = pair[1]

	_compliance_summary_card = _make_sub_card()
	_compliance_summary_card.name = "OfflinePromiseCard"
	vbox.add_child(_compliance_summary_card)

	var c_vbox := VBoxContainer.new()
	c_vbox.add_theme_constant_override("separation", 6)
	_compliance_summary_card.add_child(c_vbox)

	_compliance_badge_label = Label.new()
	_compliance_badge_label.text = "● 100% 纯离线零联网运行 · 无遥测 · 无云端侧写（permissions/internet = false）"
	_register_text(_compliance_badge_label, "section")
	c_vbox.add_child(_compliance_badge_label)

	_compliance_summary_label = Label.new()
	_compliance_summary_label.text = (
		_tr_key("compliance.offline_policy") + "\n"
		+ _tr_key("compliance.ai_disclosure") + "\n"
		+ _tr_key("compliance.oss_licenses")
	)
	_compliance_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_register_text(_compliance_summary_label, "caption")
	c_vbox.add_child(_compliance_summary_label)

	# 开源许可文件切换条
	var doc_bar := HBoxContainer.new()
	doc_bar.name = "LicenseDocSelector"
	doc_bar.add_theme_constant_override("separation", 8)
	vbox.add_child(doc_bar)

	var doc_specs: Array[Dictionary] = [
		{"key": "license", "label": "项目许可 (LICENSE)"},
		{"key": "ai_disclosure", "label": "AI 披露 (AI_DISCLOSURE.md)"},
		{"key": "ofl", "label": "字体许可 (OFL.txt)"},
		{"key": "sources", "label": "素材清单 (SOURCES.md)"},
	]
	_doc_buttons.clear()
	for dspec: Dictionary in doc_specs:
		var dkey: String = String(dspec["key"])
		var dbtn := Button.new()
		dbtn.name = "DocBtn_%s" % dkey
		dbtn.text = String(dspec["label"])
		dbtn.focus_mode = Control.FOCUS_ALL
		dbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dbtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var captured_key: String = dkey
		dbtn.pressed.connect(func() -> void:
			_play_ui_click()
			_select_doc(captured_key)
		)
		_register_text(dbtn, "button")
		doc_bar.add_child(dbtn)
		_doc_buttons[dkey] = dbtn

	_doc_path_label = Label.new()
	_doc_path_label.name = "DocSourcePathLabel"
	_register_text(_doc_path_label, "accent_caption")
	vbox.add_child(_doc_path_label)

	_doc_viewer_panel = PanelContainer.new()
	_doc_viewer_panel.name = "LicenseTextViewerPanel"
	_doc_viewer_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_doc_viewer_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_doc_viewer_panel.custom_minimum_size = Vector2(0, 210)
	vbox.add_child(_doc_viewer_panel)

	_doc_rich_text = RichTextLabel.new()
	_doc_rich_text.name = "LicenseRichText"
	_doc_rich_text.bbcode_enabled = false
	_doc_rich_text.fit_content = false
	_doc_rich_text.scroll_active = true
	_doc_rich_text.selection_enabled = true
	_doc_rich_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_doc_rich_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_doc_rich_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_doc_rich_text.custom_minimum_size = Vector2(0, 196)
	_doc_viewer_panel.add_child(_doc_rich_text)

	return page


func _build_footer(parent: VBoxContainer) -> void:
	var footer_hbox := HBoxContainer.new()
	footer_hbox.name = "FooterActionBar"
	footer_hbox.add_theme_constant_override("separation", 12)
	parent.add_child(footer_hbox)

	_footer_badge_label = Label.new()
	_footer_badge_label.text = "v8.0.6 · 本地离线存储 (user://settings.json) · 无云端侧写"
	_footer_badge_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_register_text(_footer_badge_label, "caption")
	footer_hbox.add_child(_footer_badge_label)

	_btn_back_title = Button.new()
	_btn_back_title.name = "BackToTitleButton"
	_btn_back_title.text = _tr_key("settings.back_to_title", "返回标题页")
	_btn_back_title.focus_mode = Control.FOCUS_ALL
	_btn_back_title.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_btn_back_title.pressed.connect(func() -> void:
		_play_ui_click()
		back_to_title_requested.emit()
	)
	_register_text(_btn_back_title, "button")
	footer_hbox.add_child(_btn_back_title)

	_btn_restart_node = Button.new()
	_btn_restart_node.name = "RestartNodeButton"
	_btn_restart_node.text = _tr_key("settings.restart_node", "重开本节")
	_btn_restart_node.focus_mode = Control.FOCUS_ALL
	_btn_restart_node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_btn_restart_node.pressed.connect(func() -> void:
		_play_ui_click()
		restart_node_requested.emit()
	)
	_register_text(_btn_restart_node, "button")
	footer_hbox.add_child(_btn_restart_node)

	_btn_resume = Button.new()
	_btn_resume.name = "ResumeDeskButton"
	_btn_resume.text = _tr_key("settings.resume", "继续回到桌边")
	_btn_resume.focus_mode = Control.FOCUS_ALL
	_btn_resume.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_btn_resume.pressed.connect(func() -> void:
		_play_ui_click()
		close_settings()
	)
	_register_text(_btn_resume, "button_primary")
	footer_hbox.add_child(_btn_resume)


# ==============================================================================
# 通用子组件工厂（无廉价灰色控件，100% 棉纸信笺定制）
# ==============================================================================

func _make_sub_card() -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sub_cards.append(card)
	return card


func _add_brass_divider(parent: VBoxContainer) -> void:
	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0, 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)
	_dividers.append(line)


func _add_toggle_row(parent: VBoxContainer, setting_key: String, title_text: String, desc_text: String) -> void:
	var card := _make_sub_card()
	card.name = "ToggleCard_%s" % setting_key
	parent.add_child(card)
	_toggle_cards.append(card)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	card.add_child(hbox)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 3)
	hbox.add_child(left_col)

	var t_lbl := Label.new()
	t_lbl.text = title_text
	t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_register_text(t_lbl, "body_bold")
	left_col.add_child(t_lbl)

	if not desc_text.is_empty():
		var d_lbl := Label.new()
		d_lbl.text = desc_text
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_register_text(d_lbl, "caption")
		left_col.add_child(d_lbl)

	var btn := _create_toggle_pill_button(setting_key)
	hbox.add_child(btn)


func _create_toggle_pill_button(setting_key: String) -> Button:
	var btn := Button.new()
	btn.name = "Toggle_%s" % setting_key
	btn.toggle_mode = true
	btn.focus_mode = Control.FOCUS_ALL
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.custom_minimum_size = Vector2(126, 36)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var captured_key: String = setting_key
	btn.toggled.connect(func(pressed_state: bool) -> void:
		if _updating_ui:
			return
		_on_boolean_setting_toggled(captured_key, pressed_state)
	)
	_register_text(btn, "toggle_pill")
	_toggle_buttons[setting_key] = btn
	return btn


func _register_text(ctrl: Control, role: String) -> void:
	_styled_text_nodes.append({"node": ctrl, "role": role})


func _strip_key_prefix(raw: String) -> String:
	var colon_zh: int = raw.find("：")
	if colon_zh >= 0 and colon_zh + 1 < raw.length():
		return raw.substr(colon_zh + 1).strip_edges()
	var colon_en: int = raw.find(":")
	if colon_en >= 0 and colon_en + 1 < raw.length():
		return raw.substr(colon_en + 1).strip_edges()
	return raw


# ==============================================================================
# 状态读写、领域持久化与事件广播
# ==============================================================================

func _on_font_scale_selected(new_scale: float) -> void:
	var matched_scale: float = 1.0
	for s: float in FONT_SCALES:
		if is_equal_approx(s, new_scale):
			matched_scale = s
			break
	_write_setting("font_scale", matched_scale)
	_updating_ui = true
	_refresh_font_scale_button_styles()
	_apply_visual_style()
	_updating_ui = false


func _on_boolean_setting_toggled(key: String, val: bool) -> void:
	if key == "muted" and not val:
		# 先解除静音再播放清脆木质反馈音
		_apply_mute_state(false)
		_write_setting("muted", false)
		_play_ui_click()
	elif key == "muted" and val:
		_apply_mute_state(true)
		_write_setting("muted", true)
	else:
		_write_setting(key, val)
		_play_ui_click()

	if key == "do_not_prompt_reconcile":
		_notify_safety_boundary_changed(val)

	_updating_ui = true
	_refresh_single_toggle_visual(key)
	if key in ["high_contrast", "colorblind_dual_encoding"]:
		_apply_visual_style()
	if key == "do_not_prompt_reconcile":
		_refresh_safety_status_pill()
	_updating_ui = false


func _write_setting(key: String, value: Variant) -> void:
	_local_settings[key] = value
	var published_by_ledger := false
	var ledger: Node = _get_soul_ledger()
	if ledger != null and ledger.has_method("set_setting"):
		var err: Variant = ledger.call("set_setting", key, value)
		if typeof(err) == TYPE_INT and int(err) == OK:
			published_by_ledger = true

	if not published_by_ledger:
		var bus: Node = _get_event_bus()
		if bus != null and bus.has_method("publish_settings"):
			bus.call("publish_settings", _local_settings.duplicate(true))

	setting_updated.emit(key, value)


func _notify_safety_boundary_changed(enabled: bool) -> void:
	var bus: Node = _get_event_bus()
	if bus == null:
		return
	var ledger_bridge: Variant = bus.get("ledger")
	if ledger_bridge != null and ledger_bridge.has_signal("safety_boundary_changed"):
		ledger_bridge.emit_signal("safety_boundary_changed", "do_not_prompt_reconcile", enabled)


func _apply_mute_state(muted: bool) -> void:
	var audio: Node = _get_audio_director()
	if audio != null and audio.has_method("set_muted"):
		audio.call("set_muted", muted)
	else:
		var master_idx: int = AudioServer.get_bus_index("Master")
		if master_idx >= 0:
			AudioServer.set_bus_mute(master_idx, muted)

	var bus: Node = _get_event_bus()
	if bus != null:
		var audio_bridge: Variant = bus.get("audio")
		if audio_bridge != null and audio_bridge.has_signal("bus_config_changed"):
			var master_lin: float = float(_bus_linear.get("Master", 1.0))
			var master_db: float = -80.0 if master_lin <= 0.0001 else clampf(linear_to_db(master_lin), -80.0, 6.0)
			audio_bridge.emit_signal("bus_config_changed", "Master", master_db, muted)


func _apply_bus_change(bus_name: String, linear_0_1: float, persist: bool) -> void:
	var clamped_lin: float = clampf(linear_0_1, 0.0, 1.0)
	_bus_linear[bus_name] = clamped_lin
	var db: float = -80.0 if clamped_lin <= 0.0001 else clampf(linear_to_db(clamped_lin), -80.0, 6.0)

	var audio: Node = _get_audio_director()
	if audio != null and audio.has_method("set_bus_volume"):
		audio.call("set_bus_volume", bus_name, clamped_lin)
	else:
		var idx: int = AudioServer.get_bus_index(bus_name)
		if idx >= 0:
			AudioServer.set_bus_volume_db(idx, db)

	if persist and BUS_TO_SETTINGS_KEY.has(bus_name):
		var skey: String = String(BUS_TO_SETTINGS_KEY[bus_name])
		_write_setting(skey, db)

	var bus: Node = _get_event_bus()
	if bus != null:
		var audio_bridge: Variant = bus.get("audio")
		if audio_bridge != null and audio_bridge.has_signal("bus_config_changed"):
			var muted: bool = bool(_local_settings.get("muted", false))
			audio_bridge.emit_signal("bus_config_changed", bus_name, db, muted)


func _on_reset_default_mix() -> void:
	_updating_ui = true
	_local_settings["muted"] = false
	_updating_ui = false
	_apply_mute_state(false)
	_write_setting("muted", false)
	for bus_name: String in BUS_ORDER:
		var def_db: float = float(DEFAULT_BUS_DB.get(bus_name, 0.0))
		var def_lin: float = clampf(db_to_linear(def_db), 0.0, 1.0)
		_apply_bus_change(bus_name, def_lin, true)
	_updating_ui = true
	_sync_controls_from_state()
	_updating_ui = false
	_play_ui_click()


func _select_doc(doc_key: String) -> void:
	var target_key: String = doc_key if _doc_buttons.has(doc_key) else "license"
	_active_doc_key = target_key

	var res_path := LICENSE_PATH
	var fallback_txt := FALLBACK_LICENSE_TEXT
	var doc_title := "项目开源许可 (MIT License)"

	match target_key:
		"license":
			res_path = LICENSE_PATH
			fallback_txt = FALLBACK_LICENSE_TEXT
			doc_title = "项目原创代码许可 · MIT License"
		"ai_disclosure":
			res_path = AI_DISCLOSURE_PATH
			fallback_txt = FALLBACK_AI_DISCLOSURE_TEXT
			doc_title = "开发期 AI 辅助与运行期零生成式 AI 披露"
		"ofl":
			res_path = OFL_PATH
			fallback_txt = FALLBACK_OFL_TEXT
			doc_title = "PaperDesk / 霞鹜文楷 字体开源许可 · SIL OFL 1.1"
		"sources":
			res_path = SOURCES_PATH
			fallback_txt = FALLBACK_SOURCES_TEXT
			doc_title = "第三方 CC0 / 开源资产完整来源清单"

	var result: Dictionary = _read_offline_text_file(res_path, fallback_txt)
	var from_disk: bool = bool(result.get("from_disk", false))
	var source_tag: String = "离线本地文件直读" if from_disk else "内置离线合规声明副本"

	if _doc_path_label != null:
		_doc_path_label.text = "%s  |  路径：%s（%s · 0 网络请求）" % [doc_title, res_path, source_tag]
	if _doc_rich_text != null:
		_doc_rich_text.text = String(result.get("text", fallback_txt))
		_doc_rich_text.scroll_to_line(0)

	_refresh_doc_button_styles()


func _sync_controls_from_state() -> void:
	for skey: Variant in _toggle_buttons.keys():
		var key_str: String = String(skey)
		var btn: Button = _toggle_buttons[key_str]
		btn.button_pressed = bool(_local_settings.get(key_str, DEFAULT_SETTINGS.get(key_str, false)))
		_refresh_single_toggle_visual(key_str)

	for bus_name: String in BUS_ORDER:
		var lin: float = clampf(float(_bus_linear.get(bus_name, 1.0)), 0.0, 1.0)
		if _bus_sliders.has(bus_name):
			var slider: HSlider = _bus_sliders[bus_name]
			slider.value = roundf(lin * 100.0)
		_update_bus_label(bus_name)

	_refresh_font_scale_button_styles()
	_refresh_safety_status_pill()


func _update_bus_label(bus_name: String) -> void:
	if not _bus_value_labels.has(bus_name):
		return
	var lbl: Label = _bus_value_labels[bus_name]
	var lin: float = clampf(float(_bus_linear.get(bus_name, 0.0)), 0.0, 1.0)
	var pct: int = int(roundf(lin * 100.0))
	if lin <= 0.0001 or pct == 0:
		lbl.text = "0%  (静音)"
	else:
		var db: float = clampf(linear_to_db(lin), -40.0, 6.0)
		lbl.text = "%d%%  (%+.1f dB)" % [pct, db]


func _refresh_safety_status_pill() -> void:
	if _safety_status_pill == null:
		return
	var locked: bool = bool(_local_settings.get("do_not_prompt_reconcile", false))
	if locked:
		_safety_status_pill.text = "◆ 已开启边界保护 · 全程不提示原生家庭和解"
	else:
		_safety_status_pill.text = "◇ 默认未锁定 · 可随时开启保护"


# ==============================================================================
# 手工棉纸视觉主题与 WCAG AAA 高对比样式系统
# ==============================================================================

func _apply_visual_style() -> void:
	var f_scale: float = clampf(float(_local_settings.get("font_scale", 1.0)), 1.0, 1.35)
	var hc: bool = bool(_local_settings.get("high_contrast", false))

	# 优先尝试接入 EditorialTheme（若 @ui-1 已落位则共享基础 Theme）
	if ResourceLoader.exists(EDITORIAL_THEME_PATH):
		var ed_script: Variant = load(EDITORIAL_THEME_PATH)
		if ed_script != null and ed_script.has_method("build_theme"):
			var built_theme: Variant = ed_script.call("build_theme", f_scale, hc, _current_phase)
			if built_theme is Theme:
				self.theme = built_theme

	var phase_tokens: Dictionary = ArtPaletteTokens.phase(_current_phase)
	if hc:
		phase_tokens = ArtPaletteTokens.high_contrast(phase_tokens)

	var paper_bg: Color = Color("FFFDF8") if hc else ArtPaletteTokens.COTTON_PAPER
	var card_bg: Color = Color("F6F1E6") if hc else Color("EFE7D7")
	var inset_bg: Color = Color("FFFFFF") if hc else Color("FBF7EE")
	var ink_primary: Color = Color("120F0D") if hc else Color("26211D")
	var ink_secondary: Color = Color("26211D") if hc else ArtPaletteTokens.WALNUT
	var ink_accent: Color = Color("7A1C12") if hc else Color("8E261B")
	var brass_line: Color = Color("26211D") if hc else Color("B89B6A")
	var brass_focus: Color = Color("D4941E") if hc else Color("C9973E")

	# WCAG 对比度保障自检（确保正文对比度始终 >= 7.0 AAA）
	if ArtPaletteTokens.contrast_ratio(ink_primary, paper_bg) < 7.0:
		ink_primary = Color("14110F")

	if _backdrop != null:
		_backdrop.color = Color(0.05, 0.07, 0.10, 0.92) if hc else Color(0.07, 0.10, 0.14, 0.76)

	if _paper_tex_overlay != null:
		_paper_tex_overlay.visible = not hc

	# 主信笺面板
	if _sheet_panel != null:
		var sheet_sb := StyleBoxFlat.new()
		sheet_sb.bg_color = paper_bg
		sheet_sb.border_color = brass_line
		sheet_sb.set_border_width_all(2 if hc else 1)
		sheet_sb.set_corner_radius_all(8)
		sheet_sb.shadow_color = Color(0.06, 0.05, 0.04, 0.36)
		sheet_sb.shadow_size = 18
		sheet_sb.shadow_offset = Vector2(0, 6)
		_sheet_panel.add_theme_stylebox_override("panel", sheet_sb)

	# 印章兜底徽标
	if _header_seal_fallback != null:
		var seal_sb := StyleBoxFlat.new()
		seal_sb.bg_color = Color("8C2318") if hc else ArtPaletteTokens.CINNABAR
		seal_sb.set_corner_radius_all(6)
		_header_seal_fallback.add_theme_stylebox_override("panel", seal_sb)

	# 黄铜分割细线
	for div: ColorRect in _dividers:
		if div != null:
			div.color = Color(brass_line.r, brass_line.g, brass_line.b, 0.85 if hc else 0.48)

	# 通用棉纸子卡片
	var sub_sb := _make_card_stylebox(card_bg, brass_line, 2 if hc else 1, 6, 12, 9)
	for card: PanelContainer in _sub_cards:
		if card != null:
			card.add_theme_stylebox_override("panel", sub_sb)

	# 快捷键条目与键帽
	var row_sb := _make_card_stylebox(inset_bg, brass_line, 1, 5, 10, 6)
	var keycap_sb := _make_card_stylebox(
		Color("26211D") if hc else Color("3D2D22"),
		Color("F2BE5A") if hc else Color("B89B6A"),
		1, 4, 8, 3
	)
	for s_row: PanelContainer in _shortcut_rows:
		if s_row != null:
			s_row.add_theme_stylebox_override("panel", row_sb)
			var keycap_node: Node = s_row.find_child("Keycap", true, false)
			if keycap_node is PanelContainer:
				(keycap_node as PanelContainer).add_theme_stylebox_override("panel", keycap_sb)

	# 家庭安全边界硬锁专属卡片（温润朱砂左装订边线）
	if _safety_card != null:
		var safe_sb := StyleBoxFlat.new()
		safe_sb.bg_color = inset_bg
		safe_sb.border_color = Color("7A1C12") if hc else ArtPaletteTokens.CINNABAR
		safe_sb.border_width_left = 5
		safe_sb.border_width_top = 2 if hc else 1
		safe_sb.border_width_right = 2 if hc else 1
		safe_sb.border_width_bottom = 2 if hc else 1
		safe_sb.set_corner_radius_all(6)
		safe_sb.content_margin_left = 18
		safe_sb.content_margin_right = 18
		safe_sb.content_margin_top = 14
		safe_sb.content_margin_bottom = 14
		_safety_card.add_theme_stylebox_override("panel", safe_sb)

	# 许可原文阅览内嵌纸框
	if _doc_viewer_panel != null:
		var viewer_sb := _make_card_stylebox(inset_bg, brass_line, 2 if hc else 1, 6, 14, 10)
		_doc_viewer_panel.add_theme_stylebox_override("panel", viewer_sb)

	if _doc_rich_text != null:
		if _font != null:
			_doc_rich_text.add_theme_font_override("normal_font", _font)
		_doc_rich_text.add_theme_font_size_override("normal_font_size", _scaled_px(14, f_scale))
		_doc_rich_text.add_theme_color_override("default_color", ink_primary)
		_doc_rich_text.add_theme_color_override("selection_color", Color(0.70, 0.22, 0.15, 0.25))

	# 按钮样式应用
	_style_primary_cinnabar_button(_btn_resume, hc, brass_focus)
	_style_secondary_paper_button(_btn_top_resume, hc, paper_bg, ink_primary, brass_line, brass_focus)
	_style_secondary_paper_button(_btn_restart_node, hc, paper_bg, ink_primary, brass_line, brass_focus)
	_style_secondary_paper_button(_btn_back_title, hc, paper_bg, ink_primary, brass_line, brass_focus)
	_style_secondary_paper_button(_btn_reset_audio, hc, paper_bg, ink_primary, brass_line, brass_focus)

	# 6 路滑条手工木铜样式
	_style_sliders(hc, brass_line)

	# 文字字号与墨色缩放（1.0x / 1.2x / 1.35x）
	_apply_typography_hierarchy(f_scale, ink_primary, ink_secondary, ink_accent)

	# 刷新分段按钮、Tab 按钮、文档按钮与开关胶囊
	_refresh_tab_button_styles()
	_refresh_font_scale_button_styles()
	_refresh_doc_button_styles()
	for skey: Variant in _toggle_buttons.keys():
		_refresh_single_toggle_visual(String(skey))


func _apply_typography_hierarchy(f_scale: float, ink_primary: Color, ink_secondary: Color, ink_accent: Color) -> void:
	for entry: Dictionary in _styled_text_nodes:
		var ctrl: Variant = entry.get("node", null)
		if ctrl == null or not (ctrl is Control):
			continue
		var node: Control = ctrl
		var role: String = String(entry.get("role", "body"))
		if _font != null:
			node.add_theme_font_override("font", _font)

		var px: int = _scaled_px(15, f_scale)
		var col: Color = ink_primary

		match role:
			"title":
				px = _scaled_px(22, f_scale)
				col = ink_primary
			"title_sub":
				px = _scaled_px(18, f_scale)
				col = ink_primary
			"section":
				px = _scaled_px(16, f_scale)
				col = ink_primary
			"body":
				px = _scaled_px(15, f_scale)
				col = ink_primary
			"body_bold":
				px = _scaled_px(15, f_scale)
				col = ink_primary
			"caption":
				px = _scaled_px(13, f_scale)
				col = ink_secondary
			"accent_caption":
				px = _scaled_px(13, f_scale)
				col = ink_accent
			"mono_caption":
				px = _scaled_px(13, f_scale)
				col = ink_accent
			"keycap":
				px = _scaled_px(13, f_scale)
				col = Color("FAF5EC")
			"seal":
				px = _scaled_px(16, f_scale)
				col = Color("FAF5EC")
			"tab":
				px = _scaled_px(14, f_scale)
			"button", "button_primary", "toggle_pill":
				px = _scaled_px(14, f_scale)

		node.add_theme_font_size_override("font_size", px)
		if node is Label:
			node.add_theme_color_override("font_color", col)


func _scaled_px(base_px: int, f_scale: float) -> int:
	return maxi(11, int(roundf(float(base_px) * f_scale)))


func _make_card_stylebox(bg: Color, border: Color, border_w: int, radius: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _make_focus_stylebox(focus_col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = focus_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.expand_margin_left = 2
	sb.expand_margin_right = 2
	sb.expand_margin_top = 2
	sb.expand_margin_bottom = 2
	return sb


func _style_primary_cinnabar_button(btn: Button, hc: bool, focus_col: Color) -> void:
	if btn == null:
		return
	var base_col: Color = Color("7A1C12") if hc else ArtPaletteTokens.CINNABAR
	var hover_col: Color = Color("942418") if hc else Color("C94332")
	var press_col: Color = Color("5E140C") if hc else Color("942B1E")
	var txt_col: Color = Color("FFFFFF") if hc else ArtPaletteTokens.COTTON_PAPER
	var border_col: Color = Color("F2BE5A") if hc else Color("8A2418")

	btn.add_theme_stylebox_override("normal", _make_card_stylebox(base_col, border_col, 2 if hc else 1, 6, 16, 7))
	btn.add_theme_stylebox_override("hover", _make_card_stylebox(hover_col, border_col, 2 if hc else 1, 6, 16, 7))
	btn.add_theme_stylebox_override("pressed", _make_card_stylebox(press_col, border_col, 2 if hc else 1, 6, 16, 7))
	btn.add_theme_stylebox_override("focus", _make_focus_stylebox(focus_col))
	btn.add_theme_color_override("font_color", txt_col)
	btn.add_theme_color_override("font_hover_color", txt_col)
	btn.add_theme_color_override("font_pressed_color", txt_col)
	btn.add_theme_color_override("font_focus_color", txt_col)


func _style_secondary_paper_button(btn: Button, hc: bool, paper_bg: Color, ink_col: Color, border_col: Color, focus_col: Color) -> void:
	if btn == null:
		return
	var norm_bg: Color = Color("FFFFFF") if hc else paper_bg
	var hover_bg: Color = Color("EFE8D8") if hc else Color("EAE0CD")
	var press_bg: Color = Color("E2D7C1") if hc else Color("DFD3BC")

	btn.add_theme_stylebox_override("normal", _make_card_stylebox(norm_bg, border_col, 2 if hc else 1, 6, 14, 7))
	btn.add_theme_stylebox_override("hover", _make_card_stylebox(hover_bg, border_col, 2 if hc else 1, 6, 14, 7))
	btn.add_theme_stylebox_override("pressed", _make_card_stylebox(press_bg, border_col, 2 if hc else 1, 6, 14, 7))
	btn.add_theme_stylebox_override("focus", _make_focus_stylebox(focus_col))
	btn.add_theme_color_override("font_color", ink_col)
	btn.add_theme_color_override("font_hover_color", ink_col)
	btn.add_theme_color_override("font_pressed_color", ink_col)
	btn.add_theme_color_override("font_focus_color", ink_col)


func _style_sliders(hc: bool, border_col: Color) -> void:
	var track_sb := StyleBoxFlat.new()
	track_sb.bg_color = Color("DDD3C0") if hc else Color("D8CCB8")
	track_sb.border_color = border_col
	track_sb.set_border_width_all(1)
	track_sb.set_corner_radius_all(4)
	track_sb.content_margin_top = 4
	track_sb.content_margin_bottom = 4

	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color("7A1C12") if hc else ArtPaletteTokens.CINNABAR
	fill_sb.set_corner_radius_all(4)
	fill_sb.content_margin_top = 4
	fill_sb.content_margin_bottom = 4

	var fill_hover_sb := StyleBoxFlat.new()
	fill_hover_sb.bg_color = Color("962317") if hc else Color("C94332")
	fill_hover_sb.set_corner_radius_all(4)
	fill_hover_sb.content_margin_top = 4
	fill_hover_sb.content_margin_bottom = 4

	for bus_name: Variant in _bus_sliders.keys():
		var slider: HSlider = _bus_sliders[bus_name]
		slider.add_theme_stylebox_override("slider", track_sb)
		slider.add_theme_stylebox_override("grabber_area", fill_sb)
		slider.add_theme_stylebox_override("grabber_area_highlight", fill_hover_sb)
		if _slider_knob_normal != null:
			slider.add_theme_icon_override("grabber", _slider_knob_normal)
		if _slider_knob_hover != null:
			slider.add_theme_icon_override("grabber_highlight", _slider_knob_hover)


func _refresh_tab_button_styles() -> void:
	var hc: bool = bool(_local_settings.get("high_contrast", false))
	var dual: bool = bool(_local_settings.get("colorblind_dual_encoding", false))
	var f_scale: float = clampf(float(_local_settings.get("font_scale", 1.0)), 1.0, 1.35)
	var focus_col: Color = Color("D4941E") if hc else Color("C9973E")
	var brass_line: Color = Color("26211D") if hc else Color("B89B6A")
	var ink_col: Color = Color("120F0D") if hc else Color("26211D")

	var base_titles: Array[String] = [
		"字号与护眼",
		"操控与无障碍",
		"家庭安全硬锁",
		"声音与混音",
		"离线与开源许可",
	]

	for i: int in range(_tab_buttons.size()):
		var btn: Button = _tab_buttons[i]
		var is_active: bool = (i == _active_tab)
		btn.custom_minimum_size = Vector2(0, _scaled_px(36, f_scale))
		var prefix: String = "◆ " if (is_active and dual) else ""
		btn.text = "%s%d. %s" % [prefix, i + 1, base_titles[i]]
		if is_active:
			_style_primary_cinnabar_button(btn, hc, focus_col)
		else:
			_style_secondary_paper_button(btn, hc, Color("EAE0CE"), ink_col, brass_line, focus_col)


func _refresh_font_scale_button_styles() -> void:
	var hc: bool = bool(_local_settings.get("high_contrast", false))
	var dual: bool = bool(_local_settings.get("colorblind_dual_encoding", false))
	var cur_scale: float = float(_local_settings.get("font_scale", 1.0))
	var focus_col: Color = Color("D4941E") if hc else Color("C9973E")
	var brass_line: Color = Color("26211D") if hc else Color("B89B6A")
	var ink_col: Color = Color("120F0D") if hc else Color("26211D")

	var labels_map: Dictionary = {
		1.0: _tr_key("settings.font_scale_100", "1.0x 标准"),
		1.2: _tr_key("settings.font_scale_120", "1.2x 大字"),
		1.35: _tr_key("settings.font_scale_135", "1.35x 清晰大字"),
	}

	for s_key: Variant in _font_scale_buttons.keys():
		var s_val: float = float(s_key)
		var btn: Button = _font_scale_buttons[s_key]
		var active: bool = is_equal_approx(s_val, cur_scale)
		var base_lbl: String = String(labels_map.get(s_val, "%.2fx" % s_val))
		btn.text = ("◆ " + base_lbl) if (active and (dual or hc)) else (("✓ " + base_lbl) if active else base_lbl)
		if active:
			_style_primary_cinnabar_button(btn, hc, focus_col)
		else:
			_style_secondary_paper_button(btn, hc, ArtPaletteTokens.COTTON_PAPER, ink_col, brass_line, focus_col)


func _refresh_doc_button_styles() -> void:
	var hc: bool = bool(_local_settings.get("high_contrast", false))
	var focus_col: Color = Color("D4941E") if hc else Color("C9973E")
	var brass_line: Color = Color("26211D") if hc else Color("B89B6A")
	var ink_col: Color = Color("120F0D") if hc else Color("26211D")

	for dkey: Variant in _doc_buttons.keys():
		var k_str: String = String(dkey)
		var btn: Button = _doc_buttons[k_str]
		if k_str == _active_doc_key:
			_style_primary_cinnabar_button(btn, hc, focus_col)
		else:
			_style_secondary_paper_button(btn, hc, ArtPaletteTokens.COTTON_PAPER, ink_col, brass_line, focus_col)


func _refresh_single_toggle_visual(setting_key: String) -> void:
	if not _toggle_buttons.has(setting_key):
		return
	var btn: Button = _toggle_buttons[setting_key]
	var is_on: bool = btn.button_pressed
	var hc: bool = bool(_local_settings.get("high_contrast", false))
	var dual: bool = bool(_local_settings.get("colorblind_dual_encoding", false))
	var f_scale: float = clampf(float(_local_settings.get("font_scale", 1.0)), 1.0, 1.35)
	var focus_col: Color = Color("D4941E") if hc else Color("C9973E")
	var brass_line: Color = Color("26211D") if hc else Color("8C7355")
	var ink_off: Color = Color("120F0D") if hc else Color("26211D")

	var min_w: float = 150.0 if setting_key == "do_not_prompt_reconcile" else 126.0
	btn.custom_minimum_size = Vector2(roundf(min_w * lerpf(1.0, 1.18, (f_scale - 1.0) / 0.35)), float(_scaled_px(36, f_scale)))

	if is_on:
		btn.text = "◆ 已开启" if (dual or hc) else "● 已开启"
		_style_primary_cinnabar_button(btn, hc, focus_col)
	else:
		btn.text = "◇ 已关闭" if (dual or hc) else "○ 已关闭"
		var off_bg: Color = Color("FFFFFF") if hc else Color("E6DCC8")
		var border_w: int = 2 if (hc or dual) else 1
		btn.add_theme_stylebox_override("normal", _make_card_stylebox(off_bg, brass_line, border_w, 6, 14, 6))
		btn.add_theme_stylebox_override("hover", _make_card_stylebox(Color("EFE7D6"), brass_line, border_w, 6, 14, 6))
		btn.add_theme_stylebox_override("pressed", _make_card_stylebox(Color("DDD1BA"), brass_line, border_w, 6, 14, 6))
		btn.add_theme_stylebox_override("focus", _make_focus_stylebox(focus_col))
		btn.add_theme_color_override("font_color", ink_off)
		btn.add_theme_color_override("font_hover_color", ink_off)
		btn.add_theme_color_override("font_pressed_color", ink_off)
		btn.add_theme_color_override("font_focus_color", ink_off)


func _kill_fade_tween() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null
