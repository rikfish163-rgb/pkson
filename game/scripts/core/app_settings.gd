extends Node

## Autoload #1: AppSettings (no class_name to avoid colliding with the autoload singleton).
## Persists user audio, subtitle, accessibility, and opt-in microphone preferences
## to user://settings.json atomically (.tmp -> rename_absolute), separate from story slots.

signal settings_updated(snapshot: Dictionary)

const SETTINGS_PATH: String = "user://settings.json"
const SCHEMA_VERSION: int = 1
const MIN_FONT_SCALE: float = 1.0
const MAX_FONT_SCALE: float = 1.35
const VOICE_DIEGETIC_GAP_DB: float = 1.5

var _values: Dictionary[String, Variant] = {
	"master_linear": 1.0,
	"music_linear": 0.85,
	"ambience_linear": 0.85,
	"sfx_linear": 0.90,
	"voice_linear": 1.0,
	"ui_linear": 0.85,
	"mic_enabled": false,
	"mic_forced_unavailable": true,
	"tap_replace_drag": false,
	"reduced_motion": false,
	"captions_enabled": true,
	"font_scale": 1.0,
	"render_tier_override": -1,
	"fullscreen": false,
}
var _memory_only: bool = false
var _headless: bool = false
var _read_only: bool = false
var _last_load_status: String = "fresh"


func _ready() -> void:
	_headless = DisplayServer.get_name() == "headless"
	var args: PackedStringArray = OS.get_cmdline_args()
	args.append_array(OS.get_cmdline_user_args())
	_memory_only = ("--memory-only" in args) or ("--smoke-test" in args)
	if not _memory_only:
		_load_from_disk()
	_apply_cmdline_overrides(args)
	_apply_audio_buses()


func snapshot() -> Dictionary:
	return _values.duplicate(true)


func apply_patch(patch: Dictionary) -> void:
	if patch.is_empty():
		return
	var changed: bool = false
	for raw_key: Variant in patch.keys():
		var key: String = str(raw_key)
		if not _values.has(key):
			continue
		var sanitized: Variant = _sanitize_value(key, patch[raw_key])
		if _values[key] != sanitized:
			_values[key] = sanitized
			changed = true
	if not changed:
		return
	_apply_audio_buses()
	_apply_window_mode()
	if not _memory_only:
		_save_to_disk()
	settings_updated.emit(snapshot())


func prepare_shutdown() -> void:
	if not _memory_only:
		_save_to_disk()


func _exit_tree() -> void:
	prepare_shutdown()


func set_memory_only(enabled: bool) -> void:
	_memory_only = enabled


func is_memory_only() -> bool:
	return _memory_only


func is_read_only() -> bool:
	return _read_only


func last_load_status() -> String:
	return _last_load_status


func set_force_mic_unavailable(_forced: bool) -> void:
	apply_patch({"mic_enabled": false, "mic_forced_unavailable": true})


func is_mic_effectively_enabled() -> bool:
	return false


func toggle_captions() -> void:
	var cur: bool = bool(_values.get("captions_enabled", true))
	apply_patch({"captions_enabled": not cur})


func get_bool(key: String, default_value: bool = false) -> bool:
	if not _values.has(key):
		return default_value
	return bool(_values[key])


func get_float(key: String, default_value: float = 0.0) -> float:
	if not _values.has(key):
		return default_value
	return float(_values[key])


func get_int(key: String, default_value: int = 0) -> int:
	if not _values.has(key):
		return default_value
	return int(_values[key])


func _apply_cmdline_overrides(args: PackedStringArray) -> void:
	var i: int = 0
	while i < args.size():
		var arg: String = args[i]
		if arg == "--force-mic-unavailable":
			_values["mic_forced_unavailable"] = true
		elif arg == "--reduced-motion":
			_values["reduced_motion"] = true
		elif arg == "--tap-replace-drag":
			_values["tap_replace_drag"] = true
		elif arg == "--font-scale" and i + 1 < args.size():
			_values["font_scale"] = _sanitize_value("font_scale", float(args[i + 1]))
			i += 1
		elif arg.begins_with("--font-scale="):
			var val_str: String = arg.substr("--font-scale=".length())
			_values["font_scale"] = _sanitize_value("font_scale", float(val_str))
		i += 1
	# v9 policy: hardware mic capture is permanently disabled.
	_values["mic_enabled"] = false
	_values["mic_forced_unavailable"] = true


func _sanitize_value(key: String, raw: Variant) -> Variant:
	if key == "mic_enabled":
		return false
	if key == "mic_forced_unavailable":
		return true
	if key.ends_with("_linear"):
		var v: float = float(raw)
		if is_nan(v) or is_inf(v):
			return 0.85
		return clampf(v, 0.0, 1.0)
	if key == "font_scale":
		var fs: float = float(raw)
		if is_nan(fs) or is_inf(fs):
			return 1.0
		return clampf(fs, MIN_FONT_SCALE, MAX_FONT_SCALE)
	if key == "render_tier_override":
		return clampi(int(raw), -1, 2)
	return bool(raw)


func _apply_audio_buses() -> void:
	_set_bus_linear(AudioBusNames.MASTER, float(_values["master_linear"]), 0.0)
	_set_bus_linear(AudioBusNames.MUSIC, float(_values["music_linear"]), -8.0)
	_set_bus_linear(AudioBusNames.AMBIENCE, float(_values["ambience_linear"]), -10.0)
	_set_bus_linear(AudioBusNames.SFX, float(_values["sfx_linear"]), -2.0)
	var voice_lin: float = float(_values["voice_linear"])
	_set_bus_linear(AudioBusNames.VOICE_CLOSE, voice_lin, -1.5)
	_set_bus_linear(AudioBusNames.VOICE_DIEGETIC, voice_lin, -1.5 - VOICE_DIEGETIC_GAP_DB)
	_set_bus_linear(AudioBusNames.UI, float(_values["ui_linear"]), -6.0)
	var mic_idx: int = AudioServer.get_bus_index(AudioBusNames.MIC_CAPTURE)
	if mic_idx >= 0:
		AudioServer.set_bus_mute(mic_idx, true)


func _set_bus_linear(bus_name: StringName, slider_01: float, base_db: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var clamped: float = clampf(slider_01, 0.0, 1.0)
	if clamped <= 0.0001:
		AudioServer.set_bus_mute(idx, true)
		return
	AudioServer.set_bus_mute(idx, false)
	var curved: float = clamped * clamped
	var target_db: float = base_db + linear_to_db(curved)
	AudioServer.set_bus_volume_db(idx, target_db)


func _apply_window_mode() -> void:
	if _headless:
		return
	var want_full: bool = bool(_values.get("fullscreen", false))
	var current_mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	if want_full and current_mode != DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not want_full and current_mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func _load_from_disk() -> void:
	_read_only = false
	var primary_path: String = SETTINGS_PATH
	var tmp_path: String = SETTINGS_PATH + ".tmp"
	var bak_path: String = SETTINGS_PATH + ".bak"

	var candidates: Array[Dictionary] = [
		{"path": primary_path, "status": "loaded"},
		{"path": tmp_path, "status": "recovered_tmp"},
		{"path": bak_path, "status": "recovered_bak"},
	]
	for cand: Dictionary in candidates:
		var path: String = String(cand["path"])
		if not FileAccess.file_exists(path):
			continue
		var txt: String = FileAccess.get_file_as_string(path)
		if txt.is_empty():
			continue
		var parser: JSON = JSON.new()
		if parser.parse(txt) != OK or not (parser.data is Dictionary):
			continue
		var data: Dictionary = parser.data as Dictionary
		var ver: int = int(data.get("schema_version", 0))
		if ver > SCHEMA_VERSION:
			_read_only = true
			_last_load_status = "future_readonly"
		elif ver < SCHEMA_VERSION:
			_last_load_status = "migrated"
		else:
			_last_load_status = String(cand["status"])
		for key: String in _values.keys():
			if key == "mic_forced_unavailable" or key == "mic_enabled":
				continue
			if data.has(key):
				_values[key] = _sanitize_value(key, data[key])
		# Always normalize legacy saves to zero-mic mode.
		_values["mic_enabled"] = false
		_values["mic_forced_unavailable"] = true
		return
	_values["mic_enabled"] = false
	_values["mic_forced_unavailable"] = true
	_last_load_status = "fresh"


func _save_to_disk() -> void:
	if _read_only:
		return
	var out: Dictionary[String, Variant] = _values.duplicate(true)
	out["schema_version"] = SCHEMA_VERSION
	# v9 policy: always persist zero-mic flags.
	out["mic_enabled"] = false
	out["mic_forced_unavailable"] = true
	var tmp_path: String = SETTINGS_PATH + ".tmp"
	var bak_path: String = SETTINGS_PATH + ".bak"
	var f: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(out, "\t"))
	f.flush()
	var write_err: Error = f.get_error()
	f.close()
	var tmp_abs: String = ProjectSettings.globalize_path(tmp_path)
	var dst_abs: String = ProjectSettings.globalize_path(SETTINGS_PATH)
	var bak_abs: String = ProjectSettings.globalize_path(bak_path)
	if write_err == OK:
		if FileAccess.file_exists(SETTINGS_PATH):
			var prev_txt: String = FileAccess.get_file_as_string(SETTINGS_PATH)
			var prev_parser := JSON.new()
			if prev_parser.parse(prev_txt) == OK and prev_parser.data is Dictionary:
				DirAccess.copy_absolute(dst_abs, bak_abs)
		var rename_err: Error = DirAccess.rename_absolute(tmp_abs, dst_abs)
		if rename_err != OK:
			DirAccess.remove_absolute(tmp_abs)
	else:
		DirAccess.remove_absolute(tmp_abs)
