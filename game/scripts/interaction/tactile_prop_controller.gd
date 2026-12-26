class_name TactilePropController
extends Node

## Sole physical interaction owner (M07) for 《给明天留一份》.
## Computes real-life daily gestures (wipe foggy glass, pour/warm cup, peel tangerine,
## hold/flip phone, open thermos bag, tune radio, fold paper & press warm stamp) across
## mouse, single-finger touch, keyboard focus, and opt-in mic parity.
## NEVER mutates ImplicitProfile, WarmthLedgerState, StoryRuntime, or AudioStage.

signal action_progressed(action_id: StringName, progress: float)
signal action_completed(action_id: StringName)
signal action_cancelled(action_id: StringName)
signal hint_requested(action: TactilePropAction)
signal gesture_active_changed(active: bool)
signal wipe_progress_changed(prop_id: StringName, cleared_ratio: float)

enum PointerSource {
	NONE = 0,
	MOUSE = 1,
	TOUCH = 2,
}

const TAP_MAX_DRAG_MOUSE_PX: float = 12.0
const TAP_MAX_DRAG_TOUCH_PX: float = 18.0
const HOLD_MIN_THRESHOLD_SEC: float = 0.45
const HOLD_CANCEL_OFF_PROP_PAD_PX: float = 48.0
const DEFAULT_DRAG_THRESHOLD_PX: float = 96.0
const DEFAULT_SLIDE_THRESHOLD_PX: float = 64.0
const SECOND_IDLE_HINT_GAP_SEC: float = 8.0
const MAX_IDLE_HINTS_PER_EVENT: int = 2
const ENTRY_TEACH_DELAY_SEC: float = 0.25

@export_range(0.0, 48.0, 2.0) var touch_padding_px: float = 16.0
@export_range(0.0, 48.0, 2.0) var android_edge_guard_px: float = 24.0

var _stage: Node2D = null
var _art_root: Node2D = null
var _camera_rig: Node = null

var _enabled: bool = true
var _tap_replace_drag: bool = false
var _reduced_motion: bool = false

var _actions: Array[TactilePropAction] = []
var _actions_by_id: Dictionary[StringName, TactilePropAction] = {}
var _action_by_prop_id: Dictionary[StringName, TactilePropAction] = {}
var _completed_actions: Dictionary[StringName, bool] = {}
var _saved_progress: Dictionary[StringName, float] = {}

var _props: Dictionary[StringName, TactileProp] = {}
var _plain_areas: Dictionary[StringName, Area2D] = {}
var _plain_visuals: Dictionary[StringName, CanvasItem] = {}
var _painters: Dictionary[StringName, CondensationPainter] = {}
var _painter_rects: Dictionary[StringName, Rect2] = {}
var _prop_order: Array[StringName] = []

var _pointer_source: PointerSource = PointerSource.NONE
var _active_touch_index: int = -1
var _active_action_id: StringName = &""
var _active_prop_id: StringName = &""
var _gesture_start_art: Vector2 = Vector2.ZERO
var _gesture_last_art: Vector2 = Vector2.ZERO
var _gesture_total_path_px: float = 0.0
var _gesture_hold_sec: float = 0.0
var _gesture_last_progress: float = 0.0

var _hovered_prop_id: StringName = &""
var _focused_prop_id: StringName = &""
var _keyboard_focus_index: int = -1
var _keyboard_hold_active: bool = false

var _entry_teach_pending: bool = false
var _entry_teach_elapsed_sec: float = 0.0
var _idle_sec: float = 0.0
var _idle_hint_count: int = 0
var _next_idle_hint_sec: float = 12.0


func _ready() -> void:
	# Gate _process(false) while idle (P1-10): activated only during active holds or pending hints.
	set_process(false)
	set_process_unhandled_input(true)
	_sync_process_state()


func _exit_tree() -> void:
	prepare_shutdown()


func _process(delta: float) -> void:
	if not _enabled:
		return
	if _active_action_id != &"" and _actions_by_id.has(_active_action_id):
		var active_action: TactilePropAction = _actions_by_id[_active_action_id]
		if active_action.gesture_kind == NarrativeTypes.GestureKind.HOLD_WARMTH \
				or active_action.gesture_kind == NarrativeTypes.GestureKind.VOICE_OR_HOLD:
			_advance_hold_for_active(delta)
	elif _keyboard_hold_active and _focused_prop_id != &"" and _action_by_prop_id.has(_focused_prop_id):
		var kb_action: TactilePropAction = _action_by_prop_id[_focused_prop_id]
		submit_hold(kb_action.action_id, delta, true)
	else:
		step_idle(delta)


func _unhandled_input(event: InputEvent) -> void:
	if not _enabled:
		return
	if handle_pointer_event(event):
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.set_input_as_handled()
		return
	if _handle_keyboard_accessibility_event(event):
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.set_input_as_handled()


## Binds to `SceneStage25D` (or any `Node2D` stage) and connects `prop_ready` + existing props.
func bind_stage(stage: Node2D) -> void:
	_disconnect_stage()
	_clear_stage_bindings()
	_stage = stage
	if _stage == null:
		return

	if _stage.has_method(&"get_parallax_camera"):
		var cam_var: Variant = _stage.call(&"get_parallax_camera")
		if cam_var is Node:
			_camera_rig = cam_var as Node
	if _camera_rig == null:
		_camera_rig = _stage.get_node_or_null("ParallaxCamera25D")
	if _stage.has_method(&"get_art_root"):
		var stage_ar: Variant = _stage.call(&"get_art_root")
		if stage_ar is Node2D:
			_art_root = stage_ar as Node2D
	if _art_root == null and _camera_rig != null and _camera_rig.has_method(&"art_root"):
		var ar: Variant = _camera_rig.call(&"art_root")
		if ar is Node2D:
			_art_root = ar as Node2D
	if _art_root == null:
		_art_root = _stage.get_node_or_null("ParallaxCamera25D/ArtRoot") as Node2D
	if _art_root == null:
		_art_root = _stage

	if _stage.has_signal(&"prop_ready"):
		var cb := Callable(self, "_on_stage_prop_ready")
		if not _stage.is_connected(&"prop_ready", cb):
			_stage.connect(&"prop_ready", cb)

	_discover_stage_props(_stage)


## Binds the authored `TactilePropAction` list for the current scene event.
func configure_actions(actions: Array[TactilePropAction]) -> void:
	cancel_active()
	_clear_all_rims()
	_actions.clear()
	_actions_by_id.clear()
	_action_by_prop_id.clear()
	_completed_actions.clear()
	_saved_progress.clear()
	_hovered_prop_id = &""
	_focused_prop_id = &""
	_keyboard_focus_index = -1
	_keyboard_hold_active = false

	for action: TactilePropAction in actions:
		if action == null or action.action_id == &"":
			continue
		_actions.append(action)
		_actions_by_id[action.action_id] = action
		if action.prop_node_id != &"":
			var canonical_pid: StringName = SceneAtmospherePresets.canonical_prop_id(action.prop_node_id)
			_action_by_prop_id[canonical_pid] = action
		_saved_progress[action.action_id] = 0.0

	_reset_idle_scheduler(true)
	_sync_process_state()


func set_accessibility(tap_replace_drag: bool, reduced_motion: bool) -> void:
	_tap_replace_drag = tap_replace_drag
	_reduced_motion = reduced_motion
	for prop_id: StringName in _props.keys():
		var prop: TactileProp = _props[prop_id]
		if is_instance_valid(prop):
			prop.set_reduced_motion(reduced_motion)
	for prop_id: StringName in _painters.keys():
		var painter: CondensationPainter = _painters[prop_id]
		if is_instance_valid(painter):
			painter.set_reduced_motion(reduced_motion)


func set_enabled(enabled: bool) -> void:
	if _enabled == enabled:
		return
	_enabled = enabled
	if not _enabled:
		cancel_active()
		_clear_all_rims()
		_keyboard_hold_active = false
	_sync_process_state()


## Deterministic hold input (keyboard, UI accessibility hold, or headless unit tests).
func submit_hold(action_id: StringName, delta_sec: float, held: bool) -> void:
	if not _enabled or not _actions_by_id.has(action_id):
		return
	if _is_completed(action_id):
		return
	var action: TactilePropAction = _actions_by_id[action_id]
	var prop_id: StringName = SceneAtmospherePresets.canonical_prop_id(action.prop_node_id)
	_reset_idle_clock()

	if not held:
		var prev_prog: float = float(_saved_progress.get(action_id, 0.0))
		if prev_prog > 0.0 and prev_prog < 1.0:
			_saved_progress[action_id] = 0.0
			_play_prop_cancel(prop_id)
			action_cancelled.emit(action_id)
		return

	if delta_sec <= 0.0:
		return

	if action.gesture_kind == NarrativeTypes.GestureKind.TAP_TOUCH:
		_complete_action(action)
		return

	var required_sec: float = _hold_threshold_sec(action)
	var cur_prog: float = float(_saved_progress.get(action_id, 0.0))
	var next_prog: float = clampf(cur_prog + delta_sec / required_sec, 0.0, 1.0)
	_saved_progress[action_id] = next_prog
	_set_single_rim_focus(prop_id, lerpf(TactileProp.RIM_AMOUNT_HOVER, TactileProp.RIM_AMOUNT_PRESSED, next_prog))
	_apply_prop_progress(prop_id, next_prog, Vector2.ZERO, _resolve_verb(action))
	action_progressed.emit(action_id, next_prog)
	if next_prog >= 1.0:
		_complete_action(action)


## Unified mic-presence parity feed (100% equivalent to hold on VOICE_OR_HOLD / mic_optional props).
func submit_mic(level_db: float, active_sec: float) -> void:
	if not _enabled:
		return
	for action: TactilePropAction in _actions:
		if _is_completed(action.action_id):
			continue
		if action.gesture_kind != NarrativeTypes.GestureKind.VOICE_OR_HOLD and not action.mic_optional:
			continue
		if level_db < action.mic_energy_threshold_db or active_sec <= 0.0:
			continue
		_reset_idle_clock()
		var sustain_sec: float = maxf(action.mic_sustain_sec, 0.15)
		var mic_progress: float = clampf(active_sec / sustain_sec, 0.0, 1.0)
		var merged: float = maxf(float(_saved_progress.get(action.action_id, 0.0)), mic_progress)
		var mic_prop_id: StringName = SceneAtmospherePresets.canonical_prop_id(action.prop_node_id)
		_saved_progress[action.action_id] = merged
		_set_single_rim_focus(mic_prop_id, lerpf(TactileProp.RIM_AMOUNT_HOVER, TactileProp.RIM_AMOUNT_PRESSED, merged))
		_apply_prop_progress(mic_prop_id, merged, Vector2.ZERO, _resolve_verb(action))
		action_progressed.emit(action.action_id, merged)
		if merged >= 1.0:
			_complete_action(action)
		return


## Programmatic / accessibility tap equivalent (completes TAP_TOUCH or tap_replace_drag gestures).
func submit_tap(action_id: StringName) -> void:
	if not _enabled or not _actions_by_id.has(action_id) or _is_completed(action_id):
		return
	var action: TactilePropAction = _actions_by_id[action_id]
	_reset_idle_clock()
	if action.gesture_kind == NarrativeTypes.GestureKind.DRAG_WIPE:
		var wipe_prop_id: StringName = SceneAtmospherePresets.canonical_prop_id(action.prop_node_id)
		if _painters.has(wipe_prop_id):
			var painter: CondensationPainter = _painters[wipe_prop_id]
			if is_instance_valid(painter):
				painter.apply_tap_clear_arc()
		_complete_action(action)
		return
	if action.gesture_kind == NarrativeTypes.GestureKind.TAP_TOUCH or _tap_replace_drag:
		_complete_action(action)


func cancel_active() -> void:
	var cancelled_id: StringName = _active_action_id
	var cancelled_prop: StringName = _active_prop_id
	var was_active: bool = cancelled_id != &""

	_pointer_source = PointerSource.NONE
	_active_touch_index = -1
	_active_action_id = &""
	_active_prop_id = &""
	_gesture_total_path_px = 0.0
	_gesture_hold_sec = 0.0
	_gesture_last_progress = 0.0

	if was_active:
		_set_stage_parallax_frozen(false)
		gesture_active_changed.emit(false)
		if _actions_by_id.has(cancelled_id):
			var action: TactilePropAction = _actions_by_id[cancelled_id]
			if not _should_preserve_partial_progress(action, cancelled_prop):
				_saved_progress[cancelled_id] = 0.0
		_play_prop_cancel(cancelled_prop)
		action_cancelled.emit(cancelled_id)
	_sync_process_state()


func prepare_shutdown() -> void:
	cancel_active()
	_clear_all_rims()
	_disconnect_stage()
	for prop_id: StringName in _props.keys():
		var prop: TactileProp = _props[prop_id]
		if is_instance_valid(prop):
			prop.prepare_shutdown()
	for prop_id: StringName in _painters.keys():
		var painter: CondensationPainter = _painters[prop_id]
		if is_instance_valid(painter):
			painter.prepare_shutdown()
	_clear_stage_bindings()
	_actions.clear()
	_actions_by_id.clear()
	_action_by_prop_id.clear()
	_completed_actions.clear()
	_saved_progress.clear()
	_enabled = false
	set_process(false)
	set_process_unhandled_input(false)


## Registers a native `TactileProp` directly (useful for scenes or unit tests).
func register_prop(prop_id: StringName, prop: TactileProp) -> void:
	if prop_id == &"" or prop == null:
		return
	var canonical_id: StringName = SceneAtmospherePresets.canonical_prop_id(prop_id)
	if prop.prop_node_id == &"":
		prop.prop_node_id = canonical_id
	prop.set_reduced_motion(_reduced_motion)
	_props[canonical_id] = prop
	_plain_areas.erase(canonical_id)
	_plain_visuals.erase(canonical_id)
	if not _prop_order.has(canonical_id):
		_prop_order.append(canonical_id)
	var painter: CondensationPainter = prop.get_condensation_painter()
	if painter != null:
		register_condensation_painter(canonical_id, painter, prop.get_interaction_rect_local())


## Registers a stage-supplied `Area2D` + `CanvasItem` (matching `SceneStage25D.prop_ready`).
func register_prop_binding(prop_id: StringName, hit_area: Area2D, visual: CanvasItem) -> void:
	if prop_id == &"" or hit_area == null:
		return
	var canonical_id: StringName = SceneAtmospherePresets.canonical_prop_id(prop_id)
	if hit_area is TactileProp:
		var tp: TactileProp = hit_area as TactileProp
		tp.prop_node_id = canonical_id
		if visual != null:
			tp.setup_bindings(visual)
		register_prop(canonical_id, tp)
		return
	_plain_areas[canonical_id] = hit_area
	if visual != null:
		_plain_visuals[canonical_id] = visual
	if not _prop_order.has(canonical_id):
		_prop_order.append(canonical_id)


func register_condensation_painter(
	prop_id: StringName,
	painter: CondensationPainter,
	surface_rect: Rect2 = Rect2()
) -> void:
	if prop_id == &"" or painter == null:
		return
	var canonical_id: StringName = SceneAtmospherePresets.canonical_prop_id(prop_id)
	painter.set_reduced_motion(_reduced_motion)
	_painters[canonical_id] = painter
	if surface_rect.size.x > 1.0 and surface_rect.size.y > 1.0:
		_painter_rects[canonical_id] = surface_rect
	var cb := Callable(self, "_on_painter_wipe_progress").bind(canonical_id)
	if not painter.wipe_progress_changed.is_connected(cb):
		painter.wipe_progress_changed.connect(cb)


## Public pointer handler (mouse + single-finger touch parity; rejects emulated mouse-after-touch).
func handle_pointer_event(event: InputEvent) -> bool:
	if not _enabled or event == null:
		return false

	# CRITICAL: `pointing/emulate_mouse_from_touch=true` synthesizes mouse events with
	# `DEVICE_ID_EMULATION`; drop them so touch never double-submits an action.
	if event is InputEventMouseButton or event is InputEventMouseMotion:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return false

	if event is InputEventScreenTouch:
		var touch_ev: InputEventScreenTouch = event as InputEventScreenTouch
		return _handle_touch_event(touch_ev)

	if event is InputEventScreenDrag:
		var drag_ev: InputEventScreenDrag = event as InputEventScreenDrag
		return _handle_touch_drag(drag_ev)

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return false
		return _handle_mouse_button(mb)

	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		return _handle_mouse_motion(mm)

	return false


## Advances entry self-teach and idle hint timers deterministically (called in `_process` & tests).
func step_idle(delta_sec: float) -> void:
	if not _enabled or delta_sec <= 0.0 or _actions.is_empty():
		return
	var primary: TactilePropAction = _first_uncompleted_action()
	if primary == null:
		return

	var primary_prop_id: StringName = SceneAtmospherePresets.canonical_prop_id(primary.prop_node_id)
	if _entry_teach_pending:
		_entry_teach_elapsed_sec += delta_sec
		if _entry_teach_elapsed_sec >= ENTRY_TEACH_DELAY_SEC:
			_entry_teach_pending = false
			_play_prop_self_teach(primary_prop_id)
		return

	if _idle_hint_count >= MAX_IDLE_HINTS_PER_EVENT:
		_sync_process_state()
		return
	_idle_sec += delta_sec
	if _idle_sec >= _next_idle_hint_sec:
		_idle_hint_count += 1
		_idle_sec = 0.0
		_next_idle_hint_sec = SECOND_IDLE_HINT_GAP_SEC
		_play_prop_self_teach(primary_prop_id)
		hint_requested.emit(primary)
		_sync_process_state()


func get_action_progress(action_id: StringName) -> float:
	if _is_completed(action_id):
		return 1.0
	return float(_saved_progress.get(action_id, 0.0))


func is_action_completed(action_id: StringName) -> bool:
	return _is_completed(action_id)


func get_focused_prop_id() -> StringName:
	return _focused_prop_id


func _handle_touch_event(ev: InputEventScreenTouch) -> bool:
	if ev.pressed:
		if _pointer_source != PointerSource.NONE:
			return false
		if _is_in_android_edge_guard(ev.position):
			return false
		var art_pos: Vector2 = _screen_to_art(ev.position)
		if _begin_pointer_gesture(PointerSource.TOUCH, ev.index, art_pos):
			return true
		return false
	if _pointer_source == PointerSource.TOUCH and ev.index == _active_touch_index:
		var art_pos: Vector2 = _screen_to_art(ev.position)
		_end_pointer_gesture(art_pos, true)
		return true
	return false


func _handle_touch_drag(ev: InputEventScreenDrag) -> bool:
	if _pointer_source != PointerSource.TOUCH or ev.index != _active_touch_index:
		return false
	var art_pos: Vector2 = _screen_to_art(ev.position)
	_update_pointer_gesture(art_pos)
	return true


func _handle_mouse_button(ev: InputEventMouseButton) -> bool:
	if ev.pressed:
		if _pointer_source != PointerSource.NONE:
			return false
		var art_pos: Vector2 = _screen_to_art(ev.position)
		if _begin_pointer_gesture(PointerSource.MOUSE, -1, art_pos):
			return true
		return false
	if _pointer_source == PointerSource.MOUSE:
		var art_pos: Vector2 = _screen_to_art(ev.position)
		_end_pointer_gesture(art_pos, false)
		return true
	return false


func _handle_mouse_motion(ev: InputEventMouseMotion) -> bool:
	var art_pos: Vector2 = _screen_to_art(ev.position)
	if _pointer_source == PointerSource.MOUSE and _active_action_id != &"":
		_update_pointer_gesture(art_pos)
		return true
	if _pointer_source == PointerSource.NONE:
		_update_hover(art_pos)
	return false


func _begin_pointer_gesture(source: PointerSource, touch_index: int, art_pos: Vector2) -> bool:
	var hit_prop: StringName = _pick_prop_at_art(art_pos)
	if hit_prop == &"" or not _action_by_prop_id.has(hit_prop):
		return false
	var action: TactilePropAction = _action_by_prop_id[hit_prop]
	if _is_completed(action.action_id):
		return false

	_reset_idle_clock()
	_pointer_source = source
	_active_touch_index = touch_index
	_active_action_id = action.action_id
	_active_prop_id = hit_prop
	_gesture_start_art = art_pos
	_gesture_last_art = art_pos
	_gesture_total_path_px = 0.0
	_gesture_hold_sec = 0.0
	_gesture_last_progress = float(_saved_progress.get(action.action_id, 0.0))

	_set_single_rim_focus(hit_prop, TactileProp.RIM_AMOUNT_PRESSED)
	_play_prop_press_sink(hit_prop)
	_set_stage_parallax_frozen(true)
	gesture_active_changed.emit(true)

	# For foggy glass, initial touch immediately responds with a damp finger press (art/05 §2.3).
	if action.gesture_kind == NarrativeTypes.GestureKind.DRAG_WIPE and not _tap_replace_drag:
		_paint_condensation_step(hit_prop, art_pos, art_pos)
	_sync_process_state()
	return true


func _update_pointer_gesture(art_pos: Vector2) -> void:
	if _active_action_id == &"" or not _actions_by_id.has(_active_action_id):
		return
	var action: TactilePropAction = _actions_by_id[_active_action_id]
	var prev_art: Vector2 = _gesture_last_art
	var step_vec: Vector2 = art_pos - prev_art
	var step_len: float = step_vec.length()
	_gesture_last_art = art_pos
	_gesture_total_path_px += step_len

	match action.gesture_kind:
		NarrativeTypes.GestureKind.DRAG_WIPE:
			if _tap_replace_drag:
				return
			var painter_prog: float = _paint_condensation_step(_active_prop_id, prev_art, art_pos)
			var threshold: float = action.drag_distance_px if action.drag_distance_px > 0.0 else DEFAULT_DRAG_THRESHOLD_PX
			var dist_prog: float = clampf(_gesture_total_path_px / threshold, 0.0, 1.0)
			var base_prog: float = float(_saved_progress.get(action.action_id, 0.0))
			var combined: float = clampf(maxf(base_prog, maxf(dist_prog, painter_prog)), 0.0, 1.0)
			_emit_drag_progress(action, combined, art_pos - _gesture_start_art)
			if combined >= 1.0:
				_complete_active_pointer_action(action)

		NarrativeTypes.GestureKind.SLIDE_OPEN:
			if _tap_replace_drag:
				return
			var threshold: float = action.drag_distance_px if action.drag_distance_px > 0.0 else DEFAULT_SLIDE_THRESHOLD_PX
			var drag_vec: Vector2 = art_pos - _gesture_start_art
			var effective_px: float = _compute_slide_distance_px(_active_prop_id, drag_vec, _gesture_total_path_px)
			var base_prog: float = float(_saved_progress.get(action.action_id, 0.0)) if _should_preserve_partial_progress(action, _active_prop_id) else 0.0
			var next_prog: float = clampf(base_prog + effective_px / threshold, 0.0, 1.0)
			_emit_drag_progress(action, next_prog, drag_vec)
			if next_prog >= 1.0:
				_complete_active_pointer_action(action)

		NarrativeTypes.GestureKind.HOLD_WARMTH, NarrativeTypes.GestureKind.VOICE_OR_HOLD:
			# Cancel gracefully if pointer wanders far away from the prop.
			if not _prop_contains_art_point(_active_prop_id, art_pos, HOLD_CANCEL_OFF_PROP_PAD_PX):
				cancel_active()

		NarrativeTypes.GestureKind.TAP_TOUCH:
			# Slight press follow; release decides tap vs cancel.
			_apply_prop_progress(_active_prop_id, 0.0, art_pos - _gesture_start_art, _resolve_verb(action))


func _end_pointer_gesture(art_pos: Vector2, is_touch: bool) -> void:
	if _active_action_id == &"" or not _actions_by_id.has(_active_action_id):
		_release_pointer_ownership()
		return
	var action: TactilePropAction = _actions_by_id[_active_action_id]
	var prop_id: StringName = _active_prop_id
	var moved_px: float = _gesture_start_art.distance_to(art_pos)
	var tap_limit: float = TAP_MAX_DRAG_TOUCH_PX if is_touch else TAP_MAX_DRAG_MOUSE_PX
	var inside_prop: bool = _prop_contains_art_point(prop_id, art_pos, 0.0)

	match action.gesture_kind:
		NarrativeTypes.GestureKind.TAP_TOUCH:
			if inside_prop and moved_px <= tap_limit and _gesture_total_path_px <= tap_limit * 1.5:
				_complete_active_pointer_action(action)
			else:
				cancel_active()

		NarrativeTypes.GestureKind.DRAG_WIPE:
			if _tap_replace_drag and inside_prop and moved_px <= tap_limit * 1.5:
				if _painters.has(prop_id):
					var painter: CondensationPainter = _painters[prop_id]
					if is_instance_valid(painter):
						painter.apply_tap_clear_arc()
				_complete_active_pointer_action(action)
			else:
				# Partial glass wipe is preserved physically; end active sequence calmly.
				_saved_progress[action.action_id] = maxf(float(_saved_progress.get(action.action_id, 0.0)), _gesture_last_progress)
				cancel_active()

		NarrativeTypes.GestureKind.SLIDE_OPEN:
			if _tap_replace_drag and inside_prop and moved_px <= tap_limit * 1.5:
				_complete_active_pointer_action(action)
			else:
				if _should_preserve_partial_progress(action, prop_id):
					_saved_progress[action.action_id] = maxf(float(_saved_progress.get(action.action_id, 0.0)), _gesture_last_progress)
				cancel_active()

		NarrativeTypes.GestureKind.HOLD_WARMTH, NarrativeTypes.GestureKind.VOICE_OR_HOLD:
			if _gesture_last_progress >= 1.0:
				_complete_active_pointer_action(action)
			else:
				cancel_active()


func _advance_hold_for_active(delta_sec: float) -> void:
	if delta_sec <= 0.0 or _active_action_id == &"" or not _actions_by_id.has(_active_action_id):
		return
	var action: TactilePropAction = _actions_by_id[_active_action_id]
	if _is_completed(action.action_id):
		return
	_gesture_hold_sec += delta_sec
	var required_sec: float = _hold_threshold_sec(action)
	var prog: float = clampf(_gesture_hold_sec / required_sec, 0.0, 1.0)
	_gesture_last_progress = prog
	_saved_progress[action.action_id] = maxf(float(_saved_progress.get(action.action_id, 0.0)), prog)
	_apply_prop_progress(_active_prop_id, prog, Vector2.ZERO, _resolve_verb(action))
	action_progressed.emit(action.action_id, prog)
	if prog >= 1.0:
		_complete_active_pointer_action(action)


func _complete_active_pointer_action(action: TactilePropAction) -> void:
	_release_pointer_ownership()
	_complete_action(action)


func _complete_action(action: TactilePropAction) -> void:
	if _is_completed(action.action_id):
		return
	_completed_actions[action.action_id] = true
	_saved_progress[action.action_id] = 1.0
	_keyboard_hold_active = false
	var verb: NarrativeTypes.GestureVerb = _resolve_verb(action)
	_play_prop_complete(SceneAtmospherePresets.canonical_prop_id(action.prop_node_id), verb)
	action_progressed.emit(action.action_id, 1.0)
	action_completed.emit(action.action_id)
	_reset_idle_scheduler(false)
	_sync_process_state()


func _release_pointer_ownership() -> void:
	var was_active: bool = _active_action_id != &""
	_pointer_source = PointerSource.NONE
	_active_touch_index = -1
	_active_action_id = &""
	_active_prop_id = &""
	_gesture_total_path_px = 0.0
	_gesture_hold_sec = 0.0
	_gesture_last_progress = 0.0
	if was_active:
		_set_stage_parallax_frozen(false)
		gesture_active_changed.emit(false)
	_sync_process_state()


func _emit_drag_progress(action: TactilePropAction, progress: float, drag_vec: Vector2) -> void:
	var clamped: float = clampf(progress, 0.0, 1.0)
	_gesture_last_progress = clamped
	_saved_progress[action.action_id] = clamped
	_apply_prop_progress(_active_prop_id, clamped, drag_vec, _resolve_verb(action))
	action_progressed.emit(action.action_id, clamped)


func _paint_condensation_step(prop_id: StringName, from_art: Vector2, to_art: Vector2) -> float:
	if not _painters.has(prop_id):
		return 0.0
	var painter: CondensationPainter = _painters[prop_id]
	if not is_instance_valid(painter):
		return 0.0
	var from_local: Vector2 = _art_to_prop_local(prop_id, from_art)
	var to_local: Vector2 = _art_to_prop_local(prop_id, to_art)
	var rect: Rect2 = _get_painter_rect(prop_id)
	return painter.paint_stroke_in_rect(from_local, to_local, rect)


func _compute_slide_distance_px(prop_id: StringName, drag_vec: Vector2, total_path_px: float) -> float:
	if _props.has(prop_id):
		var prop: TactileProp = _props[prop_id]
		if is_instance_valid(prop):
			if prop.is_rotary_dial:
				return total_path_px
			if prop.slide_axis.length_squared() > 0.001:
				var axis: Vector2 = prop.slide_axis.normalized()
				var projected: float = maxf(0.0, drag_vec.dot(axis))
				# Allow gentle tangential arc peeling/sliding without fighting strict axis lock.
				return maxf(projected, total_path_px * 0.55)
	return maxf(drag_vec.length(), total_path_px * 0.65)


func _update_hover(art_pos: Vector2) -> void:
	var hit_prop: StringName = _pick_prop_at_art(art_pos)
	if hit_prop == _hovered_prop_id:
		return
	_hovered_prop_id = hit_prop
	if hit_prop != &"":
		_reset_idle_clock()
		_set_single_rim_focus(hit_prop, TactileProp.RIM_AMOUNT_HOVER)
	else:
		_clear_all_rims()


func _handle_keyboard_accessibility_event(event: InputEvent) -> bool:
	if _actions.is_empty():
		return false
	if event.is_action_pressed(&"ui_focus_next") or event.is_action_pressed(&"ui_right"):
		return _cycle_keyboard_focus(1)
	if event.is_action_pressed(&"ui_focus_prev") or event.is_action_pressed(&"ui_left"):
		return _cycle_keyboard_focus(-1)
	if event.is_action_pressed(&"ui_accept"):
		var target: TactilePropAction = _focused_or_primary_action()
		if target == null:
			return false
		var target_prop_id: StringName = SceneAtmospherePresets.canonical_prop_id(target.prop_node_id)
		_set_single_rim_focus(target_prop_id, TactileProp.RIM_AMOUNT_PRESSED)
		if target.gesture_kind == NarrativeTypes.GestureKind.HOLD_WARMTH \
				or target.gesture_kind == NarrativeTypes.GestureKind.VOICE_OR_HOLD:
			_keyboard_hold_active = true
			_play_prop_press_sink(target_prop_id)
			_sync_process_state()
			return true
		submit_tap(target.action_id)
		return true
	if event.is_action_released(&"ui_accept") and _keyboard_hold_active:
		_keyboard_hold_active = false
		if _focused_prop_id != &"" and _action_by_prop_id.has(_focused_prop_id):
			submit_hold(_action_by_prop_id[_focused_prop_id].action_id, 0.0, false)
		_sync_process_state()
		return true
	return false


func _cycle_keyboard_focus(step: int) -> bool:
	var candidates: Array[TactilePropAction] = []
	for action: TactilePropAction in _actions:
		if not _is_completed(action.action_id) and action.prop_node_id != &"":
			candidates.append(action)
	if candidates.is_empty():
		return false
	_keyboard_focus_index = posmod(_keyboard_focus_index + step, candidates.size())
	var chosen: TactilePropAction = candidates[_keyboard_focus_index]
	_reset_idle_clock()
	_set_single_rim_focus(SceneAtmospherePresets.canonical_prop_id(chosen.prop_node_id), TactileProp.RIM_AMOUNT_HOVER)
	return true


func _focused_or_primary_action() -> TactilePropAction:
	if _focused_prop_id != &"" and _action_by_prop_id.has(_focused_prop_id):
		var focused: TactilePropAction = _action_by_prop_id[_focused_prop_id]
		if not _is_completed(focused.action_id):
			return focused
	var primary: TactilePropAction = _first_uncompleted_action()
	if primary != null:
		_focused_prop_id = SceneAtmospherePresets.canonical_prop_id(primary.prop_node_id)
	return primary


func _pick_prop_at_art(art_pos: Vector2) -> StringName:
	# Iterate reverse registration order so foreground props win ties cleanly.
	for i: int in range(_prop_order.size() - 1, -1, -1):
		var prop_id: StringName = _prop_order[i]
		if not _action_by_prop_id.has(prop_id):
			continue
		var action: TactilePropAction = _action_by_prop_id[prop_id]
		if _is_completed(action.action_id):
			continue
		if _prop_contains_art_point(prop_id, art_pos, 0.0):
			return prop_id
	return &""


func _prop_contains_art_point(prop_id: StringName, art_pos: Vector2, extra_pad_px: float) -> bool:
	if _props.has(prop_id):
		var prop: TactileProp = _props[prop_id]
		if is_instance_valid(prop):
			return prop.contains_art_point(art_pos, _art_root, extra_pad_px)
	if _plain_areas.has(prop_id):
		var area: Area2D = _plain_areas[prop_id]
		if is_instance_valid(area):
			var visual: CanvasItem = _plain_visuals.get(prop_id, null) as CanvasItem
			var local_pt: Vector2 = _art_to_prop_local(prop_id, art_pos)
			return TactileProp.area_contains_local_point(
				area,
				local_pt,
				visual,
				touch_padding_px + extra_pad_px,
				Vector2(144.0, 144.0)
			)
	return false


func _art_to_prop_local(prop_id: StringName, art_pos: Vector2) -> Vector2:
	if _props.has(prop_id):
		var prop: TactileProp = _props[prop_id]
		if is_instance_valid(prop):
			return prop.art_point_to_local(art_pos, _art_root)
	if _plain_areas.has(prop_id):
		var area: Area2D = _plain_areas[prop_id]
		if is_instance_valid(area):
			if area.is_inside_tree():
				var world_pt: Vector2 = _art_root.to_global(art_pos) if (_art_root != null and _art_root.is_inside_tree()) else art_pos
				return area.to_local(world_pt)
			return art_pos - area.position
	return art_pos


func _get_painter_rect(prop_id: StringName) -> Rect2:
	if _painter_rects.has(prop_id):
		return _painter_rects[prop_id]
	if _props.has(prop_id):
		var prop: TactileProp = _props[prop_id]
		if is_instance_valid(prop):
			return prop.get_interaction_rect_local()
	if _plain_areas.has(prop_id):
		var area: Area2D = _plain_areas[prop_id]
		if is_instance_valid(area):
			var visual: CanvasItem = _plain_visuals.get(prop_id, null) as CanvasItem
			return TactileProp.compute_area_rect_local(area, visual, Vector2(440.0, 260.0))
	return Rect2(Vector2(-220.0, -130.0), Vector2(440.0, 260.0))


func _screen_to_art(screen_pos: Vector2) -> Vector2:
	var world_pos: Vector2 = screen_pos
	var vp: Viewport = get_viewport()
	if vp != null:
		world_pos = vp.get_canvas_transform().affine_inverse() * screen_pos
	if _art_root != null and _art_root.is_inside_tree():
		return _art_root.to_local(world_pos)
	return world_pos


func _is_in_android_edge_guard(screen_pos: Vector2) -> bool:
	if android_edge_guard_px <= 0.0:
		return false
	var vp: Viewport = get_viewport()
	if vp == null:
		return false
	var vp_size: Vector2 = vp.get_visible_rect().size
	if vp_size.x <= android_edge_guard_px * 3.0 or vp_size.y <= android_edge_guard_px * 3.0:
		return false
	return screen_pos.x < android_edge_guard_px \
		or screen_pos.x > vp_size.x - android_edge_guard_px \
		or screen_pos.y < android_edge_guard_px \
		or screen_pos.y > vp_size.y - android_edge_guard_px


func _set_single_rim_focus(target_prop_id: StringName, amount: float) -> void:
	_focused_prop_id = target_prop_id
	for prop_id: StringName in _props.keys():
		var prop: TactileProp = _props[prop_id]
		if not is_instance_valid(prop):
			continue
		if prop_id == target_prop_id:
			prop.set_rim_focus(amount)
		else:
			prop.clear_rim_focus(0.0)
	for prop_id: StringName in _plain_visuals.keys():
		var visual: CanvasItem = _plain_visuals[prop_id]
		if not is_instance_valid(visual):
			continue
		if visual.material is ShaderMaterial:
			var sm: ShaderMaterial = visual.material as ShaderMaterial
			sm.set_shader_parameter(&"response_amount", amount if prop_id == target_prop_id else 0.0)


func _clear_all_rims() -> void:
	_focused_prop_id = &""
	for prop_id: StringName in _props.keys():
		var prop: TactileProp = _props[prop_id]
		if is_instance_valid(prop):
			prop.clear_rim_focus()
	for prop_id: StringName in _plain_visuals.keys():
		var visual: CanvasItem = _plain_visuals[prop_id]
		if is_instance_valid(visual) and visual.material is ShaderMaterial:
			(visual.material as ShaderMaterial).set_shader_parameter(&"response_amount", 0.0)


func _play_prop_self_teach(prop_id: StringName) -> void:
	_clear_all_rims()
	_focused_prop_id = prop_id
	if _props.has(prop_id):
		var prop: TactileProp = _props[prop_id]
		if is_instance_valid(prop):
			prop.play_self_teach_cue()
			return
	if _painters.has(prop_id):
		var painter: CondensationPainter = _painters[prop_id]
		if is_instance_valid(painter):
			painter.play_self_teach_slit()
	if _plain_visuals.has(prop_id):
		var visual: CanvasItem = _plain_visuals[prop_id]
		if is_instance_valid(visual) and visual.material is ShaderMaterial:
			(visual.material as ShaderMaterial).set_shader_parameter(&"response_amount", TactileProp.RIM_AMOUNT_SELF_TEACH)


func _play_prop_press_sink(prop_id: StringName) -> void:
	if _props.has(prop_id):
		var prop: TactileProp = _props[prop_id]
		if is_instance_valid(prop):
			prop.play_press_sink()


func _apply_prop_progress(
	prop_id: StringName,
	progress: float,
	drag_vec: Vector2,
	verb: NarrativeTypes.GestureVerb
) -> void:
	if _props.has(prop_id):
		var prop: TactileProp = _props[prop_id]
		if is_instance_valid(prop):
			prop.apply_gesture_progress(progress, drag_vec, verb)


func _play_prop_complete(prop_id: StringName, verb: NarrativeTypes.GestureVerb) -> void:
	if _props.has(prop_id):
		var prop: TactileProp = _props[prop_id]
		if is_instance_valid(prop):
			prop.play_complete_feedback(verb)
			return
	_clear_all_rims()


func _play_prop_cancel(prop_id: StringName) -> void:
	if _props.has(prop_id):
		var prop: TactileProp = _props[prop_id]
		if is_instance_valid(prop):
			prop.play_cancel_settle()
			return
	_clear_all_rims()


func _resolve_verb(action: TactilePropAction) -> NarrativeTypes.GestureVerb:
	if action == null:
		return NarrativeTypes.GestureVerb.HOLD
	match action.gesture_kind:
		NarrativeTypes.GestureKind.DRAG_WIPE:
			return NarrativeTypes.GestureVerb.WIPE
		NarrativeTypes.GestureKind.SLIDE_OPEN:
			if action.gesture_verb == NarrativeTypes.GestureVerb.POUR:
				return NarrativeTypes.GestureVerb.POUR
			return NarrativeTypes.GestureVerb.PEEL
		NarrativeTypes.GestureKind.TAP_TOUCH:
			if action.gesture_verb == NarrativeTypes.GestureVerb.FLIP:
				return NarrativeTypes.GestureVerb.FLIP
			return NarrativeTypes.GestureVerb.PLACE
		NarrativeTypes.GestureKind.HOLD_WARMTH, NarrativeTypes.GestureKind.VOICE_OR_HOLD:
			if action.gesture_verb == NarrativeTypes.GestureVerb.POUR:
				return NarrativeTypes.GestureVerb.POUR
			return NarrativeTypes.GestureVerb.HOLD
	return action.gesture_verb


func _hold_threshold_sec(action: TactilePropAction) -> float:
	if action.hold_fallback_sec > 0.0:
		return action.hold_fallback_sec
	return HOLD_MIN_THRESHOLD_SEC


func _should_preserve_partial_progress(action: TactilePropAction, prop_id: StringName) -> bool:
	if action.gesture_kind == NarrativeTypes.GestureKind.DRAG_WIPE:
		return true
	if _props.has(prop_id):
		var prop: TactileProp = _props[prop_id]
		if is_instance_valid(prop):
			return prop.preserve_partial_progress
	return false


func _first_uncompleted_action() -> TactilePropAction:
	for action: TactilePropAction in _actions:
		if not _is_completed(action.action_id):
			return action
	return null


func _is_completed(action_id: StringName) -> bool:
	return bool(_completed_actions.get(action_id, false))


func _reset_idle_scheduler(schedule_entry_teach: bool) -> void:
	_idle_sec = 0.0
	_idle_hint_count = 0
	_entry_teach_pending = schedule_entry_teach and not _actions.is_empty()
	_entry_teach_elapsed_sec = 0.0
	var primary: TactilePropAction = _first_uncompleted_action()
	if primary != null and primary.idle_hint_delay_sec > 0.0:
		_next_idle_hint_sec = primary.idle_hint_delay_sec
	else:
		_next_idle_hint_sec = 2.5


func _reset_idle_clock() -> void:
	_idle_sec = 0.0
	_entry_teach_pending = false


func _sync_process_state() -> void:
	if not _enabled:
		set_process(false)
		return
	var active_hold: bool = false
	if _active_action_id != &"" and _actions_by_id.has(_active_action_id):
		var act: TactilePropAction = _actions_by_id[_active_action_id]
		active_hold = act.gesture_kind == NarrativeTypes.GestureKind.HOLD_WARMTH \
			or act.gesture_kind == NarrativeTypes.GestureKind.VOICE_OR_HOLD
	var needs_idle: bool = _first_uncompleted_action() != null \
		and (_entry_teach_pending or _idle_hint_count < MAX_IDLE_HINTS_PER_EVENT)
	set_process(active_hold or _keyboard_hold_active or needs_idle)


func _set_stage_parallax_frozen(frozen: bool) -> void:
	if _camera_rig != null and is_instance_valid(_camera_rig) and _camera_rig.has_method(&"freeze_for_gesture"):
		_camera_rig.call(&"freeze_for_gesture", frozen)
	elif _stage != null and is_instance_valid(_stage) and _stage.has_method(&"freeze_parallax_for_gesture"):
		_stage.call(&"freeze_parallax_for_gesture", frozen)
	elif _stage != null and is_instance_valid(_stage) and _stage.has_method(&"freeze_for_gesture"):
		_stage.call(&"freeze_for_gesture", frozen)


func _discover_stage_props(root: Node) -> void:
	for child: Node in root.get_children():
		if child is TactileProp:
			var tp: TactileProp = child as TactileProp
			var pid: StringName = SceneAtmospherePresets.canonical_prop_id(tp.prop_node_id if tp.prop_node_id != &"" else StringName(tp.name))
			register_prop(pid, tp)
		elif child is CondensationPainter:
			var cp: CondensationPainter = child as CondensationPainter
			var parent_prop: TactileProp = child.get_parent() as TactileProp
			if parent_prop != null:
				var pid: StringName = SceneAtmospherePresets.canonical_prop_id(parent_prop.prop_node_id if parent_prop.prop_node_id != &"" else StringName(parent_prop.name))
				register_condensation_painter(pid, cp, parent_prop.get_interaction_rect_local())
		_discover_stage_props(child)


func _on_stage_prop_ready(prop_id: StringName, hit_area: Area2D, visual: CanvasItem) -> void:
	register_prop_binding(SceneAtmospherePresets.canonical_prop_id(prop_id), hit_area, visual)


func _on_painter_wipe_progress(cleared_ratio: float, _normalized_progress: float, prop_id: StringName) -> void:
	wipe_progress_changed.emit(SceneAtmospherePresets.canonical_prop_id(prop_id), cleared_ratio)


func _disconnect_stage() -> void:
	if _stage != null and is_instance_valid(_stage):
		var cb := Callable(self, "_on_stage_prop_ready")
		if _stage.has_signal(&"prop_ready") and _stage.is_connected(&"prop_ready", cb):
			_stage.disconnect(&"prop_ready", cb)
	_stage = null
	_art_root = null
	_camera_rig = null


func _clear_stage_bindings() -> void:
	_props.clear()
	_plain_areas.clear()
	_plain_visuals.clear()
	_painters.clear()
	_painter_rects.clear()
	_prop_order.clear()
