extends SceneTree

const VOICE_PATH := "res://gflow_edge.ogg"
const FIXTURE_PATH := "res://pcm_fixture.wav"

var _elapsed := 0.0
var _phase := 0
var _capture: AudioEffectCapture
var _spectrum: AudioEffectSpectrumAnalyzerInstance
var _player: AudioStreamPlayer
var _last_report := 0.0
var _peak_db := -200.0
var _capture_rms := 0.0
var _capture_frames := 0
var _capture_drops := 0
var _spectrum_max := Vector2.ZERO
var _waveform_bars: Array[float] = []
var _started := false

func _initialize() -> void:
	call_deferred("_start")

func _start() -> void:
	print("PROBE godot=", Engine.get_version_info().string)
	print("PROBE audio_driver=", AudioServer.get_driver_name())
	print("PROBE mix_rate=", AudioServer.get_mix_rate())
	print("PROBE input_devices=", AudioServer.get_input_device_list())
	AudioServer.input_device = "Default"
	print("PROBE selected_input=", AudioServer.input_device)
	var bus_index := AudioServer.bus_count
	AudioServer.add_bus(bus_index)
	AudioServer.set_bus_name(bus_index, "ProbeMic")
	AudioServer.set_bus_send(bus_index, "")
	var spectrum_effect := AudioEffectSpectrumAnalyzer.new()
	AudioServer.add_bus_effect(bus_index, spectrum_effect, 0)
	_capture = AudioEffectCapture.new()
	AudioServer.add_bus_effect(bus_index, _capture, 1)
	_spectrum = AudioServer.get_bus_effect_instance(bus_index, 0) as AudioEffectSpectrumAnalyzerInstance
	print("PROBE isolated_bus_send='", AudioServer.get_bus_send(bus_index), "'")
	_player = AudioStreamPlayer.new()
	_player.bus = "ProbeMic"
	root.add_child(_player)
	var voice: AudioStream = load(VOICE_PATH)
	print("PROBE ogg_class=", voice.get_class(), " length=", voice.get_length())
	var fixture: AudioStreamWAV = load(FIXTURE_PATH)
	_waveform_bars = _pcm_peak_bars(fixture, 32)
	print("PROBE wav_class=", fixture.get_class(), " format=", fixture.format, " mix_rate=", fixture.mix_rate, " stereo=", fixture.stereo, " length=", fixture.get_length(), " bytes=", fixture.data.size())
	print("PROBE waveform_32=", _waveform_bars)
	var pool: Array[AudioStreamPlayer] = []
	for index in range(16):
		var cast_player := AudioStreamPlayer.new()
		cast_player.stream = voice
		cast_player.bus = "ProbeMic"
		root.add_child(cast_player)
		cast_player.play()
		pool.append(cast_player)
	var playing_count := 0
	for cast_player in pool:
		if cast_player.playing:
			playing_count += 1
	print("PROBE concurrent_playing=", playing_count)
	for cast_player in pool:
		cast_player.stop()
		cast_player.queue_free()
	_player.stream = AudioStreamMicrophone.new()
	_player.play()
	_started = true

func _process(delta: float) -> bool:
	if not _started:
		return false
	_elapsed += delta
	if _elapsed > 10.0:
		push_error("Probe timed out")
		quit(1)
		return false
	var bus_index := AudioServer.get_bus_index("ProbeMic")
	_peak_db = maxf(_peak_db, AudioServer.get_bus_peak_volume_left_db(bus_index, 0))
	var magnitude: Vector2 = _spectrum.get_magnitude_for_frequency_range(50.0, 4000.0)
	_spectrum_max = _spectrum_max.max(magnitude)
	var available := _capture.get_frames_available()
	if available > 0:
		var frames := _capture.get_buffer(available)
		_capture_frames += frames.size()
		for frame in frames:
			_capture_rms += frame.x * frame.x + frame.y * frame.y
	_capture_drops = _capture.get_discarded_frames()
	if _phase == 0 and _elapsed >= 2.0:
		print("PROBE real_mic peak_db=", _peak_db, " frames=", _capture_frames, " drops=", _capture_drops, " spectrum_max=", _spectrum_max)
		_player.stop()
		_player.stream = load(FIXTURE_PATH)
		_player.play()
		_peak_db = -200.0
		_capture_rms = 0.0
		_capture_frames = 0
		_spectrum_max = Vector2.ZERO
		_phase = 1
		_elapsed = 0.0
	elif _phase == 1 and _elapsed >= 1.5:
		var divisor := maxf(_capture_frames * 2.0, 1.0)
		print("PROBE fixture peak_db=", _peak_db, " frames=", _capture_frames, " drops=", _capture_drops, " rms=", sqrt(_capture_rms / divisor), " spectrum_max=", _spectrum_max)
		print("PROBE verdict waveform_nonzero=", _waveform_bars.any(func(value: float) -> bool: return value > 0.0))
		quit()
	return false

func _pcm_peak_bars(stream: AudioStreamWAV, bar_count: int) -> Array[float]:
	assert(stream.format == AudioStreamWAV.FORMAT_16_BITS)
	assert(not stream.stereo)
	var bytes := stream.data
	var sample_count := bytes.size() / 2
	var result: Array[float] = []
	for bar in range(bar_count):
		var first := int(bar * sample_count / bar_count)
		var last := int((bar + 1) * sample_count / bar_count)
		var peak := 0
		for sample_index in range(first, last):
			peak = maxi(peak, absi(bytes.decode_s16(sample_index * 2)))
		result.append(peak / 32768.0)
	return result
