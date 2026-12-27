extends SceneTree

## Godogen Build-Time SceneTree Builder for 《给明天留一份》.
## Programmatically assembles and verifies res://scenes/main.tscn with strict owner-chain
## rules, script-before-export ordering, local transforms only, and exact pack node-count validation.
## Automatically wires Stage 3 enhancement modules when present on disk (detecting each script's
## instance base type dynamically so RefCounted helpers stay out of the SceneTree while Node/Control/
## CanvasLayer modules pack cleanly).
## ZERO autoload identifiers, ZERO runtime logic (_ready/_process/signals).
##
## Run headless:
##   timeout 60 godot --headless --path /home/dianrobot/pkson/game --script res://tools/build_scenes.gd

const MAIN_SCENE_PATH: String = "res://scenes/main.tscn"

const SCRIPT_MAIN_CONTROLLER: String = "res://scripts/core/main_scene_controller.gd"
const SCRIPT_SCENE_STAGE_25D: String = "res://scripts/stage/scene_stage_25d.gd"
const SCRIPT_PARALLAX_CAMERA: String = "res://scripts/stage/parallax_camera_25d.gd"
const SCRIPT_LIGHTING_DIRECTOR: String = "res://scripts/stage/lighting_director.gd"
const SCRIPT_TACTILE_CONTROLLER: String = "res://scripts/interaction/tactile_prop_controller.gd"
const SCRIPT_CONDENSATION_PAINTER: String = "res://scripts/interaction/condensation_painter.gd"
const SCRIPT_TITLE_SCREEN: String = "res://scripts/ui/title_screen.gd"
const SCRIPT_SUBTITLE_BAR: String = "res://scripts/ui/minimal_subtitle_bar.gd"
const SCRIPT_CHOICE_PILLS: String = "res://scripts/ui/choice_pills.gd"
const SCRIPT_VOICE_BAR: String = "res://scripts/ui/wechat_voice_bar.gd"
const SCRIPT_KEEPSAKE_JOURNAL: String = "res://scripts/ui/warm_keepsake_journal.gd"
const SCRIPT_FINALE_MONTAGE: String = "res://scripts/ui/finale_montage_view.gd"
const SCRIPT_QUIET_PAUSE: String = "res://scripts/ui/quiet_pause_menu.gd"

## Optional Stage 3 enhancement scripts (attached automatically when present and Node-based).
const STAGE3_CINEMA_HUD_COORDINATOR: String = "res://scripts/ui/cinema_hud_coordinator.gd"
const STAGE3_SCENE_TRANSITION_BRIDGE: String = "res://scripts/core/scene_transition_bridge.gd"
const STAGE3_FOLEY_DIRECTOR: String = "res://scripts/audio/foley_and_ambience_director.gd"
const STAGE3_VOICE_WHISPER_PROMPT: String = "res://scripts/ui/voice_whisper_prompt.gd"
const STAGE3_WINDOW_WEATHER_RIG_CANDIDATES: PackedStringArray = [
	"res://scripts/stage/window_weather_rig.gd",
	"res://scripts/stage/weather_rig.gd",
]
const STAGE3_IMPLICIT_TRACKER_CANDIDATES: PackedStringArray = [
	"res://scripts/core/implicit_signal_tracker.gd",
	"res://scripts/domain/implicit_signal_tracker.gd",
]
const STAGE3_PROP_ANCHOR_CANDIDATES: PackedStringArray = [
	"res://scripts/stage/prop_anchor_layout.gd",
	"res://scripts/interaction/prop_anchor_layout.gd",
]
const STAGE3_KEEPSAKE_EXPORTER_CANDIDATES: PackedStringArray = [
	"res://scripts/ui/keepsake_card_exporter.gd",
]

## v10.0 Director's Cut optional Node/Control modules (attached cleanly when present).
const V10_FREE_ROAM_DIRECTOR: String = "res://scripts/v10/free_roam_director.gd"
const V10_AUDIO_BRIDGE: String = "res://scripts/v10/v10_audio_bridge.gd"
const V10_AMBIENT_EVENTS: String = "res://scripts/v10/ambient_micro_events.gd"
const V10_CAMERA_RIG: String = "res://scripts/v10/v10_free_roam_camera_rig.gd"
const V10_GESTURE_RIBBON: String = "res://scripts/v10/gesture_memory_ribbon.gd"
const V10_GUIDANCE_OVERLAY: String = "res://scripts/v10/diegetic_guidance_overlay.gd"
const V10_RICH_DIALOGUE: String = "res://scripts/v10/rich_dialogue_presenter.gd"
const V10_CORNER_TRAY: String = "res://scripts/v10/free_roam_corner_tray.gd"
const V10_WECHAT_PHONE: String = "res://scripts/v10/wechat_phone_panel.gd"
const V10_RADIO_PANEL: String = "res://scripts/v10/late_night_radio_panel.gd"
const V10_WORKBENCH_3D: String = "res://scripts/v10/keepsake_3d_workbench.gd"
const V10_SCENE_MAP_DRAWER: String = "res://scripts/v10/v10_scene_map_drawer.gd"
const V10_EPILOGUE_COMPOSER: String = "res://scripts/v10/v10_epilogue_letter_composer.gd"

var _script_load_failed: bool = false


func _initialize() -> void:
	var err: Error = build_all()
	if err != OK:
		push_error("build_scenes.gd: build_all failed with error %d" % int(err))
		quit(1)
		return
	quit(0)


func build_all() -> Error:
	var scenes_dir_abs: String = ProjectSettings.globalize_path("res://scenes")
	var dir_err: Error = DirAccess.make_dir_recursive_absolute(scenes_dir_abs)
	if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
		push_error("build_scenes.gd: failed to create res://scenes (%d)" % int(dir_err))
		return dir_err

	var main_root: Node = _build_main_tree()
	if main_root == null:
		return ERR_CANT_CREATE

	var save_err: Error = pack_and_save(main_root, MAIN_SCENE_PATH)
	main_root.free()
	return save_err


func pack_and_save(scene_root: Node, path: String) -> Error:
	if scene_root == null:
		return ERR_INVALID_PARAMETER

	set_owner_recursive(scene_root, scene_root)
	var expected_count: int = count_nodes(scene_root)
	if expected_count <= 0:
		push_error("build_scenes.gd: empty scene tree for %s" % path)
		return ERR_INVALID_DATA

	var packed: PackedScene = PackedScene.new()
	var pack_err: Error = packed.pack(scene_root)
	if pack_err != OK:
		push_error("build_scenes.gd: PackedScene.pack failed for %s (%d)" % [path, int(pack_err)])
		return pack_err

	var verify_instance: Node = packed.instantiate()
	if verify_instance == null:
		push_error("build_scenes.gd: verification instantiate failed for %s" % path)
		return ERR_CANT_CREATE

	var actual_count: int = count_nodes(verify_instance)
	verify_instance.free()
	if actual_count != expected_count:
		push_error(
			"build_scenes.gd: node count mismatch for %s (expected=%d actual=%d)"
			% [path, expected_count, actual_count]
		)
		return ERR_BUG

	var save_err: Error = ResourceSaver.save(packed, path)
	if save_err != OK:
		push_error("build_scenes.gd: ResourceSaver.save failed for %s (%d)" % [path, int(save_err)])
		return save_err

	print("BUILD_SCENES_OK path=%s expected=%d actual=%d" % [path, expected_count, actual_count])
	return OK


## Walks descendants and assigns owner = scene_root, strictly stopping before recursing
## into any external instanced scene (non-empty scene_file_path).
func set_owner_recursive(node: Node, scene_root: Node) -> void:
	for child: Node in node.get_children():
		child.owner = scene_root
		if child.scene_file_path.is_empty():
			set_owner_recursive(child, scene_root)


## Counts all builder-owned nodes (stopping below external instanced scenes for exact parity).
func count_nodes(node: Node) -> int:
	var total: int = 1
	for child: Node in node.get_children():
		if child.scene_file_path.is_empty():
			total += count_nodes(child)
		else:
			total += 1
	return total


func _build_main_tree() -> Node:
	_script_load_failed = false
	var main_node: Node = Node.new()
	main_node.name = "Main"
	if not _attach_script(main_node, SCRIPT_MAIN_CONTROLLER):
		main_node.free()
		return null

	# 1. StageHost -> SceneStage25D -> ParallaxCamera25D + LightRig (+ optional Stage 3 stage rigs)
	var stage_host: Node2D = Node2D.new()
	stage_host.name = "StageHost"
	stage_host.position = Vector2.ZERO
	main_node.add_child(stage_host)

	var scene_stage: Node2D = Node2D.new()
	scene_stage.name = "SceneStage25D"
	scene_stage.position = Vector2.ZERO
	if not _attach_script(scene_stage, SCRIPT_SCENE_STAGE_25D):
		main_node.free()
		return null
	stage_host.add_child(scene_stage)

	var parallax_cam: Node2D = Node2D.new()
	parallax_cam.name = "ParallaxCamera25D"
	parallax_cam.position = Vector2.ZERO
	if not _attach_script(parallax_cam, SCRIPT_PARALLAX_CAMERA):
		main_node.free()
		return null
	scene_stage.add_child(parallax_cam)

	var light_rig: Node2D = Node2D.new()
	light_rig.name = "LightRig"
	light_rig.position = Vector2.ZERO
	light_rig.z_index = 40
	if not _attach_script(light_rig, SCRIPT_LIGHTING_DIRECTOR):
		main_node.free()
		return null
	scene_stage.add_child(light_rig)

	_try_add_optional_node(scene_stage, "WindowWeatherRig", STAGE3_WINDOW_WEATHER_RIG_CANDIDATES, false)
	_try_add_optional_node(scene_stage, "PropAnchorLayout", STAGE3_PROP_ANCHOR_CANDIDATES, false)
	_try_add_optional_node(scene_stage, "V10FreeRoamCameraRig", PackedStringArray([V10_CAMERA_RIG]), false)

	# 2. TactilePropController + CondensationPainter
	var prop_controller: Node = Node.new()
	prop_controller.name = "TactilePropController"
	if not _attach_script(prop_controller, SCRIPT_TACTILE_CONTROLLER):
		main_node.free()
		return null
	main_node.add_child(prop_controller)

	var condensation_painter: Node = Node.new()
	condensation_painter.name = "CondensationPainter"
	if not _attach_script(condensation_painter, SCRIPT_CONDENSATION_PAINTER):
		main_node.free()
		return null
	prop_controller.add_child(condensation_painter)

	# 3. Optional Stage 3 & v10 Core & Audio Director Nodes (direct children of Main)
	_try_add_optional_node(main_node, "SceneTransitionBridge", PackedStringArray([STAGE3_SCENE_TRANSITION_BRIDGE]), false)
	_try_add_optional_node(main_node, "FoleyAndAmbienceDirector", PackedStringArray([STAGE3_FOLEY_DIRECTOR]), false)
	_try_add_optional_node(main_node, "ImplicitSignalTracker", STAGE3_IMPLICIT_TRACKER_CANDIDATES, false)
	_try_add_optional_node(main_node, "FreeRoamDirector", PackedStringArray([V10_FREE_ROAM_DIRECTOR]), false)
	_try_add_optional_node(main_node, "V10AudioBridge", PackedStringArray([V10_AUDIO_BRIDGE]), false)
	_try_add_optional_node(main_node, "AmbientMicroEvents", PackedStringArray([V10_AMBIENT_EVENTS]), false)

	# 4. CinemaHUD (CanvasLayer layer=30; attaches CinemaHUDCoordinator directly when CanvasLayer-based)
	var cinema_hud: CanvasLayer = CanvasLayer.new()
	cinema_hud.name = "CinemaHUD"
	_try_attach_canvas_layer_script(cinema_hud, STAGE3_CINEMA_HUD_COORDINATOR)
	cinema_hud.layer = 30
	main_node.add_child(cinema_hud)

	var title_screen: Control = _make_fullscreen_ui_control(
		"TitleScreen",
		SCRIPT_TITLE_SCREEN,
		Control.MOUSE_FILTER_STOP,
		true
	)
	if title_screen == null:
		main_node.free()
		return null
	cinema_hud.add_child(title_screen)

	var subtitle_bar: Control = _make_fullscreen_ui_control(
		"MinimalSubtitleBar",
		SCRIPT_SUBTITLE_BAR,
		Control.MOUSE_FILTER_IGNORE,
		true
	)
	if subtitle_bar == null:
		main_node.free()
		return null
	cinema_hud.add_child(subtitle_bar)

	var choice_pills: Control = _make_fullscreen_ui_control(
		"ChoicePills",
		SCRIPT_CHOICE_PILLS,
		Control.MOUSE_FILTER_IGNORE,
		true
	)
	if choice_pills == null:
		main_node.free()
		return null
	cinema_hud.add_child(choice_pills)

	var voice_bar: Control = _make_fullscreen_ui_control(
		"WeChatVoiceBar",
		SCRIPT_VOICE_BAR,
		Control.MOUSE_FILTER_IGNORE,
		true
	)
	if voice_bar == null:
		main_node.free()
		return null
	cinema_hud.add_child(voice_bar)

	_try_add_optional_node(cinema_hud, "VoiceWhisperPrompt", PackedStringArray([STAGE3_VOICE_WHISPER_PROMPT]), false)

	var journal: Control = _make_fullscreen_ui_control(
		"WarmKeepsakeJournal",
		SCRIPT_KEEPSAKE_JOURNAL,
		Control.MOUSE_FILTER_IGNORE,
		false
	)
	if journal == null:
		main_node.free()
		return null
	cinema_hud.add_child(journal)

	var finale_view: Control = _make_fullscreen_ui_control(
		"FinaleMontageView",
		SCRIPT_FINALE_MONTAGE,
		Control.MOUSE_FILTER_IGNORE,
		false
	)
	if finale_view == null:
		main_node.free()
		return null
	cinema_hud.add_child(finale_view)

	_try_add_optional_node(cinema_hud, "KeepsakeCardExporter", STAGE3_KEEPSAKE_EXPORTER_CANDIDATES, false)

	# 4b. v10.0 Director's Cut Autonomous Space, Drawers, 3D Workbench & Epilogue Composer
	_try_add_optional_node(cinema_hud, "GestureMemoryRibbon", PackedStringArray([V10_GESTURE_RIBBON]), false)
	_try_add_optional_node(cinema_hud, "DiegeticGuidanceOverlay", PackedStringArray([V10_GUIDANCE_OVERLAY]), false)
	_try_add_optional_node(cinema_hud, "RichDialoguePresenter", PackedStringArray([V10_RICH_DIALOGUE]), false)
	_try_add_optional_node(cinema_hud, "FreeRoamCornerTray", PackedStringArray([V10_CORNER_TRAY]), false)
	_try_add_optional_node(cinema_hud, "WeChatPhonePanel", PackedStringArray([V10_WECHAT_PHONE]), false)
	_try_add_optional_node(cinema_hud, "LateNightRadioPanel", PackedStringArray([V10_RADIO_PANEL]), false)
	_try_add_optional_node(cinema_hud, "Keepsake3DWorkbench", PackedStringArray([V10_WORKBENCH_3D]), false)
	_try_add_optional_node(cinema_hud, "V10SceneMapDrawer", PackedStringArray([V10_SCENE_MAP_DRAWER]), false)
	_try_add_optional_node(cinema_hud, "V10EpilogueLetterComposer", PackedStringArray([V10_EPILOGUE_COMPOSER]), false)

	var pause_menu: Control = _make_fullscreen_ui_control(
		"QuietPauseMenu",
		SCRIPT_QUIET_PAUSE,
		Control.MOUSE_FILTER_IGNORE,
		true
	)
	if pause_menu == null:
		main_node.free()
		return null
	cinema_hud.add_child(pause_menu)

	if _script_load_failed:
		push_error("build_scenes.gd: aborting pack because one or more scripts failed to compile")
		main_node.free()
		return null

	return main_node


func _try_attach_canvas_layer_script(canvas_layer: CanvasLayer, script_path: String) -> bool:
	var scr: Script = _load_optional_script(script_path)
	if scr == null:
		return false
	var base_type: StringName = scr.get_instance_base_type()
	if base_type == &"CanvasLayer":
		canvas_layer.set_script(scr)
		return true
	return false


func _try_add_optional_node(
	parent: Node,
	node_name: String,
	candidate_paths: PackedStringArray,
	initially_visible_for_control: bool
) -> Node:
	for path: String in candidate_paths:
		var scr: Script = _load_optional_script(path)
		if scr == null:
			continue
		var base_type: StringName = scr.get_instance_base_type()
		if not ClassDB.is_parent_class(base_type, &"Node"):
			# RefCounted / Resource helpers are instantiated by MainSceneController, not packed as Nodes.
			return null
		var instance_obj: Variant = ClassDB.instantiate(base_type)
		if not (instance_obj is Node):
			return null
		var child: Node = instance_obj as Node
		child.name = node_name
		# Godogen rule: attach script BEFORE setting properties/exports.
		child.set_script(scr)
		if child is Control:
			var ctrl: Control = child as Control
			ctrl.layout_mode = 1
			ctrl.anchors_preset = Control.PRESET_FULL_RECT
			ctrl.anchor_left = 0.0
			ctrl.anchor_top = 0.0
			ctrl.anchor_right = 1.0
			ctrl.anchor_bottom = 1.0
			ctrl.offset_left = 0.0
			ctrl.offset_top = 0.0
			ctrl.offset_right = 0.0
			ctrl.offset_bottom = 0.0
			ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ctrl.visible = initially_visible_for_control
		elif child is Node2D:
			(child as Node2D).position = Vector2.ZERO
		parent.add_child(child)
		return child
	return null


func _load_optional_script(script_path: String) -> Script:
	if script_path.is_empty() or not FileAccess.file_exists(script_path):
		return null
	var res: Resource = load(script_path)
	if res is Script:
		var scr: Script = res as Script
		if scr.can_instantiate():
			return scr
	push_error("build_scenes.gd: optional script exists on disk but failed to compile: %s" % script_path)
	_script_load_failed = true
	return null


func _make_fullscreen_ui_control(
	node_name: String,
	script_path: String,
	mouse_filter_mode: Control.MouseFilter,
	initially_visible: bool
) -> Control:
	var ctrl: Control = Control.new()
	ctrl.name = node_name
	# Godogen rule: attach script BEFORE setting properties/exports.
	if not _attach_script(ctrl, script_path):
		ctrl.free()
		return null
	ctrl.layout_mode = 1
	ctrl.anchors_preset = Control.PRESET_FULL_RECT
	ctrl.anchor_left = 0.0
	ctrl.anchor_top = 0.0
	ctrl.anchor_right = 1.0
	ctrl.anchor_bottom = 1.0
	ctrl.offset_left = 0.0
	ctrl.offset_top = 0.0
	ctrl.offset_right = 0.0
	ctrl.offset_bottom = 0.0
	ctrl.mouse_filter = mouse_filter_mode
	ctrl.visible = initially_visible
	return ctrl


func _attach_script(node: Node, script_path: String) -> bool:
	if not ResourceLoader.exists(script_path):
		push_error("build_scenes.gd: missing required script %s" % script_path)
		_script_load_failed = true
		return false
	var res: Resource = load(script_path)
	if not (res is Script):
		push_error("build_scenes.gd: resource is not a Script: %s" % script_path)
		_script_load_failed = true
		return false
	var scr: Script = res as Script
	if not scr.can_instantiate():
		push_error("build_scenes.gd: required script failed to compile (cannot instantiate): %s" % script_path)
		_script_load_failed = true
		return false
	node.set_script(scr)
	return true
