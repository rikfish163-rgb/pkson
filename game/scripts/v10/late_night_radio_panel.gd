class_name LateNightRadioPanel
extends Control

## Tactile Vintage Chinese Battery Radio Tuner Drawer for 《给明天留一份》 v10.0.
## Warm cream-and-sage faceplate with interactive FM dial (88.6 / 93.4 / 98.2 / 103.8),
## glowing amber tuning needle, station name & regional age-group badge,
## power / play / prev-next segment controls, and strictly single-line broadcast caption (<= 22 chars).
## Pure UI view + intent signals (delegates actual broadcast playback to AudioStage via signals).
## Supports full keyboard/gamepad + mouse/touch, tap_replace_drag, font_scale (1.0x/1.2x/1.35x),
## reduced_motion, irreversible family_boundary_locked, and zero-leak shutdown.

signal segment_playback_requested(ogg_path: String, caption: String, station_id: String)
signal radio_closed()
signal radio_opened()
signal station_changed(station_id: String, frequency_mhz: float, station_name: String)
signal special_broadcast_selected(broadcast_id: String, title: String)
signal power_toggled(powered_on: bool)
signal playback_toggled(playing: bool)

const FONT_PATH: String = "res://assets/fonts/lxgw_wenkai.ttf"
const DEFAULT_RADIO_DATA_DIR: String = "res://data/v10/radio"
const SFX_RADIO_TUNE_PATH: String = "res://assets/audio/sfx/sfx_radio_tune.ogg"
const SFX_SWITCH_CLICK_PATH: String = "res://assets/audio/sfx/sfx_switch_click.ogg"
const CANONICAL_UI_BUS: StringName = &"UI"

const MAX_CAPTION_CHARS: int = 22
const MIN_FONT_SCALE: float = 1.0
const MAX_FONT_SCALE: float = 1.35
const DIAL_MIN_MHZ: float = 86.0
const DIAL_MAX_MHZ: float = 108.0
const NEEDLE_LERP_SPEED: float = 11.0
const CLAUSE_BREAK_CHARS: String = "，。？！、；： "

## Irreversible family boundary pressure filter terms (when family_boundary_locked == true).
const BOUNDARY_FILTER_TERMS: PackedStringArray = [
	"父母", "回家", "和解", "原谅",
]

## Warm cream-and-sage vintage Chinese battery radio palette (WCAG AA >= 4.5:1).
const COLOR_BACKDROP: Color = Color(0.086, 0.102, 0.125, 0.62)
const COLOR_CASING_SAGE: Color = Color(0.392, 0.471, 0.416, 1.0)
const COLOR_CASING_BORDER: Color = Color(0.255, 0.314, 0.275, 1.0)
const COLOR_FACEPLATE_CREAM: Color = Color(0.945, 0.914, 0.843, 0.99)
const COLOR_FACEPLATE_INNER: Color = Color(0.906, 0.871, 0.792, 1.0)
const COLOR_BRASS_TRIM: Color = Color(0.757, 0.561, 0.294, 1.0)
const COLOR_BRASS_DARK: Color = Color(0.490, 0.341, 0.153, 1.0)
const COLOR_DIAL_GLASS_ON: Color = Color(0.137, 0.161, 0.145, 0.98)
const COLOR_DIAL_GLASS_OFF: Color = Color(0.165, 0.176, 0.169, 0.96)
const COLOR_AMBER_GLOW: Color = Color(0.984, 0.690, 0.255, 1.0)
const COLOR_AMBER_SOFT: Color = Color(0.961, 0.788, 0.486, 0.90)
const COLOR_INK_DARK: Color = Color(0.157, 0.149, 0.129, 1.0)
const COLOR_INK_MUTED: Color = Color(0.353, 0.341, 0.302, 1.0)
const COLOR_CAPTION_BG: Color = Color(0.153, 0.180, 0.165, 0.96)
const COLOR_CAPTION_TEXT: Color = Color(0.969, 0.945, 0.894, 1.0)
const COLOR_CAPTION_MUTED: Color = Color(0.741, 0.725, 0.675, 0.92)
const COLOR_BADGE_BG: Color = Color(0.271, 0.345, 0.294, 1.0)
const COLOR_BADGE_TEXT: Color = Color(0.965, 0.941, 0.886, 1.0)
const COLOR_BTN_CREAM: Color = Color(0.965, 0.941, 0.886, 1.0)
const COLOR_BTN_CREAM_HOVER: Color = Color(0.918, 0.882, 0.808, 1.0)
const COLOR_BTN_SAGE_ACTIVE: Color = Color(0.286, 0.373, 0.314, 1.0)
const COLOR_BTN_AMBER_ACTIVE: Color = Color(0.561, 0.369, 0.141, 1.0)
const COLOR_LED_OFF: Color = Color(0.369, 0.361, 0.337, 1.0)

const AGE_GROUP_LABELS: Dictionary[String, String] = {
	"01_child": "童声",
	"02_teen": "少年",
	"03_young_adult": "青年",
	"04_adult": "成年",
	"05_middle_aged": "中年",
	"06_elderly": "长辈",
	"07_cantonese": "粤语",
}

@export var allow_escape_close: bool = true
@export var auto_load_v10_data_on_ready: bool = true

var _built: bool = false
var _font: Font = null
var _theme_cache: Theme = null
var _is_open: bool = false
var _powered_on: bool = true
var _is_playing: bool = false
var _font_scale: float = 1.0
var _reduced_motion: bool = false
var _tap_replace_drag: bool = false
var _captions_enabled: bool = true
var _family_boundary_locked: bool = false

var _stations: Array[Dictionary] = []
var _special_broadcasts: Array[Dictionary] = []
var _current_station_index: int = 1
var _active_special_index: int = -1
var _segment_indices: Dictionary[String, int] = {}
var _current_freq_mhz: float = 93.4
var _target_freq_mhz: float = 93.4
var _needle_animating: bool = false
var _grille_phase: float = 0.0
var _syncing_slider: bool = false

var _open_tween: Tween = null
var _ui_sfx_player: AudioStreamPlayer = null
var _sfx_tune_stream: AudioStream = null
var _sfx_click_stream: AudioStream = null

## UI node references
var _backdrop: ColorRect = null
var _outer_margin: MarginContainer = null
var _center_box: CenterContainer = null
var _casing_panel: PanelContainer = null
var _faceplate_panel: PanelContainer = null
var _brand_label: Label = null
var _power_led: _RadioLedDot = null
var _close_button: Button = null
var _speaker_grille: _RadioSpeakerGrille = null
var _station_name_label: Label = null
var _freq_readout_label: Label = null
var _region_badge_panel: PanelContainer = null
var _region_badge_label: Label = null
var _mood_label: Label = null
var _dial_scale: _RadioDialScale = null
var _freq_slider: HSlider = null
var _station_buttons: Array[Button] = []
var _special_row: HBoxContainer = null
var _special_tag_label: Label = null
var _special_buttons: Array[Button] = []
var _host_intro_label: Label = null
var _caption_panel: PanelContainer = null
var _caption_label: Label = null
var _segment_counter_label: Label = null
var _power_button: Button = null
var _prev_station_button: Button = null
var _play_button: Button = null
var _next_segment_button: Button = null
var _next_station_button: Button = null


func _ready() -> void:
	ensure_layout()
	if auto_load_v10_data_on_ready:
		load_channels_from_directory(DEFAULT_RADIO_DATA_DIR)
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)
	_apply_viewport_fit.call_deferred()


func _exit_tree() -> void:
	prepare_shutdown()


func _process(delta: float) -> void:
	if not _built or not _is_open or not visible:
		set_process(false)
		return
	var keep_processing: bool = false
	if _needle_animating:
		if _reduced_motion:
			_current_freq_mhz = _target_freq_mhz
			_needle_animating = false
		else:
			var step_t: float = minf(1.0, delta * NEEDLE_LERP_SPEED)
			_current_freq_mhz = lerpf(_current_freq_mhz, _target_freq_mhz, step_t)
			if absf(_current_freq_mhz - _target_freq_mhz) <= 0.02:
				_current_freq_mhz = _target_freq_mhz
				_needle_animating = false
			else:
				keep_processing = true
		if _dial_scale != null:
			_dial_scale.set_dial_state(_current_freq_mhz, _powered_on, _is_playing, _reduced_motion)
	if _powered_on and _is_playing and not _reduced_motion:
		_grille_phase += delta
		if _speaker_grille != null:
			_speaker_grille.set_visual_state(true, true, _grille_phase, false)
		keep_processing = true
	if not keep_processing:
		set_process(false)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open or not visible:
		return
	if allow_escape_close and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause_menu")):
		get_viewport().set_input_as_handled()
		close_radio()
		return
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if not key_ev.pressed or key_ev.echo:
			return
		match key_ev.physical_keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
				var slot_idx: int = int(key_ev.physical_keycode) - int(KEY_1)
				if slot_idx >= 0 and slot_idx < _stations.size():
					get_viewport().set_input_as_handled()
					select_station_by_index(slot_idx, true)
			KEY_BRACKETLEFT, KEY_Q:
				get_viewport().set_input_as_handled()
				step_station(-1, true)
			KEY_BRACKETRIGHT, KEY_E:
				get_viewport().set_input_as_handled()
				step_station(1, true)
			KEY_N:
				get_viewport().set_input_as_handled()
				next_segment()
			KEY_P:
				get_viewport().set_input_as_handled()
				toggle_power()
	elif event is InputEventJoypadButton:
		var joy_ev: InputEventJoypadButton = event as InputEventJoypadButton
		if not joy_ev.pressed:
			return
		if joy_ev.button_index == JOY_BUTTON_LEFT_SHOULDER:
			get_viewport().set_input_as_handled()
			step_station(-1, true)
		elif joy_ev.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			get_viewport().set_input_as_handled()
			step_station(1, true)
		elif joy_ev.button_index == JOY_BUTTON_X:
			get_viewport().set_input_as_handled()
			next_segment()
		elif joy_ev.button_index == JOY_BUTTON_Y:
			get_viewport().set_input_as_handled()
			toggle_power()


func ensure_layout() -> void:
	if _built:
		return
	_built = true
	name = "LateNightRadioPanel"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stations = _build_default_stations()
	_current_station_index = clampi(_find_station_index_by_freq(93.4), 0, maxi(0, _stations.size() - 1))
	_current_freq_mhz = get_current_frequency_mhz()
	_target_freq_mhz = _current_freq_mhz
	_load_font()
	_build_theme()
	_build_ui()
	_apply_typography()
	_sync_all_visuals()
	_hide_immediately()
	set_process(false)


func open_radio(station_id: String = "") -> void:
	ensure_layout()
	if not station_id.is_empty():
		select_station_by_id(station_id, false)
	if _is_open and visible:
		_grab_initial_focus()
		return
	_is_open = true
	visible = true
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if _backdrop != null:
		_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	if not is_in_group(&"qa_modal"):
		add_to_group(&"qa_modal")
	_apply_viewport_fit()
	_sync_all_visuals()
	_kill_open_tween()
	if _reduced_motion or not is_inside_tree():
		modulate.a = 1.0
	else:
		modulate.a = 0.0
		_open_tween = create_tween()
		_open_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		_open_tween.tween_property(self, "modulate:a", 1.0, 0.18)
	_refresh_process_gate()
	_grab_initial_focus()
	radio_opened.emit()


func close_radio() -> void:
	if not _is_open and not visible:
		return
	_is_open = false
	_needle_animating = false
	_kill_open_tween()
	set_process(false)
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	if _backdrop != null:
		_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_in_group(&"qa_modal"):
		remove_from_group(&"qa_modal")
	if _reduced_motion or not is_inside_tree():
		_hide_immediately()
		radio_closed.emit()
		return
	_open_tween = create_tween()
	_open_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	_open_tween.tween_property(self, "modulate:a", 0.0, 0.14)
	_open_tween.tween_callback(_finish_close)


func is_radio_open() -> bool:
	return _is_open


func set_powered(on: bool) -> void:
	ensure_layout()
	if _powered_on == on:
		return
	_powered_on = on
	if not _powered_on:
		_is_playing = false
	_play_ui_sfx(SFX_SWITCH_CLICK_PATH, -4.0)
	_sync_all_visuals()
	_refresh_process_gate()
	power_toggled.emit(_powered_on)
	if not _powered_on:
		playback_toggled.emit(false)


func is_powered() -> bool:
	return _powered_on


func toggle_power() -> void:
	set_powered(not _powered_on)


func set_playing(playing: bool) -> void:
	ensure_layout()
	if playing and not _powered_on:
		_powered_on = true
		power_toggled.emit(true)
	if _is_playing == playing:
		if playing:
			_emit_current_segment_playback()
		return
	_is_playing = playing
	_sync_all_visuals()
	_refresh_process_gate()
	playback_toggled.emit(_is_playing)
	if _is_playing:
		_emit_current_segment_playback()


func is_playing() -> bool:
	return _is_playing and _powered_on


func toggle_play() -> void:
	ensure_layout()
	if not _powered_on:
		set_powered(true)
		set_playing(true)
		return
	set_playing(not _is_playing)


func play_current_segment() -> void:
	ensure_layout()
	if not _powered_on:
		_powered_on = true
		power_toggled.emit(true)
	var was_playing: bool = _is_playing
	_is_playing = true
	_sync_all_visuals()
	_refresh_process_gate()
	if not was_playing:
		playback_toggled.emit(true)
	_emit_current_segment_playback()


func next_segment() -> void:
	ensure_layout()
	var station: Dictionary = _get_active_program()
	if station.is_empty():
		return
	if not _powered_on:
		set_powered(true)
	var station_id: String = String(station.get("channel_id", ""))
	var allowed: Array[Dictionary] = _get_allowed_segments(station)
	if allowed.is_empty():
		return
	var cur_idx: int = int(_segment_indices.get(station_id, 0))
	var next_idx: int = (cur_idx + 1) % allowed.size()
	_segment_indices[station_id] = next_idx
	_play_ui_sfx(SFX_RADIO_TUNE_PATH, -8.0)
	_is_playing = true
	_sync_all_visuals()
	_refresh_process_gate()
	playback_toggled.emit(true)
	_emit_current_segment_playback()


func previous_segment() -> void:
	ensure_layout()
	var station: Dictionary = _get_active_program()
	if station.is_empty():
		return
	if not _powered_on:
		set_powered(true)
	var station_id: String = String(station.get("channel_id", ""))
	var allowed: Array[Dictionary] = _get_allowed_segments(station)
	if allowed.is_empty():
		return
	var cur_idx: int = int(_segment_indices.get(station_id, 0))
	var prev_idx: int = (cur_idx - 1 + allowed.size()) % allowed.size()
	_segment_indices[station_id] = prev_idx
	_play_ui_sfx(SFX_RADIO_TUNE_PATH, -8.0)
	_is_playing = true
	_sync_all_visuals()
	_refresh_process_gate()
	playback_toggled.emit(true)
	_emit_current_segment_playback()


func select_station_by_index(index: int, auto_emit_play: bool = false) -> void:
	ensure_layout()
	if _stations.is_empty():
		return
	var clamped: int = clampi(index, 0, _stations.size() - 1)
	var was_special: bool = _active_special_index >= 0
	var changed: bool = was_special or (clamped != _current_station_index)
	_active_special_index = -1
	_current_station_index = clamped
	var station: Dictionary = _stations[_current_station_index]
	_target_freq_mhz = float(station.get("frequency_mhz", 93.4))
	if _reduced_motion or not _is_open:
		_current_freq_mhz = _target_freq_mhz
		_needle_animating = false
	else:
		_needle_animating = true
	if changed:
		_play_ui_sfx(SFX_RADIO_TUNE_PATH, -6.0)
	if auto_emit_play and not _powered_on:
		_powered_on = true
		power_toggled.emit(true)
	if auto_emit_play:
		var was_playing: bool = _is_playing
		_is_playing = true
		if not was_playing:
			playback_toggled.emit(true)
	_sync_all_visuals()
	_refresh_process_gate()
	if changed:
		station_changed.emit(
			get_current_station_id(),
			get_current_frequency_mhz(),
			get_current_station_name()
		)
	if auto_emit_play and _powered_on:
		_emit_current_segment_playback()


func select_station(index: int, auto_emit_play: bool = false) -> void:
	select_station_by_index(index, auto_emit_play)


func select_station_by_id(station_id: String, auto_emit_play: bool = false) -> bool:
	ensure_layout()
	for i: int in range(_stations.size()):
		var st: Dictionary = _stations[i]
		if String(st.get("channel_id", "")) == station_id:
			select_station_by_index(i, auto_emit_play)
			return true
	return false


func tune_to_station(station_id: String, auto_emit_play: bool = false) -> bool:
	return select_station_by_id(station_id, auto_emit_play)


func tune_to_frequency(freq_mhz: float, auto_emit_play: bool = false) -> void:
	ensure_layout()
	if _stations.is_empty():
		return
	var nearest_idx: int = _find_station_index_by_freq(freq_mhz)
	select_station_by_index(nearest_idx, auto_emit_play)


func tune_frequency(freq_mhz: float, auto_emit_play: bool = false) -> void:
	tune_to_frequency(freq_mhz, auto_emit_play)


func step_station(delta: int, auto_emit_play: bool = false) -> void:
	ensure_layout()
	if _stations.is_empty():
		return
	var count: int = _stations.size()
	var target_idx: int = ((_current_station_index + delta) % count + count) % count
	select_station_by_index(target_idx, auto_emit_play)


func set_channels(channels: Array) -> int:
	ensure_layout()
	var next_list: Array[Dictionary] = []
	for raw_item: Variant in channels:
		if not (raw_item is Dictionary):
			continue
		var normalized: Dictionary = _normalize_channel_dict(raw_item as Dictionary)
		var cid: String = String(normalized.get("channel_id", ""))
		if cid.is_empty():
			continue
		next_list.append(normalized)
	if next_list.is_empty():
		return 0
	next_list.sort_custom(_compare_stations_by_freq)
	_stations = next_list
	_segment_indices.clear()
	_current_station_index = clampi(_find_station_index_by_freq(93.4), 0, maxi(0, _stations.size() - 1))
	_target_freq_mhz = get_current_frequency_mhz()
	_current_freq_mhz = _target_freq_mhz
	_needle_animating = false
	_rebuild_station_preset_buttons()
	_sync_all_visuals()
	return _stations.size()


func load_channels(channels: Array) -> int:
	return load_channels_from_dicts(channels)


func load_channels_from_dicts(channels: Array) -> int:
	ensure_layout()
	if channels.is_empty():
		return _stations.size()
	var merged_by_id: Dictionary[String, Dictionary] = {}
	for existing: Dictionary in _stations:
		var eid: String = String(existing.get("channel_id", ""))
		if not eid.is_empty():
			merged_by_id[eid] = existing
	var loaded_count: int = 0
	for raw_item: Variant in channels:
		if not (raw_item is Dictionary):
			continue
		var normalized: Dictionary = _normalize_channel_dict(raw_item as Dictionary)
		var cid: String = String(normalized.get("channel_id", ""))
		if cid.is_empty():
			continue
		merged_by_id[cid] = normalized
		loaded_count += 1
	if loaded_count == 0:
		return 0
	var next_list: Array[Dictionary] = []
	for key: String in merged_by_id.keys():
		next_list.append(merged_by_id[key])
	next_list.sort_custom(_compare_stations_by_freq)
	var prev_id: String = get_current_station_id()
	_stations = next_list
	var found_idx: int = -1
	for i: int in range(_stations.size()):
		if String(_stations[i].get("channel_id", "")) == prev_id:
			found_idx = i
			break
	_current_station_index = clampi(found_idx if found_idx >= 0 else 0, 0, maxi(0, _stations.size() - 1))
	_target_freq_mhz = get_current_frequency_mhz()
	_current_freq_mhz = _target_freq_mhz
	_needle_animating = false
	_rebuild_station_preset_buttons()
	_sync_all_visuals()
	return loaded_count


func load_channels_from_directory(dir_path: String = DEFAULT_RADIO_DATA_DIR) -> int:
	ensure_layout()
	if not DirAccess.dir_exists_absolute(dir_path):
		return 0
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return 0
	var parsed_channels: Array[Dictionary] = []
	var parsed_specials: Array[Dictionary] = []
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and fname.ends_with(".json"):
			var full_path: String = dir_path.path_join(fname)
			var raw_text: String = FileAccess.get_file_as_string(full_path)
			if not raw_text.is_empty():
				var parser: JSON = JSON.new()
				if parser.parse(raw_text) == OK and parser.data is Dictionary:
					var data: Dictionary = parser.data as Dictionary
					var schema_str: String = String(data.get("schema", ""))
					var is_special_file: bool = fname.begins_with("special_broadcast_") or schema_str.contains("special_broadcast") or bool(data.get("is_special", false)) or String(data.get("program_type", "")) == "special"
					if is_special_file:
						var unpacked: Array[Dictionary] = _unpack_special_broadcast_file(data, fname.get_basename())
						for sp: Dictionary in unpacked:
							parsed_specials.append(sp)
					elif schema_str.begins_with("pkson.v10.radio_channel") or data.has("segments"):
						parsed_channels.append(data)
		fname = dir.get_next()
	dir.list_dir_end()
	var core_loaded: int = 0
	if not parsed_channels.is_empty():
		core_loaded = load_channels_from_dicts(parsed_channels)
	if not parsed_specials.is_empty():
		load_special_broadcasts_from_dicts(parsed_specials)
	return core_loaded


func load_special_broadcasts_from_directory(dir_path: String = DEFAULT_RADIO_DATA_DIR) -> int:
	ensure_layout()
	if not DirAccess.dir_exists_absolute(dir_path):
		return 0
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return 0
	var parsed_specials: Array[Dictionary] = []
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and fname.ends_with(".json") and fname.begins_with("special_broadcast_"):
			var full_path: String = dir_path.path_join(fname)
			var raw_text: String = FileAccess.get_file_as_string(full_path)
			if not raw_text.is_empty():
				var parser: JSON = JSON.new()
				if parser.parse(raw_text) == OK and parser.data is Dictionary:
					var unpacked: Array[Dictionary] = _unpack_special_broadcast_file(parser.data as Dictionary, fname.get_basename())
					for sp: Dictionary in unpacked:
						parsed_specials.append(sp)
		fname = dir.get_next()
	dir.list_dir_end()
	if parsed_specials.is_empty():
		return 0
	return load_special_broadcasts_from_dicts(parsed_specials)


func load_special_broadcasts_from_dicts(specials: Array) -> int:
	ensure_layout()
	if specials.is_empty():
		return 0
	var by_id: Dictionary[String, Dictionary] = {}
	for existing: Dictionary in _special_broadcasts:
		var eid: String = String(existing.get("channel_id", ""))
		if not eid.is_empty():
			by_id[eid] = existing
	var loaded_count: int = 0
	for raw_item: Variant in specials:
		if not (raw_item is Dictionary):
			continue
		var norm: Dictionary = _normalize_channel_dict(raw_item as Dictionary, true)
		var cid: String = String(norm.get("channel_id", ""))
		if cid.is_empty():
			continue
		by_id[cid] = norm
		loaded_count += 1
	if loaded_count == 0:
		return 0
	var next_specials: Array[Dictionary] = []
	for key: String in by_id.keys():
		next_specials.append(by_id[key])
	next_specials.sort_custom(_compare_stations_by_freq)
	_special_broadcasts = next_specials
	if _active_special_index >= _special_broadcasts.size():
		_active_special_index = -1
	_rebuild_special_broadcast_buttons()
	_sync_all_visuals()
	return loaded_count


func select_special_broadcast_by_index(index: int, auto_emit_play: bool = true) -> void:
	ensure_layout()
	if _special_broadcasts.is_empty():
		return
	var clamped: int = clampi(index, 0, _special_broadcasts.size() - 1)
	var changed: bool = clamped != _active_special_index
	_active_special_index = clamped
	var sp: Dictionary = _special_broadcasts[_active_special_index]
	_target_freq_mhz = clampf(float(sp.get("frequency_mhz", 95.6)), DIAL_MIN_MHZ, DIAL_MAX_MHZ)
	if _reduced_motion or not _is_open:
		_current_freq_mhz = _target_freq_mhz
		_needle_animating = false
	else:
		_needle_animating = true
	if changed:
		_play_ui_sfx(SFX_RADIO_TUNE_PATH, -6.0)
	if auto_emit_play and not _powered_on:
		_powered_on = true
		power_toggled.emit(true)
	if auto_emit_play:
		var was_playing: bool = _is_playing
		_is_playing = true
		if not was_playing:
			playback_toggled.emit(true)
	_sync_all_visuals()
	_refresh_process_gate()
	var bid: String = String(sp.get("channel_id", ""))
	var btitle: String = String(sp.get("display_name", "深夜特别节目"))
	if changed:
		special_broadcast_selected.emit(bid, btitle)
		station_changed.emit(bid, float(sp.get("frequency_mhz", 95.6)), btitle)
	if auto_emit_play and _powered_on:
		_emit_current_segment_playback()


func select_special_broadcast(broadcast_id: String, auto_emit_play: bool = true) -> bool:
	ensure_layout()
	for i: int in range(_special_broadcasts.size()):
		if String(_special_broadcasts[i].get("channel_id", "")) == broadcast_id:
			select_special_broadcast_by_index(i, auto_emit_play)
			return true
	return false


func exit_special_broadcast() -> void:
	if _active_special_index < 0:
		return
	_active_special_index = -1
	_target_freq_mhz = get_current_frequency_mhz()
	if _reduced_motion or not _is_open:
		_current_freq_mhz = _target_freq_mhz
		_needle_animating = false
	else:
		_needle_animating = true
	_sync_all_visuals()
	_refresh_process_gate()


func is_special_broadcast_active() -> bool:
	return _active_special_index >= 0 and _active_special_index < _special_broadcasts.size()


func get_active_special_broadcast_id() -> String:
	if not is_special_broadcast_active():
		return ""
	return String(_special_broadcasts[_active_special_index].get("channel_id", ""))


func get_special_broadcast_count() -> int:
	ensure_layout()
	return _special_broadcasts.size()


func get_special_broadcasts_summary() -> Array[Dictionary]:
	ensure_layout()
	var out: Array[Dictionary] = []
	for sp: Dictionary in _special_broadcasts:
		var allowed: Array[Dictionary] = _get_allowed_segments(sp)
		out.append({
			"channel_id": String(sp.get("channel_id", "")),
			"broadcast_id": String(sp.get("channel_id", "")),
			"frequency_mhz": float(sp.get("frequency_mhz", 95.6)),
			"station_name": String(sp.get("display_name", "")),
			"badge": String(sp.get("badge", "深夜特辑")),
			"is_special": true,
			"segment_count": allowed.size(),
		})
	return out


func get_all_programs_summary() -> Array[Dictionary]:
	var combined: Array[Dictionary] = get_stations_summary()
	var specials: Array[Dictionary] = get_special_broadcasts_summary()
	for sp: Dictionary in specials:
		combined.append(sp)
	return combined


func apply_settings(snapshot: Dictionary) -> void:
	ensure_layout()
	if snapshot.has("font_scale"):
		set_font_scale(float(snapshot["font_scale"]))
	if snapshot.has("reduced_motion"):
		set_reduced_motion(bool(snapshot["reduced_motion"]))
	if snapshot.has("tap_replace_drag"):
		set_tap_replace_drag(bool(snapshot["tap_replace_drag"]))
	if snapshot.has("captions_enabled"):
		set_captions_enabled(bool(snapshot["captions_enabled"]))
	if snapshot.has("family_boundary_locked") and bool(snapshot["family_boundary_locked"]):
		set_family_boundary_locked(true)


func set_font_scale(scale: float) -> void:
	ensure_layout()
	var clamped: float = clampf(scale, MIN_FONT_SCALE, MAX_FONT_SCALE)
	if absf(clamped - _font_scale) <= 0.001:
		return
	_font_scale = clamped
	_apply_typography()
	_apply_viewport_fit()


func set_reduced_motion(enabled: bool) -> void:
	ensure_layout()
	_reduced_motion = enabled
	if _reduced_motion:
		_current_freq_mhz = _target_freq_mhz
		_needle_animating = false
	_sync_all_visuals()
	_refresh_process_gate()


func set_tap_replace_drag(enabled: bool) -> void:
	ensure_layout()
	_tap_replace_drag = enabled
	if _dial_scale != null:
		_dial_scale.set_tap_only(_tap_replace_drag)
	_sync_all_visuals()


func set_captions_enabled(enabled: bool) -> void:
	ensure_layout()
	_captions_enabled = enabled
	_sync_all_visuals()


func set_family_boundary_locked(locked: bool) -> void:
	ensure_layout()
	## Irreversible within a session: once locked, never reverts to false.
	if locked and not _family_boundary_locked:
		_family_boundary_locked = true
		_sync_all_visuals()


func is_family_boundary_locked() -> bool:
	return _family_boundary_locked


func get_station_count() -> int:
	ensure_layout()
	return _stations.size()


func get_current_station_index() -> int:
	return _current_station_index


func get_current_station_id() -> String:
	var prog: Dictionary = _get_active_program()
	if prog.is_empty():
		return ""
	return String(prog.get("channel_id", ""))


func get_current_frequency_mhz() -> float:
	var prog: Dictionary = _get_active_program()
	if prog.is_empty():
		return 93.4
	return float(prog.get("frequency_mhz", 93.4))


func get_current_station_name() -> String:
	var prog: Dictionary = _get_active_program()
	if prog.is_empty():
		return ""
	return String(prog.get("display_name", ""))


func get_current_badge_text() -> String:
	var prog: Dictionary = _get_active_program()
	if prog.is_empty():
		return ""
	if bool(prog.get("is_special", false)):
		var sp_badge: String = String(prog.get("badge", "深夜特辑"))
		return sp_badge if not sp_badge.is_empty() else "深夜特辑"
	var seg: Dictionary = get_current_segment()
	var seg_region: String = _short_region_label(String(seg.get("region", "")))
	var seg_age: String = _age_group_label(String(seg.get("age_group", "")))
	if not seg_age.is_empty() and not seg_region.is_empty() and seg_age != seg_region:
		return "%s · %s" % [seg_age, seg_region]
	if not seg_age.is_empty():
		return seg_age
	return String(prog.get("badge", "深夜电台"))


func get_current_caption() -> String:
	if not _powered_on:
		return "收音机已关机"
	var seg: Dictionary = get_current_segment()
	var raw_caption: String = String(seg.get("display_caption", ""))
	if raw_caption.is_empty():
		raw_caption = "夜雨轻落，电台信号稳定中。"
	return _clamp_caption(raw_caption, MAX_CAPTION_CHARS)


func get_current_segment() -> Dictionary:
	var prog: Dictionary = _get_active_program()
	if prog.is_empty():
		return {}
	var station_id: String = String(prog.get("channel_id", ""))
	var allowed: Array[Dictionary] = _get_allowed_segments(prog)
	if allowed.is_empty():
		return {}
	var idx: int = int(_segment_indices.get(station_id, 0)) % allowed.size()
	if idx < 0:
		idx = 0
	return allowed[idx].duplicate(true)


func get_stations_summary() -> Array[Dictionary]:
	ensure_layout()
	var out: Array[Dictionary] = []
	for st: Dictionary in _stations:
		var allowed: Array[Dictionary] = _get_allowed_segments(st)
		out.append({
			"channel_id": String(st.get("channel_id", "")),
			"frequency_mhz": float(st.get("frequency_mhz", 93.4)),
			"station_name": String(st.get("display_name", "")),
			"badge": String(st.get("badge", "")),
			"segment_count": allowed.size(),
		})
	return out


func get_state_snapshot() -> Dictionary:
	var seg: Dictionary = get_current_segment()
	return {
		"is_open": _is_open,
		"powered_on": _powered_on,
		"is_playing": is_playing(),
		"station_index": _current_station_index,
		"station_id": get_current_station_id(),
		"frequency_mhz": get_current_frequency_mhz(),
		"station_name": get_current_station_name(),
		"badge": get_current_badge_text(),
		"caption": get_current_caption(),
		"ogg_path": String(seg.get("target_ogg_path", "")),
		"is_special_active": is_special_broadcast_active(),
		"special_broadcast_id": get_active_special_broadcast_id(),
		"special_broadcast_count": _special_broadcasts.size(),
		"font_scale": _font_scale,
		"reduced_motion": _reduced_motion,
		"tap_replace_drag": _tap_replace_drag,
		"captions_enabled": _captions_enabled,
		"family_boundary_locked": _family_boundary_locked,
	}


func get_panel_occlusion_ratio() -> float:
	if not _is_open or not visible or _casing_panel == null:
		return 0.0
	var vp: Viewport = get_viewport()
	if vp == null:
		return 0.0
	var vp_size: Vector2 = vp.get_visible_rect().size
	var vp_area: float = vp_size.x * vp_size.y
	if vp_area <= 1.0:
		return 0.0
	var panel_rect: Rect2 = _casing_panel.get_global_rect()
	return clampf((panel_rect.size.x * panel_rect.size.y) / vp_area, 0.0, 1.0)


func prepare_shutdown() -> void:
	_kill_open_tween()
	set_process(false)
	_is_open = false
	_is_playing = false
	_needle_animating = false
	if is_in_group(&"qa_modal"):
		remove_from_group(&"qa_modal")
	if _ui_sfx_player != null and is_instance_valid(_ui_sfx_player):
		_ui_sfx_player.stop()
		_ui_sfx_player.stream = null
	_sfx_tune_stream = null
	_sfx_click_stream = null
	if _backdrop != null and is_instance_valid(_backdrop):
		_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


# =============================================================================
# UI Construction
# =============================================================================

func _load_font() -> void:
	if ResourceLoader.exists(FONT_PATH):
		var loaded: Resource = ResourceLoader.load(FONT_PATH)
		if loaded is Font:
			_font = loaded as Font


func _build_theme() -> void:
	_theme_cache = Theme.new()
	if _font != null:
		_theme_cache.default_font = _font
	_theme_cache.default_font_size = 16
	theme = _theme_cache


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "RadioBackdrop"
	_backdrop.color = COLOR_BACKDROP
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.gui_input.connect(_on_backdrop_gui_input)
	add_child(_backdrop)

	_outer_margin = MarginContainer.new()
	_outer_margin.name = "RadioOuterMargin"
	_outer_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_outer_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outer_margin.add_theme_constant_override("margin_left", 24)
	_outer_margin.add_theme_constant_override("margin_right", 24)
	_outer_margin.add_theme_constant_override("margin_top", 20)
	_outer_margin.add_theme_constant_override("margin_bottom", 24)
	add_child(_outer_margin)

	_center_box = CenterContainer.new()
	_center_box.name = "RadioCenterShell"
	_center_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_center_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outer_margin.add_child(_center_box)

	## Outer sage vintage radio casing
	_casing_panel = PanelContainer.new()
	_casing_panel.name = "VintageRadioCasing"
	_casing_panel.custom_minimum_size = Vector2(560.0, 396.0)
	_casing_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_casing_panel.add_theme_stylebox_override("panel", _make_box_style(
		COLOR_CASING_SAGE, COLOR_CASING_BORDER, 2, 16, 12, 12, 12, 12
	))
	_center_box.add_child(_casing_panel)

	## Inner warm cream faceplate
	_faceplate_panel = PanelContainer.new()
	_faceplate_panel.name = "VintageFaceplate"
	_faceplate_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_faceplate_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_faceplate_panel.add_theme_stylebox_override("panel", _make_box_style(
		COLOR_FACEPLATE_CREAM, COLOR_BRASS_TRIM, 2, 12, 18, 14, 18, 14
	))
	_casing_panel.add_child(_faceplate_panel)

	var main_vbox := VBoxContainer.new()
	main_vbox.name = "FaceplateLayout"
	main_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_theme_constant_override("separation", 10)
	_faceplate_panel.add_child(main_vbox)

	## 1. Top vintage nameplate row
	var top_row := HBoxContainer.new()
	top_row.name = "TopHeaderRow"
	top_row.add_theme_constant_override("separation", 8)
	main_vbox.add_child(top_row)

	_power_led = _RadioLedDot.new()
	_power_led.name = "PowerLedDot"
	_power_led.custom_minimum_size = Vector2(14.0, 14.0)
	_power_led.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_power_led.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(_power_led)

	_brand_label = Label.new()
	_brand_label.name = "RadioBrandLabel"
	_brand_label.text = "夜灯电池收音机 · FM 调频"
	_brand_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_brand_label.add_theme_color_override("font_color", COLOR_INK_MUTED)
	top_row.add_child(_brand_label)

	_close_button = Button.new()
	_close_button.name = "CloseRadioButton"
	_close_button.text = "收起"
	_close_button.focus_mode = Control.FOCUS_ALL
	_close_button.custom_minimum_size = Vector2(72.0, 34.0)
	_style_tactile_button(_close_button, false)
	_close_button.pressed.connect(close_radio)
	top_row.add_child(_close_button)

	## 2. Upper body: left perforated speaker grille + right station info & regional badge
	var upper_row := HBoxContainer.new()
	upper_row.name = "UpperBodyRow"
	upper_row.add_theme_constant_override("separation", 14)
	main_vbox.add_child(upper_row)

	var grille_frame := PanelContainer.new()
	grille_frame.name = "SpeakerGrilleFrame"
	grille_frame.custom_minimum_size = Vector2(138.0, 82.0)
	grille_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grille_frame.add_theme_stylebox_override("panel", _make_box_style(
		COLOR_FACEPLATE_INNER, COLOR_CASING_SAGE, 1, 8, 6, 6, 6, 6
	))
	upper_row.add_child(grille_frame)

	_speaker_grille = _RadioSpeakerGrille.new()
	_speaker_grille.name = "SpeakerGrille"
	_speaker_grille.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speaker_grille.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_speaker_grille.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grille_frame.add_child(_speaker_grille)

	var info_vbox := VBoxContainer.new()
	info_vbox.name = "StationInfoBox"
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_vbox.add_theme_constant_override("separation", 5)
	upper_row.add_child(info_vbox)

	var title_freq_row := HBoxContainer.new()
	title_freq_row.name = "StationTitleRow"
	title_freq_row.add_theme_constant_override("separation", 8)
	info_vbox.add_child(title_freq_row)

	_station_name_label = Label.new()
	_station_name_label.name = "StationNameLabel"
	_station_name_label.text = "深夜暖光台"
	_station_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_station_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_station_name_label.add_theme_color_override("font_color", COLOR_INK_DARK)
	title_freq_row.add_child(_station_name_label)

	_freq_readout_label = Label.new()
	_freq_readout_label.name = "FrequencyReadoutLabel"
	_freq_readout_label.text = "FM 93.4"
	_freq_readout_label.add_theme_color_override("font_color", COLOR_BRASS_DARK)
	title_freq_row.add_child(_freq_readout_label)

	var badge_row := HBoxContainer.new()
	badge_row.name = "BadgeAndMoodRow"
	badge_row.add_theme_constant_override("separation", 8)
	info_vbox.add_child(badge_row)

	_region_badge_panel = PanelContainer.new()
	_region_badge_panel.name = "RegionalAgeBadge"
	_region_badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_region_badge_panel.add_theme_stylebox_override("panel", _make_box_style(
		COLOR_BADGE_BG, COLOR_BRASS_TRIM, 1, 10, 10, 3, 10, 3
	))
	badge_row.add_child(_region_badge_panel)

	_region_badge_label = Label.new()
	_region_badge_label.name = "RegionalBadgeLabel"
	_region_badge_label.text = "青年 · 深夜连线"
	_region_badge_label.add_theme_color_override("font_color", COLOR_BADGE_TEXT)
	_region_badge_panel.add_child(_region_badge_label)

	_segment_counter_label = Label.new()
	_segment_counter_label.name = "SegmentCounterLabel"
	_segment_counter_label.text = "1 / 4"
	_segment_counter_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_segment_counter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_segment_counter_label.add_theme_color_override("font_color", COLOR_INK_MUTED)
	badge_row.add_child(_segment_counter_label)

	_mood_label = Label.new()
	_mood_label.name = "StationMoodLabel"
	_mood_label.text = "雨夜电台微暖陪伴"
	_mood_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_mood_label.add_theme_color_override("font_color", COLOR_INK_MUTED)
	info_vbox.add_child(_mood_label)

	## 3. Illuminated vintage tuning dial window + interactive needle
	var dial_frame := PanelContainer.new()
	dial_frame.name = "TuningDialFrame"
	dial_frame.add_theme_stylebox_override("panel", _make_box_style(
		COLOR_DIAL_GLASS_ON, COLOR_BRASS_TRIM, 2, 10, 8, 6, 8, 6
	))
	main_vbox.add_child(dial_frame)

	_dial_scale = _RadioDialScale.new()
	_dial_scale.name = "TuningDialScale"
	_dial_scale.custom_minimum_size = Vector2(0.0, 62.0)
	_dial_scale.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dial_scale.frequency_picked.connect(_on_dial_frequency_picked)
	dial_frame.add_child(_dial_scale)

	## 4. Tactile frequency slider + 4 preset buttons (keyboard/gamepad/tap parity)
	var slider_row := HBoxContainer.new()
	slider_row.name = "FrequencySliderRow"
	slider_row.add_theme_constant_override("separation", 8)
	main_vbox.add_child(slider_row)

	_prev_station_button = Button.new()
	_prev_station_button.name = "PrevStationButton"
	_prev_station_button.text = "◀"
	_prev_station_button.tooltip_text = "上一个频道"
	_prev_station_button.focus_mode = Control.FOCUS_ALL
	_prev_station_button.custom_minimum_size = Vector2(40.0, 34.0)
	_style_tactile_button(_prev_station_button, false)
	_prev_station_button.pressed.connect(_on_prev_station_pressed)
	slider_row.add_child(_prev_station_button)

	_freq_slider = HSlider.new()
	_freq_slider.name = "FrequencySlider"
	_freq_slider.min_value = 0.0
	_freq_slider.max_value = float(maxi(0, _stations.size() - 1))
	_freq_slider.step = 1.0
	_freq_slider.value = float(_current_station_index)
	_freq_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_freq_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_freq_slider.focus_mode = Control.FOCUS_ALL
	_freq_slider.tick_count = _stations.size()
	_freq_slider.ticks_on_borders = true
	_freq_slider.value_changed.connect(_on_freq_slider_changed)
	slider_row.add_child(_freq_slider)

	_next_station_button = Button.new()
	_next_station_button.name = "NextStationButton"
	_next_station_button.text = "▶"
	_next_station_button.tooltip_text = "下一个频道"
	_next_station_button.focus_mode = Control.FOCUS_ALL
	_next_station_button.custom_minimum_size = Vector2(40.0, 34.0)
	_style_tactile_button(_next_station_button, false)
	_next_station_button.pressed.connect(_on_next_station_pressed)
	slider_row.add_child(_next_station_button)

	var preset_row := HBoxContainer.new()
	preset_row.name = "StationPresetRow"
	preset_row.add_theme_constant_override("separation", 6)
	main_vbox.add_child(preset_row)
	_rebuild_station_preset_buttons()

	## 4b. Optional Late-Night Special Programs strip (auto-shown when special_broadcast_*.json loaded)
	_special_row = HBoxContainer.new()
	_special_row.name = "SpecialBroadcastRow"
	_special_row.add_theme_constant_override("separation", 6)
	_special_row.visible = false
	main_vbox.add_child(_special_row)

	_special_tag_label = Label.new()
	_special_tag_label.name = "SpecialTagLabel"
	_special_tag_label.text = "深夜特辑"
	_special_tag_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_special_tag_label.add_theme_color_override("font_color", COLOR_BRASS_DARK)
	_special_row.add_child(_special_tag_label)
	_rebuild_special_broadcast_buttons()

	## 5. Broadcast single-line caption box (<= 22 chars)
	_caption_panel = PanelContainer.new()
	_caption_panel.name = "BroadcastCaptionPanel"
	_caption_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption_panel.add_theme_stylebox_override("panel", _make_box_style(
		COLOR_CAPTION_BG, COLOR_BRASS_DARK, 1, 8, 12, 8, 12, 8
	))
	main_vbox.add_child(_caption_panel)

	var cap_vbox := VBoxContainer.new()
	cap_vbox.name = "CaptionVBox"
	cap_vbox.add_theme_constant_override("separation", 3)
	_caption_panel.add_child(cap_vbox)

	_host_intro_label = Label.new()
	_host_intro_label.name = "HostIntroLabel"
	_host_intro_label.text = ""
	_host_intro_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_host_intro_label.add_theme_color_override("font_color", COLOR_AMBER_SOFT)
	cap_vbox.add_child(_host_intro_label)

	_caption_label = Label.new()
	_caption_label.name = "BroadcastCaptionLabel"
	_caption_label.text = "夜雨轻落，电台信号稳定中。"
	_caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_caption_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_caption_label.add_theme_color_override("font_color", COLOR_CAPTION_TEXT)
	cap_vbox.add_child(_caption_label)

	## 6. Bottom tactile controls row: Power / Play-Pause / Next Segment
	var controls_row := HBoxContainer.new()
	controls_row.name = "RadioControlsRow"
	controls_row.add_theme_constant_override("separation", 10)
	main_vbox.add_child(controls_row)

	_power_button = Button.new()
	_power_button.name = "PowerToggleButton"
	_power_button.text = "电源 · 开"
	_power_button.focus_mode = Control.FOCUS_ALL
	_power_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_power_button.custom_minimum_size = Vector2(110.0, 40.0)
	_power_button.pressed.connect(toggle_power)
	controls_row.add_child(_power_button)

	_play_button = Button.new()
	_play_button.name = "PlayPauseButton"
	_play_button.text = "收听广播"
	_play_button.focus_mode = Control.FOCUS_ALL
	_play_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_play_button.custom_minimum_size = Vector2(130.0, 40.0)
	_play_button.pressed.connect(toggle_play)
	controls_row.add_child(_play_button)

	_next_segment_button = Button.new()
	_next_segment_button.name = "NextSegmentButton"
	_next_segment_button.text = "下一段"
	_next_segment_button.focus_mode = Control.FOCUS_ALL
	_next_segment_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_next_segment_button.custom_minimum_size = Vector2(110.0, 40.0)
	_next_segment_button.pressed.connect(next_segment)
	controls_row.add_child(_next_segment_button)

	_wire_focus_neighbors()


func _rebuild_station_preset_buttons() -> void:
	var preset_row: HBoxContainer = get_node_or_null("RadioOuterMargin/RadioCenterShell/VintageRadioCasing/VintageFaceplate/FaceplateLayout/StationPresetRow") as HBoxContainer
	if preset_row == null:
		return
	for old_btn: Button in _station_buttons:
		if is_instance_valid(old_btn):
			old_btn.queue_free()
	_station_buttons.clear()

	var compact_presets: bool = _stations.size() > 4
	for i: int in range(_stations.size()):
		var st: Dictionary = _stations[i]
		var freq: float = float(st.get("frequency_mhz", 93.4))
		var btn := Button.new()
		btn.name = "StationPreset_%d" % i
		btn.text = ("%.1f" % freq) if compact_presets else ("FM %.1f" % freq)
		btn.tooltip_text = "FM %.1f %s" % [freq, String(st.get("display_name", ""))]
		btn.focus_mode = Control.FOCUS_ALL
		btn.clip_text = true
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(56.0 if compact_presets else 84.0, 34.0)
		btn.pressed.connect(_on_station_preset_pressed.bind(i))
		preset_row.add_child(btn)
		_station_buttons.append(btn)

	if _freq_slider != null:
		_syncing_slider = true
		_freq_slider.min_value = 0.0
		_freq_slider.max_value = float(maxi(0, _stations.size() - 1))
		_freq_slider.tick_count = _stations.size()
		_freq_slider.value = float(_current_station_index)
		_syncing_slider = false

	if _dial_scale != null:
		var freqs: PackedFloat32Array = PackedFloat32Array()
		for st: Dictionary in _stations:
			freqs.append(float(st.get("frequency_mhz", 93.4)))
		_dial_scale.set_station_frequencies(freqs)

	_apply_typography()
	_wire_focus_neighbors()


func _wire_focus_neighbors() -> void:
	if _power_button == null or _play_button == null or _next_segment_button == null:
		return
	if _freq_slider == null or _prev_station_button == null or _next_station_button == null or _close_button == null:
		return
	_prev_station_button.focus_neighbor_right = _freq_slider.get_path()
	_freq_slider.focus_neighbor_left = _prev_station_button.get_path()
	_freq_slider.focus_neighbor_right = _next_station_button.get_path()
	_next_station_button.focus_neighbor_left = _freq_slider.get_path()

	_power_button.focus_neighbor_right = _play_button.get_path()
	_play_button.focus_neighbor_left = _power_button.get_path()
	_play_button.focus_neighbor_right = _next_segment_button.get_path()
	_next_segment_button.focus_neighbor_left = _play_button.get_path()

	if not _station_buttons.is_empty():
		var first_preset: Button = _station_buttons[0]
		var last_preset: Button = _station_buttons[_station_buttons.size() - 1]
		for i: int in range(_station_buttons.size()):
			var b: Button = _station_buttons[i]
			b.focus_neighbor_top = _freq_slider.get_path()
			b.focus_neighbor_bottom = _play_button.get_path()
			if i > 0:
				b.focus_neighbor_left = _station_buttons[i - 1].get_path()
			if i + 1 < _station_buttons.size():
				b.focus_neighbor_right = _station_buttons[i + 1].get_path()
		_freq_slider.focus_neighbor_bottom = first_preset.get_path()
		_power_button.focus_neighbor_top = first_preset.get_path()
		_play_button.focus_neighbor_top = first_preset.get_path()
		_next_segment_button.focus_neighbor_top = last_preset.get_path()
	else:
		_freq_slider.focus_neighbor_bottom = _play_button.get_path()
		_play_button.focus_neighbor_top = _freq_slider.get_path()

	_freq_slider.focus_neighbor_top = _close_button.get_path()
	_close_button.focus_neighbor_bottom = _freq_slider.get_path()


func _apply_typography() -> void:
	if not _built:
		return
	var s: float = _font_scale
	if _theme_cache != null:
		_theme_cache.default_font_size = roundi(15.0 * s)
	if _brand_label != null:
		_brand_label.add_theme_font_size_override("font_size", roundi(13.0 * s))
	if _station_name_label != null:
		_station_name_label.add_theme_font_size_override("font_size", roundi(21.0 * s))
	if _freq_readout_label != null:
		_freq_readout_label.add_theme_font_size_override("font_size", roundi(18.0 * s))
	if _region_badge_label != null:
		_region_badge_label.add_theme_font_size_override("font_size", roundi(13.0 * s))
	if _segment_counter_label != null:
		_segment_counter_label.add_theme_font_size_override("font_size", roundi(13.0 * s))
	if _mood_label != null:
		_mood_label.add_theme_font_size_override("font_size", roundi(13.0 * s))
	if _host_intro_label != null:
		_host_intro_label.add_theme_font_size_override("font_size", roundi(13.0 * s))
	if _caption_label != null:
		_caption_label.add_theme_font_size_override("font_size", roundi(18.0 * s))
	var btn_font_sz: int = roundi(15.0 * s)
	var btn_height: float = roundf(36.0 * (0.72 + 0.28 * s))
	var controls: Array[Button] = [_close_button, _prev_station_button, _next_station_button, _power_button, _play_button, _next_segment_button]
	for b: Button in controls:
		if b != null:
			b.add_theme_font_size_override("font_size", btn_font_sz)
			b.custom_minimum_size.y = btn_height
	for pbtn: Button in _station_buttons:
		if is_instance_valid(pbtn):
			pbtn.add_theme_font_size_override("font_size", roundi(14.0 * s))
			pbtn.custom_minimum_size.y = roundf(32.0 * (0.72 + 0.28 * s))
	if _special_tag_label != null:
		_special_tag_label.add_theme_font_size_override("font_size", roundi(12.0 * s))
	for sbtn: Button in _special_buttons:
		if is_instance_valid(sbtn):
			sbtn.add_theme_font_size_override("font_size", roundi(13.0 * s))
			sbtn.custom_minimum_size.y = roundf(30.0 * (0.72 + 0.28 * s))
	if _dial_scale != null:
		_dial_scale.set_font(_font, roundi(12.0 * minf(s, 1.25)))


func _apply_viewport_fit() -> void:
	if not _built or _casing_panel == null:
		return
	var vp: Viewport = get_viewport()
	var vp_size: Vector2 = Vector2(1280.0, 720.0)
	if vp != null:
		var visible_rect: Rect2 = vp.get_visible_rect()
		if visible_rect.size.x > 64.0 and visible_rect.size.y > 64.0:
			vp_size = visible_rect.size
	var scale_extra: float = (_font_scale - 1.0) * 140.0
	var target_w: float = clampf(580.0 + scale_extra, 460.0, maxf(460.0, vp_size.x - 48.0))
	var target_h: float = clampf(404.0 + (_font_scale - 1.0) * 110.0, 340.0, maxf(340.0, vp_size.y - 44.0))
	_casing_panel.custom_minimum_size = Vector2(target_w, target_h)


func _sync_all_visuals() -> void:
	if not _built or _stations.is_empty():
		return
	var station: Dictionary = _get_active_program()
	if station.is_empty():
		return
	var is_special: bool = is_special_broadcast_active()
	var allowed: Array[Dictionary] = _get_allowed_segments(station)
	var station_id: String = String(station.get("channel_id", ""))
	var seg_idx: int = 0
	if not allowed.is_empty():
		seg_idx = int(_segment_indices.get(station_id, 0)) % allowed.size()
	var seg: Dictionary = allowed[seg_idx] if not allowed.is_empty() else {}

	if _power_led != null:
		_power_led.set_lit(_powered_on, is_playing())
	if _speaker_grille != null:
		_speaker_grille.set_visual_state(_powered_on, is_playing(), _grille_phase, _reduced_motion)
	if _station_name_label != null:
		_station_name_label.text = String(station.get("display_name", "深夜暖光台"))
		_station_name_label.add_theme_color_override("font_color", COLOR_INK_DARK if _powered_on else COLOR_INK_MUTED)
	if _freq_readout_label != null:
		var freq: float = float(station.get("frequency_mhz", 93.4))
		_freq_readout_label.text = ("特辑 · %.1f" % freq) if is_special else ("FM %.1f" % freq)
		_freq_readout_label.add_theme_color_override("font_color", COLOR_BRASS_DARK if _powered_on else COLOR_INK_MUTED)
	if _region_badge_label != null:
		_region_badge_label.text = get_current_badge_text()
	if _segment_counter_label != null:
		if allowed.is_empty():
			_segment_counter_label.text = "0 / 0"
		else:
			_segment_counter_label.text = "%d / %d" % [seg_idx + 1, allowed.size()]
	if _mood_label != null:
		var mood_raw: String = String(station.get("mood", ""))
		_mood_label.text = _clamp_caption(mood_raw, 20) if _powered_on else "按开关或频道键重新收听"

	if _dial_scale != null:
		_dial_scale.set_dial_state(_current_freq_mhz, _powered_on, is_playing(), _reduced_motion)

	if _freq_slider != null:
		_syncing_slider = true
		_freq_slider.value = float(_current_station_index)
		_syncing_slider = false

	for i: int in range(_station_buttons.size()):
		var btn: Button = _station_buttons[i]
		if not is_instance_valid(btn):
			continue
		var is_active: bool = (not is_special) and (i == _current_station_index) and _powered_on
		_style_tactile_button(btn, is_active)

	for j: int in range(_special_buttons.size()):
		var sbtn: Button = _special_buttons[j]
		if not is_instance_valid(sbtn):
			continue
		var sp_active: bool = is_special and (j == _active_special_index) and _powered_on
		_style_tactile_button(sbtn, sp_active, true)

	if _host_intro_label != null:
		var intro_raw: String = String(seg.get("host_intro", ""))
		if _powered_on and _captions_enabled and not intro_raw.is_empty():
			_host_intro_label.visible = true
			_host_intro_label.text = _clamp_caption(intro_raw, MAX_CAPTION_CHARS)
		else:
			_host_intro_label.visible = false
			_host_intro_label.text = ""

	if _caption_label != null:
		if not _powered_on:
			_caption_label.text = "收音机已关机"
			_caption_label.add_theme_color_override("font_color", COLOR_CAPTION_MUTED)
		elif not _captions_enabled:
			_caption_label.text = "广播进行中 · 字幕已关" if is_playing() else "已调至当前频道"
			_caption_label.add_theme_color_override("font_color", COLOR_CAPTION_MUTED)
		else:
			_caption_label.text = get_current_caption()
			_caption_label.add_theme_color_override("font_color", COLOR_CAPTION_TEXT)

	if _power_button != null:
		_power_button.text = "电源 · 开" if _powered_on else "电源 · 关"
		_style_tactile_button(_power_button, _powered_on, true)
	if _play_button != null:
		_play_button.text = "暂停广播" if is_playing() else "收听广播"
		_style_tactile_button(_play_button, is_playing(), false)
	if _next_segment_button != null:
		_next_segment_button.text = "下一段"
		_next_segment_button.disabled = allowed.size() <= 1
		_style_tactile_button(_next_segment_button, false, false)


# =============================================================================
# Data Normalization & Built-In Defaults
# =============================================================================

func _build_default_stations() -> Array[Dictionary]:
	var defaults: Array[Dictionary] = [
		{
			"channel_id": "channel_03_youth_and_commute",
			"frequency_mhz": 88.6,
			"station_name": "末班车与青春",
			"display_name": "末班车与青春",
			"badge": "少年 · 末班车",
			"mood": "末班车耳机余温与放学晚风",
			"segments": [
				{
					"segment_id": "default_886_01",
					"target_ogg_path": "res://assets/audio/voices/beds/02_teen/teen_female_015.ogg",
					"age_group": "02_teen",
					"region": "少年电台",
					"duration_sec": 4.2,
					"host_intro": "八点半的末班车刚过路口。",
					"display_caption": "车窗雾气擦开，街灯一路向后跑。",
					"family_boundary_safe": true,
				},
				{
					"segment_id": "default_886_02",
					"target_ogg_path": "res://assets/audio/voices/beds/01_child/child_male_001.ogg",
					"age_group": "01_child",
					"region": "童声连线",
					"duration_sec": 3.8,
					"host_intro": "放学路口的烤红薯摊还亮着。",
					"display_caption": "书包里多带了半块温热的饼。",
					"family_boundary_safe": true,
				},
			],
		},
		{
			"channel_id": "channel_01_late_night_stories",
			"frequency_mhz": 93.4,
			"station_name": "深夜暖光台",
			"display_name": "深夜暖光台",
			"badge": "青年 · 深夜连线",
			"mood": "雨夜书桌旁不催人的电台陪伴",
			"segments": [
				{
					"segment_id": "default_934_01",
					"target_ogg_path": "res://assets/audio/voices/beds/03_young_adult/young_female_140.ogg",
					"age_group": "03_young_adult",
					"region": "普通话",
					"duration_sec": 4.5,
					"host_intro": "零点前十分钟，给还没睡的你。",
					"display_caption": "今晚不用再撑着，先喝口热水吧。",
					"family_boundary_safe": true,
				},
				{
					"segment_id": "default_934_02",
					"target_ogg_path": "res://assets/audio/voices/beds/04_adult/adult_male_002.ogg",
					"age_group": "04_adult",
					"region": "普通话",
					"duration_sec": 4.1,
					"host_intro": "便利店夜班听众点了一段雨声。",
					"display_caption": "雨下大时，路灯照得台阶很清楚。",
					"family_boundary_safe": true,
				},
			],
		},
		{
			"channel_id": "channel_02_cantonese_old_street",
			"frequency_mhz": 98.2,
			"station_name": "粤语旧街夜话",
			"display_name": "粤语旧街夜话",
			"badge": "粤语 · 旧街夜声",
			"mood": "茶室雨夜与骑楼街坊旧声",
			"segments": [
				{
					"segment_id": "default_982_01",
					"target_ogg_path": "res://assets/audio/voices/beds/07_cantonese/yue_female_004.ogg",
					"age_group": "07_cantonese",
					"region": "粤语",
					"duration_sec": 3.6,
					"host_intro": "巷尾茶室仲亮灯，厨房留咗碗汤。",
					"display_caption": "到时需要帮手就出声。",
					"family_boundary_safe": true,
				},
				{
					"segment_id": "default_982_02",
					"target_ogg_path": "res://assets/audio/voices/beds/07_cantonese/yue_male_005.ogg",
					"age_group": "07_cantonese",
					"region": "粤语",
					"duration_sec": 4.0,
					"host_intro": "雨打骑楼，街坊顺口问候一句。",
					"display_caption": "落雨路滑，慢慢行唔使急。",
					"family_boundary_safe": true,
				},
			],
		},
		{
			"channel_id": "channel_04_elders_morning_market",
			"frequency_mhz": 103.8,
			"station_name": "晨光长辈电台",
			"display_name": "晨光长辈电台",
			"badge": "长辈 · 晨光早市",
			"mood": "清晨菜场烟火与不催人的慢声细语",
			"segments": [
				{
					"segment_id": "default_1038_01",
					"target_ogg_path": "res://assets/audio/voices/beds/06_elderly/elderly_female_001.ogg",
					"age_group": "06_elderly",
					"region": "普通话",
					"duration_sec": 4.0,
					"host_intro": "水果摊老板娘顺口递来一颗柚子。",
					"display_caption": "柚子皮别扔，用处多着呢。",
					"family_boundary_safe": true,
				},
				{
					"segment_id": "default_1038_02",
					"target_ogg_path": "res://assets/audio/voices/beds/05_middle_aged/middle_male_004.ogg",
					"age_group": "05_middle_aged",
					"region": "普通话",
					"duration_sec": 4.3,
					"host_intro": "七点整天气预报连线。",
					"display_caption": "今儿会下雨吗，出门记得带伞。",
					"family_boundary_safe": true,
				},
			],
		},
	]
	return defaults


func _normalize_channel_dict(raw: Dictionary, force_special: bool = false) -> Dictionary:
	var cid: String = String(raw.get("channel_id", raw.get("broadcast_id", raw.get("program_id", raw.get("id", "")))))
	var freq: float = float(raw.get("frequency_mhz", 95.6 if force_special else 93.4))
	var raw_name: String = String(raw.get("station_name", raw.get("title", raw.get("program_name", "")))).strip_edges()
	var clean_name: String = _strip_fm_prefix(raw_name)
	if clean_name.is_empty():
		clean_name = "深夜特辑" if force_special else "深夜电台"
	var mood: String = String(raw.get("mood", "")).strip_edges()
	var desc_text: String = String(raw.get("description", raw.get("summary", ""))).strip_edges()
	if mood.is_empty() or (_is_ascii_only(mood) and mood.contains("_")):
		mood = desc_text if not desc_text.is_empty() else ("深夜特别节目" if force_special else "雨夜电台微暖陪伴")
	var segs_out: Array[Dictionary] = []
	var raw_segs: Variant = raw.get("segments", raw.get("episodes", raw.get("beats", raw.get("lines", []))))
	if raw_segs is Array:
		var seg_arr: Array = raw_segs as Array
		for s_var: Variant in seg_arr:
			if not (s_var is Dictionary):
				continue
			var s_dict: Dictionary = s_var as Dictionary
			var ogg: String = String(s_dict.get("target_ogg_path", s_dict.get("ogg_path", s_dict.get("voice_ogg_path", s_dict.get("audio_path", "")))))
			if ogg.is_empty():
				ogg = "res://assets/audio/voices/beds/03_young_adult/young_female_140.ogg"
			var raw_cap: String = String(s_dict.get("display_caption", s_dict.get("caption", s_dict.get("line_text", s_dict.get("subtitle", s_dict.get("text", ""))))))
			var cap: String = _clamp_caption(raw_cap, MAX_CAPTION_CHARS)
			var raw_intro: String = String(s_dict.get("host_intro", s_dict.get("intro", s_dict.get("speaker_note", ""))))
			var intro: String = _clamp_caption(raw_intro, MAX_CAPTION_CHARS)
			var safe_flag: bool = bool(s_dict.get("family_boundary_safe", s_dict.get("boundary_safe", true)))
			segs_out.append({
				"segment_id": String(s_dict.get("segment_id", s_dict.get("beat_id", s_dict.get("id", "")))),
				"target_ogg_path": ogg,
				"age_group": String(s_dict.get("age_group", "")),
				"region": String(s_dict.get("region", "")),
				"duration_sec": float(s_dict.get("duration_sec", 4.0)),
				"host_intro": intro,
				"display_caption": cap,
				"boundary_alt_caption": _clamp_caption(String(s_dict.get("boundary_alt_caption", s_dict.get("boundary_alt_text", ""))), MAX_CAPTION_CHARS),
				"family_boundary_safe": safe_flag,
			})
	var is_sp: bool = force_special or bool(raw.get("is_special", false)) or String(raw.get("program_type", "")) == "special"
	var badge: String = String(raw.get("badge", ""))
	if badge.is_empty():
		if is_sp:
			badge = "深夜特辑"
		elif not segs_out.is_empty():
			var first_age: String = _age_group_label(String(segs_out[0].get("age_group", "")))
			var first_reg: String = _short_region_label(String(segs_out[0].get("region", "")))
			if not first_age.is_empty() and not first_reg.is_empty() and first_age != first_reg:
				badge = "%s · %s" % [first_age, first_reg]
			elif not first_age.is_empty():
				badge = first_age
			else:
				badge = "深夜电台"
		else:
			badge = "深夜电台"
	return {
		"channel_id": cid,
		"frequency_mhz": freq,
		"station_name": raw_name,
		"display_name": clean_name,
		"badge": badge,
		"mood": mood,
		"is_special": is_sp,
		"segments": segs_out,
	}


func _unpack_special_broadcast_file(data: Dictionary, fallback_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pack_var: Variant = data.get("broadcasts", data.get("programs", data.get("channels", null)))
	if pack_var is Array:
		var pack_arr: Array = pack_var as Array
		for i: int in range(pack_arr.size()):
			var entry_v: Variant = pack_arr[i]
			if entry_v is Dictionary:
				var entry: Dictionary = (entry_v as Dictionary).duplicate(true)
				if not entry.has("channel_id") and not entry.has("broadcast_id") and not entry.has("program_id"):
					entry["channel_id"] = "%s_%02d" % [fallback_id, i + 1]
				entry["is_special"] = true
				out.append(entry)
		return out
	var single: Dictionary = data.duplicate(true)
	if not single.has("channel_id") and not single.has("broadcast_id") and not single.has("program_id"):
		single["channel_id"] = fallback_id
	single["is_special"] = true
	out.append(single)
	return out


func _get_active_program() -> Dictionary:
	if is_special_broadcast_active():
		return _special_broadcasts[_active_special_index]
	if _stations.is_empty():
		return {}
	return _stations[_current_station_index]


func _rebuild_special_broadcast_buttons() -> void:
	if _special_row == null:
		return
	for old_btn: Button in _special_buttons:
		if is_instance_valid(old_btn):
			old_btn.queue_free()
	_special_buttons.clear()
	_special_row.visible = not _special_broadcasts.is_empty()
	if _special_broadcasts.is_empty():
		return
	for i: int in range(_special_broadcasts.size()):
		var sp: Dictionary = _special_broadcasts[i]
		var btn := Button.new()
		btn.name = "SpecialBroadcast_%d" % i
		btn.text = _clamp_caption(String(sp.get("display_name", "特别节目")), 8)
		btn.tooltip_text = String(sp.get("display_name", "深夜特别节目"))
		btn.focus_mode = Control.FOCUS_ALL
		btn.clip_text = true
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(72.0, 30.0)
		btn.pressed.connect(_on_special_broadcast_pressed.bind(i))
		_special_row.add_child(btn)
		_special_buttons.append(btn)
	_apply_typography()


func _on_special_broadcast_pressed(index: int) -> void:
	select_special_broadcast_by_index(index, true)


func _get_allowed_segments(station: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var raw_segs: Variant = station.get("segments", [])
	if not (raw_segs is Array):
		return out
	var seg_arr: Array = raw_segs as Array
	for item: Variant in seg_arr:
		if not (item is Dictionary):
			continue
		var seg: Dictionary = item as Dictionary
		if not _family_boundary_locked:
			out.append(seg)
			continue
		if _is_segment_boundary_safe(seg):
			out.append(seg)
		else:
			var alt_cap: String = String(seg.get("boundary_alt_caption", ""))
			if not alt_cap.is_empty():
				var copy: Dictionary = seg.duplicate(true)
				copy["display_caption"] = _clamp_caption(alt_cap, MAX_CAPTION_CHARS)
				out.append(copy)
	if out.is_empty() and not seg_arr.is_empty():
		## Safe calm fallback if every segment were ever marked restricted.
		out.append({
			"segment_id": "boundary_safe_fallback",
			"target_ogg_path": "res://assets/audio/voices/beds/03_young_adult/young_female_140.ogg",
			"age_group": "03_young_adult",
			"region": "普通话",
			"duration_sec": 4.0,
			"host_intro": "雨夜电台信号稳定中。",
			"display_caption": "夜雨轻落，先照顾好自己。",
			"family_boundary_safe": true,
		})
	return out


func _is_segment_boundary_safe(seg: Dictionary) -> bool:
	if not bool(seg.get("family_boundary_safe", true)):
		return false
	var cap: String = String(seg.get("display_caption", ""))
	var intro: String = String(seg.get("host_intro", ""))
	for term: String in BOUNDARY_FILTER_TERMS:
		if cap.contains(term) or intro.contains(term):
			return false
	return true


# =============================================================================
# Playback Emission & Guarded Hardware Audio
# =============================================================================

func _emit_current_segment_playback() -> void:
	if not _powered_on or _stations.is_empty():
		return
	var seg: Dictionary = get_current_segment()
	var ogg_path: String = String(seg.get("target_ogg_path", ""))
	var caption: String = get_current_caption()
	var station_id: String = get_current_station_id()
	segment_playback_requested.emit(ogg_path, caption, station_id)


func _play_ui_sfx(ogg_path: String, volume_db: float) -> void:
	if not _can_emit_hardware_audio() or not is_inside_tree():
		return
	if not ResourceLoader.exists(ogg_path):
		return
	if _ui_sfx_player == null:
		_ui_sfx_player = AudioStreamPlayer.new()
		_ui_sfx_player.name = "RadioUiSfxPlayer"
		if AudioServer.get_bus_index(CANONICAL_UI_BUS) >= 0:
			_ui_sfx_player.bus = CANONICAL_UI_BUS
		add_child(_ui_sfx_player)
	var stream: AudioStream = null
	if ogg_path == SFX_RADIO_TUNE_PATH:
		if _sfx_tune_stream == null:
			var res_t: Resource = ResourceLoader.load(ogg_path)
			if res_t is AudioStream:
				_sfx_tune_stream = res_t as AudioStream
		stream = _sfx_tune_stream
	elif ogg_path == SFX_SWITCH_CLICK_PATH:
		if _sfx_click_stream == null:
			var res_c: Resource = ResourceLoader.load(ogg_path)
			if res_c is AudioStream:
				_sfx_click_stream = res_c as AudioStream
		stream = _sfx_click_stream
	if stream == null:
		return
	_ui_sfx_player.stop()
	_ui_sfx_player.stream = stream
	_ui_sfx_player.volume_db = volume_db
	_ui_sfx_player.play()


static func _can_emit_hardware_audio() -> bool:
	return AudioServer.get_driver_name() != "Dummy" or not Engine.get_write_movie_path().is_empty()


# =============================================================================
# Internal Event Handlers & Helpers
# =============================================================================

func _on_backdrop_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			close_radio()


func _on_dial_frequency_picked(freq_mhz: float) -> void:
	tune_to_frequency(freq_mhz, true)


func _on_freq_slider_changed(val: float) -> void:
	if _syncing_slider:
		return
	select_station_by_index(roundi(val), true)


func _on_station_preset_pressed(index: int) -> void:
	select_station_by_index(index, true)


func _on_prev_station_pressed() -> void:
	step_station(-1, true)


func _on_next_station_pressed() -> void:
	step_station(1, true)


func _on_viewport_resized() -> void:
	_apply_viewport_fit()


func _finish_close() -> void:
	_hide_immediately()
	radio_closed.emit()


func _hide_immediately() -> void:
	visible = false
	modulate.a = 1.0
	_is_open = false
	set_process(false)
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	if _backdrop != null:
		_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _grab_initial_focus() -> void:
	if not is_inside_tree():
		return
	if _powered_on and _play_button != null:
		_play_button.grab_focus()
	elif _power_button != null:
		_power_button.grab_focus()


func _refresh_process_gate() -> void:
	var need_proc: bool = _is_open and visible and (_needle_animating or (_powered_on and _is_playing and not _reduced_motion))
	set_process(need_proc)


func _kill_open_tween() -> void:
	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()
	_open_tween = null


func _find_station_index_by_freq(freq_mhz: float) -> int:
	if _stations.is_empty():
		return 0
	var best_idx: int = 0
	var best_dist: float = INF
	for i: int in range(_stations.size()):
		var st_freq: float = float(_stations[i].get("frequency_mhz", 93.4))
		var dist: float = absf(st_freq - freq_mhz)
		if dist < best_dist:
			best_dist = dist
			best_idx = i
	return best_idx


static func _compare_stations_by_freq(a: Dictionary, b: Dictionary) -> bool:
	return float(a.get("frequency_mhz", 93.4)) < float(b.get("frequency_mhz", 93.4))


static func _is_ascii_only(s: String) -> bool:
	for i: int in range(s.length()):
		if s.unicode_at(i) > 127:
			return false
	return true


static func _strip_fm_prefix(raw_name: String) -> String:
	var s: String = raw_name.strip_edges()
	if s.begins_with("FM ") or s.begins_with("fm "):
		var first_space: int = s.find(" ")
		if first_space >= 0:
			var rest: String = s.substr(first_space + 1).strip_edges()
			var second_space: int = rest.find(" ")
			if second_space >= 0:
				return rest.substr(second_space + 1).strip_edges()
	return s


static func _age_group_label(age_group: String) -> String:
	if AGE_GROUP_LABELS.has(age_group):
		return AGE_GROUP_LABELS[age_group]
	return ""


static func _short_region_label(raw_region: String) -> String:
	var s: String = raw_region.strip_edges()
	if s.is_empty():
		return ""
	var paren_idx: int = s.find("（")
	if paren_idx > 0:
		return s.substr(0, paren_idx)
	var ascii_paren: int = s.find("(")
	if ascii_paren > 0:
		return s.substr(0, ascii_paren).strip_edges()
	if s.length() > 6:
		return s.substr(0, 6)
	return s


static func _clamp_caption(raw: String, max_chars: int = MAX_CAPTION_CHARS) -> String:
	var clean: String = raw.replace("\r", " ").replace("\n", " ").replace("\t", " ").strip_edges()
	while clean.contains("  "):
		clean = clean.replace("  ", " ")
	if clean.length() <= max_chars:
		return clean
	var best_cut: int = -1
	for i: int in range(mini(max_chars, clean.length()) - 1, 8, -1):
		var ch: String = clean.substr(i, 1)
		if CLAUSE_BREAK_CHARS.contains(ch):
			best_cut = i + 1
			break
	if best_cut > 0 and best_cut <= max_chars:
		return clean.substr(0, best_cut).strip_edges()
	return clean.substr(0, max_chars).strip_edges()


func _make_box_style(
	bg: Color,
	border: Color,
	border_w: int,
	radius: int,
	pad_l: int,
	pad_t: int,
	pad_r: int,
	pad_b: int
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_top = border_w
	sb.border_width_right = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = float(pad_l)
	sb.content_margin_top = float(pad_t)
	sb.content_margin_right = float(pad_r)
	sb.content_margin_bottom = float(pad_b)
	return sb


func _style_tactile_button(btn: Button, active: bool, amber_accent: bool = false) -> void:
	var active_bg: Color = COLOR_BTN_AMBER_ACTIVE if amber_accent else COLOR_BTN_SAGE_ACTIVE
	var bg_normal: Color = active_bg if active else COLOR_BTN_CREAM
	var bg_hover: Color = active_bg.lightened(0.08) if active else COLOR_BTN_CREAM_HOVER
	var text_col: Color = COLOR_CAPTION_TEXT if active else COLOR_INK_DARK
	var border_col: Color = COLOR_AMBER_GLOW if active else COLOR_CASING_SAGE
	btn.add_theme_stylebox_override("normal", _make_box_style(bg_normal, border_col, 1, 8, 10, 6, 10, 6))
	btn.add_theme_stylebox_override("hover", _make_box_style(bg_hover, COLOR_BRASS_TRIM, 2, 8, 10, 6, 10, 6))
	btn.add_theme_stylebox_override("pressed", _make_box_style(bg_hover.darkened(0.06), COLOR_AMBER_GLOW, 2, 8, 10, 6, 10, 6))
	btn.add_theme_stylebox_override("focus", _make_box_style(bg_hover, COLOR_AMBER_GLOW, 2, 8, 10, 6, 10, 6))
	btn.add_theme_stylebox_override("disabled", _make_box_style(COLOR_FACEPLATE_INNER, COLOR_CASING_SAGE, 1, 8, 10, 6, 10, 6))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_focus_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_disabled_color", COLOR_INK_MUTED)


# =============================================================================
# Custom-Drawn Vintage Tactile Sub-Widgets
# =============================================================================

class _RadioLedDot extends Control:
	var _powered: bool = true
	var _playing: bool = false

	func set_lit(powered: bool, playing: bool) -> void:
		if _powered == powered and _playing == playing:
			return
		_powered = powered
		_playing = playing
		queue_redraw()

	func _draw() -> void:
		var center: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.38
		if _powered:
			var glow_a: float = 0.38 if _playing else 0.22
			draw_circle(center, r * 1.45, Color(0.984, 0.690, 0.255, glow_a))
			draw_circle(center, r, Color(0.984, 0.690, 0.255, 1.0))
			draw_circle(center - Vector2(r * 0.25, r * 0.25), r * 0.28, Color(1.0, 0.96, 0.84, 0.85))
		else:
			draw_circle(center, r, Color(0.369, 0.361, 0.337, 1.0))


class _RadioSpeakerGrille extends Control:
	var _powered: bool = true
	var _playing: bool = false
	var _phase: float = 0.0
	var _reduced_motion: bool = false

	func set_visual_state(powered: bool, playing: bool, phase: float, reduced_motion: bool) -> void:
		_powered = powered
		_playing = playing
		_phase = phase
		_reduced_motion = reduced_motion
		queue_redraw()

	func _draw() -> void:
		var cols: int = 11
		var rows: int = 5
		var pad_x: float = 10.0
		var pad_y: float = 10.0
		var usable_w: float = maxf(8.0, size.x - pad_x * 2.0)
		var usable_h: float = maxf(8.0, size.y - pad_y * 2.0)
		var step_x: float = usable_w / float(maxi(1, cols - 1))
		var step_y: float = usable_h / float(maxi(1, rows - 1))
		var base_r: float = clampf(minf(step_x, step_y) * 0.24, 1.8, 3.4)
		var center_col: float = float(cols - 1) * 0.5
		for row: int in range(rows):
			for col: int in range(cols):
				var pos := Vector2(pad_x + float(col) * step_x, pad_y + float(row) * step_y)
				var hole_col := Color(0.247, 0.294, 0.259, 0.88)
				var radius: float = base_r
				if _powered and _playing:
					var dist_c: float = absf(float(col) - center_col) / maxf(1.0, center_col)
					var wave: float = 0.5 if _reduced_motion else (0.5 + 0.5 * sin(_phase * 4.2 - dist_c * 3.1))
					hole_col = hole_col.lerp(Color(0.678, 0.490, 0.235, 0.95), wave * (1.0 - dist_c * 0.55) * 0.55)
					if not _reduced_motion:
						radius = base_r * (0.94 + 0.14 * wave)
				draw_circle(pos, radius, hole_col)


class _RadioDialScale extends Control:
	signal frequency_picked(freq_mhz: float)

	var _freq_mhz: float = 93.4
	var _powered: bool = true
	var _playing: bool = false
	var _reduced_motion: bool = false
	var _tap_only: bool = false
	var _dragging: bool = false
	var _station_freqs: PackedFloat32Array = PackedFloat32Array([88.6, 93.4, 98.2, 103.8])
	var _font: Font = null
	var _font_size: int = 12

	func set_station_frequencies(freqs: PackedFloat32Array) -> void:
		_station_freqs = freqs
		queue_redraw()

	func set_font(font: Font, font_size: int) -> void:
		_font = font
		_font_size = font_size
		queue_redraw()

	func set_tap_only(tap_only: bool) -> void:
		_tap_only = tap_only

	func set_dial_state(freq_mhz: float, powered: bool, playing: bool, reduced_motion: bool) -> void:
		_freq_mhz = clampf(freq_mhz, DIAL_MIN_MHZ, DIAL_MAX_MHZ)
		_powered = powered
		_playing = playing
		_reduced_motion = reduced_motion
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_dragging = not _tap_only
					_emit_freq_at_x(mb.position.x)
					accept_event()
				else:
					_dragging = false
		elif event is InputEventMouseMotion and _dragging and not _tap_only:
			var mm: InputEventMouseMotion = event as InputEventMouseMotion
			_emit_freq_at_x(mm.position.x)
			accept_event()

	func _emit_freq_at_x(x_pos: float) -> void:
		var pad_x: float = 20.0
		var usable_w: float = maxf(10.0, size.x - pad_x * 2.0)
		var t: float = clampf((x_pos - pad_x) / usable_w, 0.0, 1.0)
		var picked_mhz: float = lerpf(DIAL_MIN_MHZ, DIAL_MAX_MHZ, t)
		frequency_picked.emit(picked_mhz)

	func _freq_to_x(freq: float) -> float:
		var pad_x: float = 20.0
		var usable_w: float = maxf(10.0, size.x - pad_x * 2.0)
		var t: float = clampf((freq - DIAL_MIN_MHZ) / (DIAL_MAX_MHZ - DIAL_MIN_MHZ), 0.0, 1.0)
		return pad_x + t * usable_w

	func _draw() -> void:
		var bg_col: Color = COLOR_DIAL_GLASS_ON if _powered else COLOR_DIAL_GLASS_OFF
		draw_rect(Rect2(Vector2.ZERO, size), bg_col, true)

		## Subtle warm backlight glow when powered on
		if _powered:
			var glow_alpha: float = 0.14 if _playing else 0.08
			draw_rect(Rect2(Vector2(2.0, 2.0), Vector2(maxf(0.0, size.x - 4.0), size.y * 0.48)), Color(0.984, 0.722, 0.329, glow_alpha), true)

		var baseline_y: float = size.y * 0.54
		var track_col: Color = Color(0.796, 0.761, 0.678, 0.55 if _powered else 0.28)
		draw_line(Vector2(18.0, baseline_y), Vector2(maxf(18.0, size.x - 18.0), baseline_y), track_col, 1.5)

		## Minor MHz ticks (86..108)
		for mhz_i: int in range(86, 109):
			var tx: float = _freq_to_x(float(mhz_i))
			var is_major: bool = (mhz_i % 2 == 0)
			var tick_h: float = 9.0 if is_major else 5.0
			var tick_col: Color = Color(0.847, 0.816, 0.737, 0.55 if _powered else 0.25)
			draw_line(Vector2(tx, baseline_y - tick_h), Vector2(tx, baseline_y + 2.0), tick_col, 1.2)

		## Station markers & frequency labels (overlap-safe for 4 or 6+ channels)
		var last_lbl_x: float = -1000.0
		for st_freq: float in _station_freqs:
			var sx: float = _freq_to_x(st_freq)
			var near_needle: bool = absf(st_freq - _freq_mhz) < 0.6
			var marker_col: Color = COLOR_AMBER_GLOW if (_powered and near_needle) else Color(0.922, 0.882, 0.788, 0.85 if _powered else 0.42)
			draw_circle(Vector2(sx, baseline_y), 3.6 if near_needle else 2.8, marker_col)
			if _font != null and (near_needle or (sx - last_lbl_x) >= 34.0):
				var lbl: String = "%.1f" % st_freq
				var lbl_pos := Vector2(sx - 18.0, size.y - 6.0)
				draw_string(_font, lbl_pos, lbl, HORIZONTAL_ALIGNMENT_CENTER, 36.0, _font_size, marker_col)
				last_lbl_x = sx

		## Glowing amber tuning needle
		var nx: float = _freq_to_x(_freq_mhz)
		if _powered:
			var halo_w: float = 10.0 if _playing else 7.0
			draw_rect(Rect2(Vector2(nx - halo_w * 0.5, 4.0), Vector2(halo_w, maxf(4.0, size.y - 8.0))), Color(0.984, 0.690, 0.255, 0.22), true)
			draw_line(Vector2(nx, 4.0), Vector2(nx, size.y - 4.0), COLOR_AMBER_GLOW, 2.8)
			draw_circle(Vector2(nx, 8.0), 3.8, Color(1.0, 0.898, 0.667, 0.95))
		else:
			draw_line(Vector2(nx, 6.0), Vector2(nx, size.y - 6.0), Color(0.620, 0.565, 0.478, 0.65), 2.0)
