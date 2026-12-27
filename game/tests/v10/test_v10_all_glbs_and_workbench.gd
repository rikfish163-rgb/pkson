# res://tests/v10/test_v10_all_glbs_and_workbench.gd
# Comprehensive Godot 4.8 headless SceneTree QA suite for 《给明天留一份》 v10.0:
# 1) Scans ALL *.glb files under res://assets/models/v10/ (>= 35 models).
# 2) Validates GLTFDocument + ResourceLoader loading, MeshInstance3D / surface /
#    material presence, finite world-space AABB scale sanity, and 0 per-model leaks.
# 3) Validates Keepsake3DWorkbench SubViewport 3D stage, loading all >= 35 GLBs
#    without fallback, graceful fallback on missing ID, 360-degree orbit/zoom/drag/
#    turntable, reduced_motion turntable freeze + instant snap, font_scale &
#    irreversible family_boundary_locked, Act IV heart_wax_seal_3d hold + decay +
#    completion + tap_replace_drag + reduced_motion ritual, Dummy audio safety,
#    and 0 ObjectDB/orphan node leaks on synchronous teardown.
#
# Check-only:
#   godot --headless --audio-driver Dummy --path /home/dianrobot/pkson/game --check-only --script res://tests/v10/test_v10_all_glbs_and_workbench.gd
# Execute:
#   godot --headless --audio-driver Dummy --path /home/dianrobot/pkson/game --script res://tests/v10/test_v10_all_glbs_and_workbench.gd
extends SceneTree

const MODELS_V10_DIR: String = "res://assets/models/v10"
const MIN_EXPECTED_GLBS: int = 35
const MIN_EXTENT_M: float = 0.005
const MAX_EXTENT_M: float = 10.0
const VIEWPORT_SIZE: Vector2 = Vector2(1280.0, 720.0)
const WAX_SEAL_MODEL_ID: String = "heart_wax_seal_3d"

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []
var _case_results: Array[Dictionary] = []
var _glb_reports: Array[Dictionary] = []
var _discovered_glb_paths: Array[String] = []
var _glbs_passed: int = 0
var _glbs_failed: int = 0
var _resource_loader_verified: int = 0

## Signal probe counters for Keepsake3DWorkbench
var _sig_keepsake_loaded_count: int = 0
var _sig_last_loaded_id: String = ""
var _sig_last_used_fallback: bool = true
var _sig_orbit_changed_count: int = 0
var _sig_wax_progress_count: int = 0
var _sig_wax_last_progress: float = 0.0
var _sig_wax_stamped_count: int = 0
var _sig_wax_completed_count: int = 0
var _sig_wax_completed_model_id: String = ""
var _sig_wax_completed_inscription: String = ""
var _sig_close_requested_count: int = 0


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	await process_frame

	var cases: Array[String] = [
		"test_discover_all_v10_glbs",
		"test_validate_all_glbs_gltf_and_resourceloader",
		"test_workbench_subviewport_and_all_glbs_load",
		"test_workbench_orbit_zoom_drag_and_reduced_motion",
		"test_workbench_act4_wax_seal_hold_and_tap_ritual",
		"test_workbench_settings_boundary_and_zero_leaks",
	]

	for case_name: String in cases:
		var before_pass: int = _passed
		var before_fail: int = _failed
		var ok: Variant = await call(case_name)
		if ok != true:
			_record_fail("%s: did not return true (runtime error or abort)" % case_name)
		var c_pass: int = _passed - before_pass
		var c_fail: int = _failed - before_fail
		if c_pass == 0 and c_fail == 0:
			_record_fail("%s: executed 0 assertions" % case_name)
			c_fail = _failed - before_fail
		_case_results.append({
			"name": case_name,
			"status": "PASS" if c_fail == 0 else "FAIL",
			"passed": c_pass,
			"failed": c_fail,
		})

	await process_frame
	await process_frame

	var final_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_assert_eq(final_orphans, 0, "final orphan node count at exit is 0")

	var summary: Dictionary = {
		"suite": "test_v10_all_glbs_and_workbench",
		"verdict": "PASS" if (_failed == 0 and _passed > 0) else "FAIL",
		"audio_driver": AudioServer.get_driver_name(),
		"min_expected_glbs": MIN_EXPECTED_GLBS,
		"discovered_glbs": _discovered_glb_paths.size(),
		"glbs_passed": _glbs_passed,
		"glbs_failed": _glbs_failed,
		"resource_loader_verified": _resource_loader_verified,
		"assertions_passed": _passed,
		"assertions_failed": _failed,
		"cases": _case_results,
		"models": _glb_reports,
		"failures": _failures,
	}
	print(JSON.stringify(summary, "  "))
	print("Results: %d passed, %d failed (glbs: %d/%d passed)" % [
		_passed,
		_failed,
		_glbs_passed,
		_discovered_glb_paths.size(),
	])
	quit(1 if (_failed > 0 or _passed == 0) else 0)


# ==============================================================================
# Case 1: Discover all *.glb files under res://assets/models/v10/
# ==============================================================================

func test_discover_all_v10_glbs() -> bool:
	_discovered_glb_paths = _discover_glb_files(MODELS_V10_DIR)
	_assert_true(
		_discovered_glb_paths.size() >= MIN_EXPECTED_GLBS,
		"discovered >= %d GLBs under %s (got %d)" % [
			MIN_EXPECTED_GLBS,
			MODELS_V10_DIR,
			_discovered_glb_paths.size(),
		]
	)

	var has_wax_seal: bool = false
	for p: String in _discovered_glb_paths:
		if p.get_file().get_basename() == WAX_SEAL_MODEL_ID:
			has_wax_seal = true
			break
	_assert_true(
		has_wax_seal,
		"Act IV %s.glb is present under %s" % [WAX_SEAL_MODEL_ID, MODELS_V10_DIR]
	)
	return true


# ==============================================================================
# Case 2: Validate EVERY *.glb via GLTFDocument + ResourceLoader + AABB + 0 leaks
# ==============================================================================

func test_validate_all_glbs_gltf_and_resourceloader() -> bool:
	for glb_path: String in _discovered_glb_paths:
		var ok: bool = await _verify_single_glb(glb_path)
		if ok:
			_glbs_passed += 1
		else:
			_glbs_failed += 1
	_assert_eq(
		_glbs_failed,
		0,
		"all %d discovered GLBs passed GLTFDocument/ResourceLoader/AABB/leak checks" % _discovered_glb_paths.size()
	)
	return true


func _verify_single_glb(glb_path: String) -> bool:
	var before_fail: int = _failed
	var baseline_nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var baseline_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	var label: String = glb_path.get_file()
	var abs_path: String = ProjectSettings.globalize_path(glb_path)
	_assert_true(FileAccess.file_exists(abs_path), "%s: file exists on disk" % label)

	# Path A: Runtime GLTFDocument validation
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var err: Error = doc.append_from_file(abs_path, state)
	_assert_eq(err, OK, "%s: GLTFDocument.append_from_file == OK" % label)

	var scene_root: Node = null
	if err == OK:
		scene_root = doc.generate_scene(state)
	_assert_true(scene_root != null, "%s: GLTFDocument.generate_scene non-null" % label)

	var mesh_count: int = 0
	var surface_count: int = 0
	var material_count: int = 0
	var aabb_size_arr: Array[float] = [0.0, 0.0, 0.0]
	var max_ext: float = 0.0

	if scene_root != null:
		root.add_child(scene_root)
		await process_frame

		var stats: Dictionary = _inspect_scene_3d(scene_root)
		mesh_count = int(stats["mesh_count"])
		surface_count = int(stats["surface_count"])
		material_count = int(stats["material_count"])
		var has_aabb: bool = bool(stats["has_aabb"])
		var aabb: AABB = stats["aabb"] as AABB

		_assert_true(mesh_count >= 1, "%s: >= 1 MeshInstance3D (got %d)" % [label, mesh_count])
		_assert_true(surface_count >= 1, "%s: >= 1 mesh surface (got %d)" % [label, surface_count])
		_assert_true(material_count >= 1, "%s: >= 1 material (got %d)" % [label, material_count])
		_assert_true(
			has_aabb and _is_aabb_finite(aabb),
			"%s: world-space AABB is finite and non-empty" % label
		)
		if has_aabb and _is_aabb_finite(aabb):
			aabb_size_arr = [
				snappedf(aabb.size.x, 0.0001),
				snappedf(aabb.size.y, 0.0001),
				snappedf(aabb.size.z, 0.0001),
			]
			max_ext = _aabb_max_extent(aabb)
			_assert_true(
				max_ext >= MIN_EXTENT_M and max_ext <= MAX_EXTENT_M,
				"%s: AABB max extent %.4fm within [%.3f, %.1f]" % [label, max_ext, MIN_EXTENT_M, MAX_EXTENT_M]
			)

		# Synchronous teardown
		root.remove_child(scene_root)
		scene_root.free()
		scene_root = null

	state = null
	doc = null

	# Path B: ResourceLoader PackedScene validation when imported in .godot
	var res_loader_ok: bool = false
	if ResourceLoader.exists(glb_path):
		var loaded_res: Resource = ResourceLoader.load(glb_path)
		if loaded_res is PackedScene:
			var packed: PackedScene = loaded_res as PackedScene
			var inst: Node = packed.instantiate()
			_assert_true(inst != null, "%s: ResourceLoader PackedScene instantiates non-null" % label)
			if inst != null:
				root.add_child(inst)
				await process_frame
				var r_stats: Dictionary = _inspect_scene_3d(inst)
				var r_meshes: int = int(r_stats["mesh_count"])
				var r_has_aabb: bool = bool(r_stats["has_aabb"])
				var r_aabb: AABB = r_stats["aabb"] as AABB
				_assert_true(
					r_meshes >= 1 and r_has_aabb and _is_aabb_finite(r_aabb),
					"%s: ResourceLoader scene has >= 1 mesh & finite AABB" % label
				)
				root.remove_child(inst)
				inst.free()
				inst = null
				res_loader_ok = true
				_resource_loader_verified += 1
			packed = null
		loaded_res = null

	await process_frame
	var after_nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var after_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_assert_eq(after_nodes, baseline_nodes, "%s: 0 leaked SceneTree nodes" % label)
	_assert_eq(after_orphans, baseline_orphans, "%s: 0 orphan nodes" % label)

	var ok: bool = (_failed == before_fail)
	_glb_reports.append({
		"file": label,
		"path": glb_path,
		"status": "PASS" if ok else "FAIL",
		"gltf_ok": err == OK,
		"resource_loader_ok": res_loader_ok,
		"mesh_count": mesh_count,
		"surface_count": surface_count,
		"material_count": material_count,
		"aabb_size": aabb_size_arr,
		"max_extent_m": snappedf(max_ext, 0.0001),
		"node_delta": after_nodes - baseline_nodes,
		"orphan_delta": after_orphans - baseline_orphans,
	})
	return ok


# ==============================================================================
# Case 3: Keepsake3DWorkbench SubViewport setup + loading ALL >= 35 GLBs
# ==============================================================================

func test_workbench_subviewport_and_all_glbs_load() -> bool:
	var baseline_nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var baseline_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	var host: Control = _create_host_control("WorkbenchAllGlbsHost")
	var wb: Keepsake3DWorkbench = Keepsake3DWorkbench.new()
	host.add_child(wb)
	await process_frame

	_reset_signal_probes()
	wb.keepsake_loaded.connect(_on_keepsake_loaded)

	wb.open_workbench("ceramic_mug_3d", false)
	await process_frame

	_assert_true(wb.is_workbench_open(), "workbench opens cleanly")
	_assert_true(wb.visible, "workbench visible when open")
	_assert_true(wb.is_in_group(&"qa_modal"), "workbench joins qa_modal group when open")

	var svc: SubViewportContainer = wb.get_subviewport_container()
	var sv: SubViewport = wb.get_subviewport()
	var cam: Camera3D = wb.get_stage_camera()
	_assert_true(svc != null, "workbench exposes SubViewportContainer")
	_assert_true(sv != null, "workbench exposes SubViewport")
	_assert_true(cam != null, "workbench exposes stage Camera3D")

	if sv != null:
		_assert_true(sv.transparent_bg, "SubViewport uses transparent_bg=true")
		_assert_true(sv.own_world_3d, "SubViewport uses own_world_3d=true")
		_assert_eq(sv.msaa_3d, Viewport.MSAA_2X, "SubViewport uses MSAA_2X")
		_assert_eq(
			sv.render_target_update_mode,
			SubViewport.UPDATE_WHEN_VISIBLE,
			"SubViewport update mode is UPDATE_WHEN_VISIBLE when open"
		)
		var dir_lights: Array[Node] = []
		_collect_nodes_of_class(sv, "DirectionalLight3D", dir_lights)
		var omni_lights: Array[Node] = []
		_collect_nodes_of_class(sv, "OmniLight3D", omni_lights)
		var envs: Array[Node] = []
		_collect_nodes_of_class(sv, "WorldEnvironment", envs)
		_assert_true(dir_lights.size() >= 2, "SubViewport has warm key + cool rim DirectionalLight3D")
		_assert_true(omni_lights.size() >= 1, "SubViewport has OmniLight3D desk bounce fill")
		_assert_true(envs.size() == 1, "SubViewport has WorldEnvironment")
	if cam != null:
		_assert_true(cam.current, "stage Camera3D is current inside isolated SubViewport")

	# Load EVERY discovered v10 GLB through Keepsake3DWorkbench and verify real GLB (no fallback)
	var loaded_real_count: int = 0
	for glb_path: String in _discovered_glb_paths:
		var model_id: String = glb_path.get_file().get_basename()
		var loaded_ok: bool = wb.load_keepsake(model_id)
		_assert_true(loaded_ok, "workbench.load_keepsake('%s') loads real GLB (returns true)" % model_id)
		_assert_true(
			not wb.is_using_fallback_mesh(),
			"workbench '%s' does not fall back to primitive mesh" % model_id
		)
		_assert_eq(wb.get_current_model_id(), model_id, "workbench current_model_id matches '%s'" % model_id)
		var active_root: Node3D = wb.get_active_model_root()
		_assert_true(active_root != null, "workbench '%s' has non-null active_model_root" % model_id)
		if active_root != null:
			var model_meshes: Array[Node] = []
			_collect_nodes_of_class(active_root, "MeshInstance3D", model_meshes)
			_assert_true(
				model_meshes.size() >= 1,
				"workbench '%s' active_model_root has >= 1 MeshInstance3D" % model_id
			)
		if loaded_ok and not wb.is_using_fallback_mesh():
			loaded_real_count += 1

	_assert_eq(
		loaded_real_count,
		_discovered_glb_paths.size(),
		"workbench loaded all %d discovered v10 GLBs without fallback" % _discovered_glb_paths.size()
	)
	_assert_true(
		_sig_keepsake_loaded_count >= _discovered_glb_paths.size(),
		"keepsake_loaded signal fired for every loaded model"
	)

	# Verify graceful warm primitive fallback for nonexistent model ID
	var missing_res: bool = wb.load_keepsake("__nonexistent_qa_probe_v10__")
	_assert_eq(missing_res, false, "nonexistent model returns false (triggers warm primitive fallback)")
	_assert_true(wb.is_using_fallback_mesh(), "is_using_fallback_mesh() == true for missing model")
	_assert_true(_sig_last_used_fallback, "keepsake_loaded reports used_fallback=true for missing model")
	var fb_root: Node3D = wb.get_active_model_root()
	_assert_true(fb_root != null, "missing model still produces warm primitive fallback Node3D")
	if fb_root != null:
		var fb_meshes: Array[Node] = []
		_collect_nodes_of_class(fb_root, "MeshInstance3D", fb_meshes)
		_assert_true(fb_meshes.size() >= 1, "warm primitive fallback has >= 1 MeshInstance3D")

	_teardown_workbench_sync(wb, host)
	await process_frame

	_assert_true(not is_instance_valid(wb), "workbench synchronously freed")
	_assert_true(not is_instance_valid(sv), "workbench SubViewport synchronously freed")
	_assert_eq(
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		baseline_nodes,
		"Case 3 releases all SceneTree nodes"
	)
	_assert_eq(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		baseline_orphans,
		"Case 3 leaves 0 orphan nodes"
	)
	return true


# ==============================================================================
# Case 4: SubViewport Orbit, Zoom, Pointer Drag, Turntable & reduced_motion
# ==============================================================================

func test_workbench_orbit_zoom_drag_and_reduced_motion() -> bool:
	var baseline_nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var baseline_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	var host: Control = _create_host_control("WorkbenchOrbitHost")
	var wb: Keepsake3DWorkbench = Keepsake3DWorkbench.new()
	host.add_child(wb)
	await process_frame

	_reset_signal_probes()
	wb.orbit_changed.connect(_on_orbit_changed)

	wb.open_workbench("ceramic_mug_3d", false)
	await process_frame

	# 1. Idle turntable is active when reduced_motion == false
	_assert_true(wb.is_idle_turntable_active(), "idle turntable active when open and reduced_motion=false")
	var yaw_before_turn: float = wb.get_orbit_angles().x
	wb._process(0.05)
	wb._process(0.05)
	wb._process(0.05)
	var yaw_after_turn: float = wb.get_orbit_angles().x
	_assert_true(
		not is_equal_approx(yaw_before_turn, yaw_after_turn),
		"idle turntable advances yaw over _process ticks (before=%.3f after=%.3f)" % [yaw_before_turn, yaw_after_turn]
	)

	# 2. Direct set_orbit_angles + pitch clamping
	wb.set_orbit_angles(45.0, 999.0)
	var clamped_high: Vector2 = wb.get_orbit_angles()
	_assert_true(is_equal_approx(clamped_high.x, 45.0), "set_orbit_angles sets yaw=45.0")
	_assert_true(
		is_equal_approx(clamped_high.y, Keepsake3DWorkbench.MAX_PITCH_DEG),
		"set_orbit_angles clamps high pitch to MAX_PITCH_DEG"
	)

	wb.set_orbit_angles(-30.0, -999.0)
	var clamped_low: Vector2 = wb.get_orbit_angles()
	_assert_true(
		is_equal_approx(clamped_low.y, Keepsake3DWorkbench.MIN_PITCH_DEG),
		"set_orbit_angles clamps low pitch to MIN_PITCH_DEG"
	)

	# 3. Pointer drag on SubViewportContainer updates orbit
	wb.set_orbit_angles(0.0, 15.0)
	var svc: SubViewportContainer = wb.get_subviewport_container()
	var before_drag: Vector2 = wb.get_orbit_angles()
	var press_ev: InputEventMouseButton = InputEventMouseButton.new()
	press_ev.button_index = MOUSE_BUTTON_LEFT
	press_ev.pressed = true
	press_ev.position = Vector2(200.0, 180.0)
	svc.gui_input.emit(press_ev)

	var drag_ev: InputEventMouseMotion = InputEventMouseMotion.new()
	drag_ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag_ev.relative = Vector2(80.0, 30.0)
	drag_ev.position = Vector2(280.0, 210.0)
	svc.gui_input.emit(drag_ev)

	var release_ev: InputEventMouseButton = InputEventMouseButton.new()
	release_ev.button_index = MOUSE_BUTTON_LEFT
	release_ev.pressed = false
	release_ev.position = Vector2(280.0, 210.0)
	svc.gui_input.emit(release_ev)

	wb._process(0.08)
	wb._process(0.08)
	var after_drag: Vector2 = wb.get_orbit_angles()
	_assert_true(
		not is_equal_approx(before_drag.x, after_drag.x) and not is_equal_approx(before_drag.y, after_drag.y),
		"pointer drag on SubViewportContainer orbits yaw & pitch (before=%s after=%s)" % [str(before_drag), str(after_drag)]
	)
	_assert_true(_sig_orbit_changed_count > 0, "orbit_changed signal emitted during orbit interactions")

	# 4. reduced_motion freezes idle turntable & snaps orbit/zoom immediately
	wb.set_reduced_motion(true)
	_assert_true(not wb.is_idle_turntable_active(), "idle turntable frozen under reduced_motion=true")
	var frozen_before: Vector2 = wb.get_orbit_angles()
	wb._process(0.05)
	wb._process(0.05)
	wb._process(0.05)
	await process_frame
	await process_frame
	var frozen_after: Vector2 = wb.get_orbit_angles()
	_assert_true(
		frozen_before.is_equal_approx(frozen_after),
		"orbit angles stay completely frozen under reduced_motion=true"
	)

	# Instant snap for orbit_by, set_zoom, reset_orbit under reduced_motion
	wb.set_orbit_angles(10.0, 10.0)
	wb.orbit_by(25.0, 8.0)
	var snapped_orbit: Vector2 = wb.get_orbit_angles()
	_assert_true(
		is_equal_approx(snapped_orbit.x, 35.0) and is_equal_approx(snapped_orbit.y, 18.0),
		"orbit_by snaps immediately under reduced_motion (got=%s)" % str(snapped_orbit)
	)

	wb.set_zoom(0.10)
	_assert_true(
		is_equal_approx(wb.get_zoom(), Keepsake3DWorkbench.MIN_ZOOM),
		"set_zoom clamps to MIN_ZOOM and snaps under reduced_motion"
	)
	wb.set_zoom(9.99)
	_assert_true(
		is_equal_approx(wb.get_zoom(), Keepsake3DWorkbench.MAX_ZOOM),
		"set_zoom clamps to MAX_ZOOM and snaps under reduced_motion"
	)

	wb.reset_orbit()
	var reset_angles: Vector2 = wb.get_orbit_angles()
	_assert_true(
		is_equal_approx(reset_angles.x, Keepsake3DWorkbench.DEFAULT_YAW_DEG)
		and is_equal_approx(reset_angles.y, Keepsake3DWorkbench.DEFAULT_PITCH_DEG)
		and is_equal_approx(wb.get_zoom(), Keepsake3DWorkbench.DEFAULT_ZOOM),
		"reset_orbit restores default yaw/pitch/zoom"
	)

	_teardown_workbench_sync(wb, host)
	await process_frame
	_assert_eq(
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		baseline_nodes,
		"Case 4 releases all SceneTree nodes"
	)
	_assert_eq(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		baseline_orphans,
		"Case 4 leaves 0 orphan nodes"
	)
	return true


# ==============================================================================
# Case 5: Act IV heart_wax_seal_3d hold + decay + tap_replace_drag + reduced_motion
# ==============================================================================

func test_workbench_act4_wax_seal_hold_and_tap_ritual() -> bool:
	var baseline_nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var baseline_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	var host: Control = _create_host_control("WorkbenchWaxSealHost")
	var wb: Keepsake3DWorkbench = Keepsake3DWorkbench.new()
	host.add_child(wb)
	await process_frame

	_reset_signal_probes()
	wb.wax_seal_progress_changed.connect(_on_wax_progress_changed)
	wb.wax_seal_stamped.connect(_on_wax_stamped)
	wb.wax_seal_ritual_completed.connect(_on_wax_completed)

	# 1. Enter Act IV Wax-Seal Ritual with custom inscription phrase
	var phrase: String = "给明天留一份暖光。"
	wb.enter_wax_seal_ritual(phrase)
	await process_frame

	_assert_true(wb.is_workbench_open(), "enter_wax_seal_ritual opens workbench")
	_assert_true(wb.is_wax_seal_mode(), "is_wax_seal_mode() == true")
	_assert_eq(wb.get_current_model_id(), WAX_SEAL_MODEL_ID, "active model is heart_wax_seal_3d")
	_assert_true(not wb.is_using_fallback_mesh(), "heart_wax_seal_3d loads real GLB (not fallback)")
	_assert_true(not wb.is_wax_seal_stamped(), "wax seal starts unstamped")
	_assert_true(is_equal_approx(wb.get_wax_seal_progress(), 0.0), "wax seal progress starts at 0.0")
	_assert_eq(wb.get_active_inscription_text(), phrase, "wax seal inscription displays custom phrase")

	# 2. Hold ritual: partial hold -> early release decay -> full hold completion
	wb.begin_wax_seal_hold()
	for _i: int in range(4):
		wb._process(0.1)
	var mid_progress: float = wb.get_wax_seal_progress()
	_assert_true(
		mid_progress > 0.15 and mid_progress < 0.95,
		"partial hold advances wax_seal_progress cleanly (got=%.3f)" % mid_progress
	)
	_assert_true(not wb.is_wax_seal_stamped(), "partial hold does not prematurely stamp")
	_assert_true(_sig_wax_progress_count > 0, "wax_seal_progress_changed emitted during hold")

	# Early release decays progress
	wb.end_wax_seal_hold()
	wb._process(0.08)
	var decayed_progress: float = wb.get_wax_seal_progress()
	_assert_true(
		decayed_progress < mid_progress,
		"releasing hold early decays wax_seal_progress (mid=%.3f decayed=%.3f)" % [mid_progress, decayed_progress]
	)

	# Complete hold to 1.0
	wb.begin_wax_seal_hold()
	var safety_steps: int = 0
	while not wb.is_wax_seal_stamped() and safety_steps < 30:
		wb._process(0.08)
		safety_steps += 1

	_assert_true(wb.is_wax_seal_stamped(), "continuous hold completes Act IV wax seal ritual")
	_assert_true(is_equal_approx(wb.get_wax_seal_progress(), 1.0), "completed hold progress == 1.0")
	_assert_eq(_sig_wax_stamped_count, 1, "wax_seal_stamped emitted exactly once")
	_assert_eq(_sig_wax_completed_count, 1, "wax_seal_ritual_completed emitted exactly once")
	_assert_eq(_sig_wax_completed_model_id, WAX_SEAL_MODEL_ID, "completed signal model_id is heart_wax_seal_3d")
	_assert_eq(_sig_wax_completed_inscription, phrase, "completed signal inscription matches phrase")

	# Idempotency after stamp
	wb.trigger_wax_seal_tap()
	wb.begin_wax_seal_hold()
	_assert_eq(_sig_wax_stamped_count, 1, "already-stamped ritual does not double-emit wax_seal_stamped")

	# 3. Reset + tap_replace_drag single-tap parity (under reduced_motion=true as well)
	wb.reset_wax_seal_ritual()
	_assert_true(not wb.is_wax_seal_stamped(), "reset_wax_seal_ritual clears stamped state")
	_assert_true(is_equal_approx(wb.get_wax_seal_progress(), 0.0), "reset_wax_seal_ritual resets progress to 0.0")

	wb.set_reduced_motion(true)
	wb.set_tap_replace_drag(true)
	wb.begin_wax_seal_hold()
	_assert_true(
		wb.is_wax_seal_stamped(),
		"begin_wax_seal_hold completes immediately via tap parity when tap_replace_drag=true"
	)
	_assert_eq(_sig_wax_stamped_count, 2, "tap_replace_drag emits wax_seal_stamped")
	_assert_eq(_sig_wax_completed_count, 2, "tap_replace_drag emits wax_seal_ritual_completed")

	# 4. Reset + direct trigger_wax_seal_tap() with tap_replace_drag=false
	wb.reset_wax_seal_ritual()
	wb.set_tap_replace_drag(false)
	wb.trigger_wax_seal_tap()
	_assert_true(wb.is_wax_seal_stamped(), "direct trigger_wax_seal_tap completes ritual")
	_assert_eq(_sig_wax_stamped_count, 3, "direct tap emits wax_seal_stamped")

	# 5. Dummy audio driver guard check
	if AudioServer.get_driver_name() == "Dummy":
		var audio_players: Array[Node] = []
		_collect_nodes_of_class(wb, "AudioStreamPlayer", audio_players)
		for p_node: Node in audio_players:
			var ap: AudioStreamPlayer = p_node as AudioStreamPlayer
			_assert_true(
				not ap.playing,
				"AudioStreamPlayer '%s' does not emit hardware audio under Dummy driver" % ap.name
			)
			_assert_eq(ap.bus, &"SFX", "AudioStreamPlayer '%s' routed strictly to canonical SFX bus" % ap.name)

	_teardown_workbench_sync(wb, host)
	await process_frame
	_assert_eq(
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		baseline_nodes,
		"Case 5 releases all SceneTree nodes"
	)
	_assert_eq(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		baseline_orphans,
		"Case 5 leaves 0 orphan nodes"
	)
	return true


# ==============================================================================
# Case 6: Settings (font_scale, irreversible family_boundary_locked), close & 0 leaks
# ==============================================================================

func test_workbench_settings_boundary_and_zero_leaks() -> bool:
	var baseline_nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var baseline_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	var host: Control = _create_host_control("WorkbenchSettingsHost")
	var wb: Keepsake3DWorkbench = Keepsake3DWorkbench.new()
	host.add_child(wb)
	await process_frame

	_reset_signal_probes()
	wb.close_requested.connect(_on_close_requested)

	wb.apply_settings({
		"font_scale": 1.35,
		"reduced_motion": true,
		"tap_replace_drag": true,
		"family_boundary_locked": true,
	})
	# Irreversibility check: setting false must not unlock family_boundary_locked
	wb.set_family_boundary_locked(false)
	var snap: Dictionary = wb.get_debug_snapshot()
	_assert_true(
		is_equal_approx(float(snap.get("font_scale", 0.0)), 1.35),
		"apply_settings sets font_scale=1.35"
	)
	_assert_true(bool(snap.get("reduced_motion", false)), "apply_settings sets reduced_motion=true")
	_assert_true(bool(snap.get("tap_replace_drag", false)), "apply_settings sets tap_replace_drag=true")
	_assert_true(
		bool(snap.get("family_boundary_locked", false)),
		"family_boundary_locked is irreversible once locked"
	)

	# Forbidden family terms are sanitized when family_boundary_locked == true
	wb.open_workbench("ceramic_mug_3d", false)
	wb.set_inscription("测试标题", "记得回家和父母和解。")
	var sanitized: String = wb.get_active_inscription_text()
	_assert_true(
		not sanitized.contains("父母") and not sanitized.contains("回家") and not sanitized.contains("和解"),
		"family_boundary_locked sanitizes forbidden family terms (got='%s')" % sanitized
	)

	# Close workbench under reduced_motion -> immediate hide + UPDATE_DISABLED + signal
	var sv: SubViewport = wb.get_subviewport()
	wb.close_workbench()
	_assert_true(not wb.is_workbench_open(), "close_workbench sets is_workbench_open=false")
	_assert_true(not wb.visible, "close_workbench hides immediately under reduced_motion")
	_assert_true(not wb.is_in_group(&"qa_modal"), "close_workbench removes qa_modal group")
	_assert_eq(_sig_close_requested_count, 1, "close_workbench emits close_requested")
	if sv != null:
		_assert_eq(
			sv.render_target_update_mode,
			SubViewport.UPDATE_DISABLED,
			"SubViewport switches to UPDATE_DISABLED when closed"
		)

	_teardown_workbench_sync(wb, host)
	await process_frame
	_assert_true(not is_instance_valid(wb), "workbench freed cleanly in Case 6")
	_assert_eq(
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		baseline_nodes,
		"Case 6 releases all SceneTree nodes"
	)
	_assert_eq(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		baseline_orphans,
		"Case 6 leaves 0 orphan nodes"
	)
	return true


# ==============================================================================
# Helpers & Signal Probes
# ==============================================================================

func _reset_signal_probes() -> void:
	_sig_keepsake_loaded_count = 0
	_sig_last_loaded_id = ""
	_sig_last_used_fallback = true
	_sig_orbit_changed_count = 0
	_sig_wax_progress_count = 0
	_sig_wax_last_progress = 0.0
	_sig_wax_stamped_count = 0
	_sig_wax_completed_count = 0
	_sig_wax_completed_model_id = ""
	_sig_wax_completed_inscription = ""
	_sig_close_requested_count = 0


func _on_keepsake_loaded(model_id: String, used_fallback: bool) -> void:
	_sig_keepsake_loaded_count += 1
	_sig_last_loaded_id = model_id
	_sig_last_used_fallback = used_fallback


func _on_orbit_changed(_yaw_deg: float, _pitch_deg: float, _zoom: float) -> void:
	_sig_orbit_changed_count += 1


func _on_wax_progress_changed(progress_01: float) -> void:
	_sig_wax_progress_count += 1
	_sig_wax_last_progress = progress_01


func _on_wax_stamped() -> void:
	_sig_wax_stamped_count += 1


func _on_wax_completed(model_id: String, inscription: String) -> void:
	_sig_wax_completed_count += 1
	_sig_wax_completed_model_id = model_id
	_sig_wax_completed_inscription = inscription


func _on_close_requested() -> void:
	_sig_close_requested_count += 1


func _create_host_control(host_name: String) -> Control:
	var host: Control = Control.new()
	host.name = host_name
	host.position = Vector2.ZERO
	host.size = VIEWPORT_SIZE
	host.custom_minimum_size = VIEWPORT_SIZE
	root.add_child(host)
	return host


func _teardown_workbench_sync(wb: Keepsake3DWorkbench, host: Control) -> void:
	if wb != null and is_instance_valid(wb):
		wb.prepare_shutdown()
		if wb.get_parent() != null:
			wb.get_parent().remove_child(wb)
		wb.free()
	if host != null and is_instance_valid(host):
		if host.get_parent() != null:
			host.get_parent().remove_child(host)
		host.free()


func _inspect_scene_3d(node_root: Node) -> Dictionary:
	var mesh_count: int = 0
	var surface_count: int = 0
	var material_count: int = 0
	var has_aabb: bool = false
	var combined_aabb: AABB = AABB()

	var stack: Array[Node] = [node_root]
	while not stack.is_empty():
		var current: Node = stack.pop_back() as Node
		if current == null:
			continue
		if current is MeshInstance3D:
			var mi: MeshInstance3D = current as MeshInstance3D
			mesh_count += 1
			var mesh: Mesh = mi.mesh
			if mesh != null:
				var s_count: int = mesh.get_surface_count()
				surface_count += s_count
				for s_idx: int in range(s_count):
					var mat: Material = mi.get_surface_override_material(s_idx)
					if mat == null:
						mat = mesh.surface_get_material(s_idx)
					if mat == null:
						mat = mi.material_override
					if mat != null:
						material_count += 1
				var local_aabb: AABB = mesh.get_aabb()
				if _is_aabb_finite(local_aabb) and local_aabb.size.length_squared() > 0.0:
					var world_aabb: AABB = _transform_aabb(mi.global_transform, local_aabb)
					if not has_aabb:
						combined_aabb = world_aabb
						has_aabb = true
					else:
						combined_aabb = combined_aabb.merge(world_aabb)
		for child_idx: int in range(current.get_child_count()):
			var child: Node = current.get_child(child_idx)
			if child != null:
				stack.append(child)

	return {
		"mesh_count": mesh_count,
		"surface_count": surface_count,
		"material_count": material_count,
		"has_aabb": has_aabb,
		"aabb": combined_aabb,
	}


func _collect_nodes_of_class(node: Node, target_class: String, out: Array[Node]) -> void:
	if node == null:
		return
	if node.is_class(target_class):
		out.append(node)
	for child: Node in node.get_children():
		_collect_nodes_of_class(child, target_class, out)


func _transform_aabb(xform: Transform3D, box: AABB) -> AABB:
	var first: Vector3 = xform * box.get_endpoint(0)
	var out: AABB = AABB(first, Vector3.ZERO)
	for idx: int in range(1, 8):
		out = out.expand(xform * box.get_endpoint(idx))
	return out


func _is_aabb_finite(box: AABB) -> bool:
	return box.position.is_finite() and box.size.is_finite()


func _aabb_max_extent(box: AABB) -> float:
	return maxf(box.size.x, maxf(box.size.y, box.size.z))


func _discover_glb_files(dir_path: String) -> Array[String]:
	var found: Array[String] = []
	var abs_dir: String = (
		ProjectSettings.globalize_path(dir_path)
		if dir_path.begins_with("res://") or dir_path.begins_with("user://")
		else dir_path
	)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return found
	_scan_dir_recursive(dir_path, abs_dir, found)
	found.sort()
	return found


func _scan_dir_recursive(logical_dir: String, abs_dir: String, out: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(abs_dir)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while not entry.is_empty():
		if not entry.begins_with("."):
			var next_logical: String = logical_dir.path_join(entry)
			var next_abs: String = abs_dir.path_join(entry)
			if dir.current_is_dir():
				_scan_dir_recursive(next_logical, next_abs, out)
			elif entry.to_lower().ends_with(".glb"):
				out.append(next_logical)
		entry = dir.get_next()
	dir.list_dir_end()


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
