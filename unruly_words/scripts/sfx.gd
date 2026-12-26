extends Node

const NAMES := ["click", "crack", "boing", "scratch", "screech", "slam_confetti", "page_flip", "unlock", "thud", "key_slam", "printer"]
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _muted := false

func _ready() -> void:
	for n in NAMES:
		var path := "res://assets/sfx/%s.wav" % n
		if ResourceLoader.exists(path):
			_streams[n] = load(path)
	for i in range(8):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)

func set_muted(m: bool) -> void:
	_muted = m

func is_muted() -> bool:
	return _muted

func play(sound_name: String, volume_db: float = -4.0, pitch_jitter: float = 0.08, base_pitch: float = 1.0) -> void:
	if _muted:
		return
	if not _streams.has(sound_name):
		return
	for p in _players:
		if not p.playing:
			p.stream = _streams[sound_name]
			p.volume_db = volume_db
			p.pitch_scale = maxf(0.45, base_pitch + randf_range(-pitch_jitter, pitch_jitter))
			p.play()
			return
	var p0 := _players[0]
	p0.stream = _streams[sound_name]
	p0.volume_db = volume_db
	p0.pitch_scale = maxf(0.45, base_pitch + randf_range(-pitch_jitter, pitch_jitter))
	p0.play()
