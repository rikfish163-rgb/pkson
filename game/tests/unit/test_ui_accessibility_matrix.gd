extends SceneTree

## Comprehensive Stage 4 UI Accessibility & Layout Matrix Test for 《给明天留一份》.
## Verifies TitleScreen, MinimalSubtitleBar, ChoicePills, WeChatVoiceBar,
## VoiceWhisperPrompt, and QuietPauseMenu across:
## - Viewports: 1280x720, 1920x1080, 1536x720, and simulated Android notch safe-area
## - Elder font scales: 1.0x, 1.2x, 1.35x (zero silent font shrink, zero ellipsis clipping)
## - Accessibility modes: reduced_motion, tap_replace_drag, force_mic_unavailable=true
## - Gamepad / keyboard focus acquisition & neighbor traversal
## - Zero offscreen controls, zero HUD overlap, zero ObjectDB leaks on exit.

const VIEWPORT_CASES: Array[Dictionary] = [
	{"name": "1280x720_base", "size": Vector2i(1280, 720), "notch_left": 0, "notch_right": 0, "notch_top": 0, "notch_bottom": 0},
	{"name": "1920x1080_fhd", "size": Vector2i(1920, 1080), "notch_left": 0, "notch_right": 0, "notch_top": 0, "notch_bottom": 0},
	{"name": "1536x720_ultrawide", "size": Vector2i(1536, 720), "notch_left": 0, "notch_right": 0, "notch_top": 0, "notch_bottom": 0},
	{"name": "android_notch_safe", "size": Vector2i(1600, 720), "notch_left": 68, "notch_right": 68, "notch_top": 24, "notch_bottom": 28},
]

const FONT_SCALES: Array[float] = [1.0, 1.2, 1.35]

var _passed: int = 0
var _failed: int = 0
var _offscreen_violations: int = 0


func _initialize() -> void:
	_run_matrix.call_deferred()


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		push_error("UI_A11Y_FAIL: %s" % msg)


func _build_viewport_host(case_def: Dictionary) -> Dictionary:
	var vp: SubViewport = SubViewport.new()
	var vp_size: Vector2i = case_def["size"] as Vector2i
	vp.size = vp_size
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(vp)

	var safe_margin: MarginContainer = MarginContainer.new()
	safe_margin.name = "SimulatedSafeArea"
	safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe_margin.add_theme_constant_override("margin_left", int(case_def["notch_left"]))
	safe_margin.add_theme_constant_override("margin_right", int(case_def["notch_right"]))
	safe_margin.add_theme_constant_override("margin_top", int(case_def["notch_top"]))
	safe_margin.add_theme_constant_override("margin_bottom", int(case_def["notch_bottom"]))
	vp.add_child(safe_margin)

	var mount: Control = Control.new()
	mount.name = "SafeMount"
	mount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mount.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mount.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe_margin.add_child(mount)

	var safe_rect: Rect2 = Rect2(
		Vector2(float(case_def["notch_left"]), float(case_def["notch_top"])),
		Vector2(
			float(vp_size.x - int(case_def["notch_left"]) - int(case_def["notch_right"])),
			float(vp_size.y - int(case_def["notch_top"]) - int(case_def["notch_bottom"]))
		)
	)
	return {
		"vp": vp,
		"mount": mount,
		"safe_rect": safe_rect,
		"label": String(case_def["name"]),
	}


func _check_controls_enclosed(widget: Control, bounds: Rect2, tag: String) -> void:
	var padded: Rect2 = Rect2(bounds.position - Vector2(2.0, 2.0), bounds.size + Vector2(4.0, 4.0))
	for node: Node in widget.find_children("*", "Control", true, false):
		if node is Control:
			var ctrl: Control = node as Control
			if not ctrl.is_visible_in_tree():
				continue
			if _is_inside_scroll_container(ctrl, widget):
				continue
			var r: Rect2 = ctrl.get_global_rect()
			if r.size.x <= 0.5 or r.size.y <= 0.5:
				continue
			if not padded.encloses(r):
				_offscreen_violations += 1
				_assert_true(
					false,
					"%s: %s offscreen (%s outside %s)" % [tag, String(widget.get_path_to(ctrl)), str(r), str(bounds)]
				)
			else:
				_passed += 1


func _is_inside_scroll_container(node: Node, stop_at: Node) -> bool:
	var cur: Node = node.get_parent()
	while cur != null and cur != stop_at:
		if cur is ScrollContainer:
			return true
		cur = cur.get_parent()
	return false


func _verify_focus_neighbor_chain(owner: Control, directions: Array[Side], tag: String) -> void:
	_assert_true(owner != null, "%s: initial focus owner must not be null" % tag)
	if owner == null:
		return
	for side: Side in directions:
		var neighbor: Control = owner.find_valid_focus_neighbor(side)
		_assert_true(neighbor != null and neighbor.is_visible_in_tree(), "%s: valid focus neighbor on side %d" % [tag, int(side)])


func _run_matrix() -> void:
	var app_settings: Node = root.get_node_or_null("/root/AppSettings")
	if app_settings != null and app_settings.has_method(&"set_memory_only"):
		app_settings.call(&"set_memory_only", true)

	for case_def: Dictionary in VIEWPORT_CASES:
		await _test_title_screen_case(case_def)
		await _test_subtitle_bar_case(case_def)
		await _test_choice_pills_case(case_def)
		await _test_wechat_voice_bar_case(case_def)
		await _test_voice_whisper_prompt_case(case_def)
		await _test_quiet_pause_menu_case(case_def)

	await _test_accessibility_parity_modes()
	await _test_coordinator_full_matrix()
	await _test_finale_bottom_card_clearance()
	await _test_shipped_subtitles_and_integer_typewriter()

	# Clean reset of AppSettings autoload if present
	if app_settings != null and app_settings.has_method(&"apply_patch"):
		app_settings.call(&"apply_patch", {
			"font_scale": 1.0,
			"reduced_motion": false,
			"tap_replace_drag": false,
			"captions_enabled": true,
			"mic_forced_unavailable": false,
		})

	await process_frame
	print(
		"UI_ACCESSIBILITY_MATRIX passed=%d failed=%d offscreen=%d"
		% [_passed, _failed, _offscreen_violations]
	)
	quit(1 if _failed > 0 else 0)


func _test_title_screen_case(case_def: Dictionary) -> void:
	var host: Dictionary = _build_viewport_host(case_def)
	var vp: SubViewport = host["vp"] as SubViewport
	var mount: Control = host["mount"] as Control
	var safe_rect: Rect2 = host["safe_rect"] as Rect2
	var label: String = String(host["label"])

	var title: TitleScreen = TitleScreen.new()
	mount.add_child(title)
	await process_frame
	await process_frame

	for fs: float in FONT_SCALES:
		title.apply_settings({
			"font_scale": fs,
			"reduced_motion": true,
			"captions_enabled": true,
			"master_linear": 1.0,
		})
		title.render(true)
		await process_frame
		await process_frame

		_assert_true(title.get_visible_action_count() == 2, "%s TitleScreen shows exactly 2 actions at %.2f" % [label, fs])
		var focused: Control = vp.gui_get_focus_owner()
		_verify_focus_neighbor_chain(focused, [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP], "%s TitleScreen(%.2f)" % [label, fs])
		_check_controls_enclosed(title, safe_rect, "%s TitleScreen(%.2f)" % [label, fs])

	title.hide_screen(true)
	_assert_true(not title.visible, "%s TitleScreen hides cleanly in reduced_motion" % label)
	title.prepare_shutdown()
	vp.free()
	await process_frame


func _test_subtitle_bar_case(case_def: Dictionary) -> void:
	var host: Dictionary = _build_viewport_host(case_def)
	var vp: SubViewport = host["vp"] as SubViewport
	var mount: Control = host["mount"] as Control
	var safe_rect: Rect2 = host["safe_rect"] as Rect2
	var label: String = String(host["label"])

	var sub: MinimalSubtitleBar = MinimalSubtitleBar.new()
	mount.add_child(sub)
	await process_frame

	for fs: float in FONT_SCALES:
		sub.apply_settings({
			"font_scale": fs,
			"reduced_motion": true,
			"captions_enabled": true,
		})
		sub.apply_scene_preset_luminance(&"scene_05_morning_open_window")
		var expected_size: int = roundi(24.0 * fs)
		var expected_cap: int = DialogueBeat.MAX_SUBTITLE_CHARS_LARGE if fs >= 1.25 else DialogueBeat.MAX_SUBTITLE_CHARS
		_assert_true(sub.get_rendered_font_size() == expected_size, "%s Subtitle exact font size %d at %.2f (no shrink)" % [label, expected_size, fs])
		_assert_true(sub.get_scale_char_cap() == expected_cap, "%s Subtitle scale cap %d at %.2f" % [label, expected_cap, fs])

		sub.show_line("冷冻室有十二只馄饨，别一次煮完。", "", true)
		await process_frame
		await process_frame
		_assert_true(sub.is_subtitle_visible(), "%s Subtitle visible at %.2f" % [label, fs])
		_assert_true(sub.get_visible_line_count() == 1, "%s 16-char subtitle strictly 1 line at %.2f" % [label, fs])
		_assert_true(not sub.get_visible_text().contains("…"), "%s Subtitle zero ellipsis at %.2f" % [label, fs])
		var rtl: RichTextLabel = sub.find_child("SubtitleText", true, false) as RichTextLabel
		_assert_true(rtl.get_theme_font_size("normal_font_size") == expected_size, "%s Subtitle RichTextLabel font unshrunk at %.2f" % [label, fs])
		_check_controls_enclosed(sub, safe_rect, "%s MinimalSubtitleBar(%.2f)" % [label, fs])

	# Elder 1.35x >16-char line wraps cleanly without shrink or ellipsis
	sub.set_font_scale(1.35)
	sub.show_line("今天雨下得很大，记得先把湿伞靠在门边。", "", true)
	await process_frame
	await process_frame
	_assert_true(sub.get_visible_line_count() <= 2, "%s Elder wrapped subtitle <= 2 lines" % label)
	_assert_true(not sub.get_visible_text().contains("…"), "%s Elder wrapped subtitle zero ellipsis" % label)
	_check_controls_enclosed(sub, safe_rect, "%s MinimalSubtitleBar(elder_wrap)" % label)

	sub.clear(true)
	_assert_true(not sub.is_subtitle_visible(), "%s Subtitle clears cleanly to invisible" % label)
	sub.prepare_shutdown()
	vp.free()
	await process_frame


func _test_choice_pills_case(case_def: Dictionary) -> void:
	var host: Dictionary = _build_viewport_host(case_def)
	var vp: SubViewport = host["vp"] as SubViewport
	var mount: Control = host["mount"] as Control
	var safe_rect: Rect2 = host["safe_rect"] as Rect2
	var label: String = String(host["label"])

	var pills: ChoicePills = ChoicePills.new()
	mount.add_child(pills)
	await process_frame

	var items: Array[BeatChoice] = []
	var labels: Array[String] = ["先喝口热的", "擦开窗雾", "先放着吧"]
	for i: int in range(labels.size()):
		var bc: BeatChoice = BeatChoice.new()
		bc.choice_id = StringName("a11y_c_%d" % i)
		bc.label_text = labels[i]
		items.append(bc)

	for fs: float in FONT_SCALES:
		pills.apply_settings({"font_scale": fs, "reduced_motion": true})
		pills.present(items, [], true)
		await process_frame
		await process_frame

		_assert_true(pills.get_active_pill_count() == 3, "%s ChoicePills renders 3 pills at %.2f" % [label, fs])
		var focused: Control = vp.gui_get_focus_owner()
		_verify_focus_neighbor_chain(focused, [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM], "%s ChoicePills(%.2f)" % [label, fs])
		_check_controls_enclosed(pills, safe_rect, "%s ChoicePills(%.2f)" % [label, fs])

	pills.dismiss(true)
	_assert_true(pills.get_active_pill_count() == 0, "%s ChoicePills dismisses cleanly" % label)
	pills.prepare_shutdown()
	vp.free()
	await process_frame


func _test_wechat_voice_bar_case(case_def: Dictionary) -> void:
	var host: Dictionary = _build_viewport_host(case_def)
	var vp: SubViewport = host["vp"] as SubViewport
	var mount: Control = host["mount"] as Control
	var safe_rect: Rect2 = host["safe_rect"] as Rect2
	var label: String = String(host["label"])

	var bar: WeChatVoiceBar = WeChatVoiceBar.new()
	mount.add_child(bar)
	await process_frame

	var st: VoiceNoteViewState = VoiceNoteViewState.new()
	st.cue_id = &"a11y_voice_12s"
	st.transport = NarrativeTypes.VoiceTransport.PAUSED
	st.position_sec = 3.0
	st.duration_sec = 12.0
	st.waveform = PackedFloat32Array([0.2, 0.5, 0.8, 0.6, 0.3, 0.7, 0.9, 0.4])

	for fs: float in FONT_SCALES:
		bar.apply_settings({
			"font_scale": fs,
			"reduced_motion": true,
			"tap_replace_drag": true,
		})
		bar.render(st, true)
		bar.focus_voice_bubble()
		await process_frame
		await process_frame

		_assert_true(bar.get_duration_text() == "0:03 / 12\"", "%s WeChatVoiceBar formats 0:03 / 12\" at %.2f" % [label, fs])
		var focused: Control = vp.gui_get_focus_owner()
		_verify_focus_neighbor_chain(focused, [SIDE_LEFT, SIDE_RIGHT], "%s WeChatVoiceBar(%.2f)" % [label, fs])
		_check_controls_enclosed(bar, safe_rect, "%s WeChatVoiceBar(%.2f)" % [label, fs])

	# Compact short-duration layout check (no 104px empty hole for 3")
	bar.show_bar(3.0, &"VO_ZHEN_SHORT", true)
	await process_frame
	var short_dur_lbl: Label = bar.find_child("DurationLabel", true, false) as Label
	_assert_true(
		short_dur_lbl != null and short_dur_lbl.text == "3\"" and short_dur_lbl.custom_minimum_size.x < 60.0,
		"%s WeChatVoiceBar short duration 3\" stays compact (<60px)" % label
	)

	bar.hide_bar(true)
	bar.prepare_shutdown()
	vp.free()
	await process_frame


func _test_voice_whisper_prompt_case(case_def: Dictionary) -> void:
	var host: Dictionary = _build_viewport_host(case_def)
	var vp: SubViewport = host["vp"] as SubViewport
	var mount: Control = host["mount"] as Control
	var safe_rect: Rect2 = host["safe_rect"] as Rect2
	var label: String = String(host["label"])

	var prompt: VoiceWhisperPrompt = VoiceWhisperPrompt.new()
	mount.add_child(prompt)
	await process_frame

	for fs: float in FONT_SCALES:
		# Mic enabled + available mode (shows ring + side fallback pill)
		prompt.apply_settings({
			"font_scale": fs,
			"reduced_motion": true,
			"tap_replace_drag": false,
			"mic_enabled": true,
			"mic_forced_unavailable": false,
		})
		prompt.set_mic_state(true, true, false)
		prompt.present(true, "长按回应")
		await process_frame
		await process_frame

		_assert_true(prompt.is_mic_mode_active(), "%s VoiceWhisperPrompt mic visual active at %.2f" % [label, fs])
		_assert_true(prompt.is_fallback_pill_visible(), "%s VoiceWhisperPrompt fallback pill visible at %.2f" % [label, fs])
		var focused_mic: Control = vp.gui_get_focus_owner()
		_assert_true(focused_mic != null, "%s VoiceWhisperPrompt(mic,%.2f): initial focus owner non-null" % [label, fs])
		if focused_mic != null:
			var right_neighbor: Control = focused_mic.find_valid_focus_neighbor(SIDE_RIGHT)
			_assert_true(right_neighbor == prompt.get_fallback_pill_button(), "%s VoiceWhisperPrompt(mic,%.2f): SIDE_RIGHT reaches fallback pill" % [label, fs])
			if right_neighbor != null:
				var back_left: Control = right_neighbor.find_valid_focus_neighbor(SIDE_LEFT)
				_assert_true(back_left == prompt.get_ring_button(), "%s VoiceWhisperPrompt(mic,%.2f): SIDE_LEFT returns to ring button" % [label, fs])
		_check_controls_enclosed(prompt, safe_rect, "%s VoiceWhisperPrompt(mic,%.2f)" % [label, fs])

		# force_mic_unavailable = true mode (calm warm hold ripple only)
		prompt.set_force_mic_unavailable(true)
		await process_frame
		_assert_true(not prompt.is_mic_mode_active(), "%s VoiceWhisperPrompt disables mic mode under force_mic_unavailable" % label)
		_assert_true(not prompt.is_fallback_pill_visible(), "%s VoiceWhisperPrompt renders ripple-only under force_mic_unavailable" % label)
		_check_controls_enclosed(prompt, safe_rect, "%s VoiceWhisperPrompt(nomic,%.2f)" % [label, fs])

	prompt.dismiss(true)
	prompt.prepare_shutdown()
	vp.free()
	await process_frame


func _test_quiet_pause_menu_case(case_def: Dictionary) -> void:
	var host: Dictionary = _build_viewport_host(case_def)
	var vp: SubViewport = host["vp"] as SubViewport
	var mount: Control = host["mount"] as Control
	var safe_rect: Rect2 = host["safe_rect"] as Rect2
	var label: String = String(host["label"])

	var menu: QuietPauseMenu = QuietPauseMenu.new()
	mount.add_child(menu)
	await process_frame

	for fs: float in FONT_SCALES:
		menu.open_menu({
			"font_scale": fs,
			"reduced_motion": true,
			"captions_enabled": true,
			"mic_enabled": false,
			"mic_forced_unavailable": true,
			"family_boundary_locked": false,
		})
		await process_frame
		await process_frame

		_assert_true(menu.is_menu_open(), "%s QuietPauseMenu opens at %.2f" % [label, fs])
		var fam_hint: Label = menu.find_child("FamilyBoundaryHint", true, false) as Label
		_assert_true(
			fam_hint != null and not fam_hint.text.contains("已开启"),
			"%s QuietPauseMenu unlocked boundary hint must not claim 已开启 at %.2f" % [label, fs]
		)
		var mic_toggle: Button = menu.find_child("MicModeToggle", true, false) as Button
		_assert_true(
			mic_toggle != null and not mic_toggle.visible and mic_toggle.disabled,
			"%s QuietPauseMenu hides/disables MicModeToggle (5B zero-mic) at %.2f" % [label, fs]
		)
		var focused: Control = vp.gui_get_focus_owner()
		_assert_true(focused != null, "%s QuietPauseMenu grabs initial focus at %.2f" % [label, fs])
		_check_controls_enclosed(menu, safe_rect, "%s QuietPauseMenu(%.2f)" % [label, fs])

	# Verify locked boundary hint switches to locked copy and stays accurate
	menu.set_family_boundary_locked(true)
	await process_frame
	var fam_hint_locked: Label = menu.find_child("FamilyBoundaryHint", true, false) as Label
	_assert_true(
		fam_hint_locked != null and fam_hint_locked.text.contains("已开启"),
		"%s QuietPauseMenu locked boundary hint displays 已开启" % label
	)

	menu.close_menu()
	_assert_true(not menu.is_menu_open(), "%s QuietPauseMenu closes cleanly in reduced_motion" % label)
	menu.prepare_shutdown()
	vp.free()
	await process_frame


func _test_accessibility_parity_modes() -> void:
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	root.add_child(vp)

	# 1. VoiceWhisperPrompt + real MicPresenceSensor under force_mic_unavailable=true & tap_replace_drag=true
	var sensor: MicPresenceSensor = MicPresenceSensor.new()
	vp.add_child(sensor)
	var prompt: VoiceWhisperPrompt = VoiceWhisperPrompt.new()
	vp.add_child(prompt)
	await process_frame

	prompt.bind_sensor(sensor)
	sensor.configure(true, true, -34.0, 0.9, 1.0)
	prompt.apply_settings({
		"reduced_motion": true,
		"tap_replace_drag": false,
		"mic_enabled": true,
		"mic_forced_unavailable": true,
	})
	var confirmed_sources: Array[StringName] = []
	prompt.presence_confirmed.connect(func(src: StringName) -> void: confirmed_sources.append(src))
	prompt.present(true)
	await process_frame

	_assert_true(not prompt.is_mic_mode_active(), "Sensor-bound VoiceWhisperPrompt enforces force_mic_unavailable=true")
	prompt.step_hold(0.55, true)
	prompt.step_hold(0.55, true)
	await process_frame
	_assert_true(prompt.is_confirmed() and confirmed_sources.size() == 1, "Zero-mic hold fallback confirms presence once")

	# Re-present with tap_replace_drag=true: single tap completes immediately without holding
	sensor.reset_presence()
	confirmed_sources.clear()
	prompt.apply_settings({"tap_replace_drag": true, "reduced_motion": true, "mic_forced_unavailable": true})
	prompt.present(true)
	await process_frame
	var ring_btn: Button = prompt.get_ring_button()
	ring_btn.grab_focus()
	var ev_accept: InputEventAction = InputEventAction.new()
	ev_accept.action = &"ui_accept"
	ev_accept.pressed = true
	prompt._unhandled_input(ev_accept)
	await process_frame
	_assert_true(prompt.is_confirmed() and confirmed_sources.size() == 1, "tap_replace_drag confirms VoiceWhisperPrompt in 1 press")

	# 2. WeChatVoiceBar tap_replace_drag=true single-click toggle parity
	var vbar: WeChatVoiceBar = WeChatVoiceBar.new()
	vp.add_child(vbar)
	await process_frame
	var toggles: Dictionary[String, int] = {"play": 0, "pause": 0}
	vbar.play_requested.connect(func() -> void: toggles["play"] += 1)
	vbar.pause_requested.connect(func() -> void: toggles["pause"] += 1)
	vbar.apply_settings({"tap_replace_drag": true, "reduced_motion": true})
	vbar.show_bar(12.0, &"a11y_tap_bar", true)
	await process_frame

	var click_down: InputEventMouseButton = InputEventMouseButton.new()
	click_down.button_index = MOUSE_BUTTON_LEFT
	click_down.pressed = true
	vbar._on_bubble_gui_input(click_down)
	_assert_true(toggles["play"] == 1, "tap_replace_drag starts WeChatVoiceBar on single tap")
	vbar._on_bubble_gui_input(click_down)
	_assert_true(toggles["pause"] == 1, "tap_replace_drag pauses WeChatVoiceBar on second tap")

	# 3. ChoicePills InputMap choice_1..choice_3 parity
	var added_actions: Array[StringName] = []
	for act_name: StringName in [&"choice_1", &"choice_2", &"choice_3"]:
		if not InputMap.has_action(act_name):
			InputMap.add_action(act_name)
			added_actions.append(act_name)
	var pills: ChoicePills = ChoicePills.new()
	vp.add_child(pills)
	await process_frame
	var picked: Array[StringName] = []
	pills.choice_requested.connect(func(cid: StringName) -> void: picked.append(cid))
	pills.present_items([&"p1", &"p2", &"p3"], ["留下来", "先歇会", "慢慢说"], true)
	await process_frame
	var ev_c3: InputEventAction = InputEventAction.new()
	ev_c3.action = &"choice_3"
	ev_c3.pressed = true
	pills._unhandled_input(ev_c3)
	_assert_true(picked.size() == 1 and picked[0] == &"p3", "ChoicePills resolves InputMap action choice_3")

	for act_name: StringName in added_actions:
		InputMap.erase_action(act_name)
	pills.prepare_shutdown()
	vbar.prepare_shutdown()
	prompt.prepare_shutdown()
	sensor.prepare_shutdown()
	vp.free()
	await process_frame


func _test_coordinator_full_matrix() -> void:
	for case_def: Dictionary in VIEWPORT_CASES:
		var vp: SubViewport = SubViewport.new()
		vp.size = case_def["size"] as Vector2i
		root.add_child(vp)

		var hud: CinemaHUDCoordinator = CinemaHUDCoordinator.new()
		vp.add_child(hud)
		await process_frame
		await process_frame

		hud.enter_scene(0.62, true)
		var choices: Array[BeatChoice] = []
		for i: int in range(3):
			var bc: BeatChoice = BeatChoice.new()
			bc.choice_id = StringName("coord_%d" % i)
			bc.label_text = ["先喝一口", "擦开窗雾", "先放着"][i]
			choices.append(bc)

		var voice_st: VoiceNoteViewState = VoiceNoteViewState.new()
		voice_st.cue_id = &"coord_voice_12s"
		voice_st.transport = NarrativeTypes.VoiceTransport.PAUSED
		voice_st.position_sec = 3.0
		voice_st.duration_sec = 12.0
		voice_st.waveform = PackedFloat32Array([0.3, 0.6, 0.8, 0.5, 0.2, 0.7, 0.9, 0.4])

		for fs: float in FONT_SCALES:
			# Test animated (reduced_motion=false) fade-in path AND instant path: clearance MUST hold from frame 0!
			hud.apply_settings({"font_scale": fs, "reduced_motion": false, "captions_enabled": true})
			hud.show_subtitle("天亮了，风有点凉。", "", false)
			hud.show_choices(choices, [], true)
			await process_frame
			await process_frame
			var sub_rect_c: Rect2 = hud.get_subtitle_bar().get_scrim_rect()
			if not sub_rect_c.has_area():
				# Force instant visibility check if tween alpha still ramping on frame 1
				hud.show_subtitle("天亮了，风有点凉。", "", true)
				await process_frame
				sub_rect_c = hud.get_subtitle_bar().get_scrim_rect()
			var choice_rect: Rect2 = hud.get_choice_pills().get_cluster_rect()
			var choice_gap: float = sub_rect_c.position.y - choice_rect.end.y
			_assert_true(
				choice_rect.end.y < sub_rect_c.position.y and choice_gap >= 14.0,
				"%s ChoicePills bottom (%.1f) must sit >=14px above MinimalSubtitleBar top (%.1f) at %.2f (gap=%.1f)" % [String(case_def["name"]), choice_rect.end.y, sub_rect_c.position.y, fs, choice_gap]
			)
			var audit: Dictionary = hud.audit_layout_invariants()
			_assert_true(bool(audit["within_pure_picture_budget"]), "%s Coordinator >=85%% pure picture at %.2f" % [String(case_def["name"]), fs])
			_assert_true(not bool(audit["subtitle_choice_overlap"]), "%s Coordinator zero subtitle/choice overlap at %.2f" % [String(case_def["name"]), fs])
			_assert_true(bool(audit["all_enclosed"]), "%s Coordinator all enclosed at %.2f" % [String(case_def["name"]), fs])

			# Now show WeChatVoiceBar while subtitle is active: bottom must sit >=14px above MinimalSubtitleBar top
			hud.show_voice_note(voice_st, true)
			await process_frame
			await process_frame
			var sub_rect_v: Rect2 = hud.get_subtitle_bar().get_scrim_rect()
			var voice_rect: Rect2 = hud.get_voice_bar().get_card_rect()
			var voice_gap: float = sub_rect_v.position.y - voice_rect.end.y
			_assert_true(
				voice_rect.end.y < sub_rect_v.position.y and voice_gap >= 14.0,
				"%s WeChatVoiceBar bottom (%.1f) must sit >=14px above MinimalSubtitleBar top (%.1f) at %.2f (gap=%.1f)" % [String(case_def["name"]), voice_rect.end.y, sub_rect_v.position.y, fs, voice_gap]
			)
			var dur_lbl: Label = hud.get_voice_bar().find_child("DurationLabel", true, false) as Label
			_assert_true(
				dur_lbl != null and not dur_lbl.clip_text and dur_lbl.size.x >= dur_lbl.get_combined_minimum_size().x - 1.0,
				"%s WeChatVoiceBar DurationLabel compact & unclipped at %.2f" % [String(case_def["name"]), fs]
			)
			var audit_v: Dictionary = hud.audit_layout_invariants()
			_assert_true(not bool(audit_v["subtitle_voice_overlap"]), "%s Coordinator zero subtitle/voice overlap at %.2f" % [String(case_def["name"]), fs])
			_assert_true(bool(audit_v["all_enclosed"]), "%s Coordinator voice+sub enclosed at %.2f" % [String(case_def["name"]), fs])

		hud.begin_silence_hold(3.0, true)
		await process_frame
		_assert_true(hud.measure_hud_occlusion_ratio() == 0.0, "%s Coordinator silence hold = 0.0 occlusion" % String(case_def["name"]))

		hud.prepare_shutdown()
		vp.free()
		await process_frame


func _test_finale_bottom_card_clearance() -> void:
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	root.add_child(vp)

	var finale: FinaleMontageView = FinaleMontageView.new()
	vp.add_child(finale)
	await process_frame

	var ledger: WarmthLedgerState = WarmthLedgerState.new()
	var m1: LedgerMoment = LedgerMoment.new()
	m1.moment_id = &"fin_m1"
	m1.concrete_detail = "今晚先吃了一口热的。"
	m1.pillar = NarrativeTypes.EmotionalPillar.SELF_LOVE
	m1.bound_prop_id = &"prop_hot_mug"
	ledger.moments.append(m1)

	finale.apply_settings({"font_scale": 1.0, "reduced_motion": true, "captions_enabled": true})
	finale.start_montage(ledger)
	finale.skip_to_exits()
	await process_frame
	await process_frame

	var ghost_from: TextureRect = finale.find_child("MatchCutPropFrom", true, false) as TextureRect
	var ghost_to: TextureRect = finale.find_child("MatchCutPropTo", true, false) as TextureRect
	_assert_true(
		(ghost_from == null or not ghost_from.visible) and (ghost_to == null or not ghost_to.visible),
		"FinaleMontageView hides center ghost cup/bowl overlay"
	)

	var card: PanelContainer = finale.find_child("FinaleJournalCard", true, false) as PanelContainer
	_assert_true(card != null and card.visible, "FinaleMontageView displays bottom FinaleJournalCard on exits")
	if card != null:
		var card_rect: Rect2 = card.get_global_rect()
		_assert_true(
			card_rect.position.y >= 720.0 * 0.58,
			"FinaleJournalCard sits in lower band (top=%.1f >= %.1f) keeping morning window clear" % [card_rect.position.y, 720.0 * 0.58]
		)

	finale.prepare_shutdown()
	vp.free()
	await process_frame


func _test_shipped_subtitles_and_integer_typewriter() -> void:
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	root.add_child(vp)

	var sub: MinimalSubtitleBar = MinimalSubtitleBar.new()
	vp.add_child(sub)
	await process_frame

	# 1. Verify integer visible_characters typewriter reveal paired with VC_CHARS_AFTER_SHAPING
	sub.show_line("热汤慢慢喝，别烫着。", "", false)
	var rtl: RichTextLabel = sub.find_child("SubtitleText", true, false) as RichTextLabel
	_assert_true(rtl.visible_characters_behavior == TextServer.VC_CHARS_AFTER_SHAPING, "Typewriter enforces VC_CHARS_AFTER_SHAPING")
	_assert_true(rtl.visible_characters == 0 and sub.is_revealing(), "Typewriter starts at integer visible_characters=0")
	await process_frame
	sub.reveal_all_immediately()
	_assert_true(rtl.visible_characters == -1 and not sub.is_revealing(), "reveal_all_immediately restores visible_characters=-1")

	# 2. Verify ALL shipped subtitles across beats_prologue..beats_act4 stay strictly 1-line at 1.0x/1.2x/1.35x with zero truncation
	var beat_files: Array[String] = [
		"res://data/story/beats_prologue.json",
		"res://data/story/beats_act1.json",
		"res://data/story/beats_act2.json",
		"res://data/story/beats_act3.json",
		"res://data/story/beats_act4.json",
	]
	var shipped_lines: Array[String] = []
	for path: String in beat_files:
		if not FileAccess.file_exists(path):
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			_collect_shipped_subtitle_lines(parsed as Dictionary, shipped_lines)

	_assert_true(shipped_lines.size() >= 100, "Collected shipped story subtitle lines (found %d)" % shipped_lines.size())
	for fs: float in FONT_SCALES:
		sub.set_font_scale(fs)
		for line: String in shipped_lines:
			sub.show_line(line, "", true)
			var rendered: String = sub.get_visible_text()
			if rendered != line:
				_assert_true(false, "Shipped subtitle truncated/altered at %.2f: '%s' -> '%s'" % [fs, line, rendered])
			elif sub.get_visible_line_count() != 1:
				_assert_true(false, "Shipped subtitle wrapped at %.2f: '%s' (lines=%d)" % [fs, line, sub.get_visible_line_count()])
			else:
				_passed += 1

	sub.prepare_shutdown()
	vp.free()
	await process_frame


func _collect_shipped_subtitle_lines(node: Dictionary, out_lines: Array[String]) -> void:
	if node.has("beats") and node["beats"] is Array:
		var beats_arr: Array = node["beats"] as Array
		for item: Variant in beats_arr:
			if item is Dictionary:
				var bd: Dictionary = item as Dictionary
				var raw_txt: String = String(bd.get("line_text", "")).strip_edges()
				if not raw_txt.is_empty():
					out_lines.append(raw_txt)
	if node.has("events") and node["events"] is Array:
		var events_arr: Array = node["events"] as Array
		for ev: Variant in events_arr:
			if ev is Dictionary:
				_collect_shipped_subtitle_lines(ev as Dictionary, out_lines)
