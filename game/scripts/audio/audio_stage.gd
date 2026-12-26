extends Node

## Autoload #2: AudioStage (no class_name to avoid colliding with the [autoload] singleton).
## Full Stage 2 warm multi-age real-human voice & soundscape runtime for 《给明天留一份》.
## Uses exact AUD-4 9-bus layout:
##   Master, Music, MusicDuck, Ambience, SFX, Voice_Close, Voice_Diegetic, UI, MicCapture
## ZERO AudioStreamPlayers route to Master. MicCapture stays permanently muted.

signal voice_started(cue: VoiceCue, duration_sec: float)
signal voice_finished(cue_id: StringName)
signal voice_state_changed(state: VoiceNoteViewState)
signal mic_presence_updated(level_db: float, active_sec: float)
signal mic_presence_completed(source: StringName)
signal diegetic_bed_started(cue_id: StringName, scene_id: StringName)

const DEFAULT_MANIFEST_PATH: String = "res://data/audio/voice_manifest.json"
const HERO_LINES_MANIFEST_PATH: String = "res://data/audio/hero_lines_manifest.json"
const STORY_VOICE_BINDINGS_PATH: String = "res://data/audio/story_voice_bindings.json"
## v9 default policy (5B): keep ambient (3), music (4), sfx (11), and dynamic beds/ (35),
## silence main-line dialogue VO and F5-TTS hero lines, and permanently disable hardware mic.
const AMBIENT_BEDS_ONLY: bool = true
const F5_TTS_PATH_SEGMENT: String = "voices/lines/"
const VOICE_RELATIVE_GAP_DB: float = 1.5
const MUSIC_BASE_DB: float = -8.0
const AMBIENCE_BASE_DB: float = -10.0
const SFX_BASE_DB: float = -2.0
const VOICE_CLOSE_BASE_DB: float = -1.5
const VOICE_DIEGETIC_BASE_DB: float = -3.0
const UI_BASE_DB: float = -6.0

const DUCK_ATTACK_SEC: float = 0.18
const DUCK_RELEASE_SEC: float = 0.40
const SILENCE_WINDOW_ATTACK_SEC: float = 0.25
const SILENCE_WINDOW_RELEASE_SEC: float = 0.40
const SILENCE_WINDOW_DB: float = -12.0
const AMBIENCE_CROSSFADE_SEC: float = 1.2
const BED_MIN_GAP_SEC: float = 8.0
const BED_HISTORY_LIMIT: int = 8

## Maps both canonical Stage 2 scene IDs (scene_00..scene_05) and AUD-4 scene IDs to bed & ambience keys.
const SCENE_TO_BED_KEY: Dictionary[String, String] = {
	"scene_00": "balcony",
	"scene_00_title_warm_window": "balcony",
	"scene_01": "prologue_bus",
	"scene_01_rain_commute_store": "prologue_bus",
	"scene_02": "balcony",
	"scene_02_apt_night_desk": "balcony",
	"scene_03": "hallway",
	"scene_03_hallway_outage_awning": "hallway",
	"scene_04": "hallway",
	"scene_04_dusk_doorway_kitchen": "hallway",
	"scene_05": "morning",
	"scene_05_morning_open_window": "morning",
	"prologue_bus": "prologue_bus",
	"convenience_store": "convenience_store",
	"hallway": "hallway",
	"balcony": "balcony",
	"awning": "awning",
	"breakfast_street": "breakfast_street",
	"morning": "morning",
}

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
	"hallway": "amb_room_warm",
	"awning": "amb_room_warm",
	"dining_table": "amb_room_warm",
	"breakfast_street": "amb_morning_breeze",
	"morning": "amb_morning_breeze",
}

const SFX_ALIASES: Dictionary[String, String] = {
	"ceramic_tap": "sfx_ceramic_tap",
	"bowl_tap": "sfx_ceramic_tap",
	"cup_warm": "sfx_ceramic_tap",
	"lamp_click": "sfx_lamp_click",
	"switch_lamp": "sfx_lamp_click",
	"paper_rustle": "sfx_paper_rustle",
	"journal_page": "sfx_paper_rustle",
	"ui_click": "sfx_lamp_click",
	"ui_paper": "sfx_paper_rustle",
	"ui_confirm": "sfx_paper_rustle",
}

var _manifest_loaded: bool = false
var _manifest_summary: Dictionary = {}
var _cast_index: Dictionary = {}
var _audio_cues: Dictionary = {}

## Indexed manifest tables
var _voices_by_cue_id: Dictionary[String, Dictionary] = {}
var _voices_by_beat_id: Dictionary[String, Dictionary] = {}
var _hero_lines_by_id: Dictionary[String, Dictionary] = {}
var _voices_by_branch: Dictionary[String, Dictionary] = {}
var _voices_by_voice_id: Dictionary[String, Dictionary] = {}
var _beds_by_scene: Dictionary[String, Array] = {}
var _all_beds: Array[Dictionary] = []
var _voices_by_age_group: Dictionary[String, Array] = {}
var _ambient_by_id: Dictionary[String, Dictionary] = {}
var _sfx_by_id: Dictionary[String, Dictionary] = {}
var _stream_cache: Dictionary[String, AudioStream] = {}

## Runtime state
var ambient_beds_only: bool = AMBIENT_BEDS_ONLY
var _family_boundary_locked: bool = false
var _active_cue: VoiceCue = null
var _settings_mic_enabled: bool = false
var _settings_mic_forced_unavailable: bool = true
var _active_ambience_id: String = ""
var _active_music_stem_level: int = 0
var _active_bed_scene: String = ""
var _bed_scheduler_active: bool = false
var _bed_wait_sec: float = 0.0
var _bed_history: Array[String] = []
var _last_bed_age_group: String = ""
var _bed_rng: RandomNumberGenerator = RandomNumberGenerator.new()

## Ducking & silence window coordination (both act cleanly on MusicDuck, never touching user Music slider)
var _voice_duck_db: float = 0.0
var _silence_window_duck_db: float = 0.0
var _silence_window_active: bool = false
var _duck_tween: Tween = null
var _silence_timer_tween: Tween = null
var _ambience_tween: Tween = null
var _music_tween: Tween = null

## Audio nodes (ZERO players on Master!)
var _voice_note_player: VoiceNotePlayer = null
var _mic_sensor: MicPresenceSensor = null
var _ambience_a: AudioStreamPlayer = null
var _ambience_b: AudioStreamPlayer = null
var _ambience_using_a: bool = true
var _bed_player: AudioStreamPlayer = null
var _sfx_player: AudioStreamPlayer = null
var _ui_player: AudioStreamPlayer = null
var _music_player: AudioStreamPlayer = null


func _ready() -> void:
	_bed_rng.seed = 104729
	_settings_mic_enabled = false
	_settings_mic_forced_unavailable = true
	_enforce_mic_bus_muted()
	_build_audio_rig()
	load_voice_manifest(DEFAULT_MANIFEST_PATH)
	if not ambient_beds_only:
		load_hero_lines_manifest(HERO_LINES_MANIFEST_PATH)
	load_story_voice_bindings(STORY_VOICE_BINDINGS_PATH)
	set_process(false)


func _exit_tree() -> void:
	prepare_shutdown()


func load_voice_manifest(manifest_path: String = DEFAULT_MANIFEST_PATH) -> bool:
	if manifest_path == "" or not FileAccess.file_exists(manifest_path):
		return false
	var raw_text: String = FileAccess.get_file_as_string(manifest_path)
	var parser := JSON.new()
	if parser.parse(raw_text) != OK or not (parser.data is Dictionary):
		push_error("AudioStage: failed to parse manifest %s" % manifest_path)
		return false
	var root: Dictionary = parser.data as Dictionary
	_index_manifest(root)
	_manifest_loaded = true
	return true


func load_hero_lines_manifest(manifest_path: String = HERO_LINES_MANIFEST_PATH) -> bool:
	_hero_lines_by_id.clear()
	if ambient_beds_only:
		return false
	if manifest_path == "" or not FileAccess.file_exists(manifest_path):
		return false
	var raw_text: String = FileAccess.get_file_as_string(manifest_path)
	var parser := JSON.new()
	if parser.parse(raw_text) != OK or not (parser.data is Dictionary):
		push_error("AudioStage: failed to parse hero lines manifest %s" % manifest_path)
		return false
	var root: Dictionary = parser.data as Dictionary
	var voices_raw: Variant = root.get("voices", [])
	if not (voices_raw is Array):
		return false
	for item: Variant in (voices_raw as Array):
		if not (item is Dictionary):
			continue
		var entry: Dictionary = item as Dictionary
		if _is_f5_tts_path(String(entry.get("res_path", ""))):
			continue
		var line_id: String = String(entry.get("id", entry.get("cue_id", "")))
		var cue_id: String = String(entry.get("cue_id", line_id))
		var script_cue_id: String = String(entry.get("script_cue_id", ""))
		if line_id != "":
			_hero_lines_by_id[line_id] = entry
			_voices_by_cue_id[line_id] = entry
		if cue_id != "":
			_hero_lines_by_id[cue_id] = entry
			_voices_by_cue_id[cue_id] = entry
		if script_cue_id != "":
			_hero_lines_by_id[script_cue_id] = entry
			_voices_by_cue_id[script_cue_id] = entry
	return not _hero_lines_by_id.is_empty()


func load_story_voice_bindings(bindings_path: String = STORY_VOICE_BINDINGS_PATH) -> bool:
	if bindings_path == "" or not FileAccess.file_exists(bindings_path):
		return false
	var raw_text: String = FileAccess.get_file_as_string(bindings_path)
	var parser := JSON.new()
	if parser.parse(raw_text) != OK or not (parser.data is Dictionary):
		push_error("AudioStage: failed to parse story voice bindings %s" % bindings_path)
		return false
	var root: Dictionary = parser.data as Dictionary
	_voices_by_beat_id.clear()
	var by_cue_raw: Variant = root.get("by_cue_id", {})
	if by_cue_raw is Dictionary:
		var by_cue: Dictionary = by_cue_raw as Dictionary
		for cid_v: Variant in by_cue.keys():
			var item: Variant = by_cue[cid_v]
			if item is Dictionary:
				var normalized: Dictionary = (item as Dictionary).duplicate()
				if _is_f5_tts_path(String(normalized.get("res_path", ""))):
					continue
				if normalized.has("bus") and not normalized.has("intended_bus"):
					normalized["intended_bus"] = normalized["bus"]
				_voices_by_cue_id[str(cid_v)] = normalized
	var by_beat_raw: Variant = root.get("by_beat_id", {})
	if by_beat_raw is Dictionary:
		var by_beat: Dictionary = by_beat_raw as Dictionary
		for bid_v: Variant in by_beat.keys():
			var item: Variant = by_beat[bid_v]
			if item is Dictionary:
				var normalized: Dictionary = (item as Dictionary).duplicate()
				if _is_f5_tts_path(String(normalized.get("res_path", ""))):
					continue
				if normalized.has("bus") and not normalized.has("intended_bus"):
					normalized["intended_bus"] = normalized["bus"]
				_voices_by_beat_id[str(bid_v)] = normalized
	return not _voices_by_beat_id.is_empty()


func is_ambient_beds_only() -> bool:
	return ambient_beds_only


func resolve_voice_ogg(beat_id: StringName, voice_key: StringName = &"") -> String:
	if ambient_beds_only:
		return ""
	var bid: String = String(beat_id)
	if bid != "" and _voices_by_beat_id.has(bid):
		var beat_entry: Dictionary = _voices_by_beat_id[bid]
		if _is_entry_blocked_by_family_boundary(beat_entry):
			return ""
		var beat_path: String = String(beat_entry.get("res_path", ""))
		return "" if _is_f5_tts_path(beat_path) else beat_path
	var vk: String = String(voice_key)
	if vk != "":
		if _family_boundary_locked and _is_family_voice_identifier(vk):
			return ""
		for table: Dictionary in [_voices_by_cue_id, _hero_lines_by_id, _voices_by_branch, _voices_by_voice_id]:
			if table.has(vk):
				var e: Dictionary = table[vk] as Dictionary
				if _is_entry_blocked_by_family_boundary(e):
					return ""
				var ep: String = String(e.get("res_path", ""))
				return "" if _is_f5_tts_path(ep) else ep
	return ""


func play_voice_for_beat(
	beat_id: StringName,
	dialect: NarrativeTypes.DialectAffinity = NarrativeTypes.DialectAffinity.MANDARIN,
	cast_seed: int = 104729
) -> bool:
	if ambient_beds_only:
		return false
	var bid: String = String(beat_id)
	if bid == "" or not _voices_by_beat_id.has(bid):
		return false
	var entry: Dictionary = _voices_by_beat_id[bid]
	if _is_entry_blocked_by_family_boundary(entry):
		return false
	var rp: String = String(entry.get("res_path", ""))
	if _is_f5_tts_path(rp):
		return false
	var cue := VoiceCue.new()
	cue.cue_id = StringName(String(entry.get("cue_id", bid)))
	cue.stream_path = rp
	cue.character_voice_key = StringName(String(entry.get("speaker_branch_id", "")))
	cue.bus_name = StringName(String(entry.get("intended_bus", entry.get("bus", "Voice_Close"))))
	play_voice(cue, dialect, cast_seed)
	return true


func configure(cast_index: Dictionary, audio_cues: Dictionary) -> void:
	_cast_index = cast_index.duplicate(true)
	_audio_cues = audio_cues.duplicate(true)
	if _cast_index.has("voices") or _cast_index.has("ambient_assets"):
		_index_manifest(_cast_index)
		_manifest_loaded = true


func apply_settings(settings: Dictionary) -> void:
	_set_bus_linear(AudioBusNames.MASTER, float(settings.get("master_linear", 1.0)), 0.0)
	_set_bus_linear(AudioBusNames.MUSIC, float(settings.get("music_linear", 0.85)), MUSIC_BASE_DB)
	_set_bus_linear(AudioBusNames.AMBIENCE, float(settings.get("ambience_linear", 0.85)), AMBIENCE_BASE_DB)
	_set_bus_linear(AudioBusNames.SFX, float(settings.get("sfx_linear", 0.90)), SFX_BASE_DB)
	var voice_lin: float = float(settings.get("voice_linear", 1.0))
	_set_bus_linear(AudioBusNames.VOICE_CLOSE, voice_lin, VOICE_CLOSE_BASE_DB)
	_set_bus_linear(AudioBusNames.VOICE_DIEGETIC, voice_lin, VOICE_CLOSE_BASE_DB - VOICE_RELATIVE_GAP_DB)
	_set_bus_linear(AudioBusNames.UI, float(settings.get("ui_linear", 0.85)), UI_BASE_DB)
	_settings_mic_enabled = false
	_settings_mic_forced_unavailable = true
	if _mic_sensor != null:
		_mic_sensor.set_opt_in_enabled(false)
		_mic_sensor.set_force_mic_unavailable(true)
	_enforce_mic_bus_muted()


## Irreversible family boundary safety lock (mirrors ImplicitProfile).
func set_family_boundary_locked(locked: bool) -> void:
	if _family_boundary_locked:
		return
	if locked:
		_family_boundary_locked = true


func is_family_boundary_locked() -> bool:
	return _family_boundary_locked


func play_voice(
	cue: VoiceCue,
	dialect: NarrativeTypes.DialectAffinity = NarrativeTypes.DialectAffinity.MANDARIN,
	cast_seed: int = 104729
) -> void:
	if cue == null or ambient_beds_only:
		return
	_ensure_rig()
	var resolved: Dictionary = _resolve_voice_cue(cue, dialect, cast_seed)
	if bool(resolved.get("blocked", false)):
		return
	_active_cue = cue
	var stream: AudioStream = resolved.get("stream", null) as AudioStream
	var metadata: Dictionary = resolved.get("metadata", {}) as Dictionary
	var safe_bus: StringName = AudioBusNames.canonicalize_voice_bus(cue.bus_name)
	if safe_bus == &"":
		safe_bus = AudioBusNames.VOICE_CLOSE

	if safe_bus == AudioBusNames.VOICE_CLOSE:
		_set_voice_duck_db(clampf(cue.duck_music_db, -14.0, 0.0))
		if _bed_player != null and _bed_player.playing:
			_bed_player.stop()
	else:
		_set_voice_duck_db(0.0)

	_voice_note_player.play_resolved(cue, stream, metadata)


func play_voice_by_id(
	cue_id: StringName,
	dialect: NarrativeTypes.DialectAffinity = NarrativeTypes.DialectAffinity.MANDARIN,
	cast_seed: int = 104729
) -> void:
	if ambient_beds_only:
		return
	var cue := VoiceCue.new()
	cue.cue_id = cue_id
	var key: String = String(cue_id)
	if _voices_by_cue_id.has(key):
		var entry: Dictionary = _voices_by_cue_id[key]
		cue.stream_path = String(entry.get("res_path", ""))
		cue.character_voice_key = StringName(String(entry.get("speaker_branch_id", "")))
		cue.bus_name = StringName(String(entry.get("intended_bus", "Voice_Close")))
	elif _voices_by_branch.has(key):
		var entry: Dictionary = _voices_by_branch[key]
		cue.stream_path = String(entry.get("res_path", ""))
		cue.character_voice_key = StringName(key)
		cue.bus_name = StringName(String(entry.get("intended_bus", "Voice_Close")))
	play_voice(cue, dialect, cast_seed)


func press_hold_voice() -> void:
	_ensure_rig()
	_voice_note_player.press_hold_to_listen()
	if _voice_note_player.is_active_voice_close():
		_set_voice_duck_db(_current_voice_duck_target())


func release_pause_voice() -> void:
	_ensure_rig()
	_voice_note_player.release_to_pause()
	_set_voice_duck_db(0.0)


func pause_voice() -> void:
	_ensure_rig()
	_voice_note_player.pause()
	_set_voice_duck_db(0.0)


func resume_voice() -> void:
	_ensure_rig()
	_voice_note_player.resume()
	if _voice_note_player.is_active_voice_close():
		_set_voice_duck_db(_current_voice_duck_target())


func replay_voice() -> void:
	_ensure_rig()
	_voice_note_player.replay()
	if _voice_note_player.is_active_voice_close():
		_set_voice_duck_db(_current_voice_duck_target())


func hold_voice_at(position_sec: float) -> void:
	_ensure_rig()
	_voice_note_player.seek_and_hold(position_sec)
	_set_voice_duck_db(0.0)


func stop_voice() -> void:
	_ensure_rig()
	_voice_note_player.stop()
	_set_voice_duck_db(0.0)


func play_sfx(sfx_id: StringName) -> void:
	_ensure_rig()
	var path: String = _resolve_sfx_path(sfx_id)
	if path == "":
		return
	var stream: AudioStream = _load_stream_cached(path, false)
	if stream == null:
		return
	_sfx_player.bus = AudioBusNames.SFX
	_sfx_player.stream = stream
	_sfx_player.pitch_scale = randf_range(0.97, 1.03)
	if _can_emit_hardware_audio():
		_sfx_player.play()


func play_ui(sfx_id: StringName) -> void:
	_ensure_rig()
	var path: String = _resolve_sfx_path(sfx_id)
	if path == "":
		path = _resolve_sfx_path(&"sfx_paper_rustle")
	if path == "":
		return
	var stream: AudioStream = _load_stream_cached(path, false)
	if stream == null:
		return
	_ui_player.bus = AudioBusNames.UI
	_ui_player.stream = stream
	_ui_player.pitch_scale = randf_range(0.98, 1.02)
	if _can_emit_hardware_audio():
		_ui_player.play()


func set_scene_sound(ambience_id: StringName, stem_level: int = 0) -> void:
	_ensure_rig()
	var req_key: String = String(ambience_id)
	_active_music_stem_level = clampi(stem_level, 0, 3)

	var resolved_amb: String = _resolve_ambience_id(req_key)
	if resolved_amb != "" and resolved_amb != _active_ambience_id:
		_crossfade_ambience(resolved_amb)

	if SCENE_TO_BED_KEY.has(req_key):
		start_scene_voice_bed(StringName(SCENE_TO_BED_KEY[req_key]))

	_update_music_stem_level(_active_music_stem_level)


func start_scene_voice_bed(scene_id: StringName) -> void:
	_ensure_rig()
	var key: String = String(scene_id)
	var bed_scene: String = SCENE_TO_BED_KEY.get(key, key)
	_active_bed_scene = bed_scene
	_bed_scheduler_active = _beds_by_scene.has(bed_scene) or not _all_beds.is_empty()
	_bed_wait_sec = 2.5
	set_process(_bed_scheduler_active)


func stop_scene_voice_bed() -> void:
	_bed_scheduler_active = false
	_active_bed_scene = ""
	set_process(false)
	if _bed_player != null and _bed_player.playing:
		_bed_player.stop()


## Plays one diegetic multi-age ambient voice bed immediately on Voice_Diegetic (never triggers Voice_Close sidechain).
func trigger_diegetic_bed_now(scene_id: StringName = &"") -> StringName:
	_ensure_rig()
	if _silence_window_active or _voice_note_player.is_active_voice_close():
		return &""
	var key: String = String(scene_id) if scene_id != &"" else _active_bed_scene
	var bed_scene: String = SCENE_TO_BED_KEY.get(key, key)
	var entry: Dictionary = _pick_next_bed_entry(bed_scene)
	if entry.is_empty():
		return &""
	var res_path: String = String(entry.get("res_path", ""))
	var stream: AudioStream = _load_stream_cached(res_path, false)
	if stream == null:
		return &""
	var cid: String = String(entry.get("cue_id", ""))
	var age_grp: String = String(entry.get("age_group", ""))
	_record_bed_history(cid, age_grp)
	_bed_player.bus = AudioBusNames.VOICE_DIEGETIC
	_bed_player.stream = stream
	_bed_player.pitch_scale = 1.0
	_bed_player.volume_db = -3.0
	if _can_emit_hardware_audio():
		_bed_player.play()
	var dur: float = maxf(stream.get_length(), float(entry.get("duration_sec", 4.0)))
	_bed_wait_sec = maxf(BED_MIN_GAP_SEC, 1.5 * dur) + _bed_rng.randf_range(-1.5, 3.0)
	diegetic_bed_started.emit(StringName(cid), StringName(bed_scene))
	return StringName(cid)


## AUD-4 §3.3 emotional silence window (2.5–4.0s): tweens MusicDuck to -12 dB over 250ms, restores over 400ms.
func begin_silence_window(duration_sec: float = 3.0) -> void:
	var clamped_dur: float = clampf(duration_sec, 0.25, 10.0)
	_silence_window_active = true
	_silence_window_duck_db = SILENCE_WINDOW_DB
	if _bed_player != null and _bed_player.playing:
		_bed_player.stop()
	_tween_music_duck_bus(_effective_music_duck_db(), SILENCE_WINDOW_ATTACK_SEC)
	if _silence_timer_tween != null and _silence_timer_tween.is_valid():
		_silence_timer_tween.kill()
	_silence_timer_tween = create_tween()
	_silence_timer_tween.tween_interval(clamped_dur)
	_silence_timer_tween.tween_callback(_end_silence_window)


func configure_mic(action: TactilePropAction) -> void:
	_ensure_rig()
	_enforce_mic_bus_muted()
	if action == null:
		stop_mic()
		return
	var allow: bool = action.mic_optional or action.gesture_kind == NarrativeTypes.GestureKind.VOICE_OR_HOLD
	if not allow:
		stop_mic()
		return
	_mic_sensor.configure(
		false,
		true,
		action.mic_energy_threshold_db,
		action.mic_sustain_sec,
		action.hold_fallback_sec
	)


func configure_mic_for_beat(beat: DialogueBeat) -> void:
	_ensure_rig()
	_enforce_mic_bus_muted()
	if beat == null or not beat.allow_mic_voice_response:
		stop_mic()
		return
	_mic_sensor.configure(
		false,
		true,
		MicPresenceSensor.DEFAULT_THRESHOLD_DB,
		MicPresenceSensor.DEFAULT_SUSTAIN_SEC,
		MicPresenceSensor.DEFAULT_HOLD_FALLBACK_SEC
	)


func submit_mic_hold_fallback(delta_sec: float, held: bool) -> void:
	_ensure_rig()
	_mic_sensor.submit_hold_fallback(delta_sec, held)


func set_force_mic_unavailable(_forced: bool) -> void:
	_settings_mic_enabled = false
	_settings_mic_forced_unavailable = true
	if _mic_sensor != null:
		_mic_sensor.set_opt_in_enabled(false)
		_mic_sensor.set_force_mic_unavailable(true)


func stop_mic() -> void:
	if _mic_sensor != null:
		_mic_sensor.stop_and_release()
	_enforce_mic_bus_muted()


func get_voice_note_player() -> VoiceNotePlayer:
	_ensure_rig()
	return _voice_note_player


func get_mic_presence_sensor() -> MicPresenceSensor:
	_ensure_rig()
	return _mic_sensor


func get_voice_state() -> VoiceNoteViewState:
	_ensure_rig()
	return _voice_note_player.state()


func get_manifest_summary() -> Dictionary:
	return _manifest_summary.duplicate(true)


func is_manifest_loaded() -> bool:
	return _manifest_loaded


## Runtime self-audit verifying ZERO players on Master and MicCapture permanently muted.
func audit_player_buses() -> Dictionary:
	var players: Array[AudioStreamPlayer] = []
	_collect_players_recursive(self, players)
	var master_players: Array[String] = []
	var bus_map: Dictionary[String, String] = {}
	for p: AudioStreamPlayer in players:
		var bname: String = String(p.bus)
		bus_map[p.name] = bname
		if p.bus == AudioBusNames.MASTER:
			master_players.append(p.name)
	var mic_idx: int = AudioServer.get_bus_index(AudioBusNames.MIC_CAPTURE)
	return {
		"player_count": players.size(),
		"master_player_count": master_players.size(),
		"master_players": master_players,
		"player_buses": bus_map,
		"mic_bus_muted": AudioServer.is_bus_mute(mic_idx) if mic_idx >= 0 else true,
		"mic_enabled": false,
		"mic_forced_unavailable": true,
		"mic_hardware_active": _mic_sensor.is_mic_hardware_active() if _mic_sensor != null else false,
		"ambient_beds_only": ambient_beds_only,
		"manifest_loaded": _manifest_loaded,
		"voice_entries_indexed": _voices_by_cue_id.size(),
		"hero_lines_indexed": _hero_lines_by_id.size(),
		"beat_bindings_indexed": _voices_by_beat_id.size(),
		"bed_scenes_indexed": _beds_by_scene.size(),
		"beds_total_indexed": _all_beds.size(),
		"ambient_assets_indexed": _ambient_by_id.size(),
		"sfx_assets_indexed": _sfx_by_id.size(),
	}


func prepare_shutdown() -> void:
	set_process(false)
	_kill_tween(_duck_tween)
	_duck_tween = null
	_kill_tween(_silence_timer_tween)
	_silence_timer_tween = null
	_kill_tween(_ambience_tween)
	_ambience_tween = null
	_kill_tween(_music_tween)
	_music_tween = null
	stop_scene_voice_bed()
	if _mic_sensor != null:
		_mic_sensor.prepare_shutdown()
	if _voice_note_player != null:
		_voice_note_player.prepare_shutdown()
	if _ambience_a != null:
		if _ambience_a.playing:
			_ambience_a.stop()
		_ambience_a.stream = null
	if _ambience_b != null:
		if _ambience_b.playing:
			_ambience_b.stop()
		_ambience_b.stream = null
	if _bed_player != null:
		if _bed_player.playing:
			_bed_player.stop()
		_bed_player.stream = null
	if _sfx_player != null:
		if _sfx_player.playing:
			_sfx_player.stop()
		_sfx_player.stream = null
	if _ui_player != null:
		if _ui_player.playing:
			_ui_player.stop()
		_ui_player.stream = null
	if _music_player != null:
		if _music_player.playing:
			_music_player.stop()
		_music_player.stream = null
	_stream_cache.clear()
	_active_cue = null
	_voice_duck_db = 0.0
	_silence_window_duck_db = 0.0
	_silence_window_active = false
	var duck_idx: int = AudioServer.get_bus_index(AudioBusNames.MUSIC_DUCK)
	if duck_idx >= 0:
		AudioServer.set_bus_volume_db(duck_idx, 0.0)
	_enforce_mic_bus_muted()


func _process(delta: float) -> void:
	if not _bed_scheduler_active:
		return
	if _silence_window_active:
		return
	if _voice_note_player != null and _voice_note_player.is_active_voice_close():
		return
	if _bed_player != null and _bed_player.playing:
		return
	_bed_wait_sec -= delta
	if _bed_wait_sec <= 0.0:
		trigger_diegetic_bed_now(StringName(_active_bed_scene))


func _build_audio_rig() -> void:
	if _voice_note_player == null:
		_voice_note_player = VoiceNotePlayer.new()
		_voice_note_player.name = "VoiceNotePlayer"
		_voice_note_player.configure_resolver(Callable(self, "_resolve_voice_cue"))
		_voice_note_player.playback_started.connect(_on_voice_note_started)
		_voice_note_player.playback_paused.connect(_on_voice_note_paused)
		_voice_note_player.playback_finished.connect(_on_voice_note_finished)
		_voice_note_player.state_changed.connect(_on_voice_note_state_changed)
		add_child(_voice_note_player)

	if _mic_sensor == null:
		_mic_sensor = MicPresenceSensor.new()
		_mic_sensor.name = "MicPresenceSensor"
		_mic_sensor.presence_updated.connect(_on_mic_presence_updated)
		_mic_sensor.presence_completed.connect(_on_mic_presence_completed)
		add_child(_mic_sensor)

	if _ambience_a == null:
		_ambience_a = AudioStreamPlayer.new()
		_ambience_a.name = "AmbiencePlayerA"
		_ambience_a.bus = AudioBusNames.AMBIENCE
		add_child(_ambience_a)

	if _ambience_b == null:
		_ambience_b = AudioStreamPlayer.new()
		_ambience_b.name = "AmbiencePlayerB"
		_ambience_b.bus = AudioBusNames.AMBIENCE
		add_child(_ambience_b)

	if _bed_player == null:
		_bed_player = AudioStreamPlayer.new()
		_bed_player.name = "DiegeticVoiceBedPlayer"
		_bed_player.bus = AudioBusNames.VOICE_DIEGETIC
		add_child(_bed_player)

	if _sfx_player == null:
		_sfx_player = AudioStreamPlayer.new()
		_sfx_player.name = "TactileSfxPlayer"
		_sfx_player.bus = AudioBusNames.SFX
		_sfx_player.max_polyphony = 6
		add_child(_sfx_player)

	if _ui_player == null:
		_ui_player = AudioStreamPlayer.new()
		_ui_player.name = "UiSfxPlayer"
		_ui_player.bus = AudioBusNames.UI
		_ui_player.max_polyphony = 4
		add_child(_ui_player)

	if _music_player == null:
		_music_player = AudioStreamPlayer.new()
		_music_player.name = "MusicStemPlayer"
		_music_player.bus = AudioBusNames.MUSIC_DUCK
		add_child(_music_player)


func _ensure_rig() -> void:
	if _voice_note_player == null or _mic_sensor == null:
		_build_audio_rig()


func _index_manifest(root: Dictionary) -> void:
	_voices_by_cue_id.clear()
	_voices_by_branch.clear()
	_voices_by_voice_id.clear()
	_beds_by_scene.clear()
	_all_beds.clear()
	_voices_by_age_group.clear()
	_ambient_by_id.clear()
	_sfx_by_id.clear()

	var summary_raw: Variant = root.get("verification_summary", {})
	if summary_raw is Dictionary:
		_manifest_summary = (summary_raw as Dictionary).duplicate(true)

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
			var scene_key: String = String(entry.get("scene_id", ""))
			var age_grp: String = String(entry.get("age_group", ""))

			if cid != "":
				_voices_by_cue_id[cid] = entry
			if branch != "" and cat == "anchor":
				_voices_by_branch[branch] = entry
			elif branch != "" and not _voices_by_branch.has(branch):
				_voices_by_branch[branch] = entry
			if vid != "" and not _voices_by_voice_id.has(vid):
				_voices_by_voice_id[vid] = entry
			if age_grp != "":
				if not _voices_by_age_group.has(age_grp):
					_voices_by_age_group[age_grp] = []
				var grp_arr: Array = _voices_by_age_group[age_grp]
				grp_arr.append(entry)
			if cat == "bed":
				_all_beds.append(entry)
				if scene_key != "":
					if not _beds_by_scene.has(scene_key):
						_beds_by_scene[scene_key] = []
					var scene_arr: Array = _beds_by_scene[scene_key]
					scene_arr.append(entry)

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


func _resolve_voice_cue(
	cue: VoiceCue,
	dialect: NarrativeTypes.DialectAffinity,
	cast_seed: int
) -> Dictionary:
	if ambient_beds_only:
		return {
			"stream": null,
			"res_path": "",
			"metadata": {},
			"blocked": true,
		}
	var entry: Dictionary = {}
	var res_path: String = ""

	if cue.stream_path != "" and (ResourceLoader.exists(cue.stream_path) or FileAccess.file_exists(cue.stream_path)):
		res_path = cue.stream_path
		var cid_str: String = String(cue.cue_id)
		if _voices_by_cue_id.has(cid_str):
			entry = _voices_by_cue_id[cid_str]

	if res_path == "":
		var cid_key: String = String(cue.cue_id)
		if cid_key != "" and _voices_by_cue_id.has(cid_key):
			entry = _voices_by_cue_id[cid_key]
		elif cid_key != "" and _voices_by_branch.has(cid_key):
			entry = _voices_by_branch[cid_key]
		elif cid_key != "" and _voices_by_voice_id.has(cid_key):
			entry = _voices_by_voice_id[cid_key]

	if entry.is_empty() and cue.character_voice_key != &"":
		var char_key: String = String(cue.character_voice_key)
		if _voices_by_branch.has(char_key):
			entry = _voices_by_branch[char_key]
		elif _voices_by_cue_id.has(char_key):
			entry = _voices_by_cue_id[char_key]

	if _is_cue_blocked_by_family_boundary(cue, entry, res_path):
		return {
			"stream": null,
			"res_path": "",
			"metadata": {},
			"blocked": true,
		}

	if entry.is_empty() and res_path == "":
		entry = _resolve_from_pool(cue.role_pool, dialect, cast_seed)

	if res_path == "" and not entry.is_empty():
		res_path = String(entry.get("res_path", ""))

	if _is_f5_tts_path(res_path):
		return {
			"stream": null,
			"res_path": "",
			"metadata": {},
			"blocked": true,
		}

	var stream: AudioStream = _load_stream_cached(res_path, false)
	return {
		"stream": stream,
		"res_path": res_path,
		"metadata": entry,
		"blocked": false,
	}


func _is_f5_tts_path(raw_path: String) -> bool:
	if raw_path.is_empty():
		return false
	return raw_path.to_lower().replace("\\", "/").contains(F5_TTS_PATH_SEGMENT)


func _is_family_voice_identifier(raw: String) -> bool:
	if raw.is_empty():
		return false
	var low: String = raw.to_lower()
	return (
		low.contains("home_voice_f")
		or low.contains("home_voice_m")
		or low.contains("vo_p0_voice_home")
		or low.contains("p0_voice_home")
	)


func _is_cue_blocked_by_family_boundary(cue: VoiceCue, entry: Dictionary, res_path: String) -> bool:
	if not _family_boundary_locked:
		return false
	if not entry.is_empty() and _is_entry_blocked_by_family_boundary(entry):
		return true
	if _is_family_voice_identifier(res_path):
		return true
	if cue != null:
		if _is_family_voice_identifier(String(cue.character_voice_key)):
			return true
		if _is_family_voice_identifier(String(cue.cue_id)):
			return true
		if _is_family_voice_identifier(cue.stream_path):
			return true
		if _is_family_voice_identifier(String(cue.role_pool)):
			return true
	return false


func _is_entry_blocked_by_family_boundary(entry: Dictionary) -> bool:
	if not _family_boundary_locked:
		return false
	if bool(entry.get("family_boundary_excluded", false)):
		return true
	if _is_family_voice_identifier(String(entry.get("speaker_branch_id", ""))):
		return true
	if _is_family_voice_identifier(String(entry.get("cue_id", ""))):
		return true
	if _is_family_voice_identifier(String(entry.get("voice_id", ""))):
		return true
	if _is_family_voice_identifier(String(entry.get("res_path", ""))):
		return true
	return false


func _resolve_from_pool(
	role_pool: StringName,
	dialect: NarrativeTypes.DialectAffinity,
	cast_seed: int
) -> Dictionary:
	var pool_str: String = String(role_pool)
	if _voices_by_branch.has(pool_str):
		var direct_branch: Dictionary = _voices_by_branch[pool_str]
		if not _is_entry_blocked_by_family_boundary(direct_branch):
			return direct_branch

	var target_age: String = ""
	if dialect == NarrativeTypes.DialectAffinity.CANTONESE or pool_str.contains("cantonese"):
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
				if not _is_entry_blocked_by_family_boundary(d):
					candidates.append(d)

	if candidates.is_empty():
		for cid: String in _voices_by_cue_id.keys():
			var d: Dictionary = _voices_by_cue_id[cid]
			if not _is_entry_blocked_by_family_boundary(d):
				candidates.append(d)

	if candidates.is_empty():
		return {}
	var h: int = int(abs(hash("%s:%d:%d" % [pool_str, int(dialect), cast_seed])))
	return candidates[h % candidates.size()]


func _pick_next_bed_entry(bed_scene: String) -> Dictionary:
	var pool: Array[Dictionary] = []
	if _beds_by_scene.has(bed_scene):
		var raw_scene: Array = _beds_by_scene[bed_scene]
		for item: Variant in raw_scene:
			if item is Dictionary:
				var d: Dictionary = item as Dictionary
				if not _is_entry_blocked_by_family_boundary(d) and not _is_f5_tts_path(String(d.get("res_path", ""))):
					pool.append(d)
	if pool.is_empty():
		for d: Dictionary in _all_beds:
			if not _is_entry_blocked_by_family_boundary(d) and not _is_f5_tts_path(String(d.get("res_path", ""))):
				pool.append(d)
	if pool.is_empty():
		return {}

	var filtered: Array[Dictionary] = []
	for d: Dictionary in pool:
		var cid: String = String(d.get("cue_id", ""))
		var age_grp: String = String(d.get("age_group", ""))
		if not _bed_history.has(cid) and age_grp != _last_bed_age_group:
			filtered.append(d)
	if filtered.is_empty():
		for d: Dictionary in pool:
			var cid: String = String(d.get("cue_id", ""))
			if not _bed_history.has(cid):
				filtered.append(d)
	if filtered.is_empty():
		filtered = pool
	var idx: int = _bed_rng.randi_range(0, filtered.size() - 1)
	return filtered[idx]


func _record_bed_history(cue_id: String, age_group: String) -> void:
	_last_bed_age_group = age_group
	if cue_id == "":
		return
	_bed_history.append(cue_id)
	while _bed_history.size() > BED_HISTORY_LIMIT:
		_bed_history.remove_at(0)


func _resolve_ambience_id(req_key: String) -> String:
	if _ambient_by_id.has(req_key):
		return req_key
	if SCENE_TO_AMBIENCE_ID.has(req_key):
		var mapped: String = SCENE_TO_AMBIENCE_ID[req_key]
		if _ambient_by_id.has(mapped):
			return mapped
	var prefixed: String = "amb_" + req_key
	if _ambient_by_id.has(prefixed):
		return prefixed
	return ""


func _resolve_sfx_path(sfx_id: StringName) -> String:
	var key: String = String(sfx_id)
	if _sfx_by_id.has(key):
		return String(_sfx_by_id[key].get("res_path", ""))
	if SFX_ALIASES.has(key):
		var alias_key: String = SFX_ALIASES[key]
		if _sfx_by_id.has(alias_key):
			return String(_sfx_by_id[alias_key].get("res_path", ""))
	var prefixed: String = "sfx_" + key
	if _sfx_by_id.has(prefixed):
		return String(_sfx_by_id[prefixed].get("res_path", ""))
	if _audio_cues.has(key):
		var raw: Variant = _audio_cues[key]
		if raw is String:
			return raw as String
	return ""


func _crossfade_ambience(amb_id: String) -> void:
	if not _ambient_by_id.has(amb_id):
		return
	var entry: Dictionary = _ambient_by_id[amb_id]
	var res_path: String = String(entry.get("res_path", ""))
	var stream: AudioStream = _load_stream_cached(res_path, true)
	if stream == null:
		return
	var outgoing: AudioStreamPlayer = _ambience_a if _ambience_using_a else _ambience_b
	var incoming: AudioStreamPlayer = _ambience_b if _ambience_using_a else _ambience_a
	_ambience_using_a = not _ambience_using_a
	_active_ambience_id = amb_id

	incoming.bus = AudioBusNames.AMBIENCE
	incoming.stream = stream
	incoming.volume_db = -36.0
	if _can_emit_hardware_audio():
		incoming.play()

	_kill_tween(_ambience_tween)
	_ambience_tween = create_tween().set_parallel(true)
	_ambience_tween.tween_property(incoming, "volume_db", 0.0, AMBIENCE_CROSSFADE_SEC)
	if outgoing.playing:
		_ambience_tween.tween_property(outgoing, "volume_db", -36.0, AMBIENCE_CROSSFADE_SEC)
		_ambience_tween.chain().tween_callback(outgoing.stop)


func _update_music_stem_level(level: int) -> void:
	if _music_player == null:
		return
	_music_player.bus = AudioBusNames.MUSIC_DUCK
	if level <= 0 or _music_player.stream == null:
		if _music_player.playing:
			_kill_tween(_music_tween)
			_music_tween = create_tween()
			_music_tween.tween_property(_music_player, "volume_db", -40.0, 0.5)
			_music_tween.tween_callback(_music_player.stop)
		return
	var target_db: float = lerpf(-12.0, 0.0, clampf(float(level) / 3.0, 0.0, 1.0))
	if not _music_player.playing:
		_music_player.volume_db = -36.0
		if _can_emit_hardware_audio():
			_music_player.play()
	_kill_tween(_music_tween)
	_music_tween = create_tween()
	_music_tween.tween_property(_music_player, "volume_db", target_db, 0.8)


func _set_voice_duck_db(target_db: float) -> void:
	var clamped: float = clampf(target_db, -18.0, 0.0)
	if is_equal_approx(_voice_duck_db, clamped):
		return
	var is_ducking: bool = clamped < _voice_duck_db
	_voice_duck_db = clamped
	var dur: float = DUCK_ATTACK_SEC if is_ducking else DUCK_RELEASE_SEC
	_tween_music_duck_bus(_effective_music_duck_db(), dur)


func _end_silence_window() -> void:
	_silence_window_active = false
	_silence_window_duck_db = 0.0
	_tween_music_duck_bus(_effective_music_duck_db(), SILENCE_WINDOW_RELEASE_SEC)


func _effective_music_duck_db() -> float:
	return minf(_voice_duck_db, _silence_window_duck_db)


func _current_voice_duck_target() -> float:
	if _voice_note_player != null and _voice_note_player.is_active_voice_close():
		return -7.0
	return 0.0


func _tween_music_duck_bus(target_db: float, duration_sec: float) -> void:
	var duck_idx: int = AudioServer.get_bus_index(AudioBusNames.MUSIC_DUCK)
	if duck_idx < 0:
		return
	var from_db: float = AudioServer.get_bus_volume_db(duck_idx)
	_kill_tween(_duck_tween)
	if duration_sec <= 0.0 or not is_inside_tree():
		AudioServer.set_bus_volume_db(duck_idx, target_db)
		return
	_duck_tween = create_tween()
	_duck_tween.tween_method(_apply_music_duck_db, from_db, target_db, duration_sec)


func _apply_music_duck_db(db_val: float) -> void:
	var duck_idx: int = AudioServer.get_bus_index(AudioBusNames.MUSIC_DUCK)
	if duck_idx >= 0:
		AudioServer.set_bus_volume_db(duck_idx, db_val)


func _load_stream_cached(res_path: String, enable_loop: bool) -> AudioStream:
	if res_path == "":
		return null
	if _stream_cache.has(res_path):
		var cached: AudioStream = _stream_cache[res_path]
		if enable_loop:
			_apply_loop_setting(cached, true)
		return cached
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
	if stream != null:
		if enable_loop:
			_apply_loop_setting(stream, true)
		_stream_cache[res_path] = stream
	return stream


func _apply_loop_setting(stream: AudioStream, should_loop: bool) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = should_loop
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD if should_loop else AudioStreamWAV.LOOP_DISABLED


func _on_voice_note_started(cue_id: StringName, duration_sec: float) -> void:
	var cue: VoiceCue = _active_cue
	if cue == null:
		cue = VoiceCue.new()
		cue.cue_id = cue_id
		if _voice_note_player != null:
			cue.bus_name = _voice_note_player.get_active_bus()
	voice_started.emit(cue, duration_sec)


func _on_voice_note_paused(_cue_id: StringName, _pos_sec: float) -> void:
	_set_voice_duck_db(0.0)


func _on_voice_note_finished(cue_id: StringName) -> void:
	_set_voice_duck_db(0.0)
	voice_finished.emit(cue_id)


func _on_voice_note_state_changed(view_state: VoiceNoteViewState) -> void:
	voice_state_changed.emit(view_state)


func _on_mic_presence_updated(level_db: float, active_sec: float) -> void:
	mic_presence_updated.emit(level_db, active_sec)


func _on_mic_presence_completed(source: StringName) -> void:
	mic_presence_completed.emit(source)


func _set_bus_linear(bus_name: StringName, slider_01: float, base_db: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var clamped: float = clampf(slider_01, 0.0, 1.0)
	if clamped <= 0.0:
		AudioServer.set_bus_mute(idx, true)
		return
	AudioServer.set_bus_mute(idx, false)
	var scaled_db: float = base_db + linear_to_db(clamped * clamped)
	AudioServer.set_bus_volume_db(idx, scaled_db)


func _enforce_mic_bus_muted() -> void:
	var mic_idx: int = AudioServer.get_bus_index(AudioBusNames.MIC_CAPTURE)
	if mic_idx >= 0:
		AudioServer.set_bus_mute(mic_idx, true)


func _collect_players_recursive(node: Node, out: Array[AudioStreamPlayer]) -> void:
	if node is AudioStreamPlayer:
		out.append(node as AudioStreamPlayer)
	for child: Node in node.get_children():
		_collect_players_recursive(child, out)


func _kill_tween(tw: Tween) -> void:
	if tw != null and tw.is_valid():
		tw.kill()


static func _can_emit_hardware_audio() -> bool:
	return AudioServer.get_driver_name() != "Dummy" or not Engine.get_write_movie_path().is_empty()
