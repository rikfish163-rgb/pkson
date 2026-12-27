# res://tests/v10/test_glb_models_3d.gd
# Godot 4.8 headless 3D GLB load, mesh/material/AABB validation & zero-leak test suite.
# Run:
#   godot --headless --path /home/dianrobot/pkson/game --script res://tests/v10/test_glb_models_3d.gd
# Optional env overrides:
#   V10_GLB_TEST_DIR      — directory path (res:// or absolute) to scan instead of res://assets/models/v10
#   V10_GLB_MIN_EXPECTED  — minimum expected GLB count (default: 35; dynamically audits all 35..53+ discovered)
#   V10_GLB_STRICT        — set to "1" to fail if fewer than expected minimum models are present
extends SceneTree

const DEFAULT_MODELS_DIR: String = "res://assets/models/v10"
const EXPECTED_GLB_COUNT: int = 35
const MIN_EXTENT_M: float = 0.005
const MAX_EXTENT_M: float = 10.0

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []
var _model_reports: Array[Dictionary] = []
var _discovered_count: int = 0
var _models_passed: int = 0
var _models_failed: int = 0


func _initialize() -> void:
	await _run_suite()
	var min_expected: int = EXPECTED_GLB_COUNT
	var env_expected: String = OS.get_environment("V10_GLB_MIN_EXPECTED").strip_edges()
	if not env_expected.is_empty() and env_expected.is_valid_int():
		min_expected = maxi(1, int(env_expected))
	var pending_count: int = maxi(0, min_expected - _discovered_count)
	var strict_mode: bool = OS.get_environment("V10_GLB_STRICT") == "1"
	if strict_mode and _discovered_count < min_expected:
		_record_fail(
			"strict mode requires >= %d GLBs, discovered %d" % [min_expected, _discovered_count]
		)

	var verdict: String = "FAIL"
	if _failed == 0 and _passed > 0:
		verdict = "PASS" if pending_count == 0 else "PASS_WITH_PENDING"

	var summary: Dictionary = {
		"suite": "test_glb_models_3d",
		"verdict": verdict,
		"expected_glbs_min": min_expected,
		"discovered_glbs": _discovered_count,
		"models_passed": _models_passed,
		"models_failed": _models_failed,
		"models_pending": pending_count,
		"assertions_passed": _passed,
		"assertions_failed": _failed,
		"models": _model_reports,
		"failures": _failures,
	}
	print(JSON.stringify(summary, "  "))
	quit(1 if (_failed > 0 or _passed == 0) else 0)


func _run_suite() -> void:
	# Wait one frame so SceneTree.root is inside the tree.
	await process_frame

	# 1. Built-in harness self-check (synthetic MeshInstance3D + material + AABB + zero-leak teardown).
	var self_ok: bool = await _test_synthetic_3d_harness()
	if not self_ok:
		_record_fail("synthetic 3D harness self-check did not complete cleanly")

	# 2. Discover and verify every .glb under the target directory.
	var target_dir: String = OS.get_environment("V10_GLB_TEST_DIR").strip_edges()
	if target_dir.is_empty():
		target_dir = DEFAULT_MODELS_DIR

	var glb_paths: Array[String] = _discover_glb_files(target_dir)
	_discovered_count = glb_paths.size()

	for glb_path: String in glb_paths:
		var ok: bool = await _verify_single_glb(glb_path)
		if ok:
			_models_passed += 1
		else:
			_models_failed += 1

	# Final flush to ensure no deferred nodes remain before shutdown.
	await process_frame
	var final_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_assert_eq(final_orphans, 0, "final orphan node count is 0")


func _test_synthetic_3d_harness() -> bool:
	var baseline_nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var baseline_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	var holder: Node3D = Node3D.new()
	holder.name = "SyntheticGLBHarness"
	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.16, 0.12, 0.16)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.72, 0.60, 1.0)
	box.surface_set_material(0, mat)
	mesh_inst.mesh = box
	holder.add_child(mesh_inst)
	root.add_child(holder)

	await process_frame

	var stats: Dictionary = _inspect_scene_3d(holder)
	_assert_true(int(stats["mesh_count"]) == 1, "synthetic harness has 1 MeshInstance3D")
	_assert_true(int(stats["material_count"]) == 1, "synthetic harness has 1 material")
	var aabb_var: Variant = stats["aabb"]
	var aabb: AABB = aabb_var if aabb_var is AABB else AABB()
	_assert_true(bool(stats["has_aabb"]) and _is_aabb_finite(aabb), "synthetic harness AABB finite")
	var max_ext: float = _aabb_max_extent(aabb)
	_assert_true(
		max_ext >= MIN_EXTENT_M and max_ext <= MAX_EXTENT_M,
		"synthetic harness AABB bounded (%.4fm)" % max_ext
	)

	root.remove_child(holder)
	holder.free()
	await process_frame

	var after_nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var after_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_assert_eq(after_nodes, baseline_nodes, "synthetic harness releases all SceneTree nodes")
	_assert_eq(after_orphans, baseline_orphans, "synthetic harness leaves 0 orphan nodes")
	return true


func _verify_single_glb(glb_path: String) -> bool:
	var before_fail: int = _failed
	var baseline_nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var baseline_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	var abs_path: String = (
		ProjectSettings.globalize_path(glb_path)
		if glb_path.begins_with("res://") or glb_path.begins_with("user://")
		else glb_path
	)
	var label: String = glb_path.get_file()

	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var err: Error = doc.append_from_file(abs_path, state)
	_assert_eq(err, OK, "%s: GLTFDocument.append_from_file returns OK" % label)

	var scene_root: Node = null
	if err == OK:
		scene_root = doc.generate_scene(state)
	_assert_true(scene_root != null, "%s: GLTFDocument.generate_scene returns non-null Node" % label)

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
		var aabb_var: Variant = stats["aabb"]
		var aabb: AABB = aabb_var if aabb_var is AABB else AABB()

		_assert_true(mesh_count >= 1, "%s: has >= 1 MeshInstance3D (got %d)" % [label, mesh_count])
		_assert_true(surface_count >= 1, "%s: has >= 1 mesh surface (got %d)" % [label, surface_count])
		_assert_true(
			material_count >= 1,
			"%s: has >= 1 valid material (got %d)" % [label, material_count]
		)
		_assert_true(
			has_aabb and _is_aabb_finite(aabb),
			"%s: world-space AABB is finite" % label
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

		# Clean teardown to guarantee 0 ObjectDB / orphan node leaks.
		root.remove_child(scene_root)
		scene_root.free()
		scene_root = null

	# Release GLTFDocument / GLTFState RefCounted instances before leak snapshot.
	state = null
	doc = null
	await process_frame

	var after_nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var after_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_assert_eq(after_nodes, baseline_nodes, "%s: 0 leaked SceneTree nodes after free" % label)
	_assert_eq(after_orphans, baseline_orphans, "%s: 0 orphan nodes after free" % label)

	var ok: bool = (_failed == before_fail)
	_model_reports.append({
		"file": label,
		"path": glb_path,
		"status": "PASS" if ok else "FAIL",
		"mesh_count": mesh_count,
		"surface_count": surface_count,
		"material_count": material_count,
		"aabb_size": aabb_size_arr,
		"max_extent_m": snappedf(max_ext, 0.0001),
		"node_delta": after_nodes - baseline_nodes,
		"orphan_delta": after_orphans - baseline_orphans,
	})
	return ok


func _inspect_scene_3d(node_root: Node) -> Dictionary:
	var mesh_count: int = 0
	var surface_count: int = 0
	var material_count: int = 0
	var has_aabb: bool = false
	var combined_aabb: AABB = AABB()

	var stack: Array[Node] = [node_root]
	while not stack.is_empty():
		var current_var: Variant = stack.pop_back()
		if not (current_var is Node):
			continue
		var current: Node = current_var
		if current is MeshInstance3D:
			var mi: MeshInstance3D = current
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
