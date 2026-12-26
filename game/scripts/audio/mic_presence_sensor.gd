class_name MicPresenceSensor
extends Node

## Opt-in, local-only microphone presence sensor on the permanently muted MicCapture bus.
## Analyzes 20 Hz RMS breath/whisper energy in RAM and discards frames immediately.
## ZERO disk recording, ZERO network transmission, and 100% zero-mic hold/tap fallback parity.

signal presence_updated(level_db: float, active_sec: float)
signal progress_changed(progress: float)
signal presence_completed(source: StringName)
signal availability_changed(mic_active: bool, reason: StringName)

const SAMPLE_INTERVAL_SEC: float = 0.05 ## 20 Hz RMS polling & immediate RAM discard
const MIN_LEVEL_DB: float = -80.0
const DEFAULT_THRESHOLD_DB: float = -34.0
const DEFAULT_SUSTAIN_SEC: float = 0.9
const DEFAULT_HOLD_FALLBACK_SEC: float = 1.2
const DECAY_RATE_PER_SEC: float = 0.65
const MAX_FRAMES_PER_POLL: int = 2048

const SOURCE_MIC: StringName = &"mic"
const SOURCE_HOLD: StringName = &"hold_fallback"

## Explicit test & QA hook: forces zero-mic fallback mode without mutating saved user preference.
@export var force_mic_unavailable: bool = false:
	set(value):
		if _force_mic_unavailable == value:
			return
		_force_mic_unavailable = value
		_reconcile_capture_state()
	get:
		return _force_mic_unavailable

var _force_mic_unavailable: bool = false
var _opt_in_enabled: bool = false
var _monitoring_active: bool = false
var _hardware_active: bool = false
var _availability_reason: StringName = &"opt_in_off"

var _threshold_db: float = DEFAULT_THRESHOLD_DB
var _sustain_sec: float = DEFAULT_SUSTAIN_SEC
var _hold_fallback_sec: float = DEFAULT_HOLD_FALLBACK_SEC

var _mic_player: AudioStreamPlayer = null
var _capture_effect: AudioEffectCapture = null
var _poll_accum_sec: float = 0.0

var _level_db: float = MIN_LEVEL_DB
var _rms_linear: float = 0.0
var _active_sec: float = 0.0
var _progress: float = 0.0
var _completed: bool = false
var _hold_active: bool = false
var _active_source: StringName = &""


func _ready() -> void:
	_enforce_mic_bus_muted()
	var args: PackedStringArray = OS.get_cmdline_args()
	args.append_array(OS.get_cmdline_user_args())
	if "--force-mic-unavailable" in args:
		_force_mic_unavailable = true
	set_process(false)


func _exit_tree() -> void:
	prepare_shutdown()


func configure(
	enabled: bool,
	forced_unavailable: bool,
	threshold_db: float = DEFAULT_THRESHOLD_DB,
	sustain_sec: float = DEFAULT_SUSTAIN_SEC,
	hold_fallback_sec: float = DEFAULT_HOLD_FALLBACK_SEC
) -> void:
	_opt_in_enabled = enabled
	_force_mic_unavailable = forced_unavailable
	_threshold_db = clampf(threshold_db, -65.0, -6.0)
	_sustain_sec = maxf(0.1, sustain_sec)
	_hold_fallback_sec = maxf(0.1, hold_fallback_sec)
	_monitoring_active = true
	reset_presence()
	_reconcile_capture_state()


func set_opt_in_enabled(enabled: bool) -> void:
	if _opt_in_enabled == enabled:
		return
	_opt_in_enabled = enabled
	_reconcile_capture_state()


func set_force_mic_unavailable(forced: bool) -> void:
	force_mic_unavailable = forced


func set_monitoring_active(active: bool) -> void:
	_monitoring_active = active
	if not _monitoring_active:
		_release_hardware_capture()
		_hold_active = false
		set_process(false)
		return
	_reconcile_capture_state()


func set_hold_fallback_active(held: bool) -> void:
	_hold_active = held
	if _hold_active and _monitoring_active:
		set_process(true)


## Deterministic unified fallback path: 100% parity with live mic presence.
func submit_hold_fallback(delta_sec: float, held: bool) -> void:
	if delta_sec <= 0.0 or _completed:
		return
	_hold_active = held
	if held:
		var hold_ratio: float = clampf(delta_sec / _hold_fallback_sec, 0.0, 1.0)
		var equivalent_active_delta: float = hold_ratio * _sustain_sec
		_active_sec = minf(_sustain_sec, _active_sec + equivalent_active_delta)
		_active_source = SOURCE_HOLD
		_level_db = _threshold_db + 4.0
		_rms_linear = db_to_linear(_level_db)
	else:
		_active_sec = maxf(0.0, _active_sec - delta_sec * DECAY_RATE_PER_SEC)
		if not _hardware_active:
			_level_db = MIN_LEVEL_DB
			_rms_linear = 0.0
	_publish_presence(SOURCE_HOLD)


## Pure RAM RMS analyzer (also directly callable from headless unit tests with synthetic PCM).
func process_pcm_frames(frames: PackedVector2Array, delta_sec: float) -> void:
	var rms: float = compute_rms_linear(frames)
	_rms_linear = rms
	_level_db = linear_to_db(rms) if rms > 0.0001 else MIN_LEVEL_DB
	if _completed:
		presence_updated.emit(_level_db, _active_sec)
		return
	if delta_sec > 0.0:
		if _level_db >= _threshold_db:
			_active_sec = minf(_sustain_sec, _active_sec + delta_sec)
			_active_source = SOURCE_MIC
		elif not _hold_active:
			_active_sec = maxf(0.0, _active_sec - delta_sec * DECAY_RATE_PER_SEC)
	_publish_presence(SOURCE_MIC)


static func compute_rms_linear(frames: PackedVector2Array) -> float:
	var count: int = frames.size()
	if count <= 0:
		return 0.0
	var sum_sq: float = 0.0
	for i: int in range(count):
		var frame: Vector2 = frames[i]
		sum_sq += 0.5 * (frame.x * frame.x + frame.y * frame.y)
	return sqrt(sum_sq / float(count))


static func compute_rms_db(frames: PackedVector2Array) -> float:
	var rms: float = compute_rms_linear(frames)
	return linear_to_db(rms) if rms > 0.0001 else MIN_LEVEL_DB


func reset_presence() -> void:
	_level_db = MIN_LEVEL_DB
	_rms_linear = 0.0
	_active_sec = 0.0
	_progress = 0.0
	_completed = false
	_hold_active = false
	_active_source = &""
	_poll_accum_sec = 0.0
	if _capture_effect != null:
		_capture_effect.clear_buffer()
	progress_changed.emit(0.0)


func stop_and_release() -> void:
	_monitoring_active = false
	_hold_active = false
	_release_hardware_capture()
	_enforce_mic_bus_muted()
	set_process(false)


func prepare_shutdown() -> void:
	stop_and_release()


func is_mic_hardware_active() -> bool:
	return _hardware_active and _mic_player != null and _mic_player.playing


func is_mic_available() -> bool:
	return _can_use_hardware_mic()


func is_fallback_mode() -> bool:
	return not is_mic_hardware_active()


func get_availability_reason() -> StringName:
	return _availability_reason


func get_level_db() -> float:
	return _level_db


func get_rms_linear() -> float:
	return _rms_linear


func get_active_sec() -> float:
	return _active_sec


func get_progress() -> float:
	return _progress


func is_completed() -> bool:
	return _completed


func get_last_source() -> StringName:
	return _active_source


func get_mic_bus_name() -> StringName:
	return AudioBusNames.MIC_CAPTURE


func is_mic_bus_muted() -> bool:
	var idx: int = AudioServer.get_bus_index(AudioBusNames.MIC_CAPTURE)
	if idx < 0:
		return true
	return AudioServer.is_bus_mute(idx)


func _process(delta: float) -> void:
	_enforce_mic_bus_muted()
	if not _monitoring_active:
		set_process(false)
		return
	if _hold_active and not _completed:
		submit_hold_fallback(delta, true)
	if not _hardware_active:
		if not _hold_active and _active_sec > 0.0 and not _completed:
			submit_hold_fallback(delta, false)
		return
	_poll_accum_sec += delta
	if _poll_accum_sec < SAMPLE_INTERVAL_SEC:
		return
	var step_sec: float = _poll_accum_sec
	_poll_accum_sec = 0.0
	_poll_capture_buffer(step_sec)


func _poll_capture_buffer(delta_sec: float) -> void:
	if _capture_effect == null:
		return
	var available: int = _capture_effect.get_frames_available()
	if available <= 0:
		if not _hold_active:
			process_pcm_frames(PackedVector2Array(), delta_sec)
		return
	var to_read: int = mini(available, MAX_FRAMES_PER_POLL)
	var frames: PackedVector2Array = _capture_effect.get_buffer(to_read)
	if available > MAX_FRAMES_PER_POLL:
		_capture_effect.clear_buffer()
	process_pcm_frames(frames, delta_sec)
	# Immediately drop local buffer reference; zero persistence.
	frames = PackedVector2Array()


func _publish_presence(source: StringName) -> void:
	var next_progress: float = clampf(_active_sec / _sustain_sec, 0.0, 1.0)
	var prev_progress: float = _progress
	_progress = next_progress
	presence_updated.emit(_level_db, _active_sec)
	if not is_equal_approx(prev_progress, next_progress):
		progress_changed.emit(_progress)
	if not _completed and _progress >= 1.0:
		_completed = true
		_active_source = source
		presence_completed.emit(source)


func _reconcile_capture_state() -> void:
	_enforce_mic_bus_muted()
	var can_hw: bool = _can_use_hardware_mic()
	if _monitoring_active and can_hw:
		_start_hardware_capture()
	else:
		_release_hardware_capture()
		_availability_reason = _resolve_unavailable_reason()
		availability_changed.emit(false, _availability_reason)
	set_process(_monitoring_active and (_hardware_active or _hold_active))


func _can_use_hardware_mic() -> bool:
	if _force_mic_unavailable:
		return false
	if not _opt_in_enabled:
		return false
	if AudioServer.get_driver_name() == "Dummy":
		return false
	if DisplayServer.get_name() == "headless":
		return false
	if OS.get_name() == "Android":
		var granted: PackedStringArray = OS.get_granted_permissions()
		if not ("android.permission.RECORD_AUDIO" in granted):
			return false
	var mic_idx: int = AudioServer.get_bus_index(AudioBusNames.MIC_CAPTURE)
	if mic_idx < 0:
		return false
	return _find_capture_effect(mic_idx) != null


func _resolve_unavailable_reason() -> StringName:
	if _force_mic_unavailable:
		return &"forced_unavailable"
	if not _opt_in_enabled:
		return &"opt_in_off"
	if AudioServer.get_driver_name() == "Dummy" or DisplayServer.get_name() == "headless":
		return &"dummy_driver"
	if OS.get_name() == "Android":
		return &"permission_not_granted"
	return &"capture_bus_unavailable"


func _start_hardware_capture() -> void:
	_enforce_mic_bus_muted()
	var mic_idx: int = AudioServer.get_bus_index(AudioBusNames.MIC_CAPTURE)
	if mic_idx < 0:
		_release_hardware_capture()
		_availability_reason = &"capture_bus_unavailable"
		availability_changed.emit(false, _availability_reason)
		return
	_capture_effect = _find_capture_effect(mic_idx)
	if _capture_effect == null:
		_release_hardware_capture()
		_availability_reason = &"capture_effect_missing"
		availability_changed.emit(false, _availability_reason)
		return
	if _mic_player == null:
		_mic_player = AudioStreamPlayer.new()
		_mic_player.name = "MicCapturePlayer"
		_mic_player.bus = AudioBusNames.MIC_CAPTURE
		_mic_player.stream = AudioStreamMicrophone.new()
		add_child(_mic_player)
	else:
		_mic_player.bus = AudioBusNames.MIC_CAPTURE
		if not (_mic_player.stream is AudioStreamMicrophone):
			_mic_player.stream = AudioStreamMicrophone.new()
	_enforce_mic_bus_muted()
	_capture_effect.clear_buffer()
	if not _mic_player.playing:
		_mic_player.play()
	_hardware_active = _mic_player.playing
	_availability_reason = &"active" if _hardware_active else &"hardware_start_failed"
	availability_changed.emit(_hardware_active, _availability_reason)


func _release_hardware_capture() -> void:
	_hardware_active = false
	if _capture_effect != null:
		_capture_effect.clear_buffer()
		_capture_effect = null
	if _mic_player != null:
		if _mic_player.playing:
			_mic_player.stop()
		_mic_player.stream = null
		_mic_player.queue_free()
		_mic_player = null
	_enforce_mic_bus_muted()


func _find_capture_effect(bus_idx: int) -> AudioEffectCapture:
	var count: int = AudioServer.get_bus_effect_count(bus_idx)
	for i: int in range(count):
		var eff: AudioEffect = AudioServer.get_bus_effect(bus_idx, i)
		if eff is AudioEffectCapture:
			return eff as AudioEffectCapture
	return null


func _enforce_mic_bus_muted() -> void:
	var mic_idx: int = AudioServer.get_bus_index(AudioBusNames.MIC_CAPTURE)
	if mic_idx >= 0:
		AudioServer.set_bus_mute(mic_idx, true)
