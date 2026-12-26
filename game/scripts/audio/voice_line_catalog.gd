class_name VoiceLineCatalog
extends RefCounted

## Pure RefCounted runtime voice catalog unifying:
##   1) res://data/audio/story_voice_bindings.json (60/60 spoken story beat bindings)
##   2) res://data/audio/hero_lines_manifest.json  (26 F5-TTS zero-shot real-human character lines)
##   3) res://data/audio/voice_manifest.json       (66 verified multi-age OGGs: 14 anchors, 35 beds, 17 direct)
## Stores ONLY lightweight JSON metadata and res:// paths — ZERO cached AudioStream objects —
## guaranteeing zero ObjectDB / Resource exit leaks.

const DEFAULT_VOICE_MANIFEST_PATH: String = "res://data/audio/voice_manifest.json"
const DEFAULT_HERO_LINES_PATH: String = "res://data/audio/hero_lines_manifest.json"
const DEFAULT_STORY_BINDINGS_PATH: String = "res://data/audio/story_voice_bindings.json"
const AMBIENT_BEDS_ONLY: bool = true
const F5_TTS_PATH_SEGMENT: String = "voices/lines/"

## Canonical scene_id -> Voice_Diegetic bed zones (01_CANONICAL_RECONCILIATION_LOCK.md §7.1).
const SCENE_TO_BED_ZONES: Dictionary[String, Array] = {
	"scene_00": ["balcony"],
	"scene_00_title_warm_window": ["balcony"],
	"scene_01": ["prologue_bus", "convenience_store"],
	"scene_01_rain_commute_store": ["prologue_bus", "convenience_store"],
	"scene_02": ["balcony"],
	"scene_02_apt_night_desk": ["balcony"],
	"scene_03": ["hallway", "awning"],
	"scene_03_hallway_outage_awning": ["hallway", "awning"],
	"scene_04": ["hallway", "breakfast_street"],
	"scene_04_dusk_doorway_kitchen": ["hallway", "breakfast_street"],
	"scene_05": ["morning", "breakfast_street"],
	"scene_05_morning_open_window": ["morning", "breakfast_street"],
	"prologue_bus": ["prologue_bus"],
	"convenience_store": ["convenience_store"],
	"balcony": ["balcony"],
	"hallway": ["hallway"],
	"awning": ["awning"],
	"breakfast_street": ["breakfast_street"],
	"morning": ["morning"],
}

## Canonical scene_id -> Ambience loop asset ID (01_CANONICAL_RECONCILIATION_LOCK.md §7.1).
const SCENE_TO_AMBIENCE_ID: Dictionary[String, String] = {
	"scene_00": "amb_rain_night",
	"scene_00_title_warm_window": "amb_rain_night",
	"scene_01": "amb_rain_night",
	"scene_01_rain_commute_store": "amb_rain_night",
	"scene_02": "amb_rain_night",
	"scene_02_apt_night_desk": "amb_rain_night",
	"scene_03": "amb_rain_night",
	"scene_03_hallway_outage_awning": "amb_rain_night",
	"scene_04": "amb_room_warm",
	"scene_04_dusk_doorway_kitchen": "amb_room_warm",
	"scene_05": "amb_morning_breeze",
	"scene_05_morning_open_window": "amb_morning_breeze",
	"prologue_bus": "amb_rain_night",
	"convenience_store": "amb_rain_night",
	"balcony": "amb_rain_night",
	"hallway": "amb_rain_night",
	"awning": "amb_rain_night",
	"dining_table": "amb_room_warm",
	"breakfast_street": "amb_morning_breeze",
	"morning": "amb_morning_breeze",
}

var _loaded: bool = false
var _family_boundary_locked: bool = false

## Story beat & cue bindings (story_voice_bindings.json)
var _bindings_by_beat: Dictionary[String, Dictionary] = {}
var _bindings_by_cue: Dictionary[String, Dictionary] = {}
var _extra_hero_by_key: Dictionary[String, Dictionary] = {}
var _mic_response_by_beat: Dictionary[String, Dictionary] = {}

## Hero bespoke lines (hero_lines_manifest.json)
var _hero_by_key: Dictionary[String, Dictionary] = {}
var _hero_entries: Array[Dictionary] = []

## Base 66-voice manifest (voice_manifest.json)
var _voice_by_cue: Dictionary[String, Dictionary] = {}
var _voice_by_branch: Dictionary[String, Dictionary] = {}
var _voice_by_voice_id: Dictionary[String, Dictionary] = {}
var _voices_by_age_group: Dictionary[String, Array] = {}
var _beds_by_zone: Dictionary[String, Array] = {}
var _all_beds: Array[Dictionary] = []
var _ambient_by_id: Dictionary[String, Dictionary] = {}
var _sfx_by_id: Dictionary[String, Dictionary] = {}


func load_all(
	voice_manifest_path: String = DEFAULT_VOICE_MANIFEST_PATH,
	hero_lines_path: String = DEFAULT_HERO_LINES_PATH,
	story_bindings_path: String = DEFAULT_STORY_BINDINGS_PATH
) -> bool:
	clear()
	var ok_voice: bool = load_voice_manifest(voice_manifest_path)
	var ok_hero: bool = false if AMBIENT_BEDS_ONLY else load_hero_lines_manifest(hero_lines_path)
	var ok_bindings: bool = load_story_voice_bindings(story_bindings_path)
	_loaded = ok_voice or ok_hero or ok_bindings
	return _loaded


func load_voice_manifest(path: String = DEFAULT_VOICE_MANIFEST_PATH) -> bool:
	var root: Dictionary = _read_json_dict(path)
	if root.is_empty():
		return false

	var voices_raw: Variant = root.get("voices", [])
	if voices_raw is Array:
		for item: Variant in (voices_raw as Array):
			if not (item is Dictionary):
				continue
			var entry: Dictionary = item as Dictionary
			var cid: String = String(entry.get("cue_id", ""))
			var branch: String = String(entry.get("speaker_branch_id", ""))
			var vid: String = String(entry.get("voice_id", ""))
			var cat: String = String(entry.get("category", ""))
			var zone: String = String(entry.get("scene_id", ""))
			var age_grp: String = String(entry.get("age_group", ""))

			if cid != "":
				_voice_by_cue[cid] = entry
			if branch != "" and (cat == "anchor" or not _voice_by_branch.has(branch)):
				_voice_by_branch[branch] = entry
			if vid != "" and not _voice_by_voice_id.has(vid):
				_voice_by_voice_id[vid] = entry
			if age_grp != "":
				if not _voices_by_age_group.has(age_grp):
					_voices_by_age_group[age_grp] = []
				var age_arr: Array = _voices_by_age_group[age_grp]
				age_arr.append(entry)
			if cat == "bed":
				_all_beds.append(entry)
				if zone != "":
					if not _beds_by_zone.has(zone):
						_beds_by_zone[zone] = []
					var zone_arr: Array = _beds_by_zone[zone]
					zone_arr.append(entry)

	var amb_raw: Variant = root.get("ambient_assets", [])
	if amb_raw is Array:
		for item: Variant in (amb_raw as Array):
			if not (item is Dictionary):
				continue
			var entry: Dictionary = item as Dictionary
			var aid: String = String(entry.get("asset_id", ""))
			if aid != "":
				_ambient_by_id[aid] = entry

	var sfx_raw: Variant = root.get("sfx_assets", [])
	if sfx_raw is Array:
		for item: Variant in (sfx_raw as Array):
			if not (item is Dictionary):
				continue
			var entry: Dictionary = item as Dictionary
			var sid: String = String(entry.get("asset_id", ""))
			if sid != "":
				_sfx_by_id[sid] = entry

	_loaded = true
	return true


func load_hero_lines_manifest(path: String = DEFAULT_HERO_LINES_PATH) -> bool:
	if AMBIENT_BEDS_ONLY:
		return false
	var root: Dictionary = _read_json_dict(path)
	if root.is_empty():
		return false

	var voices_raw: Variant = root.get("voices", [])
	if voices_raw is Array:
		for item: Variant in (voices_raw as Array):
			if not (item is Dictionary):
				continue
			var entry: Dictionary = item as Dictionary
			_hero_entries.append(entry)
			for key_field: String in ["id", "cue_id", "script_cue_id"]:
				var k: String = String(entry.get(key_field, ""))
				if k != "":
					_hero_by_key[k] = entry

	_loaded = true
	return not _hero_entries.is_empty()


func load_story_voice_bindings(path: String = DEFAULT_STORY_BINDINGS_PATH) -> bool:
	var root: Dictionary = _read_json_dict(path)
	if root.is_empty():
		return false

	var by_beat_raw: Variant = root.get("by_beat_id", {})
	if by_beat_raw is Dictionary:
		var by_beat_dict: Dictionary = by_beat_raw as Dictionary
		for bk: Variant in by_beat_dict.keys():
			var val: Variant = by_beat_dict[bk]
			if val is Dictionary:
				_bindings_by_beat[String(bk)] = val as Dictionary

	var by_cue_raw: Variant = root.get("by_cue_id", {})
	if by_cue_raw is Dictionary:
		var by_cue_dict: Dictionary = by_cue_raw as Dictionary
		for ck: Variant in by_cue_dict.keys():
			var val: Variant = by_cue_dict[ck]
			if val is Dictionary:
				_bindings_by_cue[String(ck)] = val as Dictionary

	var extra_raw: Variant = root.get("extra_hero_lines", [])
	if extra_raw is Array:
		for item: Variant in (extra_raw as Array):
			if not (item is Dictionary):
				continue
			var entry: Dictionary = item as Dictionary
			for key_field: String in ["cue_id", "script_cue_id"]:
				var k: String = String(entry.get(key_field, ""))
				if k != "":
					_extra_hero_by_key[k] = entry

	var mic_raw: Variant = root.get("player_mic_response_slots", [])
	if mic_raw is Array:
		for item: Variant in (mic_raw as Array):
			if not (item is Dictionary):
				continue
			var entry: Dictionary = item as Dictionary
			var bid: String = String(entry.get("beat_id", ""))
			if bid != "":
				_mic_response_by_beat[bid] = entry

	_loaded = true
	return not _bindings_by_beat.is_empty() or not _bindings_by_cue.is_empty()


func clear() -> void:
	_loaded = false
	_bindings_by_beat.clear()
	_bindings_by_cue.clear()
	_extra_hero_by_key.clear()
	_mic_response_by_beat.clear()
	_hero_by_key.clear()
	_hero_entries.clear()
	_voice_by_cue.clear()
	_voice_by_branch.clear()
	_voice_by_voice_id.clear()
	_voices_by_age_group.clear()
	_beds_by_zone.clear()
	_all_beds.clear()
	_ambient_by_id.clear()
	_sfx_by_id.clear()


func is_loaded() -> bool:
	return _loaded


## Irreversible family boundary lock (mirrors ImplicitProfile).
func set_family_boundary_locked(locked: bool) -> void:
	if _family_boundary_locked:
		return
	if locked:
		_family_boundary_locked = true


func is_family_boundary_locked() -> bool:
	return _family_boundary_locked


## Primary Stage 3->4 resolver: resolves (beat_id, voice_key) -> verified existing res:// OGG path.
func resolve_voice_ogg(
	beat_id: StringName,
	voice_key: StringName = &"",
	dialect: NarrativeTypes.DialectAffinity = NarrativeTypes.DialectAffinity.MANDARIN,
	cast_seed: int = 104729
) -> String:
	var resolved: Dictionary = resolve_voice_entry(beat_id, voice_key, dialect, cast_seed)
	return String(resolved.get("res_path", ""))


## Full metadata resolver returning verified res_path, canonical AUD-4 bus, duration, and provenance.
func resolve_voice_entry(
	beat_id: StringName,
	voice_key: StringName = &"",
	dialect: NarrativeTypes.DialectAffinity = NarrativeTypes.DialectAffinity.MANDARIN,
	cast_seed: int = 104729
) -> Dictionary:
	if AMBIENT_BEDS_ONLY:
		return {
			"res_path": "",
			"bus_name": AudioBusNames.VOICE_DIEGETIC,
			"duration_sec": 0.0,
			"cue_id": beat_id if beat_id != &"" else voice_key,
			"speaker_branch_id": "",
			"age_group": "",
			"region": "",
			"family_boundary_excluded": false,
			"source_tier": "ambient_beds_only",
			"metadata": {},
		}
	var bid: String = String(beat_id)
	var vkey: String = String(voice_key)
	var entry: Dictionary = {}
	var source_tier: String = ""

	# 1. Exact story beat binding (highest fidelity — 60/60 spoken beats)
	if bid != "" and _bindings_by_beat.has(bid):
		entry = _bindings_by_beat[bid]
		source_tier = String(entry.get("binding_tier", "story_binding"))

	# 2. Exact cue_id in story bindings
	if entry.is_empty() and vkey != "" and _bindings_by_cue.has(vkey):
		entry = _bindings_by_cue[vkey]
		source_tier = String(entry.get("binding_tier", "story_binding"))
	elif entry.is_empty() and bid != "" and _bindings_by_cue.has(bid):
		entry = _bindings_by_cue[bid]
		source_tier = String(entry.get("binding_tier", "story_binding"))

	# 3. Bespoke F5-TTS hero lines (26 verified character lines + extra_hero_lines)
	if entry.is_empty() and vkey != "" and _hero_by_key.has(vkey):
		entry = _hero_by_key[vkey]
		source_tier = "hero_line"
	elif entry.is_empty() and bid != "" and _hero_by_key.has(bid):
		entry = _hero_by_key[bid]
		source_tier = "hero_line"
	elif entry.is_empty() and vkey != "" and _extra_hero_by_key.has(vkey):
		entry = _extra_hero_by_key[vkey]
		source_tier = "extra_hero_line"
	elif entry.is_empty() and bid != "" and _extra_hero_by_key.has(bid):
		entry = _extra_hero_by_key[bid]
		source_tier = "extra_hero_line"

	# 4. Base 66-voice manifest (anchors / direct / beds)
	if entry.is_empty():
		var lookup_keys: Array[String] = []
		if vkey != "":
			lookup_keys.append(vkey)
		if bid != "" and bid != vkey:
			lookup_keys.append(bid)
		for k: String in lookup_keys:
			if _voice_by_cue.has(k):
				entry = _voice_by_cue[k]
				source_tier = String(entry.get("category", "voice_manifest"))
				break
			if _voice_by_branch.has(k):
				entry = _voice_by_branch[k]
				source_tier = String(entry.get("category", "anchor"))
				break
			if _voice_by_voice_id.has(k):
				entry = _voice_by_voice_id[k]
				source_tier = String(entry.get("category", "voice_manifest"))
				break

	# 5. Direct res:// path passed as voice_key
	if entry.is_empty() and vkey.begins_with("res://") and _path_exists(vkey):
		if _family_boundary_locked and (vkey.contains("home_voice_f") or vkey.contains("home_voice_m")):
			entry = _pick_safe_warmth_fallback(dialect, cast_seed)
			source_tier = "family_lock_fallback"
		else:
			return {
				"res_path": vkey,
				"bus_name": AudioBusNames.VOICE_CLOSE,
				"duration_sec": 0.0,
				"cue_id": beat_id if beat_id != &"" else voice_key,
				"speaker_branch_id": "",
				"age_group": "",
				"region": "",
				"family_boundary_excluded": false,
				"source_tier": "explicit_path",
				"metadata": {},
			}

	# 6. Irreversible family_boundary_locked safeguard
	if not entry.is_empty() and _is_blocked_by_family_boundary(entry):
		entry = _pick_safe_warmth_fallback(dialect, cast_seed)
		source_tier = "family_lock_fallback"

	# 7. Deterministic pool fallback if voice_key describes a role/age pool
	if entry.is_empty() and (vkey != "" or bid != ""):
		entry = _resolve_from_pool(vkey if vkey != "" else bid, dialect, cast_seed)
		source_tier = "pool_fallback"

	var raw_res_path: String = String(entry.get("res_path", ""))
	if raw_res_path.to_lower().replace("\\", "/").contains(F5_TTS_PATH_SEGMENT):
		entry = {}
	var res_path: String = String(entry.get("res_path", ""))
	if res_path != "" and not _path_exists(res_path):
		var safe_fb: Dictionary = _pick_safe_warmth_fallback(dialect, cast_seed)
		res_path = String(safe_fb.get("res_path", ""))
		if res_path != "" and _path_exists(res_path):
			entry = safe_fb
			source_tier = "missing_path_fallback"
		else:
			res_path = ""

	var raw_bus: String = String(entry.get("bus", entry.get("intended_bus", "Voice_Close")))
	var canonical_bus: StringName = AudioBusNames.canonicalize_voice_bus(StringName(raw_bus))
	if canonical_bus == &"":
		canonical_bus = AudioBusNames.VOICE_CLOSE

	return {
		"res_path": res_path,
		"bus_name": canonical_bus,
		"duration_sec": float(entry.get("duration_sec", 0.0)),
		"cue_id": StringName(String(entry.get("cue_id", bid if bid != "" else vkey))),
		"speaker_branch_id": String(entry.get("speaker_branch_id", "")),
		"age_group": String(entry.get("age_group", "")),
		"region": String(entry.get("region", "")),
		"family_boundary_excluded": bool(entry.get("family_boundary_excluded", false)),
		"source_tier": source_tier,
		"metadata": entry,
	}


## Convenience resolver accepting a VoiceCue + optional beat_id for AudioStage wiring.
func resolve_voice_cue(
	cue: VoiceCue,
	beat_id: StringName = &"",
	dialect: NarrativeTypes.DialectAffinity = NarrativeTypes.DialectAffinity.MANDARIN,
	cast_seed: int = 104729
) -> Dictionary:
	if cue == null:
		return {}
	if cue.stream_path != "" and _path_exists(cue.stream_path):
		if _family_boundary_locked and (cue.stream_path.contains("home_voice_f") or cue.stream_path.contains("home_voice_m")):
			return resolve_voice_entry(beat_id, &"warm_fallback", dialect, cast_seed)
		var existing_meta: Dictionary = {}
		var cid_str: String = String(cue.cue_id)
		if _bindings_by_cue.has(cid_str):
			existing_meta = _bindings_by_cue[cid_str]
		elif _hero_by_key.has(cid_str):
			existing_meta = _hero_by_key[cid_str]
		elif _voice_by_cue.has(cid_str):
			existing_meta = _voice_by_cue[cid_str]
		return {
			"res_path": cue.stream_path,
			"bus_name": cue.bus_name,
			"duration_sec": float(existing_meta.get("duration_sec", 0.0)),
			"cue_id": cue.cue_id,
			"speaker_branch_id": String(cue.character_voice_key),
			"age_group": String(existing_meta.get("age_group", "")),
			"region": String(existing_meta.get("region", "")),
			"family_boundary_excluded": bool(existing_meta.get("family_boundary_excluded", false)),
			"source_tier": "cue_stream_path",
			"metadata": existing_meta,
		}
	var primary_key: StringName = cue.cue_id if cue.cue_id != &"" else (cue.character_voice_key if cue.character_voice_key != &"" else cue.role_pool)
	var out: Dictionary = resolve_voice_entry(beat_id, primary_key, dialect, cast_seed)
	if String(out.get("res_path", "")) == "" and cue.character_voice_key != &"" and cue.character_voice_key != primary_key:
		out = resolve_voice_entry(beat_id, cue.character_voice_key, dialect, cast_seed)
	if String(out.get("res_path", "")) == "" and cue.role_pool != &"":
		out = resolve_voice_entry(beat_id, cue.role_pool, dialect, cast_seed)
	return out


func is_player_mic_response_beat(beat_id: StringName) -> bool:
	return _mic_response_by_beat.has(String(beat_id))


func get_bed_zones_for_scene(scene_id: StringName) -> PackedStringArray:
	var key: String = String(scene_id)
	var out: PackedStringArray = PackedStringArray()
	if SCENE_TO_BED_ZONES.has(key):
		var raw: Array = SCENE_TO_BED_ZONES[key]
		for z: Variant in raw:
			out.append(String(z))
	elif _beds_by_zone.has(key):
		out.append(key)
	return out


func get_beds_for_scene(scene_id: StringName) -> Array[Dictionary]:
	var zones: PackedStringArray = get_bed_zones_for_scene(scene_id)
	var out: Array[Dictionary] = []
	for z: String in zones:
		if not _beds_by_zone.has(z):
			continue
		var raw: Array = _beds_by_zone[z]
		for item: Variant in raw:
			if item is Dictionary:
				var d: Dictionary = item as Dictionary
				if not _is_blocked_by_family_boundary(d):
					out.append(d)
	return out


func get_ambience_id_for_scene(scene_id: StringName) -> StringName:
	var key: String = String(scene_id)
	if _ambient_by_id.has(key):
		return StringName(key)
	if SCENE_TO_AMBIENCE_ID.has(key):
		return StringName(SCENE_TO_AMBIENCE_ID[key])
	return &""


func get_ambience_path_for_scene(scene_id: StringName) -> String:
	var amb_id: String = String(get_ambience_id_for_scene(scene_id))
	if amb_id != "" and _ambient_by_id.has(amb_id):
		return String(_ambient_by_id[amb_id].get("res_path", ""))
	return ""


func get_counts() -> Dictionary:
	return {
		"loaded": _loaded,
		"voice_manifest_entries": _voice_by_cue.size(),
		"hero_lines_entries": _hero_entries.size(),
		"story_bindings_by_beat": _bindings_by_beat.size(),
		"story_bindings_by_cue": _bindings_by_cue.size(),
		"extra_hero_lines": _extra_hero_by_key.size(),
		"bed_zones": _beds_by_zone.size(),
		"ambient_assets": _ambient_by_id.size(),
		"sfx_assets": _sfx_by_id.size(),
		"cached_audio_streams": 0,
	}


func _is_blocked_by_family_boundary(entry: Dictionary) -> bool:
	if not _family_boundary_locked:
		return false
	if bool(entry.get("family_boundary_excluded", false)):
		return true
	var branch: String = String(entry.get("speaker_branch_id", ""))
	if branch == "home_voice_f" or branch == "home_voice_m":
		return true
	var rp: String = String(entry.get("res_path", ""))
	return rp.contains("home_voice_f") or rp.contains("home_voice_m") or rp.contains("p0_voice_home")


func _pick_safe_warmth_fallback(dialect: NarrativeTypes.DialectAffinity, cast_seed: int) -> Dictionary:
	var candidates: Array[String] = ["chen_apo", "azhen", "zhoushu", "xiaogu"]
	if dialect == NarrativeTypes.DialectAffinity.CANTONESE:
		candidates = ["cantonese_auntie", "cantonese_uncle", "chen_apo", "azhen"]
	var idx: int = int(abs(cast_seed)) % candidates.size()
	var pick_key: String = candidates[idx]
	if _voice_by_branch.has(pick_key):
		return _voice_by_branch[pick_key]
	for k: String in _voice_by_branch.keys():
		var d: Dictionary = _voice_by_branch[k]
		if not _is_blocked_by_family_boundary(d):
			return d
	return {}


func _resolve_from_pool(
	pool_str: String,
	dialect: NarrativeTypes.DialectAffinity,
	cast_seed: int
) -> Dictionary:
	var target_age: String = ""
	if dialect == NarrativeTypes.DialectAffinity.CANTONESE or pool_str.contains("cantonese") or pool_str.contains("yue"):
		target_age = "07_cantonese"
	elif pool_str.contains("child"):
		target_age = "01_child"
	elif pool_str.contains("teen") or pool_str.contains("student"):
		target_age = "02_teen"
	elif pool_str.contains("elder") or pool_str.contains("apo"):
		target_age = "06_elderly"
	elif pool_str.contains("mother") or pool_str.contains("father") or pool_str.contains("middle"):
		target_age = "06_elderly" if _family_boundary_locked else "05_middle_aged"
	elif pool_str.contains("worker") or pool_str.contains("peer") or pool_str.contains("adult"):
		target_age = "04_adult"
	elif pool_str.contains("young") or pool_str.contains("clerk"):
		target_age = "03_young_adult"

	var candidates: Array[Dictionary] = []
	if target_age != "" and _voices_by_age_group.has(target_age):
		var raw_arr: Array = _voices_by_age_group[target_age]
		for item: Variant in raw_arr:
			if item is Dictionary:
				var d: Dictionary = item as Dictionary
				if not _is_blocked_by_family_boundary(d):
					candidates.append(d)

	if candidates.is_empty():
		return _pick_safe_warmth_fallback(dialect, cast_seed)
	var h: int = int(abs(hash("%s:%d:%d" % [pool_str, int(dialect), cast_seed])))
	return candidates[h % candidates.size()]


func _read_json_dict(path: String) -> Dictionary:
	if path == "" or not FileAccess.file_exists(path):
		return {}
	var raw_text: String = FileAccess.get_file_as_string(path)
	var parser := JSON.new()
	if parser.parse(raw_text) != OK or not (parser.data is Dictionary):
		push_error("VoiceLineCatalog: failed to parse JSON %s" % path)
		return {}
	return parser.data as Dictionary


func _path_exists(res_path: String) -> bool:
	if res_path == "":
		return false
	return ResourceLoader.exists(res_path) or FileAccess.file_exists(res_path)
