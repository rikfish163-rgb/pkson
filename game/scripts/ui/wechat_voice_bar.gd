class_name WeChatVoiceBar
extends Control

## Authentic warm contemporary Chinese WeChat-inspired cinema voice message bubble.
## Supports press-and-hold to listen (release to pause, incl. 0:03 hesitation pauses)
## AND quick tap-toggle / keyboard accessibility parity, replay icon button,
## live animated waveform bars driven by VoiceNotePlayer, and duration label (e.g. 12").
## Pure view + intent signals: never owns AudioStreamPlayer or narrative progression.

signal play_requested()
signal pause_requested()
signal resume_requested()
signal replay_requested()
signal hold_requested(position_sec: float)

const FONT_PATH: String = "res://assets/fonts/lxgw_wenkai.ttf"
const BASE_FONT_SIZE: int = 19
const HOLD_THRESHOLD_SEC: float = 0.24
const DEFAULT_HESITATION_PAUSE_SEC: float = 3.0
const WAVEFORM_BAR_COUNT: int = 24

const COLOR_BUBBLE_BG: Color = Color(0.914, 0.933, 0.878, 0.96)
const COLOR_BUBBLE_ACTIVE_BG: Color = Color(0.945, 0.957, 0.906, 0.98)
const COLOR_BUBBLE_BORDER: Color = Color(0.675, 0.690, 0.596, 0.82)
const COLOR_BRASS_RIM: Color = Color(0.745, 0.506, 0.243, 1.0)
const COLOR_INK_DARK: Color = Color(0.227, 0.180, 0.141, 1.0)
const COLOR_INK_MUTED: Color = Color(0.435, 0.369, 0.306, 1.0)
const COLOR_UNREAD_DOT: Color = Color(0.761, 0.400, 0.278, 1.0)
const COLOR_REPLAY_BG: Color = Color(0.965, 0.945, 0.898, 0.94)
const COLOR_REPLAY_HOVER: Color = Color(0.992, 0.976, 0.941, 0.99)
const COLOR_SENDER_AVATAR_BG: Color = Color(0.910, 0.847, 0.749, 0.98)
const COLOR_SENDER_AVATAR_BORDER: Color = Color(0.706, 0.608, 0.486, 0.78)
const COLOR_SENDER_PILL_BG: Color = Color(0.965, 0.945, 0.898, 0.88)

var _built: bool = false
var _font: Font = null
var _font_scale: float = 1.0
var _reduced_motion: bool = false
var _tap_replace_drag: bool = false
var _cue_id: StringName = &""
var _sender_name: String = ""
var _sender_badge_char: String = "声"
var _transport: NarrativeTypes.VoiceTransport = NarrativeTypes.VoiceTransport.IDLE
var _position_sec: float = 0.0
var _duration_sec: float = 12.0
var _waveform: PackedFloat32Array = PackedFloat32Array()
var _unread: bool = true
var _hesitation_mark_sec: float = DEFAULT_HESITATION_PAUSE_SEC
var _bottom_clearance_px: float = 102.0
var _unread_pulse_phase: float = 0.0

var _pointer_held: bool = false
var _was_playing_at_press: bool = false
var _press_elapsed_sec: float = 0.0
var _anim_phase: float = 0.0
var _fade_tween: Tween = null
var _bound_player: Node = null
var _bound_wire_commands: bool = false

var _anchor_margin: MarginContainer = null
var _card_row: HBoxContainer = null
var _avatar_frame: PanelContainer = null
var _avatar_label: Label = null
var _sender_label: Label = null
var _tail_node: _BubbleTail = null
var _bubble_button: Button = null
var _speaker_glyph: _WeChatSpeakerGlyph = null
var _waveform_canvas: _WaveformCanvas = null
var _duration_label: Label = null
var _unread_dot: _UnreadDot = null
var _replay_button: Button = null
var _replay_icon: _ReplayGlyphIcon = null


func _ready() -> void:
	ensure_layout()
	add_to_group(&"qa_voice")
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)
	_apply_safe_area.call_deferred()
	visible = false


func _process(delta: float) -> void:
	if not _built or not visible:
		return
	if _pointer_held:
		_press_elapsed_sec += delta
	if _unread and _unread_dot != null:
		_unread_pulse_phase += delta
		_unread_dot.set_pulse(_unread_pulse_phase, _reduced_motion)
	if _transport == NarrativeTypes.VoiceTransport.PLAYING:
		_anim_phase += delta
		_speaker_glyph.set_phase(_anim_phase)
		_waveform_canvas.set_phase(_anim_phase)


func ensure_layout() -> void:
	if _built:
		return
	_built = true
	name = "WeChatVoiceBar"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_font()
	_build_tree()
	_update_typography()
	_sync_visuals()
	_hide_immediately()


func render(state: VoiceNoteViewState, reduced_motion: bool = false) -> void:
	ensure_layout()
	_reduced_motion = reduced_motion
	if state == null:
		hide_bar(reduced_motion)
		return
	update_playback(
		state.transport,
		state.position_sec,
		state.duration_sec,
		state.waveform,
		state.cue_id
	)
	if not visible:
		_reveal_bar(reduced_motion)


func render_dict(state_dict: Dictionary, reduced_motion: bool = false) -> void:
	ensure_layout()
	_reduced_motion = reduced_motion
	var transport_int: int = int(state_dict.get("transport", int(NarrativeTypes.VoiceTransport.IDLE)))
	var clamped_transport: int = clampi(transport_int, 0, int(NarrativeTypes.VoiceTransport.FINISHED))
	var pos_sec: float = float(state_dict.get("position_sec", state_dict.get("playback_position", 0.0)))
	var dur_sec: float = float(state_dict.get("duration_sec", state_dict.get("duration", 12.0)))
	var wf_raw: Variant = state_dict.get("waveform", PackedFloat32Array())
	var wf: PackedFloat32Array = _coerce_waveform(wf_raw)
	var cue_name: StringName = StringName(String(state_dict.get("cue_id", "")))
	if state_dict.has("sender_name"):
		set_sender_name(String(state_dict.get("sender_name", "")))
	elif state_dict.has("speaker"):
		set_sender_name(String(state_dict.get("speaker", "")))
	update_playback(clamped_transport as NarrativeTypes.VoiceTransport, pos_sec, dur_sec, wf, cue_name)
	if not visible:
		_reveal_bar(reduced_motion)


func update_playback(
	transport: NarrativeTypes.VoiceTransport,
	position_sec: float,
	duration_sec: float,
	waveform: PackedFloat32Array = PackedFloat32Array(),
	cue_id: StringName = &""
) -> void:
	ensure_layout()
	if cue_id != &"" and cue_id != _cue_id:
		_cue_id = cue_id
		_unread = true
		_infer_sender_from_cue(cue_id)
	_transport = transport
	_duration_sec = maxf(1.0, duration_sec)
	_position_sec = clampf(position_sec, 0.0, _duration_sec)
	_waveform = waveform
	if _transport == NarrativeTypes.VoiceTransport.PLAYING or _transport == NarrativeTypes.VoiceTransport.FINISHED:
		_unread = false
	_sync_visuals()


func show_bar(duration_sec: float = 12.0, cue_id: StringName = &"", reduced_motion: bool = false) -> void:
	ensure_layout()
	_reduced_motion = reduced_motion
	_cue_id = cue_id
	_infer_sender_from_cue(cue_id)
	_duration_sec = maxf(1.0, duration_sec)
	_position_sec = 0.0
	_transport = NarrativeTypes.VoiceTransport.IDLE
	_unread = true
	_waveform = PackedFloat32Array()
	_sync_visuals()
	_reveal_bar(reduced_motion)


func hide_bar(reduced_motion: bool = false) -> void:
	ensure_layout()
	_reduced_motion = reduced_motion
	_pointer_held = false
	_kill_fade_tween()
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED

	if not visible:
		return

	if _reduced_motion or not is_inside_tree():
		_hide_immediately()
		return

	_fade_tween = create_tween()
	_fade_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	_fade_tween.tween_property(self, "modulate:a", 0.0, 0.22)
	_fade_tween.tween_callback(_hide_immediately)


func pause_at_position(position_sec: float = DEFAULT_HESITATION_PAUSE_SEC) -> void:
	ensure_layout()
	var target: float = clampf(position_sec, 0.0, _duration_sec)
	_position_sec = target
	_transport = NarrativeTypes.VoiceTransport.PAUSED
	_unread = false
	_sync_visuals()
	pause_requested.emit()
	hold_requested.emit(target)


func bind_voice_note_player(player: Node, wire_transport_commands: bool = false) -> void:
	ensure_layout()
	unbind_voice_note_player()
	if player == null:
		return
	_bound_player = player
	_bound_wire_commands = wire_transport_commands

	if player.has_signal(&"state_changed"):
		if not player.is_connected(&"state_changed", _on_bound_player_state_changed):
			player.connect(&"state_changed", _on_bound_player_state_changed)
	if player.has_signal(&"waveform_updated"):
		if not player.is_connected(&"waveform_updated", _on_bound_waveform_updated):
			player.connect(&"waveform_updated", _on_bound_waveform_updated)

	if wire_transport_commands:
		if not play_requested.is_connected(_forward_play_to_player):
			play_requested.connect(_forward_play_to_player)
		if not pause_requested.is_connected(_forward_pause_to_player):
			pause_requested.connect(_forward_pause_to_player)
		if not resume_requested.is_connected(_forward_resume_to_player):
			resume_requested.connect(_forward_resume_to_player)
		if not replay_requested.is_connected(_forward_replay_to_player):
			replay_requested.connect(_forward_replay_to_player)
		if not hold_requested.is_connected(_forward_hold_to_player):
			hold_requested.connect(_forward_hold_to_player)

	# Sync initial state & hesitation mark once on connect (signals do not replay)
	var raw_hesitation: Variant = player.get(&"hesitation_pause_sec")
	if raw_hesitation is float or raw_hesitation is int:
		var mark_sec: float = float(raw_hesitation)
		if mark_sec > 0.0:
			set_hesitation_mark_sec(mark_sec)
	if player.has_method(&"state"):
		var initial_state: Variant = player.call(&"state")
		_on_bound_player_state_changed(initial_state)


func unbind_voice_note_player() -> void:
	if _bound_player != null and is_instance_valid(_bound_player):
		if _bound_player.has_signal(&"state_changed") and _bound_player.is_connected(&"state_changed", _on_bound_player_state_changed):
			_bound_player.disconnect(&"state_changed", _on_bound_player_state_changed)
		if _bound_player.has_signal(&"waveform_updated") and _bound_player.is_connected(&"waveform_updated", _on_bound_waveform_updated):
			_bound_player.disconnect(&"waveform_updated", _on_bound_waveform_updated)
	if _bound_wire_commands:
		if play_requested.is_connected(_forward_play_to_player):
			play_requested.disconnect(_forward_play_to_player)
		if pause_requested.is_connected(_forward_pause_to_player):
			pause_requested.disconnect(_forward_pause_to_player)
		if resume_requested.is_connected(_forward_resume_to_player):
			resume_requested.disconnect(_forward_resume_to_player)
		if replay_requested.is_connected(_forward_replay_to_player):
			replay_requested.disconnect(_forward_replay_to_player)
		if hold_requested.is_connected(_forward_hold_to_player):
			hold_requested.disconnect(_forward_hold_to_player)
	_bound_player = null
	_bound_wire_commands = false


func set_tap_replace_drag(enabled: bool) -> void:
	_tap_replace_drag = enabled


func set_font_scale(scale: float) -> void:
	_font_scale = clampf(scale, 1.0, 1.35)
	if _built:
		_update_typography()


func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled
	if _built:
		_sync_visuals()


func apply_settings(snapshot: Dictionary) -> void:
	ensure_layout()
	if snapshot.has("font_scale"):
		set_font_scale(float(snapshot.get("font_scale", 1.0)))
	if snapshot.has("reduced_motion"):
		set_reduced_motion(bool(snapshot.get("reduced_motion", false)))
	if snapshot.has("tap_replace_drag"):
		set_tap_replace_drag(bool(snapshot.get("tap_replace_drag", false)))


func focus_voice_bubble() -> void:
	if _built and visible and is_inside_tree():
		_bubble_button.grab_focus()


func set_sender_name(sender_name: String, badge_char: String = "") -> void:
	_sender_name = sender_name.strip_edges()
	if not badge_char.strip_edges().is_empty():
		_sender_badge_char = badge_char.strip_edges().substr(0, 1)
	elif not _sender_name.is_empty():
		_sender_badge_char = _sender_name.substr(0, 1)
	else:
		_sender_badge_char = "声"
	if _built:
		_sync_visuals()


func get_sender_name() -> String:
	return _sender_name if not _sender_name.is_empty() else "语音留言"


func _infer_sender_from_cue(cue_id: StringName) -> void:
	var key: String = String(cue_id).to_lower()
	if key.contains("chen"):
		_sender_name = "阿婆"
		_sender_badge_char = "陈"
	elif key.contains("zhen"):
		_sender_name = "阿珍"
		_sender_badge_char = "珍"
	elif key.contains("zhou"):
		_sender_name = "老周"
		_sender_badge_char = "周"
	elif key.contains("qiao"):
		_sender_name = "乔"
		_sender_badge_char = "乔"
	elif key.contains("gu"):
		_sender_name = "顾"
		_sender_badge_char = "顾"
	elif key.contains("self"):
		_sender_name = "自己"
		_sender_badge_char = "我"
	else:
		_sender_name = "语音留言"
		_sender_badge_char = "声"


func get_duration_text() -> String:
	if not _built:
		return ""
	return _duration_label.text


func get_transport() -> NarrativeTypes.VoiceTransport:
	return _transport


func get_waveform_bars() -> PackedFloat32Array:
	if not _built:
		return PackedFloat32Array()
	return _waveform_canvas.get_bars()


func set_hesitation_mark_sec(mark_sec: float) -> void:
	_hesitation_mark_sec = maxf(0.0, mark_sec)
	if _built:
		_sync_visuals()


func get_hesitation_mark_sec() -> float:
	return _hesitation_mark_sec


func set_bottom_clearance_px(clearance_px: float) -> void:
	_bottom_clearance_px = clampf(clearance_px, 44.0, 260.0)
	if not _built or _anchor_margin == null:
		return
	var band_h: float = roundi(84.0 * lerpf(1.0, _font_scale, 0.35))
	_anchor_margin.offset_bottom = -_bottom_clearance_px
	_anchor_margin.offset_top = -(_bottom_clearance_px + band_h)


func get_card_rect() -> Rect2:
	if not _built or not visible or _card_row == null:
		return Rect2()
	return _card_row.get_global_rect()


func prepare_shutdown() -> void:
	_kill_fade_tween()
	unbind_voice_note_player()


func _load_font() -> void:
	if ResourceLoader.exists(FONT_PATH):
		var res: Resource = load(FONT_PATH)
		if res is Font:
			_font = res as Font


func _build_tree() -> void:
	_anchor_margin = MarginContainer.new()
	_anchor_margin.name = "VoiceBarMargin"
	_anchor_margin.anchor_left = 0.0
	_anchor_margin.anchor_top = 1.0
	_anchor_margin.anchor_right = 1.0
	_anchor_margin.anchor_bottom = 1.0
	_anchor_margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_anchor_margin.offset_left = 0.0
	_anchor_margin.offset_top = -182.0
	_anchor_margin.offset_right = 0.0
	_anchor_margin.offset_bottom = -102.0
	_anchor_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor_margin.add_theme_constant_override("margin_left", 40)
	_anchor_margin.add_theme_constant_override("margin_right", 40)
	add_child(_anchor_margin)

	var center_wrapper: HBoxContainer = HBoxContainer.new()
	center_wrapper.name = "CenterWrapper"
	center_wrapper.alignment = BoxContainer.ALIGNMENT_CENTER
	center_wrapper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_wrapper.size_flags_vertical = Control.SIZE_SHRINK_END
	center_wrapper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor_margin.add_child(center_wrapper)

	_card_row = HBoxContainer.new()
	_card_row.name = "VoiceBubbleRow"
	_card_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_card_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_card_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_row.add_theme_constant_override("separation", 8)
	center_wrapper.add_child(_card_row)

	# Minimal warm rounded avatar badge beside sender bubble
	_avatar_frame = PanelContainer.new()
	_avatar_frame.name = "SenderAvatarBadge"
	_avatar_frame.custom_minimum_size = Vector2(40.0, 40.0)
	_avatar_frame.size_flags_vertical = Control.SIZE_SHRINK_END
	_avatar_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var avatar_sb: StyleBoxFlat = StyleBoxFlat.new()
	avatar_sb.bg_color = COLOR_SENDER_AVATAR_BG
	avatar_sb.border_color = COLOR_SENDER_AVATAR_BORDER
	avatar_sb.set_border_width_all(1)
	avatar_sb.set_corner_radius_all(12)
	avatar_sb.shadow_color = Color(0.160, 0.118, 0.078, 0.14)
	avatar_sb.shadow_size = 5
	avatar_sb.shadow_offset = Vector2(0.0, 2.0)
	_avatar_frame.add_theme_stylebox_override("panel", avatar_sb)
	_card_row.add_child(_avatar_frame)

	_avatar_label = Label.new()
	_avatar_label.name = "SenderAvatarInitial"
	_avatar_label.text = _sender_badge_char
	_avatar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_avatar_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_avatar_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_avatar_label.add_theme_color_override("font_color", COLOR_INK_DARK)
	_avatar_frame.add_child(_avatar_label)

	# Compact vertical column: tiny sender name tag + bubble with left-pointing speech tail
	var sender_col: VBoxContainer = VBoxContainer.new()
	sender_col.name = "SenderBubbleColumn"
	sender_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sender_col.add_theme_constant_override("separation", 3)
	_card_row.add_child(sender_col)

	var sender_row: HBoxContainer = HBoxContainer.new()
	sender_row.name = "SenderMetaRow"
	sender_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sender_row.add_theme_constant_override("separation", 6)
	sender_col.add_child(sender_row)

	var sender_lead: Control = Control.new()
	sender_lead.custom_minimum_size = Vector2(9.0, 0.0)
	sender_lead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sender_row.add_child(sender_lead)

	var sender_pill: PanelContainer = PanelContainer.new()
	sender_pill.name = "SenderNameTag"
	sender_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sp_sb: StyleBoxFlat = StyleBoxFlat.new()
	sp_sb.bg_color = COLOR_SENDER_PILL_BG
	sp_sb.border_color = Color(0.675, 0.596, 0.490, 0.42)
	sp_sb.set_border_width_all(1)
	sp_sb.set_corner_radius_all(6)
	sp_sb.content_margin_left = 6.0
	sp_sb.content_margin_right = 6.0
	sp_sb.content_margin_top = 1.0
	sp_sb.content_margin_bottom = 1.0
	sender_pill.add_theme_stylebox_override("panel", sp_sb)
	sender_row.add_child(sender_pill)

	_sender_label = Label.new()
	_sender_label.name = "SenderNameLabel"
	_sender_label.text = get_sender_name()
	_sender_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sender_label.add_theme_color_override("font_color", COLOR_INK_MUTED)
	sender_pill.add_child(_sender_label)

	# Bubble group with authentic left-pointing speech tail
	var bubble_group: HBoxContainer = HBoxContainer.new()
	bubble_group.name = "BubbleGroup"
	bubble_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble_group.add_theme_constant_override("separation", 0)
	sender_col.add_child(bubble_group)

	_tail_node = _BubbleTail.new()
	_tail_node.name = "SpeechTail"
	_tail_node.custom_minimum_size = Vector2(9.0, 48.0)
	_tail_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble_group.add_child(_tail_node)

	_bubble_button = Button.new()
	_bubble_button.name = "VoiceBubbleButton"
	_bubble_button.focus_mode = Control.FOCUS_ALL
	_bubble_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_bubble_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_bubble_button.custom_minimum_size = Vector2(180.0, 48.0)
	_bubble_button.tooltip_text = "按住或轻点收听语音"
	_bubble_button.add_theme_stylebox_override("normal", _create_bubble_style(false, false))
	_bubble_button.add_theme_stylebox_override("hover", _create_bubble_style(true, false))
	_bubble_button.add_theme_stylebox_override("pressed", _create_bubble_style(true, true))
	_bubble_button.add_theme_stylebox_override("focus", _create_bubble_style(true, true))
	_bubble_button.gui_input.connect(_on_bubble_gui_input)
	_bubble_button.focus_entered.connect(_on_bubble_visual_state_changed)
	_bubble_button.focus_exited.connect(_on_bubble_visual_state_changed)
	_bubble_button.mouse_entered.connect(_on_bubble_visual_state_changed)
	_bubble_button.mouse_exited.connect(_on_bubble_visual_state_changed)
	_bubble_button.add_to_group(&"qa_voice")
	bubble_group.add_child(_bubble_button)

	var bubble_margin: MarginContainer = MarginContainer.new()
	bubble_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bubble_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble_margin.add_theme_constant_override("margin_left", 14)
	bubble_margin.add_theme_constant_override("margin_right", 14)
	bubble_margin.add_theme_constant_override("margin_top", 7)
	bubble_margin.add_theme_constant_override("margin_bottom", 7)
	_bubble_button.add_child(bubble_margin)

	var inner_row: HBoxContainer = HBoxContainer.new()
	inner_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner_row.alignment = BoxContainer.ALIGNMENT_CENTER
	inner_row.add_theme_constant_override("separation", 10)
	bubble_margin.add_child(inner_row)

	_speaker_glyph = _WeChatSpeakerGlyph.new()
	_speaker_glyph.name = "SpeakerGlyph"
	_speaker_glyph.custom_minimum_size = Vector2(22.0, 22.0)
	_speaker_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner_row.add_child(_speaker_glyph)

	_waveform_canvas = _WaveformCanvas.new()
	_waveform_canvas.name = "WaveformCanvas"
	_waveform_canvas.custom_minimum_size = Vector2(118.0, 26.0)
	_waveform_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_waveform_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner_row.add_child(_waveform_canvas)

	_duration_label = Label.new()
	_duration_label.name = "DurationLabel"
	_duration_label.text = "12\""
	_duration_label.clip_text = false
	_duration_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_duration_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_duration_label.custom_minimum_size = Vector2(0.0, 22.0)
	_duration_label.size_flags_horizontal = Control.SIZE_SHRINK_END
	_duration_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_duration_label.add_theme_color_override("font_color", COLOR_INK_DARK)
	inner_row.add_child(_duration_label)

	_unread_dot = _UnreadDot.new()
	_unread_dot.name = "UnreadDot"
	_unread_dot.custom_minimum_size = Vector2(14.0, 14.0)
	_unread_dot.size_flags_vertical = Control.SIZE_SHRINK_END
	_unread_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_row.add_child(_unread_dot)

	# Quiet circular replay button beside the voice bubble
	_replay_button = Button.new()
	_replay_button.name = "ReplayButton"
	_replay_button.focus_mode = Control.FOCUS_ALL
	_replay_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_replay_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_replay_button.custom_minimum_size = Vector2(40.0, 40.0)
	_replay_button.size_flags_vertical = Control.SIZE_SHRINK_END
	_replay_button.tooltip_text = "重听语音"
	_replay_button.add_theme_stylebox_override("normal", _create_replay_style(false))
	_replay_button.add_theme_stylebox_override("hover", _create_replay_style(true))
	_replay_button.add_theme_stylebox_override("pressed", _create_replay_style(true))
	_replay_button.add_theme_stylebox_override("focus", _create_replay_style(true))
	_replay_button.pressed.connect(_on_replay_pressed)
	_replay_button.mouse_entered.connect(_sync_replay_icon_color)
	_replay_button.mouse_exited.connect(_sync_replay_icon_color)
	_replay_button.focus_entered.connect(_sync_replay_icon_color)
	_replay_button.focus_exited.connect(_sync_replay_icon_color)
	_replay_button.add_to_group(&"qa_voice")
	_card_row.add_child(_replay_button)

	_replay_icon = _ReplayGlyphIcon.new()
	_replay_icon.name = "ReplayGlyph"
	_replay_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_replay_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_replay_button.add_child(_replay_icon)

	var bubble_path: NodePath = _bubble_button.get_path()
	var replay_path: NodePath = _replay_button.get_path()
	_bubble_button.focus_neighbor_right = replay_path
	_bubble_button.focus_neighbor_left = replay_path
	_replay_button.focus_neighbor_left = bubble_path
	_replay_button.focus_neighbor_right = bubble_path


func _create_bubble_style(highlighted: bool, focused: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = COLOR_BUBBLE_ACTIVE_BG if highlighted else COLOR_BUBBLE_BG
	sb.border_color = COLOR_BRASS_RIM if focused else COLOR_BUBBLE_BORDER
	sb.set_border_width_all(2 if focused else 1)
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 14
	sb.corner_radius_bottom_right = 14
	sb.corner_radius_bottom_left = 14
	sb.shadow_color = Color(0.160, 0.118, 0.078, 0.16)
	sb.shadow_size = 7
	sb.shadow_offset = Vector2(0.0, 2.0)
	return sb


func _create_replay_style(highlighted: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = COLOR_REPLAY_HOVER if highlighted else COLOR_REPLAY_BG
	sb.border_color = COLOR_BRASS_RIM if highlighted else Color(0.659, 0.569, 0.459, 0.62)
	sb.set_border_width_all(2 if highlighted else 1)
	sb.set_corner_radius_all(20)
	sb.shadow_color = Color(0.160, 0.118, 0.078, 0.14)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0.0, 2.0)
	return sb


func _on_bubble_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_handle_pointer_down()
		else:
			_handle_pointer_up()
		_bubble_button.accept_event()
	elif event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed:
			_handle_pointer_down()
		else:
			_handle_pointer_up()
		_bubble_button.accept_event()
	elif InputMap.has_action(&"voice_hold") and event.is_action(&"voice_hold"):
		if event.is_action_pressed(&"voice_hold", false, true):
			_handle_pointer_down()
			_bubble_button.accept_event()
		elif event.is_action_released(&"voice_hold", true):
			_handle_pointer_up()
			_bubble_button.accept_event()
	elif event.is_action_pressed(&"ui_accept", false, true) or (InputMap.has_action(&"interact") and event.is_action_pressed(&"interact", false, true)):
		_toggle_playback_state()
		_bubble_button.accept_event()


func _handle_pointer_down() -> void:
	_bubble_button.grab_focus()
	if _tap_replace_drag:
		_toggle_playback_state()
		return
	_pointer_held = true
	_press_elapsed_sec = 0.0
	_was_playing_at_press = (_transport == NarrativeTypes.VoiceTransport.PLAYING)
	if not _was_playing_at_press:
		_request_start_or_resume()


func _handle_pointer_up() -> void:
	if _tap_replace_drag or not _pointer_held:
		return
	var held_duration: float = _press_elapsed_sec
	_pointer_held = false
	_press_elapsed_sec = 0.0

	if held_duration >= HOLD_THRESHOLD_SEC:
		# Authentic press-hold-to-listen, release-to-pause (incl. 0:03 hesitation pauses)
		if _transport == NarrativeTypes.VoiceTransport.PLAYING:
			_transport = NarrativeTypes.VoiceTransport.PAUSED
			_sync_visuals()
			pause_requested.emit()
			hold_requested.emit(_position_sec)
	else:
		# Quick tap: tap-toggle parity
		if _was_playing_at_press:
			_transport = NarrativeTypes.VoiceTransport.PAUSED
			_sync_visuals()
			pause_requested.emit()
			hold_requested.emit(_position_sec)


func _toggle_playback_state() -> void:
	if _transport == NarrativeTypes.VoiceTransport.PLAYING:
		_transport = NarrativeTypes.VoiceTransport.PAUSED
		_sync_visuals()
		pause_requested.emit()
		hold_requested.emit(_position_sec)
	else:
		_request_start_or_resume()


func _request_start_or_resume() -> void:
	_unread = false
	if _transport == NarrativeTypes.VoiceTransport.PAUSED:
		_transport = NarrativeTypes.VoiceTransport.PLAYING
		_sync_visuals()
		resume_requested.emit()
	elif _transport == NarrativeTypes.VoiceTransport.FINISHED:
		_position_sec = 0.0
		_transport = NarrativeTypes.VoiceTransport.PLAYING
		_sync_visuals()
		replay_requested.emit()
	else:
		_transport = NarrativeTypes.VoiceTransport.PLAYING
		_sync_visuals()
		play_requested.emit()


func _on_replay_pressed() -> void:
	_unread = false
	_position_sec = 0.0
	_transport = NarrativeTypes.VoiceTransport.PLAYING
	_sync_visuals()
	replay_requested.emit()


func _on_bubble_visual_state_changed() -> void:
	if not _built:
		return
	var active: bool = _bubble_button.has_focus() or _bubble_button.is_hovered()
	_tail_node.set_highlighted(active)


func _sync_replay_icon_color() -> void:
	if not _built:
		return
	var active: bool = _replay_button.has_focus() or _replay_button.is_hovered()
	_replay_icon.set_dark_ink(active)


func _sync_visuals() -> void:
	if not _built:
		return
	var is_playing: bool = (_transport == NarrativeTypes.VoiceTransport.PLAYING)
	var is_paused: bool = (_transport == NarrativeTypes.VoiceTransport.PAUSED)
	var progress: float = clampf(_position_sec / maxf(0.1, _duration_sec), 0.0, 1.0)

	var mark_norm: float = -1.0
	if _hesitation_mark_sec > 0.0 and _hesitation_mark_sec < _duration_sec:
		mark_norm = clampf(_hesitation_mark_sec / maxf(0.1, _duration_sec), 0.02, 0.98)
	var at_hesitation_pause: bool = is_paused and mark_norm > 0.0 and absf(_position_sec - _hesitation_mark_sec) <= 0.35

	_speaker_glyph.set_state(is_playing, is_paused, _reduced_motion)
	_waveform_canvas.update_data(_waveform, is_playing, is_paused, progress, _reduced_motion, mark_norm, at_hesitation_pause)
	_duration_label.text = _format_duration_label()
	if _avatar_label != null:
		_avatar_label.text = _sender_badge_char
	if _sender_label != null:
		_sender_label.text = get_sender_name()
	_unread_dot.visible = _unread
	_unread_dot.set_pulse(_unread_pulse_phase, _reduced_motion)
	_sync_replay_icon_color()

	var wf_width: float = clampf(104.0 + _duration_sec * 3.2, 114.0, 164.0) * lerpf(1.0, _font_scale, 0.25)
	_waveform_canvas.custom_minimum_size = Vector2(wf_width, 26.0)
	var font_size: int = roundi(float(BASE_FONT_SIZE) * _font_scale)
	var measure_font: Font = _font if _font != null else ThemeDB.fallback_font
	var dur_text_w: float = 28.0
	if measure_font != null:
		dur_text_w = measure_font.get_string_size(_duration_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	_duration_label.custom_minimum_size = Vector2(ceilf(dur_text_w) + 6.0, 22.0)
	var bubble_h: float = roundi(48.0 * lerpf(1.0, _font_scale, 0.35))
	var tight_bubble_w: float = 14.0 + 22.0 + 10.0 + wf_width + 10.0 + _duration_label.custom_minimum_size.x + 14.0
	_bubble_button.custom_minimum_size = Vector2(ceilf(tight_bubble_w), bubble_h)
	_tail_node.custom_minimum_size = Vector2(9.0, bubble_h)
	set_bottom_clearance_px(_bottom_clearance_px)


func _format_duration_label() -> String:
	var total_sec: int = maxi(1, roundi(_duration_sec))
	if (_transport == NarrativeTypes.VoiceTransport.PLAYING or _transport == NarrativeTypes.VoiceTransport.PAUSED) and _position_sec >= 0.5 and _position_sec < (_duration_sec - 0.25):
		return "%s / %d\"" % [_format_mmss(_position_sec), total_sec]
	return "%d\"" % total_sec


func _format_mmss(sec: float) -> String:
	var whole: int = maxi(0, floori(sec))
	var mins: int = whole / 60
	var rem: int = whole % 60
	return "%d:%02d" % [mins, rem]


func _update_typography() -> void:
	var font_size: int = roundi(float(BASE_FONT_SIZE) * _font_scale)
	var meta_size: int = roundi(12.5 * lerpf(1.0, _font_scale, 0.55))
	var avatar_size: int = roundi(17.0 * lerpf(1.0, _font_scale, 0.35))
	if _font != null:
		_duration_label.add_theme_font_override("font", _font)
		if _sender_label != null:
			_sender_label.add_theme_font_override("font", _font)
		if _avatar_label != null:
			_avatar_label.add_theme_font_override("font", _font)
	_duration_label.add_theme_font_size_override("font_size", font_size)
	if _sender_label != null:
		_sender_label.add_theme_font_size_override("font_size", meta_size)
	if _avatar_label != null:
		_avatar_label.add_theme_font_size_override("font_size", avatar_size)
	_sync_visuals()


func _reveal_bar(reduced_motion: bool) -> void:
	if _cue_id == &"":
		_hide_immediately()
		return
	_kill_fade_tween()
	visible = true
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if reduced_motion or not is_inside_tree():
		modulate.a = 1.0
		return
	modulate.a = 0.0
	_fade_tween = create_tween()
	_fade_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	_fade_tween.tween_property(self, "modulate:a", 1.0, 0.22)


func _hide_immediately() -> void:
	if not _built:
		return
	visible = false
	modulate.a = 0.0
	_pointer_held = false
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED


func _kill_fade_tween() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null


func _on_bound_player_state_changed(state_payload: Variant) -> void:
	if state_payload is VoiceNoteViewState:
		render(state_payload as VoiceNoteViewState, _reduced_motion)
	elif state_payload is Dictionary:
		render_dict(state_payload as Dictionary, _reduced_motion)


func _on_bound_waveform_updated(amplitudes: PackedFloat32Array, _rms_level: float = 0.0) -> void:
	_waveform = amplitudes
	_sync_visuals()


func _forward_play_to_player() -> void:
	if _bound_player != null and is_instance_valid(_bound_player):
		if _bound_player.has_method(&"resume") and _transport == NarrativeTypes.VoiceTransport.PAUSED:
			_bound_player.call(&"resume")
		elif _bound_player.has_method(&"replay"):
			_bound_player.call(&"replay")


func _forward_pause_to_player() -> void:
	if _bound_player != null and is_instance_valid(_bound_player) and _bound_player.has_method(&"pause"):
		_bound_player.call(&"pause")


func _forward_resume_to_player() -> void:
	if _bound_player != null and is_instance_valid(_bound_player) and _bound_player.has_method(&"resume"):
		_bound_player.call(&"resume")


func _forward_replay_to_player() -> void:
	if _bound_player != null and is_instance_valid(_bound_player) and _bound_player.has_method(&"replay"):
		_bound_player.call(&"replay")


func _forward_hold_to_player(position_sec: float) -> void:
	if _bound_player != null and is_instance_valid(_bound_player) and _bound_player.has_method(&"seek_and_hold"):
		_bound_player.call(&"seek_and_hold", position_sec)


func _coerce_waveform(raw: Variant) -> PackedFloat32Array:
	if raw is PackedFloat32Array:
		return raw as PackedFloat32Array
	var out: PackedFloat32Array = PackedFloat32Array()
	if raw is Array:
		var arr: Array = raw as Array
		out.resize(arr.size())
		for i: int in range(arr.size()):
			out[i] = clampf(float(arr[i]), 0.0, 1.0)
	return out


func _on_viewport_resized() -> void:
	_apply_safe_area()


func _apply_safe_area() -> void:
	if not _built or not is_inside_tree():
		return
	var margin_l: int = 40
	var margin_r: int = 40
	if OS.has_feature("mobile"):
		var win: Rect2 = Rect2(DisplayServer.window_get_position(), DisplayServer.window_get_size())
		var safe: Rect2 = Rect2(DisplayServer.get_display_safe_area())
		var inner: Rect2 = safe.intersection(win)
		var vp_size: Vector2 = get_viewport_rect().size
		if win.has_area() and inner.has_area() and vp_size.x > 0.0 and vp_size.y > 0.0:
			var units: Vector2 = vp_size / win.size
			margin_l += ceili((inner.position.x - win.position.x) * units.x)
			margin_r += ceili((win.end.x - inner.end.x) * units.x)
	_anchor_margin.add_theme_constant_override("margin_left", margin_l)
	_anchor_margin.add_theme_constant_override("margin_right", margin_r)


class _BubbleTail:
	extends Control

	var _highlighted: bool = false

	func set_highlighted(highlighted: bool) -> void:
		_highlighted = highlighted
		queue_redraw()

	func _draw() -> void:
		var mid_y: float = size.y * 0.48
		var pts: PackedVector2Array = PackedVector2Array([
			Vector2(size.x + 1.0, mid_y - 7.0),
			Vector2(1.0, mid_y),
			Vector2(size.x + 1.0, mid_y + 7.0),
		])
		var fill: Color = Color(0.945, 0.957, 0.906, 0.98) if _highlighted else Color(0.914, 0.933, 0.878, 0.96)
		draw_colored_polygon(pts, fill)


class _UnreadDot:
	extends Control

	var _phase: float = 0.0
	var _reduced_motion: bool = false

	func set_pulse(phase: float, reduced_motion: bool) -> void:
		_phase = phase
		_reduced_motion = reduced_motion
		queue_redraw()

	func _draw() -> void:
		var center: Vector2 = size * 0.5
		if not _reduced_motion:
			var breath: float = 0.5 - 0.5 * cos(_phase * 2.4)
			var halo_radius: float = lerpf(4.2, 8.2, breath)
			var halo_alpha: float = lerpf(0.42, 0.04, breath)
			draw_arc(center, halo_radius, 0.0, TAU, 24, Color(0.788, 0.420, 0.294, halo_alpha), 1.5, true)
			draw_circle(center, lerpf(3.8, 4.4, breath), Color(0.788, 0.420, 0.294, 0.96))
		else:
			draw_circle(center, 4.0, Color(0.788, 0.420, 0.294, 1.0))


class _WeChatSpeakerGlyph:
	extends Control

	var _playing: bool = false
	var _paused: bool = false
	var _reduced_motion: bool = false
	var _phase: float = 0.0

	func set_state(playing: bool, paused: bool, reduced_motion: bool) -> void:
		_playing = playing
		_paused = paused
		_reduced_motion = reduced_motion
		queue_redraw()

	func set_phase(phase: float) -> void:
		_phase = phase
		queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		if _paused:
			var ink: Color = Color(0.388, 0.369, 0.337, 0.95)
			draw_rect(Rect2(c + Vector2(-5.5, -6.5), Vector2(3.6, 13.0)), ink, true)
			draw_rect(Rect2(c + Vector2(2.0, -6.5), Vector2(3.6, 13.0)), ink, true)
			return

		var origin: Vector2 = Vector2(5.0, c.y)
		var active_color: Color = Color(0.780, 0.486, 0.192, 1.0) if _playing else Color(0.240, 0.228, 0.208, 0.88)
		var dim_color: Color = Color(0.450, 0.435, 0.405, 0.34)
		var active_arcs: int = 3
		if _playing and not _reduced_motion:
			active_arcs = (int(floorf(_phase * 3.0)) % 3) + 1

		draw_circle(origin, 2.2, active_color)
		draw_arc(origin, 6.2, -0.72, 0.72, 12, active_color if active_arcs >= 1 else dim_color, 1.8, true)
		draw_arc(origin, 10.2, -0.72, 0.72, 14, active_color if active_arcs >= 2 else dim_color, 1.8, true)
		draw_arc(origin, 14.2, -0.72, 0.72, 16, active_color if active_arcs >= 3 else dim_color, 1.8, true)


class _WaveformCanvas:
	extends Control

	const BAR_COUNT: int = 24
	const IDLE_PROFILE: Array[float] = [
		0.22, 0.34, 0.54, 0.44, 0.72, 0.60, 0.36, 0.80,
		0.68, 0.48, 0.24, 0.30, 0.62, 0.78, 0.58, 0.42,
		0.70, 0.64, 0.46, 0.56, 0.40, 0.52, 0.36, 0.24,
	]

	var _bars: PackedFloat32Array = PackedFloat32Array()
	var _playing: bool = false
	var _paused: bool = false
	var _progress: float = 0.0
	var _reduced_motion: bool = false
	var _phase: float = 0.0
	var _hesitation_mark_norm: float = -1.0
	var _at_hesitation_pause: bool = false

	func _init() -> void:
		_bars.resize(BAR_COUNT)
		for i: int in range(BAR_COUNT):
			_bars[i] = IDLE_PROFILE[i]

	func update_data(
		samples: PackedFloat32Array,
		playing: bool,
		paused: bool,
		progress: float,
		reduced_motion: bool,
		hesitation_mark_norm: float = -1.0,
		at_hesitation_pause: bool = false
	) -> void:
		_playing = playing
		_paused = paused
		_progress = clampf(progress, 0.0, 1.0)
		_reduced_motion = reduced_motion
		_hesitation_mark_norm = hesitation_mark_norm
		_at_hesitation_pause = at_hesitation_pause
		if samples.size() > 0:
			for i: int in range(BAR_COUNT):
				var src_idx: int = mini(samples.size() - 1, int(floorf(float(i) * float(samples.size()) / float(BAR_COUNT))))
				_bars[i] = clampf(samples[src_idx], 0.14, 1.0)
		else:
			for i: int in range(BAR_COUNT):
				_bars[i] = IDLE_PROFILE[i]
		queue_redraw()

	func set_phase(phase: float) -> void:
		_phase = phase
		queue_redraw()

	func get_bars() -> PackedFloat32Array:
		return _bars.duplicate()

	func _draw() -> void:
		var count: int = _bars.size()
		if count <= 0 or size.x <= 4.0 or size.y <= 4.0:
			return
		var spacing: float = size.x / float(count)
		var bar_w: float = clampf(spacing * 0.46, 2.5, 4.5)
		var max_h: float = size.y - 4.0
		var center_y: float = size.y * 0.5

		var col_brass: Color = Color(0.824, 0.522, 0.216, 1.0)
		var col_graphite: Color = Color(0.392, 0.376, 0.349, 0.80)
		var col_future: Color = Color(0.455, 0.439, 0.412, 0.38)

		for i: int in range(count):
			var base_amp: float = _bars[i]
			var amp: float = base_amp
			if _playing and not _reduced_motion:
				var pulse: float = 0.78 + 0.22 * sin(_phase * 6.5 + float(i) * 0.65)
				amp = clampf(base_amp * pulse, 0.16, 1.0)

			var h: float = maxf(4.0, amp * max_h)
			var x: float = float(i) * spacing + (spacing - bar_w) * 0.5
			var y: float = center_y - h * 0.5

			var bar_frac: float = float(i + 1) / float(count)
			var bar_color: Color = col_graphite
			if _playing:
				bar_color = col_brass if (_progress <= 0.01 or bar_frac <= _progress + 0.08) else col_future
			elif _paused:
				bar_color = col_graphite if bar_frac <= _progress + 0.04 else col_future

			draw_rect(Rect2(Vector2(x, y), Vector2(bar_w, h)), bar_color, true)

		# Quiet 0:03 hesitation pause marker tick along the waveform timeline
		if _hesitation_mark_norm > 0.0 and _hesitation_mark_norm < 1.0:
			var tick_x: float = clampf(_hesitation_mark_norm * size.x, 4.0, size.x - 4.0)
			var tick_color: Color = Color(0.855, 0.561, 0.255, 0.96) if _at_hesitation_pause else Color(0.545, 0.445, 0.310, 0.58)
			draw_line(Vector2(tick_x, 1.0), Vector2(tick_x, size.y - 1.0), tick_color, 1.5 if _at_hesitation_pause else 1.2, true)
			draw_circle(Vector2(tick_x, 2.2), 2.1 if _at_hesitation_pause else 1.6, tick_color)
			draw_circle(Vector2(tick_x, size.y - 2.2), 2.1 if _at_hesitation_pause else 1.6, tick_color)


class _ReplayGlyphIcon:
	extends Control

	var _dark_ink: bool = false

	func set_dark_ink(dark_ink: bool) -> void:
		_dark_ink = dark_ink
		queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var ink: Color = Color(0.188, 0.145, 0.110, 0.98) if _dark_ink else Color(0.325, 0.263, 0.208, 0.92)
		var radius: float = 8.0
		draw_arc(c, radius, -2.35, 2.55, 20, ink, 1.8, true)
		var tip: Vector2 = c + Vector2(cos(-2.35), sin(-2.35)) * radius
		var arrow: PackedVector2Array = PackedVector2Array([
			tip + Vector2(-2.2, 3.8),
			tip + Vector2(4.4, 2.0),
			tip + Vector2(0.4, -3.4),
		])
		draw_colored_polygon(arrow, ink)
