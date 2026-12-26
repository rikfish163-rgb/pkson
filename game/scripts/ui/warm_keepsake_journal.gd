class_name WarmKeepsakeJournal
extends Control

## Quiet linen-paper notebook (《这个周末留下的事》) showing ONLY the real factual
## moments the player actually lived — zero scores, zero personality labels, zero counts.
## Supports single-moment atomic hard-delete via WarmthLedger / WarmthLedgerState
## that visibly removes the entry and signals linked room-prop rollback.

signal close_requested()
signal delete_requested(moment_id: StringName)
signal moment_removed(moment_id: StringName, rolled_back_prop_key: StringName)
signal prop_rollback_requested(stage_id: StringName, prop_id: StringName, prop_key: StringName)
signal echo_requested(cue_id: StringName)

const FONT_PATH: String = "res://assets/fonts/lxgw_wenkai.ttf"

## Three quiet lived sections grouping the four underlying narrative pillars.
const SECTION_SELF_CARE: StringName = &"self_care"
const SECTION_HELD_PLACE: StringName = &"held_place"
const SECTION_WORDS_OUTWARD: StringName = &"words_outward"

const SECTION_ORDER: Array[StringName] = [
	SECTION_SELF_CARE,
	SECTION_HELD_PLACE,
	SECTION_WORDS_OUTWARD,
]

## Palette — warm unbleached linen paper + deep warm ink (WCAG AA >= 4.5:1).
const COLOR_BACKDROP: Color = Color(0.110, 0.133, 0.165, 0.68)
const COLOR_LINEN_PAPER: Color = Color(0.957, 0.937, 0.894, 0.98)
const COLOR_LINEN_CARD: Color = Color(0.925, 0.896, 0.838, 1.0)
const COLOR_LINEN_CARD_HOVER: Color = Color(0.902, 0.868, 0.802, 1.0)
const COLOR_LINEN_BORDER: Color = Color(0.824, 0.776, 0.690, 1.0)
const COLOR_SPINE_ACCENT: Color = Color(0.776, 0.694, 0.569, 0.85)
const COLOR_INK_PRIMARY: Color = Color(0.169, 0.145, 0.125, 1.0)
const COLOR_INK_SECONDARY: Color = Color(0.353, 0.314, 0.278, 1.0)
const COLOR_BRASS_TEXT: Color = Color(0.490, 0.322, 0.133, 1.0)
const COLOR_BRASS_FOCUS: Color = Color(0.722, 0.514, 0.275, 1.0)
const COLOR_REMOVE_INK: Color = Color(0.561, 0.247, 0.204, 1.0)
const COLOR_REMOVE_BG_HOVER: Color = Color(0.945, 0.878, 0.858, 1.0)

const FORBIDDEN_FAMILY_TERMS: PackedStringArray = [
	"父母", "回家", "和解", "原谅", "家里",
]

var _ui_built: bool = false
var _font: Font = null
var _theme_cache: Theme = null
var _font_scale: float = 1.0
var _reduced_motion: bool = false
var _family_boundary_locked: bool = false
var _is_open: bool = false

var _state: WarmthLedgerState = null
var _ledger_store: WarmthLedger = null
var _resolved_override_by_id: Dictionary[StringName, String] = {}
var _resolved_by_index: Array[String] = []
var _visible_moment_ids: Array[StringName] = []
var _moment_by_id: Dictionary[StringName, LedgerMoment] = {}
var _row_by_moment_id: Dictionary[StringName, Control] = {}
var _section_box_by_id: Dictionary[StringName, VBoxContainer] = {}
var _section_vignette_row_by_id: Dictionary[StringName, HBoxContainer] = {}
var _section_list_by_id: Dictionary[StringName, VBoxContainer] = {}

var _strings: Dictionary[String, String] = {
	"journal_title": "这个周末留下的事",
	"journal_close": "合上",
	"journal_empty": "这一页还空着。",
	"journal_morning_cup_fallback": "桌上留着一只晨光里的空杯。",
	"journal_section_self_care": "自己爱自己",
	"journal_section_held_place": "有人留位置",
	"journal_section_words_outward": "想递出去的话",
	"journal_action_echo": "听一下",
	"journal_action_remove": "移走",
	"journal_day_prefix": "第",
	"journal_day_suffix": "天",
}

var _backdrop: ColorRect = null
var _center_shell: MarginContainer = null
var _paper_panel: PanelContainer = null
var _scene_accent_strip: TextureRect = null
var _title_label: Label = null
var _close_button: Button = null
var _scroll: ScrollContainer = null
var _sections_root: VBoxContainer = null
var _empty_fallback_box: PanelContainer = null
var _fallback_vignette_texture: TextureRect = null
var _fallback_cup_texture: TextureRect = null
var _fallback_cup_glyph: _MorningCupGlyph = null
var _empty_label: Label = null
var _open_tween: Tween = null
var _row_tweens: Array[Tween] = []
var _prop_texture_cache: Dictionary[String, Texture2D] = {}
var _scene_texture_cache: Dictionary[String, Texture2D] = {}
var _vignette_texture_cache: Dictionary[String, Texture2D] = {}


func _exit_tree() -> void:
	prepare_shutdown()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ensure_built()
	visible = false
	_is_open = false


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open or not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_journal()


const STRING_KEY_ALIASES: Dictionary[String, String] = {
	"keepsake.title": "journal_title",
	"keepsake.btn.close": "journal_close",
	"keepsake.empty": "journal_empty",
	"keepsake.fallback.morning_cup": "journal_morning_cup_fallback",
	"keepsake.section.self": "journal_section_self_care",
	"keepsake.section.held": "journal_section_held_place",
	"keepsake.section.give": "journal_section_words_outward",
	"keepsake.btn.echo": "journal_action_echo",
	"keepsake.btn.remove": "journal_action_remove",
}

var _moment_string_table: Dictionary[String, String] = {}


func configure_strings(table: Dictionary) -> void:
	for k: Variant in table.keys():
		var raw_key: String = String(k)
		var val: String = String(table[k])
		if _strings.has(raw_key):
			_strings[raw_key] = val
		elif STRING_KEY_ALIASES.has(raw_key):
			_strings[STRING_KEY_ALIASES[raw_key]] = val
		if raw_key.begins_with("keepsake.moment."):
			_moment_string_table[raw_key] = val
	if _ui_built:
		_refresh_static_labels()
		_rebuild_entries()


func apply_settings(snapshot: Dictionary) -> void:
	if snapshot.has("font_scale"):
		_font_scale = clampf(float(snapshot["font_scale"]), 1.0, 1.35)
	if snapshot.has("reduced_motion"):
		_reduced_motion = bool(snapshot["reduced_motion"])
	if snapshot.has("family_boundary_locked") and bool(snapshot["family_boundary_locked"]):
		_family_boundary_locked = true
	if _ui_built:
		_apply_theme_scale()
		_rebuild_entries()


func set_family_boundary_locked(locked: bool) -> void:
	if locked:
		_family_boundary_locked = true
		if _ui_built:
			_rebuild_entries()


func bind_ledger(state: WarmthLedgerState, store: WarmthLedger = null) -> void:
	_state = state
	_ledger_store = store
	if _state != null and _state.profile != null and _state.profile.family_boundary_locked:
		_family_boundary_locked = true
	if _ui_built:
		_rebuild_entries()


## Frozen M11 contract: render(state: WarmthLedgerState, resolved_moments: Array[String]).
func render(state: WarmthLedgerState, resolved_moments: Array[String] = []) -> void:
	_ensure_built()
	_state = state
	_resolved_by_index = resolved_moments.duplicate()
	_resolved_override_by_id.clear()
	if _state != null:
		if _state.profile != null and _state.profile.family_boundary_locked:
			_family_boundary_locked = true
		for i: int in range(mini(_state.moments.size(), resolved_moments.size())):
			var m: LedgerMoment = _state.moments[i]
			if m != null and m.moment_id != &"" and not resolved_moments[i].strip_edges().is_empty():
				_resolved_override_by_id[m.moment_id] = resolved_moments[i].strip_edges()
	_rebuild_entries()


func render_from_dict(data: Dictionary, resolved_moments: Array[String] = []) -> void:
	var hydrated: WarmthLedgerState = WarmthLedgerState.from_dict(data)
	render(hydrated, resolved_moments)


func open_journal(state: WarmthLedgerState = null, resolved_moments: Array[String] = [], store: WarmthLedger = null) -> void:
	_ensure_built()
	if store != null:
		_ledger_store = store
	if state != null:
		render(state, resolved_moments)
	else:
		_rebuild_entries()
	_is_open = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not is_in_group(&"qa_modal"):
		add_to_group(&"qa_modal")
	_kill_open_tween()
	if _reduced_motion or not is_inside_tree():
		modulate.a = 1.0
	else:
		modulate.a = 0.0
		_open_tween = create_tween()
		_open_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		_open_tween.tween_property(self, "modulate:a", 1.0, 0.22)
	_focus_first_interactive()


func close_journal() -> void:
	if not _is_open and not visible:
		return
	_is_open = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_in_group(&"qa_modal"):
		remove_from_group(&"qa_modal")
	_kill_open_tween()
	if _reduced_motion or not is_inside_tree():
		visible = false
		modulate.a = 1.0
		close_requested.emit()
		return
	_open_tween = create_tween()
	_open_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_open_tween.tween_property(self, "modulate:a", 0.0, 0.16)
	_open_tween.tween_callback(_finish_close)


func is_journal_open() -> bool:
	return _is_open


func get_visible_moment_ids() -> Array[StringName]:
	return _visible_moment_ids.duplicate()


## True when the notebook gracefully shows the 0-moment morning_cup_fallback card.
func is_showing_morning_cup_fallback() -> bool:
	return _empty_fallback_box != null and _empty_fallback_box.visible


## Atomic single-moment hard-delete: calls WarmthLedger.remove_moment_and_save() or
## WarmthLedgerState.remove_moment(), removes the UI row, and emits prop rollback signals.
func delete_moment_by_id(moment_id: StringName) -> StringName:
	if moment_id == &"" or not _moment_by_id.has(moment_id):
		return &""
	var target: LedgerMoment = _moment_by_id[moment_id]
	if target == null or not target.removable:
		return &""

	var stage_id: StringName = target.stage_id
	var bound_prop_id: StringName = target.bound_prop_id
	var expected_prop_key: StringName = WarmthLedgerState.make_prop_key(stage_id, bound_prop_id)
	var reverted_key: StringName = &""

	if _ledger_store != null and _state != null:
		var result: Dictionary[String, Variant] = _ledger_store.remove_moment_and_save(_state, moment_id)
		var raw_key: Variant = result.get("reverted_prop_key", &"")
		if raw_key is StringName:
			reverted_key = raw_key
		else:
			reverted_key = StringName(String(raw_key))
	elif _state != null:
		reverted_key = _state.remove_moment(moment_id)

	var rollback_key: StringName = reverted_key if reverted_key != &"" else expected_prop_key

	# Synchronously remove from tracked visible state before emitting signals.
	_moment_by_id.erase(moment_id)
	_resolved_override_by_id.erase(moment_id)
	var idx: int = _visible_moment_ids.find(moment_id)
	if idx >= 0:
		_visible_moment_ids.remove_at(idx)

	var row_node: Control = _row_by_moment_id.get(moment_id, null)
	_row_by_moment_id.erase(moment_id)
	var section_id: StringName = _pillar_to_section(target.pillar)

	if row_node != null and is_instance_valid(row_node):
		if _reduced_motion or not is_inside_tree():
			var parent_node: Node = row_node.get_parent()
			if parent_node != null:
				parent_node.remove_child(row_node)
			row_node.queue_free()
			_rebuild_section_vignettes(section_id)
			_update_section_visibility(section_id)
			_update_empty_state()
			_focus_first_interactive()
		else:
			var row_tween: Tween = create_tween()
			_row_tweens.append(row_tween)
			row_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			row_tween.tween_property(row_node, "modulate:a", 0.0, 0.18)
			row_tween.tween_callback(_finalize_row_removal.bind(row_node, section_id))
	else:
		_rebuild_section_vignettes(section_id)
		_update_section_visibility(section_id)
		_update_empty_state()
		_focus_first_interactive()

	delete_requested.emit(moment_id)
	if stage_id != &"" and bound_prop_id != &"":
		prop_rollback_requested.emit(stage_id, bound_prop_id, rollback_key)
	moment_removed.emit(moment_id, rollback_key)
	return rollback_key


func prepare_shutdown() -> void:
	_kill_open_tween()
	for tw: Tween in _row_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_row_tweens.clear()
	_prop_texture_cache.clear()
	_scene_texture_cache.clear()
	_vignette_texture_cache.clear()
	_is_open = false
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _finish_close() -> void:
	visible = false
	modulate.a = 1.0
	close_requested.emit()


func _finalize_row_removal(row_node: Control, section_id: StringName) -> void:
	if row_node != null and is_instance_valid(row_node):
		var parent_node: Node = row_node.get_parent()
		if parent_node != null:
			parent_node.remove_child(row_node)
		row_node.queue_free()
	_rebuild_section_vignettes(section_id)
	_update_section_visibility(section_id)
	_update_empty_state()
	if _is_open:
		_focus_first_interactive()


func _ensure_built() -> void:
	if _ui_built:
		return
	_ui_built = true
	_load_font()
	_build_theme()

	_backdrop = ColorRect.new()
	_backdrop.name = "Backdrop"
	_backdrop.color = COLOR_BACKDROP
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.gui_input.connect(_on_backdrop_gui_input)
	add_child(_backdrop)

	_center_shell = MarginContainer.new()
	_center_shell.name = "NotebookShell"
	_center_shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_center_shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center_shell.add_theme_constant_override("margin_left", 96)
	_center_shell.add_theme_constant_override("margin_right", 96)
	_center_shell.add_theme_constant_override("margin_top", 44)
	_center_shell.add_theme_constant_override("margin_bottom", 44)
	add_child(_center_shell)

	var center := CenterContainer.new()
	center.name = "CenterAlign"
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center_shell.add_child(center)

	_paper_panel = PanelContainer.new()
	_paper_panel.name = "LinenNotebookPanel"
	_paper_panel.custom_minimum_size = Vector2(720.0, 520.0)
	_paper_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_paper_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_paper_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_paper_panel.add_theme_stylebox_override("panel", _make_paper_panel_style())
	center.add_child(_paper_panel)

	var spine_layout := HBoxContainer.new()
	spine_layout.name = "SpineAndPage"
	spine_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spine_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spine_layout.add_theme_constant_override("separation", 0)
	_paper_panel.add_child(spine_layout)

	var spine_stripe := ColorRect.new()
	spine_stripe.name = "LinenSpine"
	spine_stripe.custom_minimum_size = Vector2(6.0, 0.0)
	spine_stripe.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spine_stripe.color = COLOR_SPINE_ACCENT
	spine_stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spine_layout.add_child(spine_stripe)

	var page_margin := MarginContainer.new()
	page_margin.name = "PageMargin"
	page_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_margin.add_theme_constant_override("margin_left", 36)
	page_margin.add_theme_constant_override("margin_right", 28)
	page_margin.add_theme_constant_override("margin_top", 28)
	page_margin.add_theme_constant_override("margin_bottom", 28)
	spine_layout.add_child(page_margin)

	var page_vbox := VBoxContainer.new()
	page_vbox.name = "PageContent"
	page_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_vbox.add_theme_constant_override("separation", 16)
	page_margin.add_child(page_vbox)

	var header_banner := PanelContainer.new()
	header_banner.name = "HeaderAccentBanner"
	header_banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var banner_sb := StyleBoxFlat.new()
	banner_sb.bg_color = Color(0.941, 0.916, 0.865, 1.0)
	banner_sb.set_corner_radius_all(8)
	banner_sb.content_margin_left = 0.0
	banner_sb.content_margin_right = 0.0
	banner_sb.content_margin_top = 0.0
	banner_sb.content_margin_bottom = 0.0
	header_banner.add_theme_stylebox_override("panel", banner_sb)
	page_vbox.add_child(header_banner)

	_scene_accent_strip = TextureRect.new()
	_scene_accent_strip.name = "SceneAccentStrip"
	_scene_accent_strip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scene_accent_strip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_scene_accent_strip.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_scene_accent_strip.modulate = Color(1.0, 1.0, 1.0, 0.22)
	_scene_accent_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_banner.add_child(_scene_accent_strip)

	var header_pad := MarginContainer.new()
	header_pad.name = "HeaderPad"
	header_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_pad.add_theme_constant_override("margin_left", 14)
	header_pad.add_theme_constant_override("margin_right", 12)
	header_pad.add_theme_constant_override("margin_top", 10)
	header_pad.add_theme_constant_override("margin_bottom", 10)
	header_banner.add_child(header_pad)

	var header := HBoxContainer.new()
	header.name = "HeaderRow"
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_theme_constant_override("separation", 12)
	header_pad.add_child(header)

	_title_label = Label.new()
	_title_label.name = "NotebookTitle"
	_title_label.text = _strings["journal_title"]
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_color_override("font_color", COLOR_INK_PRIMARY)
	header.add_child(_title_label)

	_close_button = Button.new()
	_close_button.name = "CloseButton"
	_close_button.text = _strings["journal_close"]
	_close_button.focus_mode = Control.FOCUS_ALL
	_close_button.custom_minimum_size = Vector2(76.0, 40.0)
	_close_button.pressed.connect(close_journal)
	_style_quiet_button(_close_button, COLOR_INK_SECONDARY, COLOR_LINEN_CARD)
	header.add_child(_close_button)

	var rule_line := ColorRect.new()
	rule_line.name = "HeaderRule"
	rule_line.custom_minimum_size = Vector2(0.0, 1.0)
	rule_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule_line.color = COLOR_LINEN_BORDER
	rule_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page_vbox.add_child(rule_line)

	_scroll = ScrollContainer.new()
	_scroll.name = "MomentScroll"
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.clip_contents = true
	_apply_warm_scrollbar_theme(_scroll)
	page_vbox.add_child(_scroll)

	var scroll_pad := MarginContainer.new()
	scroll_pad.name = "ScrollContentPad"
	scroll_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_pad.add_theme_constant_override("margin_left", 2)
	scroll_pad.add_theme_constant_override("margin_top", 4)
	scroll_pad.add_theme_constant_override("margin_right", 12)
	scroll_pad.add_theme_constant_override("margin_bottom", 28)
	_scroll.add_child(scroll_pad)

	_sections_root = VBoxContainer.new()
	_sections_root.name = "SectionsRoot"
	_sections_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sections_root.add_theme_constant_override("separation", 22)
	scroll_pad.add_child(_sections_root)

	for sec_id: StringName in SECTION_ORDER:
		var sec_box := VBoxContainer.new()
		sec_box.name = "Section_%s" % String(sec_id)
		sec_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sec_box.add_theme_constant_override("separation", 10)
		sec_box.visible = false
		_sections_root.add_child(sec_box)

		var sec_title := Label.new()
		sec_title.name = "SectionHeading"
		sec_title.text = _section_heading(sec_id)
		sec_title.add_theme_color_override("font_color", COLOR_BRASS_TEXT)
		sec_box.add_child(sec_title)

		var vignette_row := HBoxContainer.new()
		vignette_row.name = "SectionVignetteRow"
		vignette_row.add_theme_constant_override("separation", 10)
		vignette_row.visible = false
		sec_box.add_child(vignette_row)

		var list_box := VBoxContainer.new()
		list_box.name = "MomentList"
		list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list_box.add_theme_constant_override("separation", 8)
		sec_box.add_child(list_box)

		_section_box_by_id[sec_id] = sec_box
		_section_vignette_row_by_id[sec_id] = vignette_row
		_section_list_by_id[sec_id] = list_box

	_empty_fallback_box = PanelContainer.new()
	_empty_fallback_box.name = "MorningCupFallbackCard"
	_empty_fallback_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_empty_fallback_box.add_theme_stylebox_override("panel", _make_card_style())
	_sections_root.add_child(_empty_fallback_box)

	var fallback_vbox := VBoxContainer.new()
	fallback_vbox.name = "FallbackContent"
	fallback_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	fallback_vbox.custom_minimum_size = Vector2(0.0, 210.0)
	fallback_vbox.add_theme_constant_override("separation", 14)
	_empty_fallback_box.add_child(fallback_vbox)

	var fallback_media := HBoxContainer.new()
	fallback_media.name = "FallbackMediaRow"
	fallback_media.alignment = BoxContainer.ALIGNMENT_CENTER
	fallback_media.add_theme_constant_override("separation", 18)
	fallback_vbox.add_child(fallback_media)

	_fallback_vignette_texture = TextureRect.new()
	_fallback_vignette_texture.name = "MorningVignetteCard"
	_fallback_vignette_texture.custom_minimum_size = Vector2(160.0, 100.0)
	_fallback_vignette_texture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_fallback_vignette_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fallback_vignette_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_fallback_vignette_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fallback_media.add_child(_fallback_vignette_texture)

	_fallback_cup_texture = TextureRect.new()
	_fallback_cup_texture.name = "MorningCupSprite"
	_fallback_cup_texture.custom_minimum_size = Vector2(84.0, 84.0)
	_fallback_cup_texture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_fallback_cup_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fallback_cup_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_fallback_cup_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fallback_media.add_child(_fallback_cup_texture)

	_fallback_cup_glyph = _MorningCupGlyph.new()
	_fallback_cup_glyph.name = "MorningCupGlyph"
	_fallback_cup_glyph.custom_minimum_size = Vector2(56.0, 44.0)
	_fallback_cup_glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_fallback_cup_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fallback_media.add_child(_fallback_cup_glyph)

	_refresh_fallback_cup_visual()
	_refresh_scene_accent(&"scene_05_morning_open_window")

	_empty_label = Label.new()
	_empty_label.name = "EmptyNote"
	_empty_label.text = _strings["journal_morning_cup_fallback"]
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_empty_label.add_theme_color_override("font_color", COLOR_INK_SECONDARY)
	fallback_vbox.add_child(_empty_label)

	_apply_theme_scale()
	_rebuild_entries()


func _load_font() -> void:
	if ResourceLoader.exists(FONT_PATH):
		var loaded: Resource = load(FONT_PATH)
		if loaded is Font:
			_font = loaded


func _build_theme() -> void:
	_theme_cache = Theme.new()
	if _font != null:
		_theme_cache.default_font = _font
	theme = _theme_cache


func _apply_theme_scale() -> void:
	if _theme_cache == null:
		return
	var body_px: int = int(round(19.0 * _font_scale))
	var title_px: int = int(round(26.0 * _font_scale))
	var section_px: int = int(round(16.0 * _font_scale))
	var button_px: int = int(round(16.0 * _font_scale))

	_theme_cache.default_font_size = body_px
	if _title_label != null:
		_title_label.add_theme_font_size_override("font_size", title_px)
	if _close_button != null:
		_close_button.add_theme_font_size_override("font_size", button_px)
	if _empty_label != null:
		_empty_label.add_theme_font_size_override("font_size", body_px)
	for sec_id: StringName in SECTION_ORDER:
		var sec_box: VBoxContainer = _section_box_by_id.get(sec_id, null)
		if sec_box != null and sec_box.get_child_count() > 0:
			var heading: Node = sec_box.get_child(0)
			if heading is Label:
				(heading as Label).add_theme_font_size_override("font_size", section_px)


func _refresh_static_labels() -> void:
	if _title_label != null:
		_title_label.text = _strings["journal_title"]
	if _close_button != null:
		_close_button.text = _strings["journal_close"]
	if _empty_label != null:
		_empty_label.text = _strings["journal_morning_cup_fallback"]
	for sec_id: StringName in SECTION_ORDER:
		var sec_box: VBoxContainer = _section_box_by_id.get(sec_id, null)
		if sec_box != null and sec_box.get_child_count() > 0:
			var heading: Node = sec_box.get_child(0)
			if heading is Label:
				(heading as Label).text = _section_heading(sec_id)


func _rebuild_entries() -> void:
	if not _ui_built:
		return
	_visible_moment_ids.clear()
	_moment_by_id.clear()
	_row_by_moment_id.clear()

	for sec_id: StringName in SECTION_ORDER:
		var list_box: VBoxContainer = _section_list_by_id.get(sec_id, null)
		if list_box != null:
			for child: Node in list_box.get_children():
				list_box.remove_child(child)
				child.queue_free()

	var latest_stage_id: StringName = &"scene_05_morning_open_window"
	if _state != null:
		for i: int in range(_state.moments.size()):
			var m: LedgerMoment = _state.moments[i]
			if m == null or m.moment_id == &"":
				continue
			var detail_text: String = _resolve_moment_text(m, i)
			if detail_text.is_empty():
				continue
			if _family_boundary_locked and _contains_forbidden_family_prompt(m, detail_text):
				continue

			var sec_id: StringName = _pillar_to_section(m.pillar)
			var list_box: VBoxContainer = _section_list_by_id.get(sec_id, null)
			if list_box == null:
				continue

			if m.stage_id != &"":
				latest_stage_id = m.stage_id

			var row: Control = _build_moment_row(m, detail_text)
			list_box.add_child(row)
			_visible_moment_ids.append(m.moment_id)
			_moment_by_id[m.moment_id] = m
			_row_by_moment_id[m.moment_id] = row

	_refresh_scene_accent(latest_stage_id)
	_refresh_fallback_cup_visual()
	for sec_id: StringName in SECTION_ORDER:
		_rebuild_section_vignettes(sec_id)
		_update_section_visibility(sec_id)
	_update_empty_state()


func _build_moment_row(moment: LedgerMoment, detail_text: String) -> Control:
	var card := PanelContainer.new()
	card.name = "Moment_%s" % String(moment.moment_id)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _make_card_style())

	var row_hbox := HBoxContainer.new()
	row_hbox.name = "RowLayout"
	row_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_hbox.add_theme_constant_override("separation", 14)
	card.add_child(row_hbox)

	var prop_tex: Texture2D = _resolve_moment_prop_texture(moment)
	if prop_tex != null:
		var thumb_panel := PanelContainer.new()
		thumb_panel.name = "PropThumbFrame"
		thumb_panel.custom_minimum_size = Vector2(56.0, 56.0)
		thumb_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		thumb_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var thumb_sb := StyleBoxFlat.new()
		thumb_sb.bg_color = COLOR_LINEN_PAPER
		thumb_sb.border_color = Color(0.84, 0.79, 0.71, 0.85)
		thumb_sb.set_border_width_all(1)
		thumb_sb.set_corner_radius_all(8)
		thumb_sb.set_content_margin_all(4.0)
		thumb_panel.add_theme_stylebox_override("panel", thumb_sb)
		row_hbox.add_child(thumb_panel)

		var thumb := TextureRect.new()
		thumb.name = "PropThumbnail"
		thumb.texture = prop_tex
		thumb.custom_minimum_size = Vector2(46.0, 46.0)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb_panel.add_child(thumb)

	var text_col := VBoxContainer.new()
	text_col.name = "MomentCopy"
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 4)
	row_hbox.add_child(text_col)

	var detail_label := Label.new()
	detail_label.name = "DetailText"
	detail_label.text = detail_text
	detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_label.add_theme_color_override("font_color", COLOR_INK_PRIMARY)
	detail_label.add_theme_font_size_override("font_size", int(round(19.0 * _font_scale)))
	text_col.add_child(detail_label)

	var meta_parts: PackedStringArray = PackedStringArray()
	if moment.day_index > 0:
		meta_parts.append("%s %d %s" % [_strings["journal_day_prefix"], moment.day_index, _strings["journal_day_suffix"]])
	if not moment.scene_title.strip_edges().is_empty():
		meta_parts.append(moment.scene_title.strip_edges())
	if not meta_parts.is_empty():
		var meta_label := Label.new()
		meta_label.name = "MetaStamp"
		meta_label.text = " · ".join(meta_parts)
		meta_label.add_theme_color_override("font_color", COLOR_INK_SECONDARY)
		meta_label.add_theme_font_size_override("font_size", int(round(14.0 * _font_scale)))
		text_col.add_child(meta_label)

	var actions := HBoxContainer.new()
	actions.name = "RowActions"
	actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	actions.add_theme_constant_override("separation", 8)
	row_hbox.add_child(actions)

	if moment.voice_echo_cue_id != &"":
		var echo_btn := Button.new()
		echo_btn.name = "EchoButton"
		echo_btn.text = _strings["journal_action_echo"]
		echo_btn.focus_mode = Control.FOCUS_ALL
		echo_btn.custom_minimum_size = Vector2(68.0, 36.0)
		echo_btn.add_theme_font_size_override("font_size", int(round(15.0 * _font_scale)))
		_style_quiet_button(echo_btn, COLOR_BRASS_TEXT, COLOR_LINEN_PAPER)
		echo_btn.pressed.connect(_on_echo_pressed.bind(moment.voice_echo_cue_id))
		actions.add_child(echo_btn)

	if moment.removable:
		var remove_btn := Button.new()
		remove_btn.name = "RemoveButton"
		remove_btn.text = _strings["journal_action_remove"]
		remove_btn.focus_mode = Control.FOCUS_ALL
		remove_btn.custom_minimum_size = Vector2(64.0, 36.0)
		remove_btn.add_theme_font_size_override("font_size", int(round(15.0 * _font_scale)))
		_style_remove_button(remove_btn)
		remove_btn.pressed.connect(_on_delete_pressed.bind(moment.moment_id))
		actions.add_child(remove_btn)

	return card


func _resolve_moment_prop_texture(moment: LedgerMoment) -> Texture2D:
	var pid: StringName = moment.bound_prop_id
	if pid == &"":
		match moment.pillar:
			NarrativeTypes.EmotionalPillar.SELF_LOVE:
				pid = &"prop_hot_mug"
			NarrativeTypes.EmotionalPillar.UNDERSTAND_LOVE, NarrativeTypes.EmotionalPillar.BEING_LOVED:
				pid = &"prop_porridge_bag"
			NarrativeTypes.EmotionalPillar.LOVE_OTHERS:
				pid = &"prop_envelope_stamp"
	return _load_cached_prop_texture(pid)


func _load_cached_prop_texture(prop_id: StringName) -> Texture2D:
	var path: String = KeepsakeCardExporter.resolve_prop_texture_path(prop_id)
	if _prop_texture_cache.has(path):
		return _prop_texture_cache[path]
	var tex: Texture2D = KeepsakeCardExporter.load_texture_safe(path)
	if tex != null:
		_prop_texture_cache[path] = tex
	return tex


func _refresh_fallback_cup_visual() -> void:
	if _fallback_vignette_texture != null:
		var vig_tex: Texture2D = _load_cached_vignette_texture(
			NarrativeTypes.EmotionalPillar.LOVE_OTHERS,
			&"scene_05_morning_open_window"
		)
		_fallback_vignette_texture.texture = vig_tex
		_fallback_vignette_texture.visible = vig_tex != null
	if _fallback_cup_texture == null or _fallback_cup_glyph == null:
		return
	var cup_tex: Texture2D = _load_cached_prop_texture(&"prop_hot_mug")
	_fallback_cup_texture.texture = cup_tex
	_fallback_cup_texture.visible = cup_tex != null
	_fallback_cup_glyph.visible = cup_tex == null


func _refresh_scene_accent(stage_id: StringName) -> void:
	if _scene_accent_strip == null:
		return
	var path: String = KeepsakeCardExporter.resolve_keepsake_vignette_for_stage(stage_id)
	var tex: Texture2D = _scene_texture_cache.get(path, null)
	if tex == null:
		tex = KeepsakeCardExporter.load_texture_safe(path)
		if tex != null:
			_scene_texture_cache[path] = tex
	_scene_accent_strip.texture = tex
	_scene_accent_strip.visible = tex != null


func _load_cached_vignette_texture(
	pillar: NarrativeTypes.EmotionalPillar,
	stage_id: StringName = &""
) -> Texture2D:
	var path: String = KeepsakeCardExporter.resolve_keepsake_vignette_path(pillar, stage_id)
	if _vignette_texture_cache.has(path):
		return _vignette_texture_cache[path]
	var tex: Texture2D = KeepsakeCardExporter.load_texture_safe(path)
	if tex != null:
		_vignette_texture_cache[path] = tex
	return tex


func _rebuild_section_vignettes(sec_id: StringName) -> void:
	var row: HBoxContainer = _section_vignette_row_by_id.get(sec_id, null)
	if row == null:
		return
	for child: Node in row.get_children():
		row.remove_child(child)
		child.queue_free()

	var seen_pillars: Array[int] = []
	for mid: StringName in _visible_moment_ids:
		var m: LedgerMoment = _moment_by_id.get(mid, null)
		if m == null or _pillar_to_section(m.pillar) != sec_id:
			continue
		var p_int: int = int(m.pillar)
		if seen_pillars.has(p_int):
			continue
		seen_pillars.append(p_int)
		var vtex: Texture2D = _load_cached_vignette_texture(m.pillar, m.stage_id)
		if vtex == null:
			continue
		var card := PanelContainer.new()
		card.name = "ActVignetteCard_%d" % (p_int + 1)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = COLOR_LINEN_PAPER
		sb.border_color = COLOR_LINEN_BORDER
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(6)
		sb.set_content_margin_all(3.0)
		card.add_theme_stylebox_override("panel", sb)
		var rect := TextureRect.new()
		rect.name = "ActVignetteTexture"
		rect.texture = vtex
		rect.custom_minimum_size = Vector2(128.0, 80.0)
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(rect)
		row.add_child(card)

	row.visible = row.get_child_count() > 0


func _resolve_moment_text(moment: LedgerMoment, index: int) -> String:
	if _resolved_override_by_id.has(moment.moment_id):
		return _resolved_override_by_id[moment.moment_id]
	if index >= 0 and index < _resolved_by_index.size():
		var candidate: String = _resolved_by_index[index].strip_edges()
		if not candidate.is_empty():
			return candidate
	if moment.memory_key != &"":
		var mk: String = String(moment.memory_key)
		if _moment_string_table.has(mk):
			return _moment_string_table[mk]
	return moment.concrete_detail.strip_edges()


func _contains_forbidden_family_prompt(moment: LedgerMoment, detail_text: String) -> bool:
	var combined: String = "%s %s %s" % [String(moment.event_id), moment.scene_title, detail_text]
	for term: String in FORBIDDEN_FAMILY_TERMS:
		if combined.find(term) >= 0:
			return true
	return false


func _pillar_to_section(pillar: NarrativeTypes.EmotionalPillar) -> StringName:
	match pillar:
		NarrativeTypes.EmotionalPillar.SELF_LOVE:
			return SECTION_SELF_CARE
		NarrativeTypes.EmotionalPillar.UNDERSTAND_LOVE, NarrativeTypes.EmotionalPillar.BEING_LOVED:
			return SECTION_HELD_PLACE
		NarrativeTypes.EmotionalPillar.LOVE_OTHERS:
			return SECTION_WORDS_OUTWARD
	return SECTION_SELF_CARE


func _section_heading(sec_id: StringName) -> String:
	match sec_id:
		SECTION_SELF_CARE:
			return _strings["journal_section_self_care"]
		SECTION_HELD_PLACE:
			return _strings["journal_section_held_place"]
		SECTION_WORDS_OUTWARD:
			return _strings["journal_section_words_outward"]
	return _strings["journal_section_self_care"]


func _update_section_visibility(sec_id: StringName) -> void:
	var sec_box: VBoxContainer = _section_box_by_id.get(sec_id, null)
	var list_box: VBoxContainer = _section_list_by_id.get(sec_id, null)
	if sec_box != null and list_box != null:
		sec_box.visible = list_box.get_child_count() > 0


func _update_empty_state() -> void:
	var show_fallback: bool = _visible_moment_ids.is_empty()
	if _empty_fallback_box != null:
		_empty_fallback_box.visible = show_fallback
	if _empty_label != null:
		_empty_label.text = _strings["journal_morning_cup_fallback"]
		_empty_label.visible = show_fallback


func _focus_first_interactive() -> void:
	if not is_inside_tree():
		return
	for mid: StringName in _visible_moment_ids:
		var row: Control = _row_by_moment_id.get(mid, null)
		if row != null and is_instance_valid(row):
			for child: Node in row.find_children("*", "Button", true, false):
				if child is Button and (child as Button).visible and not (child as Button).disabled:
					(child as Button).grab_focus()
					return
	if _close_button != null and is_instance_valid(_close_button):
		_close_button.grab_focus()


func _on_delete_pressed(moment_id: StringName) -> void:
	delete_moment_by_id(moment_id)


func _on_echo_pressed(cue_id: StringName) -> void:
	if cue_id != &"":
		echo_requested.emit(cue_id)


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			close_journal()


func _kill_open_tween() -> void:
	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()
	_open_tween = null


func _apply_warm_scrollbar_theme(scroll: ScrollContainer) -> void:
	var vbar: VScrollBar = scroll.get_v_scroll_bar()
	if vbar == null:
		return
	vbar.custom_minimum_size = Vector2(7.0, 0.0)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.906, 0.871, 0.808, 0.56)
	track.set_corner_radius_all(4)
	track.content_margin_left = 1.0
	track.content_margin_right = 1.0
	var grabber := StyleBoxFlat.new()
	grabber.bg_color = Color(0.745, 0.663, 0.553, 0.78)
	grabber.set_corner_radius_all(4)
	var grabber_hover := StyleBoxFlat.new()
	grabber_hover.bg_color = Color(0.655, 0.553, 0.431, 0.94)
	grabber_hover.set_corner_radius_all(4)
	vbar.add_theme_stylebox_override("scroll", track)
	vbar.add_theme_stylebox_override("grabber", grabber)
	vbar.add_theme_stylebox_override("grabber_highlight", grabber_hover)
	vbar.add_theme_stylebox_override("grabber_pressed", grabber_hover)


func _make_paper_panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_LINEN_PAPER
	sb.border_color = COLOR_LINEN_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.shadow_color = Color(0.08, 0.07, 0.06, 0.24)
	sb.shadow_size = 18
	sb.shadow_offset = Vector2(0.0, 6.0)
	return sb


func _make_card_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_LINEN_CARD
	sb.border_color = COLOR_LINEN_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 12.0
	sb.content_margin_bottom = 12.0
	return sb


func _style_quiet_button(btn: Button, ink: Color, bg: Color) -> void:
	btn.add_theme_color_override("font_color", ink)
	btn.add_theme_color_override("font_hover_color", COLOR_INK_PRIMARY)
	btn.add_theme_color_override("font_focus_color", COLOR_INK_PRIMARY)
	btn.add_theme_color_override("font_pressed_color", COLOR_INK_PRIMARY)

	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = COLOR_LINEN_BORDER
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	normal.set_content_margin_all(8.0)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = COLOR_LINEN_CARD_HOVER
	hover.border_color = COLOR_BRASS_FOCUS

	var focus_sb := hover.duplicate() as StyleBoxFlat
	focus_sb.set_border_width_all(2)
	focus_sb.border_color = COLOR_BRASS_FOCUS

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", focus_sb)


func _style_remove_button(btn: Button) -> void:
	btn.add_theme_color_override("font_color", COLOR_REMOVE_INK)
	btn.add_theme_color_override("font_hover_color", COLOR_REMOVE_INK)
	btn.add_theme_color_override("font_focus_color", COLOR_REMOVE_INK)
	btn.add_theme_color_override("font_pressed_color", COLOR_REMOVE_INK)

	var normal := StyleBoxFlat.new()
	normal.bg_color = COLOR_LINEN_PAPER
	normal.border_color = Color(0.75, 0.56, 0.52, 0.72)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	normal.set_content_margin_all(8.0)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = COLOR_REMOVE_BG_HOVER
	hover.border_color = COLOR_REMOVE_INK

	var focus_sb := hover.duplicate() as StyleBoxFlat
	focus_sb.set_border_width_all(2)
	focus_sb.border_color = COLOR_BRASS_FOCUS

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", focus_sb)


class _MorningCupGlyph:
	extends Control

	func _draw() -> void:
		var cx: float = size.x * 0.5
		var cy: float = size.y * 0.56
		var stroke: Color = Color(0.54, 0.46, 0.36, 0.72)
		# Minimal quiet morning ceramic cup outline + saucer hairline.
		draw_rect(Rect2(cx - 14.0, cy - 11.0, 26.0, 20.0), stroke, false, 1.8)
		draw_arc(Vector2(cx + 12.0, cy - 1.0), 6.0, -PI * 0.45, PI * 0.45, 12, stroke, 1.8, true)
		draw_line(Vector2(cx - 19.0, cy + 12.0), Vector2(cx + 19.0, cy + 12.0), stroke, 1.5, true)
