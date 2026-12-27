# res://tests/v10/test_v10_zero_wordcard_regression.gd
# Strictly typed Godot 4.8 SceneTree regression guard:
#   1) Recursively scans res://scripts/, res://scenes/, and res://data/ to enforce
#      ZERO FusionWordCard, FusionActDirector, WordBoard, 字不听话, or
#      ambient_beds_only regressions in file contents and filenames
#      (allowing only the explicit blacklist declaration inside
#      res://data/story/story_schema_contract.json).
#   2) Verifies the canonical 9 AUD-4 audio buses on AudioServer and
#      res://default_bus_layout.tres, routing, effects, absence of legacy buses,
#      and zero muted-voice regressions on Voice_Close / Voice_Diegetic.
#   3) Verifies 0 ObjectDB/orphan leaks on clean SceneTree exit.
#
# Run:
#   godot --headless --path /home/dianrobot/pkson/game --check-only --script res://tests/v10/test_v10_zero_wordcard_regression.gd
#   godot --headless --audio-driver Dummy --path /home/dianrobot/pkson/game --script res://tests/v10/test_v10_zero_wordcard_regression.gd
extends SceneTree

const SCAN_ROOTS: Array[String] = [
	"res://scripts",
	"res://scenes",
	"res://data",
]

const TEXT_EXTENSIONS: Array[String] = [
	"gd",
	"tscn",
	"tres",
	"json",
	"cfg",
	"gdshader",
	"txt",
	"md",
]

const FORBIDDEN_TOKENS: Array[String] = [
	"FusionWordCard",
	"FusionActDirector",
	"WordBoard",
	"字不听话",
	"ambient_beds_only",
]

const FORBIDDEN_FILENAME_TOKENS: Array[String] = [
	"fusionwordcard",
	"fusion_word_card",
	"fusionactdirector",
	"fusion_act_director",
	"wordboard",
	"word_board",
	"字不听话",
	"ambient_beds_only",
]

const SCHEMA_CONTRACT_PATH: String = "res://data/story/story_schema_contract.json"
const BUS_LAYOUT_PATH: String = "res://default_bus_layout.tres"

const EXPECTED_BUS_ORDER: Array[StringName] = [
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

const FORBIDDEN_LEGACY_BUSES: Array[StringName] = [
	&"BGM",
	&"Foley",
	&"Voice",
	&"VoiceClose",
	&"VoiceRoom",
	&"VoiceStreet",
]

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []
var _scanned_files: int = 0
var _scanned_by_root: Dictionary[String, int] = {}


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	_test_scan_roots_zero_wordcard_regressions()
	_test_canonical_nine_aud4_buses()
	_test_default_bus_layout_resource()
	_test_no_muted_voice_or_ambient_only_runtime_state()

	await process_frame
	var orphan_count: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_assert_eq(orphan_count, 0, "zero orphan nodes at suite exit")

	var verdict: String = "PASS" if (_failed == 0 and _passed > 0) else "FAIL"
	var summary: Dictionary[String, Variant] = {
		"suite": "test_v10_zero_wordcard_regression",
		"verdict": verdict,
		"passed": _passed,
		"failed": _failed,
		"scanned_files": _scanned_files,
		"scanned_by_root": _scanned_by_root,
		"failures": _failures,
	}
	print(JSON.stringify(summary))
	print("V10_ZERO_WORDCARD_REGRESSION passed=%d failed=%d scanned_files=%d" % [_passed, _failed, _scanned_files])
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


func _record_fail(message: String) -> void:
	_failed += 1
	_failures.append(message)
	printerr("FAIL: ", message)


func _test_scan_roots_zero_wordcard_regressions() -> void:
	var lowered_tokens: Array[String] = []
	for token: String in FORBIDDEN_TOKENS:
		lowered_tokens.append(token.to_lower())

	var filename_hits: Array[String] = []
	var content_hits: Array[String] = []

	for root_path: String in SCAN_ROOTS:
		_assert_true(DirAccess.dir_exists_absolute(root_path), "scan root exists: %s" % root_path)
		var files: Array[String] = []
		_collect_files_recursive(root_path, files)
		_scanned_by_root[root_path] = files.size()
		_assert_true(files.size() > 0, "scan root non-empty: %s (count=%d)" % [root_path, files.size()])

		for file_path: String in files:
			_scanned_files += 1
			var lower_name: String = file_path.get_file().to_lower()
			for bad_name_tok: String in FORBIDDEN_FILENAME_TOKENS:
				if lower_name.contains(bad_name_tok):
					filename_hits.append("%s [filename token=%s]" % [file_path, bad_name_tok])

			var ext: String = file_path.get_extension().to_lower()
			if not TEXT_EXTENSIONS.has(ext):
				continue

			var raw_text: String = FileAccess.get_file_as_string(file_path)
			if file_path == SCHEMA_CONTRACT_PATH:
				_verify_schema_contract_exception(file_path, raw_text, lowered_tokens, content_hits)
				continue

			var lower_text: String = raw_text.to_lower()
			for idx: int in range(FORBIDDEN_TOKENS.size()):
				var orig_tok: String = FORBIDDEN_TOKENS[idx]
				var lower_tok: String = lowered_tokens[idx]
				if lower_text.contains(lower_tok):
					var line_no: int = _find_first_line(raw_text, lower_tok)
					content_hits.append("%s:%d [token=%s]" % [file_path, line_no, orig_tok])

	_assert_true(
		filename_hits.is_empty(),
		"zero forbidden legacy filenames across scripts/scenes/data (hits=%s)" % str(filename_hits)
	)
	_assert_true(
		content_hits.is_empty(),
		"zero FusionWordCard/FusionActDirector/WordBoard/字不听话/ambient_beds_only content regressions (hits=%s)" % str(content_hits)
	)


func _verify_schema_contract_exception(
	file_path: String,
	raw_text: String,
	lowered_tokens: Array[String],
	content_hits: Array[String]
) -> void:
	var parser := JSON.new()
	var rc: int = parser.parse(raw_text)
	_assert_eq(rc, OK, "story_schema_contract.json parses as valid JSON")
	if rc != OK or not (parser.data is Dictionary):
		content_hits.append("%s:1 [unparseable schema contract]" % file_path)
		return

	var root_dict: Dictionary = (parser.data as Dictionary).duplicate(true)
	var blacklist_found: bool = false
	for key_var: Variant in root_dict.keys():
		var val: Variant = root_dict[key_var]
		if val is Dictionary:
			var sub_dict: Dictionary = val as Dictionary
			if sub_dict.has("anti_cringe_and_clean_slate_blacklist"):
				var bl_var: Variant = sub_dict["anti_cringe_and_clean_slate_blacklist"]
				if bl_var is Array and not (bl_var as Array).is_empty():
					blacklist_found = true
				sub_dict.erase("anti_cringe_and_clean_slate_blacklist")
	if root_dict.has("anti_cringe_and_clean_slate_blacklist"):
		var top_bl_var: Variant = root_dict["anti_cringe_and_clean_slate_blacklist"]
		if top_bl_var is Array and not (top_bl_var as Array).is_empty():
			blacklist_found = true
		root_dict.erase("anti_cringe_and_clean_slate_blacklist")

	_assert_true(blacklist_found, "story_schema_contract.json defines non-empty anti_cringe_and_clean_slate_blacklist")

	var scrubbed_text: String = JSON.stringify(root_dict).to_lower()
	for idx: int in range(FORBIDDEN_TOKENS.size()):
		var orig_tok: String = FORBIDDEN_TOKENS[idx]
		var lower_tok: String = lowered_tokens[idx]
		if scrubbed_text.contains(lower_tok):
			content_hits.append("%s [outside blacklist token=%s]" % [file_path, orig_tok])


func _collect_files_recursive(dir_path: String, out_files: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		_record_fail("unable to open directory: %s" % dir_path)
		return
	var err: Error = dir.list_dir_begin()
	if err != OK:
		_record_fail("list_dir_begin failed for %s (err=%d)" % [dir_path, int(err)])
		return
	while true:
		var entry: String = dir.get_next()
		if entry.is_empty():
			break
		if entry == "." or entry == ".." or entry.begins_with("."):
			continue
		var full_path: String = dir_path.path_join(entry)
		if dir.current_is_dir():
			_collect_files_recursive(full_path, out_files)
		else:
			out_files.append(full_path)
	dir.list_dir_end()


func _find_first_line(raw_text: String, lower_needle: String) -> int:
	var lines: PackedStringArray = raw_text.split("\n")
	for i: int in range(lines.size()):
		if lines[i].to_lower().contains(lower_needle):
			return i + 1
	return 1


func _test_canonical_nine_aud4_buses() -> void:
	_assert_eq(AudioBusNames.ALL_BUSES.size(), 9, "AudioBusNames.ALL_BUSES has exact 9 entries")
	_assert_eq(AudioServer.bus_count, 9, "AudioServer.bus_count == 9 (canonical AUD-4 layout)")

	for idx: int in range(EXPECTED_BUS_ORDER.size()):
		var expected_name: StringName = EXPECTED_BUS_ORDER[idx]
		_assert_eq(
			AudioBusNames.ALL_BUSES[idx],
			expected_name,
			"AudioBusNames.ALL_BUSES[%d] == %s" % [idx, String(expected_name)]
		)
		var live_idx: int = AudioServer.get_bus_index(expected_name)
		_assert_eq(live_idx, idx, "AudioServer bus %s at canonical index %d" % [String(expected_name), idx])
		if live_idx >= 0:
			_assert_eq(
				StringName(AudioServer.get_bus_name(live_idx)),
				expected_name,
				"AudioServer.get_bus_name(%d) matches %s" % [live_idx, String(expected_name)]
			)
			_assert_true(AudioBusNames.is_known_bus(expected_name), "AudioBusNames.is_known_bus(%s)" % String(expected_name))
			_assert_true(not AudioServer.is_bus_solo(live_idx), "bus %s is not soloed" % String(expected_name))
			_assert_true(not AudioServer.is_bus_bypassing_effects(live_idx), "bus %s is not bypassing FX" % String(expected_name))

	# Verify forbidden legacy bus names are completely absent.
	for legacy_bus: StringName in FORBIDDEN_LEGACY_BUSES:
		_assert_eq(
			AudioServer.get_bus_index(legacy_bus),
			-1,
			"forbidden legacy audio bus absent: %s" % String(legacy_bus)
		)
		_assert_true(
			not AudioBusNames.is_known_bus(legacy_bus),
			"AudioBusNames rejects legacy bus: %s" % String(legacy_bus)
		)

	# Verify exact AUD-4 send routing.
	_assert_eq(AudioServer.get_bus_send(1), AudioBusNames.MASTER, "Music sends to Master")
	_assert_eq(AudioServer.get_bus_send(2), AudioBusNames.MUSIC, "MusicDuck sends to Music")
	_assert_eq(AudioServer.get_bus_send(3), AudioBusNames.MASTER, "Ambience sends to Master")
	_assert_eq(AudioServer.get_bus_send(4), AudioBusNames.MASTER, "SFX sends to Master")
	_assert_eq(AudioServer.get_bus_send(5), AudioBusNames.MASTER, "Voice_Close sends to Master")
	_assert_eq(AudioServer.get_bus_send(6), AudioBusNames.MASTER, "Voice_Diegetic sends to Master")
	_assert_eq(AudioServer.get_bus_send(7), AudioBusNames.MASTER, "UI sends to Master")
	_assert_eq(AudioServer.get_bus_send(8), AudioBusNames.MASTER, "MicCapture sends to Master")

	# Zero muted-voice regressions: Master, Music, MusicDuck, Ambience, SFX, Voice_Close, Voice_Diegetic, UI unmuted; MicCapture muted.
	for unmuted_idx: int in range(0, 8):
		var bus_name: String = AudioServer.get_bus_name(unmuted_idx)
		_assert_true(
			not AudioServer.is_bus_mute(unmuted_idx),
			"bus %s is NOT muted (zero muted voice/audio regression)" % bus_name
		)
	_assert_true(AudioServer.is_bus_mute(8), "MicCapture bus is muted to prevent loopback feedback")

	# Verify critical AUD-4 DSP chain: Master HardLimiter, Music/Ambience/Voice_Diegetic sidechain compressors, Voice HPFs, MicCapture capture.
	_assert_true(AudioServer.get_bus_effect_count(0) >= 1, "Master has HardLimiter effect")
	if AudioServer.get_bus_effect_count(0) >= 1:
		var master_fx: AudioEffect = AudioServer.get_bus_effect(0, 0)
		_assert_true(master_fx is AudioEffectHardLimiter, "Master effect[0] is AudioEffectHardLimiter")
		_assert_true(AudioServer.is_bus_effect_enabled(0, 0), "Master HardLimiter enabled")

	_assert_true(AudioServer.get_bus_effect_count(1) >= 1, "Music has sidechain Compressor")
	if AudioServer.get_bus_effect_count(1) >= 1:
		var music_fx: AudioEffect = AudioServer.get_bus_effect(1, 0)
		_assert_true(music_fx is AudioEffectCompressor, "Music effect[0] is AudioEffectCompressor")
		if music_fx is AudioEffectCompressor:
			_assert_eq((music_fx as AudioEffectCompressor).sidechain, AudioBusNames.VOICE_CLOSE, "Music ducks to Voice_Close")

	_assert_true(AudioServer.get_bus_effect_count(3) >= 1, "Ambience has sidechain Compressor")
	if AudioServer.get_bus_effect_count(3) >= 1:
		var amb_fx: AudioEffect = AudioServer.get_bus_effect(3, 0)
		_assert_true(amb_fx is AudioEffectCompressor, "Ambience effect[0] is AudioEffectCompressor")
		if amb_fx is AudioEffectCompressor:
			_assert_eq((amb_fx as AudioEffectCompressor).sidechain, AudioBusNames.VOICE_CLOSE, "Ambience ducks to Voice_Close")

	_assert_true(AudioServer.get_bus_effect_count(5) >= 1, "Voice_Close has HighPassFilter")
	if AudioServer.get_bus_effect_count(5) >= 1:
		var vc_fx: AudioEffect = AudioServer.get_bus_effect(5, 0)
		_assert_true(vc_fx is AudioEffectHighPassFilter, "Voice_Close effect[0] is AudioEffectHighPassFilter")

	_assert_true(AudioServer.get_bus_effect_count(6) >= 2, "Voice_Diegetic has HPF + sidechain Compressor")
	if AudioServer.get_bus_effect_count(6) >= 2:
		var vd_hpf: AudioEffect = AudioServer.get_bus_effect(6, 0)
		var vd_comp: AudioEffect = AudioServer.get_bus_effect(6, 1)
		_assert_true(vd_hpf is AudioEffectHighPassFilter, "Voice_Diegetic effect[0] is AudioEffectHighPassFilter")
		_assert_true(vd_comp is AudioEffectCompressor, "Voice_Diegetic effect[1] is AudioEffectCompressor")
		if vd_comp is AudioEffectCompressor:
			_assert_eq((vd_comp as AudioEffectCompressor).sidechain, AudioBusNames.VOICE_CLOSE, "Voice_Diegetic ducks to Voice_Close")

	_assert_true(AudioServer.get_bus_effect_count(8) >= 1, "MicCapture has AudioEffectCapture")
	if AudioServer.get_bus_effect_count(8) >= 1:
		var mic_fx: AudioEffect = AudioServer.get_bus_effect(8, 0)
		_assert_true(mic_fx is AudioEffectCapture, "MicCapture effect[0] is AudioEffectCapture")

	# Voice bus helpers contract.
	_assert_true(AudioBusNames.is_voice_bus(AudioBusNames.VOICE_CLOSE), "Voice_Close recognized as voice bus")
	_assert_true(AudioBusNames.is_voice_bus(AudioBusNames.VOICE_DIEGETIC), "Voice_Diegetic recognized as voice bus")
	_assert_true(not AudioBusNames.is_voice_bus(AudioBusNames.SFX), "SFX is not a voice bus")


func _test_default_bus_layout_resource() -> void:
	_assert_true(FileAccess.file_exists(BUS_LAYOUT_PATH), "default_bus_layout.tres exists")
	var layout_text: String = FileAccess.get_file_as_string(BUS_LAYOUT_PATH)
	for idx: int in range(EXPECTED_BUS_ORDER.size()):
		var expected_line: String = 'bus/%d/name = &"%s"' % [idx, String(EXPECTED_BUS_ORDER[idx])]
		_assert_true(
			layout_text.contains(expected_line),
			"default_bus_layout.tres declares %s" % expected_line
		)
	_assert_true(
		not layout_text.contains("bus/9/name"),
		"default_bus_layout.tres has no 10th bus (exact 9 AUD-4 buses)"
	)
	_assert_true(
		not layout_text.contains("ambient_beds_only"),
		"default_bus_layout.tres has zero ambient_beds_only references"
	)


func _test_no_muted_voice_or_ambient_only_runtime_state() -> void:
	var voice_close_idx: int = AudioServer.get_bus_index(AudioBusNames.VOICE_CLOSE)
	var voice_diegetic_idx: int = AudioServer.get_bus_index(AudioBusNames.VOICE_DIEGETIC)
	_assert_true(voice_close_idx == 5 and voice_diegetic_idx == 6, "voice buses resolved at indices 5 & 6")
	if voice_close_idx >= 0 and voice_diegetic_idx >= 0:
		var vc_db: float = AudioServer.get_bus_volume_db(voice_close_idx)
		var vd_db: float = AudioServer.get_bus_volume_db(voice_diegetic_idx)
		_assert_true(vc_db > -20.0, "Voice_Close volume_db is audible (got=%.2f)" % vc_db)
		_assert_true(vd_db > -20.0, "Voice_Diegetic volume_db is audible (got=%.2f)" % vd_db)
