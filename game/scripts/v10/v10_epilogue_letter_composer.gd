class_name V10EpilogueLetterComposer
extends Control

## Autonomous Act IV "Letter to Tomorrow" (《给明天的便签》) keepsake composer.
## Lets players customize their personal keepsake note:
##   1) Warm cotton-paper tone (linen_cream / sunlit_rice / tea_dyed)
##   2) 1–3 lived watercolor prop stickers (loaded from real transparent RGBA PNGs)
##   3) Short personal closing phrase (<= 20 chars, chosen or typed, zero forced wording)
##   4) 3D Wax-Seal stamp ritual trigger via `seal_requested(payload)`
##   5) Clean unwatermarked 1080x1350 PNG export (atomic .tmp.png -> rename_absolute,
##      zero game title, zero logo, zero watermark, zero scores or personality labels).

signal close_requested()
signal composer_changed(payload: Dictionary)
signal seal_requested(payload: Dictionary)
signal wax_seal_workbench_requested(inscription_phrase: String, payload: Dictionary)
signal card_exported(output_path: String, payload: Dictionary)
signal phrase_copied(clean_phrase: String)

const FONT_PATH: String = "res://assets/fonts/lxgw_wenkai.ttf"
const ALBUM_DIR: String = "res://data/v10/album/"
const DIARY_DIR: String = "res://data/v10/diary/"
const DEFAULT_EXPORT_PATH: String = "user://keepsake_note.png"
const MAX_PHRASE_CHARS: int = 20
const MAX_PHRASE_PILLS: int = 8
const MIN_SELECTED_PROPS: int = 1
const MAX_SELECTED_PROPS: int = 3

const TONE_LINEN_CREAM: StringName = &"linen_cream"
const TONE_SUNLIT_RICE: StringName = &"sunlit_rice"
const TONE_TEA_DYED: StringName = &"tea_dyed"

const TONE_ORDER: Array[StringName] = [
	TONE_LINEN_CREAM,
	TONE_SUNLIT_RICE,
	TONE_TEA_DYED,
]

const FALLBACK_LIVED_PROPS: Array[StringName] = [
	&"prop_hot_mug",
	&"prop_steaming_bowl",
	&"prop_calendar_note",
	&"prop_porridge_bag",
	&"prop_tangerine_peeled",
	&"prop_sunset_photo",
]

const DEFAULT_PHRASE_OPTIONS: Array[String] = [
	"明天见。",
	"今晚先睡，明早喝杯温水。",
	"我收到了。",
	"风小了，谢谢。",
	"先吃口热的。",
	"我还在。",
]

const FORBIDDEN_FAMILY_TERMS: PackedStringArray = [
	"父母", "回家", "和解", "原谅", "家里",
]

## Palette — warm cotton-paper stationery + deep warm ink (WCAG AAA >= 10:1).
const COLOR_BACKDROP: Color = Color(0.110, 0.133, 0.165, 0.72)
const COLOR_SHELL_BG: Color = Color(0.957, 0.937, 0.894, 0.98)
const COLOR_SHELL_BORDER: Color = Color(0.824, 0.776, 0.690, 1.0)
const COLOR_CARD_BG: Color = Color(0.925, 0.896, 0.838, 1.0)
const COLOR_INK_PRIMARY: Color = Color(0.169, 0.145, 0.125, 1.0)
const COLOR_INK_SECONDARY: Color = Color(0.353, 0.314, 0.278, 1.0)
const COLOR_BRASS_TEXT: Color = Color(0.490, 0.322, 0.133, 1.0)
const COLOR_BRASS_FOCUS: Color = Color(0.722, 0.514, 0.275, 1.0)
const COLOR_WAX_RED: Color = Color(0.678, 0.251, 0.204, 1.0)
const COLOR_WAX_RED_HOVER: Color = Color(0.753, 0.298, 0.243, 1.0)
const COLOR_TEXT_ON_WAX: Color = Color(0.980, 0.957, 0.914, 1.0)

var _ui_built: bool = false
var _font: Font = null
var _theme_cache: Theme = null
var _font_scale: float = 1.0
var _reduced_motion: bool = false
var _family_boundary_locked: bool = false
var _is_open: bool = false

var _paper_tone: StringName = TONE_LINEN_CREAM
var _available_props: Array[StringName] = []
var _selected_props: Array[StringName] = []
var _phrase_options: Array[String] = []
var _closing_phrase: String = "明天见。"
var _scene_id: StringName = &"scene_05_morning_open_window"
var _sealed: bool = false
var _last_export_path: String = ""
var _loaded_quote_sources_count: int = 0
var _unlocked_quotes_cache: Array[String] = []
var _bound_workbench: Node = null

var _prop_texture_cache: Dictionary[String, Texture2D] = {}
var _tone_buttons: Dictionary[StringName, Button] = {}
var _prop_buttons: Dictionary[StringName, Button] = {}

var _backdrop: ColorRect = null
var _shell_panel: PanelContainer = null
var _title_label: Label = null
var _close_button: Button = null
var _preview_card: PanelContainer = null
var _preview_props_row: HBoxContainer = null
var _preview_phrase_label: Label = null
var _preview_seal_badge: _WaxSealBadge = null
var _prop_picker_flow: HFlowContainer = null
var _prop_count_label: Label = null
var _phrase_pills_flow: HFlowContainer = null
var _phrase_input: LineEdit = null
var _seal_button: Button = null
var _export_button: Button = null
var _copy_button: Button = null
var _status_label: Label = null

var _open_tween: Tween = null
var _status_tween: Tween = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ensure_built()
	visible = false
	_is_open = false


func _exit_tree() -> void:
	prepare_shutdown()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open or not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_composer()


func apply_settings(snapshot: Dictionary) -> void:
	if snapshot.has("font_scale"):
		_font_scale = clampf(float(snapshot["font_scale"]), 1.0, 1.35)
	if snapshot.has("reduced_motion"):
		_reduced_motion = bool(snapshot["reduced_motion"])
	if snapshot.has("family_boundary_locked") and bool(snapshot["family_boundary_locked"]):
		_family_boundary_locked = true
	if _ui_built:
		_apply_theme_scale()
		_rebuild_phrase_pills()


func set_family_boundary_locked(locked: bool) -> void:
	if locked:
		_family_boundary_locked = true
		if _ui_built:
			_rebuild_phrase_pills()


func open_composer(
	ledger: WarmthLedgerState = null,
	initial_phrase: String = "",
	phrase_options: Array[String] = []
) -> void:
	_ensure_built()
	_populate_from_ledger(ledger, initial_phrase, phrase_options)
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
	if is_inside_tree() and _seal_button != null:
		_seal_button.grab_focus()


func close_composer() -> void:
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


func is_composer_open() -> bool:
	return _is_open


func select_paper_tone(tone_id: StringName) -> void:
	if not TONE_ORDER.has(tone_id):
		return
	_paper_tone = tone_id
	if _ui_built:
		_sync_tone_buttons()
		_refresh_preview()
	composer_changed.emit(compose_payload())


func toggle_prop_sticker(prop_id: StringName) -> bool:
	if prop_id == &"":
		return false
	var idx: int = _selected_props.find(prop_id)
	if idx >= 0:
		if _selected_props.size() <= MIN_SELECTED_PROPS:
			return true
		_selected_props.remove_at(idx)
	else:
		if _selected_props.size() >= MAX_SELECTED_PROPS:
			_selected_props.remove_at(0)
		_selected_props.append(prop_id)
	if _ui_built:
		_sync_prop_buttons()
		_refresh_preview()
	composer_changed.emit(compose_payload())
	return _selected_props.has(prop_id)


func set_selected_props(prop_ids: Array[StringName]) -> void:
	var next_list: Array[StringName] = []
	for pid: StringName in prop_ids:
		if pid != &"" and not next_list.has(pid):
			next_list.append(pid)
		if next_list.size() >= MAX_SELECTED_PROPS:
			break
	if next_list.is_empty():
		next_list.append(&"prop_hot_mug")
	_selected_props = next_list
	if _ui_built:
		_sync_prop_buttons()
		_refresh_preview()
	composer_changed.emit(compose_payload())


func get_selected_props() -> Array[StringName]:
	return _selected_props.duplicate()


func set_closing_phrase(raw_phrase: String) -> void:
	var clean: String = sanitize_phrase(raw_phrase)
	if clean.is_empty():
		return
	_closing_phrase = clean
	if _phrase_input != null and _phrase_input.text != clean:
		_phrase_input.text = clean
	if _ui_built:
		_highlight_phrase_pills()
		_refresh_preview()
	composer_changed.emit(compose_payload())


func get_closing_phrase() -> String:
	return _closing_phrase


func trigger_seal_ritual() -> Dictionary:
	var payload: Dictionary = compose_payload()
	if _bound_workbench != null and is_instance_valid(_bound_workbench):
		if _bound_workbench.has_method("open_workbench"):
			_bound_workbench.call("open_workbench", "heart_wax_seal_3d", true)
		if _bound_workbench.has_method("enter_wax_seal_ritual"):
			_bound_workbench.call("enter_wax_seal_ritual", _closing_phrase)
	else:
		_sealed = true
		if _ui_built:
			_refresh_preview()
			_show_status("火漆印已落下。")
		payload["sealed"] = true
	seal_requested.emit(payload)
	wax_seal_workbench_requested.emit(_closing_phrase, payload)
	return payload


## Optional direct decoupled binding to Keepsake3DWorkbench (zero circular class dependency).
func bind_wax_seal_workbench(workbench: Node) -> void:
	_unbind_wax_seal_workbench()
	_bound_workbench = workbench
	if _bound_workbench != null and is_instance_valid(_bound_workbench):
		if _bound_workbench.has_signal(&"wax_seal_stamped") and not _bound_workbench.is_connected(&"wax_seal_stamped", _on_workbench_wax_seal_stamped):
			_bound_workbench.connect(&"wax_seal_stamped", _on_workbench_wax_seal_stamped)


func _unbind_wax_seal_workbench() -> void:
	if _bound_workbench != null and is_instance_valid(_bound_workbench):
		if _bound_workbench.has_signal(&"wax_seal_stamped") and _bound_workbench.is_connected(&"wax_seal_stamped", _on_workbench_wax_seal_stamped):
			_bound_workbench.disconnect(&"wax_seal_stamped", _on_workbench_wax_seal_stamped)
	_bound_workbench = null


func _on_workbench_wax_seal_stamped() -> void:
	mark_sealed(true)
	if _ui_built:
		_show_status("火漆印已落下。")


## Loads unlocked quotes from res://data/v10/album/companion_*.json and
## res://data/v10/diary/diary_reflections_pack_*.json respecting family_boundary_locked.
func load_unlocked_quotes(
	ledger: WarmthLedgerState = null,
	extra_flags: Array[StringName] = []
) -> Array[String]:
	var active_tokens: Dictionary[String, bool] = {}
	if ledger != null:
		if ledger.profile != null:
			if ledger.profile.family_boundary_locked:
				_family_boundary_locked = true
			for f: StringName in ledger.profile.active_flags:
				active_tokens[String(f)] = true
		for ev: StringName in ledger.visited_events:
			active_tokens[String(ev)] = true
		for m: LedgerMoment in ledger.moments:
			if m == null:
				continue
			if m.bound_prop_id != &"":
				active_tokens[String(m.bound_prop_id)] = true
			if m.event_id != &"":
				active_tokens[String(m.event_id)] = true
			if m.moment_id != &"":
				active_tokens[String(m.moment_id)] = true
	for ef: StringName in extra_flags:
		active_tokens[String(ef)] = true

	var matched: Array[String] = []
	var fallback_pool: Array[String] = []
	_loaded_quote_sources_count = 0

	_scan_quote_directory(DIARY_DIR, "diary_reflections_pack_", active_tokens, matched, fallback_pool)
	_scan_quote_directory(ALBUM_DIR, "companion_", active_tokens, matched, fallback_pool)

	var combined: Array[String] = []
	for q: String in matched:
		if not combined.has(q):
			combined.append(q)
	if combined.size() < 4:
		for fb: String in fallback_pool:
			if not combined.has(fb):
				combined.append(fb)
			if combined.size() >= 6:
				break
	_unlocked_quotes_cache = combined.duplicate()
	return combined


func get_loaded_quote_sources_count() -> int:
	return _loaded_quote_sources_count


func _scan_quote_directory(
	dir_res: String,
	prefix: String,
	active_tokens: Dictionary[String, bool],
	matched_out: Array[String],
	fallback_out: Array[String]
) -> void:
	var global_dir: String = _globalize(dir_res)
	if not DirAccess.dir_exists_absolute(global_dir):
		return
	var da: DirAccess = DirAccess.open(global_dir)
	if da == null:
		return
	var files: PackedStringArray = da.get_files()
	files.sort()
	for fname: String in files:
		if not fname.begins_with(prefix) or not fname.ends_with(".json"):
			continue
		var fpath: String = global_dir.path_join(fname)
		var raw_text: String = FileAccess.get_file_as_string(fpath)
		if raw_text.is_empty():
			continue
		var parser := JSON.new()
		if parser.parse(raw_text) != OK or not (parser.data is Dictionary):
			continue
		var doc: Dictionary = parser.data as Dictionary
		if _family_boundary_locked and not bool(doc.get("family_boundary_safe", doc.get("boundary_safe", true))):
			continue
		_loaded_quote_sources_count += 1
		var entries_var: Variant = doc.get("entries", [])
		if not (entries_var is Array):
			continue
		for item_var: Variant in (entries_var as Array):
			if not (item_var is Dictionary):
				continue
			var entry: Dictionary = item_var as Dictionary
			var safe_flag: bool = bool(entry.get("family_boundary_safe", entry.get("boundary_safe", true)))
			if _family_boundary_locked and not safe_flag:
				continue
			var quote: String = _extract_short_quote(entry)
			if quote.is_empty():
				continue
			if _family_boundary_locked and _contains_forbidden_family_text(quote):
				continue
			var trigger: String = String(entry.get("unlock_flag", entry.get("unlock_trigger", "")))
			if not trigger.is_empty() and active_tokens.has(trigger):
				if not matched_out.has(quote):
					matched_out.append(quote)
			elif fallback_out.size() < 12 and not fallback_out.has(quote):
				fallback_out.append(quote)


func _extract_short_quote(entry: Dictionary) -> String:
	var candidates: Array[String] = [
		String(entry.get("subtitle", "")),
		String(entry.get("title", "")),
		String(entry.get("text", "")),
		String(entry.get("memory_text", "")),
	]
	for raw: String in candidates:
		var cleaned: String = raw.replace("\r", " ").replace("\n", " ").strip_edges()
		if cleaned.length() >= 3 and cleaned.length() <= MAX_PHRASE_CHARS:
			return cleaned
	return ""


func mark_sealed(sealed: bool = true) -> void:
	_sealed = sealed
	if _ui_built:
		_refresh_preview()


func is_sealed() -> bool:
	return _sealed


func compose_payload() -> Dictionary:
	var prop_strings: Array[String] = []
	for pid: StringName in _selected_props:
		prop_strings.append(String(pid))
	return {
		"paper_tone": String(_paper_tone),
		"prop_ids": prop_strings,
		"phrase": _closing_phrase,
		"scene_id": String(_scene_id),
		"sealed": _sealed,
	}


func copy_phrase_to_clipboard() -> String:
	var raw_source: String = _closing_phrase
	if _phrase_input != null and not _phrase_input.text.strip_edges().is_empty():
		raw_source = _phrase_input.text
	var clean: String = sanitize_phrase(raw_source)
	if clean.is_empty():
		return ""
	_closing_phrase = clean
	DisplayServer.clipboard_set(clean)
	_show_status("已复制这句短话。")
	phrase_copied.emit(clean)
	return clean


## Atomically exports a clean, unwatermarked 1080x1350 warm cotton-paper PNG card
## containing the chosen paper tone, 1-3 selected watercolor prop stickers, and
## ONLY the player's short closing phrase (<= 20 chars).
func export_card_png(output_path: String = DEFAULT_EXPORT_PATH) -> Dictionary:
	var raw_source: String = _closing_phrase
	if _phrase_input != null and not _phrase_input.text.strip_edges().is_empty():
		raw_source = _phrase_input.text
	var clean: String = sanitize_phrase(raw_source)
	if clean.is_empty():
		return {
			"ok": false,
			"error": ERR_INVALID_PARAMETER,
			"path": output_path,
			"width": 0,
			"height": 0,
			"phrase": "",
			"prop_count": 0,
			"ink_pixels": 0,
		}
	_closing_phrase = clean
	var target_path: String = output_path if not output_path.strip_edges().is_empty() else DEFAULT_EXPORT_PATH
	var render_bundle: Dictionary = _render_composed_image_with_metrics(clean)
	var img: Image = render_bundle["image"] as Image
	var ink_pixels: int = int(render_bundle["ink_pixels"])
	var prop_count: int = int(render_bundle["prop_count"])
	if img == null:
		return {
			"ok": false,
			"error": ERR_CANT_CREATE,
			"path": target_path,
			"width": 0,
			"height": 0,
			"phrase": clean,
			"prop_count": prop_count,
			"ink_pixels": ink_pixels,
		}

	var global_out: String = _globalize(target_path)
	var parent_dir: String = global_out.get_base_dir()
	if not parent_dir.is_empty():
		var mk_err: Error = DirAccess.make_dir_recursive_absolute(parent_dir)
		if mk_err != OK and mk_err != ERR_ALREADY_EXISTS:
			return {"ok": false, "error": mk_err, "path": target_path, "width": 0, "height": 0, "phrase": clean, "prop_count": prop_count, "ink_pixels": ink_pixels}

	var tmp_path: String = target_path + ".tmp.png"
	var global_tmp: String = _globalize(tmp_path)
	var save_err: Error = img.save_png(global_tmp)
	if save_err != OK:
		if FileAccess.file_exists(global_tmp):
			DirAccess.remove_absolute(global_tmp)
		return {"ok": false, "error": save_err, "path": target_path, "width": 0, "height": 0, "phrase": clean, "prop_count": prop_count, "ink_pixels": ink_pixels}

	var rename_err: Error = DirAccess.rename_absolute(global_tmp, global_out)
	if rename_err != OK:
		if FileAccess.file_exists(global_tmp):
			DirAccess.remove_absolute(global_tmp)
		return {"ok": false, "error": rename_err, "path": target_path, "width": 0, "height": 0, "phrase": clean, "prop_count": prop_count, "ink_pixels": ink_pixels}

	_last_export_path = target_path
	_show_status("便签图已保存。")
	var payload: Dictionary = compose_payload()
	card_exported.emit(target_path, payload)
	return {
		"ok": true,
		"error": OK,
		"path": target_path,
		"global_path": global_out,
		"width": img.get_width(),
		"height": img.get_height(),
		"phrase": clean,
		"prop_count": prop_count,
		"ink_pixels": ink_pixels,
	}


func render_composed_card_image() -> Image:
	var bundle: Dictionary = _render_composed_image_with_metrics(_closing_phrase)
	return bundle["image"] as Image


func last_export_path() -> String:
	return _last_export_path


static func sanitize_phrase(raw_phrase: String) -> String:
	var cleaned: String = raw_phrase.replace("\r", " ").replace("\n", " ").strip_edges()
	while cleaned.find("  ") >= 0:
		cleaned = cleaned.replace("  ", " ")
	if cleaned.length() > MAX_PHRASE_CHARS:
		cleaned = cleaned.substr(0, MAX_PHRASE_CHARS)
	return cleaned


func prepare_shutdown() -> void:
	_kill_open_tween()
	_kill_status_tween()
	_unbind_wax_seal_workbench()
	_prop_texture_cache.clear()
	_unlocked_quotes_cache.clear()
	_is_open = false
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _finish_close() -> void:
	visible = false
	modulate.a = 1.0
	close_requested.emit()


func _populate_from_ledger(
	ledger: WarmthLedgerState,
	initial_phrase: String,
	phrase_options: Array[String]
) -> void:
	_available_props.clear()
	_scene_id = &"scene_05_morning_open_window"
	if ledger != null:
		if ledger.profile != null and ledger.profile.family_boundary_locked:
			_family_boundary_locked = true
		for m: LedgerMoment in ledger.moments:
			if m == null:
				continue
			if m.bound_prop_id != &"" and not _available_props.has(m.bound_prop_id):
				_available_props.append(m.bound_prop_id)
			if m.stage_id != &"":
				_scene_id = m.stage_id

	for fallback_pid: StringName in FALLBACK_LIVED_PROPS:
		if _available_props.size() >= 6:
			break
		if not _available_props.has(fallback_pid):
			_available_props.append(fallback_pid)

	_selected_props.clear()
	for i: int in range(mini(_available_props.size(), 2)):
		_selected_props.append(_available_props[i])
	if _selected_props.is_empty():
		_selected_props.append(&"prop_hot_mug")

	var unlocked_quotes: Array[String] = load_unlocked_quotes(ledger)
	var merged_options: Array[String] = []
	for opt: String in phrase_options:
		merged_options.append(opt)
	for uq: String in unlocked_quotes:
		if not merged_options.has(uq):
			merged_options.append(uq)
	for def_opt: String in DEFAULT_PHRASE_OPTIONS:
		if not merged_options.has(def_opt):
			merged_options.append(def_opt)
	_phrase_options = _sanitize_phrase_options(merged_options)
	var clean_init: String = sanitize_phrase(initial_phrase)
	if not clean_init.is_empty() and (not _family_boundary_locked or not _contains_forbidden_family_text(clean_init)):
		_closing_phrase = clean_init
		if not _phrase_options.has(clean_init):
			_phrase_options.insert(0, clean_init)
	elif not _phrase_options.is_empty():
		_closing_phrase = _phrase_options[0]
	else:
		_closing_phrase = "明天见。"

	_sealed = false
	_rebuild_prop_picker()
	_rebuild_phrase_pills()
	_sync_tone_buttons()
	if _phrase_input != null:
		_phrase_input.text = _closing_phrase
	_refresh_preview()


func _ensure_built() -> void:
	if _ui_built:
		return
	_ui_built = true
	_load_font()
	_build_theme()

	_backdrop = ColorRect.new()
	_backdrop.name = "ComposerBackdrop"
	_backdrop.color = COLOR_BACKDROP
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.gui_input.connect(_on_backdrop_gui_input)
	add_child(_backdrop)

	var margin_shell := MarginContainer.new()
	margin_shell.name = "ComposerSafeMargin"
	margin_shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin_shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin_shell.add_theme_constant_override("margin_left", 48)
	margin_shell.add_theme_constant_override("margin_right", 48)
	margin_shell.add_theme_constant_override("margin_top", 28)
	margin_shell.add_theme_constant_override("margin_bottom", 28)
	add_child(margin_shell)

	var center := CenterContainer.new()
	center.name = "ComposerCenter"
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin_shell.add_child(center)

	_shell_panel = PanelContainer.new()
	_shell_panel.name = "LetterComposerSheet"
	_shell_panel.custom_minimum_size = Vector2(920.0, 560.0)
	_shell_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_shell_panel.add_theme_stylebox_override("panel", _make_shell_style())
	center.add_child(_shell_panel)

	var sheet_pad := MarginContainer.new()
	sheet_pad.name = "SheetPadding"
	sheet_pad.add_theme_constant_override("margin_left", 28)
	sheet_pad.add_theme_constant_override("margin_right", 28)
	sheet_pad.add_theme_constant_override("margin_top", 22)
	sheet_pad.add_theme_constant_override("margin_bottom", 22)
	_shell_panel.add_child(sheet_pad)

	var outer_vbox := VBoxContainer.new()
	outer_vbox.name = "ComposerOuterLayout"
	outer_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_vbox.add_theme_constant_override("separation", 14)
	sheet_pad.add_child(outer_vbox)

	# Header
	var header := HBoxContainer.new()
	header.name = "HeaderRow"
	header.add_theme_constant_override("separation", 12)
	outer_vbox.add_child(header)

	_title_label = Label.new()
	_title_label.name = "ComposerTitle"
	_title_label.text = "给明天的便签"
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_color_override("font_color", COLOR_INK_PRIMARY)
	header.add_child(_title_label)

	_close_button = Button.new()
	_close_button.name = "CloseComposerButton"
	_close_button.text = "合上"
	_close_button.focus_mode = Control.FOCUS_ALL
	_close_button.custom_minimum_size = Vector2(72.0, 38.0)
	_style_quiet_button(_close_button, COLOR_INK_SECONDARY, COLOR_CARD_BG)
	_close_button.pressed.connect(close_composer)
	header.add_child(_close_button)

	# Body split: left live stationery preview + right controls inside ScrollContainer
	var body_split := HBoxContainer.new()
	body_split.name = "BodySplit"
	body_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_split.add_theme_constant_override("separation", 24)
	outer_vbox.add_child(body_split)

	# Left preview stationery
	var preview_col := CenterContainer.new()
	preview_col.name = "PreviewColumn"
	preview_col.custom_minimum_size = Vector2(310.0, 0.0)
	preview_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_split.add_child(preview_col)

	_preview_card = PanelContainer.new()
	_preview_card.name = "LiveStationeryPreview"
	_preview_card.custom_minimum_size = Vector2(296.0, 380.0)
	_preview_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_col.add_child(_preview_card)

	var preview_inner := MarginContainer.new()
	preview_inner.name = "PreviewMargin"
	preview_inner.add_theme_constant_override("margin_left", 22)
	preview_inner.add_theme_constant_override("margin_right", 22)
	preview_inner.add_theme_constant_override("margin_top", 28)
	preview_inner.add_theme_constant_override("margin_bottom", 24)
	_preview_card.add_child(preview_inner)

	var preview_vbox := VBoxContainer.new()
	preview_vbox.name = "PreviewContent"
	preview_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	preview_vbox.add_theme_constant_override("separation", 20)
	preview_inner.add_child(preview_vbox)

	var props_center := CenterContainer.new()
	props_center.name = "PreviewPropsCenter"
	preview_vbox.add_child(props_center)

	_preview_props_row = HBoxContainer.new()
	_preview_props_row.name = "PreviewPropsRow"
	_preview_props_row.add_theme_constant_override("separation", 10)
	props_center.add_child(_preview_props_row)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(56.0, 1.0)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rule.color = COLOR_SHELL_BORDER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_vbox.add_child(rule)

	_preview_phrase_label = Label.new()
	_preview_phrase_label.name = "PreviewPhraseLabel"
	_preview_phrase_label.text = _closing_phrase
	_preview_phrase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_phrase_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_phrase_label.add_theme_color_override("font_color", COLOR_INK_PRIMARY)
	preview_vbox.add_child(_preview_phrase_label)

	_preview_seal_badge = _WaxSealBadge.new()
	_preview_seal_badge.name = "PreviewWaxSealBadge"
	_preview_seal_badge.custom_minimum_size = Vector2(36.0, 36.0)
	_preview_seal_badge.size_flags_horizontal = Control.SIZE_SHRINK_END
	_preview_seal_badge.visible = false
	_preview_seal_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_vbox.add_child(_preview_seal_badge)

	# Right customization controls (scrollable for 1.35x elder font safety)
	var controls_scroll := ScrollContainer.new()
	controls_scroll.name = "ControlsScroll"
	controls_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	controls_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	controls_scroll.follow_focus = true
	body_split.add_child(controls_scroll)

	var controls_vbox := VBoxContainer.new()
	controls_vbox.name = "ControlsList"
	controls_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls_vbox.add_theme_constant_override("separation", 14)
	controls_scroll.add_child(controls_vbox)

	# 1) Paper tone picker
	var tone_lbl := Label.new()
	tone_lbl.name = "PaperToneHeading"
	tone_lbl.text = "纸面底色"
	tone_lbl.add_theme_color_override("font_color", COLOR_BRASS_TEXT)
	controls_vbox.add_child(tone_lbl)

	var tone_row := HBoxContainer.new()
	tone_row.name = "PaperToneRow"
	tone_row.add_theme_constant_override("separation", 10)
	controls_vbox.add_child(tone_row)
	for tid: StringName in TONE_ORDER:
		var tbtn := Button.new()
		tbtn.name = "Tone_%s" % String(tid)
		tbtn.text = _tone_display_name(tid)
		tbtn.focus_mode = Control.FOCUS_ALL
		tbtn.toggle_mode = true
		tbtn.custom_minimum_size = Vector2(108.0, 38.0)
		_style_quiet_button(tbtn, COLOR_INK_PRIMARY, _tone_center_color(tid))
		tbtn.pressed.connect(select_paper_tone.bind(tid))
		tone_row.add_child(tbtn)
		_tone_buttons[tid] = tbtn

	# 2) 1-3 watercolor prop stickers
	var prop_header := HBoxContainer.new()
	prop_header.name = "PropPickerHeader"
	controls_vbox.add_child(prop_header)

	var prop_lbl := Label.new()
	prop_lbl.name = "PropPickerHeading"
	prop_lbl.text = "选 1–3 件留下的小物"
	prop_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prop_lbl.add_theme_color_override("font_color", COLOR_BRASS_TEXT)
	prop_header.add_child(prop_lbl)

	_prop_count_label = Label.new()
	_prop_count_label.name = "PropSelectedCount"
	_prop_count_label.add_theme_color_override("font_color", COLOR_INK_SECONDARY)
	prop_header.add_child(_prop_count_label)

	_prop_picker_flow = HFlowContainer.new()
	_prop_picker_flow.name = "PropStickerPicker"
	_prop_picker_flow.add_theme_constant_override("h_separation", 10)
	_prop_picker_flow.add_theme_constant_override("v_separation", 10)
	controls_vbox.add_child(_prop_picker_flow)

	# 3) Short personal closing phrase (<= 20 chars)
	var phrase_lbl := Label.new()
	phrase_lbl.name = "PhraseHeading"
	phrase_lbl.text = "留一句短话（20字以内）"
	phrase_lbl.add_theme_color_override("font_color", COLOR_BRASS_TEXT)
	controls_vbox.add_child(phrase_lbl)

	_phrase_pills_flow = HFlowContainer.new()
	_phrase_pills_flow.name = "ClosingPhrasePills"
	_phrase_pills_flow.add_theme_constant_override("h_separation", 8)
	_phrase_pills_flow.add_theme_constant_override("v_separation", 8)
	controls_vbox.add_child(_phrase_pills_flow)

	_phrase_input = LineEdit.new()
	_phrase_input.name = "ClosingPhraseInput"
	_phrase_input.max_length = MAX_PHRASE_CHARS
	_phrase_input.placeholder_text = "写一句留给明天的话"
	_phrase_input.focus_mode = Control.FOCUS_ALL
	_phrase_input.add_theme_color_override("font_color", COLOR_INK_PRIMARY)
	_phrase_input.add_theme_color_override("font_placeholder_color", COLOR_INK_SECONDARY)
	var inp_sb := StyleBoxFlat.new()
	inp_sb.bg_color = Color(0.99, 0.98, 0.95, 1.0)
	inp_sb.border_color = COLOR_SHELL_BORDER
	inp_sb.set_border_width_all(1)
	inp_sb.set_corner_radius_all(6)
	inp_sb.set_content_margin_all(10.0)
	var inp_focus := inp_sb.duplicate() as StyleBoxFlat
	inp_focus.set_border_width_all(2)
	inp_focus.border_color = COLOR_BRASS_FOCUS
	_phrase_input.add_theme_stylebox_override("normal", inp_sb)
	_phrase_input.add_theme_stylebox_override("focus", inp_focus)
	_phrase_input.text_changed.connect(_on_phrase_input_changed)
	controls_vbox.add_child(_phrase_input)

	# 4) Action row: 3D Wax Seal + Export PNG + Copy Phrase
	var actions_row := HBoxContainer.new()
	actions_row.name = "ComposerActions"
	actions_row.add_theme_constant_override("separation", 10)
	outer_vbox.add_child(actions_row)

	_status_label = Label.new()
	_status_label.name = "ComposerStatus"
	_status_label.text = ""
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.add_theme_color_override("font_color", COLOR_BRASS_TEXT)
	actions_row.add_child(_status_label)

	_copy_button = Button.new()
	_copy_button.name = "CopyPhraseButton"
	_copy_button.text = "复制这一句"
	_copy_button.focus_mode = Control.FOCUS_ALL
	_copy_button.custom_minimum_size = Vector2(116.0, 44.0)
	_style_quiet_button(_copy_button, COLOR_INK_PRIMARY, COLOR_CARD_BG)
	_copy_button.pressed.connect(_on_copy_pressed)
	actions_row.add_child(_copy_button)

	_export_button = Button.new()
	_export_button.name = "ExportCardButton"
	_export_button.text = "存成便签图"
	_export_button.focus_mode = Control.FOCUS_ALL
	_export_button.custom_minimum_size = Vector2(116.0, 44.0)
	_style_quiet_button(_export_button, COLOR_INK_PRIMARY, COLOR_CARD_BG)
	_export_button.pressed.connect(_on_export_pressed)
	actions_row.add_child(_export_button)

	_seal_button = Button.new()
	_seal_button.name = "WaxSealButton"
	_seal_button.text = "盖下火漆印"
	_seal_button.focus_mode = Control.FOCUS_ALL
	_seal_button.custom_minimum_size = Vector2(128.0, 44.0)
	_style_wax_button(_seal_button)
	_seal_button.pressed.connect(_on_seal_pressed)
	actions_row.add_child(_seal_button)

	_apply_theme_scale()
	_populate_from_ledger(null, _closing_phrase, [])


func _rebuild_prop_picker() -> void:
	if _prop_picker_flow == null:
		return
	for child: Node in _prop_picker_flow.get_children():
		_prop_picker_flow.remove_child(child)
		child.queue_free()
	_prop_buttons.clear()

	for pid: StringName in _available_props:
		var btn := Button.new()
		btn.name = "PropChip_%s" % String(pid)
		btn.focus_mode = Control.FOCUS_ALL
		btn.toggle_mode = true
		btn.custom_minimum_size = Vector2(68.0, 68.0)
		btn.tooltip_text = String(pid)
		var tex: Texture2D = _load_prop_texture(pid)
		if tex != null:
			btn.icon = tex
			btn.expand_icon = true
			btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			btn.text = "物"
		_style_quiet_button(btn, COLOR_INK_PRIMARY, COLOR_SHELL_BG)
		btn.pressed.connect(toggle_prop_sticker.bind(pid))
		_prop_picker_flow.add_child(btn)
		_prop_buttons[pid] = btn

	_sync_prop_buttons()


func _rebuild_phrase_pills() -> void:
	if _phrase_pills_flow == null:
		return
	for child: Node in _phrase_pills_flow.get_children():
		_phrase_pills_flow.remove_child(child)
		child.queue_free()
	_phrase_options = _sanitize_phrase_options(_phrase_options)
	for phrase: String in _phrase_options:
		var pill := Button.new()
		pill.text = phrase
		pill.focus_mode = Control.FOCUS_ALL
		pill.toggle_mode = true
		pill.button_pressed = (phrase == _closing_phrase)
		_style_quiet_button(pill, COLOR_INK_PRIMARY, COLOR_CARD_BG)
		pill.pressed.connect(set_closing_phrase.bind(phrase))
		_phrase_pills_flow.add_child(pill)


func _highlight_phrase_pills() -> void:
	if _phrase_pills_flow == null:
		return
	for child: Node in _phrase_pills_flow.get_children():
		if child is Button:
			var b: Button = child as Button
			b.button_pressed = (b.text == _closing_phrase)


func _sync_tone_buttons() -> void:
	for tid: StringName in TONE_ORDER:
		var btn: Button = _tone_buttons.get(tid, null)
		if btn != null:
			var active: bool = (tid == _paper_tone)
			btn.button_pressed = active
			_style_quiet_button(btn, COLOR_INK_PRIMARY, _tone_center_color(tid), active)


func _sync_prop_buttons() -> void:
	for pid: StringName in _prop_buttons.keys():
		var btn: Button = _prop_buttons[pid]
		var active: bool = _selected_props.has(pid)
		btn.button_pressed = active
		_style_quiet_button(btn, COLOR_INK_PRIMARY, COLOR_SHELL_BG, active)
	if _prop_count_label != null:
		_prop_count_label.text = "%d / %d" % [_selected_props.size(), MAX_SELECTED_PROPS]


func _refresh_preview() -> void:
	if _preview_card != null:
		var sb := StyleBoxFlat.new()
		sb.bg_color = _tone_center_color(_paper_tone)
		sb.border_color = COLOR_SHELL_BORDER
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(8)
		sb.shadow_color = Color(0.08, 0.07, 0.06, 0.14)
		sb.shadow_size = 10
		sb.shadow_offset = Vector2(0.0, 4.0)
		_preview_card.add_theme_stylebox_override("panel", sb)

	if _preview_props_row != null:
		for child: Node in _preview_props_row.get_children():
			_preview_props_row.remove_child(child)
			child.queue_free()
		var sprite_dim: float = 78.0 if _selected_props.size() <= 2 else 66.0
		for pid: StringName in _selected_props:
			var tex: Texture2D = _load_prop_texture(pid)
			if tex == null:
				continue
			var tr := TextureRect.new()
			tr.name = "PreviewProp_%s" % String(pid)
			tr.texture = tex
			tr.custom_minimum_size = Vector2(sprite_dim, sprite_dim)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_preview_props_row.add_child(tr)

	if _preview_phrase_label != null:
		_preview_phrase_label.text = _closing_phrase
	if _preview_seal_badge != null:
		_preview_seal_badge.visible = _sealed


func _render_composed_image_with_metrics(clean_phrase: String) -> Dictionary:
	var w: int = KeepsakeCardExporter.CARD_WIDTH
	var h: int = KeepsakeCardExporter.CARD_HEIGHT
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var center_c: Color = _tone_center_color(_paper_tone)
	var edge_c: Color = _tone_edge_color(_paper_tone)
	_paint_paper_surface(img, center_c, edge_c)

	var helper := KeepsakeCardExporter.new()
	helper._paint_soft_scene_header_wash(img, _scene_id)
	var prop_count: int = _composite_selected_props(img)
	helper._paint_hairline_frame(img)
	helper._paint_soft_center_rule(img, 764)

	var lines: Array[String] = helper._split_balanced_lines(clean_phrase)
	var font_size: int = 62 if lines.size() == 1 and clean_phrase.length() <= 10 else 52
	var ink_pixels: int = helper._render_phrase_lines(img, lines, font_size, 892.0)

	return {
		"image": img,
		"ink_pixels": ink_pixels,
		"prop_count": prop_count,
	}


func _composite_selected_props(dst_img: Image) -> int:
	var count: int = mini(_selected_props.size(), MAX_SELECTED_PROPS)
	if count <= 0:
		return 0
	var tile_size: int = 256 if count == 1 else (220 if count == 2 else 196)
	var gap: int = 28
	var total_w: int = count * tile_size + (count - 1) * gap
	var start_x: int = (KeepsakeCardExporter.CARD_WIDTH - total_w) / 2
	var base_y: int = 468 + (256 - tile_size) / 2
	var rendered: int = 0

	for i: int in range(count):
		var path: String = KeepsakeCardExporter.resolve_prop_texture_path(_selected_props[i])
		var src: Image = KeepsakeCardExporter.load_image_safe(path)
		if src == null or src.is_empty():
			continue
		var work: Image = src.duplicate() as Image
		if work.is_compressed():
			work.decompress()
		if work.get_format() != Image.FORMAT_RGBA8:
			work.convert(Image.FORMAT_RGBA8)
		var sw: int = work.get_width()
		var sh: int = work.get_height()
		var scale_f: float = float(tile_size) / float(maxi(1, maxi(sw, sh)))
		var tw: int = maxi(1, int(round(float(sw) * scale_f)))
		var th: int = maxi(1, int(round(float(sh) * scale_f)))
		work.resize(tw, th, Image.INTERPOLATE_LANCZOS)

		var dst_x0: int = start_x + i * (tile_size + gap) + (tile_size - tw) / 2
		var dst_y0: int = base_y + (tile_size - th) / 2
		for sy: int in range(th):
			var dy: int = dst_y0 + sy
			if dy < 0 or dy >= KeepsakeCardExporter.CARD_HEIGHT:
				continue
			for sx: int in range(tw):
				var dx: int = dst_x0 + sx
				if dx < 0 or dx >= KeepsakeCardExporter.CARD_WIDTH:
					continue
				var fg: Color = work.get_pixel(sx, sy)
				if fg.a <= 0.01:
					continue
				var bg: Color = dst_img.get_pixel(dx, dy)
				var out_c: Color = bg.lerp(fg, clampf(fg.a, 0.0, 1.0))
				out_c.a = 1.0
				dst_img.set_pixel(dx, dy, out_c)
		rendered += 1

	return rendered


func _paint_paper_surface(img: Image, center_c: Color, edge_c: Color) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(w * h * 4)
	var inv_w: float = 1.0 / float(w)
	var inv_h: float = 1.0 / float(h)
	var idx: int = 0

	for y: int in range(h):
		var ny: float = float(y) * inv_h
		var dy: float = (ny - 0.48) * 1.15
		var dy2: float = dy * dy
		var weft: float = sin(float(y) * 0.78) * 0.0045
		var row_hash: int = (y * 73856093) & 0xFFFF
		for x: int in range(w):
			var nx: float = float(x) * inv_w
			var dx: float = nx - 0.50
			var vig: float = clampf((dx * dx + dy2) * 1.15, 0.0, 1.0)
			var r: float = lerpf(center_c.r, edge_c.r, vig)
			var g: float = lerpf(center_c.g, edge_c.g, vig)
			var b: float = lerpf(center_c.b, edge_c.b, vig)
			var warp: float = sin(float(x) * 0.62) * 0.0035
			var grain_bits: int = ((row_hash ^ (x * 19349663)) >> 4) & 31
			var grain: float = (float(grain_bits) / 31.0 - 0.5) * 0.011 + weft + warp
			bytes[idx] = clampi(int((r + grain) * 255.0), 0, 255)
			bytes[idx + 1] = clampi(int((g + grain * 0.95) * 255.0), 0, 255)
			bytes[idx + 2] = clampi(int((b + grain * 0.85) * 255.0), 0, 255)
			bytes[idx + 3] = 255
			idx += 4

	var painted: Image = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, bytes)
	img.blit_rect(painted, Rect2i(0, 0, w, h), Vector2i.ZERO)


func _sanitize_phrase_options(raw_options: Array[String]) -> Array[String]:
	var src: Array[String] = raw_options if not raw_options.is_empty() else DEFAULT_PHRASE_OPTIONS
	var out: Array[String] = []
	for item: String in src:
		var clean: String = sanitize_phrase(item)
		if clean.is_empty():
			continue
		if _family_boundary_locked and _contains_forbidden_family_text(clean):
			continue
		if not out.has(clean):
			out.append(clean)
		if out.size() >= MAX_PHRASE_PILLS:
			break
	if out.is_empty():
		out.append("明天见。")
	return out


func _contains_forbidden_family_text(text_val: String) -> bool:
	for term: String in FORBIDDEN_FAMILY_TERMS:
		if text_val.find(term) >= 0:
			return true
	return false


func _tone_display_name(tone_id: StringName) -> String:
	match tone_id:
		TONE_LINEN_CREAM:
			return "棉麻米白"
		TONE_SUNLIT_RICE:
			return "晨光宣纸"
		TONE_TEA_DYED:
			return "温茶牛皮"
	return "棉麻米白"


func _tone_center_color(tone_id: StringName) -> Color:
	match tone_id:
		TONE_SUNLIT_RICE:
			return Color(0.980, 0.949, 0.875, 1.0)
		TONE_TEA_DYED:
			return Color(0.937, 0.890, 0.812, 1.0)
	return Color(0.961, 0.941, 0.898, 1.0)


func _tone_edge_color(tone_id: StringName) -> Color:
	match tone_id:
		TONE_SUNLIT_RICE:
			return Color(0.941, 0.886, 0.776, 1.0)
		TONE_TEA_DYED:
			return Color(0.890, 0.824, 0.722, 1.0)
	return Color(0.925, 0.894, 0.835, 1.0)


func _load_prop_texture(prop_id: StringName) -> Texture2D:
	var path: String = KeepsakeCardExporter.resolve_prop_texture_path(prop_id)
	if _prop_texture_cache.has(path):
		return _prop_texture_cache[path]
	var tex: Texture2D = KeepsakeCardExporter.load_texture_safe(path)
	if tex != null:
		_prop_texture_cache[path] = tex
	return tex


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
	var body_px: int = int(round(16.0 * _font_scale))
	var title_px: int = int(round(24.0 * _font_scale))
	var preview_px: int = int(round(20.0 * _font_scale))
	_theme_cache.default_font_size = body_px
	if _title_label != null:
		_title_label.add_theme_font_size_override("font_size", title_px)
	if _preview_phrase_label != null:
		_preview_phrase_label.add_theme_font_size_override("font_size", preview_px)


func _show_status(msg: String) -> void:
	if _status_label == null:
		return
	_kill_status_tween()
	_status_label.text = msg
	_status_label.modulate.a = 1.0
	if _reduced_motion or not is_inside_tree():
		return
	_status_tween = create_tween()
	_status_tween.tween_interval(2.0)
	_status_tween.tween_property(_status_label, "modulate:a", 0.0, 0.35)


func _on_phrase_input_changed(new_text: String) -> void:
	var clean: String = sanitize_phrase(new_text)
	if not clean.is_empty():
		_closing_phrase = clean
		_highlight_phrase_pills()
		_refresh_preview()
		composer_changed.emit(compose_payload())


func _on_seal_pressed() -> void:
	trigger_seal_ritual()


func _on_export_pressed() -> void:
	export_card_png()


func _on_copy_pressed() -> void:
	copy_phrase_to_clipboard()


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			close_composer()


func _kill_open_tween() -> void:
	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()
	_open_tween = null


func _kill_status_tween() -> void:
	if _status_tween != null and _status_tween.is_valid():
		_status_tween.kill()
	_status_tween = null


func _make_shell_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_SHELL_BG
	sb.border_color = COLOR_SHELL_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.shadow_color = Color(0.08, 0.07, 0.06, 0.26)
	sb.shadow_size = 18
	sb.shadow_offset = Vector2(0.0, 6.0)
	return sb


func _style_quiet_button(btn: Button, ink: Color, bg: Color, selected: bool = false) -> void:
	btn.add_theme_color_override("font_color", ink)
	btn.add_theme_color_override("font_hover_color", COLOR_INK_PRIMARY)
	btn.add_theme_color_override("font_focus_color", COLOR_INK_PRIMARY)
	btn.add_theme_color_override("font_pressed_color", COLOR_INK_PRIMARY)

	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = COLOR_BRASS_FOCUS if selected else COLOR_SHELL_BORDER
	normal.set_border_width_all(2 if selected else 1)
	normal.set_corner_radius_all(8)
	normal.set_content_margin_all(8.0)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.border_color = COLOR_BRASS_FOCUS

	var focus_sb := hover.duplicate() as StyleBoxFlat
	focus_sb.set_border_width_all(2)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", focus_sb)
	btn.add_theme_stylebox_override("focus", focus_sb)


func _style_wax_button(btn: Button) -> void:
	btn.add_theme_color_override("font_color", COLOR_TEXT_ON_WAX)
	btn.add_theme_color_override("font_hover_color", COLOR_TEXT_ON_WAX)
	btn.add_theme_color_override("font_focus_color", COLOR_TEXT_ON_WAX)
	btn.add_theme_color_override("font_pressed_color", COLOR_TEXT_ON_WAX)

	var normal := StyleBoxFlat.new()
	normal.bg_color = COLOR_WAX_RED
	normal.border_color = Color(0.54, 0.19, 0.15, 1.0)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(8)
	normal.set_content_margin_all(10.0)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = COLOR_WAX_RED_HOVER

	var focus_sb := hover.duplicate() as StyleBoxFlat
	focus_sb.set_border_width_all(2)
	focus_sb.border_color = COLOR_BRASS_FOCUS

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", focus_sb)


func _globalize(path: String) -> String:
	if path.begins_with("user://") or path.begins_with("res://"):
		return ProjectSettings.globalize_path(path)
	return path


class _WaxSealBadge:
	extends Control

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.44
		draw_circle(c, r, Color(0.678, 0.251, 0.204, 0.92))
		draw_arc(c, r * 0.72, 0.0, TAU, 24, Color(0.957, 0.894, 0.812, 0.65), 1.5, true)
