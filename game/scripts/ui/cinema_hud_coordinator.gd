class_name CinemaHUDCoordinator
extends CanvasLayer

## Stage 3 Minimal Cinema HUD Coordinator for 《给明天留一份》.
## Orchestrates Title -> In-Scene Minimal HUD -> WeChat Voice Bar -> Choice Pills -> Single-Line Subtitle Bar
## with strict "85% Pure Picture" enforcement:
## - Mutual exclusion between ChoicePills and WeChatVoiceBar (never coexist on screen).
## - Dynamic vertical clearance above MinimalSubtitleBar at 1.0x / 1.2x / 1.35x elder font scales.
## - Clean fade-to-zero during 2.5–5.0s cinema silence holds.
## - Zero persistent tutorial banners or repeated scene headers.
## - Live AppSettings propagation (font_scale, captions_enabled, reduced_motion, tap_replace_drag).

signal mode_changed(mode: CinemaMode)
signal silence_hold_started(duration_sec: float)
signal silence_hold_finished()
signal start_requested()
signal continue_requested()
signal choice_requested(choice_id: StringName)
signal choice_settled(choice_id: StringName)
signal voice_play_requested()
signal voice_pause_requested()
signal voice_resume_requested()
signal voice_replay_requested()
signal voice_hold_requested(position_sec: float)
signal settings_patch_requested(patch: Dictionary)
signal hud_occlusion_updated(occlusion_ratio: float, within_budget: bool)

enum CinemaMode {
	TITLE = 0,
	IN_SCENE = 1,
	VOICE_NOTE = 2,
	CHOICE = 3,
	SILENCE_HOLD = 4,
	MODAL_OVERLAY = 5,
}

const PURE_PICTURE_MAX_OCCLUSION: float = 0.15
const DEFAULT_SILENCE_HOLD_SEC: float = 3.2
const MIN_SILENCE_HOLD_SEC: float = 2.5
const MAX_SILENCE_HOLD_SEC: float = 5.0
const CLEARANCE_GAP_PX: float = 16.0
const BASE_OVERLAY_BOTTOM_PX: float = 44.0

var _mode: CinemaMode = CinemaMode.TITLE
var _mode_before_modal: CinemaMode = CinemaMode.IN_SCENE
var _reduced_motion: bool = false
var _font_scale: float = 1.0
var _captions_enabled: bool = true
var _tap_replace_drag: bool = false
var _modal_active: bool = false

var _silence_active: bool = false
var _silence_remaining_sec: float = 0.0
var _silence_total_sec: float = 0.0

var _title_screen: TitleScreen = null
var _subtitle_bar: MinimalSubtitleBar = null
var _choice_pills: ChoicePills = null
var _voice_bar: WeChatVoiceBar = null
var _bound_settings: Node = null
var _widgets_wired: bool = false


func _ready() -> void:
	layer = 30
	add_to_group(&"qa_hud")
	ensure_widgets()
	bind_app_settings()
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)
	_enforce_vertical_clearance.call_deferred()


func _exit_tree() -> void:
	prepare_shutdown()


func _process(delta: float) -> void:
	if not _silence_active:
		return
	_silence_remaining_sec -= delta
	if _silence_remaining_sec <= 0.0:
		_silence_active = false
		_silence_remaining_sec = 0.0
		if _mode == CinemaMode.SILENCE_HOLD:
			_set_mode(CinemaMode.IN_SCENE)
		silence_hold_finished.emit()


## Adopts existing child cinema widgets (when attached to CinemaHUD in main.tscn)
## or creates missing ones cleanly for standalone / test instantiation.
func ensure_widgets() -> void:
	if _title_screen == null:
		var found_title: Node = get_node_or_null("TitleScreen")
		if found_title is TitleScreen:
			_title_screen = found_title as TitleScreen
		else:
			_title_screen = TitleScreen.new()
			add_child(_title_screen)

	if _subtitle_bar == null:
		var found_sub: Node = get_node_or_null("MinimalSubtitleBar")
		if found_sub is MinimalSubtitleBar:
			_subtitle_bar = found_sub as MinimalSubtitleBar
		else:
			_subtitle_bar = MinimalSubtitleBar.new()
			add_child(_subtitle_bar)

	if _choice_pills == null:
		var found_pills: Node = get_node_or_null("ChoicePills")
		if found_pills is ChoicePills:
			_choice_pills = found_pills as ChoicePills
		else:
			_choice_pills = ChoicePills.new()
			add_child(_choice_pills)

	if _voice_bar == null:
		var found_voice: Node = get_node_or_null("WeChatVoiceBar")
		if found_voice is WeChatVoiceBar:
			_voice_bar = found_voice as WeChatVoiceBar
		else:
			_voice_bar = WeChatVoiceBar.new()
			add_child(_voice_bar)

	_title_screen.ensure_layout()
	_subtitle_bar.ensure_layout()
	_choice_pills.ensure_layout()
	_voice_bar.ensure_layout()
	_wire_widget_signals()


## Explicitly binds externally owned widgets (e.g. from MainSceneController or SceneTransitionBridge).
func bind_widgets(
	title_screen: TitleScreen,
	subtitle_bar: MinimalSubtitleBar,
	choice_pills: ChoicePills,
	voice_bar: WeChatVoiceBar
) -> void:
	_disconnect_widget_signals()
	_title_screen = title_screen
	_subtitle_bar = subtitle_bar
	_choice_pills = choice_pills
	_voice_bar = voice_bar
	if _title_screen != null:
		_title_screen.ensure_layout()
	if _subtitle_bar != null:
		_subtitle_bar.ensure_layout()
	if _choice_pills != null:
		_choice_pills.ensure_layout()
	if _voice_bar != null:
		_voice_bar.ensure_layout()
	_wire_widget_signals()
	_enforce_vertical_clearance()


## Connects live settings propagation from AppSettings autoload (or injected test settings node).
func bind_app_settings(settings_node: Node = null) -> void:
	unbind_app_settings()
	var target: Node = settings_node
	if target == null and is_inside_tree():
		target = get_node_or_null("/root/AppSettings")
	if target == null:
		return
	_bound_settings = target
	if target.has_signal(&"settings_updated"):
		if not target.is_connected(&"settings_updated", _on_app_settings_updated):
			target.connect(&"settings_updated", _on_app_settings_updated)
	if target.has_method(&"snapshot"):
		var snap_raw: Variant = target.call(&"snapshot")
		if snap_raw is Dictionary:
			apply_settings(snap_raw as Dictionary)


func unbind_app_settings() -> void:
	if _bound_settings != null and is_instance_valid(_bound_settings):
		if _bound_settings.has_signal(&"settings_updated") and _bound_settings.is_connected(&"settings_updated", _on_app_settings_updated):
			_bound_settings.disconnect(&"settings_updated", _on_app_settings_updated)
	_bound_settings = null


func apply_settings(snapshot: Dictionary) -> void:
	if snapshot.has("font_scale"):
		_font_scale = clampf(float(snapshot.get("font_scale", 1.0)), 1.0, 1.35)
	if snapshot.has("reduced_motion"):
		_reduced_motion = bool(snapshot.get("reduced_motion", false))
	if snapshot.has("captions_enabled"):
		_captions_enabled = bool(snapshot.get("captions_enabled", true))
	if snapshot.has("tap_replace_drag"):
		_tap_replace_drag = bool(snapshot.get("tap_replace_drag", false))

	if _title_screen != null:
		_title_screen.apply_settings(snapshot)
	if _subtitle_bar != null:
		_subtitle_bar.apply_settings(snapshot)
	if _choice_pills != null:
		_choice_pills.apply_settings(snapshot)
	if _voice_bar != null:
		_voice_bar.apply_settings(snapshot)
	_enforce_vertical_clearance()
	_emit_occlusion_telemetry()


func set_font_scale(scale: float) -> void:
	var clamped: float = clampf(scale, 1.0, 1.35)
	_font_scale = clamped
	apply_settings({"font_scale": clamped})


func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled
	apply_settings({"reduced_motion": enabled})


func set_scene_luminance(lum_mean: float) -> void:
	if _subtitle_bar != null:
		_subtitle_bar.set_scene_luminance(lum_mean)


func show_title(
	can_continue: bool,
	title_text: String = TitleScreen.DEFAULT_TITLE,
	enter_text: String = TitleScreen.DEFAULT_ENTER,
	continue_text: String = TitleScreen.DEFAULT_CONTINUE,
	subtitle_text: String = TitleScreen.DEFAULT_SUBTITLE
) -> void:
	ensure_widgets()
	cancel_silence_hold()
	_modal_active = false
	if _subtitle_bar != null:
		_subtitle_bar.clear(true)
	if _choice_pills != null:
		_choice_pills.dismiss(true)
	if _voice_bar != null:
		_voice_bar.hide_bar(true)
	if _title_screen != null:
		_title_screen.render(can_continue, title_text, enter_text, continue_text, subtitle_text)
		_title_screen.show_screen(can_continue, _reduced_motion)
	_set_mode(CinemaMode.TITLE)


func enter_scene(scene_luminance: float = 0.30, reduced_motion: bool = false) -> void:
	ensure_widgets()
	_reduced_motion = reduced_motion or _reduced_motion
	cancel_silence_hold()
	_modal_active = false
	if _title_screen != null:
		_title_screen.hide_screen(_reduced_motion)
	if _subtitle_bar != null:
		_subtitle_bar.set_scene_luminance(scene_luminance)
		_subtitle_bar.clear(_reduced_motion)
	if _choice_pills != null:
		_choice_pills.dismiss(_reduced_motion)
	if _voice_bar != null:
		_voice_bar.hide_bar(_reduced_motion)
	_set_mode(CinemaMode.IN_SCENE)
	_enforce_vertical_clearance()
	_emit_occlusion_telemetry()


func show_subtitle(resolved_text: String, speaker_text: String = "", reduced_motion: bool = false) -> void:
	ensure_widgets()
	if _mode == CinemaMode.TITLE or _modal_active:
		return
	cancel_silence_hold()
	var use_reduced: bool = reduced_motion or _reduced_motion
	if _subtitle_bar != null:
		_subtitle_bar.show_line(resolved_text, speaker_text, use_reduced)
	_enforce_vertical_clearance()
	_emit_occlusion_telemetry()


func clear_subtitle(reduced_motion: bool = false) -> void:
	if _subtitle_bar != null:
		_subtitle_bar.clear(reduced_motion or _reduced_motion)
	_enforce_vertical_clearance()
	_emit_occlusion_telemetry()


func show_choices(
	choices: Array[BeatChoice],
	resolved_labels: Array[String] = [],
	reduced_motion: bool = false
) -> void:
	ensure_widgets()
	if _mode == CinemaMode.TITLE or _modal_active:
		return
	cancel_silence_hold()
	var use_reduced: bool = reduced_motion or _reduced_motion
	# Strict mutual exclusion: dismiss WeChat voice bubble before presenting pills
	if _voice_bar != null and _voice_bar.visible:
		_voice_bar.hide_bar(true)
	_enforce_vertical_clearance()
	if _choice_pills != null:
		_choice_pills.present(choices, resolved_labels, use_reduced)
	_set_mode(CinemaMode.CHOICE)
	_enforce_vertical_clearance()
	_emit_occlusion_telemetry()


func show_choice_dicts(items: Array[Dictionary], reduced_motion: bool = false) -> void:
	ensure_widgets()
	if _mode == CinemaMode.TITLE or _modal_active:
		return
	cancel_silence_hold()
	var use_reduced: bool = reduced_motion or _reduced_motion
	if _voice_bar != null and _voice_bar.visible:
		_voice_bar.hide_bar(true)
	_enforce_vertical_clearance()
	if _choice_pills != null:
		_choice_pills.present_dicts(items, use_reduced)
	_set_mode(CinemaMode.CHOICE)
	_enforce_vertical_clearance()
	_emit_occlusion_telemetry()


func hide_choices(reduced_motion: bool = false) -> void:
	if _choice_pills != null:
		_choice_pills.dismiss(reduced_motion or _reduced_motion)
	if _mode == CinemaMode.CHOICE:
		_set_mode(CinemaMode.IN_SCENE)
	_emit_occlusion_telemetry()


func show_voice_note(state: VoiceNoteViewState, reduced_motion: bool = false) -> void:
	ensure_widgets()
	if _mode == CinemaMode.TITLE or _modal_active:
		return
	cancel_silence_hold()
	var use_reduced: bool = reduced_motion or _reduced_motion
	# Strict mutual exclusion: dismiss ChoicePills before presenting WeChat voice bar
	if _choice_pills != null and _choice_pills.visible:
		_choice_pills.dismiss(true)
	_enforce_vertical_clearance()
	if _voice_bar != null:
		_voice_bar.render(state, use_reduced)
	_set_mode(CinemaMode.VOICE_NOTE)
	_enforce_vertical_clearance()
	_emit_occlusion_telemetry()


func update_voice_note(state: VoiceNoteViewState) -> void:
	if _voice_bar == null or _mode == CinemaMode.TITLE or _modal_active:
		return
	if state == null:
		hide_voice_note(_reduced_motion)
		return
	if _choice_pills != null and _choice_pills.visible:
		_choice_pills.dismiss(true)
	_voice_bar.render(state, _reduced_motion)
	if _mode != CinemaMode.VOICE_NOTE:
		_set_mode(CinemaMode.VOICE_NOTE)
	_enforce_vertical_clearance()
	_emit_occlusion_telemetry()


func hide_voice_note(reduced_motion: bool = false) -> void:
	if _voice_bar != null:
		_voice_bar.hide_bar(reduced_motion or _reduced_motion)
	if _mode == CinemaMode.VOICE_NOTE:
		_set_mode(CinemaMode.IN_SCENE)
	_emit_occlusion_telemetry()


## Fades all active in-scene overlays cleanly to zero for a 2.5–5.0s silent cinema breathing beat.
func begin_silence_hold(duration_sec: float = DEFAULT_SILENCE_HOLD_SEC, reduced_motion: bool = false) -> void:
	ensure_widgets()
	var use_reduced: bool = reduced_motion or _reduced_motion
	var clamped_dur: float = clampf(duration_sec, MIN_SILENCE_HOLD_SEC, MAX_SILENCE_HOLD_SEC) if duration_sec > 0.0 else 0.0
	if _subtitle_bar != null:
		_subtitle_bar.clear(use_reduced)
	if _choice_pills != null:
		_choice_pills.dismiss(use_reduced)
	if _voice_bar != null:
		_voice_bar.hide_bar(use_reduced)
	_silence_total_sec = clamped_dur
	_silence_remaining_sec = clamped_dur
	_silence_active = clamped_dur > 0.0
	_set_mode(CinemaMode.SILENCE_HOLD)
	silence_hold_started.emit(clamped_dur)
	_emit_occlusion_telemetry()


func cancel_silence_hold() -> void:
	_silence_active = false
	_silence_remaining_sec = 0.0
	if _mode == CinemaMode.SILENCE_HOLD:
		_set_mode(CinemaMode.IN_SCENE)


func is_in_silence_hold() -> bool:
	return _silence_active


func set_modal_active(active: bool, reduced_motion: bool = false) -> void:
	if _modal_active == active:
		return
	_modal_active = active
	var use_reduced: bool = reduced_motion or _reduced_motion
	if active:
		_mode_before_modal = _mode
		if _choice_pills != null:
			_choice_pills.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
			_choice_pills.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		if _voice_bar != null:
			_voice_bar.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
			_voice_bar.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		if _subtitle_bar != null:
			_subtitle_bar.clear(use_reduced)
		_set_mode(CinemaMode.MODAL_OVERLAY)
	else:
		if _choice_pills != null and _choice_pills.visible:
			_choice_pills.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
			_choice_pills.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
			_choice_pills.focus_first_pill()
		if _voice_bar != null and _voice_bar.visible:
			_voice_bar.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
			_voice_bar.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
			_voice_bar.focus_voice_bubble()
		_set_mode(_mode_before_modal)


func get_mode() -> CinemaMode:
	return _mode


func get_title_screen() -> TitleScreen:
	return _title_screen


func get_subtitle_bar() -> MinimalSubtitleBar:
	return _subtitle_bar


func get_choice_pills() -> ChoicePills:
	return _choice_pills


func get_voice_bar() -> WeChatVoiceBar:
	return _voice_bar


## Measures active in-scene HUD overlay area ratio (<= 0.15 means >= 85% Pure Picture).
func measure_hud_occlusion_ratio() -> float:
	var vp: Viewport = get_viewport()
	var vp_size: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	var vp_area: float = maxf(1.0, vp_size.x * vp_size.y)
	var covered: float = 0.0

	if _subtitle_bar != null and _subtitle_bar.is_subtitle_visible():
		var sr: Rect2 = _subtitle_bar.get_scrim_rect()
		covered += sr.size.x * sr.size.y

	if _choice_pills != null and _choice_pills.get_active_pill_count() > 0:
		for btn: Button in _choice_pills.get_choice_buttons():
			if btn.is_visible_in_tree():
				var br: Rect2 = btn.get_global_rect()
				covered += br.size.x * br.size.y

	if _voice_bar != null and _voice_bar.visible and _voice_bar.modulate.a > 0.01:
		var vr: Rect2 = _voice_bar.get_card_rect()
		covered += vr.size.x * vr.size.y

	return clampf(covered / vp_area, 0.0, 1.0)


## Full live layout invariant audit for QA & multi-aspect tests.
func audit_layout_invariants() -> Dictionary:
	var vp: Viewport = get_viewport()
	var vp_size: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	var screen: Rect2 = Rect2(Vector2(-1.0, -1.0), vp_size + Vector2(2.0, 2.0))

	var sub_visible: bool = _subtitle_bar != null and _subtitle_bar.is_subtitle_visible()
	var choices_visible: bool = _choice_pills != null and _choice_pills.get_active_pill_count() > 0
	var voice_visible: bool = _voice_bar != null and _voice_bar.visible and _voice_bar.modulate.a > 0.01

	var sub_rect: Rect2 = _subtitle_bar.get_scrim_rect() if sub_visible else Rect2()
	var choice_rect: Rect2 = _choice_pills.get_cluster_rect() if choices_visible else Rect2()
	var voice_rect: Rect2 = _voice_bar.get_card_rect() if voice_visible else Rect2()

	var sub_choice_overlap: bool = sub_visible and choices_visible and sub_rect.intersects(choice_rect)
	var sub_voice_overlap: bool = sub_visible and voice_visible and sub_rect.intersects(voice_rect)
	var choice_voice_coexist: bool = choices_visible and voice_visible

	var all_enclosed: bool = true
	if sub_visible and not screen.encloses(sub_rect):
		all_enclosed = false
	if choices_visible and choice_rect.has_area() and not screen.encloses(choice_rect):
		all_enclosed = false
	if voice_visible and voice_rect.has_area() and not screen.encloses(voice_rect):
		all_enclosed = false

	var occlusion: float = measure_hud_occlusion_ratio()
	var line_count: int = _subtitle_bar.get_visible_line_count() if sub_visible else 0
	return {
		"mode": int(_mode),
		"occlusion_ratio": occlusion,
		"pure_picture_ratio": 1.0 - occlusion,
		"within_pure_picture_budget": occlusion <= PURE_PICTURE_MAX_OCCLUSION,
		"subtitle_choice_overlap": sub_choice_overlap,
		"subtitle_voice_overlap": sub_voice_overlap,
		"choice_voice_coexisting": choice_voice_coexist,
		"subtitle_line_count": line_count,
		"all_enclosed": all_enclosed,
	}


func prepare_shutdown() -> void:
	_silence_active = false
	_silence_remaining_sec = 0.0
	unbind_app_settings()
	_disconnect_widget_signals()
	if _title_screen != null and is_instance_valid(_title_screen):
		_title_screen.prepare_shutdown()
	if _subtitle_bar != null and is_instance_valid(_subtitle_bar):
		_subtitle_bar.prepare_shutdown()
	if _choice_pills != null and is_instance_valid(_choice_pills):
		_choice_pills.prepare_shutdown()
	if _voice_bar != null and is_instance_valid(_voice_bar):
		_voice_bar.prepare_shutdown()


func _set_mode(next_mode: CinemaMode) -> void:
	if _mode == next_mode:
		return
	_mode = next_mode
	mode_changed.emit(_mode)


func _enforce_vertical_clearance() -> void:
	var clearance_px: float = BASE_OVERLAY_BOTTOM_PX
	if _subtitle_bar != null and _subtitle_bar.has_active_subtitle():
		clearance_px = maxf(BASE_OVERLAY_BOTTOM_PX, _subtitle_bar.get_required_clearance_px() + CLEARANCE_GAP_PX)
	if _choice_pills != null:
		_choice_pills.set_bottom_clearance_px(clearance_px)
	if _voice_bar != null:
		_voice_bar.set_bottom_clearance_px(clearance_px)


func _emit_occlusion_telemetry() -> void:
	var occ: float = measure_hud_occlusion_ratio()
	hud_occlusion_updated.emit(occ, occ <= PURE_PICTURE_MAX_OCCLUSION)


func _wire_widget_signals() -> void:
	if _widgets_wired:
		return
	_widgets_wired = true
	if _title_screen != null:
		if not _title_screen.start_requested.is_connected(_on_title_start):
			_title_screen.start_requested.connect(_on_title_start)
		if not _title_screen.continue_requested.is_connected(_on_title_continue):
			_title_screen.continue_requested.connect(_on_title_continue)
		if not _title_screen.settings_patch_requested.is_connected(_on_widget_settings_patch):
			_title_screen.settings_patch_requested.connect(_on_widget_settings_patch)
	if _subtitle_bar != null:
		if not _subtitle_bar.visibility_height_changed.is_connected(_on_subtitle_height_changed):
			_subtitle_bar.visibility_height_changed.connect(_on_subtitle_height_changed)
	if _choice_pills != null:
		if not _choice_pills.choice_requested.is_connected(_on_choice_requested):
			_choice_pills.choice_requested.connect(_on_choice_requested)
		if not _choice_pills.choice_settled.is_connected(_on_choice_settled):
			_choice_pills.choice_settled.connect(_on_choice_settled)
	if _voice_bar != null:
		if not _voice_bar.play_requested.is_connected(_on_voice_play):
			_voice_bar.play_requested.connect(_on_voice_play)
		if not _voice_bar.pause_requested.is_connected(_on_voice_pause):
			_voice_bar.pause_requested.connect(_on_voice_pause)
		if not _voice_bar.resume_requested.is_connected(_on_voice_resume):
			_voice_bar.resume_requested.connect(_on_voice_resume)
		if not _voice_bar.replay_requested.is_connected(_on_voice_replay):
			_voice_bar.replay_requested.connect(_on_voice_replay)
		if not _voice_bar.hold_requested.is_connected(_on_voice_hold):
			_voice_bar.hold_requested.connect(_on_voice_hold)


func _disconnect_widget_signals() -> void:
	if not _widgets_wired:
		return
	_widgets_wired = false
	if _title_screen != null and is_instance_valid(_title_screen):
		if _title_screen.start_requested.is_connected(_on_title_start):
			_title_screen.start_requested.disconnect(_on_title_start)
		if _title_screen.continue_requested.is_connected(_on_title_continue):
			_title_screen.continue_requested.disconnect(_on_title_continue)
		if _title_screen.settings_patch_requested.is_connected(_on_widget_settings_patch):
			_title_screen.settings_patch_requested.disconnect(_on_widget_settings_patch)
	if _subtitle_bar != null and is_instance_valid(_subtitle_bar):
		if _subtitle_bar.visibility_height_changed.is_connected(_on_subtitle_height_changed):
			_subtitle_bar.visibility_height_changed.disconnect(_on_subtitle_height_changed)
	if _choice_pills != null and is_instance_valid(_choice_pills):
		if _choice_pills.choice_requested.is_connected(_on_choice_requested):
			_choice_pills.choice_requested.disconnect(_on_choice_requested)
		if _choice_pills.choice_settled.is_connected(_on_choice_settled):
			_choice_pills.choice_settled.disconnect(_on_choice_settled)
	if _voice_bar != null and is_instance_valid(_voice_bar):
		if _voice_bar.play_requested.is_connected(_on_voice_play):
			_voice_bar.play_requested.disconnect(_on_voice_play)
		if _voice_bar.pause_requested.is_connected(_on_voice_pause):
			_voice_bar.pause_requested.disconnect(_on_voice_pause)
		if _voice_bar.resume_requested.is_connected(_on_voice_resume):
			_voice_bar.resume_requested.disconnect(_on_voice_resume)
		if _voice_bar.replay_requested.is_connected(_on_voice_replay):
			_voice_bar.replay_requested.disconnect(_on_voice_replay)
		if _voice_bar.hold_requested.is_connected(_on_voice_hold):
			_voice_bar.hold_requested.disconnect(_on_voice_hold)


func _on_app_settings_updated(snapshot: Dictionary) -> void:
	apply_settings(snapshot)


func _on_subtitle_height_changed(_required_clearance_px: float) -> void:
	_enforce_vertical_clearance()
	_emit_occlusion_telemetry()


func _on_viewport_resized() -> void:
	_enforce_vertical_clearance.call_deferred()


func _on_title_start() -> void:
	start_requested.emit()


func _on_title_continue() -> void:
	continue_requested.emit()


func _on_widget_settings_patch(patch: Dictionary) -> void:
	settings_patch_requested.emit(patch)
	if _bound_settings != null and is_instance_valid(_bound_settings) and _bound_settings.has_method(&"apply_patch"):
		_bound_settings.call(&"apply_patch", patch)


func _on_choice_requested(choice_id: StringName) -> void:
	choice_requested.emit(choice_id)


func _on_choice_settled(choice_id: StringName) -> void:
	choice_settled.emit(choice_id)


func _on_voice_play() -> void:
	voice_play_requested.emit()


func _on_voice_pause() -> void:
	voice_pause_requested.emit()


func _on_voice_resume() -> void:
	voice_resume_requested.emit()


func _on_voice_replay() -> void:
	voice_replay_requested.emit()


func _on_voice_hold(position_sec: float) -> void:
	voice_hold_requested.emit(position_sec)
