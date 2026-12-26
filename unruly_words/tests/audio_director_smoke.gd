extends SceneTree

const LEGACY_NAMES := [
	"click", "crack", "boing", "scratch", "screech", "slam_confetti",
	"page_flip", "unlock", "thud", "key_slam", "printer",
	"ceramic_tap", "paper_rustle", "lamp_click", "forecast"
]

var _cues_received: Array[String] = []
var _failures: int = 0


func _check(cond: bool, message: String) -> void:
	if not cond:
		_failures += 1
		printerr("AUDIO_DIRECTOR_SMOKE_FAIL: %s" % message)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var script := load("res://scripts/audio/audio_director.gd") as GDScript
	_check(script != null, "Failed to load audio_director.gd")
	if script == null:
		quit(1)
		return
	var director: Node = script.new()
	_check(director != null, "Failed to instantiate AudioDirector")
	if director == null:
		quit(1)
		return
	root.add_child(director)
	await process_frame

	# AudioDirector routes visual_audio_cue through /root/EventBus when present, else self
	var cue_cb := func(cue_id: String, _cap: String, _quad: String, _pos: Vector3) -> void:
		_cues_received.append(cue_id)
	var eb := root.get_node_or_null("EventBus")
	var cue_source: Node = eb if (eb != null and eb.has_signal("visual_audio_cue")) else director
	cue_source.connect("visual_audio_cue", cue_cb)

	# 1. Verify 6 buses exist in order
	var expected_buses := ["Master", "BGM", "Ambience", "SFX", "UI", "Voice"]
	for i in range(expected_buses.size()):
		var idx := AudioServer.get_bus_index(expected_buses[i])
		_check(idx >= 0, "Missing bus: %s" % expected_buses[i])

	# 2. Verify mute / unmute
	director.set_muted(true)
	_check(director.is_muted() == true, "is_muted should be true")
	director.set_muted(false)
	_check(director.is_muted() == false, "is_muted should be false")

	# 2b. Verify zero-voice default discipline (Voice playback disabled by default)
	_check(director.is_voice_playback_enabled() == false, "voice playback should be disabled by default")

	# 3. Verify all 15 legacy names + unknown name (without crashing)
	for name in LEGACY_NAMES:
		director.play(name)
	director.play("nonexistent_sound_xyz")
	director.play("nonexistent_sound_xyz") # should warn once

	# 4. Verify play_cue, ambience, set_ambience_state
	director.play_cue("FOLEY_WOOD_TILE_PICK", Vector3(0.1, 0.0, 0.2), -2.0)
	for phase in ["night", "lamp", "overcast", "dusk", "morning", "unknown_phase"]:
		director.ambience(phase)
	director.set_ambience_state("overcast", "QUAD_WINDOW", 0.8)

	# 5. Verify sync_narrative_score, play_ritual_cue, play_finale_matchcut_cue
	director.sync_narrative_score(0, 0, false)
	director.sync_narrative_score(1, 2, false)
	director.sync_narrative_score(1, 2, true)
	director.play_ritual_cue("ritual_lamp", "toggle")
	director.play_ritual_cue("ritual_phone_facedown", "commit")
	for beat in range(6):
		director.play_finale_matchcut_cue(beat, float(beat) * 4.0)

	# 6. Verify bus volumes
	var vols: Dictionary = director.get_bus_volumes()
	_check(vols.has("Master") and vols.has("BGM") and vols.has("Voice"), "get_bus_volumes missing keys")
	director.set_bus_volume("BGM", 0.5)
	var vols2: Dictionary = director.get_bus_volumes()
	_check(absf(float(vols2["BGM"]) - 0.5) < 0.02, "set_bus_volume BGM mismatch")

	# 7. Verify visual_audio_cue fired even under Dummy driver
	_check(_cues_received.size() >= LEGACY_NAMES.size() + 1, "visual_audio_cue should emit under Dummy driver")

	# 8. Verify finish() and prepare_shutdown()
	var has_out: bool = bool(director.has_output)
	await director.finish()
	director.prepare_shutdown()
	if is_instance_valid(cue_source) and cue_source.is_connected("visual_audio_cue", cue_cb):
		cue_source.disconnect("visual_audio_cue", cue_cb)
	if director.get_parent() != null:
		director.get_parent().remove_child(director)
	director.free()
	await process_frame

	if _failures > 0:
		quit(1)
		return
	print("AUDIO_DIRECTOR_SMOKE_PASS cues=%d has_output=%s" % [_cues_received.size(), str(has_out)])
	quit(0)
