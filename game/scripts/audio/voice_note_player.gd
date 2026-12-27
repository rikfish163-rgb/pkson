class_name VoiceNotePlayer
extends Node

## WeChat-style character voice note transport player.
## Supports press-hold-to-listen, release-to-pause (including gentle 0:03 hesitation pauses),
## tap-toggle accessibility, replay, advancing playback_position, and live RMS waveform bars.
## Routes exclusively to AUD-4 voice buses (Voice_Close or Voice_Diegetic), never Master.

signal state_changed(state: VoiceNoteViewState)
signal playback_started(cue_id: StringName, duration_sec: float)
signal playback_paused(cue_id: StringName, position_sec: float)
signal playback_resumed(cue_id: StringName, position_sec: float)
signal playback_finished(cue_id: StringName)
signal hesitation_reached(cue_id: StringName, position_sec: float)
signal waveform_updated(amplitudes: PackedFloat32Array, rms_level: float)

const WAVEFORM_BAR_COUNT: int = 24
const WAVEFORM_UPDATE_INTERVAL_SEC: float = 0.05 ## 20 Hz UI waveform bar cadence
const CROSSFADE_OUT_SEC: float = 0.06
const DEFAULT_FALLBACK_DURATION_SEC: float = 1.8
const DEFAULT_HESITATION_SEC: float = 3.0
const MIN_BAR_HEIGHT: float = 0.12

## When true and hesitation_pause_sec > 0.0, gently pauses at the authored hesitation timestamp (e.g. 0:03).
@export var pause_at_hesitation: bool = false
## Authored mid-clip hesitation mark (e.g. 3.0 sec for 0:03 pause). 0.0 disables hesitation trigger.
@export var hesitation_pause_sec: float = 0.0

var playback_position: float:
	get:
		return _position_sec

var duration_sec: float:
	get:
		return _duration_sec

var live_rms_level: float:
	get:
		return _live_rms_level

var _player: AudioStreamPlayer = null
var _fade_tween: Tween = null
var _resolver: Callable = Callable()

var _current_cue: VoiceCue = null
var _current_stream: AudioStream = null
var _current_bus: StringName = AudioBusNames.VOICE_CLOSE
var _cue_id: StringName = &""
var _transport: NarrativeTypes.VoiceTransport = NarrativeTypes.VoiceTransport.IDLE
var _position_sec: float = 0.0
var _duration_sec: float = 0.0
var _live_rms_level: float = 0.0
var _measured_rms_db: float = -18.5
var _waveform_profile: PackedFloat32Array = PackedFloat32Array()
var _waveform_bars: PackedFloat32Array = PackedFloat32Array()
var _waveform_accum_sec: float = 0.0
var _hesitation_fired: bool = false
var _is_holding_listen: bool = false
var _ignore_next_finished: bool = false
var _target_volume_db: float = -1.5


func _ready() -> void:
	_ensure_player()
	_waveform_bars = _make_resting_waveform()
	set_process(false)


func _exit_tree() -> void:
	prepare_shutdown()


func configure_resolver(resolver_callable: Callable) -> void:
	_resolver = resolver_callable


func play(
	cue: VoiceCue,
	dialect: NarrativeTypes.DialectAffinity = NarrativeTypes.DialectAffinity.MANDARIN,
	cast_seed: int = 104729
) -> void:
	if cue == null:
		return
	var stream: AudioStream = null
	var metadata: Dictionary = {}
	if _resolver.is_valid():
		var resolved: Variant = _resolver.call(cue, dialect, cast_seed)
		if resolved is Dictionary:
			var resolved_dict: Dictionary = resolved as Dictionary
			var stream_raw: Variant = resolved_dict.get("stream", null)
			if stream_raw is AudioStream:
				stream = stream_raw as AudioStream
			var meta_raw: Variant = resolved_dict.get("metadata", {})
			if meta_raw is Dictionary:
				metadata = meta_raw as Dictionary
	elif cue.stream_path != "":
		stream = _load_audio_stream(cue.stream_path)
	play_resolved(cue, stream, metadata)


func play_resolved(cue: VoiceCue, stream: AudioStream, metadata: Dictionary = {}) -> void:
	if cue == null:
		return
	_ensure_player()
	_kill_fade_tween()
	if _player.playing:
		_ignore_next_finished = true
		_player.stop()

	_current_cue = cue
	_current_stream = stream
	_cue_id = cue.cue_id if cue.cue_id != &"" else StringName(String(metadata.get("cue_id", "voice_note")))
	_current_bus = _resolve_safe_voice_bus(cue.bus_name)
	_target_volume_db = clampf(cue.volume_db, -24.0, 6.0)
	_measured_rms_db = _metadata_float(metadata, "measured_rms_dbfs", -18.5)

	var meta_hesitation: float = _metadata_float(metadata, "mid_pause_at_sec", 0.0)
	if meta_hesitation > 0.0:
		hesitation_pause_sec = meta_hesitation
	_hesitation_fired = false

	var stream_len: float = stream.get_length() if stream != null else 0.0
	var meta_len: float = _metadata_float(metadata, "duration_sec", 0.0)
	if stream_len > 0.05:
		_duration_sec = stream_len
	elif meta_len > 0.05:
		_duration_sec = meta_len
	else:
		_duration_sec = DEFAULT_FALLBACK_DURATION_SEC

	_position_sec = 0.0
	_waveform_accum_sec = 0.0
	_waveform_profile = _build_waveform_profile(_cue_id, _duration_sec, _measured_rms_db, hesitation_pause_sec)

	_player.bus = _current_bus
	_player.stream = _current_stream
	_player.pitch_scale = 1.0 ## Never distort real human age/timbre via pitch shift.
	_player.volume_db = _target_volume_db
	_ignore_next_finished = false
	if _current_stream != null and _can_emit_hardware_audio():
		_player.play(0.0)

	_transport = NarrativeTypes.VoiceTransport.PLAYING
	_update_live_waveform()
	set_process(true)
	playback_started.emit(_cue_id, _duration_sec)
	_emit_state()


## WeChat authentic press-and-hold-to-listen start.
func press_hold_to_listen() -> void:
	_is_holding_listen = true
	if _current_cue == null:
		return
	match _transport:
		NarrativeTypes.VoiceTransport.PAUSED:
			resume()
		NarrativeTypes.VoiceTransport.FINISHED, NarrativeTypes.VoiceTransport.IDLE:
			replay()
		NarrativeTypes.VoiceTransport.PLAYING:
			pass


## WeChat authentic release-to-pause (holds exact playback_position, e.g. 0:03 hesitation).
func release_to_pause() -> void:
	_is_holding_listen = false
	if _transport == NarrativeTypes.VoiceTransport.PLAYING:
		pause()


func toggle_play_pause() -> void:
	match _transport:
		NarrativeTypes.VoiceTransport.PLAYING:
			pause()
		NarrativeTypes.VoiceTransport.PAUSED:
			resume()
		NarrativeTypes.VoiceTransport.FINISHED, NarrativeTypes.VoiceTransport.IDLE:
			if _current_cue != null:
				replay()


func pause() -> void:
	if _transport != NarrativeTypes.VoiceTransport.PLAYING:
		return
	_sync_position_from_hardware()
	_kill_fade_tween()
	if _player != null and _player.playing:
		_ignore_next_finished = true
		_player.stop()
	_transport = NarrativeTypes.VoiceTransport.PAUSED
	_live_rms_level = 0.0
	_waveform_bars = _make_paused_waveform()
	set_process(false)
	playback_paused.emit(_cue_id, _position_sec)
	waveform_updated.emit(_waveform_bars.duplicate(), _live_rms_level)
	_emit_state()


func resume() -> void:
	if _current_cue == null:
		return
	if _transport == NarrativeTypes.VoiceTransport.PLAYING:
		return
	if _transport == NarrativeTypes.VoiceTransport.FINISHED or _position_sec >= _duration_sec:
		replay()
		return
	_ensure_player()
	_kill_fade_tween()
	_player.bus = _current_bus
	_player.stream = _current_stream
	_player.pitch_scale = 1.0
	_player.volume_db = _target_volume_db
	_ignore_next_finished = false
	if _current_stream != null and _can_emit_hardware_audio():
		_player.play(_position_sec)
	_transport = NarrativeTypes.VoiceTransport.PLAYING
	_update_live_waveform()
	set_process(true)
	playback_resumed.emit(_cue_id, _position_sec)
	_emit_state()


func replay() -> void:
	if _current_cue == null:
		return
	_ensure_player()
	_kill_fade_tween()
	if _player.playing:
		_ignore_next_finished = true
		_player.stop()
	_position_sec = 0.0
	_waveform_accum_sec = 0.0
	_hesitation_fired = false
	_player.bus = _current_bus
	_player.stream = _current_stream
	_player.pitch_scale = 1.0
	_player.volume_db = _target_volume_db
	_ignore_next_finished = false
	if _current_stream != null and _can_emit_hardware_audio():
		_player.play(0.0)
	_transport = NarrativeTypes.VoiceTransport.PLAYING
	_update_live_waveform()
	set_process(true)
	playback_started.emit(_cue_id, _duration_sec)
	_emit_state()


func seek_and_hold(position_sec: float) -> void:
	if _current_cue == null:
		_position_sec = maxf(0.0, position_sec)
		_transport = NarrativeTypes.VoiceTransport.PAUSED
		_emit_state()
		return
	var clamped_pos: float = clampf(position_sec, 0.0, maxf(_duration_sec, 0.0))
	_kill_fade_tween()
	if _player != null and _player.playing:
		_ignore_next_finished = true
		_player.stop()
	_position_sec = clamped_pos
	_transport = NarrativeTypes.VoiceTransport.PAUSED
	_live_rms_level = 0.0
	_waveform_bars = _make_paused_waveform()
	set_process(false)
	playback_paused.emit(_cue_id, _position_sec)
	waveform_updated.emit(_waveform_bars.duplicate(), _live_rms_level)
	_emit_state()


func stop() -> void:
	_is_holding_listen = false
	_kill_fade_tween()
	var was_active: bool = _transport == NarrativeTypes.VoiceTransport.PLAYING or _transport == NarrativeTypes.VoiceTransport.PAUSED
	var ended_id: StringName = _cue_id
	if _player != null and _player.playing:
		_ignore_next_finished = true
		_player.stop()
	_transport = NarrativeTypes.VoiceTransport.FINISHED if ended_id != &"" else NarrativeTypes.VoiceTransport.IDLE
	_live_rms_level = 0.0
	_waveform_bars = _make_resting_waveform()
	set_process(false)
	waveform_updated.emit(_waveform_bars.duplicate(), _live_rms_level)
	_emit_state()
	if was_active and ended_id != &"":
		playback_finished.emit(ended_id)


func fade_out_and_stop(fade_sec: float = CROSSFADE_OUT_SEC) -> void:
	if _player == null or not _player.playing or fade_sec <= 0.0:
		stop()
		return
	_kill_fade_tween()
	_fade_tween = create_tween()
	_fade_tween.tween_property(_player, "volume_db", -40.0, fade_sec)
	_fade_tween.tween_callback(stop)


func state() -> VoiceNoteViewState:
	var view := VoiceNoteViewState.new()
	view.cue_id = _cue_id
	view.transport = _transport
	view.position_sec = _position_sec
	view.duration_sec = _duration_sec
	view.waveform = _waveform_bars.duplicate()
	view.elapsed_label_key = &"voice_elapsed"
	return view


func get_waveform_amplitudes() -> PackedFloat32Array:
	return _waveform_bars.duplicate()


func get_formatted_duration() -> String:
	var total: int = maxi(1, int(round(_duration_sec)))
	var mins: int = total / 60
	var secs: int = total % 60
	if mins > 0:
		return "%d:%02d" % [mins, secs]
	return "%d\"" % secs


func get_active_bus() -> StringName:
	return _current_bus


func get_duration_sec() -> float:
	return _duration_sec


func is_playing() -> bool:
	return _transport == NarrativeTypes.VoiceTransport.PLAYING


func is_paused() -> bool:
	return _transport == NarrativeTypes.VoiceTransport.PAUSED


func is_holding_listen() -> bool:
	return _is_holding_listen


func is_active_voice_close() -> bool:
	return _transport == NarrativeTypes.VoiceTransport.PLAYING and _current_bus == AudioBusNames.VOICE_CLOSE


func get_current_stream_path() -> String:
	if _current_stream != null and _current_stream.resource_path != "":
		return _current_stream.resource_path
	return ""


func prepare_shutdown() -> void:
	_kill_fade_tween()
	_is_holding_listen = false
	set_process(false)
	if _player != null:
		_ignore_next_finished = true
		if _player.playing:
			_player.stop()
		_player.stream = null
	_current_stream = null
	_current_cue = null
	_resolver = Callable()


static func _can_emit_hardware_audio() -> bool:
	return AudioServer.get_driver_name() != "Dummy" or not Engine.get_write_movie_path().is_empty()


func _process(delta: float) -> void:
	if _transport != NarrativeTypes.VoiceTransport.PLAYING:
		set_process(false)
		return
	_position_sec += delta
	_sync_position_from_hardware()

	if hesitation_pause_sec > 0.0 and not _hesitation_fired and _position_sec >= hesitation_pause_sec and hesitation_pause_sec < _duration_sec:
		_hesitation_fired = true
		hesitation_reached.emit(_cue_id, hesitation_pause_sec)
		if pause_at_hesitation:
			_position_sec = hesitation_pause_sec
			pause()
			return

	if _duration_sec > 0.0 and _position_sec >= _duration_sec:
		_finish_playback()
		return

	_waveform_accum_sec += delta
	if _waveform_accum_sec >= WAVEFORM_UPDATE_INTERVAL_SEC:
		_waveform_accum_sec = 0.0
		_update_live_waveform()
		_emit_state()


func _sync_position_from_hardware() -> void:
	if _player == null or not _player.playing:
		return
	if AudioServer.get_driver_name() == "Dummy":
		return
	var hw_pos: float = _player.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
	if hw_pos >= 0.0:
		var clamped_hw: float = clampf(hw_pos, 0.0, _duration_sec)
		if clamped_hw > _position_sec:
			_position_sec = clamped_hw


func _finish_playback() -> void:
	if _transport != NarrativeTypes.VoiceTransport.PLAYING:
		return
	_kill_fade_tween()
	if _player != null and _player.playing:
		_ignore_next_finished = true
		_player.stop()
	_position_sec = _duration_sec
	_transport = NarrativeTypes.VoiceTransport.FINISHED
	_is_holding_listen = false
	_live_rms_level = 0.0
	_waveform_bars = _make_resting_waveform()
	set_process(false)
	waveform_updated.emit(_waveform_bars.duplicate(), _live_rms_level)
	_emit_state()
	if _cue_id != &"":
		playback_finished.emit(_cue_id)


func _on_player_finished() -> void:
	if _ignore_next_finished:
		_ignore_next_finished = false
		return
	if _transport == NarrativeTypes.VoiceTransport.PLAYING:
		_finish_playback()


func _ensure_player() -> void:
	if _player != null:
		return
	_player = AudioStreamPlayer.new()
	_player.name = "VoiceNoteStreamPlayer"
	_player.bus = AudioBusNames.VOICE_CLOSE
	_player.max_polyphony = 1
	_player.finished.connect(_on_player_finished)
	add_child(_player)


func _resolve_safe_voice_bus(requested_bus: StringName) -> StringName:
	var canonical: StringName = AudioBusNames.canonicalize_voice_bus(requested_bus)
	if canonical == AudioBusNames.VOICE_CLOSE or canonical == AudioBusNames.VOICE_DIEGETIC:
		return canonical
	return AudioBusNames.VOICE_CLOSE


func _update_live_waveform() -> void:
	if _waveform_profile.size() != WAVEFORM_BAR_COUNT:
		_waveform_profile = _build_waveform_profile(_cue_id, _duration_sec, _measured_rms_db, hesitation_pause_sec)
	var bus_energy: float = _sample_bus_rms_normalized(_current_bus)
	var progress_ratio: float = clampf(_position_sec / maxf(_duration_sec, 0.01), 0.0, 1.0)
	var playhead_idx: float = progress_ratio * float(WAVEFORM_BAR_COUNT - 1)
	var has_live_bus: bool = bus_energy > 0.02

	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(WAVEFORM_BAR_COUNT)
	var active_sum: float = 0.0
	var active_count: int = 0
	for i: int in range(WAVEFORM_BAR_COUNT):
		var base_amp: float = _waveform_profile[i]
		var dist: float = absf(float(i) - playhead_idx)
		var local_wave: float = 0.78 + 0.22 * sin(_position_sec * 11.0 + float(i) * 0.65)
		var live_mod: float = lerpf(local_wave, clampf(0.45 + bus_energy * 0.95, 0.2, 1.25), 0.65 if has_live_bus else 0.0)
		var bar: float = base_amp
		if dist <= 2.5:
			var proximity: float = 1.0 - (dist / 2.5)
			bar = clampf(base_amp * lerpf(1.0, live_mod, proximity), MIN_BAR_HEIGHT, 1.0)
			active_sum += bar
			active_count += 1
		elif float(i) < playhead_idx:
			bar = clampf(base_amp * 0.92, MIN_BAR_HEIGHT, 1.0)
		else:
			bar = clampf(base_amp * 0.55, MIN_BAR_HEIGHT, 0.85)
		out[i] = bar

	_waveform_bars = out
	if has_live_bus:
		_live_rms_level = bus_energy
	elif active_count > 0:
		_live_rms_level = clampf(active_sum / float(active_count), 0.0, 1.0)
	else:
		_live_rms_level = MIN_BAR_HEIGHT
	waveform_updated.emit(_waveform_bars.duplicate(), _live_rms_level)


func _sample_bus_rms_normalized(bus_name: StringName) -> float:
	var bus_idx: int = AudioServer.get_bus_index(bus_name)
	if bus_idx < 0:
		return 0.0
	var left_db: float = AudioServer.get_bus_peak_volume_left_db(bus_idx, 0)
	var right_db: float = AudioServer.get_bus_peak_volume_right_db(bus_idx, 0)
	var peak_db: float = maxf(left_db, right_db)
	if peak_db <= -70.0 or is_nan(peak_db) or is_inf(peak_db):
		return 0.0
	return clampf(db_to_linear(peak_db) * 1.65, 0.0, 1.0)


func _build_waveform_profile(cue_id: StringName, dur: float, rms_db: float, pause_sec: float) -> PackedFloat32Array:
	var profile: PackedFloat32Array = PackedFloat32Array()
	profile.resize(WAVEFORM_BAR_COUNT)
	var seed_hash: int = hash(String(cue_id))
	var rms_gain: float = clampf((rms_db + 36.0) / 22.0, 0.35, 1.0)
	var pause_norm: float = clampf(pause_sec / maxf(dur, 0.01), 0.0, 1.0) if pause_sec > 0.0 else -1.0
	for i: int in range(WAVEFORM_BAR_COUNT):
		var t: float = float(i) / float(WAVEFORM_BAR_COUNT - 1)
		var phrase_env: float = sin(t * PI)
		var h: int = int(abs(hash(seed_hash + i * 7919))) % 1000
		var syllable: float = 0.45 + 0.55 * (float(h) / 1000.0)
		var amp: float = clampf((0.24 + 0.72 * phrase_env * syllable) * rms_gain, MIN_BAR_HEIGHT, 0.98)
		if pause_norm > 0.0 and absf(t - pause_norm) < 0.08:
			amp = MIN_BAR_HEIGHT + 0.05
		profile[i] = amp
	return profile


func _make_resting_waveform() -> PackedFloat32Array:
	var arr: PackedFloat32Array = PackedFloat32Array()
	arr.resize(WAVEFORM_BAR_COUNT)
	for i: int in range(WAVEFORM_BAR_COUNT):
		arr[i] = MIN_BAR_HEIGHT
	return arr


func _make_paused_waveform() -> PackedFloat32Array:
	if _waveform_profile.size() != WAVEFORM_BAR_COUNT:
		return _make_resting_waveform()
	var arr: PackedFloat32Array = PackedFloat32Array()
	arr.resize(WAVEFORM_BAR_COUNT)
	for i: int in range(WAVEFORM_BAR_COUNT):
		arr[i] = clampf(_waveform_profile[i] * 0.48, MIN_BAR_HEIGHT, 0.65)
	return arr


func _metadata_float(metadata: Dictionary, key: String, fallback: float) -> float:
	var raw: Variant = metadata.get(key, null)
	if raw is float or raw is int:
		return float(raw)
	if raw is String and (raw as String).is_valid_float():
		return float(raw as String)
	return fallback


func _load_audio_stream(res_path: String) -> AudioStream:
	if res_path == "":
		return null
	if ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is AudioStream:
			return res as AudioStream
	if FileAccess.file_exists(res_path):
		if res_path.ends_with(".ogg"):
			return AudioStreamOggVorbis.load_from_file(res_path)
		if res_path.ends_with(".wav"):
			return AudioStreamWAV.load_from_file(res_path)
	return null


func _emit_state() -> void:
	state_changed.emit(state())


func _kill_fade_tween() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null
