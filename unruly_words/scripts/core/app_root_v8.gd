class_name AppRootV8
extends Node
## v8.0 top-level scene & live gameplay coordinator bridging 7 layers + 3 Autoloads.
## Wires real 3D desk mouse/touch raycasting, WordBoard 3D tiles, Red Cursor Lv.1-5 + Second Pen,
## GameplayStageUI (life packs, dual positive actions, insert chips, Route_Keep, rituals, aftermath),
## SoulLedger commits + PropsRelayManager 3D prop evolution/hard-delete rollback, and 3 playable tracks.

@warning_ignore("unused_signal")
signal app_state_changed(new_state: String)
@warning_ignore("unused_signal")
signal gallery_mode_entered(status: Dictionary)
@warning_ignore("unused_signal")
signal smoke_completed(report: Dictionary)

const QUADRANTS: Array[String] = ["QUAD_DESK", "QUAD_WINDOW", "QUAD_KITCHEN_CORNER", "QUAD_SHELF"]
const PHASES: Array[String] = ["night", "lamp", "overcast", "dusk", "morning"]
const INTERLUDE_RITUAL_MAP: Dictionary = {
	"INT_01": {"ritual_id": "ritual_window_wipe", "quadrant": "QUAD_WINDOW", "desc": "窗外正下着细雨。按住或在镜面上轻轻擦开雾气，透一口气。"},
	"INT_02": {"ritual_id": "ritual_fridge_fold", "quadrant": "QUAD_KITCHEN_CORNER", "desc": "冰箱门上贴着上周日留下的折纸便签。按住慢慢展开它。"},
	"INT_03": {"ritual_id": "ritual_polaroid", "quadrant": "QUAD_SHELF", "desc": "书架上多了一张刚显影的拍立得。按住轻拂相纸边缘，看清留下来的光。"},
	"INT_04": {"ritual_id": "ritual_wax_seal", "quadrant": "QUAD_DESK", "desc": "桌边备好了温热的琥珀火漆。按住 0.8 秒落下一枚轻印。"},
}
const MODULE_PATHS: Dictionary = {
	"EventBus": "res://scripts/core/event_bus.gd", "SoulLedger": "res://scripts/core/soul_ledger.gd",
	"AudioDirector": "res://scripts/audio/audio_director.gd", "LifecycleGuard": "res://scripts/core/lifecycle_guard.gd",
	"RenderTierManager": "res://scripts/core/render_tier_manager.gd", "TileTextureBaker": "res://scripts/core/tile_texture_baker.gd",
	"InputRouter": "res://scripts/core/input_router.gd", "ConfigRegistry": "res://scripts/domain/config_registry.gd",
	"TokenAlgebra": "res://scripts/domain/token_algebra.gd", "SafetyGuardrails": "res://scripts/domain/safety_guardrails.gd",
	"DeskCodeCodec": "res://scripts/mechanics/desk_code_codec.gd", "ModelSlots": "res://scripts/model_slots.gd",
	"RoomQuadrants": "res://scripts/world/room_quadrants.gd", "LightingDirector": "res://scripts/world/lighting_director.gd",
	"CameraRig": "res://scripts/world/camera_rig.gd", "PropsRelayManager": "res://scripts/world/props_relay_manager.gd",
	"PolaroidGallery3D": "res://scripts/world/polaroid_gallery_3d.gd", "VfxCoordinator": "res://scripts/world/vfx_coordinator.gd",
	"FinaleMatchCutDirector": "res://scripts/world/finale_match_cut_director.gd", "WordBoard": "res://scripts/mechanics/word_board.gd",
	"CursorController": "res://scripts/mechanics/cursor_controller.gd", "TactileRituals": "res://scripts/mechanics/tactile_rituals.gd",
	"LevelRunnerV8": "res://scripts/mechanics/level_runner_v8.gd", "EditorialTheme": "res://scripts/ui/editorial_theme.gd",
	"HudShell": "res://scripts/ui/hud_shell.gd", "GameplayStageUI": "res://scripts/ui/gameplay_stage_ui.gd",
	"TitleAndSlotsUI": "res://scripts/ui/title_and_slots_ui.gd",
	"OnboardingNotesUI": "res://scripts/ui/onboarding_notes_ui.gd", "JournalDrawerUI": "res://scripts/ui/journal_drawer_ui.gd",
	"FinaleReceiptUI": "res://scripts/ui/finale_receipt_ui.gd", "SettingsA11yUI": "res://scripts/ui/settings_a11y_ui.gd",
	"CodexShelfUI": "res://scripts/ui/codex_shelf_ui.gd", "CrisisSafetyOverlay": "res://scripts/ui/crisis_safety_overlay.gd",
}

var auto_parse_cli: bool = true
var perform_quit_on_smoke: bool = true
var event_bus: Node = null
var soul_ledger: Node = null
var audio_director: Node = null
var lifecycle_guard: Node = null
var render_tier_manager: Node = null
var tile_texture_baker: Node = null
var input_router: Node = null
var config_registry: RefCounted = null
var token_algebra: RefCounted = null
var safety_guardrails: RefCounted = null
var world_root: Node3D = null
var room_quadrants: Node = null
var lighting_director: Node = null
var camera_rig: Node = null
var props_relay: Node = null
var polaroid_gallery: Node = null
var finale_director: Node = null
var vfx_coordinator: Node = null
var word_board: Node = null
var cursor_controller: Node = null
var tactile_rituals: Node = null
var level_runner: Node = null
var ui_layer: CanvasLayer = null
var ui_root: Control = null
var hud_shell: Node = null
var gameplay_stage_ui: Node = null
var title_slots_ui: Node = null
var onboarding_ui: Node = null
var journal_drawer_ui: Node = null
var finale_receipt_ui: Node = null
var settings_a11y_ui: Node = null
var codex_shelf_ui: Node = null
var crisis_overlay: Node = null
var app_state: String = "BOOT"
var current_quadrant: String = "QUAD_DESK"
var current_phase: String = "night"
var gallery_mode: bool = false
var smoke_mode: bool = false

var _owned_services: Array[Node] = []
var _connections: Array[Dictionary] = []
var _loaded_modules: Array[String] = []
var _missing_modules: Array[String] = []
var _quitting: bool = false

# --- Live interactive state ---
var _legacy_track_node: Node = null
var _current_node_id: String = ""
var _current_node_type: String = "MAIN_PUZZLE"
var _current_level_meta: Dictionary = {}
var _current_scene_data: Dictionary = {}
var _current_route_pack: String = "L2"
var _current_route_arc: String = "D"
var _current_pronoun: String = "TA"
var _tap_replace_drag: bool = false
var _do_not_prompt_reconcile: bool = false
var _modal_blocking: bool = false
var _aftermath_open: bool = false
var _pending_advance_after_commit: bool = false

var _pointer_down: bool = false
var _pointer_right: bool = false
var _marquee_mode_active: bool = false
var _drag_start_screen: Vector2 = Vector2.ZERO
var _drag_start_xz: Vector2 = Vector2.ZERO
var _drag_cur_xz: Vector2 = Vector2.ZERO
var _drag_start_token: int = -1
var _drag_peak_span: float = 0.0
var _drag_retreat_ratio: float = 0.0
var _active_stroke_pts: Array[Vector2] = []
var _imprint_holding: bool = false
var _imprint_hold_sec: float = 0.0
var _active_touch_id: int = -1

var _active_ritual_id: String = ""
var _ritual_holding: bool = false
var _enter_key_tween: Tween = null


func _ready() -> void:
	if get_tree() != null: get_tree().auto_accept_quit = false
	var args := PackedStringArray()
	args.append_array(OS.get_cmdline_args())
	args.append_array(OS.get_cmdline_user_args())
	if auto_parse_cli:
		smoke_mode = "--v8-smoke" in args
		gallery_mode = "--v8-gallery" in args
		if not smoke_mode and not gallery_mode and ("--smoke-test" in args or "--capture-shots" in args or "--letter" in args):
			var legacy_scene: Resource = load("res://scenes/main.tscn")
			if legacy_scene is PackedScene:
				var legacy_inst: Node = (legacy_scene as PackedScene).instantiate()
				legacy_inst.name = "LegacyMainBridge"
				add_child(legacy_inst)
				_set_app_state("LEGACY_BRIDGE")
				return
	_bootstrap_autoloads_and_core()
	_bootstrap_world_and_mechanics()
	_bootstrap_ui_suite()
	_call_if(lifecycle_guard, "register_shutdown_hook", [Callable(self, "_on_lifecycle_shutdown_hook")])
	_bridge_signals()
	_apply_initial_theme_and_settings()
	if gallery_mode: _enter_gallery_mode()
	elif smoke_mode: call_deferred("_execute_cli_smoke")
	else: show_title_screen()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST: request_quit(0)
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _legacy_track_node != null: _exit_legacy_track()
		else: _on_pause_toggle_requested()


func _process(delta: float) -> void:
	if delta <= 0.0 or _quitting or app_state != "PLAYING" or _legacy_track_node != null:
		return
	# Advance 0.8s imprint hold when player holds pointer on Lv.5 imprint blank
	if _imprint_holding and not _modal_blocking and not _aftermath_open:
		_imprint_hold_sec += delta
		var res_v: Variant = _call_if(word_board, "dispatch_verb", ["VERB_IMPRINT", {
			"hold_sec": _imprint_hold_sec,
			"cursor_stage": int(_call_if(cursor_controller, "get_stage")) if cursor_controller != null else 5,
			"target_text": "我",
		}])
		_sync_stage_ui_from_board()
		if res_v is Dictionary and bool((res_v as Dictionary).get("imprinted", false)):
			_imprint_holding = false
			_call_if(audio_director, "play", ["unlock"])
			_call_if(gameplay_stage_ui, "show_feedback_toast", ["「我」落在了纸面上，敲回车或点落笔即可收进这一页。", "warm"])

	# Advance active interlude / tactile ritual (hold progress OR gentle 6s/8s idle equivalent)
	if not _active_ritual_id.is_empty() and not _modal_blocking and not _aftermath_open and tactile_rituals != null:
		var st_v: Variant = null
		if _ritual_holding:
			st_v = _call_if(tactile_rituals, "update_ritual", [_active_ritual_id, delta, true, 1.0])
			if _active_ritual_id == "ritual_window_wipe":
				var p_now: float = float((st_v as Dictionary).get("progress", 0.0)) if st_v is Dictionary else 0.0
				_call_if(room_quadrants, "wipe_mirror", [Vector2(0.25 + p_now * 0.50, 0.45 + sin(p_now * PI) * 0.14), 0.18])
		else:
			st_v = _call_if(tactile_rituals, "tick_idle", [_active_ritual_id, delta])
		if st_v is Dictionary:
			var st: Dictionary = st_v as Dictionary
			var prog: float = float(st.get("progress", 0.0))
			if bool(st.get("completed", false)):
				_complete_active_ritual(st)
			elif _ritual_holding:
				_call_if(gameplay_stage_ui, "update_ritual_progress", [_active_ritual_id, prog, "慢慢感受这一刻……"])


func _unhandled_input(event: InputEvent) -> void:
	if _quitting or app_state != "PLAYING" or _legacy_track_node != null or _modal_blocking or _aftermath_open:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var ke: InputEventKey = event as InputEventKey
		match ke.keycode:
			KEY_ENTER, KEY_KP_ENTER:
				_on_commit_requested()
				get_viewport().set_input_as_handled()
			KEY_Z, KEY_BACKSPACE:
				_on_undo_requested()
				get_viewport().set_input_as_handled()
			KEY_R:
				_on_restart_node_requested()
				get_viewport().set_input_as_handled()
			KEY_M:
				_on_stage_marquee_toggled(not _marquee_mode_active)
				get_viewport().set_input_as_handled()
			KEY_J:
				_on_journal_toggle_requested()
				get_viewport().set_input_as_handled()
			KEY_Q:
				_on_quadrant_cycle_requested(1)
				get_viewport().set_input_as_handled()
			KEY_ESCAPE:
				_on_pause_toggle_requested()
				get_viewport().set_input_as_handled()
		return

	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed and _active_touch_id < 0:
			_active_touch_id = st.index
			_handle_desk_pointer_down(st.position, false)
		elif not st.pressed and st.index == _active_touch_id:
			_active_touch_id = -1
			_handle_desk_pointer_up(st.position, false)
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		if sd.index == _active_touch_id:
			_handle_desk_pointer_move(sd.position)
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		_handle_desk_pointer_move((event as InputEventMouseMotion).position)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			var is_right: bool = mb.button_index == MOUSE_BUTTON_RIGHT or mb.shift_pressed
			if mb.pressed:
				_handle_desk_pointer_down(mb.position, is_right)
			else:
				_handle_desk_pointer_up(mb.position, is_right)


func _raycast_desk_xz(screen_pos: Vector2) -> Vector2:
	var cam_v: Variant = _call_if(camera_rig, "get_camera")
	if not (cam_v is Camera3D):
		return Vector2.ZERO
	var cam: Camera3D = cam_v as Camera3D
	var origin: Vector3 = cam.project_ray_origin(screen_pos)
	var dir: Vector3 = cam.project_ray_normal(screen_pos)
	var hit: Variant = Plane(Vector3.UP, 0.045).intersects_ray(origin, dir)
	if hit is Vector3:
		var h: Vector3 = hit as Vector3
		return Vector2(clampf(h.x, -1.55, 1.55), clampf(h.z, -0.95, 0.85))
	return _drag_cur_xz


func _update_cursor_world_pos(desk_xz: Vector2) -> void:
	if cursor_controller is Node3D:
		(cursor_controller as Node3D).position = Vector3(
			clampf(desk_xz.x, -1.25, 1.25),
			0.018,
			clampf(desk_xz.y, -0.68, 0.56)
		)


func _handle_desk_pointer_move(screen_pos: Vector2) -> void:
	var vp: Viewport = get_viewport()
	if vp != null and not _pointer_down:
		var sz: Vector2 = vp.get_visible_rect().size
		if sz.x > 1.0 and sz.y > 1.0:
			_call_if(camera_rig, "set_parallax", [screen_pos / sz * 2.0 - Vector2.ONE])

	if current_quadrant == "QUAD_WINDOW" and _pointer_down:
		var uv := Vector2(clampf((screen_pos.x - 760.0) / 360.0, 0.0, 1.0), clampf((screen_pos.y - 260.0) / 340.0, 0.0, 1.0))
		_call_if(room_quadrants, "wipe_mirror", [uv, 0.14])
		if _active_ritual_id == "ritual_window_wipe":
			_ritual_holding = true
		return

	if current_quadrant != "QUAD_DESK":
		return
	var desk_xz: Vector2 = _raycast_desk_xz(screen_pos)
	_drag_cur_xz = desk_xz
	_update_cursor_world_pos(desk_xz)

	if _current_node_type != "MAIN_PUZZLE":
		return

	if not _pointer_down:
		var hov_v: Variant = _call_if(word_board, "pick_token_at_desk", [desk_xz, 0.035])
		_call_if(word_board, "set_hovered_token", [int(hov_v) if hov_v != null else -1])
		return

	_active_stroke_pts.append(desk_xz)
	if _pointer_right or _marquee_mode_active:
		_call_if(word_board, "set_live_marquee_box", [true, _drag_start_xz, desk_xz])
		return

	if _imprint_holding and desk_xz.distance_to(_drag_start_xz) > 0.14:
		_imprint_holding = false
		_imprint_hold_sec = 0.0

	var cur_span: float = absf(desk_xz.x - _drag_start_xz.x)
	_drag_peak_span = maxf(_drag_peak_span, cur_span)
	_drag_retreat_ratio = clampf(1.0 - (cur_span / maxf(_drag_peak_span, 0.001)), 0.0, 1.0) if _drag_peak_span > 0.06 else 0.0
	_call_if(word_board, "set_live_strike_preview", [true, _drag_start_xz, desk_xz, _drag_retreat_ratio])


func _handle_desk_pointer_down(screen_pos: Vector2, is_right: bool) -> void:
	_pointer_down = true
	_pointer_right = is_right
	_drag_start_screen = screen_pos
	_drag_start_xz = _raycast_desk_xz(screen_pos)
	_drag_cur_xz = _drag_start_xz
	_drag_peak_span = 0.0
	_drag_retreat_ratio = 0.0
	_active_stroke_pts.clear()
	_active_stroke_pts.append(_drag_start_xz)
	_imprint_holding = false
	_imprint_hold_sec = 0.0
	_call_if(camera_rig, "set_drag_ray_locked", [true])

	if current_quadrant == "QUAD_WINDOW":
		if _active_ritual_id == "ritual_window_wipe":
			_ritual_holding = true
			_call_if(tactile_rituals, "begin_ritual", ["ritual_window_wipe"])
		return

	if current_quadrant != "QUAD_DESK":
		return
	_update_cursor_world_pos(_drag_start_xz)
	if _current_node_type != "MAIN_PUZZLE":
		return

	var hit_v: Variant = _call_if(word_board, "pick_token_at_desk", [_drag_start_xz, 0.04])
	_drag_start_token = int(hit_v) if hit_v != null else -1
	var verbs: Array = _current_level_meta.get("verbs", []) as Array
	if not is_right and not _marquee_mode_active:
		if verbs.has("VERB_IMPRINT") and _drag_start_token >= 0:
			_imprint_holding = true
			_imprint_hold_sec = 0.0
		_call_if(audio_director, "play", ["scratch"])


func _handle_desk_pointer_up(screen_pos: Vector2, is_right: bool) -> void:
	if not _pointer_down:
		return
	_pointer_down = false
	_imprint_holding = false
	_call_if(camera_rig, "set_drag_ray_locked", [false])
	_call_if(word_board, "set_live_strike_preview", [false, Vector2.ZERO, Vector2.ZERO, 0.0])
	_call_if(word_board, "set_live_marquee_box", [false, Vector2.ZERO, Vector2.ZERO])

	if current_quadrant == "QUAD_WINDOW" and _ritual_holding:
		_ritual_holding = false
		_on_stage_ritual_hold_changed("ritual_window_wipe", false)
		return

	if current_quadrant != "QUAD_DESK":
		return
	var end_xz: Vector2 = _raycast_desk_xz(screen_pos)
	_drag_cur_xz = end_xz
	_update_cursor_world_pos(end_xz)

	var click_dist: float = screen_pos.distance_to(_drag_start_screen)
	# Direct 3D Big Red Enter Key hit check (X≈1.18, Z≈0.08)
	if click_dist < 24.0 and end_xz.distance_to(Vector2(1.18, 0.08)) <= 0.22:
		_on_commit_requested()
		return
	# Direct 3D face-down phone tap (X≈-0.96, Z≈0.34)
	if click_dist < 24.0 and end_xz.distance_to(Vector2(-0.96, 0.34)) <= 0.16:
		_call_if(audio_director, "play_ritual_cue", ["ritual_phone_facedown", "commit"])
		_call_if(gameplay_stage_ui, "show_feedback_toast", ["急事会响第二声。扣下的是不用立刻答的红点。", "warm"])
		return

	if _current_node_type != "MAIN_PUZZLE":
		return

	var verbs: Array = _current_level_meta.get("verbs", []) as Array
	var obstacles: Array = _current_level_meta.get("obstacles", []) as Array

	# 1. Marquee / Corral box release
	if is_right or _pointer_right or _marquee_mode_active:
		var boxed_v: Variant = _call_if(word_board, "pick_tokens_in_rect", [_drag_start_xz, end_xz])
		var boxed: Array = boxed_v as Array if boxed_v is Array else []
		if not boxed.is_empty():
			var verb_box: String = "VERB_CORRAL" if verbs.has("VERB_CORRAL") else "VERB_MARQUEE"
			_call_if(word_board, "dispatch_verb", [verb_box, {"selected_indices": boxed, "target_index": int(boxed[0]), "marquee_indices": boxed}])
			_call_if(audio_director, "play", ["screech"])
			_call_if(gameplay_stage_ui, "show_feedback_toast", ["已框住这组字块，可以继续划掉或挪开。", "warm"])
		_marquee_mode_active = false
		_sync_stage_ui_from_board()
		return

	# 2. 45% drag-back reversible strike retreat (zero penalty!)
	if _drag_retreat_ratio >= 0.45 and _drag_peak_span >= 0.08:
		_call_if(audio_director, "play", ["paper_rustle"])
		_call_if(gameplay_stage_ui, "show_feedback_toast", ["收回来也没关系，笔迹已经轻轻退回去了。", "warm"])
		return

	var end_tok_v: Variant = _call_if(word_board, "pick_token_at_desk", [end_xz, 0.045])
	var end_tok: int = int(end_tok_v) if end_tok_v != null else -1

	# 3. Single tap on tile (tap_replace_drag accessibility OR Origami Flip OR Overwrite)
	if click_dist < 18.0 and _drag_start_token >= 0:
		if obstacles.has("OBS_ORIGAMI_FLIP"):
			_call_if(word_board, "dispatch_verb", ["OBS_ORIGAMI_FLIP", {"index": _drag_start_token, "flip": true}])
			_call_if(audio_director, "play", ["paper_rustle"])
			_sync_stage_ui_from_board()
			return
		if _tap_replace_drag or verbs.has("VERB_STRIKE"):
			var tap_res: Variant = _call_if(word_board, "dispatch_verb", ["VERB_STRIKE", {"index": _drag_start_token, "span_coverage": 0.90, "retreat_ratio": 0.0}])
			_handle_verb_result_feedback(tap_res)
			_sync_stage_ui_from_board()
			return

	# 4. Reorder / Wedge drag between two tokens
	if _drag_start_token >= 0 and end_tok >= 0 and end_tok != _drag_start_token and (verbs.has("VERB_REORDER") or verbs.has("VERB_WEDGE")):
		if verbs.has("VERB_WEDGE") and obstacles.has("OBS_ELASTIC_SEAM"):
			var gap_ratio: float = clampf(absf(end_xz.x - _drag_start_xz.x) / 0.22, 0.0, 1.0)
			var w_res: Variant = _call_if(word_board, "dispatch_verb", ["VERB_WEDGE", {"seam_gap": maxf(gap_ratio, 0.65), "from_index": _drag_start_token, "to_index": end_tok}])
			_handle_verb_result_feedback(w_res)
		else:
			var r_res: Variant = _call_if(word_board, "dispatch_verb", ["VERB_REORDER", {"from_index": _drag_start_token, "to_index": end_tok}])
			_handle_verb_result_feedback(r_res)
		_sync_stage_ui_from_board()
		return

	# 5. Horizontal stroke crossing one or more tiles -> VERB_STRIKE
	var crossed_v: Variant = _call_if(word_board, "pick_tokens_crossed_by_segment", [_drag_start_xz, end_xz])
	var crossed: Array = crossed_v as Array if crossed_v is Array else []
	if not crossed.is_empty() and absf(end_xz.x - _drag_start_xz.x) >= 0.045:
		if _current_node_id == "LVL_01" and _active_stroke_pts.size() >= 2:
			_call_if(cursor_controller, "record_day1_trail", [_active_stroke_pts])
		var any_applied: bool = false
		var last_res: Variant = null
		for tidx_v: Variant in crossed:
			last_res = _call_if(word_board, "dispatch_verb", ["VERB_STRIKE", {"index": int(tidx_v), "span_coverage": 0.92, "retreat_ratio": _drag_retreat_ratio}])
			if last_res is Dictionary and bool((last_res as Dictionary).get("applied", false)):
				any_applied = true
		if any_applied:
			_call_if(audio_director, "play", ["crack"])
		else:
			_handle_verb_result_feedback(last_res)
		_sync_stage_ui_from_board()


func _handle_verb_result_feedback(res: Variant) -> void:
	if not (res is Dictionary):
		return
	var rd: Dictionary = res as Dictionary
	var blocked: String = str(rd.get("blocked_by", ""))
	if blocked == "OBS_BOLT":
		_call_if(audio_director, "play", ["thud"])
		_call_if(gameplay_stage_ui, "show_feedback_toast", ["这个字被铁钉钉住了，试试挪动别的自由字块。", "warm"])
	elif blocked == "OBS_MAGNET_CLING":
		_call_if(audio_director, "play", ["screech"])
		_call_if(gameplay_stage_ui, "show_feedback_toast", ["词块正被磁力吸在一起，点下方「框选」或右键框开它们。", "warm"])
	elif bool(rd.get("applied", false)):
		_call_if(audio_director, "play", ["click"])


func _bootstrap_autoloads_and_core() -> void:
	event_bus = _resolve_service("/root/EventBus", "", "EventBus", "EventBusLocal")
	soul_ledger = _resolve_service("/root/SoulLedger", "/root/SoulJournal", "SoulLedger", "SoulLedgerLocal")
	audio_director = _resolve_service("/root/AudioDirector", "/root/Sfx", "AudioDirector", "AudioDirectorLocal")
	if (smoke_mode or gallery_mode) and soul_ledger != null:
		if "memory_only" in soul_ledger: soul_ledger.set("memory_only", true)
		if "preview" in soul_ledger: soul_ledger.set("preview", true)
	if soul_ledger != null and "config" in soul_ledger and soul_ledger.get("config") is RefCounted:
		config_registry = soul_ledger.get("config") as RefCounted
		if not _loaded_modules.has("ConfigRegistry"): _loaded_modules.append("ConfigRegistry")
	else:
		var reg: Variant = _instantiate_soft("ConfigRegistry")
		if reg is RefCounted:
			config_registry = reg as RefCounted
			_call_if(config_registry, "load_all")
	var alg: Variant = _instantiate_soft("TokenAlgebra")
	if alg is RefCounted: token_algebra = alg as RefCounted
	var guard: Variant = _instantiate_soft("SafetyGuardrails")
	if guard is RefCounted: safety_guardrails = guard as RefCounted
	var codec_ok: bool = ResourceLoader.exists(String(MODULE_PATHS["DeskCodeCodec"]))
	var bucket: Array[String] = _loaded_modules if codec_ok else _missing_modules
	if not bucket.has("DeskCodeCodec"): bucket.append("DeskCodeCodec")
	lifecycle_guard = _mount_node("LifecycleGuard", self)
	if lifecycle_guard != null and "perform_quit" in lifecycle_guard:
		lifecycle_guard.set("perform_quit", perform_quit_on_smoke or not smoke_mode)
	render_tier_manager = _mount_node("RenderTierManager", self)
	tile_texture_baker = _mount_node("TileTextureBaker", self)
	input_router = _mount_node("InputRouter", self)


func _resolve_service(primary_path: String, legacy_path: String, key: String, local_name: String) -> Node:
	if is_inside_tree():
		var found: Node = get_node_or_null(primary_path)
		if found != null:
			if not _loaded_modules.has(key): _loaded_modules.append(key)
			return found
	var created: Variant = _instantiate_soft(key)
	if created is Node:
		var n: Node = created as Node
		n.name = local_name
		if (smoke_mode or gallery_mode) and "memory_only" in n: n.set("memory_only", true)
		add_child(n)
		_owned_services.append(n)
		return n
	return get_node_or_null(legacy_path) if (is_inside_tree() and legacy_path != "") else null


func _bootstrap_world_and_mechanics() -> void:
	world_root = Node3D.new()
	world_root.name = "WorldRootV8"
	add_child(world_root)
	room_quadrants = _mount_node("RoomQuadrants", world_root)
	lighting_director = _mount_node("LightingDirector", world_root)
	camera_rig = _mount_node("CameraRig", world_root)
	if not (_call_if(camera_rig, "get_camera") is Camera3D):
		var cam := Camera3D.new()
		cam.name = "FallbackCamera3D"
		world_root.add_child(cam)
		cam.look_at_from_position(Vector3(0.0, 1.78, 1.48), Vector3(0.0, 0.02, 0.04), Vector3.UP)
		cam.fov = 40.0
		_call_if(camera_rig, "attach_camera", [cam])
	props_relay = _mount_node("PropsRelayManager", world_root)
	polaroid_gallery = _mount_node("PolaroidGallery3D", world_root)
	vfx_coordinator = _mount_node("VfxCoordinator", world_root)
	finale_director = _mount_node("FinaleMatchCutDirector", self)
	word_board = _mount_node("WordBoard", world_root)
	cursor_controller = _mount_node("CursorController", world_root)
	if cursor_controller is Node3D:
		(cursor_controller as Node3D).position = Vector3(0.0, 0.018, 0.24)
		(cursor_controller as Node3D).visible = false
	tactile_rituals = _mount_node("TactileRituals", self)
	level_runner = _mount_node("LevelRunnerV8", self)
	_wire_world_dependencies()


func _wire_world_dependencies() -> void:
	if room_quadrants != null and props_relay != null:
		var roots: Dictionary = {}
		for q: String in QUADRANTS:
			var qn: Variant = _call_if(room_quadrants, "get_quadrant_node", [q])
			if qn is Node3D: roots[q] = qn
		if not roots.is_empty(): _call_if(props_relay, "register_quadrant_roots", [roots])
		_call_if(props_relay, "load_catalog", [config_registry])
	if room_quadrants != null and polaroid_gallery != null:
		var desk_a: Variant = _call_if(room_quadrants, "get_quadrant_node", ["QUAD_DESK"])
		var socks: Variant = _call_if(room_quadrants, "get_fridge_magnet_sockets")
		_call_if(polaroid_gallery, "populate_default_gallery", [desk_a if desk_a is Node3D else null, socks if socks is Array else []])
	if vfx_coordinator != null:
		var vig_mat: Variant = _call_if(vfx_coordinator, "make_film_vignette_material")
		if vig_mat is ShaderMaterial:
			var vig_layer := CanvasLayer.new()
			vig_layer.name = "FilmVignetteLayer"
			vig_layer.layer = 5
			add_child(vig_layer)
			var rect := ColorRect.new()
			rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rect.material = vig_mat as ShaderMaterial
			vig_layer.add_child(rect)
		var mats_v: Variant = _call_if(room_quadrants, "get_shader_materials")
		var shafts_v: Variant = _call_if(lighting_director, "get_light_shaft_materials")
		if mats_v is Dictionary:
			var md: Dictionary = mats_v as Dictionary
			_call_if(vfx_coordinator, "register_mood_targets", [md.get("courtyard_mat", null), shafts_v if shafts_v is Array else [], md.get("rain_mat", null), md.get("vignette_mat", vig_mat), md.get("mirror_mat", null)])
		if word_board != null:
			_call_if(word_board, "set_vfx_coordinator", [vfx_coordinator])
			_call_if(vfx_coordinator, "register_freezable", [word_board])
	if cursor_controller is Node3D: _call_if(props_relay, "bind_cursor_node", [cursor_controller])
	_call_if(finale_director, "setup", [camera_rig, lighting_director, props_relay])
	_call_if(finale_director, "bind_paper_and_gallery", [null, polaroid_gallery, vfx_coordinator])
	_call_if(level_runner, "configure", [config_registry, "V1_MAIN"])


func _bootstrap_ui_suite() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.name = "UiSuiteLayer"
	ui_layer.layer = 15
	add_child(ui_layer)
	ui_root = Control.new()
	ui_root.name = "UiSuiteRoot"
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(ui_root)
	hud_shell = _mount_ui_node("HudShell", 10, false)
	gameplay_stage_ui = _mount_ui_node("GameplayStageUI", 12, false)
	title_slots_ui = _mount_ui_node("TitleAndSlotsUI", 16, false)
	onboarding_ui = _mount_ui_node("OnboardingNotesUI", 17, false)
	journal_drawer_ui = _mount_ui_node("JournalDrawerUI", 18, false)
	finale_receipt_ui = _mount_ui_node("FinaleReceiptUI", 19, false)
	codex_shelf_ui = _mount_ui_node("CodexShelfUI", 20, false)
	settings_a11y_ui = _mount_ui_node("SettingsA11yUI", 22, false)
	crisis_overlay = _mount_ui_node("CrisisSafetyOverlay", 30, false)


func _mount_ui_node(key: String, layer_idx: int, start_visible: bool) -> Node:
	var inst: Variant = _instantiate_soft(key)
	if not (inst is Node): return null
	var n: Node = inst as Node
	n.name = key
	if n is CanvasLayer:
		(n as CanvasLayer).layer = layer_idx
		add_child(n)
		(n as CanvasLayer).visible = start_visible
	elif n is Control:
		ui_root.add_child(n)
		(n as Control).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		(n as Control).visible = start_visible
	else: add_child(n)
	return n


func _on_lifecycle_shutdown_hook() -> void:
	_kill_enter_tween()
	_call_if(finale_director, "stop_finale")
	_call_if(input_router, "reset_fsm")
	_call_if(tile_texture_baker, "clear")
	_call_static_if_exists(String(MODULE_PATHS["ModelSlots"]), ["clear_caches", "clear_cache"])
	_call_static_if_exists(String(MODULE_PATHS["EditorialTheme"]), ["clear_caches", "clear_cache"])


func _bridge_signals() -> void:
	var pairs: Array = [
		[event_bus, &"settings_changed", "_on_settings_changed"], [event_bus, &"quadrant_changed", "_on_bus_quadrant_changed"],
		[event_bus, &"light_phase_changed", "_on_bus_light_phase_changed"], [event_bus, &"crisis_gate_triggered", "_on_crisis_gate_triggered"],
		[render_tier_manager, &"tier_changed", "_on_render_tier_changed"], [input_router, &"intent_dispatched", "_on_input_intent_dispatched"],
		[input_router, &"quadrant_cycle_requested", "_on_quadrant_cycle_requested"], [input_router, &"journal_toggle_requested", "_on_journal_toggle_requested"],
		[input_router, &"pause_toggle_requested", "_on_pause_toggle_requested"], [input_router, &"commit_requested", "_on_commit_requested"],
		[input_router, &"undo_requested", "_on_undo_requested"], [word_board, &"draft_committed", "_on_board_draft_committed"],
		[word_board, &"draft_changed", "_on_board_draft_changed"], [word_board, &"hint_shimmer_triggered", "_on_board_hint_shimmer"],
		[tactile_rituals, &"ritual_completed", "_on_ritual_completed"],
		[level_runner, &"node_entered", "_on_runner_node_entered"], [level_runner, &"journey_completed", "_on_runner_journey_completed"],
		[finale_director, &"beat_started", "_on_finale_beat_started"], [finale_director, &"finale_completed", "_on_finale_match_cut_completed"],
		[title_slots_ui, &"continue_story_requested", "_on_continue_story_requested"], [title_slots_ui, &"start_full_story_requested", "_on_start_full_story"],
		[title_slots_ui, &"start_short_letter_requested", "_on_start_short_letter"],
		[title_slots_ui, &"start_six_chapter_requested", "_on_start_six_chapter"], [title_slots_ui, &"chapter_replay_requested", "_on_chapter_replay_requested"],
		[title_slots_ui, &"codex_requested", "open_codex"], [title_slots_ui, &"settings_requested", "_on_title_settings_requested"],
		[onboarding_ui, &"onboarding_completed", "_on_onboarding_completed"], [hud_shell, &"journal_requested", "open_journal_drawer"],
		[hud_shell, &"hint_requested", "_on_hud_hint_requested"], [hud_shell, &"mute_toggled", "_on_hud_mute_toggled"],
		[hud_shell, &"settings_requested", "_on_gameplay_settings_requested"], [hud_shell, &"quadrant_selected", "_on_hud_quadrant_selected"],
		[gameplay_stage_ui, &"insert_chip_toggled", "_on_stage_insert_chip_toggled"],
		[gameplay_stage_ui, &"inspect_evidence_requested", "_on_stage_inspect_evidence"],
		[gameplay_stage_ui, &"route_keep_requested", "_on_stage_route_keep"],
		[gameplay_stage_ui, &"commit_enter_requested", "_on_commit_requested"],
		[gameplay_stage_ui, &"undo_requested", "_on_undo_requested"],
		[gameplay_stage_ui, &"reset_requested", "_on_restart_node_requested"],
		[gameplay_stage_ui, &"marquee_mode_toggled", "_on_stage_marquee_toggled"],
		[gameplay_stage_ui, &"ritual_hold_changed", "_on_stage_ritual_hold_changed"],
		[gameplay_stage_ui, &"ritual_tap_advance", "_on_stage_ritual_tap_advance"],
		[gameplay_stage_ui, &"advance_next_requested", "_on_stage_advance_next"],
		[gameplay_stage_ui, &"open_journal_requested", "open_journal_drawer"],
		[gameplay_stage_ui, &"back_to_title_requested", "show_title_screen"],
		[journal_drawer_ui, &"inspect_prop_requested", "_on_inspect_prop_requested"],
		[journal_drawer_ui, &"entry_deleted", "_on_journal_entry_deleted"],
		[journal_drawer_ui, &"drawer_closed", "_on_journal_drawer_closed"],
		[finale_receipt_ui, &"pass_phone_mode_changed", "_on_pass_phone_mode_changed"],
		[finale_receipt_ui, &"linger_on_desk_requested", "_on_linger_on_desk"], [finale_receipt_ui, &"close_journal_exit_requested", "_on_exit_requested"],
		[settings_a11y_ui, &"closed", "_on_settings_closed"],
		[settings_a11y_ui, &"restart_node_requested", "_on_restart_node_requested"], [settings_a11y_ui, &"back_to_title_requested", "show_title_screen"],
		[codex_shelf_ui, &"back_requested", "show_title_screen"], [crisis_overlay, &"rest_requested", "_on_exit_requested"],
	]
	for row: Array in pairs:
		_connect_safe(row[0] as Object, row[1] as StringName, Callable(self, String(row[2])))


func _apply_initial_theme_and_settings() -> void:
	var settings_dict: Dictionary = {}
	if soul_ledger != null and "settings" in soul_ledger and soul_ledger.get("settings") != null:
		var raw: Variant = _call_if(soul_ledger.get("settings"), "get_all")
		if raw is Dictionary: settings_dict = raw as Dictionary
	_on_settings_changed(settings_dict)


func _on_settings_changed(settings: Dictionary) -> void:
	var font_scale: float = float(settings.get("font_scale", 1.0))
	var high_contrast: bool = bool(settings.get("high_contrast", false))
	var reduced_motion: bool = bool(settings.get("reduced_motion", false))
	_tap_replace_drag = bool(settings.get("tap_replace_drag", false))
	_do_not_prompt_reconcile = bool(settings.get("do_not_prompt_reconcile", false))
	_call_if(render_tier_manager, "apply_settings", [settings])
	for target: Node in [vfx_coordinator, lighting_director, camera_rig, polaroid_gallery]:
		_call_if(target, "set_reduced_motion", [reduced_motion])
	_call_if(input_router, "set_tap_replace_drag", [_tap_replace_drag])
	_call_if(word_board, "compute_token_layout", [font_scale])
	_call_if(gameplay_stage_ui, "apply_settings", [settings])
	var theme_v: Variant = _call_static_if_exists(String(MODULE_PATHS["EditorialTheme"]), ["build_theme"], [font_scale, high_contrast, current_phase])
	if theme_v is Theme and ui_root != null: ui_root.theme = theme_v as Theme


func set_font_scale(scale_val: float) -> void:
	if soul_ledger != null and soul_ledger.has_method("set_setting"): soul_ledger.call("set_setting", "font_scale", scale_val)
	else: _on_settings_changed({"font_scale": scale_val})


func set_light_phase(phase_id: String, duration: float = 0.8) -> void:
	current_phase = phase_id if PHASES.has(phase_id) else "night"
	_call_if(lighting_director, "set_phase", [current_phase, duration])
	_call_if(room_quadrants, "apply_palette", [current_phase])
	var vfx_dur: float = duration if (vfx_coordinator != null and vfx_coordinator.get("vignette_mat") != null) else 0.0
	_call_if(vfx_coordinator, "set_lighting_mood", [current_phase, vfx_dur])
	_call_if(audio_director, "ambience", [current_phase])
	_call_if(event_bus, "publish_light_phase", [current_phase, vfx_dur])


func set_quadrant(quad_id: String, instant: bool = false) -> void:
	current_quadrant = quad_id if QUADRANTS.has(quad_id) else "QUAD_DESK"
	_call_if(camera_rig, "set_preset", [current_quadrant, instant])
	if event_bus != null and event_bus.has_signal("quadrant_changed"): event_bus.emit_signal("quadrant_changed", current_quadrant, instant)


func show_title_screen() -> void:
	_exit_legacy_track()
	_modal_blocking = false
	_aftermath_open = false
	_active_ritual_id = ""
	_ritual_holding = false
	_call_if(soul_ledger, "exit_chapter_replay")
	_call_if(word_board, "set_board_visible", [false])
	if cursor_controller is Node3D: (cursor_controller as Node3D).visible = false
	_set_ui_visibility(true, false, false, false, false)
	_call_if(title_slots_ui, "refresh_from_ledger")
	_call_if(hud_shell, "set_replay_badge", [false])
	set_light_phase("lamp", 0.6)
	_call_if(camera_rig, "set_preset", ["TITLE", false])
	_set_app_state("TITLE")


func start_journey(slice_name: String = "V1_MAIN", slot_id: String = "slot_1") -> Dictionary:
	_exit_legacy_track()
	_modal_blocking = false
	_aftermath_open = false
	if soul_ledger != null and "state" in soul_ledger and soul_ledger.get("state") != null:
		_call_if(soul_ledger.get("state"), "set_active_slot", [slot_id])
	_set_ui_visibility(false, false, true, false, false)
	_set_app_state("PLAYING")
	var res: Variant = _call_if(level_runner, "start_journey", [slice_name])
	return res as Dictionary if res is Dictionary else {"ok": level_runner != null, "slice": slice_name}


func load_story_node(node_id: String) -> Dictionary:
	_exit_legacy_track()
	_modal_blocking = false
	_aftermath_open = false
	_set_ui_visibility(false, false, true, false, false)
	_set_app_state("PLAYING")
	var res: Variant = _call_if(level_runner, "load_node", [node_id])
	if res is Dictionary and bool((res as Dictionary).get("ok", false)): return res as Dictionary
	var lvl: Variant = _call_if(config_registry, "get_level", [node_id])
	var scn: Variant = _call_if(config_registry, "get_phrase_scene", [node_id])
	if lvl is Dictionary and not (lvl as Dictionary).is_empty():
		_apply_node_context(node_id, int((lvl as Dictionary).get("day", (lvl as Dictionary).get("calendar_day", 1))), lvl as Dictionary, scn as Dictionary if scn is Dictionary else {})
		return {"ok": true, "node_id": node_id}
	return {"ok": false, "node_id": node_id}


func open_journal_drawer() -> void:
	_modal_blocking = true
	_set_node_visible(journal_drawer_ui, true)
	_call_if(journal_drawer_ui, "refresh_entries")
	_call_if(journal_drawer_ui, "open_drawer")


func close_journal_drawer() -> void:
	_call_if(journal_drawer_ui, "close_drawer")
	_set_node_visible(journal_drawer_ui, false)
	_modal_blocking = false


func open_finale_receipt(summary: Dictionary = {}, coplay_wax_seal: bool = false) -> void:
	_modal_blocking = false
	_aftermath_open = false
	_active_ritual_id = ""
	_call_if(word_board, "set_board_visible", [false])
	if cursor_controller is Node3D: (cursor_controller as Node3D).visible = false
	_set_ui_visibility(false, false, false, true, false)
	_call_if(camera_rig, "set_preset", ["END", false])
	set_light_phase("morning", 0.6)
	var payload: Dictionary = summary.duplicate(true)
	if coplay_wax_seal: payload["coplay_wax_seal"] = true
	_call_if(finale_receipt_ui, "open_finale", [payload])
	if coplay_wax_seal:
		_call_if(finale_receipt_ui, "enter_pass_phone_mode")
		_call_if(finale_receipt_ui, "show_coplay_wax_seal")
		_call_if(journal_drawer_ui, "set_pass_phone_locked", [true])
	_set_app_state("FINALE_RECEIPT")


func open_settings(in_gameplay: bool = true) -> void:
	_modal_blocking = true
	_set_node_visible(settings_a11y_ui, true)
	_call_if(settings_a11y_ui, "open_settings", [in_gameplay])


func open_codex() -> void:
	_exit_legacy_track()
	_call_if(word_board, "set_board_visible", [false])
	_set_ui_visibility(false, false, false, false, true)
	_call_if(codex_shelf_ui, "refresh_codex")
	_set_app_state("CODEX")


func trigger_crisis_overlay(source_node: String = "manual") -> void:
	if event_bus != null and event_bus.has_signal("crisis_gate_triggered"): event_bus.emit_signal("crisis_gate_triggered", source_node)
	else: _on_crisis_gate_triggered(source_node)


func _enter_legacy_track(mode_tag: String) -> void:
	_exit_legacy_track()
	var packed: Resource = load("res://scenes/main.tscn")
	if not (packed is PackedScene):
		start_journey("P0_SHORT_LETTER" if mode_tag == "letter" else "P0_SIX_LEVELS", "p0_showcase")
		return
	_set_ui_visibility(false, false, false, false, false)
	if world_root != null: world_root.visible = false
	var inst: Node = (packed as PackedScene).instantiate()
	inst.name = "EmbeddedPlayableTrack"
	inst.set_meta("v8_embedded_track", mode_tag)
	add_child(inst)
	_legacy_track_node = inst
	if inst.has_signal("returned_home"):
		inst.connect("returned_home", Callable(self, "show_title_screen"))
	_set_app_state("LEGACY_TRACK")
	if mode_tag == "letter":
		_call_if(inst, "_start_letter")
	else:
		_call_if(inst, "_start_fresh_run")


func _exit_legacy_track() -> void:
	if _legacy_track_node != null and is_instance_valid(_legacy_track_node):
		if _legacy_track_node.has_signal("returned_home") and _legacy_track_node.is_connected("returned_home", Callable(self, "show_title_screen")):
			_legacy_track_node.disconnect("returned_home", Callable(self, "show_title_screen"))
		if _legacy_track_node.get_parent() != null:
			_legacy_track_node.get_parent().remove_child(_legacy_track_node)
		_legacy_track_node.queue_free()
	_legacy_track_node = null
	if world_root != null and is_instance_valid(world_root):
		world_root.visible = true


func _enter_gallery_mode() -> void:
	if get_tree() != null and get_tree().root != null: get_tree().root.set_meta("v8_gallery_mode", true)
	set_light_phase("lamp", 0.0)
	set_quadrant("QUAD_DESK", true)
	_set_app_state("GALLERY")
	gallery_mode_entered.emit(get_module_status())


func _execute_cli_smoke() -> void:
	var report: Dictionary = run_v8_smoke()
	print("V8_SMOKE_JSON:" + JSON.stringify(report))
	smoke_completed.emit(report)
	if perform_quit_on_smoke: await request_quit(0 if bool(report.get("ok", false)) else 1)


func run_v8_smoke() -> Dictionary:
	var cue_ok: Array[bool] = [false]
	var cue_cb: Callable = func(_id: String, _c: String, _q: String, _p: Vector3) -> void: cue_ok[0] = true
	if event_bus != null and event_bus.has_signal("visual_audio_cue"):
		event_bus.connect("visual_audio_cue", cue_cb)
		_call_if(event_bus, "publish_visual_audio_cue", ["UI_BUTTON_WOOD_CLICK", "wood_click", "QUAD_DESK", Vector3.ZERO])
		if event_bus.is_connected("visual_audio_cue", cue_cb): event_bus.disconnect("visual_audio_cue", cue_cb)
	set_light_phase("lamp", 0.0)
	set_quadrant("QUAD_DESK", true)
	var levels_v: Variant = _call_if(config_registry, "get_all_levels")
	var level_count: int = (levels_v as Array).size() if levels_v is Array else 0
	var node_res: Dictionary = load_story_node("LVL_01")
	var ts_ok: bool = is_equal_approx(Engine.time_scale, 1.0)
	var ok: bool = ts_ok and event_bus != null and soul_ledger != null and lifecycle_guard != null and level_count == 22 and bool(node_res.get("ok", false))
	return {"ok": ok, "version": "8.0.6", "time_scale_ok": ts_ok, "visual_cue_ok": cue_ok[0], "levels_count": level_count, "lvl01_loaded": bool(node_res.get("ok", false)), "quadrant": current_quadrant, "light_phase": current_phase, "loaded_count": _loaded_modules.size(), "loaded_modules": _loaded_modules.duplicate(), "missing_modules": _missing_modules.duplicate()}


func get_module_status() -> Dictionary:
	return {"app_state": app_state, "gallery_mode": gallery_mode, "smoke_mode": smoke_mode, "quadrant": current_quadrant, "light_phase": current_phase, "loaded_modules": _loaded_modules.duplicate(), "missing_modules": _missing_modules.duplicate()}


func request_quit(exit_code: int = 0) -> void:
	if _quitting: return
	_quitting = true
	_set_app_state("QUITTING")
	_exit_legacy_track()
	_kill_enter_tween()
	_call_if(input_router, "reset_fsm")
	_call_if(finale_director, "stop_finale")
	_disconnect_all_tracked()
	for svc: Node in _owned_services: _call_if(svc, "prepare_shutdown")
	if lifecycle_guard != null and lifecycle_guard.has_method("request_quit"):
		await lifecycle_guard.call("request_quit", get_tree(), exit_code)
	elif perform_quit_on_smoke and get_tree() != null:
		await get_tree().process_frame
		get_tree().quit(exit_code)


func _animate_3d_enter_key() -> void:
	var ek_v: Variant = _call_if(room_quadrants, "get_prop_node", ["enter_key"])
	if not (ek_v is Node3D): return
	var ek: Node3D = ek_v as Node3D
	var cap: Node = ek.find_child("Cap", true, false)
	var target: Node3D = cap as Node3D if cap is Node3D else ek
	var base_y: float = float(target.get_meta("home_y", target.position.y))
	target.set_meta("home_y", base_y)
	_kill_enter_tween()
	if not is_inside_tree(): return
	_enter_key_tween = create_tween()
	_enter_key_tween.tween_property(target, "position:y", base_y - 0.026, 0.06)
	_enter_key_tween.tween_property(target, "position:y", base_y, 0.14)


func _kill_enter_tween() -> void:
	if _enter_key_tween != null and _enter_key_tween.is_valid():
		_enter_key_tween.kill()
	_enter_key_tween = null


func _on_bus_quadrant_changed(quad_id: String, instant: bool) -> void:
	if QUADRANTS.has(quad_id) and current_quadrant != quad_id:
		current_quadrant = quad_id
		_call_if(camera_rig, "set_preset", [quad_id, instant])


func _on_bus_light_phase_changed(phase_id: String, _d: float) -> void:
	if PHASES.has(phase_id): current_phase = phase_id
func _on_render_tier_changed(tier: int) -> void: _call_if(vfx_coordinator, "apply_quality_profile", ["COMPAT_MOBILE" if tier <= 0 else ("COMPAT_DESKTOP" if tier == 1 else "HIGH_FORWARD_PLUS")])
func _on_quadrant_cycle_requested(delta: int) -> void: set_quadrant(QUADRANTS[posmod(maxi(QUADRANTS.find(current_quadrant), 0) + (1 if delta >= 0 else -1), QUADRANTS.size())], false)
func _on_journal_toggle_requested() -> void:
	if journal_drawer_ui is CanvasItem and (journal_drawer_ui as CanvasItem).visible: close_journal_drawer()
	else: open_journal_drawer()
func _on_journal_drawer_closed() -> void:
	_modal_blocking = false
	_set_node_visible(journal_drawer_ui, false)
func _on_journal_entry_deleted(entry_id: String, _affected_props: Array) -> void:
	_call_if(props_relay, "rollback_entry", [entry_id])
func _on_settings_closed() -> void:
	_modal_blocking = false
	_set_node_visible(settings_a11y_ui, false)
func _on_pause_toggle_requested() -> void:
	if settings_a11y_ui is CanvasItem and (settings_a11y_ui as CanvasItem).visible:
		_call_if(settings_a11y_ui, "close_settings")
		_set_node_visible(settings_a11y_ui, false)
		_modal_blocking = false
	else: open_settings(app_state == "PLAYING")


func _on_commit_requested() -> void:
	if _aftermath_open:
		_on_stage_advance_next()
		return
	if _current_node_type == "INTERLUDE":
		_complete_active_ritual({"ritual_id": _active_ritual_id, "progress": 1.0, "completed": true, "completion_mode": "active_input"})
		return
	_animate_3d_enter_key()
	_call_if(audio_director, "play", ["key_slam"])
	var res_v: Variant = _call_if(word_board, "commit_draft", ["enter_key"])
	if res_v is Dictionary and not bool((res_v as Dictionary).get("committed", false)):
		_call_if(audio_director, "play", ["click"])
		_call_if(gameplay_stage_ui, "show_feedback_toast", ["先划掉或挪动桌上的词块，也可以点「先留着」按原样收好。", "warm"])


func _on_undo_requested() -> void:
	var ok_v: Variant = _call_if(word_board, "undo_last_action")
	if bool(ok_v):
		_call_if(audio_director, "play", ["page_flip"])
		_sync_stage_ui_from_board()


func _on_stage_insert_chip_toggled(text: String) -> void:
	_call_if(word_board, "set_insert_choice", [text, -1])
	_call_if(audio_director, "play", ["thud"])
	_sync_stage_ui_from_board()


func _on_stage_inspect_evidence() -> void:
	var clues: String = str(_current_scene_data.get("prop_clues", ""))
	if clues.is_empty():
		clues = _resolve_life_context(_current_level_meta)
	_call_if(audio_director, "play", ["paper_rustle"])
	_call_if(gameplay_stage_ui, "show_evidence_whisper", [clues])


func _on_stage_route_keep() -> void:
	if _aftermath_open: return
	var res_v: Variant = _call_if(word_board, "commit_draft", ["route_keep"])
	if res_v is Dictionary and bool((res_v as Dictionary).get("committed", false)):
		return
	var echo: String = str(_current_scene_data.get("route_keep_echo", "先原样留着也没关系，今晚已经够累了。"))
	var snap: Dictionary = _get_board_snapshot_safe()
	var built: String = str(snap.get("built_text", ""))
	_on_board_draft_committed({
		"ok": true, "committed": true, "node_id": _current_node_id, "commit_method": "route_keep",
		"built_text": built, "echo_text": echo, "is_route_keep": true, "delivery": "kept_warm",
		"kept_segments": [built], "struck_segments": [],
	})


func _on_stage_marquee_toggled(active: bool) -> void:
	_marquee_mode_active = active
	if active:
		_call_if(gameplay_stage_ui, "show_feedback_toast", ["框选已开启：在桌面拖出一个方框来挣断磁力或围住词块。", "warm"])


func _on_stage_ritual_hold_changed(ritual_id: String, holding: bool) -> void:
	var rid: String = ritual_id if not ritual_id.is_empty() else _active_ritual_id
	if rid.is_empty(): return
	_active_ritual_id = rid
	_ritual_holding = holding
	if holding:
		_call_if(tactile_rituals, "begin_ritual", [rid])
		_call_if(audio_director, "play_ritual_cue", [rid, "progress"])
	else:
		var rel: Variant = _call_if(tactile_rituals, "release_ritual", [rid])
		if rel is Dictionary and not bool((rel as Dictionary).get("completed", false)):
			_call_if(gameplay_stage_ui, "update_ritual_progress", [rid, float((rel as Dictionary).get("progress", 0.0)), "慢慢来，随时可以接着做"])


func _on_stage_ritual_tap_advance(ritual_id: String) -> void:
	var rid: String = ritual_id if not ritual_id.is_empty() else _active_ritual_id
	if rid.is_empty(): return
	_active_ritual_id = rid
	_call_if(tactile_rituals, "begin_ritual", [rid])
	var st_v: Variant = _call_if(tactile_rituals, "update_ritual", [rid, 0.35, true, 1.0])
	if rid == "ritual_window_wipe":
		_call_if(room_quadrants, "wipe_mirror", [Vector2(0.50, 0.48), 0.28])
	_call_if(audio_director, "play_ritual_cue", [rid, "progress"])
	if st_v is Dictionary:
		var st: Dictionary = st_v as Dictionary
		if bool(st.get("completed", false)):
			_complete_active_ritual(st)
		else:
			_call_if(gameplay_stage_ui, "update_ritual_progress", [rid, float(st.get("progress", 0.0)), "再轻点一次完成这一刻"])


func _complete_active_ritual(st: Dictionary) -> void:
	var rid: String = str(st.get("ritual_id", _active_ritual_id))
	_active_ritual_id = ""
	_ritual_holding = false
	_call_if(gameplay_stage_ui, "hide_ritual_card")
	_call_if(audio_director, "play_ritual_cue", [rid, "commit"])
	var spec: Variant = _call_if(tactile_rituals, "get_ritual_spec", [rid])
	var prop_id: String = str((spec as Dictionary).get("bound_prop_id", "")) if spec is Dictionary else ""
	var prop_state: String = str((spec as Dictionary).get("prop_state_on_complete", "warm_lit_echo")) if spec is Dictionary else "warm_lit_echo"
	if not prop_id.is_empty():
		_call_if(props_relay, "spawn_or_update_prop", [prop_id, prop_state, "ritual_" + _current_node_id, true])
	var payload: Dictionary = {
		"ok": true, "committed": true, "node_id": _current_node_id, "commit_method": "ritual",
		"built_text": str(_current_level_meta.get("title", "片刻停留")),
		"echo_text": _resolve_life_context(_current_level_meta),
		"is_route_keep": false, "kept_segments": [str(_current_level_meta.get("title", ""))], "struck_segments": [],
		"bound_prop_id": prop_id, "is_final_node": _current_node_id == "LVL_18",
	}
	_call_if(level_runner, "commit_current_node", [payload])
	if smoke_mode or gallery_mode:
		_call_if(level_runner, "advance_next")
	else:
		_aftermath_open = true
		_pending_advance_after_commit = true
		_call_if(gameplay_stage_ui, "show_aftermath_card", [payload])


func _on_stage_advance_next() -> void:
	_aftermath_open = false
	_pending_advance_after_commit = false
	_call_if(gameplay_stage_ui, "hide_aftermath_card")
	_call_if(gameplay_stage_ui, "hide_second_pen_banner")
	_call_if(audio_director, "play", ["page_flip"])
	_call_if(level_runner, "advance_next")


func _on_board_draft_changed(_built: String, _keep: Array) -> void:
	_sync_stage_ui_from_board()


func _on_board_hint_shimmer(tier: int, hint_text: String, _t: Array) -> void: _call_if(hud_shell, "show_hint", [tier, hint_text])
func _on_finale_beat_started(beat_index: int, _b: String, _t: String) -> void: _call_if(audio_director, "play_finale_matchcut_cue", [beat_index, 0.0])
func _on_finale_match_cut_completed(summary: Dictionary) -> void: open_finale_receipt(summary, false)
func _on_start_short_letter() -> void: _enter_legacy_track("letter")
func _on_start_six_chapter() -> void: _enter_legacy_track("six")
func _on_title_settings_requested() -> void: open_settings(false)
func _on_gameplay_settings_requested() -> void: open_settings(true)
func _on_hud_quadrant_selected(quad_id: String) -> void: set_quadrant(quad_id, false)
func _on_inspect_prop_requested(_p: String, quad: String, _e: String) -> void:
	close_journal_drawer()
	set_quadrant(quad, false)
func _on_pass_phone_mode_changed(active: bool) -> void: _call_if(journal_drawer_ui, "set_pass_phone_locked", [active])
func _on_restart_node_requested() -> void:
	_call_if(word_board, "reset_draft")
	_sync_stage_ui_from_board()
func _on_exit_requested() -> void: request_quit(0)


func _on_input_intent_dispatched(intent: Dictionary) -> void:
	if event_bus != null and "room" in event_bus and event_bus.get("room") != null:
		var rb: Object = event_bus.get("room") as Object
		if rb.has_signal("verb_intent_dispatched"): rb.emit_signal("verb_intent_dispatched", intent.duplicate(true))
	_call_if(word_board, "dispatch_verb", [String(intent.get("verb_id", intent.get("verb_hint", "VERB_STRIKE"))), intent])


func _on_board_draft_committed(payload: Dictionary) -> void:
	var text: String = String(payload.get("built_text", payload.get("text", "")))
	if safety_guardrails != null and config_registry != null:
		var c_tbl: Variant = _call_if(config_registry, "get_table", ["conflict_arcs"])
		var cfg: Variant = (c_tbl as Dictionary).get("crisis_safety_gate", {}) if c_tbl is Dictionary else {}
		var gate: Variant = _call_if(safety_guardrails, "evaluate_crisis_gate", [text, cfg])
		if gate is Dictionary and bool((gate as Dictionary).get("triggered", false)):
			trigger_crisis_overlay(String(payload.get("node_id", "")))
			return
	_call_if(audio_director, "play", ["crack"])

	# Commit real player memory to SoulLedger + evolve bound 3D prop on desk/room!
	var node_id: String = String(payload.get("node_id", _current_node_id))
	var act_idx: int = int(_current_level_meta.get("act", 0))
	var day_num: int = int(_current_level_meta.get("day", _current_level_meta.get("calendar_day", 1)))
	var col_name: String = "self_care" if act_idx <= 1 else ("received_warmth" if act_idx == 2 else "shared_space")
	var bound_props: Array = _current_level_meta.get("bound_props", []) as Array
	var bound_prop_id: String = str(bound_props[0]) if not bound_props.is_empty() else "prop_noodle_bowl"
	var entry_id: String = "e_%s_d%02d" % [node_id.to_lower(), day_num]
	var kept_segs: Array = payload.get("kept_segments", []) as Array
	var struck_segs: Array = payload.get("struck_segments", []) as Array
	var commit_kept: Array = [text] if not text.is_empty() else kept_segs
	var is_keep: bool = bool(payload.get("is_route_keep", false))
	var verbs: Array = _current_level_meta.get("verbs", ["VERB_STRIKE"]) as Array
	var verb_id: String = str(verbs[0]) if not verbs.is_empty() else "VERB_STRIKE"
	if soul_ledger != null and not smoke_mode and not gallery_mode:
		_call_if(soul_ledger, "commit_entry", [{
			"entry_id": entry_id, "node_id": node_id, "act": act_idx, "day": day_num,
			"column": col_name, "quadrant": current_quadrant, "verb": verb_id,
			"kept_segments": commit_kept,
			"struck_segments": struck_segs, "bound_prop_id": bound_prop_id,
			"delivery_state": "kept_warm" if is_keep else "acted", "opt_in_reality": true,
		}])
		var target_prop_state: String = "State_hot_eggs" if bound_prop_id == "prop_noodle_bowl" else "warm_lit_echo"
		_call_if(soul_ledger, "set_prop_state", [bound_prop_id, current_quadrant, target_prop_state, entry_id])
		_call_if(props_relay, "spawn_or_update_prop", [bound_prop_id, target_prop_state, entry_id, true])

	if level_runner != null:
		_call_if(level_runner, "commit_current_node", [payload])
		if smoke_mode or gallery_mode:
			_call_if(level_runner, "advance_next")
		else:
			var card_payload: Dictionary = payload.duplicate(true)
			card_payload["bound_prop_id"] = bound_prop_id
			card_payload["is_final_node"] = (node_id == "LVL_18")
			var raw_echo: String = str(card_payload.get("echo_text", "")).strip_edges()
			if raw_echo.is_empty() or raw_echo == text.strip_edges():
				var fallback_echo: String = str(_current_scene_data.get("route_keep_echo", "")).strip_edges()
				card_payload["echo_text"] = fallback_echo if not fallback_echo.is_empty() else "这一页已经收进手账，桌灯还为你亮着。"
			_aftermath_open = true
			_pending_advance_after_commit = true
			_call_if(gameplay_stage_ui, "show_aftermath_card", [card_payload])
	elif event_bus != null and event_bus.has_signal("node_committed"):
		event_bus.emit_signal("node_committed", payload.duplicate(true))


func _on_ritual_completed(ritual_id: String, payload: Dictionary) -> void:
	_call_if(audio_director, "play_ritual_cue", [ritual_id, "commit"])
	if event_bus != null and event_bus.has_signal("ritual_completed"): event_bus.emit_signal("ritual_completed", ritual_id, payload.duplicate(true))


func _on_runner_node_entered(node_id: String, day: int, meta: Dictionary) -> void:
	var scn_v: Variant = _call_if(config_registry, "get_phrase_scene", [node_id])
	_apply_node_context(node_id, day, meta, scn_v as Dictionary if scn_v is Dictionary else {})


func _apply_node_context(node_id: String, day: int, level_meta: Dictionary, scene_data: Dictionary) -> void:
	_current_node_id = node_id
	_current_level_meta = level_meta.duplicate(true)
	_current_scene_data = scene_data.duplicate(true)
	_current_node_type = str(level_meta.get("node_type", "INTERLUDE" if node_id.begins_with("INT_") else "MAIN_PUZZLE"))
	_aftermath_open = false
	_marquee_mode_active = false
	_active_ritual_id = ""
	_ritual_holding = false

	var act_idx: int = int(level_meta.get("act", level_meta.get("act_index", 0)))
	var quads: Array = level_meta.get("quadrants", []) as Array
	var target_quad: String = str(level_meta.get("quadrant", quads[0] if not quads.is_empty() else "QUAD_DESK"))
	set_light_phase(String(level_meta.get("light_phase", "night")), 0.8)
	set_quadrant(target_quad, false)

	var stage_num: int = clampi(int(level_meta.get("cursor_stage", act_idx + 1)), 1, 5)
	_call_if(cursor_controller, "set_stage", [stage_num])
	if cursor_controller is Node3D:
		(cursor_controller as Node3D).visible = (_current_node_type == "MAIN_PUZZLE")

	if _current_node_type == "MAIN_PUZZLE":
		_call_if(word_board, "set_board_visible", [true])
		if not scene_data.is_empty():
			_call_if(word_board, "load_scene", [node_id, scene_data, level_meta])
	else:
		_call_if(word_board, "set_board_visible", [false])

	_call_if(hud_shell, "set_day", [day, String(level_meta.get("title", node_id))])
	_call_if(audio_director, "sync_narrative_score", [act_idx, 0, false])

	# Populate GameplayStageUI with rich Feishu narrative context, dual actions, insert pool, and rituals!
	var seq_v: Variant = _call_if(level_runner, "get_node_sequence")
	var seq_arr: Array = seq_v as Array if seq_v is Array else []
	var prog_idx: int = maxi(1, seq_arr.find(node_id) + 1)
	var prog_tot: int = maxi(1, seq_arr.size())
	var rit_info: Dictionary = INTERLUDE_RITUAL_MAP.get(node_id, {}) as Dictionary
	var rit_id: String = str(rit_info.get("ritual_id", ""))
	var rit_spec: Variant = _call_if(tactile_rituals, "get_ritual_spec", [rit_id]) if not rit_id.is_empty() else null
	var stage_ctx: Dictionary = {
		"node_id": node_id, "node_type": _current_node_type, "act": act_idx,
		"chapter_title": _resolve_chapter_title(act_idx),
		"day": day, "time": str(level_meta.get("time", "22:00")),
		"title": str(level_meta.get("title", node_id)),
		"life_context": _resolve_life_context(level_meta),
		"prop_clues": str(scene_data.get("prop_clues", "")),
		"verbs": level_meta.get("verbs", []), "obstacles": level_meta.get("obstacles", []),
		"insert_pool": scene_data.get("insert_pool", []),
		"supports_route_keep": bool(level_meta.get("supports_route_keep", true)),
		"route_keep_echo": str(scene_data.get("route_keep_echo", "")),
		"ritual_id": rit_id,
		"ritual_label": str((rit_spec as Dictionary).get("label", "停一会儿")) if rit_spec is Dictionary else "",
		"ritual_desc": str(rit_info.get("desc", "")),
		"progress_index": prog_idx, "progress_total": prog_tot,
	}
	_call_if(gameplay_stage_ui, "load_node_context", [stage_ctx])
	if _current_node_type == "MAIN_PUZZLE":
		_sync_stage_ui_from_board()
	elif not rit_id.is_empty():
		_active_ritual_id = rit_id
		_call_if(tactile_rituals, "reset_ritual", [rit_id])
		_call_if(gameplay_stage_ui, "show_ritual_card", [rit_id, stage_ctx["ritual_label"], stage_ctx["ritual_desc"], 0.0])

	# Act 2 Nuclear Twist: live warm-gold "Second Pen" (第二支笔) choreography on enabled Act 2+ nodes & LVL_08!
	var hook: Variant = level_meta.get("second_pen_hook", {})
	var hook_enabled: bool = (hook is Dictionary and bool((hook as Dictionary).get("enabled", false)))
	if not smoke_mode and not gallery_mode and (node_id == "INT_02" or node_id == "LVL_08" or (hook_enabled and act_idx >= 1 and node_id != "LVL_06")):
		_call_if(cursor_controller, "trigger_second_pen_choreography", [[0]])
		if node_id == "INT_02":
			_call_if(gameplay_stage_ui, "show_second_pen_banner", ["先改完第七版，再吃饭。", "改完第七版，再", "先吃饭。", "上周日的我"])
		elif node_id == "LVL_08":
			var signer: String = "上周日的我" if _do_not_prompt_reconcile else "小林 · 桌边便签"
			_call_if(gameplay_stage_ui, "show_second_pen_banner", ["饭放门口了。吃完记得回我一下。", "吃完记得回我一下。", "趁热吃。", signer])
		else:
			var beat_note: String = str((hook as Dictionary).get("narrative_beat", "桌面自己落下了一笔。")) if hook is Dictionary else "桌面自己落下了一笔。"
			_call_if(gameplay_stage_ui, "show_second_pen_banner", [beat_note, "", "不用先急着解释。", "第二支笔"])
	else:
		_call_if(gameplay_stage_ui, "hide_second_pen_banner")

	if event_bus != null and event_bus.has_signal("node_loaded"): event_bus.emit_signal("node_loaded", node_id, day)


func _resolve_chapter_title(act_idx: int) -> String:
	var ch_tbl: Variant = _call_if(config_registry, "get_table", ["chapters"])
	if ch_tbl is Dictionary:
		for ch: Variant in (ch_tbl as Dictionary).get("chapters", []):
			if ch is Dictionary and int((ch as Dictionary).get("act", -1)) == act_idx:
				return str((ch as Dictionary).get("title", ""))
	return "灯下"


func _resolve_life_context(level_meta: Dictionary) -> String:
	var nid: String = str(level_meta.get("node_id", _current_node_id))
	# On counterpart-echo Act 2 nodes, weave the chosen life_pack's authentic daily detail
	if nid in ["LVL_04", "LVL_08", "LVL_09", "INT_02"]:
		var lp_tbl: Variant = _call_if(config_registry, "get_table", ["life_packs"])
		if lp_tbl is Dictionary:
			var packs: Dictionary = (lp_tbl as Dictionary).get("life_packs", {}) as Dictionary
			var pack: Dictionary = packs.get(_current_route_pack, packs.get("L2", {})) as Dictionary
			var variants: Array = pack.get("echo_variants", []) as Array
			var safe_variants: Array[String] = []
			for vv: Variant in variants:
				if vv is Dictionary:
					var vd: Dictionary = vv as Dictionary
					if _do_not_prompt_reconcile and not bool(vd.get("reconcile_safe", true)):
						continue
					var txt: String = str(vd.get("echo_text_zh", "")).strip_edges()
					if not txt.is_empty():
						safe_variants.append(txt.replace("TA", _current_pronoun))
			if not safe_variants.is_empty():
				var pick_idx: int = posmod(["LVL_04", "INT_02", "LVL_08", "LVL_09"].find(nid), safe_variants.size())
				return safe_variants[pick_idx]
	var hints: Array = level_meta.get("hints", []) as Array
	if not hints.is_empty():
		var h0: String = str(hints[0]).strip_edges()
		if not h0.is_empty():
			return h0
	var clues: String = str(_current_scene_data.get("prop_clues", "")).strip_edges()
	if not clues.is_empty():
		return clues
	return "台灯还亮着，纸上的字正等一笔落下。"


func _get_board_snapshot_safe() -> Dictionary:
	var snap_v: Variant = _call_if(word_board, "get_board_snapshot")
	return snap_v as Dictionary if snap_v is Dictionary else {}


func _sync_stage_ui_from_board() -> void:
	if gameplay_stage_ui == null or _current_node_type != "MAIN_PUZZLE": return
	var snap: Dictionary = _get_board_snapshot_safe()
	snap["marquee_active"] = _marquee_mode_active
	_call_if(gameplay_stage_ui, "update_draft_state", [snap])


func _on_runner_journey_completed(summary: Dictionary) -> void:
	_call_if(gameplay_stage_ui, "set_stage_visible", [false])
	if finale_director != null and finale_director.has_method("start_finale") and not smoke_mode:
		_set_app_state("FINALE_MATCH_CUT")
		_call_if(finale_director, "start_finale", [summary])
	else: open_finale_receipt(summary, false)


func _on_continue_story_requested(slot_id: String, node_id: String, _day: int) -> void:
	if soul_ledger != null and "state" in soul_ledger and soul_ledger.get("state") != null: _call_if(soul_ledger.get("state"), "set_active_slot", [slot_id])
	load_story_node(node_id if node_id != "" else "LVL_01")


func _on_start_full_story(slot_id: String) -> void:
	_exit_legacy_track()
	if soul_ledger != null and "state" in soul_ledger and soul_ledger.get("state") != null: _call_if(soul_ledger.get("state"), "set_active_slot", [slot_id])
	if onboarding_ui != null:
		_set_ui_visibility(false, true, false, false, false)
		_call_if(onboarding_ui, "open_onboarding", [_current_pronoun, _current_route_pack])
		_set_app_state("ONBOARDING")
	else: start_journey("V1_MAIN", slot_id)


func _on_chapter_replay_requested(slot_id: String, node_id: String) -> void:
	_call_if(soul_ledger, "enter_chapter_replay", [slot_id])
	_call_if(hud_shell, "set_replay_badge", [true])
	load_story_node(node_id)


func _on_onboarding_completed(selection: Dictionary) -> void:
	_current_route_pack = String(selection.get("life_pack", "L2"))
	_current_route_arc = String(selection.get("conflict_arc", "D"))
	_current_pronoun = String(selection.get("pronoun", "TA"))
	_call_if(level_runner, "set_seamless_route", [_current_route_pack, _current_route_arc, _current_pronoun, {"do_not_prompt_reconcile": _do_not_prompt_reconcile}])
	var slot_id: String = "slot_1"
	if soul_ledger != null and "state" in soul_ledger and soul_ledger.get("state") != null:
		var s_v: Variant = _call_if(soul_ledger.get("state"), "get_active_slot_id")
		if s_v is String and String(s_v) != "": slot_id = String(s_v)
	start_journey("V1_MAIN", slot_id)


func _on_hud_hint_requested(tier: int) -> void:
	_call_if(word_board, "request_hint", [tier])
	if event_bus != null and event_bus.has_signal("hint_requested"): event_bus.emit_signal("hint_requested", tier)
func _on_hud_mute_toggled(muted: bool) -> void:
	_call_if(audio_director, "set_muted", [muted])
	_call_if(soul_ledger, "set_setting", ["muted", muted])
func _on_linger_on_desk() -> void:
	_set_ui_visibility(false, false, true, false, false)
	_call_if(gameplay_stage_ui, "set_stage_visible", [false])
	set_quadrant("QUAD_DESK", false)
	_set_app_state("N5_LINGER")
func _on_crisis_gate_triggered(source_node: String) -> void:
	_modal_blocking = true
	_set_node_visible(crisis_overlay, true)
	_call_if(crisis_overlay, "show_support_card", [{"source_node": source_node}])


func _set_ui_visibility(title_v: bool, onboard_v: bool, hud_v: bool, receipt_v: bool, codex_v: bool) -> void:
	_set_node_visible(title_slots_ui, title_v)
	_set_node_visible(onboarding_ui, onboard_v)
	_set_node_visible(hud_shell, hud_v)
	_call_if(hud_shell, "set_hud_visible", [hud_v])
	_set_node_visible(gameplay_stage_ui, hud_v and not gallery_mode)
	_call_if(gameplay_stage_ui, "set_stage_visible", [hud_v and not gallery_mode])
	_set_node_visible(finale_receipt_ui, receipt_v)
	_set_node_visible(codex_shelf_ui, codex_v)


func _set_node_visible(n: Node, v: bool) -> void:
	if n is CanvasLayer: (n as CanvasLayer).visible = v
	elif n is CanvasItem: (n as CanvasItem).visible = v
func _set_app_state(next_state: String) -> void:
	if app_state != next_state:
		app_state = next_state
		app_state_changed.emit(app_state)


func _mount_node(key: String, parent_node: Node) -> Node:
	var inst: Variant = _instantiate_soft(key)
	if inst is Node:
		(inst as Node).name = key
		parent_node.add_child(inst as Node)
		return inst as Node
	return null


func _instantiate_soft(key: String) -> Variant:
	var script_path: String = String(MODULE_PATHS.get(key, ""))
	if script_path == "" or not ResourceLoader.exists(script_path):
		if not _missing_modules.has(key): _missing_modules.append(key)
		return null
	var res: Resource = load(script_path)
	if not (res is GDScript) or not (res as GDScript).can_instantiate():
		if not _missing_modules.has(key): _missing_modules.append(key)
		return null
	if not _loaded_modules.has(key): _loaded_modules.append(key)
	return (res as GDScript).new()


func _connect_safe(obj: Object, sig_name: StringName, cb: Callable) -> void:
	if obj != null and is_instance_valid(obj) and obj.has_signal(sig_name) and not obj.is_connected(sig_name, cb):
		obj.connect(sig_name, cb)
		_connections.append({"ref": weakref(obj), "sig": sig_name, "cb": cb})


func _disconnect_all_tracked() -> void:
	for item: Dictionary in _connections:
		var wref: WeakRef = item.get("ref", null) as WeakRef
		var obj: Variant = wref.get_ref() if wref != null else null
		if obj != null and obj is Object and is_instance_valid(obj as Object):
			var sig_name: StringName = item.get("sig", &"")
			var cb: Callable = item.get("cb", Callable())
			if (obj as Object).is_connected(sig_name, cb): (obj as Object).disconnect(sig_name, cb)
	_connections.clear()


func _call_if(target: Variant, method_name: String, args: Array = []) -> Variant:
	if target != null and target is Object and is_instance_valid(target as Object) and (target as Object).has_method(method_name):
		return (target as Object).callv(method_name, args)
	return null


func _call_static_if_exists(script_path: String, method_names: Array[String], args: Array = []) -> Variant:
	if not ResourceLoader.exists(script_path): return null
	var res: Resource = load(script_path)
	if not (res is Script): return null
	var scr: Script = res as Script
	for m: String in method_names:
		for mi: Dictionary in scr.get_script_method_list():
			if String(mi.get("name", "")) == m: return scr.callv(m, args)
	return null


func _exit_tree() -> void:
	_exit_legacy_track()
	_kill_enter_tween()
	_disconnect_all_tracked()
	if get_tree() != null and get_tree().root != null and get_tree().root.has_meta("v8_gallery_mode"):
		get_tree().root.remove_meta("v8_gallery_mode")
	_on_lifecycle_shutdown_hook()
	_call_if(lifecycle_guard, "teardown_scene_objects")
	for svc: Node in _owned_services: _call_if(svc, "prepare_shutdown")
	_owned_services.clear()
	config_registry = null
	token_algebra = null
	safety_guardrails = null
