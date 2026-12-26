# res://tests/test_domain_and_routing.gd
# Headless SceneTree test suite for Domain, ImplicitProfile, 6-Route BranchRouter,
# irreversible family_boundary_locked safety, WarmthLedger atomic save/rollback, and telemetry ban.
# Run: godot --headless --path /home/dianrobot/pkson/game --script res://tests/test_domain_and_routing.gd
extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []
var _case_results: Array[Dictionary] = []
var _temp_dirs: Array[String] = []


func _initialize() -> void:
	var test_names: Array[String] = [
		"test_implicit_profile_sensing",
		"test_six_tracks_and_routes_reachability_and_distinctness",
		"test_branch_rule_priority_and_tiebreak",
		"test_story_json_route_distinctness",
		"test_irreversible_family_boundary_filtering",
		"test_warmth_ledger_atomic_save_and_zero_residue_rollback",
		"test_warmth_ledger_tmp_recovery_and_memory_only",
		"test_zero_forbidden_telemetry_keys",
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

	for temp_dir: String in _temp_dirs:
		_cleanup_user_dir(temp_dir)

	var verdict: String = "PASS" if (_failed == 0 and _passed > 0) else "FAIL"
	var summary: Dictionary = {
		"suite": "test_domain_and_routing",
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


func test_implicit_profile_sensing() -> bool:
	var profile: ImplicitProfile = ImplicitProfile.new()
	_assert_eq(profile.primary_track, NarrativeTypes.PrimaryTrack.UNSET, "initial primary_track is UNSET")
	_assert_eq(profile.family_boundary_locked, false, "initial family_boundary_locked is false")

	profile.add_track_weight(NarrativeTypes.PrimaryTrack.CAMPUS, 1.0)
	_assert_eq(profile.primary_track, NarrativeTypes.PrimaryTrack.CAMPUS, "track shifts to CAMPUS")
	profile.add_track_weight(NarrativeTypes.PrimaryTrack.WORKPLACE, 2.5)
	_assert_eq(profile.primary_track, NarrativeTypes.PrimaryTrack.WORKPLACE, "higher weight shifts to WORKPLACE")
	profile.add_track_weight(NarrativeTypes.PrimaryTrack.SOLO_URBAN, 3.0)
	_assert_eq(profile.primary_track, NarrativeTypes.PrimaryTrack.SOLO_URBAN, "highest weight shifts to SOLO_URBAN")

	# Weight clamping and zero/UNSET ignore
	profile.add_track_weight(NarrativeTypes.PrimaryTrack.UNSET, 5.0)
	_assert_eq(profile.primary_track, NarrativeTypes.PrimaryTrack.SOLO_URBAN, "UNSET weight ignored")
	profile.add_track_weight(NarrativeTypes.PrimaryTrack.SOLO_URBAN, 25.0)
	var clamped_w: float = float(profile.track_weights.get(int(NarrativeTypes.PrimaryTrack.SOLO_URBAN), 0.0))
	_assert_true(clamped_w <= 10.0 and is_equal_approx(clamped_w, 10.0), "track weight clamps at 10.0")

	# Pillar resonance clamping in [0.0, 1.0]
	profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.45)
	profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.90)
	_assert_true(
		is_equal_approx(float(profile.pillar_resonance[int(NarrativeTypes.EmotionalPillar.SELF_LOVE)]), 1.0),
		"pillar resonance clamps at 1.0"
	)
	profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.UNDERSTAND_LOVE, -0.5)
	_assert_true(
		is_equal_approx(float(profile.pillar_resonance[int(NarrativeTypes.EmotionalPillar.UNDERSTAND_LOVE)]), 0.0),
		"pillar resonance clamps at 0.0"
	)

	# Qualitative lenses, flags, dialect, and serialization round-trip
	profile.dialect_affinity = NarrativeTypes.DialectAffinity.CANTONESE
	profile.self_erasure_pattern = NarrativeTypes.SelfErasurePattern.SHUTDOWN
	profile.lens_intimacy = true
	profile.lens_ai_fatigue = true
	profile.low_social_battery = true
	profile.set_flag(&"bus_kept_distance")
	profile.set_flag(&"bus_kept_distance")
	profile.set_boundary(&"keep_quiet_space")
	_assert_eq(profile.active_flags.size(), 1, "set_flag deduplicates")

	var serialized: Dictionary[String, Variant] = profile.to_dict()
	var restored: ImplicitProfile = ImplicitProfile.from_dict(serialized)
	_assert_eq(restored.primary_track, NarrativeTypes.PrimaryTrack.SOLO_URBAN, "round-trip primary_track")
	_assert_eq(restored.dialect_affinity, NarrativeTypes.DialectAffinity.CANTONESE, "round-trip dialect_affinity")
	_assert_eq(restored.self_erasure_pattern, NarrativeTypes.SelfErasurePattern.SHUTDOWN, "round-trip self_erasure")
	_assert_true(restored.lens_intimacy and restored.lens_ai_fatigue and restored.low_social_battery, "round-trip lenses")
	_assert_true(restored.has_flag(&"bus_kept_distance"), "round-trip active flag")
	_assert_true(restored.has_boundary(&"keep_quiet_space"), "round-trip safety boundary")

	# Prologue §5.2 settlement: only locks when prearmed + home contact + avoided voice
	var router: BranchRouter = BranchRouter.new()
	var p_open: ImplicitProfile = ImplicitProfile.new()
	p_open.set_flag(&"family_prearmed")
	p_open.set_flag(&"voice_contact_home")
	p_open.set_flag(&"voice_listened")
	_assert_eq(router.evaluate_prologue_family_lock(p_open), false, "listened home voice does not lock boundary")
	_assert_eq(p_open.family_boundary_locked, false, "profile stays unlocked when listened")

	var p_lock: ImplicitProfile = ImplicitProfile.new()
	p_lock.set_boundary(&"family_prearmed")
	p_lock.set_flag(&"voice_contact_home")
	p_lock.set_flag(&"voice_flipped")
	_assert_eq(router.evaluate_prologue_family_lock(p_lock), true, "prearmed + home + flipped locks family boundary")
	_assert_eq(p_lock.family_boundary_locked, true, "family_boundary_locked set true after settlement")
	return true


func test_six_tracks_and_routes_reachability_and_distinctness() -> bool:
	var router: BranchRouter = BranchRouter.new()

	# 1. Verify all 6 emotional tracks (U, W, S, F-A, F-B, F-C) are organically reachable & distinct.
	var track_profiles: Array[ImplicitProfile] = [
		_make_profile(NarrativeTypes.PrimaryTrack.CAMPUS, NarrativeTypes.SelfErasurePattern.SILENCE_ACHE, false, false, false),
		_make_profile(NarrativeTypes.PrimaryTrack.WORKPLACE, NarrativeTypes.SelfErasurePattern.OVER_FUNCTIONING, false, false, false),
		_make_profile(NarrativeTypes.PrimaryTrack.SOLO_URBAN, NarrativeTypes.SelfErasurePattern.UNSET, false, false, false),
		_make_profile(NarrativeTypes.PrimaryTrack.FAMILY_INTIMATE, NarrativeTypes.SelfErasurePattern.UNSET, true, false, false),
		_make_profile(NarrativeTypes.PrimaryTrack.FAMILY_INTIMATE, NarrativeTypes.SelfErasurePattern.OVER_FUNCTIONING, false, false, false),
		_make_profile(NarrativeTypes.PrimaryTrack.FAMILY_INTIMATE, NarrativeTypes.SelfErasurePattern.UNSET, false, false, true),
	]
	var reached_tracks: Dictionary[StringName, bool] = {}
	for idx: int in range(track_profiles.size()):
		var resolved_track: StringName = router.resolve_six_track(track_profiles[idx])
		reached_tracks[resolved_track] = true
	_assert_eq(reached_tracks.size(), 6, "all 6 emotional tracks are distinct and reachable")
	for expected_track: StringName in BranchRouter.ALL_SIX_TRACKS:
		_assert_true(reached_tracks.has(expected_track), "emotional track reachable: " + String(expected_track))

	# 2. Verify all 6 relational routes (chen, zhen, zhou, qiao, gu, self) via organic cues only (no route_* override).
	var p_chen: ImplicitProfile = _make_profile(
		NarrativeTypes.PrimaryTrack.WORKPLACE,
		NarrativeTypes.SelfErasurePattern.OVER_FUNCTIONING,
		false,
		false,
		false,
		[&"store_kept_cold", &"door_left_bag"]
	)
	var p_zhen: ImplicitProfile = _make_profile(
		NarrativeTypes.PrimaryTrack.WORKPLACE,
		NarrativeTypes.SelfErasurePattern.SHUTDOWN,
		false,
		true,
		false,
		[&"bus_kept_distance", &"voice_flipped"]
	)
	var p_zhou: ImplicitProfile = _make_profile(
		NarrativeTypes.PrimaryTrack.CAMPUS,
		NarrativeTypes.SelfErasurePattern.SILENCE_ACHE,
		false,
		false,
		false,
		[&"voice_paused_at_3s", &"voice_preview_only"]
	)
	var p_qiao: ImplicitProfile = _make_profile(
		NarrativeTypes.PrimaryTrack.FAMILY_INTIMATE,
		NarrativeTypes.SelfErasurePattern.OVER_FUNCTIONING,
		false,
		false,
		false,
		[&"bus_moved_greens", &"store_extra_drink", &"door_took_bag"]
	)
	var p_gu: ImplicitProfile = _make_profile(
		NarrativeTypes.PrimaryTrack.SOLO_URBAN,
		NarrativeTypes.SelfErasurePattern.UNSET,
		true,
		false,
		false,
		[&"store_ate_warm_now", &"store_sat_stool"]
	)
	var p_self: ImplicitProfile = _make_profile(
		NarrativeTypes.PrimaryTrack.FAMILY_INTIMATE,
		NarrativeTypes.SelfErasurePattern.UNSET,
		false,
		false,
		true,
		[]
	)

	var organic_cases: Array[Dictionary] = [
		{"expected": BranchRouter.ROUTE_CHEN, "profile": p_chen},
		{"expected": BranchRouter.ROUTE_ZHEN, "profile": p_zhen},
		{"expected": BranchRouter.ROUTE_ZHOU, "profile": p_zhou},
		{"expected": BranchRouter.ROUTE_QIAO, "profile": p_qiao},
		{"expected": BranchRouter.ROUTE_GU, "profile": p_gu},
		{"expected": BranchRouter.ROUTE_SELF, "profile": p_self},
	]
	var reached_routes: Dictionary[StringName, bool] = {}
	var reached_events: Dictionary[StringName, bool] = {}
	var route_dict_rules: Array = [
		{"priority": 100, "match_routes": ["self"], "require_family_boundary_locked": true, "next_event_id": "EV_ROUTE_SELF"},
		{"priority": 80, "match_routes": ["chen"], "next_event_id": "EV_ROUTE_CHEN"},
		{"priority": 80, "match_routes": ["zhen"], "next_event_id": "EV_ROUTE_ZHEN"},
		{"priority": 80, "match_routes": ["zhou"], "next_event_id": "EV_ROUTE_ZHOU"},
		{"priority": 80, "match_routes": ["qiao"], "next_event_id": "EV_ROUTE_QIAO"},
		{"priority": 80, "match_routes": ["gu"], "next_event_id": "EV_ROUTE_GU"},
	]
	for case_item: Dictionary in organic_cases:
		var expected_route: StringName = case_item["expected"] as StringName
		var prof: ImplicitProfile = case_item["profile"] as ImplicitProfile
		var actual_route: StringName = router.resolve_relational_route(prof)
		_assert_eq(actual_route, expected_route, "organic profile resolves to route " + String(expected_route))
		reached_routes[actual_route] = true

		var state: WarmthLedgerState = WarmthLedgerState.new()
		state.profile = prof
		var next_ev: StringName = router.select_next_from_dict_rules(route_dict_rules, state)
		_assert_true(next_ev != &"", "dict routing produces non-empty event for " + String(expected_route))
		reached_events[next_ev] = true

	_assert_eq(reached_routes.size(), 6, "all 6 relational routes reached organically")
	_assert_eq(reached_events.size(), 6, "all 6 relational routes map to 6 distinct target events")
	return true


func test_branch_rule_priority_and_tiebreak() -> bool:
	var router: BranchRouter = BranchRouter.new()
	var src_event: SceneEventDef = SceneEventDef.new()
	src_event.event_id = &"EV_HUB"

	var r_low: BranchRule = BranchRule.new()
	r_low.priority = 10
	r_low.next_event_id = &"EV_FALLBACK"

	var r_tie_first: BranchRule = BranchRule.new()
	r_tie_first.priority = 50
	r_tie_first.match_tracks = [NarrativeTypes.PrimaryTrack.WORKPLACE]
	r_tie_first.next_event_id = &"EV_TIE_FIRST"

	var r_tie_second: BranchRule = BranchRule.new()
	r_tie_second.priority = 50
	r_tie_second.match_tracks = [NarrativeTypes.PrimaryTrack.WORKPLACE]
	r_tie_second.next_event_id = &"EV_TIE_SECOND"

	var r_high_pillar: BranchRule = BranchRule.new()
	r_high_pillar.priority = 90
	r_high_pillar.min_pillar_resonance = {int(NarrativeTypes.EmotionalPillar.SELF_LOVE): 0.6}
	r_high_pillar.next_event_id = &"EV_HIGH_RESONANCE"

	src_event.next_rules = [r_low, r_tie_first, r_tie_second, r_high_pillar]

	var state: WarmthLedgerState = WarmthLedgerState.new()
	state.profile.add_track_weight(NarrativeTypes.PrimaryTrack.WORKPLACE, 2.0)
	_assert_eq(router.select_next(src_event, state), &"EV_TIE_FIRST", "equal priority uses stable authored tie-break")

	state.profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.75)
	_assert_eq(router.select_next(src_event, state), &"EV_HIGH_RESONANCE", "higher priority rule wins when pillar met")
	return true


func test_story_json_route_distinctness() -> bool:
	var router: BranchRouter = BranchRouter.new()
	var act2_path: String = "res://data/story/beats_act2.json"
	var act3_path: String = "res://data/story/beats_act3.json"
	_assert_true(FileAccess.file_exists(act2_path), "beats_act2.json exists")
	_assert_true(FileAccess.file_exists(act3_path), "beats_act3.json exists")

	var act2_data: Variant = _load_json(act2_path)
	var act3_data: Variant = _load_json(act3_path)
	_assert_true(act2_data is Dictionary, "beats_act2.json parses as Dictionary")
	_assert_true(act3_data is Dictionary, "beats_act3.json parses as Dictionary")
	if not (act2_data is Dictionary) or not (act3_data is Dictionary):
		return true

	var act2_dict: Dictionary = act2_data as Dictionary
	var act2_routes_raw: Variant = act2_dict.get("routes", {})
	_assert_true(act2_routes_raw is Dictionary, "Act II declares routes table")
	if act2_routes_raw is Dictionary:
		var act2_routes: Dictionary = act2_routes_raw as Dictionary
		var act2_events: Dictionary[String, bool] = {}
		for key: Variant in act2_routes.keys():
			var entry: Variant = act2_routes[key]
			if entry is Dictionary:
				var ev_id: String = String((entry as Dictionary).get("event_id", ""))
				if not ev_id.is_empty():
					act2_events[ev_id] = true
		_assert_eq(act2_routes.size(), 6, "Act II defines 6 distinct routes")
		_assert_eq(act2_events.size(), 6, "Act II maps to 6 distinct mirror event_ids")

	var act3_dict: Dictionary = act3_data as Dictionary
	var act3_table_raw: Variant = act3_dict.get("route_table", {})
	_assert_true(act3_table_raw is Dictionary, "Act III declares route_table")
	if act3_table_raw is Dictionary:
		var act3_table: Dictionary = act3_table_raw as Dictionary
		var props_seen: Dictionary[String, bool] = {}
		for route_name: StringName in BranchRouter.ALL_SIX_ROUTES:
			var rk: String = String(route_name)
			_assert_true(act3_table.has(rk), "Act III route_table has route " + rk)
			if act3_table.has(rk) and act3_table[rk] is Dictionary:
				var dp: String = String((act3_table[rk] as Dictionary).get("door_prop", ""))
				if not dp.is_empty():
					props_seen[dp] = true
		_assert_eq(props_seen.size(), 6, "Act III assigns 6 distinct doorstep props across 6 routes")

	# Verify locked profile filters out any family-reconcile beats in Act III if present
	var locked_profile: ImplicitProfile = ImplicitProfile.new()
	locked_profile.lock_family_boundary()
	var act3_beats_raw: Variant = act3_dict.get("beats", [])
	if act3_beats_raw is Array:
		var playable: Array[Dictionary] = router.filter_playable_beat_dicts(act3_beats_raw as Array, locked_profile)
		for b: Dictionary in playable:
			_assert_true(
				not bool(b.get("is_family_reconcile_prompt", false)),
				"filtered Act III beat never has is_family_reconcile_prompt=true"
			)
	return true


func test_irreversible_family_boundary_filtering() -> bool:
	var router: BranchRouter = BranchRouter.new()
	var profile: ImplicitProfile = ImplicitProfile.new()
	profile.add_track_weight(NarrativeTypes.PrimaryTrack.FAMILY_INTIMATE, 3.0)
	profile.lock_family_boundary()

	# 1. Irreversibility on ImplicitProfile property & dictionary deserialize
	_assert_true(profile.family_boundary_locked, "lock_family_boundary sets true")
	_assert_true(profile.has_boundary(ImplicitProfile.BOUNDARY_FAMILY_LOCKED), "boundary tag added")
	profile.family_boundary_locked = false
	_assert_true(profile.family_boundary_locked, "direct setter cannot unlock family_boundary_locked")

	var forged_dict: Dictionary[String, Variant] = profile.to_dict()
	forged_dict["family_boundary_locked"] = false
	var restored: ImplicitProfile = ImplicitProfile.from_dict(forged_dict)
	_assert_true(restored.family_boundary_locked, "from_dict preserves lock via safety_boundaries")

	# 2. Event-level filtering & priority bypass
	var reconcile_ev: SceneEventDef = SceneEventDef.new()
	reconcile_ev.event_id = &"EV_FAMILY_RECONCILE"
	reconcile_ev.is_family_reconcile_prompt = true

	var safe_ev: SceneEventDef = SceneEventDef.new()
	safe_ev.event_id = &"EV_BOUNDARY_SELF"
	safe_ev.is_family_reconcile_prompt = false

	router.configure_events({
		&"EV_FAMILY_RECONCILE": reconcile_ev,
		&"EV_BOUNDARY_SELF": safe_ev,
	})
	_assert_eq(router.is_event_allowed(reconcile_ev, profile), false, "locked profile hard-blocks reconcile event")
	_assert_eq(router.is_event_allowed(safe_ev, profile), true, "locked profile allows safe self event")

	var hub: SceneEventDef = SceneEventDef.new()
	hub.event_id = &"EV_ACT3_GATE"
	var r_reconcile: BranchRule = BranchRule.new()
	r_reconcile.priority = 100
	r_reconcile.next_event_id = &"EV_FAMILY_RECONCILE"
	var r_safe: BranchRule = BranchRule.new()
	r_safe.priority = 50
	r_safe.require_family_boundary_locked = true
	r_safe.next_event_id = &"EV_BOUNDARY_SELF"
	hub.next_rules = [r_reconcile, r_safe]

	var state: WarmthLedgerState = WarmthLedgerState.new()
	state.profile = profile
	_assert_eq(
		router.select_next(hub, state),
		&"EV_BOUNDARY_SELF",
		"select_next bypasses higher-priority reconcile rule when locked"
	)

	# 3. Beat-level & voice-key filtering
	var blocked_beat: DialogueBeat = DialogueBeat.new()
	blocked_beat.beat_id = &"b_home_call"
	var home_cue: VoiceCue = VoiceCue.new()
	home_cue.character_voice_key = &"home_voice_f"
	blocked_beat.voice_cue = home_cue

	var safe_beat: DialogueBeat = DialogueBeat.new()
	safe_beat.beat_id = &"b_chen_tea"
	var chen_cue: VoiceCue = VoiceCue.new()
	chen_cue.character_voice_key = &"chen_apo"
	safe_beat.voice_cue = chen_cue

	var filtered_beats: Array[DialogueBeat] = router.filter_playable_beats([blocked_beat, safe_beat], profile)
	_assert_eq(filtered_beats.size(), 1, "filter_playable_beats removes blocked family voice beat")
	_assert_eq(filtered_beats[0].beat_id, &"b_chen_tea", "safe neighbor beat survives filter")
	for blocked_key: StringName in BranchRouter.BLOCKED_FAMILY_VOICE_KEYS:
		_assert_eq(
			router.is_voice_key_allowed(blocked_key, profile),
			false,
			"blocked family voice key denied: " + String(blocked_key)
		)

	# 4. Finale exits filtering
	var exits_locked: Array[StringName] = router.allowed_exits(profile)
	_assert_true(exits_locked.has(BranchRouter.EXIT_BOUNDARY_SELF), "locked exits include EXIT_BOUNDARY_SELF")
	_assert_true(not exits_locked.has(BranchRouter.EXIT_WARM_FAMILY_SAFE), "locked exits exclude EXIT_WARM_FAMILY_SAFE")
	return true


func test_warmth_ledger_atomic_save_and_zero_residue_rollback() -> bool:
	var test_dir: String = "user://test_domain_routing_atomic_%d" % Time.get_ticks_usec()
	_temp_dirs.append(test_dir)
	var store: WarmthLedger = WarmthLedger.new(test_dir, false)

	var state: WarmthLedgerState = WarmthLedgerState.new()
	state.slot_id = &"slot_1"
	state.run_mode = NarrativeTypes.RunMode.FULL_RUN
	state.current_event_id = &"A1_WARM_BOWL"
	state.current_day = 2
	state.visited_events.append(&"P0_BUS")
	state.visited_events.append(&"A1_WARM_BOWL")
	state.profile.add_track_weight(NarrativeTypes.PrimaryTrack.WORKPLACE, 2.0)
	state.profile.lock_family_boundary()

	state.set_prop_state(&"scene_02_apt_night_desk", &"prop_warm_bowl", &"steaming")
	state.set_prop_state(&"scene_02_apt_night_desk", &"prop_desk_lamp", &"lit_2700k")

	var m_removable: LedgerMoment = LedgerMoment.new()
	m_removable.moment_id = &"mom_bowl_01"
	m_removable.event_id = &"A1_WARM_BOWL"
	m_removable.pillar = NarrativeTypes.EmotionalPillar.SELF_LOVE
	m_removable.stage_id = &"scene_02_apt_night_desk"
	m_removable.bound_prop_id = &"prop_warm_bowl"
	m_removable.concrete_detail = "夜里先盛了一小碗热汤"
	m_removable.removable = true
	state.record_moment(m_removable)

	var m_kept: LedgerMoment = LedgerMoment.new()
	m_kept.moment_id = &"mom_lamp_02"
	m_kept.event_id = &"A1_LIGHT_PHONE"
	m_kept.pillar = NarrativeTypes.EmotionalPillar.SELF_LOVE
	m_kept.stage_id = &"scene_02_apt_night_desk"
	m_kept.bound_prop_id = &"prop_desk_lamp"
	m_kept.concrete_detail = "把2700K小台灯扭亮"
	m_kept.removable = true
	state.record_moment(m_kept)

	var save_err: Error = store.save_state(state)
	_assert_eq(save_err, OK, "atomic save_state returns OK")
	_assert_true(FileAccess.file_exists(test_dir.path_join("slot_1.json")), "committed slot_1.json exists")
	_assert_true(not FileAccess.file_exists(test_dir.path_join("slot_1.json.tmp")), "no leftover .tmp after atomic rename")

	var reloaded: WarmthLedgerState = store.load_state(&"slot_1")
	_assert_eq(store.last_status(), "loaded", "load_state status is loaded")
	_assert_eq(reloaded.current_event_id, &"A1_WARM_BOWL", "reloaded current_event_id matches")
	_assert_eq(reloaded.moments.size(), 2, "reloaded moment count == 2")
	_assert_eq(
		reloaded.get_prop_state(&"scene_02_apt_night_desk", &"prop_warm_bowl"),
		&"steaming",
		"reloaded prop_warm_bowl state matches"
	)
	_assert_true(reloaded.profile.family_boundary_locked, "reloaded family_boundary_locked == true")

	# Verify store refuses to weaken family_boundary_locked even if a fresh unlocked state saves over slot_1.
	var tamper_state: WarmthLedgerState = WarmthLedgerState.new()
	tamper_state.slot_id = &"slot_1"
	tamper_state.current_event_id = &"A1_WARM_BOWL"
	_assert_eq(store.save_state(tamper_state), OK, "save over locked slot succeeds")
	_assert_true(tamper_state.profile.family_boundary_locked, "store re-enforces family_boundary_locked on save")

	# Restore two-moment state and test zero-residue remove_moment_and_save() + prop rollback.
	_assert_eq(store.save_state(reloaded), OK, "re-save two-moment state succeeds")
	var prev_epoch: int = reloaded.state_epoch
	var del_res: Dictionary[String, Variant] = store.remove_moment_and_save(reloaded, &"mom_bowl_01")
	_assert_true(bool(del_res.get("ok", false)), "remove_moment_and_save returns ok=true")
	_assert_eq(
		del_res.get("reverted_prop_key", &""),
		&"scene_02_apt_night_desk:prop_warm_bowl",
		"reverted_prop_key identifies bound stage prop"
	)
	_assert_true(int(del_res.get("state_epoch", 0)) > prev_epoch, "state_epoch incremented monotonically")
	_assert_true(not FileAccess.file_exists(test_dir.path_join("slot_1.json.bak")), "no .bak residue after delete")
	_assert_true(not FileAccess.file_exists(test_dir.path_join("slot_1.json.tmp")), "no .tmp residue after delete")

	var after_delete: WarmthLedgerState = store.load_state(&"slot_1")
	_assert_eq(after_delete.moments.size(), 1, "only kept moment remains after reload")
	_assert_true(not after_delete.has_moment(&"mom_bowl_01"), "deleted moment absent from state")
	_assert_true(after_delete.has_moment(&"mom_lamp_02"), "unrelated moment preserved")
	_assert_eq(
		after_delete.get_prop_state(&"scene_02_apt_night_desk", &"prop_warm_bowl"),
		&"default",
		"deleted moment's bound prop rolled back to default"
	)
	_assert_eq(
		after_delete.get_prop_state(&"scene_02_apt_night_desk", &"prop_desk_lamp"),
		&"lit_2700k",
		"unrelated prop state preserved"
	)

	var raw_saved_json: String = FileAccess.get_file_as_string(test_dir.path_join("slot_1.json"))
	_assert_true(not raw_saved_json.contains("mom_bowl_01"), "zero residue of deleted moment_id in raw JSON")
	_assert_true(not raw_saved_json.contains("夜里先盛了一小碗热汤"), "zero residue of deleted detail in raw JSON")
	_assert_true(not raw_saved_json.contains("prop_warm_bowl"), "zero residue of rolled-back prop key in raw JSON")
	return true


func test_warmth_ledger_tmp_recovery_and_memory_only() -> bool:
	# 1. Corrupt primary + valid .tmp -> recover .tmp and quarantine primary
	var rec_dir: String = "user://test_domain_routing_rec_%d" % Time.get_ticks_usec()
	_temp_dirs.append(rec_dir)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(rec_dir))
	var store: WarmthLedger = WarmthLedger.new(rec_dir, false)

	var valid_state: WarmthLedgerState = WarmthLedgerState.new()
	valid_state.slot_id = &"slot_2"
	valid_state.current_event_id = &"A2_BLACKOUT"
	var bad_file: FileAccess = FileAccess.open(rec_dir.path_join("slot_2.json"), FileAccess.WRITE)
	bad_file.store_string("{truncated_corrupt_json")
	bad_file.close()
	var tmp_file: FileAccess = FileAccess.open(rec_dir.path_join("slot_2.json.tmp"), FileAccess.WRITE)
	tmp_file.store_string(JSON.stringify(valid_state.to_dict()))
	tmp_file.close()

	var recovered: WarmthLedgerState = store.load_state(&"slot_2")
	_assert_eq(store.last_status(), "recovered_tmp", "corrupt primary recovers from valid .tmp")
	_assert_eq(recovered.current_event_id, &"A2_BLACKOUT", "recovered event_id intact")
	_assert_true(not FileAccess.file_exists(rec_dir.path_join("slot_2.json.tmp")), ".tmp promoted to primary")

	# 2. Memory-only mode never touches disk
	var mem_dir: String = "user://test_domain_routing_mem_%d" % Time.get_ticks_usec()
	_temp_dirs.append(mem_dir)
	var mem_store: WarmthLedger = WarmthLedger.new(mem_dir, true)
	var mem_state: WarmthLedgerState = WarmthLedgerState.new()
	mem_state.slot_id = &"slot_3"
	mem_state.current_event_id = &"A3_DOORSTEP"
	_assert_eq(mem_store.save_state(mem_state), OK, "memory-only save succeeds")
	_assert_true(mem_store.has_save(&"slot_3"), "memory-only has_save returns true")
	_assert_eq(mem_store.load_state(&"slot_3").current_event_id, &"A3_DOORSTEP", "memory-only load matches")
	_assert_true(not FileAccess.file_exists(mem_dir.path_join("slot_3.json")), "memory-only writes zero files to disk")
	return true


func test_zero_forbidden_telemetry_keys() -> bool:
	var clean_state: WarmthLedgerState = WarmthLedgerState.new()
	clean_state.current_event_id = &"A1_LIGHT_PHONE"
	var clean_payload: Dictionary = clean_state.to_dict()
	_assert_eq(WarmthLedger.validate_payload(clean_payload), "", "clean WarmthLedgerState passes validation")

	# Every single forbidden telemetry key must be rejected both at top-level and nested inside profile.
	_assert_eq(WarmthLedgerState.FORBIDDEN_TELEMETRY_KEYS.size(), 8, "FORBIDDEN_TELEMETRY_KEYS has all 8 banned keys")
	for forbidden_key: String in WarmthLedgerState.FORBIDDEN_TELEMETRY_KEYS:
		var top_bad: Dictionary = clean_state.to_dict()
		top_bad[forbidden_key] = 1
		_assert_true(
			not WarmthLedger.validate_payload(top_bad).is_empty(),
			"rejects top-level forbidden key: " + forbidden_key
		)
		var nested_bad: Dictionary = clean_state.to_dict()
		var prof_dict: Dictionary = nested_bad["profile"] as Dictionary
		prof_dict[forbidden_key] = 42
		_assert_true(
			not WarmthLedger.validate_payload(nested_bad).is_empty(),
			"rejects nested forbidden key: " + forbidden_key
		)

	# Confirm corrupt save file injected with forbidden telemetry key is quarantined and rejected on load.
	var tel_dir: String = "user://test_domain_routing_tel_%d" % Time.get_ticks_usec()
	_temp_dirs.append(tel_dir)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(tel_dir))
	var polluted: Dictionary = clean_state.to_dict()
	polluted["hesitation_ms"] = 3100
	var f: FileAccess = FileAccess.open(tel_dir.path_join("slot_1.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(polluted))
	f.close()
	var store: WarmthLedger = WarmthLedger.new(tel_dir, false)
	var loaded: WarmthLedgerState = store.load_state(&"slot_1")
	_assert_eq(store.last_status(), "quarantined", "telemetry-polluted save is rejected and quarantined")
	_assert_eq(loaded.current_event_id, &"", "polluted save resets cleanly")
	return true


func _make_profile(
	track: NarrativeTypes.PrimaryTrack,
	erasure: NarrativeTypes.SelfErasurePattern,
	intimacy: bool,
	low_battery: bool,
	lock_family: bool,
	flags: Array[StringName] = []
) -> ImplicitProfile:
	var p: ImplicitProfile = ImplicitProfile.new()
	if track != NarrativeTypes.PrimaryTrack.UNSET:
		p.add_track_weight(track, 2.0)
	p.self_erasure_pattern = erasure
	p.lens_intimacy = intimacy
	p.low_social_battery = low_battery
	for flag: StringName in flags:
		p.set_flag(flag)
	if lock_family:
		p.lock_family_boundary()
	return p


func _load_json(res_path: String) -> Variant:
	var txt: String = FileAccess.get_file_as_string(res_path)
	if txt.is_empty():
		return null
	var parser: JSON = JSON.new()
	if parser.parse(txt) != OK:
		return null
	return parser.data


func _cleanup_user_dir(user_dir: String) -> void:
	var abs_dir: String = ProjectSettings.globalize_path(user_dir)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return
	var d: DirAccess = DirAccess.open(abs_dir)
	if d != null:
		for fname: String in d.get_files():
			DirAccess.remove_absolute(abs_dir.path_join(fname))
	DirAccess.remove_absolute(abs_dir)
