extends Node

const NAMES := ["click", "crack", "boing", "scratch", "screech", "slam_confetti", "page_flip", "unlock", "thud", "key_slam", "printer"]
const AMBIENCE := {"night":"rain_night", "lamp":"room_warm", "dusk":"room_warm", "morning":"morning_breeze"}
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _room := AudioStreamPlayer.new()
var _fade: Tween
var has_output := AudioServer.get_driver_name() != "Dummy" or not Engine.get_write_movie_path().is_empty()

func _ready() -> void:
	for n in NAMES:
		_streams[n] = load("res://assets/sfx/%s.wav" % n)
	for n in ["ceramic_tap","paper_rustle","lamp_click"]:
		_streams[n] = load("res://assets/audio/ambient/sfx_%s.ogg" % n)
	_streams["forecast"] = preload("res://assets/audio/curated_voices/rain_forecast.ogg")
	add_child(_room)
	for i in range(8):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)

func set_muted(m: bool) -> void:
	AudioServer.set_bus_mute(0,m)

func is_muted() -> bool:
	return AudioServer.is_bus_mute(0)

func ambience(phase: String) -> void:
	if not has_output: return
	var stream := load("res://assets/audio/ambient/%s_loop.ogg" % AMBIENCE[phase]) as AudioStream
	if _fade: _fade.kill()
	_fade = create_tween()
	if _room.stream != stream:
		if _room.playing: _fade.tween_property(_room,"volume_db",-50.,.42)
		_fade.tween_callback(func():
			_room.stream = stream
			_room.volume_db = -50.
			_room.play())
	_fade.tween_property(_room,"volume_db",-11.,.74)

func play(sound_name: String, volume_db: float = -4.0, pitch_jitter: float = 0.08, base_pitch: float = 1.0) -> void:
	if not has_output: return
	var player := _players[0]
	for p in _players:
		if not p.playing:
			player = p
			break
	player.stream = _streams[sound_name]
	player.volume_db = volume_db
	player.pitch_scale = base_pitch + randf_range(-pitch_jitter, pitch_jitter)
	player.play()

func finish() -> void:
	if _fade: _fade.kill()
	_room.stop()
	for p in _players:
		p.stop()
	# Let the mixing thread release its current audio buffers before shutdown.
	await get_tree().create_timer(.12, true, false, true).timeout
