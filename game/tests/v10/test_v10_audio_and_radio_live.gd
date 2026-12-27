# res://tests/v10/test_v10_audio_and_radio_live.gd
# Godot 4.8 headless SceneTree live verification suite for v10 Audio, Radio & WeChat:
#   - Canonical 9 AUD-4 audio buses & DSP chain invariants
#   - V10AudioBridge (manifests, AUD-4 bus routing, 0 Master players, MusicDuck ducking,
#     foley/ambience, irreversible family_boundary_locked silent refusal, Dummy-driver guard)
#   - LateNightRadioPanel (all 6 channels, all 96 segments, tuning, pause/resume, power/mute,
#     bridge playback parity, caption clamping, irreversible boundary lock)
#   - WeChatPhonePanel (all 20 threads, voice-note triggers + bridge ducking parity,
#     silent "先不回" equal-dignity parity, irreversible family_boundary_locked exclusion)
#   - Zero orphan nodes / ObjectDB / Resource leaks on synchronous teardown
#
# Run:
#   godot --headless --audio-driver Dummy --path /home/dianrobot/pkson/game \
#     --check-only --script res://tests/v10/test_v10_audio_and_radio_live.gd
#   godot --headless --audio-driver Dummy --path /home/dianrobot/pkson/game \
#     --script res://tests/v10/test_v10_audio_and_radio_live.gd
extends SceneTree

const EXPECTED_BUS_NAMES: Array[StringName] = [
	&"Master",
	&"Music",
	&"MusicDuck",
	&"Ambience",
	&"SFX",
	&"Voice_Close",
	&"Voice_Diegetic",
	&"UI",
	&"MicCapture",
]

const EXPECTED_RADIO_CHANNELS: Dictionary[String, float] = {
	"channel_03_youth_and_commute": 88.6,
	"channel_06_cantonese_morning_tea": 91.8,
	"channel_01_late_night_stories": 93.4,
	"channel_02_cantonese_old_street": 98.2,
	"channel_04_elders_morning_market": 103.8,
	"channel_05_rainy_highway_dispatch": 106.5,
}

const EXPECTED_RADIO_CHANNEL_COUNT: int = 6
const EXPECTED_SEGMENTS_PER_CHANNEL: int = 16
const EXPECTED_TOTAL_RADIO_SEGMENTS: int = 96
const MIN_WECHAT_THREAD_COUNT_UNLOCKED: int = 20

const LOCKED_FAMILY_THREAD_IDS: Array[StringName] = [
	&"wechat_mom_clumsy_care",
	&"wechat_family_group_care",
]

const FORBIDDEN_FAMILY_CONTACT_SUBSTRINGS: PackedStringArray = [
	"妈妈",
	"爸爸",
	"家里",
	"父母",
	"老妈",
	"老爸",
]

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []
var _case_results: Array[Dictionary] = []

var _baseline_root_children: int = 0
var _baseline_orphans: int = 0

# Signal trackers for V10AudioBridge
var _bridge_radio_started: int = 0
var _bridge_radio_stopped: int = 0
var _bridge_wechat_started: int = 0
var _bridge_wechat_paused: int = 0
var _bridge_wechat_finished: int = 0
var _bridge_micro_sfx_played: int = 0
var _bridge_boundary_refused: int = 0

# Signal trackers for LateNightRadioPanel
var _radio_station_changed_count: int = 0
var _radio_playback_emitted: int = 0
var _radio_last_ogg_path: String = ""
var _radio_last_caption: String = ""
var _radio_last_station_id: String = ""
var _radio_power_events: Array[bool] = []
var _radio_play_events: Array[bool] = []
var _radio_closed_count: int = 0

# Signal trackers for WeChatPhonePanel
var _wechat_opened_count: int = 0
var _wechat_closed_count: int = 0
var _wechat_thread_selected_count: int = 0
var _wechat_voice_clicked_count: int = 0
var _wechat_last_voice_ogg: String = ""
var _wechat_last_voice_transcript: String = ""
var _wechat_last_voice_duration: float = 0.0
var _wechat_silent_reply_count: int = 0
var _wechat_silent_put_down_count: int = 0


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	await process_frame
	_baseline_root_children = root.get_child_count()
	_baseline_orphans = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	var tests: Array[String] = [
		"test_canonical_9_aud4_buses",
		"test_v10_audio_bridge_live",
		"test_late_night_radio_6_channels_96_segments_live",
		"test_wechat_phone_20_threads_voice_silent_and_boundary_live",
		"test_zero_leaks_and_clean_audio_state",
	]

	for test_name: String in tests:
		var before_pass: int = _passed
		var before_fail: int = _failed
		var ok: Variant = await call(test_name)
		if ok != true:
			_record_fail("%s: did not return true (runtime error or abort)" % test_name)
		var case_pass: int = _passed - before_pass
		var case_fail: int = _failed - before_fail
		_case_results.append({
			"name": test_name,
			"passed": case_pass,
			"failed": case_fail,
			"status": "PASS" if (case_fail == 0 and case_pass > 0) else "FAIL",
		})

	await process_frame
	await process_frame

	var summary: Dictionary = {
		"suite": "test_v10_audio_and_radio_live",
		"audio_driver": AudioServer.get_driver_name(),
		"verdict": "PASS" if (_failed == 0 and _passed > 0) else "FAIL",
		"passed": _passed,
		"failed": _failed,
		"cases": _case_results,
		"failures": _failures,
	}
	print(JSON.stringify(summary, "  "))
	print("Results: %d passed, %d failed" % [_passed, _failed])
	quit(1 if (_failed > 0 or _passed == 0) else 0)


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


func _assert_approx(actual: float, expected: float, eps: float, label: String) -> void:
	if absf(actual - expected) <= eps:
		_passed += 1
	else:
		_record_fail("%s (got=%.4f expected=%.4f)" % [label, actual, expected])


func _record_fail(msg: String) -> void:
	_failed += 1
	_failures.append(msg)
	push_error("FAIL: " + msg)


# =============================================================================
# 1. Canonical 9 AUD-4 Buses & DSP Invariants
# =============================================================================

func test_canonical_9_aud4_buses() -> bool:
	_assert_eq(AudioServer.bus_count, 9, "aud4_bus_count_is_9")
	_assert_eq(AudioBusNames.ALL_BUSES.size(), 9, "audio_bus_names_const_count_is_9")

	for i: int in range(EXPECTED_BUS_NAMES.size()):
		var expected_name: StringName = EXPECTED_BUS_NAMES[i]
		var actual_name: StringName = StringName(AudioServer.get_bus_name(i))
		_assert_eq(actual_name, expected_name, "aud4_bus_%d_name" % i)
		_assert_true(AudioBusNames.is_known_bus(expected_name), "aud4_is_known_%s" % String(expected_name))

	# Verify bus send topology
	var music_duck_idx: int = AudioServer.get_bus_index(AudioBusNames.MUSIC_DUCK)
	_assert_eq(AudioServer.get_bus_send(music_duck_idx), AudioBusNames.MUSIC, "aud4_music_duck_sends_to_music")

	for bus_name: StringName in [
		AudioBusNames.MUSIC,
		AudioBusNames.AMBIENCE,
		AudioBusNames.SFX,
		AudioBusNames.VOICE_CLOSE,
		AudioBusNames.VOICE_DIEGETIC,
		AudioBusNames.UI,
		AudioBusNames.MIC_CAPTURE,
	]:
		var idx: int = AudioServer.get_bus_index(bus_name)
		_assert_true(idx > 0, "aud4_bus_index_valid_%s" % String(bus_name))
		_assert_eq(AudioServer.get_bus_send(idx), AudioBusNames.MASTER, "aud4_bus_sends_to_master_%s" % String(bus_name))

	# Verify DSP effects on Master, Music, Ambience, Voice_Close, Voice_Diegetic, MicCapture
	var master_idx: int = AudioServer.get_bus_index(AudioBusNames.MASTER)
	_assert_true(AudioServer.get_bus_effect_count(master_idx) >= 1, "aud4_master_has_limiter")
	if AudioServer.get_bus_effect_count(master_idx) >= 1:
		var master_fx: AudioEffect = AudioServer.get_bus_effect(master_idx, 0)
		_assert_true(master_fx is AudioEffectHardLimiter, "aud4_master_fx0_is_hard_limiter")

	var music_idx: int = AudioServer.get_bus_index(AudioBusNames.MUSIC)
	_assert_true(AudioServer.get_bus_effect_count(music_idx) >= 1, "aud4_music_has_compressor")
	if AudioServer.get_bus_effect_count(music_idx) >= 1:
		var music_fx: AudioEffect = AudioServer.get_bus_effect(music_idx, 0)
		_assert_true(music_fx is AudioEffectCompressor, "aud4_music_fx0_is_compressor")
		if music_fx is AudioEffectCompressor:
			_assert_eq((music_fx as AudioEffectCompressor).sidechain, AudioBusNames.VOICE_CLOSE, "aud4_music_sidechain_voice_close")

	var amb_idx: int = AudioServer.get_bus_index(AudioBusNames.AMBIENCE)
	_assert_true(AudioServer.get_bus_effect_count(amb_idx) >= 1, "aud4_ambience_has_compressor")
	if AudioServer.get_bus_effect_count(amb_idx) >= 1:
		var amb_fx: AudioEffect = AudioServer.get_bus_effect(amb_idx, 0)
		_assert_true(amb_fx is AudioEffectCompressor, "aud4_ambience_fx0_is_compressor")
		if amb_fx is AudioEffectCompressor:
			_assert_eq((amb_fx as AudioEffectCompressor).sidechain, AudioBusNames.VOICE_CLOSE, "aud4_ambience_sidechain_voice_close")

	var vc_idx: int = AudioServer.get_bus_index(AudioBusNames.VOICE_CLOSE)
	_assert_true(AudioServer.get_bus_effect_count(vc_idx) >= 1, "aud4_voice_close_has_hpf")
	if AudioServer.get_bus_effect_count(vc_idx) >= 1:
		_assert_true(AudioServer.get_bus_effect(vc_idx, 0) is AudioEffectHighPassFilter, "aud4_voice_close_fx0_is_hpf")

	var vd_idx: int = AudioServer.get_bus_index(AudioBusNames.VOICE_DIEGETIC)
	_assert_true(AudioServer.get_bus_effect_count(vd_idx) >= 2, "aud4_voice_diegetic_has_hpf_and_comp")
	if AudioServer.get_bus_effect_count(vd_idx) >= 2:
		_assert_true(AudioServer.get_bus_effect(vd_idx, 0) is AudioEffectHighPassFilter, "aud4_voice_diegetic_fx0_is_hpf")
		var vd_comp: AudioEffect = AudioServer.get_bus_effect(vd_idx, 1)
		_assert_true(vd_comp is AudioEffectCompressor, "aud4_voice_diegetic_fx1_is_compressor")
		if vd_comp is AudioEffectCompressor:
			_assert_eq((vd_comp as AudioEffectCompressor).sidechain, AudioBusNames.VOICE_CLOSE, "aud4_voice_diegetic_sidechain_voice_close")

	var mic_idx: int = AudioServer.get_bus_index(AudioBusNames.MIC_CAPTURE)
	_assert_true(AudioServer.is_bus_mute(mic_idx), "aud4_mic_capture_muted_by_default")
	_assert_true(AudioServer.get_bus_effect_count(mic_idx) >= 1, "aud4_mic_capture_has_capture_fx")
	if AudioServer.get_bus_effect_count(mic_idx) >= 1:
		_assert_true(AudioServer.get_bus_effect(mic_idx, 0) is AudioEffectCapture, "aud4_mic_capture_fx0_is_capture")

	# Voice bus helpers
	_assert_true(AudioBusNames.is_voice_bus(AudioBusNames.VOICE_CLOSE), "aud4_is_voice_bus_close")
	_assert_true(AudioBusNames.is_voice_bus(AudioBusNames.VOICE_DIEGETIC), "aud4_is_voice_bus_diegetic")
	_assert_true(not AudioBusNames.is_voice_bus(AudioBusNames.SFX), "aud4_sfx_not_voice_bus")
	_assert_eq(AudioBusNames.canonicalize_voice_bus(AudioBusNames.VOICE_CLOSE), AudioBusNames.VOICE_CLOSE, "aud4_canonicalize_voice_close")
	_assert_eq(AudioBusNames.canonicalize_voice_bus(AudioBusNames.MASTER), &"", "aud4_canonicalize_non_voice_empty")

	return true


# =============================================================================
# 2. V10AudioBridge Live Verification
# =============================================================================

func test_v10_audio_bridge_live() -> bool:
	var story: Node = root.get_node("StoryRuntime")
	var zhen: Dictionary = story.call("resolve_voice_binding", &"A3_VO_ZHEN_YUE", &"a3_2_04_zhen_yue_gloss_a")
	_assert_eq(zhen.get("res_path"), "res://assets/audio/voices/v10_lines/v10_a3_vo_zhen_yue.ogg", "Zhen's Cantonese story note uses the recorded v10 dialogue")
	var zhou: Dictionary = story.call("resolve_voice_binding", &"", &"A1_1_03_T3")
	_assert_eq(zhou.get("res_path"), "res://assets/audio/voices/v10_lines/v10_a1_zhou_window.ogg", "Zhou's story beat uses the replacement by beat ID")
	_bridge_radio_started = 0
	_bridge_radio_stopped = 0
	_bridge_wechat_started = 0
	_bridge_wechat_paused = 0
	_bridge_wechat_finished = 0
	_bridge_micro_sfx_played = 0
	_bridge_boundary_refused = 0

	var bridge: V10AudioBridge = V10AudioBridge.new()
	root.add_child(bridge)
	await process_frame

	bridge.radio_segment_started.connect(_on_bridge_radio_started)
	bridge.radio_stopped.connect(_on_bridge_radio_stopped)
	bridge.wechat_voice_started.connect(_on_bridge_wechat_started)
	bridge.wechat_voice_paused.connect(_on_bridge_wechat_paused)
	bridge.wechat_voice_finished.connect(_on_bridge_wechat_finished)
	bridge.micro_event_sfx_played.connect(_on_bridge_micro_sfx_played)
	bridge.boundary_audio_silently_refused.connect(_on_bridge_boundary_refused)

	# 2a. Player bus audit (0 Master players, 4 players on canonical AUD-4 buses, idle _process gated)
	var audit: Dictionary = bridge.audit_player_buses()
	_assert_eq(int(audit.get("player_count", -1)), 4, "bridge_has_4_players")
	_assert_eq(int(audit.get("master_player_count", -1)), 0, "bridge_zero_master_players")
	_assert_true(not bool(audit.get("idle_process_enabled", true)), "bridge_idle_process_disabled")
	_assert_true(not bool(audit.get("idle_physics_process_enabled", true)), "bridge_idle_physics_process_disabled")

	var bus_map: Dictionary = audit.get("player_buses", {}) as Dictionary
	_assert_eq(String(bus_map.get("V10WeChatVoicePlayer", "")), "Voice_Close", "bridge_wechat_player_bus")
	_assert_eq(String(bus_map.get("V10RadioDiegeticPlayer", "")), "Voice_Diegetic", "bridge_radio_player_bus")
	_assert_eq(String(bus_map.get("V10MicroEventSfxPlayer", "")), "SFX", "bridge_sfx_player_bus")
	_assert_eq(String(bus_map.get("V10SceneAmbiencePlayer", "")), "Ambience", "bridge_ambience_player_bus")

	# 2b. Manifest loading counts
	var counts: Dictionary = bridge.get_manifest_counts()
	var loaded_map: Dictionary = counts.get("loaded_manifests", {}) as Dictionary
	_assert_true(bool(loaded_map.get("v10_radio_voice_manifest", false)), "bridge_loaded_v10_radio_manifest")
	_assert_true(bool(loaded_map.get("v10_hero_lines_manifest", false)), "bridge_loaded_v10_hero_manifest")
	_assert_true(bool(loaded_map.get("v10_foley_manifest", false)), "bridge_loaded_v10_foley_manifest")
	_assert_true(bool(loaded_map.get("v9_voice_catalog", false)), "bridge_loaded_v9_voice_catalog")
	_assert_true(int(counts.get("v10_radio_entries", 0)) >= 167, "bridge_v10_radio_entries_ge_167")
	_assert_true(int(counts.get("v10_hero_entries", 0)) >= 36, "bridge_v10_hero_entries_ge_36")
	_assert_true(int(counts.get("foley_entries", 0)) >= 8, "bridge_foley_entries_ge_8")

	# 2c. Radio playback on Voice_Diegetic (never ducks MusicDuck)
	var duck_idx: int = AudioServer.get_bus_index(AudioBusNames.MUSIC_DUCK)
	AudioServer.set_bus_volume_db(duck_idx, 0.0)
	var radio_ok: bool = bridge.play_radio_segment(&"child_female_002", &"channel_01_late_night_stories")
	_assert_true(radio_ok, "bridge_play_radio_segment_ok")
	_assert_eq(_bridge_radio_started, 1, "bridge_radio_started_signal_count")
	_assert_approx(AudioServer.get_bus_volume_db(duck_idx), 0.0, 0.05, "bridge_radio_does_not_duck_music")
	bridge.stop_radio()
	_assert_eq(_bridge_radio_stopped, 1, "bridge_radio_stopped_signal_count")

	# 2d. WeChat voice playback on Voice_Close with MusicDuck duck/pause/resume/stop
	var wc_ok: bool = bridge.play_wechat_voice(&"v10_a1_zhou_window")
	_assert_true(wc_ok, "bridge_play_wechat_voice_ok")
	_assert_eq(_bridge_wechat_started, 1, "bridge_wechat_started_count_1")
	_assert_approx(AudioServer.get_bus_volume_db(duck_idx), V10AudioBridge.WECHAT_DUCK_DB, 0.05, "bridge_wechat_ducks_music")

	bridge.pause_wechat_voice()
	_assert_eq(_bridge_wechat_paused, 1, "bridge_wechat_paused_count_1")
	_assert_approx(AudioServer.get_bus_volume_db(duck_idx), 0.0, 0.05, "bridge_wechat_pause_releases_duck")

	bridge.resume_wechat_voice()
	_assert_eq(_bridge_wechat_started, 2, "bridge_wechat_resumed_emits_started")
	_assert_approx(AudioServer.get_bus_volume_db(duck_idx), V10AudioBridge.WECHAT_DUCK_DB, 0.05, "bridge_wechat_resume_re_ducks")

	bridge.stop_wechat_voice()
	_assert_eq(_bridge_wechat_finished, 1, "bridge_wechat_finished_count_1")
	_assert_approx(AudioServer.get_bus_volume_db(duck_idx), 0.0, 0.05, "bridge_wechat_stop_releases_duck")

	# 2e. Foley, AmbientMicroEvent SFX, and Scene Ambience
	var foley_ok: bool = bridge.play_v10_foley(&"v10_sfx_kettle_boil_pour", -2.0)
	_assert_true(foley_ok, "bridge_play_v10_foley_kettle_ok")

	var micro_ok: bool = bridge.trigger_ambient_micro_event({
		"event_id": "test_kettle_ev",
		"sfx_id": "v10_sfx_kettle_boil_pour",
		"family_boundary_safe": true,
	})
	_assert_true(micro_ok, "bridge_trigger_ambient_micro_event_ok")
	_assert_eq(_bridge_micro_sfx_played, 1, "bridge_micro_event_sfx_played_count")

	var amb_ok: bool = bridge.set_scene_ambience(&"scene_01")
	_assert_true(amb_ok, "bridge_set_scene_ambience_scene_01_ok")

	# 2f. Irreversible family_boundary_locked silent refusal
	_assert_true(not bridge.is_family_boundary_locked(), "bridge_boundary_initially_unlocked")
	bridge.set_family_boundary_locked(true)
	_assert_true(bridge.is_family_boundary_locked(), "bridge_boundary_locked_after_true")
	bridge.set_family_boundary_locked(false)
	_assert_true(bridge.is_family_boundary_locked(), "bridge_boundary_irreversible")

	var refuse_wc: bool = bridge.play_wechat_voice(&"wechat_mom_clumsy_care", {"family_boundary_safe": false})
	_assert_true(not refuse_wc, "bridge_refuses_unsafe_wechat_voice")

	var refuse_radio: bool = bridge.play_radio_segment(&"home_voice_f_001")
	_assert_true(not refuse_radio, "bridge_refuses_home_voice_radio")

	var refuse_micro: bool = bridge.trigger_ambient_micro_event({
		"event_id": "mom_call_micro",
		"sfx_id": "v10_sfx_kettle_boil_pour",
		"family_boundary_safe": false,
	})
	_assert_true(not refuse_micro, "bridge_refuses_unsafe_micro_event")
	_assert_eq(_bridge_boundary_refused, 3, "bridge_boundary_refused_signal_count_3")

	# Synchronous teardown
	bridge.prepare_shutdown()
	root.remove_child(bridge)
	bridge.free()
	return true


# =============================================================================
# 3. LateNightRadioPanel: All 6 Channels + 96 Segments + Tuning + Pause + Mute
# =============================================================================

func test_late_night_radio_6_channels_96_segments_live() -> bool:
	_radio_station_changed_count = 0
	_radio_playback_emitted = 0
	_radio_last_ogg_path = ""
	_radio_last_caption = ""
	_radio_last_station_id = ""
	_radio_power_events.clear()
	_radio_play_events.clear()
	_radio_closed_count = 0

	var bridge: V10AudioBridge = V10AudioBridge.new()
	var radio: LateNightRadioPanel = LateNightRadioPanel.new()
	root.add_child(bridge)
	root.add_child(radio)
	await process_frame

	radio.set_reduced_motion(true)
	radio.station_changed.connect(_on_radio_station_changed)
	radio.segment_playback_requested.connect(_on_radio_segment_playback_requested)
	radio.power_toggled.connect(_on_radio_power_toggled)
	radio.playback_toggled.connect(_on_radio_playback_toggled)
	radio.radio_closed.connect(_on_radio_closed)

	# 3a. Verify 6 channels & 96 total segments
	_assert_eq(radio.get_station_count(), EXPECTED_RADIO_CHANNEL_COUNT, "radio_has_6_channels")
	var summaries: Array[Dictionary] = radio.get_stations_summary()
	_assert_eq(summaries.size(), EXPECTED_RADIO_CHANNEL_COUNT, "radio_summary_has_6_channels")

	var total_segments: int = 0
	var seen_channel_ids: Dictionary[String, bool] = {}
	for st: Dictionary in summaries:
		var cid: String = String(st.get("channel_id", ""))
		var freq: float = float(st.get("frequency_mhz", 0.0))
		var seg_count: int = int(st.get("segment_count", 0))
		seen_channel_ids[cid] = true
		total_segments += seg_count
		_assert_true(EXPECTED_RADIO_CHANNELS.has(cid), "radio_known_channel_%s" % cid)
		if EXPECTED_RADIO_CHANNELS.has(cid):
			_assert_approx(freq, EXPECTED_RADIO_CHANNELS[cid], 0.05, "radio_freq_%s" % cid)
		_assert_eq(seg_count, EXPECTED_SEGMENTS_PER_CHANNEL, "radio_16_segments_%s" % cid)

	_assert_eq(seen_channel_ids.size(), EXPECTED_RADIO_CHANNEL_COUNT, "radio_6_unique_channels")
	_assert_eq(total_segments, EXPECTED_TOTAL_RADIO_SEGMENTS, "radio_total_96_segments")

	# 3b. Open radio and walk every single one of the 6 channels x 16 segments = 96 segments
	radio.open_radio()
	_assert_true(radio.is_radio_open(), "radio_is_open_after_open_radio")

	var walked_segments: int = 0
	var playable_via_bridge: int = 0
	var unique_segment_keys: Dictionary[String, bool] = {}
	var max_caption_ok: bool = true

	for ch_idx: int in range(EXPECTED_RADIO_CHANNEL_COUNT):
		radio.select_station_by_index(ch_idx, true)
		var cur_cid: String = radio.get_current_station_id()
		for seg_step: int in range(EXPECTED_SEGMENTS_PER_CHANNEL):
			if seg_step > 0:
				radio.next_segment()
			var seg: Dictionary = radio.get_current_segment()
			var seg_id: String = String(seg.get("segment_id", seg.get("voice_id", "")))
			var ogg_path: String = _radio_last_ogg_path
			var caption: String = _radio_last_caption
			if caption.length() > LateNightRadioPanel.MAX_CAPTION_CHARS:
				max_caption_ok = false
			unique_segment_keys["%s::%s::%d" % [cur_cid, seg_id, seg_step]] = true
			walked_segments += 1
			if ogg_path != "" and (ResourceLoader.exists(ogg_path) or FileAccess.file_exists(ogg_path)):
				if bridge.play_radio_segment({"segment_id": seg_id, "res_path": ogg_path}, StringName(cur_cid)):
					playable_via_bridge += 1

	_assert_eq(walked_segments, EXPECTED_TOTAL_RADIO_SEGMENTS, "radio_walked_all_96_segments")
	_assert_eq(unique_segment_keys.size(), EXPECTED_TOTAL_RADIO_SEGMENTS, "radio_96_unique_segment_steps")
	_assert_eq(playable_via_bridge, EXPECTED_TOTAL_RADIO_SEGMENTS, "radio_all_96_segments_playable_via_bridge")
	_assert_true(max_caption_ok, "radio_all_96_captions_within_22_chars")
	_assert_true(_radio_station_changed_count >= 5, "radio_station_changed_fired_across_channels")

	# 3c. Tuning by frequency, step_station, and previous_segment
	radio.tune_to_frequency(106.5, true)
	_assert_eq(radio.get_current_station_id(), "channel_05_rainy_highway_dispatch", "radio_tune_106_5_ch05")

	radio.tune_to_frequency(91.8, true)
	_assert_eq(radio.get_current_station_id(), "channel_06_cantonese_morning_tea", "radio_tune_91_8_ch06")

	var idx_before_step: int = radio.get_current_station_index()
	radio.step_station(1, true)
	_assert_eq(radio.get_current_station_index(), (idx_before_step + 1) % EXPECTED_RADIO_CHANNEL_COUNT, "radio_step_station_forward")

	var seg_before_prev: Dictionary = radio.get_current_segment()
	radio.previous_segment()
	var seg_after_prev: Dictionary = radio.get_current_segment()
	_assert_true(String(seg_before_prev.get("segment_id", "")) != String(seg_after_prev.get("segment_id", "")), "radio_previous_segment_moves_back")

	# 3d. Pause / Resume
	radio.set_playing(false)
	_assert_true(not radio.is_playing(), "radio_paused_state_false")
	radio.toggle_play()
	_assert_true(radio.is_playing(), "radio_toggle_play_resumes_true")

	# 3e. Mute / Power-off + Bus-level mute round-trip
	radio.set_powered(false)
	_assert_true(not radio.is_powered(), "radio_power_off_state")
	_assert_true(not radio.is_playing(), "radio_power_off_stops_playback")
	_assert_eq(radio.get_current_caption(), "收音机已关机", "radio_power_off_caption")

	radio.toggle_power()
	_assert_true(radio.is_powered(), "radio_toggle_power_restores_on")

	var vd_idx: int = AudioServer.get_bus_index(AudioBusNames.VOICE_DIEGETIC)
	AudioServer.set_bus_mute(vd_idx, true)
	_assert_true(AudioServer.is_bus_mute(vd_idx), "radio_voice_diegetic_bus_mute_on")
	AudioServer.set_bus_mute(vd_idx, false)
	_assert_true(not AudioServer.is_bus_mute(vd_idx), "radio_voice_diegetic_bus_mute_restored")

	# 3f. Irreversible boundary lock on radio panel
	radio.set_family_boundary_locked(true)
	_assert_true(radio.is_family_boundary_locked(), "radio_boundary_locked_true")
	radio.set_family_boundary_locked(false)
	_assert_true(radio.is_family_boundary_locked(), "radio_boundary_lock_irreversible")

	# 3g. Close radio cleanly (0 occlusion, idle _process off)
	radio.close_radio()
	_assert_true(not radio.is_radio_open(), "radio_closed_state")
	_assert_eq(_radio_closed_count, 1, "radio_closed_signal_emitted")
	_assert_approx(radio.get_panel_occlusion_ratio(), 0.0, 0.001, "radio_closed_zero_occlusion")
	_assert_true(not radio.is_processing(), "radio_closed_idle_process_off")

	# Synchronous teardown
	radio.prepare_shutdown()
	bridge.prepare_shutdown()
	root.remove_child(radio)
	root.remove_child(bridge)
	radio.free()
	bridge.free()
	return true


# =============================================================================
# 4. WeChatPhonePanel: 20 Threads + Voice Notes + Silent 先不回 + Boundary Lock
# =============================================================================

func test_wechat_phone_20_threads_voice_silent_and_boundary_live() -> bool:
	_wechat_opened_count = 0
	_wechat_closed_count = 0
	_wechat_thread_selected_count = 0
	_wechat_voice_clicked_count = 0
	_wechat_last_voice_ogg = ""
	_wechat_last_voice_transcript = ""
	_wechat_last_voice_duration = 0.0
	_wechat_silent_reply_count = 0
	_wechat_silent_put_down_count = 0

	var bridge: V10AudioBridge = V10AudioBridge.new()
	var phone: WeChatPhonePanel = WeChatPhonePanel.new()
	root.add_child(bridge)
	root.add_child(phone)
	await process_frame

	phone.set_reduced_motion(true)
	phone.phone_opened.connect(_on_wechat_opened)
	phone.phone_closed.connect(_on_wechat_closed)
	phone.thread_selected.connect(_on_wechat_thread_selected)
	phone.voice_note_clicked.connect(_on_wechat_voice_clicked)
	phone.reply_selected.connect(_on_wechat_reply_selected)
	phone.silent_put_down.connect(_on_wechat_silent_put_down)

	# 4a. Verify WeChatPhonePanel owns ZERO AudioStreamPlayers
	var phone_players: Array[AudioStreamPlayer] = []
	_collect_audio_players(phone, phone_players)
	_assert_eq(phone_players.size(), 0, "wechat_panel_owns_zero_audio_players")

	# 4b. Verify at least 20 threads loaded when unlocked (all 5 core packs + any extra safe packs)
	var unlocked_ids: Array[StringName] = phone.get_visible_thread_ids()
	_assert_true(unlocked_ids.size() >= MIN_WECHAT_THREAD_COUNT_UNLOCKED, "wechat_ge_20_threads_loaded_unlocked")
	for locked_tid: StringName in LOCKED_FAMILY_THREAD_IDS:
		_assert_true(unlocked_ids.has(locked_tid), "wechat_family_thread_present_before_lock_%s" % String(locked_tid))

	# 4c. Open phone and verify voice notes across multiple threads + bridge ducking parity
	phone.open_phone()
	_assert_true(phone.is_phone_open(), "wechat_phone_opened")
	_assert_eq(_wechat_opened_count, 1, "wechat_opened_signal_count")

	var duck_idx: int = AudioServer.get_bus_index(AudioBusNames.MUSIC_DUCK)
	var voice_triggered_threads: int = 0
	var voice_bridge_played: int = 0
	for tid: StringName in unlocked_ids:
		var sel_ok: bool = phone.select_thread(tid)
		if not sel_ok:
			continue
		if phone.trigger_voice_note():
			voice_triggered_threads += 1
			_assert_true(not _wechat_last_voice_transcript.is_empty(), "wechat_voice_has_caption_transcript_%s" % String(tid))
			_assert_true(_wechat_last_voice_duration > 0.0, "wechat_voice_has_positive_duration_%s" % String(tid))
			if _wechat_last_voice_ogg != "" and (ResourceLoader.exists(_wechat_last_voice_ogg) or FileAccess.file_exists(_wechat_last_voice_ogg)):
				var play_ok: bool = bridge.play_wechat_voice(
					{"turn_id": String(tid) + "_voice", "res_path": _wechat_last_voice_ogg},
					{"family_boundary_safe": true}
				)
				if play_ok:
					voice_bridge_played += 1
					_assert_approx(AudioServer.get_bus_volume_db(duck_idx), V10AudioBridge.WECHAT_DUCK_DB, 0.05, "wechat_voice_ducks_music_%s" % String(tid))
					bridge.stop_wechat_voice()
					_assert_approx(AudioServer.get_bus_volume_db(duck_idx), 0.0, 0.05, "wechat_voice_stop_unducks_%s" % String(tid))

	_assert_true(voice_triggered_threads >= 5, "wechat_multiple_threads_have_clickable_voice_notes")
	_assert_true(voice_bridge_played >= 1, "wechat_voice_note_played_via_v10_audio_bridge")
	_assert_eq(_wechat_voice_clicked_count, voice_triggered_threads, "wechat_voice_clicked_signal_matches_triggers")

	# 4d. Silent "先不回" equal-dignity parity
	var put_down_btn: Button = phone.get_put_down_button()
	_assert_true(put_down_btn != null, "wechat_put_down_button_exists")
	if put_down_btn != null:
		_assert_true(not put_down_btn.disabled, "wechat_put_down_button_enabled")
		_assert_true(put_down_btn.text.contains("先不回") or put_down_btn.text.contains("扣下手机"), "wechat_put_down_label_has_silent_dignity")

	# Select a thread with active choices and pick silent reply
	var silent_tested: bool = false
	for tid: StringName in unlocked_ids:
		phone.select_thread(tid)
		if phone.get_active_reply_labels().size() > 0:
			var s_ok: bool = phone.choose_silent_reply()
			_assert_true(s_ok, "wechat_choose_silent_reply_ok")
			silent_tested = true
			break
	_assert_true(silent_tested, "wechat_found_thread_for_silent_reply")
	_assert_true(_wechat_silent_reply_count >= 1 or _wechat_silent_put_down_count >= 1, "wechat_silent_reply_recorded")

	# Re-open if choose_silent_reply closed it, then explicitly test put_down_phone()
	if not phone.is_phone_open():
		phone.open_phone()
	var prev_put_down: int = _wechat_silent_put_down_count
	phone.put_down_phone()
	_assert_eq(_wechat_silent_put_down_count, prev_put_down + 1, "wechat_put_down_phone_emits_signal")
	_assert_true(not phone.is_phone_open(), "wechat_put_down_closes_phone")
	_assert_approx(phone.get_hud_occlusion_ratio(), 0.0, 0.001, "wechat_closed_zero_hud_occlusion")

	# 4e. Irreversible family_boundary_locked exclusion
	phone.open_phone()
	phone.set_family_boundary_locked(true)
	_assert_true(phone.is_family_boundary_locked(), "wechat_boundary_locked_true")
	phone.set_family_boundary_locked(false)
	_assert_true(phone.is_family_boundary_locked(), "wechat_boundary_lock_irreversible")

	var locked_ids: Array[StringName] = phone.get_visible_thread_ids()
	_assert_eq(locked_ids.size(), unlocked_ids.size() - LOCKED_FAMILY_THREAD_IDS.size(), "wechat_purges_exact_family_threads_after_lock")

	for locked_tid: StringName in LOCKED_FAMILY_THREAD_IDS:
		_assert_true(not locked_ids.has(locked_tid), "wechat_purged_family_thread_%s" % String(locked_tid))
		_assert_true(not phone.select_thread(locked_tid), "wechat_refuses_select_family_thread_%s" % String(locked_tid))

	var contact_names: PackedStringArray = phone.get_visible_contact_names()
	var leaked_family_name: String = ""
	for cname: String in contact_names:
		for forbidden: String in FORBIDDEN_FAMILY_CONTACT_SUBSTRINGS:
			if cname.contains(forbidden):
				leaked_family_name = cname
				break
	_assert_eq(leaked_family_name, "", "wechat_zero_forbidden_family_contact_names_when_locked")

	# Close and verify idle state
	phone.close_phone(&"test_done")
	_assert_true(not phone.is_phone_open(), "wechat_closed_after_close_phone")
	_assert_true(not phone.is_processing(), "wechat_closed_idle_process_off")

	# Synchronous teardown
	phone.prepare_shutdown()
	bridge.prepare_shutdown()
	root.remove_child(phone)
	root.remove_child(bridge)
	phone.free()
	bridge.free()
	return true


# =============================================================================
# 5. Zero Leaks & Clean Audio State
# =============================================================================

func test_zero_leaks_and_clean_audio_state() -> bool:
	await process_frame
	var current_root_children: int = root.get_child_count()
	var current_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	_assert_eq(current_root_children, _baseline_root_children, "root_child_count_matches_baseline")
	_assert_eq(current_orphans, _baseline_orphans, "zero_orphan_nodes_leaked")

	var duck_idx: int = AudioServer.get_bus_index(AudioBusNames.MUSIC_DUCK)
	_assert_approx(AudioServer.get_bus_volume_db(duck_idx), 0.0, 0.05, "music_duck_restored_to_0db")

	var vd_idx: int = AudioServer.get_bus_index(AudioBusNames.VOICE_DIEGETIC)
	_assert_true(not AudioServer.is_bus_mute(vd_idx), "voice_diegetic_unmuted_at_exit")
	return true


# =============================================================================
# Signal Callbacks & Helpers
# =============================================================================

func _on_bridge_radio_started(_seg_id: StringName, _res_path: String, _ch_id: StringName) -> void:
	_bridge_radio_started += 1


func _on_bridge_radio_stopped() -> void:
	_bridge_radio_stopped += 1


func _on_bridge_wechat_started(_turn_id: StringName, _res_path: String) -> void:
	_bridge_wechat_started += 1


func _on_bridge_wechat_paused(_turn_id: StringName, _pos_sec: float) -> void:
	_bridge_wechat_paused += 1


func _on_bridge_wechat_finished(_turn_id: StringName) -> void:
	_bridge_wechat_finished += 1


func _on_bridge_micro_sfx_played(_event_id: StringName, _sfx_id: StringName) -> void:
	_bridge_micro_sfx_played += 1


func _on_bridge_boundary_refused(_source_kind: StringName, _item_id: StringName) -> void:
	_bridge_boundary_refused += 1


func _on_radio_station_changed(_station_id: String, _freq: float, _name: String) -> void:
	_radio_station_changed_count += 1


func _on_radio_segment_playback_requested(ogg_path: String, caption: String, station_id: String) -> void:
	_radio_playback_emitted += 1
	_radio_last_ogg_path = ogg_path
	_radio_last_caption = caption
	_radio_last_station_id = station_id


func _on_radio_power_toggled(powered_on: bool) -> void:
	_radio_power_events.append(powered_on)


func _on_radio_playback_toggled(playing: bool) -> void:
	_radio_play_events.append(playing)


func _on_radio_closed() -> void:
	_radio_closed_count += 1


func _on_wechat_opened() -> void:
	_wechat_opened_count += 1


func _on_wechat_closed(_reason: StringName) -> void:
	_wechat_closed_count += 1


func _on_wechat_thread_selected(_tid: StringName, _contact_name: String) -> void:
	_wechat_thread_selected_count += 1


func _on_wechat_voice_clicked(ogg_path: String, transcript: String, duration: float) -> void:
	_wechat_voice_clicked_count += 1
	_wechat_last_voice_ogg = ogg_path
	_wechat_last_voice_transcript = transcript
	_wechat_last_voice_duration = duration


func _on_wechat_reply_selected(_tid: StringName, _choice_id: StringName, is_silent: bool, _meta: Dictionary) -> void:
	if is_silent:
		_wechat_silent_reply_count += 1


func _on_wechat_silent_put_down(_tid: StringName) -> void:
	_wechat_silent_put_down_count += 1


func _collect_audio_players(node: Node, out: Array[AudioStreamPlayer]) -> void:
	if node is AudioStreamPlayer:
		out.append(node as AudioStreamPlayer)
	for child: Node in node.get_children():
		_collect_audio_players(child, out)
