extends Node

signal visual_audio_cue(cue_id: String, caption_text: String, quad_id: String, world_pos: Vector3)

const BUS_ORDER := ["Master", "BGM", "Ambience", "SFX", "UI", "Voice"]
const DEFAULT_BUS_DB := {
	"Master": 0.0,
	"BGM": -6.0,
	"Ambience": -10.0,
	"SFX": -2.0,
	"UI": -4.0,
	"Voice": -5.0,
}

const DEFAULT_LEGACY_ALIASES := {
	"click": "UI_BUTTON_WOOD_CLICK",
	"crack": "FOLEY_PEN_STRIKE_COMMIT",
	"boing": "FOLEY_WOOD_SPRING_BACK",
	"scratch": "FOLEY_PEN_STRIKE_HOLD",
	"screech": "FOLEY_THREAD_TENSION",
	"slam_confetti": "FOLEY_IMPRINT_STAMP_RESONANCE",
	"page_flip": "FOLEY_PAGE_TURN_JOURNAL",
	"unlock": "FOLEY_CURSOR_PULSE_LV",
	"thud": "FOLEY_WOOD_TILE_DROP",
	"key_slam": "FOLEY_ENTER_KEY_SLAM",
	"printer": "FOLEY_PRINTER_RECEIPT",
	"ceramic_tap": "FOLEY_CERAMIC_BOWL_TAP",
	"paper_rustle": "FOLEY_PAPER_FOLD_CREASE",
	"lamp_click": "FOLEY_LAMP_PULL_SWITCH",
	"forecast": "VOICE_RADIO_FORECAST",
}

const DEFAULT_AMBIENCE_FILES := {
	"night": "res://assets/audio/ambient/rain_night_loop.ogg",
	"lamp": "res://assets/audio/ambient/room_warm_loop.ogg",
	"overcast": "res://assets/audio/ambient/overcast_loop.ogg",
	"dusk": "res://assets/audio/ambient/dusk_loop.ogg",
	"morning": "res://assets/audio/ambient/morning_breeze_loop.ogg",
}

const QUADRANT_LPF_HZ := {
	"QUAD_DESK": 1800.0,
	"QUAD_WINDOW": 16000.0,
	"QUAD_KITCHEN_CORNER": 3200.0,
	"QUAD_SHELF": 2400.0,
}

const DEFAULT_REUSE_FILES := {
	"FOLEY_CERAMIC_BOWL_TAP": "res://assets/audio/ambient/sfx_ceramic_tap.ogg",
	"FOLEY_LAMP_PULL_SWITCH": "res://assets/audio/ambient/sfx_lamp_click.ogg",
	"FOLEY_PAPER_FOLD_CREASE": "res://assets/audio/ambient/sfx_paper_rustle.ogg",
	"VOICE_RADIO_FORECAST": "res://assets/audio/curated_voices/rain_forecast.ogg",
}

const DEFAULT_CURSOR_LEVELS := [
	{"level": 1, "base_pitch": 1.18, "base_vol_db": -7.0, "lpf_hz": 4200.0},
	{"level": 2, "base_pitch": 1.06, "base_vol_db": -5.2, "lpf_hz": 6500.0},
	{"level": 3, "base_pitch": 0.94, "base_vol_db": -3.5, "lpf_hz": 9500.0},
	{"level": 4, "base_pitch": 0.84, "base_vol_db": -1.8, "lpf_hz": 14000.0},
	{"level": 5, "base_pitch": 0.76, "base_vol_db": 0.0, "lpf_hz": 20000.0},
]

const DEFAULT_MUSIC_LAYERS := [
	{"id": "L0", "file": "res://assets/audio/music/L0_breath.ogg", "bus": "Ambience", "base_db": -12.0, "mute_db": -60.0},
	{"id": "L1", "file": "res://assets/audio/music/L1_felt_piano.ogg", "bus": "BGM", "base_db": -10.0, "mute_db": -60.0},
	{"id": "L2", "file": "res://assets/audio/music/L2_warm_cello.ogg", "bus": "BGM", "base_db": -8.0, "mute_db": -60.0},
	{"id": "L3", "file": "res://assets/audio/music/L3_morning_strings.ogg", "bus": "BGM", "base_db": -6.0, "mute_db": -60.0},
]

const RITUAL_CUE_MAP := {
	"ritual_lamp": "FOLEY_LAMP_PULL_SWITCH",
	"ritual_window_wipe": "FOLEY_WINDOW_FOG_WIPE",
	"ritual_chopsticks": "FOLEY_CHOPSTICKS_SPLIT",
	"ritual_phone_facedown": "FOLEY_PHONE_FACE_DOWN_THUD",
	"ritual_fridge_fold": "FOLEY_PAPER_FOLD_CREASE",
	"ritual_polaroid": "FOLEY_POLAROID_SLIDE",
	"ritual_journal_enter": "FOLEY_PAGE_TURN_JOURNAL",
	"ritual_wax_seal": "FOLEY_WAX_MELT_SIZZLE",
}

const POOL_SIZE := 16
const AUDIO_SETTINGS_PATH := "user://audio_settings.json"
const CUES_JSON_PATH := "res://data/audio_cues.json"

var has_output: bool = AudioServer.get_driver_name() != "Dummy" or not Engine.get_write_movie_path().is_empty()

var _cues_data: Dictionary = {}
var _sfx_cues: Dictionary = {}
var _legacy_aliases: Dictionary = DEFAULT_LEGACY_ALIASES.duplicate()
var _ambience_cfg: Dictionary = {}
var _music_layers_cfg: Array = DEFAULT_MUSIC_LAYERS.duplicate(true)
var _cursor_levels: Array = DEFAULT_CURSOR_LEVELS.duplicate(true)
var _ducking_cfg: Dictionary = {}

var _stream_cache: Dictionary = {}
var _warned_unknown: Dictionary = {}

var _pool: Array[AudioStreamPlayer] = []
var _pool_priority: Array[int] = []
var _pool_start_ms: Array[int] = []
var _pool_tweens: Array[Tween] = []

var _amb_players: Array[AudioStreamPlayer] = []
var _amb_active: int = 0
var _amb_tween: Tween
var _lpf_tween: Tween
var _ambience_lpf: AudioEffectLowPassFilter

var _music_players: Array[AudioStreamPlayer] = []
var _music_started: bool = false
var _music_tween: Tween

var _bus_base_db: Dictionary = DEFAULT_BUS_DB.duplicate()
var _duck_offsets: Dictionary = {"BGM": 0.0, "Ambience": 0.0}
var _duck_tweens: Dictionary = {}

var _current_phase: String = "night"
var _current_quadrant: String = "QUAD_DESK"
var _weather_intensity: float = 0.5
var _cursor_level: int = 1
var _voice_playback_enabled: bool = false


func _ready() -> void:
	_ensure_buses()
	_load_cues_json()
	_load_audio_settings()
	_init_pool()
	_init_ambience_players()
	_init_music_players()
	_connect_event_bus()


func _ensure_buses() -> void:
	if AudioServer.bus_count <= 1 and ResourceLoader.exists("res://default_bus_layout.tres"):
		var layout := load("res://default_bus_layout.tres") as AudioBusLayout
		if layout != null:
			AudioServer.set_bus_layout(layout)

	for bus_name in BUS_ORDER:
		var idx := AudioServer.get_bus_index(bus_name)
		if idx == -1:
			AudioServer.add_bus()
			idx = AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			if bus_name != "Master":
				AudioServer.set_bus_send(idx, "Master")
			AudioServer.set_bus_volume_db(idx, float(DEFAULT_BUS_DB.get(bus_name, 0.0)))
		_bus_base_db[bus_name] = AudioServer.get_bus_volume_db(idx)

	_ensure_bus_effects()


func _ensure_bus_effects() -> void:
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0 and not _has_effect_class(master_idx, AudioEffectLimiter):
		var limiter := AudioEffectLimiter.new()
		limiter.ceiling_db = -0.3
		limiter.threshold_db = -1.5
		AudioServer.add_bus_effect(master_idx, limiter)

	var amb_idx := AudioServer.get_bus_index("Ambience")
	if amb_idx >= 0:
		for i in range(AudioServer.get_bus_effect_count(amb_idx)):
			var eff := AudioServer.get_bus_effect(amb_idx, i)
			if eff is AudioEffectLowPassFilter:
				_ambience_lpf = eff
				break
		if _ambience_lpf == null:
			_ambience_lpf = AudioEffectLowPassFilter.new()
			_ambience_lpf.cutoff_hz = 1800.0
			AudioServer.add_bus_effect(amb_idx, _ambience_lpf)

	var sfx_idx := AudioServer.get_bus_index("SFX")
	if sfx_idx >= 0 and not _has_effect_class(sfx_idx, AudioEffectCompressor):
		var comp := AudioEffectCompressor.new()
		AudioServer.add_bus_effect(sfx_idx, comp)

	var voice_idx := AudioServer.get_bus_index("Voice")
	if voice_idx >= 0:
		if not _has_effect_class(voice_idx, AudioEffectHighPassFilter):
			var hpf := AudioEffectHighPassFilter.new()
			hpf.cutoff_hz = 300.0
			AudioServer.add_bus_effect(voice_idx, hpf)
		if not _has_effect_class(voice_idx, AudioEffectLowPassFilter):
			var lpf := AudioEffectLowPassFilter.new()
			lpf.cutoff_hz = 3400.0
			AudioServer.add_bus_effect(voice_idx, lpf)


func _has_effect_class(bus_idx: int, effect_type: Variant) -> bool:
	for i in range(AudioServer.get_bus_effect_count(bus_idx)):
		if is_instance_of(AudioServer.get_bus_effect(bus_idx, i), effect_type):
			return true
	return false


func _load_cues_json() -> void:
	if not FileAccess.file_exists(CUES_JSON_PATH):
		return
	var file := FileAccess.open(CUES_JSON_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	_cues_data = parsed

	var sfx_dict: Variant = _cues_data.get("sfx", {})
	if typeof(sfx_dict) == TYPE_DICTIONARY:
		_sfx_cues = sfx_dict

	var aliases_dict: Variant = _cues_data.get("legacy_aliases", {})
	if typeof(aliases_dict) == TYPE_DICTIONARY:
		for k in aliases_dict:
			_legacy_aliases[k] = str(aliases_dict[k])

	var amb_dict: Variant = _cues_data.get("ambience", {})
	if typeof(amb_dict) == TYPE_DICTIONARY:
		_ambience_cfg = amb_dict

	var music_dict: Variant = _cues_data.get("music", {})
	if typeof(music_dict) == TYPE_DICTIONARY:
		var layers: Variant = music_dict.get("layers", [])
		if typeof(layers) == TYPE_ARRAY and not (layers as Array).is_empty():
			_music_layers_cfg = layers

	var levels: Variant = _cues_data.get("cursor_levels", [])
	if typeof(levels) == TYPE_ARRAY and not (levels as Array).is_empty():
		_cursor_levels = levels

	var duck: Variant = _cues_data.get("ducking", {})
	if typeof(duck) == TYPE_DICTIONARY:
		_ducking_cfg = duck


func _init_pool() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
		_pool_priority.append(0)
		_pool_start_ms.append(0)
		_pool_tweens.append(null)


func _init_ambience_players() -> void:
	for i in range(2):
		var p := AudioStreamPlayer.new()
		p.bus = "Ambience"
		p.volume_db = -50.0
		add_child(p)
		_amb_players.append(p)


func _init_music_players() -> void:
	for i in range(_music_layers_cfg.size()):
		var cfg: Dictionary = _music_layers_cfg[i] if typeof(_music_layers_cfg[i]) == TYPE_DICTIONARY else {}
		var p := AudioStreamPlayer.new()
		p.bus = str(cfg.get("bus", "Ambience" if i == 0 else "BGM"))
		p.volume_db = float(cfg.get("mute_db", -60.0))
		add_child(p)
		_music_players.append(p)


func _connect_event_bus() -> void:
	if not is_inside_tree():
		return
	var eb := get_node_or_null("/root/EventBus")
	if eb == null:
		return
	if eb.has_signal("light_phase_changed"):
		eb.connect("light_phase_changed", func(phase: String, _duration: float) -> void:
			ambience(phase)
		)
	if eb.has_signal("quadrant_changed"):
		eb.connect("quadrant_changed", func(quad_id: String, instant: bool) -> void:
			_apply_quadrant_lpf(quad_id, 0.0 if instant else 0.45)
		)
	if eb.has_signal("cursor_stage_changed"):
		eb.connect("cursor_stage_changed", func(stage: int) -> void:
			_cursor_level = clampi(stage, 1, 5)
		)
	if eb.has_signal("settings_changed"):
		eb.connect("settings_changed", func(settings: Dictionary) -> void:
			if settings.has("muted"):
				set_muted(bool(settings.get("muted", false)))
		)


func set_muted(m: bool) -> void:
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, m)


func is_muted() -> bool:
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx < 0:
		return false
	return AudioServer.is_bus_mute(master_idx)


func set_voice_playback_enabled(enabled: bool) -> void:
	_voice_playback_enabled = enabled


func is_voice_playback_enabled() -> bool:
	return _voice_playback_enabled


func play(sound_name: String, volume_db: float = -4.0, pitch_jitter: float = 0.08, base_pitch: float = 1.0) -> void:
	var cue_id := _resolve_cue_id(sound_name)
	if cue_id.is_empty():
		return
	var meta := _get_cue_meta(cue_id)
	var default_vol := float(meta.get("volume_db", -4.0))
	var vol_offset := volume_db - default_vol
	_play_resolved_cue(cue_id, Vector3.ZERO, vol_offset, pitch_jitter, base_pitch, true)


func play_cue(cue_id: String, world_pos: Vector3 = Vector3.ZERO, volume_db_offset: float = 0.0) -> void:
	var resolved := _resolve_cue_id(cue_id)
	if resolved.is_empty():
		return
	_play_resolved_cue(resolved, world_pos, volume_db_offset, -1.0, -1.0, false)


func _resolve_cue_id(sound_name: String) -> String:
	if _legacy_aliases.has(sound_name):
		return str(_legacy_aliases.get(sound_name, ""))
	if _sfx_cues.has(sound_name) or DEFAULT_REUSE_FILES.has(sound_name):
		return sound_name
	if sound_name.begins_with("FOLEY_") or sound_name.begins_with("UI_") or sound_name.begins_with("VOICE_"):
		return sound_name
	if not _warned_unknown.has(sound_name):
		_warned_unknown[sound_name] = true
		push_warning("AudioDirector: unknown sound '%s'" % sound_name)
	return ""


func _get_cue_meta(cue_id: String) -> Dictionary:
	var entry: Variant = _sfx_cues.get(cue_id, null)
	if typeof(entry) == TYPE_DICTIONARY:
		return entry
	return {}


func _get_cue_stream_path(cue_id: String, meta: Dictionary) -> String:
	var path := str(meta.get("file", ""))
	if not path.is_empty():
		return path
	if DEFAULT_REUSE_FILES.has(cue_id):
		return str(DEFAULT_REUSE_FILES.get(cue_id, ""))
	return "res://assets/audio/sfx_ogg/%s.ogg" % cue_id.to_lower()


func _play_resolved_cue(cue_id: String, world_pos: Vector3, vol_offset: float, jitter_override: float, pitch_override: float, use_overrides: bool) -> void:
	var meta := _get_cue_meta(cue_id)
	var caption := str(meta.get("caption", cue_id))
	var quad_id := str(meta.get("quad", _current_quadrant))
	_emit_visual_cue(cue_id, caption, quad_id, world_pos)

	if not has_output or _pool.is_empty():
		return

	var bus_name := str(meta.get("bus", "UI" if cue_id.begins_with("UI_") else ("Voice" if cue_id.begins_with("VOICE_") else "SFX")))
	if (bus_name == "Voice" or cue_id.begins_with("VOICE_")) and not _voice_playback_enabled:
		return
	var base_db := float(meta.get("volume_db", -4.0))
	var jitter := jitter_override if use_overrides else float(meta.get("pitch_jitter", 0.04))
	var pitch := pitch_override if use_overrides else 1.0

	if cue_id == "FOLEY_CURSOR_PULSE_LV" and not use_overrides:
		var lv_cfg := _get_cursor_level_cfg(_cursor_level)
		pitch = float(lv_cfg.get("base_pitch", 1.0))
		base_db = float(lv_cfg.get("base_vol_db", base_db))
		jitter = 0.0

	var target_db := base_db + vol_offset
	var final_pitch := maxf(0.1, pitch + (randf_range(-jitter, jitter) if jitter > 0.0 else 0.0))
	var priority := int(meta.get("priority", 2 if bool(meta.get("critical", false)) else 1))

	if bool(meta.get("critical", false)):
		_trigger_duck("sfx_critical")
	elif bus_name == "Voice":
		_trigger_duck("voice")

	var path := _get_cue_stream_path(cue_id, meta)
	var stream := _load_stream(path)
	if stream == null:
		return

	_play_in_pool(stream, bus_name, target_db, final_pitch, priority)


func _get_cursor_level_cfg(level: int) -> Dictionary:
	var idx := clampi(level - 1, 0, _cursor_levels.size() - 1)
	if idx >= 0 and idx < _cursor_levels.size() and typeof(_cursor_levels[idx]) == TYPE_DICTIONARY:
		return _cursor_levels[idx]
	return {}


func _play_in_pool(stream: AudioStream, bus_name: String, target_db: float, pitch: float, priority: int) -> void:
	var free_idx := -1
	for i in range(POOL_SIZE):
		if not _pool[i].playing:
			free_idx = i
			break

	if free_idx >= 0:
		_kill_pool_tween(free_idx)
		_start_pool_slot(free_idx, stream, bus_name, target_db, pitch, priority)
		return

	# All 16 voices busy: steal lowest priority (oldest tiebreak) with fade-out instead of hard cut
	var steal_idx := 0
	var min_prio := _pool_priority[0]
	var oldest_ms := _pool_start_ms[0]
	for i in range(1, POOL_SIZE):
		if _pool_priority[i] < min_prio or (_pool_priority[i] == min_prio and _pool_start_ms[i] < oldest_ms):
			min_prio = _pool_priority[i]
			oldest_ms = _pool_start_ms[i]
			steal_idx = i

	_kill_pool_tween(steal_idx)
	_pool_priority[steal_idx] = priority
	_pool_start_ms[steal_idx] = Time.get_ticks_msec()
	var player := _pool[steal_idx]
	var tw := create_tween()
	_pool_tweens[steal_idx] = tw
	tw.tween_property(player, "volume_db", -60.0, 0.025)
	tw.tween_callback(func() -> void:
		_start_pool_slot(steal_idx, stream, bus_name, target_db, pitch, priority)
	)


func _kill_pool_tween(idx: int) -> void:
	if _pool_tweens[idx] != null and _pool_tweens[idx].is_valid():
		_pool_tweens[idx].kill()
	_pool_tweens[idx] = null


func _start_pool_slot(idx: int, stream: AudioStream, bus_name: String, target_db: float, pitch: float, priority: int) -> void:
	var player := _pool[idx]
	player.bus = bus_name if AudioServer.get_bus_index(bus_name) >= 0 else "SFX"
	player.stream = stream
	player.volume_db = target_db
	player.pitch_scale = pitch
	_pool_priority[idx] = priority
	_pool_start_ms[idx] = Time.get_ticks_msec()
	player.play()


func ambience(phase: String) -> void:
	set_ambience_state(phase, _current_quadrant, _weather_intensity)


func set_ambience_state(phase: String, quadrant: String, weather_intensity: float) -> void:
	var safe_phase := phase if DEFAULT_AMBIENCE_FILES.has(phase) or _ambience_cfg.has(phase) else "night"
	_current_phase = safe_phase
	_current_quadrant = quadrant if QUADRANT_LPF_HZ.has(quadrant) else "QUAD_DESK"
	_weather_intensity = clampf(weather_intensity, 0.0, 1.0)

	var cfg: Dictionary = _ambience_cfg.get(safe_phase, {}) if typeof(_ambience_cfg.get(safe_phase, null)) == TYPE_DICTIONARY else {}
	var caption := str(cfg.get("caption", ""))
	if not caption.is_empty():
		_emit_visual_cue("AMBIENCE_%s" % safe_phase.to_upper(), caption, _current_quadrant, Vector3.ZERO)

	_apply_quadrant_lpf(_current_quadrant, 0.5)

	if not has_output or _amb_players.size() < 2:
		return

	var path := str(cfg.get("file", DEFAULT_AMBIENCE_FILES.get(safe_phase, DEFAULT_AMBIENCE_FILES["night"])))
	var stream := _load_stream(path)
	if stream == null and path != DEFAULT_AMBIENCE_FILES["lamp"]:
		stream = _load_stream(DEFAULT_AMBIENCE_FILES["lamp"])
	if stream == null:
		return

	var target_db := float(cfg.get("volume_db", -11.0)) + lerpf(-2.0, 1.5, _weather_intensity)
	var cur := _amb_players[_amb_active]
	if cur.stream == stream and cur.playing:
		if _amb_tween and _amb_tween.is_valid():
			_amb_tween.kill()
		_amb_tween = create_tween()
		_amb_tween.tween_property(cur, "volume_db", target_db, 0.5)
		return

	var next_idx := 1 - _amb_active
	var next_player := _amb_players[next_idx]
	next_player.stream = stream
	next_player.volume_db = -50.0
	next_player.play()

	if _amb_tween and _amb_tween.is_valid():
		_amb_tween.kill()
	_amb_tween = create_tween()
	_amb_tween.set_parallel(true)
	if cur.playing:
		_amb_tween.tween_property(cur, "volume_db", -50.0, 0.65)
	_amb_tween.tween_property(next_player, "volume_db", target_db, 0.75)
	_amb_tween.chain().tween_callback(func() -> void:
		cur.stop()
	)
	_amb_active = next_idx


func _apply_quadrant_lpf(quadrant: String, duration: float) -> void:
	if _ambience_lpf == null:
		return
	var target_hz := float(QUADRANT_LPF_HZ.get(quadrant, 1800.0))
	if duration <= 0.0:
		_ambience_lpf.cutoff_hz = target_hz
		return
	if _lpf_tween and _lpf_tween.is_valid():
		_lpf_tween.kill()
	_lpf_tween = create_tween()
	_lpf_tween.tween_property(_ambience_lpf, "cutoff_hz", target_hz, duration)


func _ensure_music_started() -> void:
	if _music_started or not has_output:
		return
	var any_loaded := false
	for i in range(_music_players.size()):
		var cfg: Dictionary = _music_layers_cfg[i] if typeof(_music_layers_cfg[i]) == TYPE_DICTIONARY else {}
		var stream := _load_stream(str(cfg.get("file", "")))
		if stream != null:
			_music_players[i].stream = stream
			any_loaded = true
	if not any_loaded:
		return
	for p in _music_players:
		if p.stream != null:
			p.play(0.0)
	_music_started = true


func sync_narrative_score(act_index: int, committed_count: int, is_retreat_aftermath: bool) -> void:
	_ensure_music_started()

	var targets := [-12.0, -12.0, -60.0, -60.0]
	var fade_dur := 1.2

	if is_retreat_aftermath:
		targets = [-14.0, -24.0, -24.0, -60.0]
		fade_dur = 0.6
	else:
		match act_index:
			0:
				targets = [-12.0, -12.0, -60.0, -60.0]
			1:
				var l2_step := clampi(committed_count, 0, 4)
				var l2_db := -60.0 if l2_step == 0 else lerpf(-28.0, -15.0, float(l2_step) / 4.0)
				targets = [-12.0, -10.0, l2_db, -60.0]
			2:
				targets = [-11.0, -9.0, -11.0, -60.0]
			3:
				targets = [-11.0, -8.0, -8.0, -60.0]
			_:
				targets = [-12.0, -11.0, -12.0, -10.0]

	if _music_players.is_empty():
		return
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.set_parallel(true)
	for i in range(mini(_music_players.size(), targets.size())):
		_music_tween.tween_property(_music_players[i], "volume_db", targets[i], fade_dur)


func play_ritual_cue(ritual_id: String, stage: String) -> void:
	var cue_id := str(RITUAL_CUE_MAP.get(ritual_id, ""))
	if cue_id.is_empty():
		_emit_visual_cue("RITUAL_%s_%s" % [ritual_id.to_upper(), stage.to_upper()], ritual_id, _current_quadrant, Vector3.ZERO)
		return
	if ritual_id == "ritual_phone_facedown" and stage == "commit":
		sync_narrative_score(1, 0, true)
	else:
		_trigger_duck("ritual")
	play_cue(cue_id)


func play_finale_matchcut_cue(beat_index: int, _time_sec: float) -> void:
	_ensure_music_started()
	_emit_visual_cue("FINALE_MATCHCUT_BEAT_%d" % beat_index, "", _current_quadrant, Vector3.ZERO)

	if beat_index == 0:
		_trigger_duck("sfx_critical")
	elif beat_index >= 1 and beat_index <= 5 and _music_players.size() > 3:
		var beat_dbs := [-24.0, -18.0, -14.0, -10.0, -5.0]
		var target_db: float = beat_dbs[beat_index - 1]
		if _music_tween and _music_tween.is_valid():
			_music_tween.kill()
		_music_tween = create_tween()
		_music_tween.tween_property(_music_players[3], "volume_db", target_db, 0.45)

	if beat_index >= 5:
		play_cue("FOLEY_IMPRINT_STAMP_RESONANCE")
	elif beat_index >= 1:
		play_cue("FOLEY_CURSOR_PULSE_LV")


func get_bus_volumes() -> Dictionary:
	var out := {}
	for bus_name in BUS_ORDER:
		var db := float(_bus_base_db.get(bus_name, 0.0))
		out[bus_name] = 0.0 if db <= -79.0 else clampf(db_to_linear(db), 0.0, 1.0)
	return out


func set_bus_volume(bus_name: String, linear_0_1: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var clamped := clampf(linear_0_1, 0.0, 1.0)
	var db := -80.0 if clamped <= 0.0001 else linear_to_db(clamped)
	_bus_base_db[bus_name] = db
	_apply_bus_volume_with_duck(bus_name)
	_save_audio_settings()


func _apply_bus_volume_with_duck(bus_name: String) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var base := float(_bus_base_db.get(bus_name, 0.0))
	var duck := float(_duck_offsets.get(bus_name, 0.0))
	AudioServer.set_bus_volume_db(idx, base + duck)


func _trigger_duck(source_type: String) -> void:
	var bgm_duck := -5.5
	var amb_duck := -4.0
	var attack := 0.12
	var release := 0.65

	if source_type == "sfx_critical":
		bgm_duck = -6.0
		amb_duck = -8.0
		attack = 0.025
		release = 0.48
	elif source_type == "ritual":
		bgm_duck = -3.0
		amb_duck = 0.0
		attack = 0.2
		release = 0.5

	_duck_bus("BGM", bgm_duck, attack, release)
	if amb_duck != 0.0:
		_duck_bus("Ambience", amb_duck, attack, release)


func _duck_bus(bus_name: String, duck_db: float, attack: float, release: float) -> void:
	if _duck_tweens.has(bus_name) and _duck_tweens[bus_name] != null and _duck_tweens[bus_name].is_valid():
		_duck_tweens[bus_name].kill()
	var tw := create_tween()
	_duck_tweens[bus_name] = tw
	tw.tween_method(func(v: float) -> void:
		_duck_offsets[bus_name] = v
		_apply_bus_volume_with_duck(bus_name)
	, float(_duck_offsets.get(bus_name, 0.0)), duck_db, attack)
	tw.tween_method(func(v: float) -> void:
		_duck_offsets[bus_name] = v
		_apply_bus_volume_with_duck(bus_name)
	, duck_db, 0.0, release)


func _emit_visual_cue(cue_id: String, caption_text: String, quad_id: String, world_pos: Vector3) -> void:
	var eb: Node = get_node_or_null("/root/EventBus") if is_inside_tree() else null
	if eb != null and eb.has_signal("visual_audio_cue"):
		eb.emit_signal("visual_audio_cue", cue_id, caption_text, quad_id, world_pos)
	else:
		visual_audio_cue.emit(cue_id, caption_text, quad_id, world_pos)


func _load_stream(path: String) -> AudioStream:
	if path.is_empty():
		return null
	if _stream_cache.has(path):
		return _stream_cache[path] as AudioStream
	if not ResourceLoader.exists(path):
		return null
	var stream := load(path) as AudioStream
	_stream_cache[path] = stream
	return stream


func _load_audio_settings() -> void:
	if not FileAccess.file_exists(AUDIO_SETTINGS_PATH):
		return
	var f := FileAccess.open(AUDIO_SETTINGS_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var vols: Variant = (parsed as Dictionary).get("volumes", {})
	if typeof(vols) == TYPE_DICTIONARY:
		for bus_name in BUS_ORDER:
			if (vols as Dictionary).has(bus_name):
				var lin := clampf(float((vols as Dictionary)[bus_name]), 0.0, 1.0)
				_bus_base_db[bus_name] = -80.0 if lin <= 0.0001 else linear_to_db(lin)
				_apply_bus_volume_with_duck(bus_name)


func _save_audio_settings() -> void:
	var f := FileAccess.open(AUDIO_SETTINGS_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"volumes": get_bus_volumes()}, "\t"))


func _stop_and_kill_all() -> void:
	for i in range(_pool.size()):
		if i < _pool_tweens.size():
			_kill_pool_tween(i)
		_pool[i].stop()
	if _amb_tween and _amb_tween.is_valid():
		_amb_tween.kill()
	if _lpf_tween and _lpf_tween.is_valid():
		_lpf_tween.kill()
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	for bus_name in _duck_tweens.keys():
		var tw: Variant = _duck_tweens.get(bus_name, null)
		if tw != null and tw is Tween and (tw as Tween).is_valid():
			(tw as Tween).kill()
	_duck_tweens.clear()
	_duck_offsets = {"BGM": 0.0, "Ambience": 0.0}
	for p in _amb_players:
		p.stop()
	for p in _music_players:
		p.stop()


func prepare_shutdown() -> void:
	_stop_and_kill_all()
	_stream_cache.clear()


func _exit_tree() -> void:
	_stop_and_kill_all()
	_stream_cache.clear()


func finish() -> void:
	_stop_and_kill_all()
	if not is_inside_tree():
		return
	var tree := get_tree()
	if tree != null:
		await tree.create_timer(0.12, true, false, true).timeout
