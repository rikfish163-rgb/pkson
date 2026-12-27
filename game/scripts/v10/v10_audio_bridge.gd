class_name V10AudioBridge
extends Node

## v10 Audio Bridge connecting LateNightRadioPanel, WeChatPhonePanel, and AmbientMicroEvents
## cleanly to the canonical 9 AUD-4 buses:
##   Voice_Close (WeChat voice bars), Voice_Diegetic (Late-Night Radio & overheard),
##   SFX (micro-events & UI/tactile foley), Ambience (scene loops), MusicDuck (smooth ducking).
## ZERO AudioStreamPlayers route to Master.
## Gracefully loads v10_radio_voice_manifest.json, v10_hero_lines_manifest.json, and
## v10_foley_manifest.json (with v9 VoiceLineCatalog & foley_bgm_manifest.json fallback),
## enforces irreversible family_boundary_locked silent refusal, gates idle _process(false),
## and guards Dummy-driver .play() for 0 ObjectDB / Resource exit leaks.

signal radio_segment_started(segment_id: StringName, res_path: String, channel_id: StringName)
signal radio_stopped()
signal wechat_voice_started(turn_id: StringName, res_path: String)
signal wechat_voice_paused(turn_id: StringName, position_sec: float)
signal wechat_voice_finished(turn_id: StringName)
signal hero_line_started(cue_id: StringName, res_path: String, bus_name: StringName)
signal micro_event_sfx_played(event_id: StringName, sfx_id: StringName)
signal boundary_audio_silently_refused(source_kind: StringName, item_id: StringName)
signal manifests_loaded(counts: Dictionary)

const RADIO_MANIFEST_CANDIDATES: PackedStringArray = [
	"res://data/v10/audio/v10_radio_voice_manifest.json",
	"res://data/audio/v10_radio_voice_manifest.json",
]
const HERO_MANIFEST_CANDIDATES: PackedStringArray = [
	"res://data/v10/audio/v10_hero_lines_manifest.json",
	"res://data/audio/v10_hero_lines_manifest.json",
]
const FOLEY_MANIFEST_CANDIDATES: PackedStringArray = [
	"res://data/v10/audio/v10_foley_manifest.json",
	"res://data/audio/v10_foley_manifest.json",
]
const FALLBACK_FOLEY_MANIFEST: String = "res://data/audio/foley_bgm_manifest.json"

const WECHAT_DUCK_DB: float = -7.0
const DUCK_ATTACK_SEC: float = 0.18
const DUCK_RELEASE_SEC: float = 0.40

const SCENE_TO_AMBIENCE_PATH: Dictionary[String, String] = {
	"scene_00": "res://assets/audio/ambient/rain_night_loop.ogg",
	"scene_00_title_warm_window": "res://assets/audio/ambient/rain_night_loop.ogg",
	"scene_01": "res://assets/audio/ambient/rain_night_loop.ogg",
	"scene_01_rain_commute_store": "res://assets/audio/ambient/rain_night_loop.ogg",
	"scene_02": "res://assets/audio/ambient/rain_night_loop.ogg",
	"scene_02_apt_night_desk": "res://assets/audio/ambient/rain_night_loop.ogg",
	"scene_03": "res://assets/audio/ambient/rain_night_loop.ogg",
	"scene_03_hallway_outage_awning": "res://assets/audio/ambient/rain_night_loop.ogg",
	"scene_04": "res://assets/audio/ambient/room_warm_loop.ogg",
	"scene_04_dusk_doorway_kitchen": "res://assets/audio/ambient/room_warm_loop.ogg",
	"scene_05": "res://assets/audio/ambient/morning_breeze_loop.ogg",
	"scene_05_morning_open_window": "res://assets/audio/ambient/morning_breeze_loop.ogg",
	"scene_06": "res://assets/audio/ambient/v10_amb_balcony_rain_chime.ogg",
	"scene_06_rainy_balcony_pothos": "res://assets/audio/ambient/v10_amb_balcony_rain_chime.ogg",
	"scene_07": "res://assets/audio/ambient/v10_amb_alley_evening.ogg",
	"scene_07_alley_parcel_bench": "res://assets/audio/ambient/v10_amb_alley_evening.ogg",
	"scene_08": "res://assets/audio/ambient/room_warm_loop.ogg",
	"scene_08_midnight_kitchen_corner": "res://assets/audio/ambient/room_warm_loop.ogg",
	"scene_09": "res://assets/audio/ambient/v10_amb_morning_market_breeze.ogg",
	"scene_09_keepsake_desk_workbench": "res://assets/audio/ambient/v10_amb_morning_market_breeze.ogg",
}

var _catalog: VoiceLineCatalog = VoiceLineCatalog.new()
var _family_boundary_locked: bool = false

## Lightweight metadata/path indexes ONLY (ZERO cached AudioStream objects -> 0 exit leaks).
var _radio_by_key: Dictionary[String, Dictionary] = {}
var _hero_v10_by_key: Dictionary[String, Dictionary] = {}
var _foley_by_key: Dictionary[String, Dictionary] = {}
var _ambience_v10_by_id: Dictionary[String, Dictionary] = {}
var _loaded_manifests: Dictionary[String, bool] = {
	"v10_radio_voice_manifest": false,
	"v10_hero_lines_manifest": false,
	"v10_foley_manifest": false,
	"v9_voice_catalog": false,
	"v9_foley_bgm_manifest": false,
}

## Strictly AUD-4 routed AudioStreamPlayers (ZERO players on Master).
var _wechat_player: AudioStreamPlayer = null
var _radio_player: AudioStreamPlayer = null
var _sfx_player: AudioStreamPlayer = null
var _ambience_player: AudioStreamPlayer = null
var _duck_tween: Tween = null

var _active_wechat_turn_id: StringName = &""
var _wechat_paused_pos_sec: float = 0.0
var _wechat_active_res_path: String = ""
var _active_radio_segment_id: StringName = &""
var _active_radio_duration_sec: float = 0.0
var _active_wechat_duration_sec: float = 0.0
var _active_ambience_path: String = ""

## Tracked external panel signal connections for clean detach on shutdown.
var _bound_connections: Array[Dictionary] = []


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	_build_players()
	load_all_manifests()


func _exit_tree() -> void:
	prepare_shutdown()


func load_all_manifests(
	radio_manifest_path: String = "",
	hero_manifest_path: String = "",
	foley_manifest_path: String = ""
) -> Dictionary:
	_radio_by_key.clear()
	_hero_v10_by_key.clear()
	_foley_by_key.clear()
	_ambience_v10_by_id.clear()

	_loaded_manifests["v9_voice_catalog"] = _catalog.load_all()
	if _family_boundary_locked:
		_catalog.set_family_boundary_locked(true)

	var radio_path: String = radio_manifest_path if radio_manifest_path != "" else _find_first_existing(RADIO_MANIFEST_CANDIDATES)
	var hero_path: String = hero_manifest_path if hero_manifest_path != "" else _find_first_existing(HERO_MANIFEST_CANDIDATES)
	var foley_path: String = foley_manifest_path if foley_manifest_path != "" else _find_first_existing(FOLEY_MANIFEST_CANDIDATES)

	_loaded_manifests["v10_radio_voice_manifest"] = _load_voice_manifest_into(radio_path, _radio_by_key)
	_loaded_manifests["v10_hero_lines_manifest"] = _load_voice_manifest_into(hero_path, _hero_v10_by_key)
	_loaded_manifests["v10_foley_manifest"] = _load_foley_manifest_into(foley_path, _foley_by_key)
	_load_ambience_manifest_into(foley_path, _ambience_v10_by_id)
	_loaded_manifests["v9_foley_bgm_manifest"] = _load_foley_manifest_into(FALLBACK_FOLEY_MANIFEST, _foley_by_key, false)

	var counts: Dictionary = get_manifest_counts()
	manifests_loaded.emit(counts)
	return counts


## Irreversible ethical boundary lock (mirrors ImplicitProfile & VoiceLineCatalog).
func set_family_boundary_locked(locked: bool) -> void:
	if _family_boundary_locked:
		return
	if locked:
		_family_boundary_locked = true
		_catalog.set_family_boundary_locked(true)


func is_family_boundary_locked() -> bool:
	return _family_boundary_locked


func is_entry_allowed(meta: Dictionary) -> bool:
	if not _family_boundary_locked:
		return true
	if meta.has("family_boundary_safe") and not bool(meta["family_boundary_safe"]):
		return false
	if meta.has("boundary_safe") and not bool(meta["boundary_safe"]):
		return false
	if bool(meta.get("family_boundary_excluded", false)):
		return false
	for field: String in ["thread_id", "speaker_branch_id", "cue_id", "voice_id", "res_path", "target_ogg_path"]:
		var val: String = String(meta.get(field, ""))
		if val == "":
			continue
		if _is_family_locked_identifier(val):
			return false
	return true


## Connects LateNightRadioPanel signals cleanly without hard compile-time class coupling.
func bind_radio_panel(panel: Node) -> void:
	if panel == null:
		return
	_connect_if_present(panel, &"segment_selected", Callable(self, "_on_radio_segment_signal"))
	_connect_if_present(panel, &"segment_play_requested", Callable(self, "_on_radio_segment_signal"))
	_connect_if_present(panel, &"channel_tuned", Callable(self, "_on_radio_channel_tuned"))
	_connect_if_present(panel, &"radio_stopped", Callable(self, "stop_radio"))
	_connect_if_present(panel, &"radio_closed", Callable(self, "stop_radio"))


## Connects WeChatPhonePanel signals cleanly without hard compile-time class coupling.
func bind_wechat_panel(panel: Node) -> void:
	if panel == null:
		return
	_connect_if_present(panel, &"voice_play_requested", Callable(self, "_on_wechat_voice_signal"))
	_connect_if_present(panel, &"voice_bar_pressed", Callable(self, "_on_wechat_voice_signal"))
	_connect_if_present(panel, &"voice_pause_requested", Callable(self, "pause_wechat_voice"))
	_connect_if_present(panel, &"voice_resume_requested", Callable(self, "resume_wechat_voice"))
	_connect_if_present(panel, &"voice_stop_requested", Callable(self, "stop_wechat_voice"))
	_connect_if_present(panel, &"phone_closed", Callable(self, "stop_wechat_voice"))


## Connects AmbientMicroEvents emitter signals cleanly without hard compile-time class coupling.
func bind_ambient_micro_events(source: Node) -> void:
	if source == null:
		return
	_connect_if_present(source, &"micro_event_triggered", Callable(self, "_on_micro_event_signal"))
	_connect_if_present(source, &"ambient_event_fired", Callable(self, "_on_micro_event_signal"))


func unbind_all() -> void:
	for conn: Dictionary in _bound_connections:
		var obj: Variant = conn.get("node", null)
		if obj is Node and is_instance_valid(obj as Node):
			var n: Node = obj as Node
			var sig: StringName = conn.get("signal", &"") as StringName
			var cb: Callable = conn.get("callable", Callable()) as Callable
			if n.has_signal(sig) and n.is_connected(sig, cb):
				n.disconnect(sig, cb)
	_bound_connections.clear()


## Plays a Late-Night Radio segment on Voice_Diegetic (never triggers Voice_Close ducking).
func play_radio_segment(segment_or_id: Variant, channel_id: StringName = &"") -> bool:
	_ensure_players()
	var meta: Dictionary = {}
	var seg_id: StringName = &""
	if segment_or_id is Dictionary:
		meta = segment_or_id as Dictionary
		seg_id = StringName(String(meta.get("segment_id", meta.get("voice_id", meta.get("cue_id", "")))))
	else:
		seg_id = StringName(String(segment_or_id))

	if not is_entry_allowed(meta) or (_family_boundary_locked and _is_family_locked_identifier(String(seg_id))):
		boundary_audio_silently_refused.emit(&"radio", seg_id)
		return false

	var res_path: String = resolve_v10_voice_path(seg_id, meta)
	if res_path == "":
		return false
	if _family_boundary_locked and _is_family_locked_identifier(res_path):
		boundary_audio_silently_refused.emit(&"radio", seg_id)
		return false

	var stream: AudioStream = _load_stream(res_path, false)
	if stream == null:
		return false

	_active_radio_segment_id = seg_id
	_active_radio_duration_sec = stream.get_length()
	_radio_player.bus = AudioBusNames.VOICE_DIEGETIC
	if _can_emit_hardware_audio():
		_radio_player.stop()
		_radio_player.stream = stream
		_radio_player.pitch_scale = 1.0
		_radio_player.volume_db = -3.0
		_radio_player.play()
	else:
		_radio_player.stream = null

	radio_segment_started.emit(seg_id, res_path, channel_id)
	return true


func stop_radio() -> void:
	_active_radio_segment_id = &""
	_active_radio_duration_sec = 0.0
	if _radio_player != null:
		_radio_player.stop()
		_radio_player.stream = null
	radio_stopped.emit()


## Plays a WeChat phone voice bar on Voice_Close with smooth MusicDuck ducking.
func play_wechat_voice(turn_or_id: Variant, thread_meta: Dictionary = {}) -> bool:
	_ensure_players()
	var meta: Dictionary = thread_meta.duplicate()
	var turn_id: StringName = &""
	if turn_or_id is Dictionary:
		var td: Dictionary = turn_or_id as Dictionary
		for k: Variant in td.keys():
			meta[k] = td[k]
		turn_id = StringName(String(td.get("turn_id", td.get("cue_id", td.get("voice_id", "")))))
	else:
		turn_id = StringName(String(turn_or_id))

	if not is_entry_allowed(meta) or (_family_boundary_locked and _is_family_locked_identifier(String(turn_id))):
		stop_wechat_voice()
		boundary_audio_silently_refused.emit(&"wechat", turn_id)
		return false

	var res_path: String = resolve_v10_voice_path(turn_id, meta)
	if res_path == "":
		return false
	if _family_boundary_locked and _is_family_locked_identifier(res_path):
		stop_wechat_voice()
		boundary_audio_silently_refused.emit(&"wechat", turn_id)
		return false

	var stream: AudioStream = _load_stream(res_path, false)
	if stream == null:
		return false

	_active_wechat_turn_id = turn_id
	_wechat_active_res_path = res_path
	_wechat_paused_pos_sec = 0.0
	_active_wechat_duration_sec = stream.get_length()
	_wechat_player.bus = AudioBusNames.VOICE_CLOSE
	_duck_music_for_wechat(true)

	if _can_emit_hardware_audio():
		_wechat_player.stop()
		_wechat_player.stream = stream
		_wechat_player.pitch_scale = 1.0
		_wechat_player.volume_db = -1.5
		_wechat_player.play(0.0)
	else:
		_wechat_player.stream = null

	wechat_voice_started.emit(turn_id, res_path)
	return true


func pause_wechat_voice() -> void:
	if _active_wechat_turn_id == &"":
		return
	if _wechat_player != null and _wechat_player.playing:
		_wechat_paused_pos_sec = maxf(0.0, _wechat_player.get_playback_position())
		_wechat_player.stop()
	_duck_music_for_wechat(false)
	wechat_voice_paused.emit(_active_wechat_turn_id, _wechat_paused_pos_sec)


func resume_wechat_voice() -> void:
	if _active_wechat_turn_id == &"" or _wechat_active_res_path == "":
		return
	_ensure_players()
	_duck_music_for_wechat(true)
	if _can_emit_hardware_audio():
		var stream: AudioStream = _load_stream(_wechat_active_res_path, false)
		if stream != null:
			_wechat_player.bus = AudioBusNames.VOICE_CLOSE
			_wechat_player.stream = stream
			_wechat_player.pitch_scale = 1.0
			_wechat_player.play(_wechat_paused_pos_sec)
	wechat_voice_started.emit(_active_wechat_turn_id, _wechat_active_res_path)


func stop_wechat_voice(_reason: Variant = null) -> void:
	var ended_id: StringName = _active_wechat_turn_id
	_active_wechat_turn_id = &""
	_wechat_active_res_path = ""
	_wechat_paused_pos_sec = 0.0
	_active_wechat_duration_sec = 0.0
	if _wechat_player != null:
		_wechat_player.stop()
		_wechat_player.stream = null
	_duck_music_for_wechat(false)
	if ended_id != &"":
		wechat_voice_finished.emit(ended_id)


func get_active_audio_duration_sec() -> float:
	if _active_wechat_turn_id != &"" and _active_wechat_duration_sec > 0.0:
		return _active_wechat_duration_sec
	if _active_radio_segment_id != &"" and _active_radio_duration_sec > 0.0:
		return _active_radio_duration_sec
	return 0.0


## Plays a v10 bespoke hero character line on its canonical AUD-4 voice bus (Voice_Close or Voice_Diegetic).
func play_v10_hero_line(beat_or_cue_id: StringName, extra_meta: Dictionary = {}) -> bool:
	_ensure_players()
	var key: String = String(beat_or_cue_id)
	var entry: Dictionary = _hero_v10_by_key.get(key, {}) as Dictionary
	var meta: Dictionary = entry.duplicate()
	for k: Variant in extra_meta.keys():
		meta[k] = extra_meta[k]
	if not is_entry_allowed(meta) or (_family_boundary_locked and _is_family_locked_identifier(key)):
		boundary_audio_silently_refused.emit(&"hero_line", beat_or_cue_id)
		return false
	var res_path: String = resolve_v10_voice_path(beat_or_cue_id, meta)
	if res_path == "":
		return false
	if _family_boundary_locked and _is_family_locked_identifier(res_path):
		boundary_audio_silently_refused.emit(&"hero_line", beat_or_cue_id)
		return false
	var stream: AudioStream = _load_stream(res_path, false)
	if stream == null:
		return false
	var raw_bus: String = String(meta.get("intended_bus", meta.get("bus", "Voice_Close")))
	var target_bus: StringName = AudioBusNames.canonicalize_voice_bus(StringName(raw_bus))
	if target_bus == &"":
		target_bus = AudioBusNames.VOICE_CLOSE
	var player: AudioStreamPlayer = _wechat_player if target_bus == AudioBusNames.VOICE_CLOSE else _radio_player
	player.bus = target_bus
	if target_bus == AudioBusNames.VOICE_CLOSE:
		_active_wechat_turn_id = beat_or_cue_id
		_wechat_active_res_path = res_path
		_duck_music_for_wechat(true)
	if _can_emit_hardware_audio():
		player.stop()
		player.stream = stream
		player.pitch_scale = 1.0
		player.volume_db = -1.5 if target_bus == AudioBusNames.VOICE_CLOSE else -3.0
		player.play(0.0)
	else:
		player.stream = null
	hero_line_started.emit(beat_or_cue_id, res_path, target_bus)
	return true


## Triggers an AmbientMicroEvent's SFX on SFX bus (silently refusing boundary-unsafe events when locked).
func trigger_ambient_micro_event(event_data: Dictionary) -> bool:
	var ev_id: StringName = StringName(String(event_data.get("event_id", event_data.get("id", "micro_event"))))
	if not is_entry_allowed(event_data):
		boundary_audio_silently_refused.emit(&"micro_event", ev_id)
		return false
	var sfx_id: StringName = StringName(String(event_data.get("sfx_id", "")))
	if sfx_id == &"":
		return false
	var ok: bool = play_v10_foley(sfx_id, -2.5)
	if ok:
		micro_event_sfx_played.emit(ev_id, sfx_id)
	return ok


func play_v10_foley(sfx_id: StringName, volume_db_offset: float = 0.0) -> bool:
	_ensure_players()
	var res_path: String = resolve_v10_foley_path(sfx_id)
	if res_path == "":
		return false
	var stream: AudioStream = _load_stream(res_path, false)
	if stream == null:
		return false
	_sfx_player.bus = AudioBusNames.SFX
	if _can_emit_hardware_audio():
		_sfx_player.stream = stream
		_sfx_player.pitch_scale = randf_range(0.97, 1.03)
		_sfx_player.volume_db = clampf(volume_db_offset + randf_range(-1.0, 0.8), -18.0, 3.0)
		_sfx_player.play()
	else:
		_sfx_player.stream = null
	return true


func set_scene_ambience(scene_or_amb_id: StringName) -> bool:
	_ensure_players()
	var key: String = String(scene_or_amb_id)
	var res_path: String = ""
	if _ambience_v10_by_id.has(key):
		res_path = String(_ambience_v10_by_id[key].get("res_path", ""))
	if res_path == "" and SCENE_TO_AMBIENCE_PATH.has(key):
		res_path = SCENE_TO_AMBIENCE_PATH[key]
	if res_path == "" and key.begins_with("res://"):
		res_path = key
	if res_path == "" or not _path_exists(res_path):
		return false
	var stream: AudioStream = _load_stream(res_path, true)
	if stream == null:
		return false
	_active_ambience_path = res_path
	_ambience_player.bus = AudioBusNames.AMBIENCE
	if _can_emit_hardware_audio():
		_ambience_player.stop()
		_ambience_player.stream = stream
		_ambience_player.volume_db = 0.0
		_ambience_player.play()
	else:
		_ambience_player.stream = null
	return true


func resolve_v10_voice_path(key: StringName, hint_meta: Dictionary = {}) -> String:
	# 1. Explicit existing path inside hint_meta
	for p_field: String in ["res_path", "target_ogg_path", "ogg_path", "stream_path"]:
		var candidate: String = String(hint_meta.get(p_field, ""))
		if candidate.begins_with("res://") and _path_exists(candidate):
			return candidate

	# 2. Candidate lookup keys from hint_meta + key
	var keys: Array[String] = []
	var k_str: String = String(key)
	if k_str != "":
		keys.append(k_str)
	for field: String in ["voice_id", "cue_id", "script_cue_id", "segment_id", "speaker_branch_id"]:
		var v: String = String(hint_meta.get(field, ""))
		if v != "" and not keys.has(v):
			keys.append(v)

	# 3. Search v10 hero lines -> v10 radio manifest -> v9 VoiceLineCatalog
	for k: String in keys:
		if _hero_v10_by_key.has(k):
			var p: String = String(_hero_v10_by_key[k].get("res_path", ""))
			if _path_exists(p):
				return p
		if _radio_by_key.has(k):
			var p: String = String(_radio_by_key[k].get("res_path", ""))
			if _path_exists(p):
				return p

	for k: String in keys:
		var fallback: String = _catalog.resolve_voice_ogg(&"", StringName(k))
		if fallback != "" and _path_exists(fallback):
			return fallback
	return ""


func resolve_v10_foley_path(sfx_id: StringName) -> String:
	var key: String = String(sfx_id)
	if key == "":
		return ""
	if _foley_by_key.has(key):
		var p: String = String(_foley_by_key[key].get("res_path", ""))
		if _path_exists(p):
			return p
	for prefix: String in ["v10_sfx_", "sfx_"]:
		var prefixed: String = prefix + key
		if _foley_by_key.has(prefixed):
			var p2: String = String(_foley_by_key[prefixed].get("res_path", ""))
			if _path_exists(p2):
				return p2
	var direct_sfx: String = "res://assets/audio/sfx/%s.ogg" % key
	if _path_exists(direct_sfx):
		return direct_sfx
	return ""


func get_manifest_counts() -> Dictionary:
	var v9_counts: Dictionary = _catalog.get_counts()
	return {
		"loaded_manifests": _loaded_manifests.duplicate(),
		"v10_radio_entries": _radio_by_key.size(),
		"v10_hero_entries": _hero_v10_by_key.size(),
		"v10_ambient_entries": _ambience_v10_by_id.size(),
		"foley_entries": _foley_by_key.size(),
		"v9_voice_entries": int(v9_counts.get("voice_manifest_entries", 0)),
		"v9_hero_entries": int(v9_counts.get("hero_lines_entries", 0)),
		"v9_story_bindings": int(v9_counts.get("story_bindings_by_beat", 0)),
	}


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
		"family_boundary_locked": _family_boundary_locked,
	}


func prepare_shutdown() -> void:
	set_process(false)
	set_physics_process(false)
	unbind_all()
	_kill_duck_tween()
	_active_wechat_turn_id = &""
	_wechat_active_res_path = ""
	_wechat_paused_pos_sec = 0.0
	_active_radio_segment_id = &""
	_active_ambience_path = ""
	for p: AudioStreamPlayer in [_wechat_player, _radio_player, _sfx_player, _ambience_player]:
		if p != null:
			p.stop()
			p.stream = null
	var duck_idx: int = AudioServer.get_bus_index(AudioBusNames.MUSIC_DUCK)
	if duck_idx >= 0:
		AudioServer.set_bus_volume_db(duck_idx, 0.0)
	_catalog.clear()


func _build_players() -> void:
	if _wechat_player == null:
		_wechat_player = AudioStreamPlayer.new()
		_wechat_player.name = "V10WeChatVoicePlayer"
		_wechat_player.bus = AudioBusNames.VOICE_CLOSE
		_wechat_player.finished.connect(_on_wechat_player_finished)
		add_child(_wechat_player)
	if _radio_player == null:
		_radio_player = AudioStreamPlayer.new()
		_radio_player.name = "V10RadioDiegeticPlayer"
		_radio_player.bus = AudioBusNames.VOICE_DIEGETIC
		add_child(_radio_player)
	if _sfx_player == null:
		_sfx_player = AudioStreamPlayer.new()
		_sfx_player.name = "V10MicroEventSfxPlayer"
		_sfx_player.bus = AudioBusNames.SFX
		_sfx_player.max_polyphony = 6
		add_child(_sfx_player)
	if _ambience_player == null:
		_ambience_player = AudioStreamPlayer.new()
		_ambience_player.name = "V10SceneAmbiencePlayer"
		_ambience_player.bus = AudioBusNames.AMBIENCE
		add_child(_ambience_player)


func _ensure_players() -> void:
	if _wechat_player == null or _radio_player == null or _sfx_player == null or _ambience_player == null:
		_build_players()


func _on_radio_segment_signal(segment_or_id: Variant) -> void:
	play_radio_segment(segment_or_id)


func _on_radio_channel_tuned(_channel_id: Variant) -> void:
	if not play_v10_foley(&"v10_sfx_radio_dial_static", -3.0):
		play_v10_foley(&"sfx_radio_tune", -3.0)


func _on_wechat_voice_signal(turn_or_id: Variant) -> void:
	play_wechat_voice(turn_or_id)


func _on_micro_event_signal(event_data: Variant) -> void:
	if event_data is Dictionary:
		trigger_ambient_micro_event(event_data as Dictionary)


func _on_wechat_player_finished() -> void:
	var ended_id: StringName = _active_wechat_turn_id
	_active_wechat_turn_id = &""
	_wechat_paused_pos_sec = 0.0
	_duck_music_for_wechat(false)
	if ended_id != &"":
		wechat_voice_finished.emit(ended_id)


func _duck_music_for_wechat(active: bool) -> void:
	var duck_idx: int = AudioServer.get_bus_index(AudioBusNames.MUSIC_DUCK)
	if duck_idx < 0:
		return
	var target_db: float = WECHAT_DUCK_DB if active else 0.0
	var dur: float = DUCK_ATTACK_SEC if active else DUCK_RELEASE_SEC
	_kill_duck_tween()
	if not is_inside_tree() or not _can_emit_hardware_audio():
		AudioServer.set_bus_volume_db(duck_idx, target_db)
		return
	var from_db: float = AudioServer.get_bus_volume_db(duck_idx)
	_duck_tween = create_tween()
	_duck_tween.tween_method(_set_music_duck_db, from_db, target_db, dur)


func _set_music_duck_db(db_val: float) -> void:
	var duck_idx: int = AudioServer.get_bus_index(AudioBusNames.MUSIC_DUCK)
	if duck_idx >= 0:
		AudioServer.set_bus_volume_db(duck_idx, db_val)


func _kill_duck_tween() -> void:
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_tween = null


func _connect_if_present(node: Node, sig: StringName, cb: Callable) -> void:
	if node.has_signal(sig) and not node.is_connected(sig, cb):
		node.connect(sig, cb)
		_bound_connections.append({"node": node, "signal": sig, "callable": cb})


func _load_voice_manifest_into(path: String, target: Dictionary[String, Dictionary]) -> bool:
	if path == "" or not FileAccess.file_exists(path):
		return false
	var raw: String = FileAccess.get_file_as_string(path)
	var parser := JSON.new()
	if parser.parse(raw) != OK or not (parser.data is Dictionary):
		return false
	var root: Dictionary = parser.data as Dictionary
	var lists: Array[String] = ["voices", "segments", "entries", "lines"]
	var added: int = 0
	for list_key: String in lists:
		var arr_raw: Variant = root.get(list_key, null)
		if not (arr_raw is Array):
			continue
		for item: Variant in (arr_raw as Array):
			if not (item is Dictionary):
				continue
			var entry: Dictionary = item as Dictionary
			for key_field: String in ["cue_id", "id", "voice_id", "segment_id", "script_cue_id", "target_beat_id"]:
				var raw_k: Variant = entry.get(key_field, null)
				if raw_k is String:
					var k: String = raw_k as String
					if k != "":
						target[k] = entry
						added += 1
	return added > 0


func _load_ambience_manifest_into(path: String, target: Dictionary[String, Dictionary]) -> bool:
	if path == "" or not FileAccess.file_exists(path):
		return false
	var raw: String = FileAccess.get_file_as_string(path)
	var parser := JSON.new()
	if parser.parse(raw) != OK or not (parser.data is Dictionary):
		return false
	var root: Dictionary = parser.data as Dictionary
	var added: int = 0
	for list_key: String in ["ambient_loops", "ambient_assets"]:
		var arr_raw: Variant = root.get(list_key, null)
		if not (arr_raw is Array):
			continue
		for item: Variant in (arr_raw as Array):
			if not (item is Dictionary):
				continue
			var entry: Dictionary = item as Dictionary
			var raw_aid: Variant = entry.get("asset_id", entry.get("id", null))
			if raw_aid is String:
				var aid: String = raw_aid as String
				if aid != "":
					target[aid] = entry
					added += 1
	return added > 0


func _load_foley_manifest_into(path: String, target: Dictionary[String, Dictionary], overwrite: bool = true) -> bool:
	if path == "" or not FileAccess.file_exists(path):
		return false
	var raw: String = FileAccess.get_file_as_string(path)
	var parser := JSON.new()
	if parser.parse(raw) != OK or not (parser.data is Dictionary):
		return false
	var root: Dictionary = parser.data as Dictionary
	var added: int = 0
	for list_key: String in ["foley_sfx", "sfx_assets", "entries", "sfx"]:
		var arr_raw: Variant = root.get(list_key, null)
		if not (arr_raw is Array):
			continue
		for item: Variant in (arr_raw as Array):
			if not (item is Dictionary):
				continue
			var entry: Dictionary = item as Dictionary
			var raw_aid: Variant = entry.get("asset_id", entry.get("sfx_id", entry.get("id", null)))
			if raw_aid is String:
				var aid: String = raw_aid as String
				if aid != "" and (overwrite or not target.has(aid)):
					target[aid] = entry
					added += 1
	return added > 0


func _find_first_existing(candidates: PackedStringArray) -> String:
	for p: String in candidates:
		if FileAccess.file_exists(p):
			return p
	return ""


func _is_family_locked_identifier(value: String) -> bool:
	var low: String = value.to_lower()
	return (
		low.contains("home_voice_f")
		or low.contains("home_voice_m")
		or low.contains("p0_voice_home")
		or low.contains("vo_p0_voice_home")
		or low.contains("wechat_mom")
		or low.contains("wechat_family")
	)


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
		if stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = true
		elif stream is AudioStreamWAV:
			(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	return stream


func _path_exists(res_path: String) -> bool:
	if res_path == "":
		return false
	return ResourceLoader.exists(res_path) or FileAccess.file_exists(res_path)


## Guards AudioStreamPlayer.play() under headless Dummy driver (non-movie runs) for 0 ObjectDB leaks.
func _can_emit_hardware_audio() -> bool:
	return AudioServer.get_driver_name() != "Dummy" or not Engine.get_write_movie_path().is_empty()


func _collect_players(node: Node, out: Array[AudioStreamPlayer]) -> void:
	if node is AudioStreamPlayer:
		out.append(node as AudioStreamPlayer)
	for child: Node in node.get_children():
		_collect_players(child, out)
