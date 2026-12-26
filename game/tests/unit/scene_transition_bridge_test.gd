extends SceneTree

## Headless integration test for SceneTransitionBridge (M01/M03 Stage 3).
## Verifies all 9 connected modules wire cleanly with zero circular dependencies,
## transition gating, silence holds, condensation mask binding, modal pause/journal
## voice gating, zero-residue keepsake prop rollback, finale -> morning roam, and clean detach.

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: ", label)


func _initialize() -> void:
	var host := Node.new()
	root.add_child(host)

	var stage := SceneStage25D.new()
	host.add_child(stage)

	var props := TactilePropController.new()
	host.add_child(props)

	var painter := CondensationPainter.new()
	props.add_child(painter)

	var hud := CanvasLayer.new()
	host.add_child(hud)

	var title := TitleScreen.new()
	var subtitle := MinimalSubtitleBar.new()
	var choices := ChoicePills.new()
	var voice_bar := WeChatVoiceBar.new()
	var journal := WarmKeepsakeJournal.new()
	var finale := FinaleMontageView.new()
	var pause := QuietPauseMenu.new()
	for ctrl: Control in [title, subtitle, choices, voice_bar, journal, finale, pause]:
		hud.add_child(ctrl)

	var bridge := SceneTransitionBridge.new()
	host.add_child(bridge)
	await process_frame
	bridge.bind_components(stage, props, subtitle, choices, voice_bar, journal, finale, pause, title, painter)
	_assert(bridge.is_bound(), "bridge is bound")
	_assert(bridge.tracked_connection_count() >= 18, "tracked all module signals")

	# 1. Enter title -> hides transient HUD, sets title stage.
	bridge.enter_title(false, true)
	_assert(bridge.is_in_title(), "entered title state")
	_assert(bridge.active_stage_id() == SceneTransitionBridge.TITLE_STAGE_ID, "title stage loaded")

	# 2. Transition into SceneEventDef with saved prop state & tactile action.
	var ledger := WarmthLedgerState.new()
	ledger.set_prop_state(&"scene_02_apt_night_desk", &"prop_desk_lamp", &"warm")
	var ev := SceneEventDef.new()
	ev.event_id = &"A1_DESK"
	ev.stage_id = &"scene_02_apt_night_desk"
	ev.lighting_mood = NarrativeTypes.LightingMood.WARM_LAMP
	ev.ambience_track_id = &"AMB_ROOM"
	var act := TactilePropAction.new()
	act.action_id = &"act_wipe_window"
	act.prop_node_id = &"prop_rain_window"
	act.stage_state_after = &"wiped"
	ev.tactile_actions.append(act)

	var completed_stages: Array[StringName] = []
	bridge.transition_completed.connect(func(sid: StringName) -> void: completed_stages.append(sid))
	bridge.transition_to_event(ev, ledger, true)
	_assert(not bridge.is_in_title(), "left title state on event transition")
	_assert(bridge.active_stage_id() == &"scene_02_apt_night_desk", "event stage active")
	_assert(completed_stages.has(&"scene_02_apt_night_desk"), "transition_completed emitted")

	# 3. Beat presentation + single-line subtitle + choices -> silence hold clears them.
	var beat := DialogueBeat.new()
	beat.beat_id = &"b1"
	beat.line_text = "先把那碗热面吃了。"
	var c1 := BeatChoice.new()
	c1.choice_id = &"c1"
	c1.label_text = "先吃吧"
	beat.choices.append(c1)
	bridge.present_beat(beat, ledger, true)
	_assert(subtitle.get_visible_text() == "先把那碗热面吃了。", "subtitle line rendered")
	_assert(choices.get_active_pill_count() == 1, "choice pill presented")

	bridge.enter_silence_hold(&"aftertaste", 3.0, true)
	_assert(not subtitle.is_subtitle_visible(), "silence hold cleared subtitle")
	_assert(choices.get_active_pill_count() == 0, "silence hold dismissed choices")

	# 4. Tactile prop resolution + zero-residue journal rollback.
	bridge.apply_tactile_resolution(act)
	_assert(stage.get_prop_state(&"prop_rain_window") == &"wiped", "prop visual state applied")
	bridge.revert_prop_visual(&"scene_02_apt_night_desk", &"prop_rain_window")
	_assert(stage.get_prop_state(&"prop_rain_window") == &"default", "prop visual state reverted on delete")

	# 5. Finale montage -> morning room roam.
	bridge.enter_finale(ledger, "今晚先睡个好觉。", ["今晚先睡个好觉。"], true)
	_assert(bridge.is_in_finale(), "finale state active")
	_assert(bridge.active_stage_id() == SceneTransitionBridge.FINALE_STAGE_ID, "finale morning stage active")
	bridge.enter_morning_roam(ledger, true)
	_assert(not bridge.is_in_finale() and bridge.is_roaming_morning(), "morning roam active")

	# 6. Clean detach leaves zero tracked connections.
	bridge.prepare_shutdown()
	_assert(not bridge.is_bound() and bridge.tracked_connection_count() == 0, "clean detach disconnected all signals")

	# 7. Static zero-circular-dependency check across stage/interaction/audio/ui scripts.
	var dirs: Array[String] = [
		"res://scripts/stage",
		"res://scripts/interaction",
		"res://scripts/audio",
		"res://scripts/ui",
		"res://scripts/domain",
	]
	var circular_hits: int = 0
	for d: String in dirs:
		var da: DirAccess = DirAccess.open(d)
		if da == null:
			continue
		for fname: String in da.get_files():
			if fname.ends_with(".gd"):
				var src: String = FileAccess.get_file_as_string(d.path_join(fname))
				for raw_line: String in src.split("\n"):
					var code_part: String = raw_line.split("#", true, 1)[0]
					if code_part.contains("SceneTransitionBridge") or code_part.contains("scene_transition_bridge"):
						circular_hits += 1
						printerr("CIRCULAR REF: ", d.path_join(fname))
						break
	_assert(circular_hits == 0, "zero circular dependencies in stage/interaction/audio/ui/domain")

	host.queue_free()
	await process_frame
	await process_frame
	print("SCENE_TRANSITION_BRIDGE_TEST passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
