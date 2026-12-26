class_name AppRootV8
extends Node
## v8.0 top-level scene & lifecycle coordinator bridging 7 layers + 3 Autoloads.
## All cross-module dependencies use ResourceLoader.exists + load + has_method soft loading.

@warning_ignore("unused_signal")
signal app_state_changed(new_state: String)
@warning_ignore("unused_signal")
signal gallery_mode_entered(status: Dictionary)
@warning_ignore("unused_signal")
signal smoke_completed(report: Dictionary)

const QUADRANTS: Array[String] = ["QUAD_DESK", "QUAD_WINDOW", "QUAD_KITCHEN_CORNER", "QUAD_SHELF"]
const PHASES: Array[String] = ["night", "lamp", "overcast", "dusk", "morning"]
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
	"HudShell": "res://scripts/ui/hud_shell.gd", "TitleAndSlotsUI": "res://scripts/ui/title_and_slots_ui.gd",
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
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST: _on_pause_toggle_requested()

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
		[word_board, &"hint_shimmer_triggered", "_on_board_hint_shimmer"], [tactile_rituals, &"ritual_completed", "_on_ritual_completed"],
		[level_runner, &"node_entered", "_on_runner_node_entered"], [level_runner, &"journey_completed", "_on_runner_journey_completed"],
		[finale_director, &"beat_started", "_on_finale_beat_started"], [finale_director, &"finale_completed", "_on_finale_match_cut_completed"],
		[title_slots_ui, &"continue_story_requested", "_on_continue_story_requested"], [title_slots_ui, &"start_full_story_requested", "_on_start_full_story"],
		[title_slots_ui, &"start_short_letter_requested", "_on_start_short_letter"],
		[title_slots_ui, &"start_six_chapter_requested", "_on_start_six_chapter"], [title_slots_ui, &"chapter_replay_requested", "_on_chapter_replay_requested"],
		[title_slots_ui, &"codex_requested", "open_codex"], [title_slots_ui, &"settings_requested", "_on_title_settings_requested"],
		[onboarding_ui, &"onboarding_completed", "_on_onboarding_completed"], [hud_shell, &"journal_requested", "open_journal_drawer"],
		[hud_shell, &"hint_requested", "_on_hud_hint_requested"], [hud_shell, &"mute_toggled", "_on_hud_mute_toggled"],
		[hud_shell, &"settings_requested", "_on_gameplay_settings_requested"], [hud_shell, &"quadrant_selected", "_on_hud_quadrant_selected"],
		[journal_drawer_ui, &"inspect_prop_requested", "_on_inspect_prop_requested"], [finale_receipt_ui, &"pass_phone_mode_changed", "_on_pass_phone_mode_changed"],
		[finale_receipt_ui, &"linger_on_desk_requested", "_on_linger_on_desk"], [finale_receipt_ui, &"close_journal_exit_requested", "_on_exit_requested"],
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
	_call_if(render_tier_manager, "apply_settings", [settings])
	for target: Node in [vfx_coordinator, lighting_director, camera_rig, polaroid_gallery]:
		_call_if(target, "set_reduced_motion", [reduced_motion])
	_call_if(input_router, "set_tap_replace_drag", [bool(settings.get("tap_replace_drag", false))])
	_call_if(word_board, "compute_token_layout", [font_scale])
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
	_call_if(soul_ledger, "exit_chapter_replay")
	_set_ui_visibility(true, false, false, false, false)
	_call_if(title_slots_ui, "refresh_from_ledger")
	_call_if(hud_shell, "set_replay_badge", [false])
	set_light_phase("lamp", 0.6)
	_call_if(camera_rig, "set_preset", ["TITLE", false])
	_set_app_state("TITLE")

func start_journey(slice_name: String = "V1_MAIN", slot_id: String = "slot_1") -> Dictionary:
	if soul_ledger != null and "state" in soul_ledger and soul_ledger.get("state") != null:
		_call_if(soul_ledger.get("state"), "set_active_slot", [slot_id])
	_set_ui_visibility(false, false, true, false, false)
	_set_app_state("PLAYING")
	var res: Variant = _call_if(level_runner, "start_journey", [slice_name])
	return res as Dictionary if res is Dictionary else {"ok": level_runner != null, "slice": slice_name}

func load_story_node(node_id: String) -> Dictionary:
	_set_ui_visibility(false, false, true, false, false)
	_set_app_state("PLAYING")
	var res: Variant = _call_if(level_runner, "load_node", [node_id])
	if res is Dictionary: return res as Dictionary
	var lvl: Variant = _call_if(config_registry, "get_level", [node_id])
	var scn: Variant = _call_if(config_registry, "get_phrase_scene", [node_id])
	if lvl is Dictionary and not (lvl as Dictionary).is_empty():
		_apply_node_context(node_id, int((lvl as Dictionary).get("calendar_day", 1)), lvl as Dictionary, scn as Dictionary if scn is Dictionary else {})
		return {"ok": true, "node_id": node_id}
	return {"ok": false, "node_id": node_id}

func open_journal_drawer() -> void:
	_set_node_visible(journal_drawer_ui, true)
	_call_if(journal_drawer_ui, "refresh_entries")
	_call_if(journal_drawer_ui, "open_drawer")

func close_journal_drawer() -> void:
	_call_if(journal_drawer_ui, "close_drawer")
	_set_node_visible(journal_drawer_ui, false)

func open_finale_receipt(summary: Dictionary = {}, coplay_wax_seal: bool = false) -> void:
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
	_set_node_visible(settings_a11y_ui, true)
	_call_if(settings_a11y_ui, "open_settings", [in_gameplay])

func open_codex() -> void:
	_set_ui_visibility(false, false, false, false, true)
	_call_if(codex_shelf_ui, "refresh_codex")
	_set_app_state("CODEX")

func trigger_crisis_overlay(source_node: String = "manual") -> void:
	if event_bus != null and event_bus.has_signal("crisis_gate_triggered"): event_bus.emit_signal("crisis_gate_triggered", source_node)
	else: _on_crisis_gate_triggered(source_node)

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
	_call_if(input_router, "reset_fsm")
	_call_if(finale_director, "stop_finale")
	_disconnect_all_tracked()
	for svc: Node in _owned_services: _call_if(svc, "prepare_shutdown")
	if lifecycle_guard != null and lifecycle_guard.has_method("request_quit"):
		await lifecycle_guard.call("request_quit", get_tree(), exit_code)
	elif perform_quit_on_smoke and get_tree() != null:
		await get_tree().process_frame
		get_tree().quit(exit_code)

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
func _on_pause_toggle_requested() -> void:
	if settings_a11y_ui is CanvasItem and (settings_a11y_ui as CanvasItem).visible:
		_call_if(settings_a11y_ui, "close_settings")
		_set_node_visible(settings_a11y_ui, false)
	else: open_settings(app_state == "PLAYING")
func _on_commit_requested() -> void: _call_if(word_board, "commit_draft", ["enter_key"])
func _on_undo_requested() -> void: _call_if(word_board, "undo_last_action")
func _on_board_hint_shimmer(tier: int, hint_text: String, _t: Array) -> void: _call_if(hud_shell, "show_hint", [tier, hint_text])
func _on_finale_beat_started(beat_index: int, _b: String, _t: String) -> void: _call_if(audio_director, "play_finale_matchcut_cue", [beat_index, 0.0])
func _on_finale_match_cut_completed(summary: Dictionary) -> void: open_finale_receipt(summary, false)
func _on_start_short_letter() -> void: start_journey("P0_SHORT_LETTER", "p0_showcase")
func _on_start_six_chapter() -> void: start_journey("P0_SIX_LEVELS", "p0_showcase")
func _on_title_settings_requested() -> void: open_settings(false)
func _on_gameplay_settings_requested() -> void: open_settings(true)
func _on_hud_quadrant_selected(quad_id: String) -> void: set_quadrant(quad_id, false)
func _on_inspect_prop_requested(_p: String, quad: String, _e: String) -> void: set_quadrant(quad, false)
func _on_pass_phone_mode_changed(active: bool) -> void: _call_if(journal_drawer_ui, "set_pass_phone_locked", [active])
func _on_restart_node_requested() -> void: _call_if(word_board, "reset_draft")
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
	if level_runner != null:
		_call_if(level_runner, "commit_current_node", [payload])
		_call_if(level_runner, "advance_next")
	elif event_bus != null and event_bus.has_signal("node_committed"): event_bus.emit_signal("node_committed", payload.duplicate(true))

func _on_ritual_completed(ritual_id: String, payload: Dictionary) -> void:
	_call_if(audio_director, "play_ritual_cue", [ritual_id, "commit"])
	if event_bus != null and event_bus.has_signal("ritual_completed"): event_bus.emit_signal("ritual_completed", ritual_id, payload.duplicate(true))

func _on_runner_node_entered(node_id: String, day: int, meta: Dictionary) -> void:
	var scn_v: Variant = _call_if(config_registry, "get_phrase_scene", [node_id])
	_apply_node_context(node_id, day, meta, scn_v as Dictionary if scn_v is Dictionary else {})

func _apply_node_context(node_id: String, day: int, level_meta: Dictionary, scene_data: Dictionary) -> void:
	var act_idx: int = int(level_meta.get("act", level_meta.get("act_index", 0)))
	set_light_phase(String(level_meta.get("light_phase", "night")), 0.8)
	set_quadrant(String(level_meta.get("quadrant", "QUAD_DESK")), false)
	_call_if(cursor_controller, "set_stage", [clampi(int(level_meta.get("cursor_stage", act_idx + 1)), 1, 5)])
	if not scene_data.is_empty(): _call_if(word_board, "load_scene", [node_id, scene_data, level_meta])
	_call_if(hud_shell, "set_day", [day, String(level_meta.get("title", node_id))])
	_call_if(audio_director, "sync_narrative_score", [act_idx, 0, false])
	if event_bus != null and event_bus.has_signal("node_loaded"): event_bus.emit_signal("node_loaded", node_id, day)

func _on_runner_journey_completed(summary: Dictionary) -> void:
	if finale_director != null and finale_director.has_method("start_finale") and not smoke_mode:
		_set_app_state("FINALE_MATCH_CUT")
		_call_if(finale_director, "start_finale", [summary])
	else: open_finale_receipt(summary, false)

func _on_continue_story_requested(slot_id: String, node_id: String, _day: int) -> void:
	if soul_ledger != null and "state" in soul_ledger and soul_ledger.get("state") != null: _call_if(soul_ledger.get("state"), "set_active_slot", [slot_id])
	load_story_node(node_id if node_id != "" else "LVL_01")

func _on_start_full_story(slot_id: String) -> void:
	if soul_ledger != null and "state" in soul_ledger and soul_ledger.get("state") != null: _call_if(soul_ledger.get("state"), "set_active_slot", [slot_id])
	if onboarding_ui != null:
		_set_ui_visibility(false, true, false, false, false)
		_set_app_state("ONBOARDING")
	else: start_journey("V1_MAIN", slot_id)

func _on_chapter_replay_requested(slot_id: String, node_id: String) -> void:
	_call_if(soul_ledger, "enter_chapter_replay", [slot_id])
	_call_if(hud_shell, "set_replay_badge", [true])
	load_story_node(node_id)

func _on_onboarding_completed(selection: Dictionary) -> void:
	_call_if(level_runner, "set_seamless_route", [String(selection.get("life_pack", "L2")), String(selection.get("conflict_arc", "D")), String(selection.get("pronoun", "TA")), {}])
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
	set_quadrant("QUAD_DESK", false)
	_set_app_state("N5_LINGER")
func _on_crisis_gate_triggered(source_node: String) -> void:
	_set_node_visible(crisis_overlay, true)
	_call_if(crisis_overlay, "show_support_card", [{"source_node": source_node}])

func _set_ui_visibility(title_v: bool, onboard_v: bool, hud_v: bool, receipt_v: bool, codex_v: bool) -> void:
	_set_node_visible(title_slots_ui, title_v)
	_set_node_visible(onboarding_ui, onboard_v)
	_set_node_visible(hud_shell, hud_v)
	_call_if(hud_shell, "set_hud_visible", [hud_v])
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
