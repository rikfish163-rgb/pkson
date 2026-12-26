extends SceneTree

const LEGACY_NAMES := [
	"click", "crack", "boing", "scratch", "screech", "slam_confetti",
	"page_flip", "unlock", "thud", "key_slam", "printer",
	"ceramic_tap", "paper_rustle", "lamp_click", "forecast"
]

var _cues_received: Array[String] = []


func _init() -> void:
	var script := load("res://scripts/audio/audio_director.gd") as GDScript
	assert(script != null, "Failed to load audio_director.gd")
	var director: Node = script.new()
	assert(director != null, "Failed to instantiate AudioDirector")
	root.add_child(director)
	await process_frame

	# Connect fallback signal
	director.connect("visual_audio_cue", func(cue_id: String, _cap: String, _quad: String, _pos: Vector3) -> void:
		_cues_received.append(cue_id)
	)

	# 1. Verify 6 buses exist in order
	var expected_buses := ["Master", "BGM", "Ambience", "SFX", "UI", "Voice"]
	for i in range(expected_buses.size()):
		var idx := AudioServer.get_bus_index(expected_buses[i])
		assert(idx >= 0, "Missing bus: %s" % expected_buses[i])

	# 2. Verify mute / unmute
	director.set_muted(true)
	assert(director.is_muted() == true, "is_muted should be true")
	director.set_muted(false)
	assert(director.is_muted() == false, "is_muted should be false")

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
	assert(vols.has("Master") and vols.has("BGM") and vols.has("Voice"), "get_bus_volumes missing keys")
	director.set_bus_volume("BGM", 0.5)
	var vols2: Dictionary = director.get_bus_volumes()
	assert(absf(float(vols2["BGM"]) - 0.5) < 0.02, "set_bus_volume BGM mismatch")

	# 7. Verify visual_audio_cue fired even under Dummy driver
	assert(_cues_received.size() >= LEGACY_NAMES.size() + 1, "visual_audio_cue should emit under Dummy driver")

	# 8. Verify finish() and prepare_shutdown()
	await director.finish()
	director.prepare_shutdown()
	print("AUDIO_DIRECTOR_SMOKE_PASS cues=%d has_output=%s" % [_cues_received.size(), str(director.has_output)])
	quit(0)
