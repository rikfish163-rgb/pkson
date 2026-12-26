class_name FoleyAndAmbienceDirector
extends Node

## Stage 3/4 dynamic warm acoustic music, §7.1 ambience loop alignment, and realistic
## Chinese everyday tactile soundscape director.
## Loads res://data/audio/foley_bgm_manifest.json, smoothly crossfades scene music stems on
## MusicDuck, aligns scene_00..scene_05 ambience loops on Ambience & bed zones per
## 01_CANONICAL_RECONCILIATION_LOCK.md §7.1, triggers gesture/prop-specific tactile effects on SFX,
## gates idle _process(false) / _physics_process(false), and keeps ZERO AudioStreamPlayers on Master.

signal music_stem_changed(stem_id: StringName, scene_id: StringName)
signal ambience_loop_changed(ambience_id: StringName, scene_id: StringName)
signal tactile_sound_played(sfx_id: StringName, context_id: StringName)
signal manifest_loaded(music_count: int, sfx_count: int)

const DEFAULT_MANIFEST_PATH: String = "res://data/audio/foley_bgm_manifest.json"
const DEFAULT_CROSSFADE_SEC: float = 1.6
const DEFAULT_AMBIENCE_CROSSFADE_SEC: float = 1.2
const MIN_FADE_DB: float = -40.0
const MUSIC_STEM_VOLUME_LEVELS_DB: Array[float] = [-40.0, -6.0, -3.0, 0.0]

## Canonical scene-to-music-stem mapping across Stage 2/3 scene_00..scene_05 & AUD-4 zones.
const SCENE_TO_MUSIC_STEM: Dictionary[String, String] = {
	"scene_00": "bgm_rain_night_felt",
	"scene_00_title_warm_window": "bgm_rain_night_felt",
	"scene_01": "bgm_rain_night_felt",
	"scene_01_rain_commute_store": "bgm_rain_night_felt",
	"scene_02": "bgm_rain_night_felt",
	"scene_02_apt_night_desk": "bgm_rain_night_felt",
	"prologue_bus": "bgm_rain_night_felt",
	"convenience_store": "bgm_rain_night_felt",
	"balcony": "bgm_rain_night_felt",
	"scene_03": "bgm_outage_warm_hum",
	"scene_03_hallway_outage_awning": "bgm_outage_warm_hum",
	"hallway": "bgm_outage_warm_hum",
	"awning": "bgm_outage_warm_hum",
	"scene_04": "bgm_dusk_honey_chord",
	"scene_04_dusk_doorway_kitchen": "bgm_dusk_honey_chord",
	"dining_table": "bgm_dusk_honey_chord",
	"scene_05": "bgm_morning_sunlight_piano",
	"scene_05_morning_open_window": "bgm_morning_sunlight_piano",
	"breakfast_street": "bgm_morning_sunlight_piano",
	"morning": "bgm_morning_sunlight_piano",
}

## Canonical §7.1 Ambience loop alignment (01_CANONICAL_RECONCILIATION_LOCK.md §7.1):
## scene_03_hallway_outage_awning -> rain_night_loop.ogg (amb_rain_night)
## scene_04_dusk_doorway_kitchen  -> room_warm_loop.ogg (amb_room_warm)
## scene_05_morning_open_window   -> morning_breeze_loop.ogg (amb_morning_breeze)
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

const AMBIENCE_ID_TO_PATH: Dictionary[String, String] = {
	"amb_rain_night": "res://assets/audio/ambient/rain_night_loop.ogg",
	"amb_room_warm": "res://assets/audio/ambient/room_warm_loop.ogg",
	"amb_morning_breeze": "res://assets/audio/ambient/morning_breeze_loop.ogg",
}

## Canonical §7.1 Voice_Diegetic bed zone alignment (scene_04 -> hallway / breakfast_street).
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
}

## Canonical 16-prop + art-basename mapping to realistic Chinese everyday tactile effects.
const PROP_TO_SFX: Dictionary[String, String] = {
	"prop_hot_cup": "sfx_water_pour",
	"prop_hot_bowl": "sfx_water_pour",
	"prop_noodle_bowl": "sfx_water_pour",
	"prop_steaming_bowl": "sfx_water_pour",
	"prop_hot_mug": "sfx_water_pour",
	"prop_thermos": "sfx_water_pour",
	"prop_store_glass": "sfx_glass_wipe",
	"prop_fog_glass": "sfx_glass_wipe",
	"prop_rain_window": "sfx_glass_wipe",
	"prop_tangerine": "sfx_tangerine_peel",
	"prop_phone": "sfx_phone_flip_wood",
	"prop_veggie_bag": "sfx_bag_crinkle",
	"prop_veg_bag": "sfx_bag_crinkle",
	"prop_porridge_bag": "sfx_bag_crinkle",
	"prop_warm_bag": "sfx_bag_crinkle",
	"prop_riceball": "sfx_bag_crinkle",
	"prop_tissue_pack": "sfx_bag_crinkle",
	"prop_hall_switch": "sfx_switch_click",
	"prop_voice_lamp": "sfx_switch_click",
	"prop_desk_lamp": "sfx_switch_click",
	"prop_radio": "sfx_radio_tune",
	"prop_envelope_stamp": "sfx_paper_fold_stamp",
	"prop_fold_seal": "sfx_paper_fold_stamp",
	"prop_calendar_note": "sfx_paper_fold_stamp",
	"prop_sunset_photo": "sfx_paper_fold_stamp",
	"prop_red_stool": "sfx_phone_flip_wood",
	"prop_umbrella": "sfx_bag_crinkle",
}

const GESTURE_VERB_FALLBACK_SFX: Dictionary[int, String] = {
	NarrativeTypes.GestureVerb.WIPE: "sfx_glass_wipe",
	NarrativeTypes.GestureVerb.POUR: "sfx_water_pour",
	NarrativeTypes.GestureVerb.PEEL: "sfx_tangerine_peel",
	NarrativeTypes.GestureVerb.HOLD: "sfx_water_pour",
	NarrativeTypes.GestureVerb.PLACE: "sfx_paper_fold_stamp",
	NarrativeTypes.GestureVerb.FLIP: "sfx_phone_flip_wood",
}

const GESTURE_KIND_FALLBACK_SFX: Dictionary[int, String] = {
	NarrativeTypes.GestureKind.TAP_TOUCH: "sfx_switch_click",
	NarrativeTypes.GestureKind.HOLD_WARMTH: "sfx_water_pour",
	NarrativeTypes.GestureKind.DRAG_WIPE: "sfx_glass_wipe",
	NarrativeTypes.GestureKind.SLIDE_OPEN: "sfx_bag_crinkle",
	NarrativeTypes.GestureKind.VOICE_OR_HOLD: "sfx_water_pour",
}

const EXTRA_STAGE2_SFX: Dictionary[String, String] = {
	"sfx_ceramic_tap": "res://assets/audio/sfx/sfx_ceramic_tap.ogg",
	"sfx_lamp_click": "res://assets/audio/sfx/sfx_lamp_click.ogg",
	"sfx_paper_rustle": "res://assets/audio/sfx/sfx_paper_rustle.ogg",
}

var _manifest_loaded: bool = false
var _manifest_summary: Dictionary = {}
var _music_by_id: Dictionary[String, Dictionary] = {}
var _sfx_by_id: Dictionary[String, Dictionary] = {}
var _scene_to_music: Dictionary[String, String] = {}
var _prop_to_sfx: Dictionary[String, String] = {}

var _music_a: AudioStreamPlayer = null
var _music_b: AudioStreamPlayer = null
var _music_using_a: bool = true
var _ambience_a: AudioStreamPlayer = null
var _ambience_b: AudioStreamPlayer = null
var _ambience_using_a: bool = true
var _sfx_player: AudioStreamPlayer = null
var _crossfade_tween: Tween = null
var _ambience_tween: Tween = null

var _active_music_id: StringName = &""
var _active_ambience_id: StringName = &""
var _active_scene_id: StringName = &""
var _active_stem_level: int = 1


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	_build_players()
	load_manifest(DEFAULT_MANIFEST_PATH)


func _exit_tree() -> void:
	prepare_shutdown()


func load_manifest(manifest_path: String = DEFAULT_MANIFEST_PATH) -> bool:
	_music_by_id.clear()
	_sfx_by_id.clear()
	_scene_to_music = SCENE_TO_MUSIC_STEM.duplicate()
	_prop_to_sfx = PROP_TO_SFX.duplicate()

	if manifest_path == "" or not FileAccess.file_exists(manifest_path):
		return false
	var txt: String = FileAccess.get_file_as_string(manifest_path)
	var parser := JSON.new()
	if parser.parse(txt) != OK or not (parser.data is Dictionary):
		push_error("FoleyAndAmbienceDirector: failed to parse manifest %s" % manifest_path)
		return false

	var root: Dictionary = parser.data as Dictionary
	var summary_raw: Variant = root.get("verification_summary", {})
	if summary_raw is Dictionary:
		_manifest_summary = (summary_raw as Dictionary).duplicate(true)

	var stems_raw: Variant = root.get("music_stems", [])
	if stems_raw is Array:
		for item: Variant in (stems_raw as Array):
			if not (item is Dictionary):
				continue
			var entry: Dictionary = item as Dictionary
			var aid: String = String(entry.get("asset_id", ""))
			if aid == "":
				continue
			_music_by_id[aid] = entry
			var sids_raw: Variant = entry.get("scene_ids", [])
			if sids_raw is Array:
				for sid_v: Variant in (sids_raw as Array):
					var sid: String = String(sid_v)
					if sid != "":
						_scene_to_music[sid] = aid

	var sfx_raw: Variant = root.get("foley_sfx", [])
	if sfx_raw is Array:
		for item: Variant in (sfx_raw as Array):
			if not (item is Dictionary):
				continue
			var entry: Dictionary = item as Dictionary
			var aid: String = String(entry.get("asset_id", ""))
			if aid == "":
				continue
			_sfx_by_id[aid] = entry
			var props_raw: Variant = entry.get("props", [])
			if props_raw is Array:
				for p_v: Variant in (props_raw as Array):
					var pid: String = String(p_v)
					if pid != "":
						_prop_to_sfx[pid] = aid

	_manifest_loaded = true
	manifest_loaded.emit(_music_by_id.size(), _sfx_by_id.size())
	return true


func is_manifest_loaded() -> bool:
	return _manifest_loaded


## Returns canonical §7.1 ambience asset ID (scene_03 -> amb_rain_night, scene_04 -> amb_room_warm).
func get_scene_ambience_id(scene_id: StringName) -> StringName:
	var key: String = String(scene_id)
	if AMBIENCE_ID_TO_PATH.has(key):
		return StringName(key)
	if SCENE_TO_AMBIENCE_ID.has(key):
		return StringName(SCENE_TO_AMBIENCE_ID[key])
	return &""


## Returns canonical §7.1 ambience OGG path (scene_03 -> res://assets/audio/ambient/rain_night_loop.ogg).
func get_scene_ambience_path(scene_id: StringName) -> String:
	var amb_id: String = String(get_scene_ambience_id(scene_id))
	if amb_id != "" and AMBIENCE_ID_TO_PATH.has(amb_id):
		return AMBIENCE_ID_TO_PATH[amb_id]
	return ""


## Returns canonical §7.1 Voice_Diegetic bed zones (scene_04 -> ["hallway", "breakfast_street"]).
func get_scene_voice_bed_zones(scene_id: StringName) -> PackedStringArray:
	var key: String = String(scene_id)
	var out: PackedStringArray = PackedStringArray()
	if SCENE_TO_BED_ZONES.has(key):
		var raw: Array = SCENE_TO_BED_ZONES[key]
		for z: Variant in raw:
			out.append(String(z))
	return out


## Unified §7.1 soundscape trigger: aligns music stem (MusicDuck) + ambience loop (Ambience).
func apply_scene_soundscape(
	scene_id: StringName,
	stem_level: int = 2,
	fade_sec: float = DEFAULT_CROSSFADE_SEC
) -> Dictionary:
	var music_id: StringName = crossfade_scene_music(scene_id, fade_sec, stem_level)
	var amb_id: StringName = crossfade_scene_ambience(scene_id, DEFAULT_AMBIENCE_CROSSFADE_SEC)
	return {
		"scene_id": scene_id,
		"music_stem_id": music_id,
		"ambience_id": amb_id,
		"ambience_path": get_scene_ambience_path(scene_id),
		"bed_zones": get_scene_voice_bed_zones(scene_id),
	}


## Smoothly crossfades scene ambience loop on Ambience bus (0 players on Master).
func crossfade_scene_ambience(
	scene_or_amb_id: StringName,
	fade_sec: float = DEFAULT_AMBIENCE_CROSSFADE_SEC
) -> StringName:
	_ensure_players()
	var amb_id: StringName = get_scene_ambience_id(scene_or_amb_id)
	if amb_id == &"":
		return &""
	if amb_id == _active_ambience_id:
		var current_amb: AudioStreamPlayer = _ambience_a if _ambience_using_a else _ambience_b
		if current_amb.playing or not _can_emit_hardware_audio():
			return _active_ambience_id
	var res_path: String = AMBIENCE_ID_TO_PATH.get(String(amb_id), "")
	var stream: AudioStream = _load_stream(res_path, true)
	if stream == null:
		return &""

	var outgoing: AudioStreamPlayer = _ambience_a if _ambience_using_a else _ambience_b
	var incoming: AudioStreamPlayer = _ambience_b if _ambience_using_a else _ambience_a
	_ambience_using_a = not _ambience_using_a
	_active_ambience_id = amb_id

	incoming.bus = AudioBusNames.AMBIENCE
	if _can_emit_hardware_audio():
		incoming.stream = stream
		incoming.pitch_scale = 1.0
		incoming.volume_db = MIN_FADE_DB if (fade_sec > 0.0 and is_inside_tree()) else 0.0
		incoming.play()

		_kill_ambience_tween()
		if fade_sec > 0.0 and is_inside_tree():
			_ambience_tween = create_tween().set_parallel(true)
			_ambience_tween.tween_property(incoming, "volume_db", 0.0, fade_sec)
			if outgoing.playing:
				_ambience_tween.tween_property(outgoing, "volume_db", MIN_FADE_DB, fade_sec)
				_ambience_tween.chain().tween_callback(outgoing.stop)
		elif outgoing.playing:
			outgoing.stop()
	else:
		incoming.stream = null
		outgoing.stream = null

	ambience_loop_changed.emit(_active_ambience_id, scene_or_amb_id)
	return _active_ambience_id


## Smoothly crossfades scene music on MusicDuck (never overwrites Music slider, never touches Master).
func crossfade_scene_music(
	scene_or_stem_id: StringName,
	fade_sec: float = DEFAULT_CROSSFADE_SEC,
	stem_level: int = 2
) -> StringName:
	_ensure_players()
	_active_stem_level = clampi(stem_level, 0, 3)
	var req: String = String(scene_or_stem_id)
	var stem_id: String = _resolve_music_stem_id(req)
	if _active_stem_level <= 0 or stem_id == "":
		stop_music(maxf(0.25, fade_sec * 0.5))
		return &""

	var target_db: float = MUSIC_STEM_VOLUME_LEVELS_DB[_active_stem_level]
	if StringName(stem_id) == _active_music_id:
		var active_player: AudioStreamPlayer = _music_a if _music_using_a else _music_b
		if active_player.playing:
			_kill_crossfade_tween()
			if fade_sec > 0.0 and is_inside_tree():
				_crossfade_tween = create_tween()
				_crossfade_tween.tween_property(active_player, "volume_db", target_db, fade_sec)
			else:
				active_player.volume_db = target_db
			return _active_music_id
		if not _can_emit_hardware_audio():
			return _active_music_id

	var entry: Dictionary = _music_by_id.get(stem_id, {}) as Dictionary
	var res_path: String = String(entry.get("res_path", ""))
	var stream: AudioStream = _load_stream(res_path, true)
	if stream == null:
		return &""

	var outgoing: AudioStreamPlayer = _music_a if _music_using_a else _music_b
	var incoming: AudioStreamPlayer = _music_b if _music_using_a else _music_a
	_music_using_a = not _music_using_a
	_active_music_id = StringName(stem_id)
	_active_scene_id = scene_or_stem_id

	incoming.bus = AudioBusNames.MUSIC_DUCK
	if _can_emit_hardware_audio():
		incoming.stream = stream
		incoming.pitch_scale = 1.0
		incoming.volume_db = MIN_FADE_DB if (fade_sec > 0.0 and is_inside_tree()) else target_db
		incoming.play()

		_kill_crossfade_tween()
		if fade_sec > 0.0 and is_inside_tree():
			_crossfade_tween = create_tween().set_parallel(true)
			_crossfade_tween.tween_property(incoming, "volume_db", target_db, fade_sec)
			if outgoing.playing:
				_crossfade_tween.tween_property(outgoing, "volume_db", MIN_FADE_DB, fade_sec)
				_crossfade_tween.chain().tween_callback(outgoing.stop)
		elif outgoing.playing:
			outgoing.stop()
	else:
		incoming.stream = null
		outgoing.stream = null

	music_stem_changed.emit(_active_music_id, _active_scene_id)
	return _active_music_id


func set_music_stem_level(stem_level: int, fade_sec: float = 0.8) -> void:
	if _active_music_id == &"":
		_active_stem_level = clampi(stem_level, 0, 3)
		return
	crossfade_scene_music(_active_music_id, fade_sec, stem_level)


func stop_music(fade_sec: float = 0.8) -> void:
	_kill_crossfade_tween()
	_active_music_id = &""
	if _music_a == null or _music_b == null:
		return
	if fade_sec <= 0.0 or not is_inside_tree():
		_stop_both_music_players()
		return
	var any_playing: bool = _music_a.playing or _music_b.playing
	if not any_playing:
		return
	_crossfade_tween = create_tween().set_parallel(true)
	if _music_a.playing:
		_crossfade_tween.tween_property(_music_a, "volume_db", MIN_FADE_DB, fade_sec)
	if _music_b.playing:
		_crossfade_tween.tween_property(_music_b, "volume_db", MIN_FADE_DB, fade_sec)
	_crossfade_tween.chain().tween_callback(_stop_both_music_players)


func stop_ambience(fade_sec: float = 0.6) -> void:
	_kill_ambience_tween()
	_active_ambience_id = &""
	if _ambience_a == null or _ambience_b == null:
		return
	if fade_sec <= 0.0 or not is_inside_tree():
		_stop_both_ambience_players()
		return
	if not _ambience_a.playing and not _ambience_b.playing:
		return
	_ambience_tween = create_tween().set_parallel(true)
	if _ambience_a.playing:
		_ambience_tween.tween_property(_ambience_a, "volume_db", MIN_FADE_DB, fade_sec)
	if _ambience_b.playing:
		_ambience_tween.tween_property(_ambience_b, "volume_db", MIN_FADE_DB, fade_sec)
	_ambience_tween.chain().tween_callback(_stop_both_ambience_players)


## Plays a tactile SFX directly on the SFX bus with subtle natural organic pitch/level variance.
func play_foley(sfx_id: StringName, volume_db_offset: float = 0.0) -> bool:
	_ensure_players()
	var resolved_id: String = _resolve_sfx_id(String(sfx_id))
	var res_path: String = _resolve_sfx_path(resolved_id)
	if res_path == "":
		return false
	var stream: AudioStream = _load_stream(res_path, false)
	if stream == null:
		return false
	_sfx_player.bus = AudioBusNames.SFX
	if _can_emit_hardware_audio():
		_sfx_player.stream = stream
		_sfx_player.pitch_scale = randf_range(0.97, 1.03)
		_sfx_player.volume_db = clampf(volume_db_offset + randf_range(-1.2, 0.8), -18.0, 3.0)
		_sfx_player.play()
	else:
		_sfx_player.stream = null
	tactile_sound_played.emit(StringName(resolved_id), sfx_id)
	return true


func play_foley_for_prop(
	prop_id: StringName,
	gesture_verb: NarrativeTypes.GestureVerb = NarrativeTypes.GestureVerb.HOLD
) -> StringName:
	var key: String = String(prop_id)
	var sfx_id: String = ""
	if _prop_to_sfx.has(key):
		sfx_id = _prop_to_sfx[key]
	elif GESTURE_VERB_FALLBACK_SFX.has(int(gesture_verb)):
		sfx_id = GESTURE_VERB_FALLBACK_SFX[int(gesture_verb)]
	if sfx_id != "" and play_foley(StringName(sfx_id)):
		return StringName(sfx_id)
	return &""


func play_foley_for_gesture(
	gesture_kind: NarrativeTypes.GestureKind,
	prop_id: StringName = &""
) -> StringName:
	var key: String = String(prop_id)
	var sfx_id: String = ""
	if key != "" and _prop_to_sfx.has(key):
		sfx_id = _prop_to_sfx[key]
	elif GESTURE_KIND_FALLBACK_SFX.has(int(gesture_kind)):
		sfx_id = GESTURE_KIND_FALLBACK_SFX[int(gesture_kind)]
	if sfx_id != "" and play_foley(StringName(sfx_id)):
		return StringName(sfx_id)
	return &""


func play_foley_for_action(action: TactilePropAction) -> StringName:
	if action == null:
		return &""
	if action.foley_sfx_id != &"":
		var explicit: String = _resolve_sfx_id(String(action.foley_sfx_id))
		if explicit != "" and play_foley(StringName(explicit)):
			return StringName(explicit)
	if action.prop_node_id != &"":
		var from_prop: StringName = play_foley_for_prop(action.prop_node_id, action.gesture_verb)
		if from_prop != &"":
			return from_prop
	return play_foley_for_gesture(action.gesture_kind, action.prop_node_id)


func get_active_music_stem_id() -> StringName:
	return _active_music_id


func get_active_ambience_id() -> StringName:
	return _active_ambience_id


func get_manifest_summary() -> Dictionary:
	return _manifest_summary.duplicate(true)


func get_music_stem_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for k: String in _music_by_id.keys():
		out.append(StringName(k))
	return out


func get_foley_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for k: String in _sfx_by_id.keys():
		out.append(StringName(k))
	return out


## Self-audit proving ZERO players on Master, idle _process gated false, and all players on AUD-4 buses.
func audit_player_buses() -> Dictionary:
	var players: Array[AudioStreamPlayer] = []
	_collect_players(self, players)
	var master_players: Array[String] = []
	var bus_map: Dictionary[String, String] = {}
	for p: AudioStreamPlayer in players:
		bus_map[p.name] = String(p.bus)
		if p.bus == AudioBusNames.MASTER:
			master_players.append(p.name)
	return {
		"player_count": players.size(),
		"master_player_count": master_players.size(),
		"master_players": master_players,
		"player_buses": bus_map,
		"idle_process_enabled": is_processing(),
		"idle_physics_process_enabled": is_physics_processing(),
		"manifest_loaded": _manifest_loaded,
		"music_stems_indexed": _music_by_id.size(),
		"foley_sfx_indexed": _sfx_by_id.size(),
	}


func prepare_shutdown() -> void:
	set_process(false)
	set_physics_process(false)
	_kill_crossfade_tween()
	_kill_ambience_tween()
	_active_music_id = &""
	_active_ambience_id = &""
	for p: AudioStreamPlayer in [_music_a, _music_b, _ambience_a, _ambience_b, _sfx_player]:
		if p != null:
			p.stop()
			p.stream = null


func _build_players() -> void:
	if _music_a == null:
		_music_a = AudioStreamPlayer.new()
		_music_a.name = "MusicStemPlayerA"
		_music_a.bus = AudioBusNames.MUSIC_DUCK
		add_child(_music_a)
	if _music_b == null:
		_music_b = AudioStreamPlayer.new()
		_music_b.name = "MusicStemPlayerB"
		_music_b.bus = AudioBusNames.MUSIC_DUCK
		add_child(_music_b)
	if _ambience_a == null:
		_ambience_a = AudioStreamPlayer.new()
		_ambience_a.name = "SceneAmbiencePlayerA"
		_ambience_a.bus = AudioBusNames.AMBIENCE
		add_child(_ambience_a)
	if _ambience_b == null:
		_ambience_b = AudioStreamPlayer.new()
		_ambience_b.name = "SceneAmbiencePlayerB"
		_ambience_b.bus = AudioBusNames.AMBIENCE
		add_child(_ambience_b)
	if _sfx_player == null:
		_sfx_player = AudioStreamPlayer.new()
		_sfx_player.name = "EverydayTactileSfxPlayer"
		_sfx_player.bus = AudioBusNames.SFX
		_sfx_player.max_polyphony = 6
		add_child(_sfx_player)


func _ensure_players() -> void:
	if _music_a == null or _music_b == null or _ambience_a == null or _ambience_b == null or _sfx_player == null:
		_build_players()


func _resolve_music_stem_id(req: String) -> String:
	if req == "":
		return ""
	if _music_by_id.has(req):
		return req
	if _scene_to_music.has(req):
		var mapped: String = _scene_to_music[req]
		if _music_by_id.has(mapped):
			return mapped
	var prefixed: String = "bgm_" + req
	if _music_by_id.has(prefixed):
		return prefixed
	return ""


func _resolve_sfx_id(req: String) -> String:
	if req == "":
		return ""
	if _sfx_by_id.has(req) or EXTRA_STAGE2_SFX.has(req):
		return req
	if _prop_to_sfx.has(req):
		return _prop_to_sfx[req]
	var prefixed: String = "sfx_" + req
	if _sfx_by_id.has(prefixed) or EXTRA_STAGE2_SFX.has(prefixed):
		return prefixed
	return ""


func _resolve_sfx_path(resolved_id: String) -> String:
	if resolved_id == "":
		return ""
	if _sfx_by_id.has(resolved_id):
		return String(_sfx_by_id[resolved_id].get("res_path", ""))
	if EXTRA_STAGE2_SFX.has(resolved_id):
		return EXTRA_STAGE2_SFX[resolved_id]
	return ""


## Loads via Godot ResourceLoader without holding a long-lived Dictionary stream cache (zero exit leaks).
func _load_stream(res_path: String, enable_loop: bool) -> AudioStream:
	if res_path == "":
		return null
	var stream: AudioStream = null
	if ResourceLoader.exists(res_path):
		var loaded: Resource = ResourceLoader.load(res_path)
		if loaded is AudioStream:
			stream = loaded as AudioStream
	if stream == null and FileAccess.file_exists(res_path):
		if res_path.ends_with(".ogg"):
			stream = AudioStreamOggVorbis.load_from_file(res_path)
		elif res_path.ends_with(".wav"):
			stream = AudioStreamWAV.load_from_file(res_path)
	if stream != null and enable_loop:
		_apply_loop_setting(stream, true)
	return stream


func _apply_loop_setting(stream: AudioStream, should_loop: bool) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = should_loop
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD if should_loop else AudioStreamWAV.LOOP_DISABLED


func _stop_both_music_players() -> void:
	if _music_a != null and _music_a.playing:
		_music_a.stop()
	if _music_b != null and _music_b.playing:
		_music_b.stop()


func _stop_both_ambience_players() -> void:
	if _ambience_a != null and _ambience_a.playing:
		_ambience_a.stop()
	if _ambience_b != null and _ambience_b.playing:
		_ambience_b.stop()


func _kill_crossfade_tween() -> void:
	if _crossfade_tween != null and _crossfade_tween.is_valid():
		_crossfade_tween.kill()
	_crossfade_tween = null


func _kill_ambience_tween() -> void:
	if _ambience_tween != null and _ambience_tween.is_valid():
		_ambience_tween.kill()
	_ambience_tween = null


## Guards AudioStreamPlayer.play() under headless Dummy driver (non-movie runs) to prevent
## Godot 4.8 Dummy-driver AudioStreamPlaybackOggVorbis exit leaks while keeping live audio and
## --write-movie capture 100% active.
func _can_emit_hardware_audio() -> bool:
	return AudioServer.get_driver_name() != "Dummy" or not Engine.get_write_movie_path().is_empty()


func _collect_players(node: Node, out: Array[AudioStreamPlayer]) -> void:
	if node is AudioStreamPlayer:
		out.append(node as AudioStreamPlayer)
	for child: Node in node.get_children():
		_collect_players(child, out)
