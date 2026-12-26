extends Node
## EventBus (Autoload #1). 14 flat frozen signals + three bridges (room/ledger/audio).
## Payload dictionaries are duplicated (deep) before emit; Node references are never cached.

@warning_ignore("unused_signal")
signal light_phase_changed(phase: String, duration: float)
@warning_ignore("unused_signal")
signal quadrant_changed(quad_id: String, instant: bool)
@warning_ignore("unused_signal")
signal node_loaded(node_id: String, day: int)
@warning_ignore("unused_signal")
signal node_committed(payload: Dictionary)
@warning_ignore("unused_signal")
signal entry_recorded(entry: Dictionary)
@warning_ignore("unused_signal")
signal entry_hard_deleted(entry_id: String, state_epoch: int, affected_props: Array)
@warning_ignore("unused_signal")
signal prop_state_changed(prop_id: String, state_name: String, bound_entry_id: String)
@warning_ignore("unused_signal")
signal visual_audio_cue(cue_id: String, caption_text: String, quad_id: String, world_pos: Vector3)
@warning_ignore("unused_signal")
signal crisis_gate_triggered(source_node: String)
@warning_ignore("unused_signal")
signal settings_changed(settings: Dictionary)
@warning_ignore("unused_signal")
signal cursor_stage_changed(stage: int)
@warning_ignore("unused_signal")
signal ritual_completed(ritual_id: String, payload: Dictionary)
@warning_ignore("unused_signal")
signal hint_requested(tier: int)
@warning_ignore("unused_signal")
signal board_hitstop_requested(duration_sec: float)


class _BridgeBase extends RefCounted:
	## Disconnect every listener from every signal declared on this object.
	func disconnect_all() -> void:
		for sig_info: Dictionary in get_signal_list():
			var sig_name: StringName = StringName(String(sig_info.get("name", "")))
			if sig_name == &"":
				continue
			for conn: Dictionary in get_signal_connection_list(sig_name):
				var cb: Callable = conn.get("callable", Callable())
				if is_connected(sig_name, cb):
					disconnect(sig_name, cb)


class RoomBridge extends _BridgeBase:
	@warning_ignore("unused_signal")
	signal camera_focus_requested(cam_id: String, quad_id: String, instant: bool)
	@warning_ignore("unused_signal")
	signal light_phase_changed(light_phase: String, duration: float, act_idx: int)
	@warning_ignore("unused_signal")
	signal verb_intent_dispatched(intent: Dictionary)
	@warning_ignore("unused_signal")
	signal verb_feedback_emitted(evt: Dictionary)
	@warning_ignore("unused_signal")
	signal scene_completed(commit_payload: Dictionary)


class LedgerBridge extends _BridgeBase:
	@warning_ignore("unused_signal")
	signal entry_committed(entry_id: String, state_epoch: int, payload: Dictionary)
	@warning_ignore("unused_signal")
	signal entry_hard_deleted(entry_id: String, state_epoch: int, affected_props: Array[String])
	@warning_ignore("unused_signal")
	signal prop_state_changed(prop_id: String, quadrant: String, new_state: String, bound_entry_id: String)
	@warning_ignore("unused_signal")
	signal cursor_stage_changed(new_stage: int, unlocked_verb: String)
	@warning_ignore("unused_signal")
	signal safety_boundary_changed(rule_id: String, enabled: bool)
	@warning_ignore("unused_signal")
	signal ledger_committed(slot_id: String, state_epoch: int, entry_id: String)


class AudioBridge extends _BridgeBase:
	@warning_ignore("unused_signal")
	signal ambience_cue_requested(phase_id: String, weather_id: String, fade_sec: float)
	@warning_ignore("unused_signal")
	signal foley_triggered(sfx_id: String, params: Dictionary)
	@warning_ignore("unused_signal")
	signal bus_config_changed(bus_name: String, db: float, muted: bool)


var room: RoomBridge = RoomBridge.new()
var ledger: LedgerBridge = LedgerBridge.new()
var audio: AudioBridge = AudioBridge.new()


func publish_entry_recorded(slot_id: String, state_epoch: int, entry: Dictionary) -> void:
	var snapshot: Dictionary = entry.duplicate(true)
	var entry_id: String = String(snapshot.get("entry_id", snapshot.get("id", "")))
	entry_recorded.emit(snapshot)
	ledger.entry_committed.emit(entry_id, state_epoch, snapshot.duplicate(true))
	ledger.ledger_committed.emit(slot_id, state_epoch, entry_id)


func publish_entry_hard_deleted(entry_id: String, state_epoch: int, affected_props: Array) -> void:
	var props: Array = affected_props.duplicate(true)
	var typed: Array[String] = []
	for p: Variant in props:
		typed.append(String(p))
	entry_hard_deleted.emit(entry_id, state_epoch, props)
	ledger.entry_hard_deleted.emit(entry_id, state_epoch, typed)


func publish_prop_state(prop_id: String, quadrant: String, state_name: String, bound_entry_id: String) -> void:
	prop_state_changed.emit(prop_id, state_name, bound_entry_id)
	ledger.prop_state_changed.emit(prop_id, quadrant, state_name, bound_entry_id)


func publish_cursor_stage(stage: int, unlocked_verb: String = "") -> void:
	cursor_stage_changed.emit(stage)
	ledger.cursor_stage_changed.emit(stage, unlocked_verb)


func publish_light_phase(phase: String, duration: float, act_idx: int = -1) -> void:
	light_phase_changed.emit(phase, duration)
	room.light_phase_changed.emit(phase, duration, act_idx)


func publish_visual_audio_cue(cue_id: String, caption_text: String, quad_id: String = "QUAD_DESK", world_pos: Vector3 = Vector3.ZERO) -> void:
	visual_audio_cue.emit(cue_id, caption_text, quad_id, world_pos)


func publish_settings(settings: Dictionary) -> void:
	settings_changed.emit(settings.duplicate(true))


func request_board_hitstop(duration_sec: float = 0.035) -> void:
	board_hitstop_requested.emit(duration_sec)


func prepare_shutdown() -> void:
	disconnect_all_bridges()


func disconnect_all_bridges() -> void:
	for sig_info: Dictionary in get_signal_list():
		var sig_name: StringName = StringName(String(sig_info.get("name", "")))
		if sig_name == &"":
			continue
		# Only signals declared in this script (flat bus), not Node built-ins.
		if not _is_flat_signal(sig_name):
			continue
		for conn: Dictionary in get_signal_connection_list(sig_name):
			var cb: Callable = conn.get("callable", Callable())
			if is_connected(sig_name, cb):
				disconnect(sig_name, cb)
	room.disconnect_all()
	ledger.disconnect_all()
	audio.disconnect_all()


func _is_flat_signal(sig_name: StringName) -> bool:
	for sd: Dictionary in get_script().get_script_signal_list():
		if StringName(String(sd.get("name", ""))) == sig_name:
			return true
	return false


func _exit_tree() -> void:
	disconnect_all_bridges()
