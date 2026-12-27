# res://tests/v10/test_keepsake_3d_workbench.gd
# Godot 4.8 headless SceneTree QA Suite 5 for 《给明天留一份》 v10.0:
# Verifies Keepsake3DWorkbench (GLB loading, orbit controls, wax-seal ritual signal,
# clean SubViewport teardown), GestureMemoryRibbon (<=4 traces, MOUSE_FILTER_IGNORE,
# morning replay, reduced_motion), and RichDialoguePresenter (0 px^2 overlap with
# MinimalSubtitleBar across 1.0x / 1.2x / 1.35x, radio alpha <= 0.82, 0 leaks).
#
# Run check-only:
#   godot --headless --path /home/dianrobot/pkson/game --check-only --script res://tests/v10/test_keepsake_3d_workbench.gd
# Run suite:
#   godot --headless --path /home/dianrobot/pkson/game --script res://tests/v10/test_keepsake_3d_workbench.gd
extends SceneTree

const WORKBENCH_SCRIPT_PATH: String = "res://scripts/v10/keepsake_3d_workbench.gd"
const RIBBON_SCRIPT_PATH: String = "res://scripts/v10/gesture_memory_ribbon.gd"
const PRESENTER_SCRIPT_PATH: String = "res://scripts/v10/rich_dialogue_presenter.gd"
const SUBTITLE_BAR_SCRIPT_PATH: String = "res://scripts/ui/minimal_subtitle_bar.gd"
const MODELS_V10_DIR: String = "res://assets/models/v10"

const VIEWPORT_SIZE: Vector2 = Vector2(1280.0, 720.0)
const FONT_SCALES: Array[float] = [1.0, 1.2, 1.35]
const MIN_THOUGHT_SUBTITLE_GAP_PX: float = 18.0
const MAX_RADIO_WHISPER_ALPHA: float = 0.82
const MAX_RIBBON_TRACES: int = 4

var _passed: int = 0
var _failed: int = 0
var _pending_count: int = 0
var _failures: Array[String] = []
var _pending_items: Array[String] = []
var _case_results: Array[Dictionary] = []
var _discovered_glbs: Array[String] = []
var _wax_seal_signal_count: int = 0


func _initialize() -> void:
	call_deferred("_run_all_tests")


func _run_all_tests() -> void:
	await process_frame
	_discovered_glbs = _discover_v10_glbs()

	var test_names: Array[String] = [
		"test_v10_artifact_discovery_and_subviewport_baseline",
		"test_keepsake_3d_workbench_glb_and_subviewport",
		"test_keepsake_3d_workbench_orbit_and_wax_seal",
		"test_gesture_memory_ribbon_traces_and_replay",
		"test_rich_dialogue_presenter_zero_overlap_and_scales",
		"test_zero_objectdb_leaks_and_cleanup",
	]

	for test_name: String in test_names:
		var before_pass: int = _passed
		var before_fail: int = _failed
		var before_pending: int = _pending_count
		var finished: Variant = await call(test_name)
		if finished != true:
			_record_fail("%s: did not return true (runtime error or abort)" % test_name)
		var case_passed: int = _passed - before_pass
		var case_failed: int = _failed - before_fail
		var case_pending: int = _pending_count - before_pending
		var case_status: String = "PASS"
		if case_failed > 0:
			case_status = "FAIL"
		elif case_pending > 0 and case_passed == 0:
			case_status = "PENDING"
		elif case_pending > 0:
			case_status = "PARTIAL_PENDING"
		elif case_passed == 0:
			case_status = "FAIL"
			_record_fail("%s: executed 0 assertions and 0 pending checks" % test_name)
		_case_results.append({
			"name": test_name,
			"passed": case_passed,
			"failed": case_failed,
			"pending": case_pending,
			"status": case_status,
		})

	await process_frame
	await process_frame

	var verdict: String = "FAIL"
	if _failed == 0 and _passed > 0:
		verdict = "PASS_WITH_PENDING" if _pending_count > 0 else "PASS"

	var summary: Dictionary = {
		"suite": "test_keepsake_3d_workbench",
		"verdict": verdict,
		"assertions_passed": _passed,
		"assertions_failed": _failed,
		"pending_checks": _pending_count,
		"discovered_artifacts": {
			"keepsake_3d_workbench_script": ResourceLoader.exists(WORKBENCH_SCRIPT_PATH),
			"gesture_memory_ribbon_script": ResourceLoader.exists(RIBBON_SCRIPT_PATH),
			"rich_dialogue_presenter_script": ResourceLoader.exists(PRESENTER_SCRIPT_PATH),
			"minimal_subtitle_bar_script": ResourceLoader.exists(SUBTITLE_BAR_SCRIPT_PATH),
			"glb_models_found": _discovered_glbs.size(),
			"glb_model_ids": _discovered_glbs,
		},
		"cases": _case_results,
		"pending_items": _pending_items,
		"failures": _failures,
	}
	print(JSON.stringify(summary, "  "))
	print("Results: %d passed, %d failed, %d pending" % [_passed, _failed, _pending_count])
	quit(1 if (_failed > 0 or _passed == 0) else 0)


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


func _record_pending(message: String) -> void:
	_pending_count += 1
	_pending_items.append(message)


func _discover_v10_glbs() -> Array[String]:
	var found: Array[String] = []
	var abs_dir: String = ProjectSettings.globalize_path(MODELS_V10_DIR)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return found
	var dir: DirAccess = DirAccess.open(MODELS_V10_DIR)
	if dir == null:
		return found
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while not entry.is_empty():
		if not dir.current_is_dir() and entry.ends_with(".glb"):
			found.append(entry.get_basename())
		entry = dir.get_next()
	dir.list_dir_end()
	found.sort()
	return found


func _create_host_control(host_name: String) -> Control:
	var host: Control = Control.new()
	host.name = host_name
	host.position = Vector2.ZERO
	host.size = VIEWPORT_SIZE
	host.custom_minimum_size = VIEWPORT_SIZE
	root.add_child(host)
	return host


func _teardown_node(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node.has_method(&"prepare_shutdown"):
		node.call(&"prepare_shutdown")
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.queue_free()


func _instantiate_script_control(script_path: String) -> Control:
	if not ResourceLoader.exists(script_path):
		return null
	var loaded: Resource = load(script_path)
	if loaded == null or not (loaded is GDScript):
		_record_fail("Failed to load GDScript at %s" % script_path)
		return null
	var gd_script: GDScript = loaded as GDScript
	var instance: Variant = gd_script.new()
	if not (instance is Control):
		if instance is Node:
			(instance as Node).free()
		_record_fail("Script %s did not instantiate a Control" % script_path)
		return null
	return instance as Control


func _find_first_node_of_class(node: Node, target_class: String) -> Node:
	if node == null:
		return null
	if node.is_class(target_class):
		return node
	for child: Node in node.get_children():
		var found: Node = _find_first_node_of_class(child, target_class)
		if found != null:
			return found
	return null


func _collect_nodes_of_class(node: Node, target_class: String, out: Array[Node]) -> void:
	if node == null:
		return
	if node.is_class(target_class):
		out.append(node)
	for child: Node in node.get_children():
		_collect_nodes_of_class(child, target_class, out)


func _collect_visible_leaf_controls(node: Node, root_control: Control, out: Array[Control]) -> void:
	if node == null:
		return
	if node is Control:
		var ctrl: Control = node as Control
		if not ctrl.visible or ctrl.modulate.a <= 0.01:
			return
		var is_visual: bool = (
			ctrl is PanelContainer
			or ctrl is Panel
			or ctrl is Label
			or ctrl is RichTextLabel
			or ctrl is Button
			or ctrl is TextureRect
		)
		if ctrl != root_control and is_visual:
			var rect: Rect2 = ctrl.get_global_rect()
			if rect.size.x > 1.0 and rect.size.y > 1.0:
				out.append(ctrl)
	for child: Node in node.get_children():
		_collect_visible_leaf_controls(child, root_control, out)


func _effective_canvas_alpha(node: Control, stop_at: Node) -> float:
	var alpha: float = 1.0
	var cur: Node = node
	while cur != null and cur != stop_at:
		if cur is CanvasItem:
			alpha *= (cur as CanvasItem).modulate.a
		cur = cur.get_parent()
	if stop_at is CanvasItem:
		alpha *= (stop_at as CanvasItem).modulate.a
	return alpha


func _rect_overlap_area(a: Rect2, b: Rect2) -> float:
	if a.size.x <= 0.0 or a.size.y <= 0.0 or b.size.x <= 0.0 or b.size.y <= 0.0:
		return 0.0
	var inter: Rect2 = a.intersection(b)
	if inter.size.x <= 0.0 or inter.size.y <= 0.0:
		return 0.0
	return inter.size.x * inter.size.y


func _try_call_first(target: Object, method_names: Array[StringName], args: Array[Variant]) -> Dictionary:
	for m: StringName in method_names:
		if target.has_method(m):
			var result: Variant = target.callv(m, args)
			return {"called": true, "method": String(m), "result": result}
	return {"called": false, "method": "", "result": null}


func _on_wax_seal_stamped_probe(_arg0: Variant = null, _arg1: Variant = null) -> void:
	_wax_seal_signal_count += 1


func _on_wax_seal_stamped_zero() -> void:
	_wax_seal_signal_count += 1


func _connect_wax_seal_signal(workbench: Control) -> bool:
	if not workbench.has_signal(&"wax_seal_stamped"):
		return false
	var sig_list: Array[Dictionary] = workbench.get_signal_list()
	var arg_count: int = 0
	for sig_info: Dictionary in sig_list:
		if String(sig_info.get("name", "")) == "wax_seal_stamped":
			var sig_args: Variant = sig_info.get("args", [])
			if sig_args is Array:
				arg_count = (sig_args as Array).size()
			break
	if arg_count == 0:
		workbench.connect(&"wax_seal_stamped", _on_wax_seal_stamped_zero)
	else:
		workbench.connect(&"wax_seal_stamped", _on_wax_seal_stamped_probe)
	return true


func test_v10_artifact_discovery_and_subviewport_baseline() -> bool:
	# 1. Verify MinimalSubtitleBar (existing core dependency for RichDialoguePresenter overlap tests)
	_assert_true(
		ResourceLoader.exists(SUBTITLE_BAR_SCRIPT_PATH),
		"MinimalSubtitleBar script exists at %s" % SUBTITLE_BAR_SCRIPT_PATH
	)
	var host: Control = _create_host_control("BaselineHost")
	var sub_bar: Control = _instantiate_script_control(SUBTITLE_BAR_SCRIPT_PATH)
	_assert_true(sub_bar != null, "MinimalSubtitleBar instantiates cleanly")
	if sub_bar != null:
		host.add_child(sub_bar)
		for scale_val: float in FONT_SCALES:
			sub_bar.call(&"set_font_scale", scale_val)
			sub_bar.call(&"show_line", "窗外雨小了一点，先把汤喝了吧。", "陈阿婆", true)
			await process_frame
			await process_frame
			var scrim_rect: Rect2 = sub_bar.call(&"get_scrim_rect") as Rect2
			_assert_true(
				scrim_rect.size.x > 40.0 and scrim_rect.size.y > 16.0,
				"MinimalSubtitleBar scrim has positive bounds at %.2fx" % scale_val
			)
		sub_bar.call(&"clear", true)
		_teardown_node(sub_bar)

	# 2. Verify Godot 4.8 headless 3D SubViewport baseline + clean teardown
	var svc: SubViewportContainer = SubViewportContainer.new()
	svc.name = "BaselineSubViewportContainer"
	svc.size = Vector2(512.0, 512.0)
	svc.stretch = true
	var sv: SubViewport = SubViewport.new()
	sv.name = "BaselineSubViewport"
	sv.size = Vector2i(512, 512)
	sv.transparent_bg = true
	sv.msaa_3d = Viewport.MSAA_2X
	var cam: Camera3D = Camera3D.new()
	cam.position = Vector3(0.0, 0.3, 1.0)
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.light_color = Color(1.0, 0.87, 0.72)
	var mesh_node: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.2, 0.2, 0.2)
	mesh_node.mesh = box
	sv.add_child(cam)
	sv.add_child(light)
	sv.add_child(mesh_node)
	svc.add_child(sv)
	host.add_child(svc)
	await process_frame
	await process_frame

	_assert_true(sv.is_inside_tree(), "Baseline SubViewport enters SceneTree cleanly")
	_assert_eq(sv.msaa_3d, Viewport.MSAA_2X, "Baseline SubViewport supports MSAA_2X")
	_assert_true(mesh_node.get_aabb().size.length() > 0.0, "Baseline 3D mesh has valid AABB")

	_teardown_node(host)
	await process_frame
	await process_frame
	await process_frame
	_assert_true(not is_instance_valid(sv), "Baseline SubViewport freed cleanly after teardown")
	_assert_true(not is_instance_valid(host), "Baseline host freed cleanly after teardown")
	return true


func test_keepsake_3d_workbench_glb_and_subviewport() -> bool:
	if not ResourceLoader.exists(WORKBENCH_SCRIPT_PATH):
		_record_pending("Keepsake3DWorkbench script not yet landed at %s" % WORKBENCH_SCRIPT_PATH)
		return true

	var host: Control = _create_host_control("WorkbenchHost")
	var wb: Control = _instantiate_script_control(WORKBENCH_SCRIPT_PATH)
	_assert_true(wb != null, "Keepsake3DWorkbench instantiates cleanly")
	if wb == null:
		_teardown_node(host)
		return true

	wb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(wb)
	await process_frame
	await process_frame

	# Check embedded SubViewportContainer + SubViewport + 3D lighting/camera
	var svc: Node = _find_first_node_of_class(wb, "SubViewportContainer")
	var sv: Node = _find_first_node_of_class(wb, "SubViewport")
	_assert_true(svc != null, "Keepsake3DWorkbench embeds a SubViewportContainer")
	_assert_true(sv != null, "Keepsake3DWorkbench embeds a SubViewport")

	if sv != null:
		var cam: Node = _find_first_node_of_class(sv, "Camera3D")
		var light_dir: Node = _find_first_node_of_class(sv, "DirectionalLight3D")
		var light_omni: Node = _find_first_node_of_class(sv, "OmniLight3D")
		var light_spot: Node = _find_first_node_of_class(sv, "SpotLight3D")
		var env_node: Node = _find_first_node_of_class(sv, "WorldEnvironment")
		_assert_true(cam != null, "Keepsake3DWorkbench SubViewport contains Camera3D")
		_assert_true(
			light_dir != null or light_omni != null or light_spot != null,
			"Keepsake3DWorkbench SubViewport contains at least one 3D light"
		)
		_assert_true(env_node != null, "Keepsake3DWorkbench SubViewport contains WorldEnvironment")

	# Graceful fallback on nonexistent model id
	var load_methods: Array[StringName] = [
		&"load_model",
		&"load_keepsake",
		&"set_model",
		&"inspect_keepsake",
		&"show_keepsake",
		&"select_keepsake",
	]
	var fallback_res: Dictionary = _try_call_first(wb, load_methods, ["__nonexistent_qa_probe__"])
	_assert_true(
		bool(fallback_res.get("called", false)),
		"Keepsake3DWorkbench exposes a model/keepsake loading method"
	)
	await process_frame
	if sv != null:
		var fallback_meshes: Array[Node] = []
		_collect_nodes_of_class(sv, "MeshInstance3D", fallback_meshes)
		_assert_true(
			fallback_meshes.size() > 0,
			"Keepsake3DWorkbench provides warm primitive fallback mesh when GLB is missing"
		)

	# Auto-discovered landed GLBs under res://assets/models/v10/
	if _discovered_glbs.is_empty():
		_record_pending("No .glb models landed yet under %s (fallback verified)" % MODELS_V10_DIR)
	else:
		var tested_glbs: int = 0
		for model_id: String in _discovered_glbs:
			var call_res: Dictionary = _try_call_first(wb, load_methods, [model_id])
			if bool(call_res.get("called", false)):
				await process_frame
				var meshes: Array[Node] = []
				if sv != null:
					_collect_nodes_of_class(sv, "MeshInstance3D", meshes)
				if meshes.is_empty():
					var full_glb_path: String = "%s/%s.glb" % [MODELS_V10_DIR, model_id]
					_try_call_first(wb, load_methods, [full_glb_path])
					await process_frame
					if sv != null:
						_collect_nodes_of_class(sv, "MeshInstance3D", meshes)
				_assert_true(
					meshes.size() > 0,
					"Keepsake3DWorkbench loads landed GLB '%s' with >= 1 MeshInstance3D" % model_id
				)
				tested_glbs += 1
		_assert_true(tested_glbs == _discovered_glbs.size(), "All discovered v10 GLBs tested in workbench")

	# Clean SubViewport teardown
	_teardown_node(wb)
	_teardown_node(host)
	await process_frame
	await process_frame
	await process_frame
	_assert_true(not is_instance_valid(wb), "Keepsake3DWorkbench freed cleanly")
	if sv != null:
		_assert_true(not is_instance_valid(sv), "Keepsake3DWorkbench SubViewport freed cleanly")
	return true


func test_keepsake_3d_workbench_orbit_and_wax_seal() -> bool:
	if not ResourceLoader.exists(WORKBENCH_SCRIPT_PATH):
		_record_pending("Keepsake3DWorkbench orbit & wax-seal checks pending %s" % WORKBENCH_SCRIPT_PATH)
		return true

	var host: Control = _create_host_control("WorkbenchOrbitHost")
	var wb: Control = _instantiate_script_control(WORKBENCH_SCRIPT_PATH)
	if wb == null:
		_teardown_node(host)
		return true

	wb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(wb)
	await process_frame
	await process_frame

	# 1. Orbit controls: capture initial 3D orientation or yaw/pitch state
	var sv: Node = _find_first_node_of_class(wb, "SubViewport")
	var initial_sig: Vector3 = _sample_3d_orientation_signature(wb, sv)

	var orbit_methods: Array[StringName] = [
		&"orbit_by",
		&"rotate_orbit",
		&"apply_orbit_delta",
		&"nudge_orbit",
	]
	var orbit_called: bool = false
	for m: StringName in orbit_methods:
		if wb.has_method(m):
			wb.call(m, 0.45, 0.15)
			orbit_called = true
			break
	if not orbit_called and wb.has_method(&"set_orbit_angles"):
		wb.call(&"set_orbit_angles", 0.65, 0.20)
		orbit_called = true

	# Also test pointer drag input on SubViewportContainer / workbench
	var input_target: Control = wb
	var svc_node: Node = _find_first_node_of_class(wb, "SubViewportContainer")
	if svc_node is Control:
		input_target = svc_node as Control
	if not orbit_called:
		var press_ev: InputEventMouseButton = InputEventMouseButton.new()
		press_ev.button_index = MOUSE_BUTTON_LEFT
		press_ev.pressed = true
		press_ev.position = input_target.size * 0.5
		input_target.call(&"_gui_input", press_ev)

		var drag_ev: InputEventMouseMotion = InputEventMouseMotion.new()
		drag_ev.button_mask = MOUSE_BUTTON_MASK_LEFT
		drag_ev.relative = Vector2(90.0, -24.0)
		drag_ev.position = input_target.size * 0.5 + Vector2(90.0, -24.0)
		input_target.call(&"_gui_input", drag_ev)

		var release_ev: InputEventMouseButton = InputEventMouseButton.new()
		release_ev.button_index = MOUSE_BUTTON_LEFT
		release_ev.pressed = false
		release_ev.position = drag_ev.position
		input_target.call(&"_gui_input", release_ev)

	await process_frame
	await process_frame
	var after_orbit_sig: Vector3 = _sample_3d_orientation_signature(wb, sv)
	_assert_true(
		not is_nan(after_orbit_sig.x) and not is_nan(after_orbit_sig.y) and not is_nan(after_orbit_sig.z),
		"Keepsake3DWorkbench orbit produces finite coordinates"
	)
	_assert_true(
		not initial_sig.is_equal_approx(after_orbit_sig),
		"Keepsake3DWorkbench orbit controls update 3D orientation (before=%s after=%s)" % [str(initial_sig), str(after_orbit_sig)]
	)

	# 2. Reduced-motion turntable freeze check
	if wb.has_method(&"set_reduced_motion"):
		wb.call(&"set_reduced_motion", true)
	elif wb.has_method(&"apply_settings"):
		wb.call(&"apply_settings", {"reduced_motion": true})
	await process_frame
	var frozen_before: Vector3 = _sample_3d_orientation_signature(wb, sv)
	await process_frame
	await process_frame
	await process_frame
	var frozen_after: Vector3 = _sample_3d_orientation_signature(wb, sv)
	_assert_true(
		frozen_before.is_equal_approx(frozen_after),
		"Keepsake3DWorkbench freezes idle turntable under reduced_motion"
	)

	# 3. Act IV Wax-Seal Ritual signal
	_wax_seal_signal_count = 0
	var has_wax_sig: bool = _connect_wax_seal_signal(wb)
	_assert_true(has_wax_sig, "Keepsake3DWorkbench declares wax_seal_stamped signal")
	if has_wax_sig:
		if wb.has_method(&"enter_wax_seal_ritual"):
			wb.call(&"enter_wax_seal_ritual", "给明天留一份暖光")
			await process_frame
			if wb.has_method(&"is_wax_seal_mode"):
				_assert_true(
					bool(wb.call(&"is_wax_seal_mode")),
					"Keepsake3DWorkbench enters Act IV wax-seal ritual mode"
				)
			if wb.has_method(&"trigger_wax_seal_tap"):
				wb.call(&"trigger_wax_seal_tap")
			else:
				_try_call_first(wb, [&"stamp_wax_seal", &"trigger_wax_seal", &"complete_wax_seal"], [])
		else:
			var seal_methods: Array[StringName] = [
				&"stamp_wax_seal",
				&"trigger_wax_seal",
				&"complete_wax_seal",
				&"perform_wax_seal_stamp",
				&"finish_wax_seal_ritual",
			]
			var seal_res: Dictionary = _try_call_first(wb, seal_methods, [])
			if not bool(seal_res.get("called", false)):
				var buttons: Array[Node] = []
				_collect_nodes_of_class(wb, "Button", buttons)
				for btn_node: Node in buttons:
					var btn: Button = btn_node as Button
					var bname: String = (btn.name + " " + btn.text).to_lower()
					if bname.contains("wax") or bname.contains("seal") or bname.contains("火漆") or bname.contains("封"):
						btn.pressed.emit()
						break
		await process_frame
		await process_frame
		_assert_true(
			_wax_seal_signal_count >= 1,
			"Keepsake3DWorkbench emits wax_seal_stamped signal during Act IV wax-seal ritual"
		)
		if wb.has_method(&"is_wax_seal_stamped"):
			_assert_true(
				bool(wb.call(&"is_wax_seal_stamped")),
				"Keepsake3DWorkbench marks wax_seal_stamped state true after ritual"
			)

	_teardown_node(wb)
	_teardown_node(host)
	await process_frame
	await process_frame
	return true


func _sample_3d_orientation_signature(wb: Control, sv: Node) -> Vector3:
	# Check direct numeric orbit properties first if exposed
	var yaw_val: Variant = wb.get(&"orbit_yaw")
	var pitch_val: Variant = wb.get(&"orbit_pitch")
	if yaw_val is float or yaw_val is int:
		var p: float = float(pitch_val) if (pitch_val is float or pitch_val is int) else 0.0
		return Vector3(float(yaw_val), p, 0.0)
	if sv == null:
		return Vector3.ZERO
	var nodes_3d: Array[Node] = []
	_collect_nodes_of_class(sv, "Node3D", nodes_3d)
	var accum: Vector3 = Vector3.ZERO
	for n: Node in nodes_3d:
		var n3: Node3D = n as Node3D
		accum += n3.rotation + n3.position * 0.1
	return accum


func test_gesture_memory_ribbon_traces_and_replay() -> bool:
	if not ResourceLoader.exists(RIBBON_SCRIPT_PATH):
		_record_pending("GestureMemoryRibbon script not yet landed at %s" % RIBBON_SCRIPT_PATH)
		return true

	var host: Control = _create_host_control("RibbonHost")
	var ribbon: Control = _instantiate_script_control(RIBBON_SCRIPT_PATH)
	_assert_true(ribbon != null, "GestureMemoryRibbon instantiates cleanly")
	if ribbon == null:
		_teardown_node(host)
		return true

	ribbon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(ribbon)
	await process_frame

	_assert_eq(
		ribbon.mouse_filter,
		Control.MOUSE_FILTER_IGNORE,
		"GestureMemoryRibbon uses MOUSE_FILTER_IGNORE (zero input occlusion)"
	)

	# Record 5 normalized (0..1) gesture traces to verify cap <= 4
	var recorded_any: bool = false
	for i: int in range(5):
		var offset: float = float(i) * 0.08
		var pts: PackedVector2Array = PackedVector2Array([
			Vector2(0.15 + offset, 0.30),
			Vector2(0.35 + offset, 0.42),
			Vector2(0.55 + offset, 0.36),
		])
		var trace_res: Dictionary = _try_call_first(
			ribbon,
			[&"record_trace_points", &"record_trace", &"add_trace", &"add_gesture_trace", &"store_trace"],
			[pts]
		)
		if bool(trace_res.get("called", false)):
			recorded_any = true
		else:
			var begin_res: Dictionary = _try_call_first(ribbon, [&"begin_recording", &"begin_trace", &"start_trace"], [])
			if bool(begin_res.get("called", false)):
				recorded_any = true
				for pt: Vector2 in pts:
					_try_call_first(ribbon, [&"record_point_norm", &"record_point", &"add_point", &"append_point"], [pt])
				_try_call_first(ribbon, [&"finish_recording", &"end_trace", &"finish_trace", &"end_recording"], [])

	_assert_true(recorded_any, "GestureMemoryRibbon exposes normalized gesture trace recording API")

	# Verify trace count cap <= 4 when queryable
	var count_res: Dictionary = _try_call_first(ribbon, [&"get_trace_count", &"trace_count"], [])
	if bool(count_res.get("called", false)):
		var cnt: int = int(count_res.get("result", -1))
		_assert_true(
			cnt >= 1 and cnt <= MAX_RIBBON_TRACES,
			"GestureMemoryRibbon caps stored traces in [1, %d] (got=%d)" % [MAX_RIBBON_TRACES, cnt]
		)

	# Verify zero HUD occlusion when exposed
	if ribbon.has_method(&"measure_hud_occlusion_ratio"):
		var occ: float = float(ribbon.call(&"measure_hud_occlusion_ratio"))
		_assert_true(
			occ <= 0.001,
			"GestureMemoryRibbon reports 0.0 HUD occlusion ratio (got=%.4f)" % occ
		)

	# Morning replay + reduced_motion check
	var replay_res: Dictionary = _try_call_first(
		ribbon,
		[&"start_morning_replay", &"start_replay", &"play_replay", &"replay_traces", &"begin_replay"],
		[]
	)
	_assert_true(bool(replay_res.get("called", false)), "GestureMemoryRibbon exposes morning replay trigger")
	await process_frame
	await process_frame

	if ribbon.has_method(&"set_reduced_motion"):
		ribbon.call(&"set_reduced_motion", true)
	elif ribbon.has_method(&"apply_settings"):
		ribbon.call(&"apply_settings", {"reduced_motion": true})
	await process_frame
	_assert_true(ribbon.visible, "GestureMemoryRibbon remains visible under reduced_motion morning replay")
	_assert_true(
		not ribbon.is_processing(),
		"GestureMemoryRibbon stops _process under reduced_motion morning replay"
	)

	_teardown_node(ribbon)
	_teardown_node(host)
	await process_frame
	await process_frame
	_assert_true(not is_instance_valid(ribbon), "GestureMemoryRibbon freed cleanly")
	return true


func test_rich_dialogue_presenter_zero_overlap_and_scales() -> bool:
	if not ResourceLoader.exists(PRESENTER_SCRIPT_PATH):
		_record_pending("RichDialoguePresenter script not yet landed at %s" % PRESENTER_SCRIPT_PATH)
		return true

	var host: Control = _create_host_control("DialogueOverlapHost")
	var sub_bar: Control = _instantiate_script_control(SUBTITLE_BAR_SCRIPT_PATH)
	var presenter: Control = _instantiate_script_control(PRESENTER_SCRIPT_PATH)
	_assert_true(sub_bar != null, "MinimalSubtitleBar instantiates for overlap suite")
	_assert_true(presenter != null, "RichDialoguePresenter instantiates cleanly")
	if sub_bar == null or presenter == null:
		_teardown_node(sub_bar)
		_teardown_node(presenter)
		_teardown_node(host)
		return true

	sub_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	presenter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(sub_bar)
	host.add_child(presenter)
	await process_frame

	for scale_val: float in FONT_SCALES:
		# Apply elder font scale + reduced_motion to both layers
		sub_bar.call(&"set_font_scale", scale_val)
		sub_bar.call(&"set_reduced_motion", true)
		if presenter.has_method(&"set_font_scale"):
			presenter.call(&"set_font_scale", scale_val)
		elif presenter.has_method(&"apply_font_scale"):
			presenter.call(&"apply_font_scale", scale_val)
		elif presenter.has_method(&"apply_settings"):
			presenter.call(&"apply_settings", {"font_scale": scale_val, "reduced_motion": true})
		if presenter.has_method(&"set_reduced_motion"):
			presenter.call(&"set_reduced_motion", true)

		# Show active subtitle line
		sub_bar.call(&"show_line", "窗外雨小了一点，先把热汤喝了吧。", "陈阿婆", true)
		await process_frame
		var clearance_px: float = float(sub_bar.call(&"get_required_clearance_px"))
		_try_call_first(
			presenter,
			[&"set_subtitle_clearance", &"set_bottom_clearance", &"update_subtitle_clearance"],
			[clearance_px]
		)

		# Show inner-monologue whisper (<= 36 chars), speaker role badge, and ambient radio whisper (<= 22 chars)
		var thought_res: Dictionary = _try_call_first(
			presenter,
			[&"show_thought", &"show_inner_monologue", &"present_thought", &"set_thought_text"],
			["热气贴在指尖上，忽然不急着回消息了。"]
		)
		_assert_true(
			bool(thought_res.get("called", false)),
			"RichDialoguePresenter exposes inner-monologue whisper API at %.2fx" % scale_val
		)
		_try_call_first(
			presenter,
			[&"show_speaker_badge", &"set_speaker_badge", &"set_speaker_role"],
			["陈阿婆 · 隔壁"]
		)
		_try_call_first(
			presenter,
			[&"show_radio_whisper", &"set_radio_whisper", &"present_radio_caption"],
			["FM 93.4 深夜暖光台 · 雨声"]
		)

		await process_frame
		await process_frame

		var sub_rect: Rect2 = sub_bar.call(&"get_scrim_rect") as Rect2
		_assert_true(
			sub_rect.size.x > 40.0 and sub_rect.size.y > 16.0,
			"MinimalSubtitleBar visible scrim rect valid at %.2fx" % scale_val
		)

		var visible_widgets: Array[Control] = []
		_collect_visible_leaf_controls(presenter, presenter, visible_widgets)
		_assert_true(
			visible_widgets.size() > 0,
			"RichDialoguePresenter renders visible UI nodes at %.2fx" % scale_val
		)

		var max_overlap_px2: float = 0.0
		var worst_widget_name: String = ""
		var out_of_bounds_count: int = 0
		for widget: Control in visible_widgets:
			var w_rect: Rect2 = widget.get_global_rect()
			var overlap: float = _rect_overlap_area(sub_rect, w_rect)
			if overlap > max_overlap_px2:
				max_overlap_px2 = overlap
				worst_widget_name = widget.name
			if w_rect.position.x < -1.0 or w_rect.position.y < -1.0 or w_rect.end.x > VIEWPORT_SIZE.x + 1.0 or w_rect.end.y > VIEWPORT_SIZE.y + 1.0:
				out_of_bounds_count += 1
			var lower_name: String = widget.name.to_lower()
			if lower_name.contains("radio"):
				var eff_alpha: float = _effective_canvas_alpha(widget, presenter)
				_assert_true(
					eff_alpha <= MAX_RADIO_WHISPER_ALPHA + 0.02,
					"RichDialoguePresenter radio whisper effective alpha <= %.2f at %.2fx (got=%.2f on %s)" % [MAX_RADIO_WHISPER_ALPHA, scale_val, eff_alpha, widget.name]
				)

		_assert_true(
			max_overlap_px2 <= 0.01,
			"RichDialoguePresenter has 0 px^2 overlap with MinimalSubtitleBar at %.2fx (got=%.2f on %s)" % [scale_val, max_overlap_px2, worst_widget_name]
		)
		_assert_eq(
			out_of_bounds_count,
			0,
			"RichDialoguePresenter widgets stay inside 1280x720 viewport at %.2fx" % scale_val
		)

	_teardown_node(presenter)
	_teardown_node(sub_bar)
	_teardown_node(host)
	await process_frame
	await process_frame
	_assert_true(not is_instance_valid(presenter), "RichDialoguePresenter freed cleanly")
	_assert_true(not is_instance_valid(sub_bar), "MinimalSubtitleBar freed cleanly")
	return true


func test_zero_objectdb_leaks_and_cleanup() -> bool:
	await process_frame
	await process_frame
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var nodes_before: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))

	var host: Control = _create_host_control("LeakCheckHost")
	var created_nodes: Array[Node] = []
	for path: String in [WORKBENCH_SCRIPT_PATH, RIBBON_SCRIPT_PATH, PRESENTER_SCRIPT_PATH, SUBTITLE_BAR_SCRIPT_PATH]:
		if ResourceLoader.exists(path):
			var ctrl: Control = _instantiate_script_control(path)
			if ctrl != null:
				host.add_child(ctrl)
				created_nodes.append(ctrl)

	await process_frame
	await process_frame

	for ctrl_node: Node in created_nodes:
		_teardown_node(ctrl_node)
	_teardown_node(host)
	created_nodes.clear()

	await process_frame
	await process_frame
	await process_frame

	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var nodes_after: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))

	_assert_true(
		orphans_after <= orphans_before,
		"Zero new orphan nodes after full create/teardown cycle (before=%d after=%d)" % [orphans_before, orphans_after]
	)
	_assert_true(
		nodes_after <= nodes_before,
		"SceneTree node count returns to baseline after teardown (before=%d after=%d)" % [nodes_before, nodes_after]
	)
	return true
