class_name EditorialTheme
extends RefCounted
## 《字不听话》v8.0.6 商业级温润手工纸墨 Theme 工厂。
## 审美标杆：Florence × Assemble with Care × Unpacking × Strange Horticulture
## 暖棉纸 (#F7F1E5) · 胡桃墨色 (#26211D / #4E3828) · 细线黄铜描边 (#B89B6A) · 朱砂印泥 (#B33727)

const FONT_PATH := "res://assets/fonts/PaperDesk.ttf"
const SUPPORTED_FONT_SCALES: Array[float] = [1.0, 1.2, 1.35]

const BASE_BODY_PX := 18
const BASE_BUTTON_PX := 18
const BASE_LABEL_SM_PX := 15
const BASE_TAB_PX := 17
const BASE_INPUT_PX := 18

# 核心手工纸墨色板令牌
const COLOR_COTTON_PAPER := Color("F7F1E5")
const COLOR_PAPER_INSET := Color("FCF8F0")
const COLOR_PAPER_HOVER := Color("EFE6D5")
const COLOR_PAPER_PRESSED := Color("E5D9C3")
const COLOR_PAPER_RECESSED := Color("E6DDD0")

const COLOR_INK_PRIMARY := Color("26211D")
const COLOR_INK_WALNUT := Color("4E3828")
const COLOR_INK_MUTED := Color("5C4838")

const COLOR_BRASS_FINE := Color("B89B6A")
const COLOR_BRASS_DARK := Color("8C7355")
const COLOR_BRASS_FOCUS := Color("D4A44C")

const COLOR_CINNABAR := Color("B33727")
const COLOR_CINNABAR_HOVER := Color("C94332")
const COLOR_CINNABAR_PRESSED := Color("942B1E")
const COLOR_CURSOR_RED := Color("DC4233")

const COLOR_HUD_PILL_BG := Color(0.078431, 0.113725, 0.156863, 0.92) # #141D28 @ 92%
const COLOR_HUD_PILL_ACCENT := Color("F2BE5A")

# 高对比模式（WCAG AAA 正文 >= 12:1，标签/按钮 >= 7:1）纯端令牌
const HC_PAPER := Color("FFFDF8")
const HC_PAPER_INSET := Color("FFFFFF")
const HC_PAPER_HOVER := Color("F5EFE2")
const HC_PAPER_PRESSED := Color("EAE0CC")
const HC_INK_PRIMARY := Color("14110F")
const HC_INK_SECONDARY := Color("2B2119")
const HC_INK_MUTED := Color("473629")
const HC_BRASS_BORDER := Color("6E5329")
const HC_FOCUS_GOLD := Color("B57900")
const HC_CINNABAR := Color("8E2216")
const HC_CINNABAR_HOVER := Color("9A271A")
const HC_CINNABAR_PRESSED := Color("6E180F")
const HC_HUD_BG := Color("0D131A")
const HC_HUD_ACCENT := Color("F5C96B")

static var _cached_font: Font = null
static var _font_probed: bool = false
static var _icon_cache: Dictionary = {}


## 清理静态字体与程序化图标缓存（供退出阶段或单元测试零泄漏回收调用）。
static func clear_caches() -> void:
	_cached_font = null
	_font_probed = false
	_icon_cache.clear()


## 安全加载 PaperDesk.ttf，缺失或无头环境下平滑退回系统默认字体（零裸 preload）。
static func get_editorial_font() -> Font:
	if _cached_font != null:
		return _cached_font
	if not _font_probed:
		_font_probed = true
		if ResourceLoader.exists(FONT_PATH):
			var loaded: Resource = load(FONT_PATH)
			if loaded is Font:
				_cached_font = loaded
				return _cached_font
	var fallback: Font = ThemeDB.fallback_font
	if fallback != null:
		_cached_font = fallback
		return _cached_font
	var sys_font := SystemFont.new()
	_cached_font = sys_font
	return _cached_font


## 字号缩放计算（原生支持 1.0 / 1.2 / 1.35 三档大字无障碍缩放）。
static func scaled_font_size(base_px: int, font_scale: float = 1.0) -> int:
	var safe_scale := clampf(font_scale, 0.85, 1.65)
	for preset: float in SUPPORTED_FONT_SCALES:
		if is_equal_approx(safe_scale, preset):
			safe_scale = preset
			break
	return maxi(11, int(round(float(base_px) * safe_scale)))


## 解析当前光相与高对比模式下的纸墨色板，并用 ArtPaletteTokens.contrast_ratio 兜底对比度。
static func resolve_palette(high_contrast: bool = false, phase_id: String = "lamp") -> Dictionary:
	var phase_tokens: Dictionary = ArtPaletteTokens.phase(phase_id)
	if high_contrast:
		phase_tokens = ArtPaletteTokens.high_contrast(phase_tokens)
		var hc_paper := HC_PAPER
		var hc_ink := _ensure_min_contrast(HC_INK_PRIMARY, hc_paper, 12.5, true)
		var hc_label := _ensure_min_contrast(HC_INK_SECONDARY, hc_paper, 7.5, true)
		var hc_muted := _ensure_min_contrast(HC_INK_MUTED, hc_paper, 7.1, true)
		return {
			"paper": hc_paper,
			"paper_inset": HC_PAPER_INSET,
			"paper_hover": HC_PAPER_HOVER,
			"paper_pressed": HC_PAPER_PRESSED,
			"paper_recessed": Color("EFE8D8"),
			"ink": hc_ink,
			"ink_secondary": hc_label,
			"ink_muted": hc_muted,
			"brass": HC_BRASS_BORDER,
			"brass_dark": Color("523D1E"),
			"focus": HC_FOCUS_GOLD,
			"cinnabar": HC_CINNABAR,
			"cinnabar_hover": HC_CINNABAR_HOVER,
			"cinnabar_pressed": HC_CINNABAR_PRESSED,
			"cinnabar_ink": hc_paper,
			"hud_bg": HC_HUD_BG,
			"hud_ink": hc_paper,
			"hud_accent": HC_HUD_ACCENT,
			"shadow": Color(0.05, 0.04, 0.03, 0.28),
		}

	var raw_phase_paper: Color = phase_tokens.get("paper", COLOR_COTTON_PAPER)
	var paper := COLOR_COTTON_PAPER.lerp(raw_phase_paper, 0.28)
	paper.a = 1.0
	var ink := _ensure_min_contrast(COLOR_INK_PRIMARY, paper, 12.0, true)
	var ink_secondary := _ensure_min_contrast(COLOR_INK_WALNUT, paper, 7.5, true)
	var ink_muted := _ensure_min_contrast(COLOR_INK_MUTED, paper, 5.5, true)
	return {
		"paper": paper,
		"paper_inset": COLOR_PAPER_INSET.lerp(paper, 0.25),
		"paper_hover": COLOR_PAPER_HOVER.lerp(paper, 0.2),
		"paper_pressed": COLOR_PAPER_PRESSED.lerp(paper, 0.15),
		"paper_recessed": COLOR_PAPER_RECESSED.lerp(paper, 0.2),
		"ink": ink,
		"ink_secondary": ink_secondary,
		"ink_muted": ink_muted,
		"brass": COLOR_BRASS_FINE,
		"brass_dark": COLOR_BRASS_DARK,
		"focus": COLOR_BRASS_FOCUS,
		"cinnabar": COLOR_CINNABAR,
		"cinnabar_hover": COLOR_CINNABAR_HOVER,
		"cinnabar_pressed": COLOR_CINNABAR_PRESSED,
		"cinnabar_ink": COLOR_COTTON_PAPER,
		"hud_bg": COLOR_HUD_PILL_BG,
		"hud_ink": COLOR_COTTON_PAPER,
		"hud_accent": COLOR_HUD_PILL_ACCENT,
		"shadow": Color(0.15, 0.11, 0.08, 0.15),
	}


## 自检主题关键色彩对的 WCAG 对比度（高对比模式要求正文 >= 12:1、标签 >= 7:1）。
static func verify_wcag_compliance(high_contrast: bool = false, phase_id: String = "lamp") -> Dictionary:
	var pal := resolve_palette(high_contrast, phase_id)
	var paper: Color = pal["paper"]
	var hud_bg_opaque := Color(pal["hud_bg"].r, pal["hud_bg"].g, pal["hud_bg"].b, 1.0)
	var body_ratio := ArtPaletteTokens.contrast_ratio(pal["ink"], paper)
	var label_ratio := ArtPaletteTokens.contrast_ratio(pal["ink_secondary"], paper)
	var muted_ratio := ArtPaletteTokens.contrast_ratio(pal["ink_muted"], paper)
	var cinnabar_ratio := ArtPaletteTokens.contrast_ratio(pal["cinnabar_ink"], pal["cinnabar"])
	var hud_ratio := ArtPaletteTokens.contrast_ratio(pal["hud_ink"], hud_bg_opaque)

	var min_body := 12.0 if high_contrast else 7.0
	var min_label := 7.0 if high_contrast else 4.5
	var min_button := 7.0 if high_contrast else 4.5
	var ok := (
		body_ratio >= min_body
		and label_ratio >= min_label
		and cinnabar_ratio >= min_button
		and hud_ratio >= 12.0
	)
	return {
		"ok": ok,
		"body_ratio": body_ratio,
		"label_ratio": label_ratio,
		"muted_ratio": muted_ratio,
		"cinnabar_ratio": cinnabar_ratio,
		"hud_ratio": hud_ratio,
	}


## 暖棉纸面板卡片样式（#F7F1E5，微圆角 6px，细线黄铜描边 #B89B6A 1px，柔和纸影）。
static func make_paper_card_style(high_contrast: bool = false, phase_id: String = "lamp") -> StyleBoxFlat:
	var pal := resolve_palette(high_contrast, phase_id)
	var sb := StyleBoxFlat.new()
	sb.bg_color = pal["paper"]
	sb.set_corner_radius_all(6)
	sb.set_border_width_all(2 if high_contrast else 1)
	sb.border_color = pal["brass"]
	sb.shadow_color = pal["shadow"]
	sb.shadow_size = 6 if high_contrast else 8
	sb.shadow_offset = Vector2(0.0, 3.0)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 14.0
	sb.content_margin_bottom = 14.0
	return sb


## 朱砂主按钮样式（#B33727 底 + #F7F1E5 奶白字，hover #C94332，pressed #942B1E，focus 黄铜/暖金双线框）。
static func make_cinnabar_button_style(state: String = "normal", high_contrast: bool = false) -> StyleBoxFlat:
	var pal := resolve_palette(high_contrast, "lamp")
	var key := state.strip_edges().to_lower()
	if key == "focus":
		return make_focus_style(high_contrast, true)

	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0

	match key:
		"hover", "hovered":
			sb.bg_color = pal["cinnabar_hover"]
			sb.set_border_width_all(2 if high_contrast else 1)
			sb.border_color = pal["focus"] if high_contrast else Color("E2B979")
			sb.shadow_color = Color(0.18, 0.07, 0.05, 0.22)
			sb.shadow_size = 6
			sb.shadow_offset = Vector2(0.0, 2.0)
		"pressed":
			sb.bg_color = pal["cinnabar_pressed"]
			sb.set_border_width_all(2 if high_contrast else 1)
			sb.border_color = pal["brass_dark"]
			sb.shadow_color = Color(0.12, 0.05, 0.04, 0.10)
			sb.shadow_size = 2
			sb.shadow_offset = Vector2(0.0, 1.0)
		"disabled":
			sb.bg_color = Color("CFC4B4") if not high_contrast else Color("D8D0C2")
			sb.set_border_width_all(1)
			sb.border_color = pal["brass"]
			sb.shadow_size = 0
		_:
			sb.bg_color = pal["cinnabar"]
			sb.set_border_width_all(2 if high_contrast else 1)
			sb.border_color = Color("FDF6EA") if high_contrast else Color("D6A86C")
			sb.shadow_color = Color(0.18, 0.07, 0.05, 0.18)
			sb.shadow_size = 5
			sb.shadow_offset = Vector2(0.0, 2.0)
	return sb


## 次级棉纸描边按钮样式（暖棉纸底 + 细线黄铜描边 + 胡桃墨字）。
static func make_secondary_button_style(
	state: String = "normal",
	high_contrast: bool = false,
	phase_id: String = "lamp"
) -> StyleBoxFlat:
	var pal := resolve_palette(high_contrast, phase_id)
	var key := state.strip_edges().to_lower()
	if key == "focus":
		return make_focus_style(high_contrast, false)

	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 15.0
	sb.content_margin_right = 15.0
	sb.content_margin_top = 9.0
	sb.content_margin_bottom = 9.0
	sb.set_border_width_all(2 if high_contrast else 1)

	match key:
		"hover", "hovered":
			sb.bg_color = pal["paper_hover"]
			sb.border_color = pal["brass_dark"]
			sb.shadow_color = pal["shadow"]
			sb.shadow_size = 4
			sb.shadow_offset = Vector2(0.0, 2.0)
		"pressed":
			sb.bg_color = pal["paper_pressed"]
			sb.border_color = pal["cinnabar"]
			sb.shadow_size = 1
			sb.shadow_offset = Vector2(0.0, 1.0)
		"disabled":
			sb.bg_color = pal["paper_recessed"]
			sb.border_color = Color(pal["brass"].r, pal["brass"].g, pal["brass"].b, 0.55)
			sb.shadow_size = 0
		_:
			sb.bg_color = pal["paper"]
			sb.border_color = pal["brass"]
			sb.shadow_color = pal["shadow"]
			sb.shadow_size = 3
			sb.shadow_offset = Vector2(0.0, 1.0)
	return sb


## 透明轻文字按钮样式（支持默认常态与 hover/pressed 轻纸晕染）。
static func make_ghost_button_style(high_contrast: bool = false, state: String = "normal") -> StyleBoxFlat:
	var pal := resolve_palette(high_contrast, "lamp")
	var key := state.strip_edges().to_lower()
	if key == "focus":
		return make_focus_style(high_contrast, false)

	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 7.0
	sb.content_margin_bottom = 7.0

	match key:
		"hover", "hovered":
			sb.bg_color = Color(pal["brass"].r, pal["brass"].g, pal["brass"].b, 0.22 if high_contrast else 0.14)
			sb.set_border_width_all(1 if high_contrast else 0)
			sb.border_color = pal["brass"]
		"pressed":
			sb.bg_color = Color(pal["brass"].r, pal["brass"].g, pal["brass"].b, 0.34 if high_contrast else 0.24)
			sb.set_border_width_all(1)
			sb.border_color = pal["brass_dark"]
		_:
			sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
			sb.draw_center = false
			sb.set_border_width_all(0)
	return sb


## 深墨磨砂 HUD 胶囊样式（#141D28 + 暖棉纸字对比度 >= 15:1，高对比模式拉至纯不透明深墨）。
static func make_dark_hud_pill_style(high_contrast: bool = false) -> StyleBoxFlat:
	var pal := resolve_palette(high_contrast, "lamp")
	var sb := StyleBoxFlat.new()
	sb.bg_color = pal["hud_bg"]
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(2 if high_contrast else 1)
	sb.border_color = pal["hud_accent"] if high_contrast else Color(COLOR_BRASS_FINE.r, COLOR_BRASS_FINE.g, COLOR_BRASS_FINE.b, 0.72)
	sb.shadow_color = Color(0.02, 0.03, 0.05, 0.30)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0.0, 2.0)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


## 黄铜/暖金双线焦点框（通过外扩环与按钮内描边构成精致双线轮廓）。
static func make_focus_style(high_contrast: bool = false, on_primary: bool = false) -> StyleBoxFlat:
	var pal := resolve_palette(high_contrast, "lamp")
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(3 if high_contrast else 2)
	sb.border_color = HC_HUD_ACCENT if (high_contrast and on_primary) else pal["focus"]
	sb.set_expand_margin_all(3.0)
	sb.shadow_color = Color(pal["focus"].r, pal["focus"].g, pal["focus"].b, 0.36 if on_primary else 0.24)
	sb.shadow_size = 3
	return sb


## 构建全套手工纸墨 Theme。
static func build_theme(
	font_scale: float = 1.0,
	high_contrast: bool = false,
	phase_id: String = "lamp"
) -> Theme:
	var theme := Theme.new()
	var font := get_editorial_font()
	var pal := resolve_palette(high_contrast, phase_id)

	var body_px := scaled_font_size(BASE_BODY_PX, font_scale)
	var btn_px := scaled_font_size(BASE_BUTTON_PX, font_scale)
	var small_px := scaled_font_size(BASE_LABEL_SM_PX, font_scale)
	var tab_px := scaled_font_size(BASE_TAB_PX, font_scale)
	var input_px := scaled_font_size(BASE_INPUT_PX, font_scale)

	theme.default_font = font
	theme.default_font_size = body_px

	# 1. Label / RichTextLabel 与标题层级变体
	theme.set_color("font_color", "Label", pal["ink"])
	theme.set_constant("line_spacing", "Label", 4)
	theme.set_font_size("font_size", "Label", body_px)

	theme.set_type_variation("HeaderLarge", "Label")
	theme.set_font_size("font_size", "HeaderLarge", scaled_font_size(32, font_scale))
	theme.set_color("font_color", "HeaderLarge", pal["ink"])

	theme.set_type_variation("HeaderMedium", "Label")
	theme.set_font_size("font_size", "HeaderMedium", scaled_font_size(24, font_scale))
	theme.set_color("font_color", "HeaderMedium", pal["ink"])

	theme.set_type_variation("HeaderSmall", "Label")
	theme.set_font_size("font_size", "HeaderSmall", scaled_font_size(20, font_scale))
	theme.set_color("font_color", "HeaderSmall", pal["ink_secondary"])

	theme.set_type_variation("CaptionLabel", "Label")
	theme.set_font_size("font_size", "CaptionLabel", small_px)
	theme.set_color("font_color", "CaptionLabel", pal["ink_secondary"])

	var empty_box := StyleBoxEmpty.new()
	theme.set_stylebox("normal", "RichTextLabel", empty_box)
	theme.set_stylebox("focus", "RichTextLabel", make_focus_style(high_contrast, false))
	theme.set_color("default_color", "RichTextLabel", pal["ink"])
	theme.set_color("selection_color", "RichTextLabel", Color(pal["brass"].r, pal["brass"].g, pal["brass"].b, 0.34))
	theme.set_color("font_selected_color", "RichTextLabel", pal["ink"])
	theme.set_constant("line_separation", "RichTextLabel", 5)
	for rtl_key: String in ["normal_font_size", "bold_font_size", "italics_font_size", "bold_italics_font_size"]:
		theme.set_font_size(rtl_key, "RichTextLabel", body_px)
	theme.set_font_size("mono_font_size", "RichTextLabel", scaled_font_size(16, font_scale))

	# 2. 暖棉纸面板与暗色 HUD 胶囊变体
	var card_box := make_paper_card_style(high_contrast, phase_id)
	for panel_type: String in ["Panel", "PanelContainer", "PopupPanel", "AcceptDialog"]:
		theme.set_stylebox("panel", panel_type, card_box)

	theme.set_type_variation("PaperCard", "PanelContainer")
	theme.set_stylebox("panel", "PaperCard", card_box)

	var hud_pill_box := make_dark_hud_pill_style(high_contrast)
	theme.set_type_variation("DarkHudPill", "PanelContainer")
	theme.set_stylebox("panel", "DarkHudPill", hud_pill_box)

	var tooltip_box := make_paper_card_style(high_contrast, phase_id)
	tooltip_box.content_margin_left = 10.0
	tooltip_box.content_margin_right = 10.0
	tooltip_box.content_margin_top = 6.0
	tooltip_box.content_margin_bottom = 6.0
	theme.set_stylebox("panel", "TooltipPanel", tooltip_box)
	theme.set_color("font_color", "TooltipLabel", pal["ink"])
	theme.set_font_size("font_size", "TooltipLabel", small_px)

	# 3. 按钮家族：默认次级棉纸描边按钮 + CinnabarButton 朱砂主按钮 + GhostButton 透明轻文字按钮
	_configure_secondary_button_type(theme, "Button", btn_px, pal, high_contrast, phase_id)
	theme.set_type_variation("SecondaryPaperButton", "Button")
	_configure_secondary_button_type(theme, "SecondaryPaperButton", btn_px, pal, high_contrast, phase_id)

	for primary_var: String in ["CinnabarButton", "PrimaryButton"]:
		theme.set_type_variation(primary_var, "Button")
		_configure_cinnabar_button_type(theme, primary_var, btn_px, pal, high_contrast)

	for ghost_var: String in ["GhostButton", "FlatLinkButton"]:
		theme.set_type_variation(ghost_var, "Button")
		_configure_ghost_button_type(theme, ghost_var, btn_px, pal, high_contrast)

	_configure_secondary_button_type(theme, "OptionButton", btn_px, pal, high_contrast, phase_id)
	theme.set_constant("arrow_margin", "OptionButton", 10)

	theme.set_color("font_color", "LinkButton", pal["ink_secondary"])
	theme.set_color("font_hover_color", "LinkButton", pal["cinnabar"])
	theme.set_color("font_pressed_color", "LinkButton", pal["cinnabar_pressed"])
	theme.set_color("font_focus_color", "LinkButton", pal["cinnabar"])
	theme.set_stylebox("focus", "LinkButton", make_focus_style(high_contrast, false))
	theme.set_font_size("font_size", "LinkButton", btn_px)

	# PopupMenu（供 OptionButton / MenuButton 使用）
	var menu_panel := make_paper_card_style(high_contrast, phase_id)
	menu_panel.content_margin_left = 8.0
	menu_panel.content_margin_right = 8.0
	menu_panel.content_margin_top = 8.0
	menu_panel.content_margin_bottom = 8.0
	var menu_hover := StyleBoxFlat.new()
	menu_hover.bg_color = pal["paper_hover"]
	menu_hover.set_corner_radius_all(4)
	theme.set_stylebox("panel", "PopupMenu", menu_panel)
	theme.set_stylebox("hover", "PopupMenu", menu_hover)
	theme.set_color("font_color", "PopupMenu", pal["ink"])
	theme.set_color("font_hover_color", "PopupMenu", pal["ink"])
	theme.set_color("font_disabled_color", "PopupMenu", pal["ink_muted"])
	theme.set_font_size("font_size", "PopupMenu", small_px)

	# 4. 复古活页 Tab（TabContainer & TabBar）
	var tab_panel := make_paper_card_style(high_contrast, phase_id)
	tab_panel.corner_radius_top_left = 0
	var tab_sel := _make_tab_style("selected", pal, high_contrast)
	var tab_hov := _make_tab_style("hovered", pal, high_contrast)
	var tab_unsel := _make_tab_style("unselected", pal, high_contrast)
	var tab_dis := _make_tab_style("disabled", pal, high_contrast)
	var tab_foc := make_focus_style(high_contrast, false)

	theme.set_stylebox("panel", "TabContainer", tab_panel)
	theme.set_stylebox("tabbar_background", "TabContainer", empty_box)
	theme.set_constant("side_margin", "TabContainer", 10)
	for tab_type: String in ["TabContainer", "TabBar"]:
		theme.set_stylebox("tab_selected", tab_type, tab_sel)
		theme.set_stylebox("tab_hovered", tab_type, tab_hov)
		theme.set_stylebox("tab_unselected", tab_type, tab_unsel)
		theme.set_stylebox("tab_disabled", tab_type, tab_dis)
		theme.set_stylebox("tab_focus", tab_type, tab_foc)
		theme.set_color("font_selected_color", tab_type, pal["ink"])
		theme.set_color("font_hovered_color", tab_type, pal["ink"])
		theme.set_color("font_unselected_color", tab_type, pal["ink_secondary"])
		theme.set_color("font_disabled_color", tab_type, pal["ink_muted"])
		theme.set_font_size("font_size", tab_type, tab_px)

	# 5. 暖木/黄铜滑条与复选框（HSlider / VSlider / CheckBox / CheckButton）
	_configure_sliders(theme, pal, high_contrast)
	_configure_checkboxes(theme, btn_px, pal, high_contrast)

	# 6. 手工信笺输入框（LineEdit / TextEdit）
	var input_normal := _make_input_style(false, false, pal, high_contrast)
	var input_focus := _make_input_style(true, false, pal, high_contrast)
	var input_readonly := _make_input_style(false, true, pal, high_contrast)
	var sel_col := Color(pal["brass"].r, pal["brass"].g, pal["brass"].b, 0.35)

	theme.set_stylebox("normal", "LineEdit", input_normal)
	theme.set_stylebox("focus", "LineEdit", input_focus)
	theme.set_stylebox("read_only", "LineEdit", input_readonly)
	theme.set_color("font_color", "LineEdit", pal["ink"])
	theme.set_color("font_uneditable_color", "LineEdit", pal["ink_secondary"])
	theme.set_color("font_placeholder_color", "LineEdit", pal["ink_muted"])
	theme.set_color("caret_color", "LineEdit", COLOR_CURSOR_RED)
	theme.set_color("selection_color", "LineEdit", sel_col)
	theme.set_font_size("font_size", "LineEdit", input_px)

	theme.set_stylebox("normal", "TextEdit", input_normal)
	theme.set_stylebox("focus", "TextEdit", input_focus)
	theme.set_stylebox("read_only", "TextEdit", input_readonly)
	theme.set_color("font_color", "TextEdit", pal["ink"])
	theme.set_color("font_readonly_color", "TextEdit", pal["ink_secondary"])
	theme.set_color("font_placeholder_color", "TextEdit", pal["ink_muted"])
	theme.set_color("caret_color", "TextEdit", COLOR_CURSOR_RED)
	theme.set_color("selection_color", "TextEdit", sel_col)
	theme.set_constant("line_spacing", "TextEdit", 4)
	theme.set_font_size("font_size", "TextEdit", input_px)

	# 7. 进度条、滚动条与黄铜细分割线（ProgressBar / ScrollBar / Separator）
	var prog_bg := StyleBoxFlat.new()
	prog_bg.bg_color = pal["paper_recessed"]
	prog_bg.set_corner_radius_all(5)
	prog_bg.set_border_width_all(2 if high_contrast else 1)
	prog_bg.border_color = pal["brass"]
	prog_bg.content_margin_left = 4.0
	prog_bg.content_margin_right = 4.0
	prog_bg.content_margin_top = 3.0
	prog_bg.content_margin_bottom = 3.0

	var prog_fill := StyleBoxFlat.new()
	prog_fill.bg_color = pal["cinnabar"]
	prog_fill.set_corner_radius_all(4)

	theme.set_stylebox("background", "ProgressBar", prog_bg)
	theme.set_stylebox("fill", "ProgressBar", prog_fill)
	theme.set_color("font_color", "ProgressBar", pal["ink"])
	theme.set_font_size("font_size", "ProgressBar", small_px)

	_configure_scrollbars(theme, pal, high_contrast)

	var h_line := StyleBoxLine.new()
	h_line.color = Color(pal["brass"].r, pal["brass"].g, pal["brass"].b, 0.85 if high_contrast else 0.55)
	h_line.thickness = 2 if high_contrast else 1
	theme.set_stylebox("separator", "HSeparator", h_line)
	theme.set_constant("separation", "HSeparator", 12)

	var v_line := StyleBoxLine.new()
	v_line.color = h_line.color
	v_line.thickness = h_line.thickness
	v_line.vertical = true
	theme.set_stylebox("separator", "VSeparator", v_line)
	theme.set_constant("separation", "VSeparator", 12)

	return theme


## 将纸墨主题一键应用到目标 Control（自动解析 settings 或安全回退 SoulLedger.settings）。
static func apply_to_control(ctrl: Control, settings: Dictionary = {}) -> Theme:
	if ctrl == null:
		return null
	var effective := settings
	if effective.is_empty() and ctrl.is_inside_tree():
		var tree := ctrl.get_tree()
		if tree != null and tree.root != null:
			var ledger := tree.root.get_node_or_null("/root/SoulLedger")
			if ledger != null and ledger.get("settings") != null:
				var dom: Variant = ledger.get("settings")
				if dom.has_method("get_all"):
					var loaded: Variant = dom.call("get_all")
					if loaded is Dictionary:
						effective = loaded

	var font_scale := float(effective.get("font_scale", 1.0))
	var high_contrast := bool(effective.get("high_contrast", false))
	var phase_id := str(effective.get("phase_id", effective.get("light_phase", "lamp")))
	if phase_id.is_empty():
		phase_id = "lamp"

	var built := build_theme(font_scale, high_contrast, phase_id)
	ctrl.theme = built
	return built


## 便捷辅助：将单个 Button 直接设为朱砂主按钮样式覆盖。
static func style_button_cinnabar(btn: Button, high_contrast: bool = false) -> void:
	if btn == null:
		return
	var pal := resolve_palette(high_contrast, "lamp")
	btn.add_theme_stylebox_override("normal", make_cinnabar_button_style("normal", high_contrast))
	btn.add_theme_stylebox_override("hover", make_cinnabar_button_style("hover", high_contrast))
	btn.add_theme_stylebox_override("pressed", make_cinnabar_button_style("pressed", high_contrast))
	btn.add_theme_stylebox_override("disabled", make_cinnabar_button_style("disabled", high_contrast))
	btn.add_theme_stylebox_override("focus", make_cinnabar_button_style("focus", high_contrast))
	for ckey: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(ckey, pal["cinnabar_ink"])
	btn.add_theme_color_override("font_disabled_color", pal["ink_muted"])


## 便捷辅助：将单个 Button 直接设为透明轻文字按钮样式覆盖。
static func style_button_ghost(btn: Button, high_contrast: bool = false) -> void:
	if btn == null:
		return
	var pal := resolve_palette(high_contrast, "lamp")
	btn.add_theme_stylebox_override("normal", make_ghost_button_style(high_contrast, "normal"))
	btn.add_theme_stylebox_override("hover", make_ghost_button_style(high_contrast, "hover"))
	btn.add_theme_stylebox_override("pressed", make_ghost_button_style(high_contrast, "pressed"))
	btn.add_theme_stylebox_override("disabled", make_ghost_button_style(high_contrast, "disabled"))
	btn.add_theme_stylebox_override("focus", make_ghost_button_style(high_contrast, "focus"))
	btn.add_theme_color_override("font_color", pal["ink_secondary"])
	btn.add_theme_color_override("font_hover_color", pal["ink"])
	btn.add_theme_color_override("font_pressed_color", pal["cinnabar"])
	btn.add_theme_color_override("font_focus_color", pal["ink"])
	btn.add_theme_color_override("font_disabled_color", pal["ink_muted"])


static func _configure_secondary_button_type(
	theme: Theme,
	type_name: String,
	font_px: int,
	pal: Dictionary,
	high_contrast: bool,
	phase_id: String
) -> void:
	theme.set_stylebox("normal", type_name, make_secondary_button_style("normal", high_contrast, phase_id))
	theme.set_stylebox("hover", type_name, make_secondary_button_style("hover", high_contrast, phase_id))
	theme.set_stylebox("hover_pressed", type_name, make_secondary_button_style("pressed", high_contrast, phase_id))
	theme.set_stylebox("pressed", type_name, make_secondary_button_style("pressed", high_contrast, phase_id))
	theme.set_stylebox("disabled", type_name, make_secondary_button_style("disabled", high_contrast, phase_id))
	theme.set_stylebox("focus", type_name, make_secondary_button_style("focus", high_contrast, phase_id))
	theme.set_color("font_color", type_name, pal["ink"])
	theme.set_color("font_hover_color", type_name, pal["ink"])
	theme.set_color("font_pressed_color", type_name, pal["ink"])
	theme.set_color("font_hover_pressed_color", type_name, pal["ink"])
	theme.set_color("font_focus_color", type_name, pal["ink"])
	theme.set_color("font_disabled_color", type_name, pal["ink_muted"])
	theme.set_constant("h_separation", type_name, 8)
	theme.set_font_size("font_size", type_name, font_px)


static func _configure_cinnabar_button_type(
	theme: Theme,
	type_name: String,
	font_px: int,
	pal: Dictionary,
	high_contrast: bool
) -> void:
	theme.set_stylebox("normal", type_name, make_cinnabar_button_style("normal", high_contrast))
	theme.set_stylebox("hover", type_name, make_cinnabar_button_style("hover", high_contrast))
	theme.set_stylebox("hover_pressed", type_name, make_cinnabar_button_style("pressed", high_contrast))
	theme.set_stylebox("pressed", type_name, make_cinnabar_button_style("pressed", high_contrast))
	theme.set_stylebox("disabled", type_name, make_cinnabar_button_style("disabled", high_contrast))
	theme.set_stylebox("focus", type_name, make_cinnabar_button_style("focus", high_contrast))
	for ckey: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		theme.set_color(ckey, type_name, pal["cinnabar_ink"])
	theme.set_color("font_disabled_color", type_name, pal["ink_muted"])
	theme.set_constant("h_separation", type_name, 8)
	theme.set_font_size("font_size", type_name, font_px)


static func _configure_ghost_button_type(
	theme: Theme,
	type_name: String,
	font_px: int,
	pal: Dictionary,
	high_contrast: bool
) -> void:
	theme.set_stylebox("normal", type_name, make_ghost_button_style(high_contrast, "normal"))
	theme.set_stylebox("hover", type_name, make_ghost_button_style(high_contrast, "hover"))
	theme.set_stylebox("hover_pressed", type_name, make_ghost_button_style(high_contrast, "pressed"))
	theme.set_stylebox("pressed", type_name, make_ghost_button_style(high_contrast, "pressed"))
	theme.set_stylebox("disabled", type_name, make_ghost_button_style(high_contrast, "disabled"))
	theme.set_stylebox("focus", type_name, make_ghost_button_style(high_contrast, "focus"))
	theme.set_color("font_color", type_name, pal["ink_secondary"])
	theme.set_color("font_hover_color", type_name, pal["ink"])
	theme.set_color("font_pressed_color", type_name, pal["cinnabar"])
	theme.set_color("font_hover_pressed_color", type_name, pal["cinnabar"])
	theme.set_color("font_focus_color", type_name, pal["ink"])
	theme.set_color("font_disabled_color", type_name, pal["ink_muted"])
	theme.set_constant("h_separation", type_name, 6)
	theme.set_font_size("font_size", type_name, font_px)


static func _make_tab_style(state: String, pal: Dictionary, high_contrast: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_left = 0
	sb.corner_radius_bottom_right = 0
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 9.0
	sb.content_margin_bottom = 9.0

	match state:
		"selected":
			sb.bg_color = pal["paper"]
			sb.border_width_top = 3 if high_contrast else 2
			sb.border_width_left = 2 if high_contrast else 1
			sb.border_width_right = 2 if high_contrast else 1
			sb.border_width_bottom = 0
			sb.border_color = pal["cinnabar"]
		"hovered":
			sb.bg_color = pal["paper_hover"]
			sb.border_width_top = 2 if high_contrast else 1
			sb.border_width_left = 1
			sb.border_width_right = 1
			sb.border_width_bottom = 1
			sb.border_color = pal["brass_dark"]
		"disabled":
			sb.bg_color = pal["paper_recessed"]
			sb.set_border_width_all(1)
			sb.border_color = Color(pal["brass"].r, pal["brass"].g, pal["brass"].b, 0.45)
		_:
			sb.bg_color = pal["paper_recessed"]
			sb.set_border_width_all(1)
			sb.border_color = pal["brass"]
	return sb


static func _make_input_style(
	focused: bool,
	readonly: bool,
	pal: Dictionary,
	high_contrast: bool
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = pal["paper_recessed"] if readonly else pal["paper_inset"]
	sb.set_corner_radius_all(5)
	if focused:
		sb.set_border_width_all(2)
		sb.border_color = pal["cinnabar"] if not high_contrast else pal["focus"]
		sb.shadow_color = Color(pal["focus"].r, pal["focus"].g, pal["focus"].b, 0.20)
		sb.shadow_size = 3
	else:
		sb.set_border_width_all(2 if high_contrast else 1)
		sb.border_color = pal["brass_dark"] if high_contrast else pal["brass"]
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	return sb


static func _configure_sliders(theme: Theme, pal: Dictionary, high_contrast: bool) -> void:
	var h_track := StyleBoxFlat.new()
	h_track.bg_color = pal["paper_recessed"]
	h_track.set_corner_radius_all(4)
	h_track.set_border_width_all(1)
	h_track.border_color = pal["brass_dark"]
	h_track.content_margin_top = 4.0
	h_track.content_margin_bottom = 4.0
	h_track.content_margin_left = 4.0
	h_track.content_margin_right = 4.0

	var v_track := h_track.duplicate() as StyleBoxFlat

	var fill_normal := StyleBoxFlat.new()
	fill_normal.bg_color = pal["brass_dark"] if not high_contrast else pal["cinnabar"]
	fill_normal.set_corner_radius_all(4)

	var fill_hi := StyleBoxFlat.new()
	fill_hi.bg_color = pal["cinnabar"]
	fill_hi.set_corner_radius_all(4)

	var knob_normal := _get_slider_knob_icon("normal", high_contrast)
	var knob_hi := _get_slider_knob_icon("highlight", high_contrast)
	var knob_dis := _get_slider_knob_icon("disabled", high_contrast)

	theme.set_stylebox("slider", "HSlider", h_track)
	theme.set_stylebox("grabber_area", "HSlider", fill_normal)
	theme.set_stylebox("grabber_area_highlight", "HSlider", fill_hi)
	theme.set_icon("grabber", "HSlider", knob_normal)
	theme.set_icon("grabber_highlight", "HSlider", knob_hi)
	theme.set_icon("grabber_disabled", "HSlider", knob_dis)

	theme.set_stylebox("slider", "VSlider", v_track)
	theme.set_stylebox("grabber_area", "VSlider", fill_normal)
	theme.set_stylebox("grabber_area_highlight", "VSlider", fill_hi)
	theme.set_icon("grabber", "VSlider", knob_normal)
	theme.set_icon("grabber_highlight", "VSlider", knob_hi)
	theme.set_icon("grabber_disabled", "VSlider", knob_dis)


static func _configure_checkboxes(
	theme: Theme,
	font_px: int,
	pal: Dictionary,
	high_contrast: bool
) -> void:
	var row_normal := make_ghost_button_style(high_contrast, "normal")
	row_normal.content_margin_left = 8.0
	row_normal.content_margin_right = 8.0
	row_normal.content_margin_top = 6.0
	row_normal.content_margin_bottom = 6.0
	var row_hover := make_ghost_button_style(high_contrast, "hover")
	row_hover.content_margin_left = 8.0
	row_hover.content_margin_right = 8.0
	row_hover.content_margin_top = 6.0
	row_hover.content_margin_bottom = 6.0
	var row_pressed := make_ghost_button_style(high_contrast, "pressed")
	row_pressed.content_margin_left = 8.0
	row_pressed.content_margin_right = 8.0
	row_pressed.content_margin_top = 6.0
	row_pressed.content_margin_bottom = 6.0
	var row_focus := make_focus_style(high_contrast, false)

	for cb_type: String in ["CheckBox", "CheckButton"]:
		theme.set_stylebox("normal", cb_type, row_normal)
		theme.set_stylebox("hover", cb_type, row_hover)
		theme.set_stylebox("hover_pressed", cb_type, row_hover)
		theme.set_stylebox("pressed", cb_type, row_pressed)
		theme.set_stylebox("disabled", cb_type, row_normal)
		theme.set_stylebox("focus", cb_type, row_focus)
		theme.set_color("font_color", cb_type, pal["ink"])
		theme.set_color("font_hover_color", cb_type, pal["ink"])
		theme.set_color("font_pressed_color", cb_type, pal["ink"])
		theme.set_color("font_hover_pressed_color", cb_type, pal["ink"])
		theme.set_color("font_focus_color", cb_type, pal["ink"])
		theme.set_color("font_disabled_color", cb_type, pal["ink_muted"])
		theme.set_font_size("font_size", cb_type, font_px)

	theme.set_constant("h_separation", "CheckBox", 10)
	theme.set_icon("checked", "CheckBox", _get_checkbox_icon(true, false, high_contrast))
	theme.set_icon("unchecked", "CheckBox", _get_checkbox_icon(false, false, high_contrast))
	theme.set_icon("checked_disabled", "CheckBox", _get_checkbox_icon(true, true, high_contrast))
	theme.set_icon("unchecked_disabled", "CheckBox", _get_checkbox_icon(false, true, high_contrast))

	theme.set_constant("h_separation", "CheckButton", 12)
	theme.set_icon("checked", "CheckButton", _get_switch_icon(true, false, high_contrast))
	theme.set_icon("unchecked", "CheckButton", _get_switch_icon(false, false, high_contrast))
	theme.set_icon("checked_disabled", "CheckButton", _get_switch_icon(true, true, high_contrast))
	theme.set_icon("unchecked_disabled", "CheckButton", _get_switch_icon(false, true, high_contrast))


static func _configure_scrollbars(theme: Theme, pal: Dictionary, high_contrast: bool) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(pal["paper_recessed"].r, pal["paper_recessed"].g, pal["paper_recessed"].b, 0.65)
	track.set_corner_radius_all(4)
	track.content_margin_left = 3.0
	track.content_margin_right = 3.0
	track.content_margin_top = 3.0
	track.content_margin_bottom = 3.0

	var thumb := StyleBoxFlat.new()
	thumb.bg_color = pal["brass_dark"] if high_contrast else pal["brass"]
	thumb.set_corner_radius_all(4)

	var thumb_hi := StyleBoxFlat.new()
	thumb_hi.bg_color = pal["cinnabar"]
	thumb_hi.set_corner_radius_all(4)

	for sb_type: String in ["HScrollBar", "VScrollBar"]:
		theme.set_stylebox("scroll", sb_type, track)
		theme.set_stylebox("scroll_focus", sb_type, track)
		theme.set_stylebox("grabber", sb_type, thumb)
		theme.set_stylebox("grabber_highlight", sb_type, thumb_hi)
		theme.set_stylebox("grabber_pressed", sb_type, thumb_hi)


## 程序化生成黄铜铆钉滑块旋钮（零外部贴图依赖，兼容无头与 GL Compatibility）。
static func _get_slider_knob_icon(state: String, high_contrast: bool) -> ImageTexture:
	var cache_key := "knob_%s_%s" % [state, str(high_contrast)]
	if _icon_cache.has(cache_key):
		return _icon_cache[cache_key]

	var sz := 20
	var img := Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var rim := HC_INK_PRIMARY if high_contrast else COLOR_INK_WALNUT
	var fill := COLOR_BRASS_FINE
	if state == "highlight":
		fill = HC_CINNABAR if high_contrast else COLOR_CINNABAR
	elif state == "disabled":
		fill = Color("BFB5A6")
	elif high_contrast:
		fill = HC_FOCUS_GOLD
	var core := HC_PAPER if high_contrast else COLOR_COTTON_PAPER

	var center := Vector2(float(sz - 1) * 0.5, float(sz - 1) * 0.5)
	for y: int in range(sz):
		for x: int in range(sz):
			var d := Vector2(float(x), float(y)).distance_to(center)
			if d <= 3.2:
				img.set_pixel(x, y, core)
			elif d <= 7.2:
				img.set_pixel(x, y, fill)
			elif d <= 8.8:
				img.set_pixel(x, y, rim)

	var tex := ImageTexture.create_from_image(img)
	_icon_cache[cache_key] = tex
	return tex


## 程序化生成黄铜框+朱砂勾复选框图标。
static func _get_checkbox_icon(checked: bool, disabled: bool, high_contrast: bool) -> ImageTexture:
	var cache_key := "cb_%s_%s_%s" % [str(checked), str(disabled), str(high_contrast)]
	if _icon_cache.has(cache_key):
		return _icon_cache[cache_key]

	var sz := 20
	var img := Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var bg := HC_PAPER if high_contrast else COLOR_PAPER_INSET
	var border := HC_BRASS_BORDER if high_contrast else COLOR_BRASS_DARK
	var mark := HC_CINNABAR if high_contrast else COLOR_CINNABAR
	if disabled:
		border = Color(border.r, border.g, border.b, 0.5)
		mark = Color(mark.r, mark.g, mark.b, 0.5)

	var bw := 2 if high_contrast else 2
	for y: int in range(2, sz - 2):
		for x: int in range(2, sz - 2):
			var on_border := (x < 2 + bw or x >= sz - 2 - bw or y < 2 + bw or y >= sz - 2 - bw)
			img.set_pixel(x, y, border if on_border else bg)

	if checked:
		for y: int in range(5, sz - 5):
			for x: int in range(5, sz - 5):
				var d1 := absf(float((x - 5) - (y - 9)))
				var d2 := absf(float((x - 8) + (y - 13)))
				if (x <= 9 and y >= 9 and d1 <= 1.4) or (x >= 8 and y <= 14 and d2 <= 1.5):
					img.set_pixel(x, y, mark)

	var tex := ImageTexture.create_from_image(img)
	_icon_cache[cache_key] = tex
	return tex


## 程序化生成暖木/朱砂拨杆开关图标（供 CheckButton 使用）。
static func _get_switch_icon(checked: bool, disabled: bool, high_contrast: bool) -> ImageTexture:
	var cache_key := "sw_%s_%s_%s" % [str(checked), str(disabled), str(high_contrast)]
	if _icon_cache.has(cache_key):
		return _icon_cache[cache_key]

	var w := 36
	var h := 20
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var track_col := (HC_CINNABAR if high_contrast else COLOR_CINNABAR) if checked else (Color("CFC6B6") if not high_contrast else Color("BFB5A4"))
	var rim_col := HC_INK_PRIMARY if high_contrast else COLOR_BRASS_DARK
	var knob_col := HC_PAPER if high_contrast else COLOR_COTTON_PAPER
	if disabled:
		track_col = Color(track_col.r, track_col.g, track_col.b, 0.5)
		rim_col = Color(rim_col.r, rim_col.g, rim_col.b, 0.5)

	var r := 8.0
	var left_c := Vector2(10.0, 9.5)
	var right_c := Vector2(float(w) - 11.0, 9.5)
	var knob_c := right_c if checked else left_c

	for y: int in range(h):
		for x: int in range(w):
			var p := Vector2(float(x), float(y))
			var clamped_x := clampf(p.x, left_c.x, right_c.x)
			var dist_track := p.distance_to(Vector2(clamped_x, left_c.y))
			var dist_knob := p.distance_to(knob_c)
			if dist_knob <= 5.6:
				img.set_pixel(x, y, knob_col)
			elif dist_knob <= 6.6:
				img.set_pixel(x, y, rim_col)
			elif dist_track <= r - 1.2:
				img.set_pixel(x, y, track_col)
			elif dist_track <= r:
				img.set_pixel(x, y, rim_col)

	var tex := ImageTexture.create_from_image(img)
	_icon_cache[cache_key] = tex
	return tex


## 确保前景色相对背景色达到目标 WCAG 对比度阈值。
static func _ensure_min_contrast(fg: Color, bg: Color, min_ratio: float, darken_fg: bool = true) -> Color:
	if ArtPaletteTokens.contrast_ratio(fg, bg) >= min_ratio:
		return fg
	var target := Color.BLACK if darken_fg else Color.WHITE
	var candidate := fg
	for i: int in range(1, 21):
		candidate = fg.lerp(target, float(i) * 0.05)
		candidate.a = 1.0
		if ArtPaletteTokens.contrast_ratio(candidate, bg) >= min_ratio:
			return candidate
	return target
