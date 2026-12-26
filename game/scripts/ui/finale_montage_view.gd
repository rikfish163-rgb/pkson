class_name FinaleMontageView
extends Control

## Quiet 22-second warm visual match-cut recap (A4_FINALE_KEEPSAKE):
##   0–7s   Cold cup -> Hot tea
##   7–14s  Rain glass -> Open morning window
##   14–22s Saved warm portion + real lived keepsakes
## Ends in TWO equal-dignity exits:
##   - 留在这里 (return to roam the warm morning room)
##   - 带走一句 (copies ONLY the player's chosen short phrase cleanly to clipboard,
##              zero game branding/watermark, zero forced send).

signal montage_started()
signal montage_beat_changed(beat_index: int, beat_id: StringName)
signal montage_completed()
signal stay_here_requested()
signal phrase_copied(clean_phrase: String)
signal card_exported(path: String, clean_phrase: String)
signal exit_chosen(exit_id: StringName, carried_phrase: String)
signal journal_requested()

const FONT_PATH: String = "res://assets/fonts/lxgw_wenkai.ttf"
const TOTAL_DURATION_SEC: float = 22.0
const BEAT_1_END_SEC: float = 7.0
const BEAT_2_END_SEC: float = 14.0
const MAX_PHRASE_CHARS: int = 22

const BEAT_COLD_TO_HOT_TEA: StringName = &"cold_cup_to_hot_tea"
const BEAT_RAIN_TO_MORNING_WINDOW: StringName = &"rain_glass_to_morning_window"
const BEAT_SAVED_WARM_PORTION: StringName = &"saved_warm_portion"

const EXIT_STAY_HERE: StringName = &"EXIT_STAY_HERE"
const EXIT_TAKE_PHRASE: StringName = &"EXIT_TAKE_PHRASE"

const PLATE_01_COMMUTE: String = "res://assets/scenes/scene_01_rain_commute_store.png"
const PLATE_02_NIGHT_DESK: String = "res://assets/scenes/scene_02_apt_night_desk.png"
const PLATE_03_OUTAGE_AWNING: String = "res://assets/scenes/scene_03_hallway_outage_awning.png"
const PLATE_04_DUSK_KITCHEN: String = "res://assets/scenes/scene_04_dusk_doorway_kitchen.png"
const PLATE_05_MORNING_WINDOW: String = "res://assets/scenes/scene_05_morning_open_window.png"

const ALL_MONTAGE_PLATES: Array[String] = [
	PLATE_01_COMMUTE,
	PLATE_02_NIGHT_DESK,
	PLATE_03_OUTAGE_AWNING,
	PLATE_04_DUSK_KITCHEN,
	PLATE_05_MORNING_WINDOW,
]

const DEFAULT_SHORT_PHRASES: Array[String] = [
	"我还在。",
	"谢谢你。",
	"明天见。",
	"我收到了。",
	"先睡。",
	"我爱你。",
]

const FORBIDDEN_FAMILY_TERMS: PackedStringArray = [
	"父母", "回家", "和解", "原谅", "家里",
]

## Warm Chinese-realism palette (luminous colored shadows, never pitch black).
const COLOR_RAIN_SLATE: Color = Color(0.149, 0.204, 0.271, 1.0)
const COLOR_WARM_AMBER: Color = Color(0.949, 0.745, 0.447, 1.0)
const COLOR_MORNING_SKY: Color = Color(0.682, 0.784, 0.831, 1.0)
const COLOR_MORNING_CREAM: Color = Color(0.945, 0.902, 0.820, 1.0)
const COLOR_EXIT_PAPER: Color = Color(0.957, 0.937, 0.894, 0.92)
const COLOR_EXIT_PAPER_HOVER: Color = Color(0.980, 0.962, 0.922, 0.98)
const COLOR_EXIT_BORDER: Color = Color(0.792, 0.733, 0.627, 0.95)
const COLOR_BRASS_FOCUS: Color = Color(0.753, 0.545, 0.286, 1.0)
const COLOR_INK_PRIMARY: Color = Color(0.169, 0.145, 0.125, 1.0)
const COLOR_INK_SECONDARY: Color = Color(0.353, 0.314, 0.278, 1.0)
const COLOR_CAPTION_LIGHT: Color = Color(0.227, 0.180, 0.141, 1.0)
const COLOR_CAPTION_SCRIM: Color = Color(0.968, 0.949, 0.906, 0.92)
const COLOR_JOURNAL_CARD_BG: Color = Color(0.968, 0.949, 0.906, 0.92)
const COLOR_JOURNAL_CARD_BORDER: Color = Color(0.706, 0.620, 0.510, 0.62)

var _ui_built: bool = false
var _font: Font = null
var _theme_cache: Theme = null
var _font_scale: float = 1.0
var _reduced_motion: bool = false
var _captions_enabled: bool = true
var _family_boundary_locked: bool = false

var _playing: bool = false
var _completed: bool = false
var _elapsed_sec: float = 0.0
var _current_beat_index: int = -1

var _selected_phrase: String = "明天见。"
var _phrase_options: Array[String] = []
var _lived_moments: Array[String] = []
var _lived_prop_ids: Array[StringName] = []
var _lived_pillars: Array[NarrativeTypes.EmotionalPillar] = []
var _featured_prop_id: StringName = KeepsakeCardExporter.DEFAULT_PROP_ID
var _featured_scene_id: StringName = KeepsakeCardExporter.DEFAULT_SCENE_ID
var _last_copied_phrase: String = ""
var _last_exported_card_path: String = ""
var _card_exporter: KeepsakeCardExporter = null

var _strings: Dictionary[String, String] = {
	"finale_caption_keepsake": "这个周末留下的事。",
	"finale_caption_closing": "给明天留一份。",
	"finale_exit_stay": "留在这里",
	"finale_exit_take": "带走一句",
	"finale_copy_confirm": "复制这一句",
	"finale_save_card": "存成便签",
	"finale_copied_notice": "已复制。",
	"finale_saved_notice": "已保存。",
	"finale_back_to_exits": "先放着",
	"finale_open_journal": "翻看手账",
	"finale_morning_cup_fallback": "桌上留着一只晨光里的空杯。",
	"finale_phrase_placeholder": "留一句想带走的短话",
}

var _plate_from: TextureRect = null
var _plate_to: TextureRect = null
var _painter_canvas: _MatchCutCanvas = null
var _prop_accent_from: TextureRect = null
var _prop_accent_to: TextureRect = null
var _keepsake_vignettes_strip: HBoxContainer = null
var _keepsake_props_strip: HBoxContainer = null
var _journal_card: PanelContainer = null
var _lived_tray: VBoxContainer = null
var _caption_panel: PanelContainer = null
var _caption_label: Label = null
var _exits_shell: VBoxContainer = null
var _exits_row: HBoxContainer = null
var _stay_button: Button = null
var _take_button: Button = null
var _journal_link_button: Button = null
var _phrase_panel: PanelContainer = null
var _phrase_pills_flow: HFlowContainer = null
var _phrase_input: LineEdit = null
var _copy_button: Button = null
var _save_card_button: Button = null
var _cancel_phrase_button: Button = null
var _copied_label: Label = null

var _textures: Dictionary[String, Texture2D] = {}
var _prop_textures: Dictionary[String, Texture2D] = {}
var _vignette_textures: Dictionary[String, Texture2D] = {}
var _fade_tween: Tween = null
var _notice_tween: Tween = null


func _exit_tree() -> void:
	prepare_shutdown()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ensure_built()
	visible = false
	set_process(false)


func _process(delta: float) -> void:
	if not _playing:
		return
	advance_time(delta)


const STRING_KEY_ALIASES: Dictionary[String, String] = {
	"finale.ledger_caption": "finale_caption_keepsake",
	"finale.ending_caption": "finale_caption_closing",
	"finale.exit.stay": "finale_exit_stay",
	"finale.exit.take": "finale_exit_take",
	"finale.copied_notice": "finale_copied_notice",
	"pause.btn.keepsake": "finale_open_journal",
	"keepsake.fallback.morning_cup": "finale_morning_cup_fallback",
}


func configure_strings(table: Dictionary) -> void:
	for k: Variant in table.keys():
		var raw_key: String = String(k)
		var val: String = String(table[k])
		if _strings.has(raw_key):
			_strings[raw_key] = val
		elif STRING_KEY_ALIASES.has(raw_key):
			_strings[STRING_KEY_ALIASES[raw_key]] = val
	if _ui_built:
		_refresh_static_labels()


func apply_settings(snapshot: Dictionary) -> void:
	if snapshot.has("font_scale"):
		_font_scale = clampf(float(snapshot["font_scale"]), 1.0, 1.35)
	if snapshot.has("reduced_motion"):
		_reduced_motion = bool(snapshot["reduced_motion"])
	if snapshot.has("captions_enabled"):
		_captions_enabled = bool(snapshot["captions_enabled"])
	if snapshot.has("family_boundary_locked") and bool(snapshot["family_boundary_locked"]):
		_family_boundary_locked = true
	if _ui_built:
		_apply_theme_scale()
		_update_caption_visibility()
		if _painter_canvas != null:
			_painter_canvas.reduced_motion = _reduced_motion


func set_family_boundary_locked(locked: bool) -> void:
	if locked:
		_family_boundary_locked = true
		_rebuild_phrase_pills()


func start_montage(
	ledger: WarmthLedgerState = null,
	selected_phrase: String = "",
	phrase_options: Array[String] = []
) -> void:
	_ensure_built()
	_kill_tweens()
	reload_scene_plates()

	_lived_moments.clear()
	_lived_prop_ids.clear()
	_lived_pillars.clear()
	_featured_prop_id = KeepsakeCardExporter.DEFAULT_PROP_ID
	_featured_scene_id = KeepsakeCardExporter.DEFAULT_SCENE_ID
	if ledger != null:
		if ledger.profile != null and ledger.profile.family_boundary_locked:
			_family_boundary_locked = true
		for m: LedgerMoment in ledger.moments:
			if m == null:
				continue
			var detail: String = m.concrete_detail.strip_edges()
			if detail.is_empty():
				continue
			if _family_boundary_locked and _contains_forbidden_family_text(detail):
				continue
			_lived_moments.append(detail)
			var pid: StringName = m.bound_prop_id if m.bound_prop_id != &"" else _default_prop_for_pillar(m.pillar)
			if not _lived_prop_ids.has(pid):
				_lived_prop_ids.append(pid)
			if not _lived_pillars.has(m.pillar):
				_lived_pillars.append(m.pillar)
			_featured_prop_id = pid
			if m.stage_id != &"":
				_featured_scene_id = m.stage_id
			if _lived_moments.size() >= 5:
				break
	if _lived_prop_ids.is_empty():
		_lived_prop_ids.append(&"prop_hot_mug")
	if _lived_pillars.is_empty():
		_lived_pillars.append(NarrativeTypes.EmotionalPillar.LOVE_OTHERS)

	_phrase_options = _sanitize_phrase_options(phrase_options)
	var clean_initial: String = _sanitize_single_phrase(selected_phrase)
	if not clean_initial.is_empty():
		_selected_phrase = clean_initial
		if not _phrase_options.has(clean_initial):
			_phrase_options.insert(0, clean_initial)
	elif not _phrase_options.is_empty():
		_selected_phrase = _phrase_options[0]
	else:
		_selected_phrase = "明天见。"

	_elapsed_sec = 0.0
	_current_beat_index = -1
	_playing = true
	_completed = false
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not is_in_group(&"qa_modal"):
		add_to_group(&"qa_modal")

	_exits_shell.visible = false
	_exits_shell.modulate.a = 0.0
	_phrase_panel.visible = false
	_copied_label.visible = false
	_rebuild_lived_moments()
	_rebuild_phrase_pills()
	_phrase_input.text = _selected_phrase

	set_process(true)
	montage_started.emit()
	_apply_montage_at_time(0.0)


func advance_time(delta_sec: float) -> void:
	if not _playing:
		return
	_elapsed_sec = clampf(_elapsed_sec + maxf(delta_sec, 0.0), 0.0, TOTAL_DURATION_SEC)
	_apply_montage_at_time(_elapsed_sec)
	if _elapsed_sec >= TOTAL_DURATION_SEC:
		_complete_montage()


func skip_to_exits() -> void:
	_ensure_built()
	_elapsed_sec = TOTAL_DURATION_SEC
	_apply_montage_at_time(TOTAL_DURATION_SEC)
	_complete_montage()


func select_phrase(phrase: String) -> void:
	var clean: String = _sanitize_single_phrase(phrase)
	if clean.is_empty():
		return
	_selected_phrase = clean
	if _phrase_input != null and _phrase_input.text != clean:
		_phrase_input.text = clean
	_highlight_selected_phrase_pill()


## Copies STRICTLY ONLY the player's chosen short phrase to OS clipboard.
## Zero game title, zero watermark, zero URL, zero auto-send.
func copy_selected_phrase() -> String:
	var raw_source: String = _selected_phrase
	if _phrase_input != null and not _phrase_input.text.strip_edges().is_empty():
		raw_source = _phrase_input.text
	var clean_phrase: String = _sanitize_single_phrase(raw_source)
	if clean_phrase.is_empty():
		return ""
	_selected_phrase = clean_phrase
	_last_copied_phrase = clean_phrase
	DisplayServer.clipboard_set(clean_phrase)
	_show_copied_confirmation()
	phrase_copied.emit(clean_phrase)
	exit_chosen.emit(EXIT_TAKE_PHRASE, clean_phrase)
	return clean_phrase


func last_copied_phrase() -> String:
	return _last_copied_phrase


## Explicitly exports a clean unwatermarked 1080x1350 warm linen-paper PNG card
## containing ONLY the player's self-chosen short phrase to user://keepsake_note.png.
func save_phrase_card(output_path: String = KeepsakeCardExporter.DEFAULT_OUTPUT_PATH) -> Error:
	var raw_source: String = _selected_phrase
	if _phrase_input != null and not _phrase_input.text.strip_edges().is_empty():
		raw_source = _phrase_input.text
	var clean_phrase: String = _sanitize_single_phrase(raw_source)
	if clean_phrase.is_empty():
		return ERR_INVALID_PARAMETER
	if _card_exporter == null:
		_card_exporter = KeepsakeCardExporter.new()
	var err: Error = _card_exporter.export_phrase_card(
		clean_phrase,
		output_path,
		_featured_prop_id,
		_featured_scene_id
	)
	if err == OK:
		_selected_phrase = clean_phrase
		_last_exported_card_path = output_path
		_show_notice_confirmation(_strings["finale_saved_notice"])
		card_exported.emit(output_path, clean_phrase)
	return err


func last_exported_card_path() -> String:
	return _last_exported_card_path


func reload_scene_plates() -> int:
	_preload_optional_plates()
	return _textures.size()


func loaded_plate_count() -> int:
	return _textures.size()


func loaded_prop_count() -> int:
	return _prop_textures.size()


func loaded_vignette_count() -> int:
	return _vignette_textures.size()


func is_playing() -> bool:
	return _playing


func is_montage_completed() -> bool:
	return _completed


func current_beat_index() -> int:
	return _current_beat_index


func elapsed_seconds() -> float:
	return _elapsed_sec


func dismiss_montage() -> void:
	_kill_tweens()
	_playing = false
	set_process(false)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_in_group(&"qa_modal"):
		remove_from_group(&"qa_modal")


func prepare_shutdown() -> void:
	dismiss_montage()
	_textures.clear()
	_prop_textures.clear()
	_vignette_textures.clear()
	_card_exporter = null


func _apply_montage_at_time(t: float) -> void:
	var beat_idx: int = 0
	var beat_id: StringName = BEAT_COLD_TO_HOT_TEA
	var beat_progress: float = 0.0

	if t < BEAT_1_END_SEC:
		beat_idx = 0
		beat_id = BEAT_COLD_TO_HOT_TEA
		beat_progress = clampf(t / BEAT_1_END_SEC, 0.0, 1.0)
		if beat_progress < 0.5:
			_set_plate_pair(PLATE_01_COMMUTE, PLATE_02_NIGHT_DESK, _smooth_ease(beat_progress * 2.0))
		else:
			_set_plate_pair(PLATE_02_NIGHT_DESK, PLATE_03_OUTAGE_AWNING, _smooth_ease((beat_progress - 0.5) * 2.0))
	elif t < BEAT_2_END_SEC:
		beat_idx = 1
		beat_id = BEAT_RAIN_TO_MORNING_WINDOW
		beat_progress = clampf((t - BEAT_1_END_SEC) / (BEAT_2_END_SEC - BEAT_1_END_SEC), 0.0, 1.0)
		if beat_progress < 0.5:
			_set_plate_pair(PLATE_03_OUTAGE_AWNING, PLATE_04_DUSK_KITCHEN, _smooth_ease(beat_progress * 2.0))
		else:
			_set_plate_pair(PLATE_04_DUSK_KITCHEN, PLATE_05_MORNING_WINDOW, _smooth_ease((beat_progress - 0.5) * 2.0))
	else:
		beat_idx = 2
		beat_id = BEAT_SAVED_WARM_PORTION
		beat_progress = clampf((t - BEAT_2_END_SEC) / (TOTAL_DURATION_SEC - BEAT_2_END_SEC), 0.0, 1.0)
		_set_plate_pair(PLATE_04_DUSK_KITCHEN, PLATE_05_MORNING_WINDOW, _smooth_ease(clampf(0.45 + beat_progress * 0.55, 0.0, 1.0)))

	_apply_subtle_plate_motion(beat_progress)
	_update_match_cut_prop_overlay(beat_idx, beat_progress, t)

	if beat_idx != _current_beat_index:
		_current_beat_index = beat_idx
		montage_beat_changed.emit(beat_idx, beat_id)

	if _painter_canvas != null:
		_painter_canvas.beat_index = beat_idx
		_painter_canvas.beat_progress = beat_progress
		_painter_canvas.total_elapsed = t
		_painter_canvas.queue_redraw()

	# Keep beats 0–1 (0–14s) purely visual and silent of UI text.
	# Reveal lived Act I–IV keepsake vignettes, prop sprites & moments gently inside beat 2.
	if _keepsake_vignettes_strip != null:
		var vig_alpha: float = clampf((t - 14.3) / 1.8, 0.0, 1.0) if beat_idx == 2 else 0.0
		_keepsake_vignettes_strip.visible = (vig_alpha > 0.01) and (_keepsake_vignettes_strip.get_child_count() > 0)
		_keepsake_vignettes_strip.modulate.a = vig_alpha
	if _keepsake_props_strip != null:
		var strip_alpha: float = clampf((t - 14.8) / 1.8, 0.0, 1.0) if beat_idx == 2 else 0.0
		_keepsake_props_strip.visible = (strip_alpha > 0.01) and (_keepsake_props_strip.get_child_count() > 0)
		_keepsake_props_strip.modulate.a = strip_alpha
	if _lived_tray != null:
		var tray_alpha: float = clampf((t - 15.5) / 2.2, 0.0, 1.0) if beat_idx == 2 else 0.0
		_lived_tray.visible = (tray_alpha > 0.01) and (_lived_tray.get_child_count() > 0)
		_lived_tray.modulate.a = tray_alpha

	# Subtle closing line only in the final 3.5 seconds of beat 2.
	if _caption_panel != null and _caption_label != null:
		if beat_idx == 2 and t >= 18.5:
			_caption_label.text = _strings["finale_caption_closing"] if t >= 20.5 else _strings["finale_caption_keepsake"]
			_caption_panel.visible = _captions_enabled
			_caption_panel.modulate.a = clampf((t - 18.5) / 1.0, 0.0, 1.0)
		else:
			_caption_panel.visible = false
			_caption_panel.modulate.a = 0.0
	_sync_journal_card_visibility()


func _complete_montage() -> void:
	_playing = false
	set_process(false)
	if _completed:
		return
	_completed = true
	_exits_shell.visible = true
	_sync_journal_card_visibility()
	if _reduced_motion or not is_inside_tree():
		_exits_shell.modulate.a = 1.0
	else:
		_fade_tween = create_tween()
		_fade_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		_fade_tween.tween_property(_exits_shell, "modulate:a", 1.0, 0.45)
	if is_inside_tree() and _stay_button != null:
		_stay_button.grab_focus()
	montage_completed.emit()


func _ensure_built() -> void:
	if _ui_built:
		return
	_ui_built = true
	_load_font()
	_preload_optional_plates()
	_build_theme()

	_plate_from = TextureRect.new()
	_plate_from.name = "PlateFrom"
	_plate_from.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_plate_from.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_plate_from.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_plate_from.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plate_from)

	_plate_to = TextureRect.new()
	_plate_to.name = "PlateTo"
	_plate_to.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_plate_to.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_plate_to.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_plate_to.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plate_to)

	_painter_canvas = _MatchCutCanvas.new()
	_painter_canvas.name = "MatchCutAtmosphere"
	_painter_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_painter_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painter_canvas.reduced_motion = _reduced_motion
	add_child(_painter_canvas)

	var prop_center := CenterContainer.new()
	prop_center.name = "MatchCutPropCenter"
	prop_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	prop_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(prop_center)

	var prop_stack := Control.new()
	prop_stack.name = "MatchCutPropStack"
	prop_stack.custom_minimum_size = Vector2(220.0, 220.0)
	prop_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prop_center.add_child(prop_stack)

	_prop_accent_from = TextureRect.new()
	_prop_accent_from.name = "MatchCutPropFrom"
	_prop_accent_from.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_prop_accent_from.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_prop_accent_from.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_prop_accent_from.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prop_accent_from.visible = false
	prop_stack.add_child(_prop_accent_from)

	_prop_accent_to = TextureRect.new()
	_prop_accent_to.name = "MatchCutPropTo"
	_prop_accent_to.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_prop_accent_to.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_prop_accent_to.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_prop_accent_to.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prop_accent_to.visible = false
	prop_stack.add_child(_prop_accent_to)

	var safe_margin := MarginContainer.new()
	safe_margin.name = "FinaleSafeArea"
	safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe_margin.add_theme_constant_override("margin_left", 56)
	safe_margin.add_theme_constant_override("margin_right", 56)
	safe_margin.add_theme_constant_override("margin_top", 24)
	safe_margin.add_theme_constant_override("margin_bottom", 26)
	add_child(safe_margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.name = "FinaleLayout"
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_theme_constant_override("separation", 10)
	safe_margin.add_child(root_vbox)

	# Keep upper ~65% completely clear so the morning window, sill, pothos & mug breathe freely.
	var top_spacer := Control.new()
	top_spacer.name = "TopBreathingSpace"
	top_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(top_spacer)

	var card_center := CenterContainer.new()
	card_center.name = "FinaleCardCenter"
	card_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(card_center)

	var bottom_card := PanelContainer.new()
	bottom_card.name = "FinaleJournalCard"
	bottom_card.custom_minimum_size = Vector2(760.0, 0.0)
	bottom_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bottom_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_card.visible = false
	bottom_card.add_theme_stylebox_override("panel", _make_journal_card_style())
	card_center.add_child(bottom_card)
	_journal_card = bottom_card

	var card_vbox := VBoxContainer.new()
	card_vbox.name = "FinaleCardContent"
	card_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_vbox.add_theme_constant_override("separation", 12)
	bottom_card.add_child(card_vbox)

	var card_top_row := HBoxContainer.new()
	card_top_row.name = "KeepsakeShowcaseRow"
	card_top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	card_top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_top_row.add_theme_constant_override("separation", 16)
	card_vbox.add_child(card_top_row)

	_keepsake_vignettes_strip = HBoxContainer.new()
	_keepsake_vignettes_strip.name = "KeepsakeVignettesStrip"
	_keepsake_vignettes_strip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_keepsake_vignettes_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keepsake_vignettes_strip.add_theme_constant_override("separation", 10)
	_keepsake_vignettes_strip.visible = false
	card_top_row.add_child(_keepsake_vignettes_strip)

	_keepsake_props_strip = HBoxContainer.new()
	_keepsake_props_strip.name = "KeepsakePropsStrip"
	_keepsake_props_strip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_keepsake_props_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keepsake_props_strip.add_theme_constant_override("separation", 8)
	_keepsake_props_strip.visible = false
	card_top_row.add_child(_keepsake_props_strip)

	var text_echo_col := VBoxContainer.new()
	text_echo_col.name = "FinaleTextColumn"
	text_echo_col.alignment = BoxContainer.ALIGNMENT_CENTER
	text_echo_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_echo_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_echo_col.add_theme_constant_override("separation", 4)
	card_top_row.add_child(text_echo_col)

	_lived_tray = VBoxContainer.new()
	_lived_tray.name = "LivedMomentsEcho"
	_lived_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lived_tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lived_tray.add_theme_constant_override("separation", 4)
	_lived_tray.visible = false
	text_echo_col.add_child(_lived_tray)

	_caption_panel = PanelContainer.new()
	_caption_panel.name = "FinaleCaptionPanel"
	_caption_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption_panel.visible = false
	var flat_cap := StyleBoxEmpty.new()
	_caption_panel.add_theme_stylebox_override("panel", flat_cap)
	text_echo_col.add_child(_caption_panel)

	_caption_label = Label.new()
	_caption_label.name = "FinaleCaptionLabel"
	_caption_label.text = _strings["finale_caption_closing"]
	_caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption_label.add_theme_color_override("font_color", COLOR_INK_PRIMARY)
	_caption_panel.add_child(_caption_label)

	_exits_shell = VBoxContainer.new()
	_exits_shell.name = "EqualDignityExitsShell"
	_exits_shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_exits_shell.add_theme_constant_override("separation", 10)
	_exits_shell.visible = false
	card_vbox.add_child(_exits_shell)

	_phrase_panel = _build_phrase_tray()
	_phrase_panel.visible = false
	_exits_shell.add_child(_phrase_panel)

	var exits_center := CenterContainer.new()
	exits_center.name = "ExitsCenter"
	exits_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_exits_shell.add_child(exits_center)

	_exits_row = HBoxContainer.new()
	_exits_row.name = "TwoEqualExits"
	_exits_row.add_theme_constant_override("separation", 20)
	exits_center.add_child(_exits_row)

	_stay_button = Button.new()
	_stay_button.name = "StayHereButton"
	_stay_button.text = _strings["finale_exit_stay"]
	_stay_button.focus_mode = Control.FOCUS_ALL
	_stay_button.custom_minimum_size = Vector2(192.0, 44.0)
	_stay_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_equal_exit_pill(_stay_button)
	_stay_button.pressed.connect(_on_stay_here_pressed)
	_exits_row.add_child(_stay_button)

	_take_button = Button.new()
	_take_button.name = "TakePhraseButton"
	_take_button.text = _strings["finale_exit_take"]
	_take_button.focus_mode = Control.FOCUS_ALL
	_take_button.custom_minimum_size = Vector2(192.0, 44.0)
	_take_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_equal_exit_pill(_take_button)
	_take_button.pressed.connect(_on_take_phrase_pressed)
	_exits_row.add_child(_take_button)

	_stay_button.focus_neighbor_right = _stay_button.get_path_to(_take_button)
	_take_button.focus_neighbor_left = _take_button.get_path_to(_stay_button)

	var sub_center := CenterContainer.new()
	sub_center.name = "JournalLinkCenter"
	sub_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_center.visible = false
	_exits_shell.add_child(sub_center)

	_journal_link_button = Button.new()
	_journal_link_button.name = "RevisitJournalButton"
	_journal_link_button.text = _strings["finale_open_journal"]
	_journal_link_button.flat = true
	_journal_link_button.focus_mode = Control.FOCUS_NONE
	_journal_link_button.visible = false
	_journal_link_button.pressed.connect(_on_journal_link_pressed)
	sub_center.add_child(_journal_link_button)

	_apply_theme_scale()


func _build_phrase_tray() -> PanelContainer:
	var tray := PanelContainer.new()
	tray.name = "TakePhraseTray"
	tray.custom_minimum_size = Vector2(560.0, 0.0)
	tray.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_EXIT_PAPER
	sb.border_color = COLOR_EXIT_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 22.0
	sb.content_margin_right = 22.0
	sb.content_margin_top = 18.0
	sb.content_margin_bottom = 18.0
	tray.add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.name = "PhraseTrayContent"
	vbox.add_theme_constant_override("separation", 12)
	tray.add_child(vbox)

	_phrase_pills_flow = HFlowContainer.new()
	_phrase_pills_flow.name = "ShortPhrasePills"
	_phrase_pills_flow.add_theme_constant_override("h_separation", 8)
	_phrase_pills_flow.add_theme_constant_override("v_separation", 8)
	vbox.add_child(_phrase_pills_flow)

	var input_row := HBoxContainer.new()
	input_row.name = "PhraseInputRow"
	input_row.add_theme_constant_override("separation", 10)
	vbox.add_child(input_row)

	_phrase_input = LineEdit.new()
	_phrase_input.name = "PhraseLineEdit"
	_phrase_input.max_length = MAX_PHRASE_CHARS
	_phrase_input.placeholder_text = _strings["finale_phrase_placeholder"]
	_phrase_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_phrase_input.focus_mode = Control.FOCUS_ALL
	_phrase_input.add_theme_color_override("font_color", COLOR_INK_PRIMARY)
	_phrase_input.add_theme_color_override("font_placeholder_color", COLOR_INK_SECONDARY)
	var input_sb := StyleBoxFlat.new()
	input_sb.bg_color = Color(0.99, 0.98, 0.95, 1.0)
	input_sb.border_color = COLOR_EXIT_BORDER
	input_sb.set_border_width_all(1)
	input_sb.set_corner_radius_all(6)
	input_sb.set_content_margin_all(10.0)
	var input_focus := input_sb.duplicate() as StyleBoxFlat
	input_focus.set_border_width_all(2)
	input_focus.border_color = COLOR_BRASS_FOCUS
	_phrase_input.add_theme_stylebox_override("normal", input_sb)
	_phrase_input.add_theme_stylebox_override("focus", input_focus)
	_phrase_input.text_changed.connect(_on_phrase_input_changed)
	_phrase_input.text_submitted.connect(_on_phrase_input_submitted)
	input_row.add_child(_phrase_input)

	_copy_button = Button.new()
	_copy_button.name = "CopyPhraseButton"
	_copy_button.text = _strings["finale_copy_confirm"]
	_copy_button.focus_mode = Control.FOCUS_ALL
	_copy_button.custom_minimum_size = Vector2(116.0, 44.0)
	_style_equal_exit_pill(_copy_button)
	_copy_button.pressed.connect(_on_copy_button_pressed)
	input_row.add_child(_copy_button)

	_save_card_button = Button.new()
	_save_card_button.name = "SaveCardButton"
	_save_card_button.text = _strings["finale_save_card"]
	_save_card_button.focus_mode = Control.FOCUS_ALL
	_save_card_button.custom_minimum_size = Vector2(104.0, 44.0)
	_style_equal_exit_pill(_save_card_button)
	_save_card_button.pressed.connect(_on_save_card_button_pressed)
	input_row.add_child(_save_card_button)

	_cancel_phrase_button = Button.new()
	_cancel_phrase_button.name = "ClosePhraseTrayButton"
	_cancel_phrase_button.text = _strings["finale_back_to_exits"]
	_cancel_phrase_button.focus_mode = Control.FOCUS_ALL
	_cancel_phrase_button.custom_minimum_size = Vector2(76.0, 44.0)
	_style_equal_exit_pill(_cancel_phrase_button)
	_cancel_phrase_button.pressed.connect(_on_close_phrase_tray_pressed)
	input_row.add_child(_cancel_phrase_button)

	_copied_label = Label.new()
	_copied_label.name = "CopiedConfirmation"
	_copied_label.text = _strings["finale_copied_notice"]
	_copied_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_copied_label.add_theme_color_override("font_color", Color(0.42, 0.29, 0.12, 1.0))
	_copied_label.visible = false
	vbox.add_child(_copied_label)

	return tray


func _rebuild_lived_moments() -> void:
	if _keepsake_vignettes_strip != null:
		for child: Node in _keepsake_vignettes_strip.get_children():
			_keepsake_vignettes_strip.remove_child(child)
			child.queue_free()
		for pillar: NarrativeTypes.EmotionalPillar in _lived_pillars:
			var vtex: Texture2D = _load_vignette_texture(pillar)
			if vtex == null:
				continue
			var vframe := PanelContainer.new()
			vframe.name = "FinaleVignette_%d" % (int(pillar) + 1)
			vframe.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var vsb := StyleBoxFlat.new()
			vsb.bg_color = Color(0.961, 0.941, 0.898, 0.92)
			vsb.border_color = COLOR_EXIT_BORDER
			vsb.set_border_width_all(1)
			vsb.set_corner_radius_all(8)
			vsb.set_content_margin_all(4.0)
			vframe.add_theme_stylebox_override("panel", vsb)
			var vrect := TextureRect.new()
			vrect.name = "FinaleVignetteTexture"
			vrect.texture = vtex
			vrect.custom_minimum_size = Vector2(82.0, 52.0)
			vrect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			vrect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			vrect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vframe.add_child(vrect)
			_keepsake_vignettes_strip.add_child(vframe)

	if _keepsake_props_strip != null:
		for child: Node in _keepsake_props_strip.get_children():
			_keepsake_props_strip.remove_child(child)
			child.queue_free()
		var prop_limit: int = mini(_lived_prop_ids.size(), 3)
		for i: int in range(prop_limit):
			var pid: StringName = _lived_prop_ids[i]
			var ptex: Texture2D = _load_prop_texture(pid)
			if ptex == null:
				continue
			var tile := PanelContainer.new()
			tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var tsb := StyleBoxFlat.new()
			tsb.bg_color = Color(0.985, 0.968, 0.933, 0.90)
			tsb.border_color = COLOR_EXIT_BORDER
			tsb.set_border_width_all(1)
			tsb.set_corner_radius_all(8)
			tsb.set_content_margin_all(4.0)
			tile.add_theme_stylebox_override("panel", tsb)
			var sprite := TextureRect.new()
			sprite.texture = ptex
			sprite.custom_minimum_size = Vector2(44.0, 44.0)
			sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile.add_child(sprite)
			_keepsake_props_strip.add_child(tile)

	if _lived_tray == null:
		return
	for child: Node in _lived_tray.get_children():
		_lived_tray.remove_child(child)
		child.queue_free()
	var display_lines: Array[String] = _lived_moments.duplicate()
	if display_lines.is_empty():
		display_lines.append(_strings["finale_morning_cup_fallback"])
	var shown_count: int = mini(display_lines.size(), 2)
	for i: int in range(shown_count):
		var lbl := Label.new()
		lbl.text = display_lines[i]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_color_override("font_color", COLOR_INK_SECONDARY)
		lbl.add_theme_font_size_override("font_size", int(round(16.0 * _font_scale)))
		_lived_tray.add_child(lbl)


func _rebuild_phrase_pills() -> void:
	if _phrase_pills_flow == null:
		return
	for child: Node in _phrase_pills_flow.get_children():
		_phrase_pills_flow.remove_child(child)
		child.queue_free()
	var filtered: Array[String] = _sanitize_phrase_options(_phrase_options)
	_phrase_options = filtered
	for phrase: String in _phrase_options:
		var pill := Button.new()
		pill.text = phrase
		pill.focus_mode = Control.FOCUS_ALL
		pill.toggle_mode = true
		pill.button_pressed = (phrase == _selected_phrase)
		pill.add_theme_font_size_override("font_size", int(round(16.0 * _font_scale)))
		_style_phrase_pill(pill)
		pill.pressed.connect(_on_phrase_pill_pressed.bind(phrase))
		_phrase_pills_flow.add_child(pill)


func _highlight_selected_phrase_pill() -> void:
	if _phrase_pills_flow == null:
		return
	for child: Node in _phrase_pills_flow.get_children():
		if child is Button:
			var btn: Button = child as Button
			btn.button_pressed = (btn.text == _selected_phrase)


func _sanitize_phrase_options(raw_options: Array[String]) -> Array[String]:
	var source: Array[String] = raw_options if not raw_options.is_empty() else DEFAULT_SHORT_PHRASES
	var out: Array[String] = []
	for item: String in source:
		var clean: String = _sanitize_single_phrase(item)
		if clean.is_empty():
			continue
		if _family_boundary_locked and _contains_forbidden_family_text(clean):
			continue
		if not out.has(clean):
			out.append(clean)
	if out.is_empty():
		out.append("明天见。")
	return out


func _sanitize_single_phrase(raw: String) -> String:
	var cleaned: String = raw.replace("\n", " ").replace("\r", " ").strip_edges()
	if cleaned.length() > MAX_PHRASE_CHARS:
		cleaned = cleaned.substr(0, MAX_PHRASE_CHARS)
	return cleaned


func _contains_forbidden_family_text(text_val: String) -> bool:
	for term: String in FORBIDDEN_FAMILY_TERMS:
		if text_val.find(term) >= 0:
			return true
	return false


func _set_plate_pair(from_path: String, to_path: String, blend: float) -> void:
	var tex_from: Texture2D = _textures.get(from_path, null)
	var tex_to: Texture2D = _textures.get(to_path, null)
	var has_plates: bool = (tex_from != null) or (tex_to != null)
	if _painter_canvas != null:
		_painter_canvas.has_plate_textures = has_plates
	if _plate_from != null:
		_plate_from.texture = tex_from
		_plate_from.visible = tex_from != null
		_plate_from.modulate = Color(1.0, 1.0, 1.0, 1.0)
	if _plate_to != null:
		_plate_to.texture = tex_to
		_plate_to.visible = tex_to != null
		_plate_to.modulate = Color(1.0, 1.0, 1.0, clampf(blend, 0.0, 1.0))


func _preload_optional_plates() -> void:
	for p: String in ALL_MONTAGE_PLATES:
		if _textures.has(p) and _textures[p] != null:
			continue
		var tex: Texture2D = KeepsakeCardExporter.load_texture_safe(p)
		if tex != null:
			_textures[p] = tex


func _load_prop_texture(prop_id: StringName) -> Texture2D:
	var path: String = KeepsakeCardExporter.resolve_prop_texture_path(prop_id)
	if _prop_textures.has(path):
		return _prop_textures[path]
	var tex: Texture2D = KeepsakeCardExporter.load_texture_safe(path)
	if tex != null:
		_prop_textures[path] = tex
	return tex


func _load_vignette_texture(pillar: NarrativeTypes.EmotionalPillar) -> Texture2D:
	var path: String = KeepsakeCardExporter.resolve_keepsake_vignette_path(pillar)
	if _vignette_textures.has(path):
		return _vignette_textures[path]
	var tex: Texture2D = KeepsakeCardExporter.load_texture_safe(path)
	if tex != null:
		_vignette_textures[path] = tex
	return tex


func _default_prop_for_pillar(pillar: NarrativeTypes.EmotionalPillar) -> StringName:
	match pillar:
		NarrativeTypes.EmotionalPillar.SELF_LOVE:
			return &"prop_steaming_bowl"
		NarrativeTypes.EmotionalPillar.UNDERSTAND_LOVE, NarrativeTypes.EmotionalPillar.BEING_LOVED:
			return &"prop_porridge_bag"
		NarrativeTypes.EmotionalPillar.LOVE_OTHERS:
			return &"prop_envelope_stamp"
	return &"prop_hot_mug"


func _update_match_cut_prop_overlay(_beat_idx: int, _beat_progress: float, _total_t: float) -> void:
	# Disabled translucent center cup/bowl ghost overlay so scene plates remain pure and unobstructed.
	if _prop_accent_from != null:
		_prop_accent_from.visible = false
	if _prop_accent_to != null:
		_prop_accent_to.visible = false


func _smooth_ease(x: float) -> float:
	var c: float = clampf(x, 0.0, 1.0)
	return 0.5 - 0.5 * cos(c * PI)


func _apply_subtle_plate_motion(beat_progress: float) -> void:
	if _plate_from == null or _plate_to == null:
		return
	var z: float = 1.0 if _reduced_motion else lerpf(1.0, 1.03, clampf(beat_progress, 0.0, 1.0))
	_plate_from.pivot_offset = _plate_from.size * 0.5
	_plate_to.pivot_offset = _plate_to.size * 0.5
	_plate_from.scale = Vector2(z, z)
	_plate_to.scale = Vector2(z, z)


func _load_font() -> void:
	if ResourceLoader.exists(FONT_PATH):
		var res: Resource = load(FONT_PATH)
		if res is Font:
			_font = res


func _build_theme() -> void:
	_theme_cache = Theme.new()
	if _font != null:
		_theme_cache.default_font = _font
	theme = _theme_cache


func _apply_theme_scale() -> void:
	if _theme_cache == null:
		return
	var pill_px: int = int(round(22.0 * _font_scale))
	var caption_px: int = int(round(24.0 * _font_scale))
	var sub_px: int = int(round(16.0 * _font_scale))
	_theme_cache.default_font_size = int(round(18.0 * _font_scale))
	if _caption_label != null:
		_caption_label.add_theme_font_size_override("font_size", caption_px)
	if _stay_button != null:
		_stay_button.add_theme_font_size_override("font_size", pill_px)
	if _take_button != null:
		_take_button.add_theme_font_size_override("font_size", pill_px)
	if _journal_link_button != null:
		_journal_link_button.add_theme_font_size_override("font_size", sub_px)
	if _phrase_input != null:
		_phrase_input.add_theme_font_size_override("font_size", int(round(18.0 * _font_scale)))
	if _copy_button != null:
		_copy_button.add_theme_font_size_override("font_size", int(round(17.0 * _font_scale)))
	if _save_card_button != null:
		_save_card_button.add_theme_font_size_override("font_size", int(round(17.0 * _font_scale)))
	if _cancel_phrase_button != null:
		_cancel_phrase_button.add_theme_font_size_override("font_size", int(round(17.0 * _font_scale)))


func _refresh_static_labels() -> void:
	if _stay_button != null:
		_stay_button.text = _strings["finale_exit_stay"]
	if _take_button != null:
		_take_button.text = _strings["finale_exit_take"]
	if _copy_button != null:
		_copy_button.text = _strings["finale_copy_confirm"]
	if _save_card_button != null:
		_save_card_button.text = _strings["finale_save_card"]
	if _cancel_phrase_button != null:
		_cancel_phrase_button.text = _strings["finale_back_to_exits"]
	if _copied_label != null:
		_copied_label.text = _strings["finale_copied_notice"]
	if _journal_link_button != null:
		_journal_link_button.text = _strings["finale_open_journal"]
	if _phrase_input != null:
		_phrase_input.placeholder_text = _strings["finale_phrase_placeholder"]


func _update_caption_visibility() -> void:
	if _caption_panel != null and not _captions_enabled:
		_caption_panel.visible = false


func _show_copied_confirmation() -> void:
	_show_notice_confirmation(_strings["finale_copied_notice"])


func _show_notice_confirmation(notice_text: String) -> void:
	if _copied_label == null:
		return
	if _notice_tween != null and _notice_tween.is_valid():
		_notice_tween.kill()
	_copied_label.text = notice_text
	_copied_label.visible = true
	_copied_label.modulate.a = 1.0
	if _reduced_motion or not is_inside_tree():
		return
	_notice_tween = create_tween()
	_notice_tween.tween_interval(1.8)
	_notice_tween.tween_property(_copied_label, "modulate:a", 0.0, 0.35)
	_notice_tween.tween_callback(_hide_copied_label)


func _hide_copied_label() -> void:
	if _copied_label != null:
		_copied_label.visible = false


func _on_stay_here_pressed() -> void:
	_phrase_panel.visible = false
	dismiss_montage()
	stay_here_requested.emit()
	exit_chosen.emit(EXIT_STAY_HERE, "")


func _on_take_phrase_pressed() -> void:
	_phrase_panel.visible = not _phrase_panel.visible
	_sync_phrase_tray_clearance()
	if _phrase_panel.visible and is_inside_tree():
		_phrase_input.text = _selected_phrase
		_highlight_selected_phrase_pill()
		_copy_button.grab_focus()


func _on_close_phrase_tray_pressed() -> void:
	_phrase_panel.visible = false
	_sync_phrase_tray_clearance()
	if is_inside_tree() and _take_button != null:
		_take_button.grab_focus()


func _sync_phrase_tray_clearance() -> void:
	var tray_open: bool = _phrase_panel != null and _phrase_panel.visible
	if _keepsake_vignettes_strip != null:
		_keepsake_vignettes_strip.visible = (not tray_open) and _completed and (_keepsake_vignettes_strip.get_child_count() > 0)
	if _keepsake_props_strip != null:
		_keepsake_props_strip.visible = (not tray_open) and _completed and (_keepsake_props_strip.get_child_count() > 0)
	if _lived_tray != null:
		_lived_tray.visible = (not tray_open) and _completed and (_lived_tray.get_child_count() > 0)
	_sync_journal_card_visibility()


func _sync_journal_card_visibility() -> void:
	if _journal_card == null:
		return
	var any_visible: bool = (
		(_keepsake_vignettes_strip != null and _keepsake_vignettes_strip.visible)
		or (_keepsake_props_strip != null and _keepsake_props_strip.visible)
		or (_lived_tray != null and _lived_tray.visible)
		or (_caption_panel != null and _caption_panel.visible)
		or (_exits_shell != null and _exits_shell.visible)
	)
	_journal_card.visible = any_visible


func _on_phrase_pill_pressed(phrase: String) -> void:
	select_phrase(phrase)


func _on_phrase_input_changed(new_text: String) -> void:
	var clean: String = _sanitize_single_phrase(new_text)
	if not clean.is_empty():
		_selected_phrase = clean
		_highlight_selected_phrase_pill()


func _on_phrase_input_submitted(_submitted_text: String) -> void:
	copy_selected_phrase()


func _on_copy_button_pressed() -> void:
	copy_selected_phrase()


func _on_save_card_button_pressed() -> void:
	save_phrase_card()


func _on_journal_link_pressed() -> void:
	journal_requested.emit()


func _kill_tweens() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null
	if _notice_tween != null and _notice_tween.is_valid():
		_notice_tween.kill()
	_notice_tween = null


func _make_journal_card_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_JOURNAL_CARD_BG
	sb.border_color = COLOR_JOURNAL_CARD_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 22.0
	sb.content_margin_right = 22.0
	sb.content_margin_top = 14.0
	sb.content_margin_bottom = 14.0
	sb.shadow_color = Color(0.160, 0.118, 0.078, 0.18)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0.0, 3.0)
	return sb


func _make_caption_scrim_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_CAPTION_SCRIM
	sb.border_color = COLOR_JOURNAL_CARD_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	return sb


func _style_equal_exit_pill(btn: Button) -> void:
	btn.add_theme_color_override("font_color", COLOR_INK_PRIMARY)
	btn.add_theme_color_override("font_hover_color", COLOR_INK_PRIMARY)
	btn.add_theme_color_override("font_focus_color", COLOR_INK_PRIMARY)
	btn.add_theme_color_override("font_pressed_color", COLOR_INK_PRIMARY)

	var normal := StyleBoxFlat.new()
	normal.bg_color = COLOR_EXIT_PAPER
	normal.border_color = COLOR_EXIT_BORDER
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(24)
	normal.content_margin_left = 20.0
	normal.content_margin_right = 20.0
	normal.content_margin_top = 10.0
	normal.content_margin_bottom = 10.0

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = COLOR_EXIT_PAPER_HOVER
	hover.border_color = COLOR_BRASS_FOCUS

	var focus_sb := hover.duplicate() as StyleBoxFlat
	focus_sb.set_border_width_all(2)
	focus_sb.border_color = COLOR_BRASS_FOCUS

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", focus_sb)


func _style_phrase_pill(btn: Button) -> void:
	btn.add_theme_color_override("font_color", COLOR_INK_SECONDARY)
	btn.add_theme_color_override("font_hover_color", COLOR_INK_PRIMARY)
	btn.add_theme_color_override("font_focus_color", COLOR_INK_PRIMARY)
	btn.add_theme_color_override("font_pressed_color", COLOR_INK_PRIMARY)

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.922, 0.892, 0.835, 1.0)
	normal.border_color = COLOR_EXIT_BORDER
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(14)
	normal.content_margin_left = 12.0
	normal.content_margin_right = 12.0
	normal.content_margin_top = 6.0
	normal.content_margin_bottom = 6.0

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.976, 0.933, 0.839, 1.0)
	pressed.border_color = COLOR_BRASS_FOCUS
	pressed.set_border_width_all(2)

	var focus_sb := pressed.duplicate() as StyleBoxFlat
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", pressed)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", focus_sb)


class _MatchCutCanvas:
	extends Control

	var beat_index: int = 0
	var beat_progress: float = 0.0
	var total_elapsed: float = 0.0
	var reduced_motion: bool = false
	var has_plate_textures: bool = false

	func _draw() -> void:
		var rect: Rect2 = Rect2(Vector2.ZERO, size)
		if rect.size.x <= 1.0 or rect.size.y <= 1.0:
			return
		var p: float = clampf(beat_progress, 0.0, 1.0)
		if not has_plate_textures:
			_draw_atmospheric_backdrop(rect, p)
		else:
			_draw_subtle_light_wash(rect, p)

	func _draw_atmospheric_backdrop(rect: Rect2, p: float) -> void:
		var cx: float = rect.size.x * 0.5
		var cy: float = rect.size.y * 0.5
		if beat_index == 0:
			# Cold cup -> Hot tea: slate-blue twilight warming into amber lamp + gentle steam.
			var bg: Color = Color(0.149, 0.204, 0.271, 1.0).lerp(Color(0.278, 0.220, 0.169, 1.0), p)
			draw_rect(rect, bg, true)
			var halo_r: float = rect.size.y * (0.24 + 0.16 * p)
			draw_circle(Vector2(cx, cy * 0.96), halo_r, Color(0.949, 0.745, 0.447, 0.14 + 0.18 * p))
			# Ceramic cup silhouette warming from cool glaze to amber rim.
			var cup_col: Color = Color(0.55, 0.62, 0.68, 0.92).lerp(Color(0.87, 0.78, 0.66, 0.96), p)
			var cup_rect: Rect2 = Rect2(cx - 44.0, cy - 12.0, 88.0, 74.0)
			draw_rect(cup_rect, cup_col, true)
			draw_arc(Vector2(cx + 44.0, cy + 24.0), 18.0, -PI * 0.45, PI * 0.45, 16, cup_col, 6.0, true)
			# Rising soft white tea steam wisps as tea warms.
			if p > 0.22:
				var steam_a: float = clampf((p - 0.22) * 0.65, 0.0, 0.48)
				var sway: float = 0.0 if reduced_motion else sin(total_elapsed * 1.4) * 6.0
				for s: int in range(3):
					var sx: float = cx - 20.0 + float(s) * 20.0
					var base_y: float = cy - 22.0 - float(s % 2) * 10.0
					var pts: PackedVector2Array = PackedVector2Array([
						Vector2(sx, base_y),
						Vector2(sx + sway * 0.6, base_y - 34.0),
						Vector2(sx - sway * 0.4, base_y - 70.0),
					])
					draw_polyline(pts, Color(0.99, 0.95, 0.87, steam_a), 3.0, true)
		elif beat_index == 1:
			# Rain glass -> Open morning window: rain streaks clearing to golden morning sun.
			var bg: Color = Color(0.188, 0.286, 0.329, 1.0).lerp(Color(0.682, 0.784, 0.831, 1.0), p)
			draw_rect(rect, bg, true)
			var frame_rect: Rect2 = Rect2(cx - rect.size.x * 0.28, rect.size.y * 0.14, rect.size.x * 0.56, rect.size.y * 0.58)
			draw_rect(frame_rect, Color(0.84, 0.82, 0.77, 0.24 + 0.20 * p), false, 3.0)
			# Fading rain streaks.
			var rain_alpha: float = clampf((1.0 - p) * 0.45, 0.0, 0.45)
			if rain_alpha > 0.02:
				for i: int in range(14):
					var rx: float = frame_rect.position.x + float(i + 1) * (frame_rect.size.x / 15.0)
					var ry: float = frame_rect.position.y + fmod(float(i) * 47.0 + (0.0 if reduced_motion else total_elapsed * 28.0), frame_rect.size.y - 40.0)
					draw_line(Vector2(rx, ry), Vector2(rx - 4.0, ry + 34.0), Color(0.82, 0.90, 0.94, rain_alpha), 2.0, true)
			# Opening morning sunbeam wash.
			if p > 0.25:
				var beam_a: float = clampf((p - 0.25) * 0.42, 0.0, 0.34)
				var beam: PackedVector2Array = PackedVector2Array([
					Vector2(frame_rect.position.x, frame_rect.position.y),
					Vector2(frame_rect.end.x, frame_rect.position.y),
					Vector2(rect.size.x * 0.88, rect.size.y),
					Vector2(rect.size.x * 0.24, rect.size.y),
				])
				draw_colored_polygon(beam, Color(1.0, 0.941, 0.788, beam_a))
		else:
			# Saved warm portion on the sunlit morning table.
			var bg: Color = Color(0.761, 0.678, 0.565, 1.0).lerp(Color(0.894, 0.847, 0.780, 1.0), p)
			draw_rect(rect, bg, true)
			var sun_r: float = rect.size.y * (0.38 + 0.08 * p)
			draw_circle(Vector2(cx * 0.88, cy * 0.76), sun_r, Color(1.0, 0.941, 0.788, 0.34))
			# Warm wooden table plane + saved ceramic bowl.
			var table_y: float = rect.size.y * 0.62
			draw_rect(Rect2(0.0, table_y, rect.size.x, rect.size.y - table_y), Color(0.678, 0.533, 0.388, 0.92), true)
			draw_circle(Vector2(cx, table_y + 12.0), 46.0, Color(0.957, 0.929, 0.875, 0.95))
			# Quiet warm companion ember beside the keepsake bowl.
			draw_circle(Vector2(cx + 88.0, table_y + 20.0), 6.0, Color(0.847, 0.447, 0.310, 0.78))

	func _draw_subtle_light_wash(rect: Rect2, p: float) -> void:
		if beat_index == 0:
			draw_rect(rect, Color(0.949, 0.745, 0.447, 0.08 * p), true)
		elif beat_index == 1:
			draw_rect(rect, Color(1.0, 0.941, 0.788, 0.10 * p), true)
		else:
			draw_rect(rect, Color(0.976, 0.851, 0.627, 0.09), true)
