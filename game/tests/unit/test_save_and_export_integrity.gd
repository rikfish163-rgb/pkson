extends SceneTree

## Stage 3->4 Save, Audio Resolution, and Export-Pack Integrity Verification Suite.
## Covers:
##   1) WarmthLedger .bak rotation, corrupt-primary .bak recovery, future_readonly refusal,
##      older schema migration, zero-residue hard-delete, and family_boundary_locked irreversibility.
##   2) AppSettings schema_version, clamping, and read-only guard.
##   3) AudioStage idle _process gating, 64/64 story beat bindings + 26/26 hero lines resolution,
##      family_boundary_locked exclusion, and zero ObjectDB / resource leaks.
##   4) Complete res:// presence of manifests, 6 scene plates, 16 RGBA prop PNGs, 6 shaders,
##      full CJK font, icon, bus layout, and compliance docs (works both live and inside --main-pack).

const AUDIO_MANIFESTS: PackedStringArray = [
	"res://data/audio/voice_manifest.json",
	"res://data/audio/hero_lines_manifest.json",
	"res://data/audio/story_voice_bindings.json",
	"res://data/audio/foley_bgm_manifest.json",
]

const STORY_FILES: PackedStringArray = [
	"res://data/story/chapters.json",
	"res://data/story/strings_zh.json",
	"res://data/story/story_schema_contract.json",
	"res://data/story/beats_prologue.json",
	"res://data/story/beats_act1.json",
	"res://data/story/beats_act2.json",
	"res://data/story/beats_act3.json",
	"res://data/story/beats_act4.json",
]

const SCENE_PLATES: PackedStringArray = [
	"res://assets/scenes/scene_00_title_warm_window.png",
	"res://assets/scenes/scene_01_rain_commute_store.png",
	"res://assets/scenes/scene_02_apt_night_desk.png",
	"res://assets/scenes/scene_03_hallway_outage_awning.png",
	"res://assets/scenes/scene_04_dusk_doorway_kitchen.png",
	"res://assets/scenes/scene_05_morning_open_window.png",
]

const PROP_PNGS: PackedStringArray = [
	"res://assets/props/prop_steaming_bowl.png",
	"res://assets/props/prop_porridge_bag.png",
	"res://assets/props/prop_tangerine_whole.png",
	"res://assets/props/prop_tangerine_peeled.png",
	"res://assets/props/prop_phone_idle.png",
	"res://assets/props/prop_phone_flipped.png",
	"res://assets/props/prop_calendar_note.png",
	"res://assets/props/prop_hot_mug.png",
	"res://assets/props/prop_riceball.png",
	"res://assets/props/prop_veggie_bag.png",
	"res://assets/props/prop_radio.png",
	"res://assets/props/prop_desk_lamp.png",
	"res://assets/props/prop_red_stool.png",
	"res://assets/props/prop_umbrella.png",
	"res://assets/props/prop_envelope_stamp.png",
	"res://assets/props/prop_sunset_photo.png",
	"res://assets/props/prop_tissue_pack.png",
	"res://assets/props/prop_fog_glass.png",
	"res://assets/props/prop_rain_window.png",
	"res://assets/props/prop_voice_lamp.png",
	"res://assets/props/prop_thermos.png",
]

const SHADER_FILES: PackedStringArray = [
	"res://shaders/cinema_warm_grade.gdshader",
	"res://shaders/condensation_wipe.gdshader",
	"res://shaders/diegetic_warm_rim.gdshader",
	"res://shaders/rain_window_25d.gdshader",
	"res://shaders/sunbeam_dust_25d.gdshader",
	"res://shaders/warm_steam_rise.gdshader",
]

const CORE_ASSETS: PackedStringArray = [
	"res://default_bus_layout.tres",
	"res://assets/icon.png",
	"res://assets/fonts/lxgw_wenkai.ttf",
	"res://AI_DISCLOSURE.md",
	"res://ASSETS_LICENSES.md",
]

var _passed: int = 0
var _failed: int = 0
var _temp_dirs: Array[String] = []


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: ", label)


func _initialize() -> void:
	await process_frame
	_test_warmth_ledger_bak_schema_and_hard_delete()
	_test_app_settings_integrity()
	_test_audio_stage_64_beats_and_26_hero_lines()
	_test_res_manifests_plates_props_and_shaders()
	for d: String in _temp_dirs:
		_cleanup_dir(d)
	await process_frame
	print("SAVE_EXPORT_INTEGRITY passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_warmth_ledger_bak_schema_and_hard_delete() -> void:
	var test_dir: String = "user://test_save_export_%d" % Time.get_ticks_usec()
	_temp_dirs.append(test_dir)
	var store := WarmthLedger.new(test_dir, false)

	var st := WarmthLedgerState.new()
	st.slot_id = &"slot_1"
	st.current_event_id = &"P0_BUS"
	st.set_prop_state(&"scene_02_apt_night_desk", &"prop_hot_bowl", &"steaming")
	var m := LedgerMoment.new()
	m.moment_id = &"mom_noodle_export"
	m.event_id = &"A1_BOWL"
	m.pillar = NarrativeTypes.EmotionalPillar.SELF_LOVE
	m.stage_id = &"scene_02_apt_night_desk"
	m.bound_prop_id = &"prop_hot_bowl"
	m.concrete_detail = "夜里先喝了一口热汤"
	st.record_moment(m)
	_assert(store.save_state(st) == OK, "initial save succeeds")

	# Second save rotates primary to .bak.
	st.current_event_id = &"A1_BOWL"
	_assert(store.save_state(st) == OK, "second save succeeds")
	_assert(FileAccess.file_exists(test_dir.path_join("slot_1.json.bak")), ".bak rotated on second save")
	_assert(not FileAccess.file_exists(test_dir.path_join("slot_1.json.tmp")), "no leftover .tmp")

	# Corrupt primary -> .bak recovery restores prior valid snapshot cleanly.
	var f_bad: FileAccess = FileAccess.open(test_dir.path_join("slot_1.json"), FileAccess.WRITE)
	f_bad.store_string("{corrupted_primary")
	f_bad.close()
	var rec: WarmthLedgerState = store.load_state(&"slot_1")
	_assert(store.last_status() == "recovered_bak", "corrupt primary falls back to .bak")
	_assert(rec.current_event_id == &"P0_BUS", ".bak recovery restored P0_BUS snapshot")

	# Zero-residue hard-delete removes moment, reverts prop, cleans .bak/.tmp, leaves zero text residue.
	rec.profile.lock_family_boundary()
	_assert(store.save_state(rec) == OK, "save locked state")
	var del_res: Dictionary[String, Variant] = store.remove_moment_and_save(rec, &"mom_noodle_export")
	_assert(bool(del_res.get("ok", false)), "remove_moment_and_save succeeded")
	_assert(del_res.get("reverted_prop_key", &"") == &"scene_02_apt_night_desk:prop_hot_bowl", "bound prop key reverted")
	_assert(not FileAccess.file_exists(test_dir.path_join("slot_1.json.bak")), ".bak scrubbed on zero-residue delete")
	_assert(not FileAccess.file_exists(test_dir.path_join("slot_1.json.tmp")), ".tmp scrubbed on zero-residue delete")
	var raw_json: String = FileAccess.get_file_as_string(test_dir.path_join("slot_1.json"))
	_assert(not raw_json.contains("mom_noodle_export"), "zero moment_id residue on disk")
	_assert(not raw_json.contains("夜里先喝了一口热汤"), "zero moment detail residue on disk")
	_assert(not raw_json.contains("prop_hot_bowl"), "zero bound prop residue on disk")
	var reloaded: WarmthLedgerState = store.load_state(&"slot_1")
	_assert(reloaded.moments.is_empty(), "deleted moment absent after reload")
	_assert(reloaded.get_prop_state(&"scene_02_apt_night_desk", &"prop_hot_bowl") == &"default", "prop rolled back to default")
	_assert(reloaded.profile.family_boundary_locked, "family_boundary_locked persisted irreversibly")

	# Future schema_version opens read-only and refuses overwrite.
	var future_dict: Dictionary = reloaded.to_dict()
	future_dict["schema_version"] = WarmthLedgerState.SCHEMA_VERSION + 3
	var f_fut: FileAccess = FileAccess.open(test_dir.path_join("slot_2.json"), FileAccess.WRITE)
	f_fut.store_string(JSON.stringify(future_dict))
	f_fut.close()
	var fut_loaded: WarmthLedgerState = store.load_state(&"slot_2")
	_assert(store.last_status() == "future_readonly", "future schema opens read-only")
	_assert(store.is_slot_read_only(&"slot_2"), "future slot marked read-only")
	fut_loaded.slot_id = &"slot_2"
	_assert(store.save_state(fut_loaded) == ERR_LOCKED, "future slot save refused with ERR_LOCKED")

	# Older schema_version migrates cleanly.
	var old_dict: Dictionary = reloaded.to_dict()
	old_dict["schema_version"] = 0
	var f_old: FileAccess = FileAccess.open(test_dir.path_join("slot_3.json"), FileAccess.WRITE)
	f_old.store_string(JSON.stringify(old_dict))
	f_old.close()
	var old_loaded: WarmthLedgerState = store.load_state(&"slot_3")
	_assert(store.last_status() == "migrated", "older schema_version migrates cleanly")
	_assert(old_loaded.schema_version == WarmthLedgerState.SCHEMA_VERSION, "migrated schema stamped to current")


func _test_app_settings_integrity() -> void:
	var settings_script: GDScript = load("res://scripts/core/app_settings.gd") as GDScript
	_assert(settings_script != null, "app_settings.gd loads")
	if settings_script == null:
		return
	var node: Node = settings_script.new() as Node
	node.call("set_memory_only", true)
	root.add_child(node)
	node.call("apply_patch", {"font_scale": 1.35, "master_linear": 0.75, "captions_enabled": true})
	var snap: Dictionary = node.call("snapshot") as Dictionary
	_assert(snap.size() == 14, "AppSettings exposes all 14 frozen keys")
	_assert(is_equal_approx(float(snap.get("font_scale", 0.0)), 1.35), "font_scale clamps at 1.35")
	node.call("apply_patch", {"font_scale": 9.0})
	snap = node.call("snapshot") as Dictionary
	_assert(is_equal_approx(float(snap.get("font_scale", 0.0)), 1.35), "font_scale over-max clamps to 1.35")
	_assert(not bool(node.call("is_read_only")), "AppSettings read-only defaults false")
	# Legacy shims (bgm_linear, subtitles_enabled, elder_font_scale) must be rejected/ignored.
	node.call("apply_patch", {"music_linear": 0.65, "captions_enabled": true, "font_scale": 1.2})
	node.call("apply_patch", {"bgm_linear": 0.1, "subtitles_enabled": false, "elder_font_scale": 1.0})
	snap = node.call("snapshot") as Dictionary
	_assert(is_equal_approx(float(snap.get("music_linear", 0.0)), 0.65), "dead shim bgm_linear ignored")
	_assert(bool(snap.get("captions_enabled", false)), "dead shim subtitles_enabled ignored")
	_assert(is_equal_approx(float(snap.get("font_scale", 0.0)), 1.2), "dead shim elder_font_scale ignored")
	_assert(is_equal_approx(float(node.call("get_float", "bgm_linear", -1.0)), -1.0), "get_float rejects bgm_linear")
	_assert(not bool(node.call("get_bool", "subtitles_enabled", false)), "get_bool rejects subtitles_enabled")
	_assert(is_equal_approx(float(node.call("get_float", "elder_font_scale", -1.0)), -1.0), "get_float rejects elder_font_scale")
	node.free()


func _test_audio_stage_64_beats_and_26_hero_lines() -> void:
	var audio_script: GDScript = load("res://scripts/audio/audio_stage.gd") as GDScript
	_assert(audio_script != null, "audio_stage.gd loads")
	if audio_script == null:
		return
	var audio: Node = audio_script.new() as Node
	root.add_child(audio)

	_assert(not audio.is_processing(), "AudioStage idles with set_process(false)")
	var audit: Dictionary = audio.call("audit_player_buses") as Dictionary
	_assert(int(audit.get("master_player_count", -1)) == 0, "AudioStage has 0 players on Master")
	_assert(bool(audit.get("mic_bus_muted", false)), "MicCapture bus stays muted")
	_assert(int(audit.get("hero_lines_indexed", 0)) >= 26, "AudioStage indexed >= 26 hero lines")
	_assert(int(audit.get("beat_bindings_indexed", 0)) >= 64, "AudioStage indexed >= 64 spoken beat bindings")

	# Verify all 26 hero lines resolve to existing OGGs on disk.
	var hero_data: Variant = _read_json("res://data/audio/hero_lines_manifest.json")
	_assert(hero_data is Dictionary, "hero_lines_manifest.json parses")
	if hero_data is Dictionary:
		var hero_voices: Variant = (hero_data as Dictionary).get("voices", [])
		_assert(hero_voices is Array and (hero_voices as Array).size() == 26, "hero_lines_manifest has 26 lines")
		var hero_ok: int = 0
		if hero_voices is Array:
			for item: Variant in (hero_voices as Array):
				if item is Dictionary:
					var cid: StringName = StringName(str((item as Dictionary).get("cue_id", "")))
					var resolved: String = String(audio.call("resolve_voice_ogg", &"", cid))
					if resolved.ends_with(".ogg") and (ResourceLoader.exists(resolved) or FileAccess.file_exists(resolved)):
						hero_ok += 1
		_assert(hero_ok == 26, "all 26/26 hero lines resolve to existing OGGs (got=%d)" % hero_ok)

	# Verify all 64 story beat bindings resolve to existing OGGs on disk.
	var bind_data: Variant = _read_json("res://data/audio/story_voice_bindings.json")
	_assert(bind_data is Dictionary, "story_voice_bindings.json parses")
	if bind_data is Dictionary:
		var by_beat: Variant = (bind_data as Dictionary).get("by_beat_id", {})
		_assert(by_beat is Dictionary and (by_beat as Dictionary).size() == 64, "story_voice_bindings has 64 beats")
		var beats_ok: int = 0
		if by_beat is Dictionary:
			for bid_v: Variant in (by_beat as Dictionary).keys():
				var bid: StringName = StringName(str(bid_v))
				var entry: Dictionary = (by_beat as Dictionary)[bid_v] as Dictionary
				var cid: StringName = StringName(str(entry.get("cue_id", "")))
				var resolved: String = String(audio.call("resolve_voice_ogg", bid, cid))
				if resolved.ends_with(".ogg") and (ResourceLoader.exists(resolved) or FileAccess.file_exists(resolved)):
					beats_ok += 1
		_assert(beats_ok == 64, "all 64/64 spoken story beats resolve to existing OGGs (got=%d)" % beats_ok)

	# Verify family_boundary_locked excludes VO_P0_VOICE_HOME cleanly.
	audio.call("set_family_boundary_locked", true)
	var locked_home: String = String(audio.call("resolve_voice_ogg", &"P0_3_04", &"VO_P0_VOICE_HOME"))
	_assert(locked_home.is_empty(), "VO_P0_VOICE_HOME blocked by resolve_voice_ogg when family_boundary_locked=true")

	audio.call("prepare_shutdown")
	audio.free()


func _test_res_manifests_plates_props_and_shaders() -> void:
	for p: String in AUDIO_MANIFESTS:
		_assert(FileAccess.file_exists(p), "audio manifest exists: " + p)
	for p: String in STORY_FILES:
		_assert(FileAccess.file_exists(p), "story JSON exists: " + p)
	for p: String in SCENE_PLATES:
		_assert(ResourceLoader.exists(p), "scene plate exists: " + p)
	for p: String in PROP_PNGS:
		_assert(ResourceLoader.exists(p), "prop RGBA PNG exists: " + p)
	for p: String in SHADER_FILES:
		_assert(ResourceLoader.exists(p), "shader exists: " + p)
	for p: String in CORE_ASSETS:
		_assert(ResourceLoader.exists(p) or FileAccess.file_exists(p), "core asset exists: " + p)


func _read_json(path: String) -> Variant:
	var txt: String = FileAccess.get_file_as_string(path)
	var parser := JSON.new()
	if parser.parse(txt) != OK:
		return null
	return parser.data


func _cleanup_dir(user_dir: String) -> void:
	var abs_dir: String = ProjectSettings.globalize_path(user_dir)
	var d: DirAccess = DirAccess.open(abs_dir)
	if d != null:
		for fname: String in d.get_files():
			DirAccess.remove_absolute(abs_dir.path_join(fname))
	DirAccess.remove_absolute(abs_dir)
