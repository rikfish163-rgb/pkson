# res://tests/test_audio_and_zero_mic.gd
# Headless SceneTree test suite for AUD-4 9-bus AudioServer layout, voice_manifest.json,
# VoiceNotePlayer (play / pause-at-0:03 / hold-to-listen / replay), and MicPresenceSensor
# 100% zero-mic parity under force_mic_unavailable=true.
# Run: godot --headless --audio-driver Dummy --path game --script res://tests/test_audio_and_zero_mic.gd
extends SceneTree

const MANIFEST_PATH: String = "res://data/audio/voice_manifest.json"
const AUDIO_STAGE_SCRIPT_PATH: String = "res://scripts/audio/audio_stage.gd"
const ANCHOR_CHEN_PATH: String = "res://assets/audio/voices/anchors/chen_apo.ogg"

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []
var _case_results: Array[Dictionary] = []

var _vn_started_count: int = 0
var _vn_paused_count: int = 0
var _vn_resumed_count: int = 0
var _vn_finished_count: int = 0
var _vn_state_count: int = 0
var _vn_last_paused_pos: float = -1.0

var _mic_completed_count: int = 0
var _mic_completed_source: StringName = &""
var _mic_progress_events: Array[float] = []
var _stage_mic_completed_source: StringName = &""
var _stage_voice_started_count: int = 0


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	var test_names: Array[String] = [
		"test_aud4_nine_buses_and_routing",
		"test_voice_manifest_loads_and_validates",
		"test_voice_note_player_play_pause_003_replay",
		"test_mic_presence_sensor_zero_mic_parity",
		"test_audio_stage_zero_mic_and_bus_audit",
	]

	for test_name: String in test_names:
		var before_pass: int = _passed
		var before_fail: int = _failed
		var finished: Variant = call(test_name)
		if finished != true:
			_record_fail("%s: did not return true (runtime error or abort)" % test_name)
		var case_passed: int = _passed - before_pass
		var case_failed: int = _failed - before_fail
		_case_results.append({
			"name": test_name,
			"passed": case_passed,
			"failed": case_failed,
			"status": "PASS" if case_failed == 0 and case_passed > 0 else "FAIL",
		})

	var verdict: String = "PASS" if (_failed == 0 and _passed > 0) else "FAIL"
	await process_frame
	await process_frame
	var summary: Dictionary = {
		"suite": "test_audio_and_zero_mic",
		"verdict": verdict,
		"assertions_passed": _passed,
		"assertions_failed": _failed,
		"cases": _case_results,
		"failures": _failures,
	}
	print(JSON.stringify(summary, "  "))
	quit(1 if _failed > 0 or _passed == 0 else 0)


func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_record_fail(label)


func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		_passed += 1
	else:
		_record_fail("%s (got=%s expected=%s)" % [label, str(actual), str(expected)])


func _record_fail(message: String) -> void:
	_failed += 1
	_failures.append(message)
	push_error("FAIL: " + message)


func test_aud4_nine_buses_and_routing() -> bool:
	_assert_eq(AudioServer.bus_count, 9, "AudioServer has exact 9 AUD-4 buses")
	for bus_name: StringName in AudioBusNames.ALL_BUSES:
		var idx: int = AudioServer.get_bus_index(bus_name)
		_assert_true(idx >= 0, "AUD-4 bus exists: " + String(bus_name))

	var forbidden_legacy_buses: Array[StringName] = [
		&"BGM",
		&"Foley",
		&"Voice",
		&"VoiceClose",
		&"VoiceRoom",
		&"VoiceStreet",
	]
	for legacy_bus: StringName in forbidden_legacy_buses:
		_assert_eq(
			AudioServer.get_bus_index(legacy_bus),
			-1,
			"legacy forbidden bus absent: " + String(legacy_bus)
		)

	# Verify key routing & safety effects on AUD-4 bus layout.
	var duck_idx: int = AudioServer.get_bus_index(AudioBusNames.MUSIC_DUCK)
	_assert_eq(AudioServer.get_bus_send(duck_idx), AudioBusNames.MUSIC, "MusicDuck sends to Music")

	var voice_close_idx: int = AudioServer.get_bus_index(AudioBusNames.VOICE_CLOSE)
	var voice_diegetic_idx: int = AudioServer.get_bus_index(AudioBusNames.VOICE_DIEGETIC)
	_assert_eq(AudioServer.get_bus_send(voice_close_idx), AudioBusNames.MASTER, "Voice_Close sends to Master")
	_assert_eq(AudioServer.get_bus_send(voice_diegetic_idx), AudioBusNames.MASTER, "Voice_Diegetic sends to Master")

	var mic_idx: int = AudioServer.get_bus_index(AudioBusNames.MIC_CAPTURE)
	_assert_true(AudioServer.is_bus_mute(mic_idx), "MicCapture bus is muted by default")
	var has_capture_fx: bool = false
	for fx_i: int in range(AudioServer.get_bus_effect_count(mic_idx)):
		if AudioServer.get_bus_effect(mic_idx, fx_i) is AudioEffectCapture:
			has_capture_fx = true
			break
	_assert_true(has_capture_fx, "MicCapture bus has AudioEffectCapture attached")

	var master_idx: int = AudioServer.get_bus_index(AudioBusNames.MASTER)
	var has_limiter_fx: bool = false
	for fx_i: int in range(AudioServer.get_bus_effect_count(master_idx)):
		if AudioServer.get_bus_effect(master_idx, fx_i) is AudioEffectHardLimiter:
			has_limiter_fx = true
			break
	_assert_true(has_limiter_fx, "Master bus has AudioEffectHardLimiter")
	return true


func test_voice_manifest_loads_and_validates() -> bool:
	_assert_true(FileAccess.file_exists(MANIFEST_PATH), "voice_manifest.json exists")
	var raw_txt: String = FileAccess.get_file_as_string(MANIFEST_PATH)
	var parser: JSON = JSON.new()
	var parse_err: Error = parser.parse(raw_txt)
	_assert_eq(parse_err, OK, "voice_manifest.json parses as valid JSON")
	_assert_true(parser.data is Dictionary, "voice_manifest.json root is Dictionary")
	if not (parser.data is Dictionary):
		return true

	var root_dict: Dictionary = parser.data as Dictionary
	var buses_raw: Variant = root_dict.get("canonical_buses", [])
	_assert_true(buses_raw is Array and (buses_raw as Array).size() == 9, "manifest declares 9 canonical_buses")
	if buses_raw is Array:
		for b: Variant in (buses_raw as Array):
			_assert_true(
				AudioBusNames.is_known_bus(StringName(String(b))),
				"manifest canonical bus recognized: " + String(b)
			)

	var voices_raw: Variant = root_dict.get("voices", [])
	_assert_true(voices_raw is Array, "manifest contains voices array")
	if voices_raw is Array:
		var voices: Array = voices_raw as Array
		_assert_true(voices.size() >= 60, "manifest has >= 60 packaged voice OGG entries")
		var age_groups: Dictionary[String, bool] = {}
		var missing_files: int = 0
		var bad_buses: int = 0
		var silent_or_clipped: int = 0
		for item: Variant in voices:
			if not (item is Dictionary):
				continue
			var entry: Dictionary = item as Dictionary
			var res_path: String = String(entry.get("res_path", ""))
			if res_path.is_empty() or not FileAccess.file_exists(res_path):
				missing_files += 1
			var bus_name: StringName = StringName(String(entry.get("intended_bus", "")))
			if not AudioBusNames.is_voice_bus(bus_name):
				bad_buses += 1
			if bool(entry.get("is_silent", false)) or bool(entry.get("is_clipped", false)):
				silent_or_clipped += 1
			var ag: String = String(entry.get("age_group", ""))
			if not ag.is_empty():
				age_groups[ag] = true
		_assert_eq(missing_files, 0, "all manifest voice OGG res_paths exist on disk")
		_assert_eq(bad_buses, 0, "all manifest voice entries target Voice_Close or Voice_Diegetic")
		_assert_eq(silent_or_clipped, 0, "zero silent or clipped voices in manifest")
		_assert_eq(age_groups.size(), 7, "all 7 multi-age + Cantonese voice groups covered")

	var amb_raw: Variant = root_dict.get("ambient_assets", [])
	_assert_true(amb_raw is Array and (amb_raw as Array).size() >= 3, "manifest includes >= 3 ambient loops")
	if amb_raw is Array:
		for item: Variant in (amb_raw as Array):
			if item is Dictionary:
				var p: String = String((item as Dictionary).get("res_path", ""))
				_assert_true(FileAccess.file_exists(p), "ambient OGG exists: " + p)

	var sfx_raw: Variant = root_dict.get("sfx_assets", [])
	_assert_true(sfx_raw is Array and (sfx_raw as Array).size() >= 3, "manifest includes >= 3 tactile SFX")
	if sfx_raw is Array:
		for item: Variant in (sfx_raw as Array):
			if item is Dictionary:
				var p: String = String((item as Dictionary).get("res_path", ""))
				_assert_true(FileAccess.file_exists(p), "SFX OGG exists: " + p)

	# Zero-mic parity contract presence & invariants
	var parity_raw: Variant = root_dict.get("zero_mic_parity_contract", {})
	_assert_true(parity_raw is Dictionary, "manifest defines zero_mic_parity_contract")
	if parity_raw is Dictionary:
		var parity: Dictionary = parity_raw as Dictionary
		var inv_raw: Variant = parity.get("mic_bus_invariant", {})
		_assert_true(inv_raw is Dictionary, "mic_bus_invariant present")
		if inv_raw is Dictionary:
			var inv: Dictionary = inv_raw as Dictionary
			_assert_eq(String(inv.get("bus", "")), "MicCapture", "mic invariant bus == MicCapture")
			_assert_eq(bool(inv.get("mute", false)), true, "mic invariant mute == true")
			_assert_eq(bool(inv.get("persisted_to_disk", true)), false, "mic invariant persisted_to_disk == false")
			_assert_eq(bool(inv.get("uploaded_to_network", true)), false, "mic invariant uploaded_to_network == false")
		var actions_raw: Variant = parity.get("per_action_parity", [])
		_assert_true(actions_raw is Array and not (actions_raw as Array).is_empty(), "per_action_parity list non-empty")
		if actions_raw is Array:
			for act_item: Variant in (actions_raw as Array):
				if act_item is Dictionary:
					var eq_str: String = String((act_item as Dictionary).get("zero_mic_equivalent", ""))
					_assert_true(not eq_str.is_empty(), "every mic action defines zero_mic_equivalent")
	return true


func test_voice_note_player_play_pause_003_replay() -> bool:
	_vn_started_count = 0
	_vn_paused_count = 0
	_vn_resumed_count = 0
	_vn_finished_count = 0
	_vn_state_count = 0
	_vn_last_paused_pos = -1.0

	var player: VoiceNotePlayer = VoiceNotePlayer.new()
	player.name = "TestVoiceNotePlayer"
	root.add_child(player)

	player.playback_started.connect(_on_vn_started)
	player.playback_paused.connect(_on_vn_paused)
	player.playback_resumed.connect(_on_vn_resumed)
	player.playback_finished.connect(_on_vn_finished)
	player.state_changed.connect(_on_vn_state_changed)

	var cue: VoiceCue = VoiceCue.new()
	cue.cue_id = &"anchor_chen_apo"
	cue.character_voice_key = &"chen_apo"
	cue.stream_path = ANCHOR_CHEN_PATH
	cue.bus_name = AudioBusNames.VOICE_CLOSE

	# 1. Play real voice OGG on Voice_Close
	player.play(cue, NarrativeTypes.DialectAffinity.MANDARIN, 104729)
	var st_playing: VoiceNoteViewState = player.state()
	_assert_true(player.is_playing(), "VoiceNotePlayer enters playing state")
	_assert_eq(st_playing.transport, NarrativeTypes.VoiceTransport.PLAYING, "state transport == PLAYING")
	_assert_eq(st_playing.cue_id, &"anchor_chen_apo", "state cue_id matches")
	_assert_eq(player.get_active_bus(), AudioBusNames.VOICE_CLOSE, "VoiceNotePlayer routes to Voice_Close")
	_assert_true(st_playing.duration_sec >= 4.0, "real chen_apo.ogg duration >= 4.0s for 0:03 pause test")
	_assert_eq(
		player.get_waveform_amplitudes().size(),
		VoiceNotePlayer.WAVEFORM_BAR_COUNT,
		"waveform amplitudes populated"
	)
	_assert_eq(_vn_started_count, 1, "playback_started emitted once on play")

	# 2. Pause at exact 0:03 hesitation mark
	player.seek_and_hold(3.0)
	var st_paused: VoiceNoteViewState = player.state()
	_assert_true(player.is_paused(), "VoiceNotePlayer enters paused state at 0:03")
	_assert_eq(st_paused.transport, NarrativeTypes.VoiceTransport.PAUSED, "state transport == PAUSED at 0:03")
	_assert_true(is_equal_approx(st_paused.position_sec, 3.0), "paused position held accurately at 3.0s (0:03)")
	_assert_true(is_equal_approx(_vn_last_paused_pos, 3.0), "playback_paused emitted with 3.0s position")
	_assert_eq(_vn_paused_count, 1, "playback_paused emitted once")

	# 3. Authentic WeChat hold-to-listen resume & release-to-pause preserves position
	player.press_hold_to_listen()
	_assert_true(player.is_playing(), "press_hold_to_listen resumes playback")
	_assert_true(player.is_holding_listen(), "is_holding_listen is true while held")
	_assert_eq(_vn_resumed_count, 1, "playback_resumed emitted on hold")
	player.release_to_pause()
	_assert_true(player.is_paused(), "release_to_pause pauses playback")
	_assert_true(not player.is_holding_listen(), "is_holding_listen cleared on release")
	_assert_true(player.state().position_sec >= 2.95, "position preserved across hold/release")

	# 4. Replay resets playhead to 0:00 and restarts playback
	player.replay()
	var st_replay: VoiceNoteViewState = player.state()
	_assert_true(player.is_playing(), "replay enters playing state")
	_assert_eq(st_replay.transport, NarrativeTypes.VoiceTransport.PLAYING, "replay transport == PLAYING")
	_assert_true(is_equal_approx(st_replay.position_sec, 0.0), "replay resets position_sec to 0.0")
	_assert_eq(_vn_started_count, 2, "replay emits playback_started again")
	_assert_true(_vn_state_count >= 5, "state_changed emitted across transport transitions")

	# 5. Clean stop & shutdown
	player.stop()
	_assert_eq(player.state().transport, NarrativeTypes.VoiceTransport.FINISHED, "stop marks transport FINISHED")
	_assert_eq(_vn_finished_count, 1, "playback_finished emitted on stop")
	player.prepare_shutdown()
	player.queue_free()
	return true


func test_mic_presence_sensor_zero_mic_parity() -> bool:
	_mic_completed_count = 0
	_mic_completed_source = &""
	_mic_progress_events.clear()

	# 1. Zero-mic path with force_mic_unavailable = true
	var sensor: MicPresenceSensor = MicPresenceSensor.new()
	sensor.name = "TestMicSensorZeroMic"
	root.add_child(sensor)

	sensor.progress_changed.connect(_on_mic_progress)
	sensor.presence_completed.connect(_on_mic_completed)

	sensor.force_mic_unavailable = true
	sensor.configure(true, true, -34.0, 0.9, 1.2)
	_assert_eq(sensor.force_mic_unavailable, true, "force_mic_unavailable getter is true")
	_assert_eq(sensor.is_mic_available(), false, "hardware mic disabled when force_mic_unavailable=true")
	_assert_eq(sensor.is_mic_hardware_active(), false, "hardware capture never activates when forced unavailable")
	_assert_eq(sensor.is_fallback_mode(), true, "sensor operates in zero-mic fallback mode")
	_assert_eq(sensor.get_availability_reason(), &"forced_unavailable", "availability reason == forced_unavailable")
	_assert_eq(sensor.get_mic_bus_name(), AudioBusNames.MIC_CAPTURE, "sensor targets MicCapture bus")
	_assert_true(sensor.is_mic_bus_muted(), "MicCapture bus stays permanently muted")

	# Drive hold fallback to 100% completion across 4 deterministic 0.3s slices (total 1.2s).
	var prev_prog: float = 0.0
	for step: int in range(4):
		sensor.submit_hold_fallback(0.3, true)
		var cur_prog: float = sensor.get_progress()
		_assert_true(cur_prog > prev_prog, "hold fallback progress increases monotonically at step %d" % step)
		prev_prog = cur_prog

	_assert_true(is_equal_approx(sensor.get_progress(), 1.0), "zero-mic hold fallback reaches progress 1.0")
	_assert_eq(sensor.is_completed(), true, "zero-mic hold fallback marks completed")
	_assert_eq(sensor.get_last_source(), MicPresenceSensor.SOURCE_HOLD, "last_source == hold_fallback")
	_assert_eq(_mic_completed_count, 1, "presence_completed emitted exactly once")
	_assert_eq(_mic_completed_source, MicPresenceSensor.SOURCE_HOLD, "completed signal source == hold_fallback")

	# One-shot guard: further hold input after completion never double-fires completion.
	sensor.submit_hold_fallback(0.5, true)
	_assert_eq(_mic_completed_count, 1, "presence_completed is one-shot until reset_presence()")
	_assert_true(sensor.is_mic_bus_muted(), "MicCapture bus remains muted after hold completion")
	sensor.prepare_shutdown()
	sensor.queue_free()

	# 2. Even when caller attempts to opt in or clear force_mic_unavailable, hardware mic remains disabled.
	var pcm_sensor: MicPresenceSensor = MicPresenceSensor.new()
	pcm_sensor.name = "TestMicSensorPcmParity"
	root.add_child(pcm_sensor)
	pcm_sensor.configure(true, false, -34.0, 0.9, 1.2)
	_assert_eq(pcm_sensor.force_mic_unavailable, true, "MicPresenceSensor locks force_mic_unavailable=true")
	_assert_eq(pcm_sensor.is_mic_available(), false, "MicPresenceSensor locks is_mic_available()=false")
	_assert_eq(pcm_sensor.is_mic_hardware_active(), false, "MicPresenceSensor never starts hardware capture")
	_assert_eq(pcm_sensor.is_fallback_mode(), true, "MicPresenceSensor remains in fallback mode")
	_assert_eq(pcm_sensor.get_availability_reason(), &"forced_unavailable", "locked availability reason == forced_unavailable")

	var silent_frames: PackedVector2Array = _make_pcm_frames(256, 0.0)
	var breath_frames: PackedVector2Array = _make_pcm_frames(256, 0.08) # ~ -21.9 dBFS (> -34 dBFS)
	_assert_true(
		MicPresenceSensor.compute_rms_db(silent_frames) <= -79.0,
		"silent RAM PCM registers at floor dB"
	)
	_assert_true(
		MicPresenceSensor.compute_rms_db(breath_frames) > -34.0,
		"soft breath RAM PCM exceeds -34 dBFS threshold"
	)
	pcm_sensor.process_pcm_frames(silent_frames, 0.3)
	_assert_true(is_equal_approx(pcm_sensor.get_progress(), 0.0), "silence produces 0.0 progress")

	for step: int in range(3):
		pcm_sensor.process_pcm_frames(breath_frames, 0.35)
	_assert_true(is_equal_approx(pcm_sensor.get_progress(), 1.0), "RAM PCM breath reaches identical 1.0 progress")
	_assert_eq(pcm_sensor.is_completed(), true, "RAM PCM breath reaches identical completed state")
	_assert_eq(pcm_sensor.get_last_source(), MicPresenceSensor.SOURCE_MIC, "RAM PCM reports SOURCE_MIC")
	pcm_sensor.prepare_shutdown()
	pcm_sensor.queue_free()
	return true


func test_audio_stage_zero_mic_and_bus_audit() -> bool:
	_stage_mic_completed_source = &""
	var script_res: Resource = ResourceLoader.load(AUDIO_STAGE_SCRIPT_PATH)
	_assert_true(script_res is GDScript, "audio_stage.gd loads cleanly as GDScript")
	if not (script_res is GDScript):
		return true

	var stage_node: Node = (script_res as GDScript).new() as Node
	stage_node.name = "TestAudioStageInstance"
	root.add_child(stage_node)

	_assert_eq(bool(stage_node.call("is_manifest_loaded")), true, "AudioStage auto-loads voice_manifest.json")

	var audit: Dictionary = stage_node.call("audit_player_buses") as Dictionary
	_assert_eq(int(audit.get("master_player_count", -1)), 0, "AudioStage has ZERO players routed to Master")
	_assert_eq(bool(audit.get("mic_bus_muted", false)), true, "AudioStage enforces muted MicCapture bus")
	_assert_eq(bool(audit.get("mic_enabled", true)), false, "AudioStage enforces mic_enabled=false")
	_assert_eq(bool(audit.get("mic_forced_unavailable", false)), true, "AudioStage enforces mic_forced_unavailable=true")
	_assert_eq(bool(audit.get("mic_hardware_active", true)), false, "AudioStage never activates hardware mic")
	_assert_eq(bool(audit.get("ambient_beds_only", false)), true, "AudioStage defaults to ambient_beds_only=true")
	_assert_eq(bool(stage_node.call("is_ambient_beds_only")), true, "AudioStage is_ambient_beds_only() returns true")
	_assert_true(int(audit.get("player_count", 0)) >= 4, "AudioStage rig constructs all audio players")
	_assert_eq(int(audit.get("hero_lines_indexed", -1)), 0, "AudioStage does NOT index F5-TTS hero lines")
	_assert_eq(int(audit.get("beds_total_indexed", 0)), 35, "AudioStage keeps all 35 ambient voice beds indexed")
	_assert_eq(int(audit.get("ambient_assets_indexed", 0)), 3, "AudioStage keeps all 3 ambient loops indexed")

	# Verify dynamic beds/ playback trigger works on Voice_Diegetic
	var bed_cue_id: StringName = stage_node.call("trigger_diegetic_bed_now", &"balcony") as StringName
	_assert_true(bed_cue_id != &"", "AudioStage ambient bed triggers cleanly in ambient_beds_only mode")

	# Verify config files enforce zero-mic and zero F5-TTS active bindings
	var proj_cfg: String = FileAccess.get_file_as_string("res://project.godot")
	_assert_true(proj_cfg.contains("driver/enable_input=false"), "project.godot sets driver/enable_input=false")
	_assert_true(not proj_cfg.contains("driver/enable_input=true"), "project.godot has no driver/enable_input=true")
	var export_cfg: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	_assert_true(not export_cfg.contains("record_audio=true"), "export_presets.cfg has ZERO record_audio=true")
	var bindings_txt: String = FileAccess.get_file_as_string("res://data/audio/story_voice_bindings.json")
	_assert_true(not bindings_txt.contains("voices/lines/"), "story_voice_bindings.json has ZERO voices/lines/ refs")
	var sensor_src: String = FileAccess.get_file_as_string("res://scripts/audio/mic_presence_sensor.gd")
	_assert_true(not sensor_src.contains("AudioStreamMicrophone"), "mic_presence_sensor.gd never references AudioStreamMicrophone")

	# Zero-mic parity through AudioStage facade (even when caller tries to unforce)
	stage_node.connect("mic_presence_completed", _on_stage_mic_completed)
	stage_node.call("apply_settings", {"mic_enabled": true, "mic_forced_unavailable": false})
	stage_node.call("set_force_mic_unavailable", false)
	var act: TactilePropAction = TactilePropAction.new()
	act.action_id = &"act1_cool_hot_soup_or_exhale"
	act.mic_optional = true
	act.mic_energy_threshold_db = -34.0
	act.mic_sustain_sec = 0.8
	act.hold_fallback_sec = 1.2
	stage_node.call("configure_mic", act)
	stage_node.call("submit_mic_hold_fallback", 0.6, true)
	stage_node.call("submit_mic_hold_fallback", 0.6, true)
	_assert_eq(
		_stage_mic_completed_source,
		MicPresenceSensor.SOURCE_HOLD,
		"AudioStage completes mic interaction via zero-mic hold fallback"
	)

	# Verify main-line & F5-TTS voice cues stay silent under ambient_beds_only
	_stage_voice_started_count = 0
	stage_node.connect("voice_started", _on_stage_voice_started)
	var main_cue: VoiceCue = VoiceCue.new()
	main_cue.cue_id = &"VO_P0_CLERK_HEAT"
	main_cue.bus_name = AudioBusNames.VOICE_CLOSE
	_assert_eq(String(stage_node.call("resolve_voice_ogg", &"P0_2_03", &"VO_P0_CLERK_HEAT")), "", "resolve_voice_ogg silences F5-TTS cue")
	stage_node.call("play_voice", main_cue, NarrativeTypes.DialectAffinity.MANDARIN, 104729)
	stage_node.call("play_voice_by_id", &"VO_P0_CLERK_HEAT", NarrativeTypes.DialectAffinity.MANDARIN, 104729)
	_assert_eq(bool(stage_node.call("play_voice_for_beat", &"P0_2_03", NarrativeTypes.DialectAffinity.MANDARIN, 104729)), false, "play_voice_for_beat silences F5-TTS beat")
	_assert_eq(_stage_voice_started_count, 0, "ZERO voice_started signals emitted for F5-TTS / main-line cues")

	# Verify family_boundary_locked refuses BOTH home_voice_f and home_voice_m silently
	# with ZERO fallback character playback.
	stage_node.call("set_family_boundary_locked", true)
	_assert_eq(bool(stage_node.call("is_family_boundary_locked")), true, "AudioStage family_boundary_locked set")

	_assert_eq(
		String(stage_node.call("resolve_voice_ogg", &"", &"home_voice_f")),
		"",
		"resolve_voice_ogg returns empty string for home_voice_f under lock"
	)
	_assert_eq(
		String(stage_node.call("resolve_voice_ogg", &"", &"home_voice_m")),
		"",
		"resolve_voice_ogg returns empty string for home_voice_m under lock"
	)
	_assert_eq(
		String(stage_node.call("resolve_voice_ogg", &"P0_3_04", &"VO_P0_VOICE_HOME")),
		"",
		"resolve_voice_ogg returns empty string for VO_P0_VOICE_HOME under lock"
	)

	var home_cue_f: VoiceCue = VoiceCue.new()
	home_cue_f.character_voice_key = &"home_voice_f"
	home_cue_f.bus_name = AudioBusNames.VOICE_CLOSE
	var resolved_f: Dictionary = stage_node.call("_resolve_voice_cue", home_cue_f, NarrativeTypes.DialectAffinity.MANDARIN, 104729) as Dictionary
	_assert_eq(bool(resolved_f.get("blocked", false)), true, "_resolve_voice_cue flags home_voice_f blocked under lock")
	_assert_eq(String(resolved_f.get("res_path", "non_empty")), "", "_resolve_voice_cue returns empty res_path for home_voice_f")
	_assert_eq(resolved_f.get("stream", "non_null"), null, "_resolve_voice_cue returns null stream for home_voice_f")
	stage_node.call("play_voice", home_cue_f, NarrativeTypes.DialectAffinity.MANDARIN, 104729)
	var vn_player: VoiceNotePlayer = stage_node.call("get_voice_note_player") as VoiceNotePlayer
	var vn_state_f: VoiceNoteViewState = stage_node.call("get_voice_state") as VoiceNoteViewState
	_assert_eq(vn_player.is_playing(), false, "AudioStage starts ZERO playback for home_voice_f under lock")
	_assert_eq(vn_state_f.transport, NarrativeTypes.VoiceTransport.IDLE, "home_voice_f leaves transport IDLE (zero fallback)")
	_assert_eq(vn_state_f.cue_id, &"", "home_voice_f leaves cue_id empty (no other character substituted)")

	var home_cue_m: VoiceCue = VoiceCue.new()
	home_cue_m.character_voice_key = &"home_voice_m"
	home_cue_m.bus_name = AudioBusNames.VOICE_CLOSE
	var resolved_m: Dictionary = stage_node.call("_resolve_voice_cue", home_cue_m, NarrativeTypes.DialectAffinity.MANDARIN, 104729) as Dictionary
	_assert_eq(bool(resolved_m.get("blocked", false)), true, "_resolve_voice_cue flags home_voice_m blocked under lock")
	_assert_eq(String(resolved_m.get("res_path", "non_empty")), "", "_resolve_voice_cue returns empty res_path for home_voice_m")
	_assert_eq(resolved_m.get("stream", "non_null"), null, "_resolve_voice_cue returns null stream for home_voice_m")
	stage_node.call("play_voice", home_cue_m, NarrativeTypes.DialectAffinity.MANDARIN, 104729)
	stage_node.call("play_voice_by_id", &"VO_P0_VOICE_HOME", NarrativeTypes.DialectAffinity.MANDARIN, 104729)
	var beat_home_played: bool = bool(stage_node.call("play_voice_for_beat", &"P0_3_04", NarrativeTypes.DialectAffinity.MANDARIN, 104729))
	var vn_state_m: VoiceNoteViewState = stage_node.call("get_voice_state") as VoiceNoteViewState
	_assert_eq(beat_home_played, false, "play_voice_for_beat refuses blocked home beat under lock")
	_assert_eq(vn_player.is_playing(), false, "AudioStage starts ZERO playback for home_voice_m / VO_P0_VOICE_HOME under lock")
	_assert_eq(vn_state_m.transport, NarrativeTypes.VoiceTransport.IDLE, "home_voice_m leaves transport IDLE (zero fallback)")
	_assert_eq(vn_state_m.cue_id, &"", "home_voice_m leaves cue_id empty (no other character substituted)")
	_assert_eq(_stage_voice_started_count, 0, "ZERO voice_started signals emitted for blocked family voices under lock")

	stage_node.call("prepare_shutdown")
	stage_node.queue_free()
	return true


func _make_pcm_frames(count: int, amplitude: float) -> PackedVector2Array:
	var frames: PackedVector2Array = PackedVector2Array()
	frames.resize(count)
	for i: int in range(count):
		var s: float = amplitude * sin(float(i) * 0.25)
		frames[i] = Vector2(s, s)
	return frames


func _on_vn_started(_cue_id: StringName, _duration_sec: float) -> void:
	_vn_started_count += 1


func _on_vn_paused(_cue_id: StringName, pos_sec: float) -> void:
	_vn_paused_count += 1
	_vn_last_paused_pos = pos_sec


func _on_vn_resumed(_cue_id: StringName, _pos_sec: float) -> void:
	_vn_resumed_count += 1


func _on_vn_finished(_cue_id: StringName) -> void:
	_vn_finished_count += 1


func _on_vn_state_changed(_state: VoiceNoteViewState) -> void:
	_vn_state_count += 1


func _on_mic_progress(progress: float) -> void:
	_mic_progress_events.append(progress)


func _on_mic_completed(source: StringName) -> void:
	_mic_completed_count += 1
	_mic_completed_source = source


func _on_stage_mic_completed(source: StringName) -> void:
	_stage_mic_completed_source = source


func _on_stage_voice_started(_cue_id: StringName, _duration_sec: float) -> void:
	_stage_voice_started_count += 1
