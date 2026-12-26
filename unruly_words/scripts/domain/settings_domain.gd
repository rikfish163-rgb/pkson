class_name SettingsDomain
extends RefCounted
## Hardware/accessibility settings (settings.json). Unknown keys rejected.

const SCHEMA_VERSION := 1
const FILE_NAME := "settings.json"
const FONT_SCALES := [1.0, 1.2, 1.35]
const DEFAULTS := {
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
const MIN_DB := -80.0
const MAX_DB := 6.0

var _path: String
var _memory_only: bool
var _data: Dictionary = {}


func _init(base_dir: String = "user://", memory_only: bool = false) -> void:
	_memory_only = memory_only
	_path = base_dir.path_join(FILE_NAME)
	_data = DEFAULTS.duplicate(true)


func get_all() -> Dictionary:
	return _data.duplicate(true)


func get_setting(key: String, default_value: Variant = null) -> Variant:
	return _data.get(key, default_value)


func get_font_scale() -> float:
	return float(_data["font_scale"])


func is_reconcile_blocked() -> bool:
	return bool(_data["do_not_prompt_reconcile"])


## Returns normalized value via out param style: validates, returns OK and stores.
func set_setting(key: String, value: Variant) -> Error:
	var v: Variant = _normalize(key, value)
	if v == null:
		return ERR_INVALID_PARAMETER
	var next := _data.duplicate(true)
	next[key] = v
	return _commit(next)


static func _normalize(key: String, value: Variant) -> Variant:
	if not DEFAULTS.has(key):
		return null
	var want: int = typeof(DEFAULTS[key])
	var t: int = typeof(value)
	if key == "font_scale":
		if t != TYPE_FLOAT and t != TYPE_INT:
			return null
		for s: float in FONT_SCALES:
			if is_equal_approx(s, float(value)):
				return s
		return null
	if want == TYPE_FLOAT:
		if t != TYPE_FLOAT and t != TYPE_INT:
			return null
		var f := float(value)
		if is_nan(f) or is_inf(f) or f < MIN_DB or f > MAX_DB:
			return null
		return f
	if t != want:
		return null
	return value


func load() -> Error:
	_data = DEFAULTS.duplicate(true)
	if _memory_only or not FileAccess.file_exists(_path):
		return OK
	var f := FileAccess.open(_path, FileAccess.READ)
	if f == null:
		return FileAccess.get_open_error()
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return ERR_PARSE_ERROR
	var d: Dictionary = parsed
	for k: String in d.keys():
		var v: Variant = _normalize(k, d[k])
		if v != null:
			_data[k] = v
	return OK


func save() -> Error:
	return _commit(_data)


func _commit(next: Dictionary) -> Error:
	if not _memory_only:
		var e := _atomic_write(_path, next)
		if e != OK:
			return e
	_data = next.duplicate(true)
	return OK


static func _atomic_write(path: String, d: Dictionary) -> Error:
	var out := d.duplicate(true)
	out["schema_version"] = SCHEMA_VERSION
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(out, "\t"))
	f.flush()
	f.close()
	var rf := FileAccess.open(tmp, FileAccess.READ)
	if rf == null:
		return ERR_FILE_CANT_OPEN
	var back: Variant = JSON.parse_string(rf.get_as_text())
	rf.close()
	if typeof(back) != TYPE_DICTIONARY:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
		return ERR_PARSE_ERROR
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))
