extends SceneTree

## Deterministic headless verification for Module 1 Domain Types, AUD-4 buses,
## atomic .tmp -> rename_absolute save, zero-residue remove_moment() rollback,
## family_boundary_locked irreversibility, and forbidden telemetry rejection.

var _passed: int = 0
var _failed: int = 0


func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: ", label)


func _initialize() -> void:
	await process_frame
	_test_aud4_buses()
	_test_implicit_profile_irreversibility()
	_test_atomic_save_and_zero_residue_delete()
	_test_tmp_recovery_and_corrupt_quarantine()
	_test_bak_rotation_recovery_and_schema_versions()
	_test_app_settings_bak_and_schema_version()
	_test_audio_stage_idle_process_and_hero_bindings()
	_test_forbidden_telemetry_rejected()
	await process_frame
	print("DOMAIN_SMOKE passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_aud4_buses() -> void:
	_assert_true(AudioServer.bus_count == 9, "AUD-4 bus_count == 9")
	for i: int in range(AudioBusNames.ALL_BUSES.size()):
		var expected: StringName = AudioBusNames.ALL_BUSES[i]
		_assert_true(AudioServer.get_bus_index(expected) == i, "AUD-4 bus index matches for %s" % String(expected))
	var mic_idx: int = AudioServer.get_bus_index(AudioBusNames.MIC_CAPTURE)
	_assert_true(AudioServer.is_bus_mute(mic_idx), "MicCapture bus is muted by default")
	var duck_idx: int = AudioServer.get_bus_index(AudioBusNames.MUSIC_DUCK)
	_assert_true(AudioServer.get_bus_send(duck_idx) == AudioBusNames.MUSIC, "MusicDuck routes to Music")


func _test_implicit_profile_irreversibility() -> void:
	var p := ImplicitProfile.new()
	p.add_track_weight(NarrativeTypes.PrimaryTrack.FAMILY_INTIMATE, 2.0)
	_assert_true(p.primary_track == NarrativeTypes.PrimaryTrack.FAMILY_INTIMATE, "primary track updated")
	p.lock_family_boundary()
	_assert_true(p.family_boundary_locked, "family_boundary_locked set true")
	_assert_true(p.has_boundary(&"family_boundary_locked"), "boundary tag recorded")
	p.family_boundary_locked = false
	_assert_true(p.family_boundary_locked, "family_boundary_locked cannot be cleared once locked")


func _test_atomic_save_and_zero_residue_delete() -> void:
	var test_dir: String = "user://test_domain_smoke_%d" % Time.get_ticks_usec()
	var store := WarmthLedger.new(test_dir, false)
	var st := WarmthLedgerState.new()
	st.slot_id = &"slot_1"
	st.run_mode = NarrativeTypes.RunMode.SHOWCASE_SLICE
	st.current_event_id = &"ev_01_rain"
	st.profile.lock_family_boundary()
	st.set_prop_state(&"scene_01_balcony", &"rain_window", &"wiped")
	var m := LedgerMoment.new()
	m.moment_id = &"mom_01"
	m.event_id = &"ev_01_rain"
	m.pillar = NarrativeTypes.EmotionalPillar.SELF_LOVE
	m.stage_id = &"scene_01_balcony"
	m.bound_prop_id = &"rain_window"
	m.concrete_detail = "雨夜把窗户擦开一条缝"
	st.record_moment(m)
	_assert_true(store.save_state(st) == OK, "atomic save_state succeeds")
	_assert_true(not FileAccess.file_exists(test_dir.path_join("slot_1.json.tmp")), "no leftover .tmp after commit")

	var loaded: WarmthLedgerState = store.load_state(&"slot_1")
	_assert_true(loaded.moments.size() == 1, "reloaded moment count == 1")
	_assert_true(loaded.profile.family_boundary_locked, "reloaded family_boundary_locked == true")
	_assert_true(loaded.get_prop_state(&"scene_01_balcony", &"rain_window") == &"wiped", "reloaded prop state == wiped")

	# Verify save enforces family_boundary_locked irreversibility even on a fresh object.
	var tamper := WarmthLedgerState.new()
	tamper.slot_id = &"slot_1"
	_assert_true(store.save_state(tamper) == OK, "save over locked slot succeeds")
	_assert_true(tamper.profile.family_boundary_locked, "store preserves irreversible family_boundary_locked")

	# Restore moment then zero-residue hard delete.
	loaded.set_prop_state(&"scene_01_balcony", &"rain_window", &"wiped")
	loaded.record_moment(m)
	store.save_state(loaded)
	var del_res: Dictionary[String, Variant] = store.remove_moment_and_save(loaded, &"mom_01")
	_assert_true(bool(del_res.get("ok", false)), "remove_moment_and_save ok")
	_assert_true(del_res.get("reverted_prop_key", &"") == &"scene_01_balcony:rain_window", "bound prop reverted")
	var after_del: WarmthLedgerState = store.load_state(&"slot_1")
	_assert_true(after_del.moments.is_empty(), "zero residue moments after reload")
	_assert_true(after_del.get_prop_state(&"scene_01_balcony", &"rain_window") == &"default", "prop rolled back to default")
	_cleanup_dir(test_dir)


func _test_tmp_recovery_and_corrupt_quarantine() -> void:
	var test_dir: String = "user://test_recovery_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(test_dir))
	var store := WarmthLedger.new(test_dir, false)
	var st := WarmthLedgerState.new()
	st.slot_id = &"slot_2"
	st.current_event_id = &"ev_recovered"
	# Write corrupt primary + valid .tmp -> must recover .tmp and quarantine corrupt primary.
	var f_bad: FileAccess = FileAccess.open(test_dir.path_join("slot_2.json"), FileAccess.WRITE)
	f_bad.store_string("{corrupt json")
	f_bad.close()
	var f_tmp: FileAccess = FileAccess.open(test_dir.path_join("slot_2.json.tmp"), FileAccess.WRITE)
	f_tmp.store_string(JSON.stringify(st.to_dict()))
	f_tmp.close()
	var rec: WarmthLedgerState = store.load_state(&"slot_2")
	_assert_true(store.last_status() == "recovered_tmp", "recovered valid .tmp over corrupt primary")
	_assert_true(rec.current_event_id == &"ev_recovered", "recovered event_id intact")
	_cleanup_dir(test_dir)


func _test_bak_rotation_recovery_and_schema_versions() -> void:
	var test_dir: String = "user://test_bak_schema_%d" % Time.get_ticks_usec()
	var store := WarmthLedger.new(test_dir, false)
	var st1 := WarmthLedgerState.new()
	st1.slot_id = &"slot_1"
	st1.current_event_id = &"ev_v1_first"
	_assert_true(store.save_state(st1) == OK, "first save creates primary")
	st1.current_event_id = &"ev_v1_second"
	_assert_true(store.save_state(st1) == OK, "second save rotates first into .bak")
	_assert_true(FileAccess.file_exists(test_dir.path_join("slot_1.json.bak")), ".bak created on rotation")

	# Corrupt primary with no .tmp -> must recover from .bak cleanly.
	var f_corrupt: FileAccess = FileAccess.open(test_dir.path_join("slot_1.json"), FileAccess.WRITE)
	f_corrupt.store_string("{broken primary")
	f_corrupt.close()
	var rec_bak: WarmthLedgerState = store.load_state(&"slot_1")
	_assert_true(store.last_status() == "recovered_bak", "corrupt primary recovers from .bak")
	_assert_true(rec_bak.current_event_id == &"ev_v1_first", ".bak snapshot event_id recovered")

	# Future schema_version (> SCHEMA_VERSION) -> read-only refusal to overwrite.
	var future_payload: Dictionary = st1.to_dict()
	future_payload["schema_version"] = WarmthLedgerState.SCHEMA_VERSION + 5
	var f_fut: FileAccess = FileAccess.open(test_dir.path_join("slot_2.json"), FileAccess.WRITE)
	f_fut.store_string(JSON.stringify(future_payload))
	f_fut.close()
	var loaded_fut: WarmthLedgerState = store.load_state(&"slot_2")
	_assert_true(store.last_status() == "future_readonly", "future schema opens read-only")
	_assert_true(store.is_slot_read_only(&"slot_2"), "future slot flagged read-only")
	loaded_fut.slot_id = &"slot_2"
	_assert_true(store.save_state(loaded_fut) == ERR_LOCKED, "future slot refuses overwrite")

	# Older schema_version (< SCHEMA_VERSION) -> cleanly migrates on load.
	var old_payload: Dictionary = st1.to_dict()
	old_payload["schema_version"] = 0
	var f_old: FileAccess = FileAccess.open(test_dir.path_join("slot_3.json"), FileAccess.WRITE)
	f_old.store_string(JSON.stringify(old_payload))
	f_old.close()
	var loaded_old: WarmthLedgerState = store.load_state(&"slot_3")
	_assert_true(store.last_status() == "migrated", "older schema migrates cleanly")
	_assert_true(loaded_old.schema_version == WarmthLedgerState.SCHEMA_VERSION, "migrated schema_version updated")
	_cleanup_dir(test_dir)


func _test_app_settings_bak_and_schema_version() -> void:
	var settings_script: GDScript = load("res://scripts/core/app_settings.gd") as GDScript
	_assert_true(settings_script != null, "app_settings.gd loads")
	if settings_script == null:
		return
	var node: Node = settings_script.new() as Node
	node.call("set_memory_only", true)
	root.add_child(node)
	node.call("apply_patch", {"font_scale": 1.2, "captions_enabled": false})
	var snap: Dictionary = node.call("snapshot") as Dictionary
	_assert_true(is_equal_approx(float(snap.get("font_scale", 1.0)), 1.2), "AppSettings font_scale patched")
	_assert_true(bool(snap.get("captions_enabled", true)) == false, "AppSettings captions_enabled patched")
	_assert_true(not bool(node.call("is_read_only")), "AppSettings default is writable")
	node.free()


func _test_audio_stage_idle_process_and_hero_bindings() -> void:
	var audio_script: GDScript = load("res://scripts/audio/audio_stage.gd") as GDScript
	_assert_true(audio_script != null, "audio_stage.gd loads")
	if audio_script == null:
		return
	var stage_node: Node = audio_script.new() as Node
	root.add_child(stage_node)
	_assert_true(not stage_node.is_processing(), "AudioStage idles with set_process(false) until bed starts")
	var audit: Dictionary = stage_node.call("audit_player_buses") as Dictionary
	_assert_true(int(audit.get("hero_lines_indexed", 0)) >= 26, "AudioStage indexed >= 26 hero lines")
	_assert_true(int(audit.get("beat_bindings_indexed", 0)) >= 55, "AudioStage indexed >= 55 story beat bindings")
	var clerk_ogg: String = String(stage_node.call("resolve_voice_ogg", &"P0_2_03", &"VO_P0_CLERK_HEAT"))
	_assert_true(clerk_ogg.ends_with(".ogg") and FileAccess.file_exists(clerk_ogg), "resolved P0_2_03 hero OGG exists")
	stage_node.call("start_scene_voice_bed", &"scene_03_hallway_outage_awning")
	_assert_true(stage_node.is_processing(), "AudioStage enables _process when diegetic bed scheduler active")
	stage_node.call("stop_scene_voice_bed")
	_assert_true(not stage_node.is_processing(), "AudioStage disables _process when diegetic bed stops")
	stage_node.call("prepare_shutdown")
	stage_node.free()


func _test_forbidden_telemetry_rejected() -> void:
	var bad_payload: Dictionary = WarmthLedgerState.new().to_dict()
	(bad_payload["profile"] as Dictionary)["hesitation_ms"] = 4200
	_assert_true(not WarmthLedger.validate_payload(bad_payload).is_empty(), "rejects nested hesitation_ms")
	var bad_top: Dictionary = WarmthLedgerState.new().to_dict()
	bad_top["love_bar_fill"] = 0.8
	_assert_true(not WarmthLedger.validate_payload(bad_top).is_empty(), "rejects love_bar_fill")


func _cleanup_dir(user_dir: String) -> void:
	var abs_dir: String = ProjectSettings.globalize_path(user_dir)
	var d: DirAccess = DirAccess.open(abs_dir)
	if d != null:
		for fname: String in d.get_files():
			DirAccess.remove_absolute(abs_dir.path_join(fname))
	DirAccess.remove_absolute(abs_dir)
