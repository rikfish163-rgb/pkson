# res://tests/v10/test_free_roam_and_guidance.gd
# Godot 4.8 headless SceneTree QA Suite 3 for 《给明天留一份》 v10.0.
# Verifies:
#   1. Landed v10 explore JSONs (safe zones, 3-tier hotspot progression, length limits)
#   2. V10ContentRegistry (modular v10 JSON loader, family_boundary_locked filter, clear())
#   3. FreeRoamDirector (state machine, 3-tier progression 0->1->2->3, advance doorway, idle _process(false))
#   4. DiegeticGuidanceOverlay (MOUSE_FILTER_IGNORE, safe zones, <= 16% HUD area, reduced_motion)
#   5. FreeRoamCornerTray (<= 4% tray / <= 16% HUD budget, 1.0x/1.2x/1.35x font scales, auto-hide)
#   6. AmbientMicroEvents (idle _process(false) gating, reduced_motion / family_boundary_locked awareness)
#   7. Zero ObjectDB / orphan node leaks at teardown.
#
# Run:
#   godot --headless --path /home/dianrobot/pkson/game --script res://tests/v10/test_free_roam_and_guidance.gd
extends SceneTree

const VIEWPORT_SIZE: Vector2 = Vector2(1280.0, 720.0)
const VIEWPORT_AREA: float = 1280.0 * 720.0
const MAX_HUD_RATIO: float = 0.16
const MAX_TRAY_RATIO: float = 0.04
const SUBTITLE_SAFE_Y_NORM: float = 0.78
const SUBTITLE_ZONE_START_Y_NORM: float = 0.84
const ANCHOR_X_MIN: float = 0.08
const ANCHOR_X_MAX: float = 0.92
const ANCHOR_Y_MIN: float = 0.16
const TOP_RIGHT_BLOCK_X: float = 0.90
const TOP_RIGHT_BLOCK_Y: float = 0.12

const EXPLORE_DIR: String = "res://data/v10/explore"
const PATH_REGISTRY: String = "res://scripts/v10/v10_content_registry.gd"
const PATH_DIRECTOR: String = "res://scripts/v10/free_roam_director.gd"
const PATH_GUIDANCE: String = "res://scripts/v10/diegetic_guidance_overlay.gd"
const PATH_CORNER_TRAY: String = "res://scripts/v10/free_roam_corner_tray.gd"
const PATH_AMBIENT_EVENTS: String = "res://scripts/v10/ambient_micro_events.gd"

const TIER_KEYS: Array[String] = [
	"tier_1_first_look",
	"tier_2_linger_memory",
	"tier_3_warm_afterglow",
]

var _passed: int = 0
var _failed: int = 0
var _pending: int = 0
var _failures: Array[String] = []
var _pending_items: Array[String] = []
var _case_results: Array[Dictionary] = []

var _signal_hits: Dictionary = {}
var _baseline_orphan_nodes: int = 0
var _baseline_root_children: int = 0


func _initialize() -> void:
	await _run_all()
	var verdict: String = "FAIL" if (_failed > 0 or (_passed == 0 and _pending == 0)) else "PASS"
	var summary: Dictionary = {
		"suite": "test_free_roam_and_guidance",
		"verdict": verdict,
		"assertions_passed": _passed,
		"assertions_failed": _failed,
		"modules_pending": _pending,
		"pending_items": _pending_items,
		"cases": _case_results,
		"failures": _failures,
	}
	print(JSON.stringify(summary, "  "))
	quit(1 if verdict != "PASS" else 0)


func _run_all() -> void:
	await process_frame
	_baseline_orphan_nodes = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_baseline_root_children = root.get_child_count()

	var test_names: Array[String] = [
		"test_explore_json_safe_zones_and_tiers",
		"test_v10_content_registry",
		"test_free_roam_director",
		"test_diegetic_guidance_overlay",
		"test_free_roam_corner_tray",
		"test_ambient_micro_events",
		"test_zero_objectdb_and_orphan_leaks",
	]

	for test_name: String in test_names:
		var before_pass: int = _passed
		var before_fail: int = _failed
		var before_pending: int = _pending
		var finished: Variant = await call(test_name)
		if finished != true:
			_record_fail("%s: did not return true (runtime error or abort)" % test_name)
		var case_passed: int = _passed - before_pass
		var case_failed: int = _failed - before_fail
		var case_pending: int = _pending - before_pending
		var case_status: String = "PASS"
		if case_failed > 0:
			case_status = "FAIL"
		elif case_passed == 0 and case_pending > 0:
			case_status = "PENDING"
		elif case_passed == 0:
			case_status = "FAIL"
		_case_results.append({
			"name": test_name,
			"passed": case_passed,
			"failed": case_failed,
			"pending": case_pending,
			"status": case_status,
		})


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


func _record_pending(module_name: String, path: String) -> void:
	_pending += 1
	_pending_items.append("%s (%s)" % [module_name, path])


func _discover_explore_files() -> Array[String]:
	var files: Array[String] = []
	var dir: DirAccess = DirAccess.open(EXPLORE_DIR)
	if dir == null:
		return files
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		if not dir.current_is_dir() and entry.ends_with("_free_roam.json"):
			files.append(EXPLORE_DIR + "/" + entry)
		entry = dir.get_next()
	dir.list_dir_end()
	files.sort()
	return files


func _load_json_dict(res_path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(res_path, FileAccess.READ)
	if file == null:
		return {}
	var raw_text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw_text)
	if parsed is Dictionary:
		return parsed
	return {}


func _make_synthetic_scene_dict() -> Dictionary:
	return {
		"schema": "pkson.v10.free_roam_scene.v1",
		"scene_id": "scene_02_apt_night_desk",
		"display_title": "深夜书桌",
		"ambient_mood": "rainy_desk",
		"entry_whisper": "灯还亮着。",
		"guidance_breadcrumb": "桌上的东西都能看看。",
		"advance_doorway": {
			"label": "去楼道看看",
			"min_inspected": 2,
			"ready_whisper": "可以接着往下走了。",
		},
		"hotspots": [
			{
				"hotspot_id": "hs_lamp",
				"canonical_prop_id": "prop_desk_lamp",
				"label": "暖光台灯",
				"hover_whisper": "灯罩有点暖",
				"anchor_norm": [0.28, 0.42],
				"gesture": "TAP_TOUCH",
				"sfx_id": "sfx_lamp_click",
				"opens_drawer": null,
				"boundary_safe": true,
				"tiers": {
					"tier_1_first_look": {
						"subtitle": "两千七百K的暖黄灯还开着。",
						"inner_thought": "这一小圈光刚好够照亮桌面。",
						"state_change": "灯晕微亮",
					},
					"tier_2_linger_memory": {
						"subtitle": "灯罩边有一道旧划痕。",
						"inner_thought": "用了好几年，拨片开关还是顺手。",
						"state_change": "微尘浮起",
					},
					"tier_3_warm_afterglow": {
						"subtitle": "屋里静下来，灯光很稳。",
						"inner_thought": "今晚不用急着关灯。",
						"state_change": "暖光定格",
					},
				},
			},
			{
				"hotspot_id": "hs_phone",
				"canonical_prop_id": "prop_smartphone",
				"label": "手机",
				"hover_whisper": "屏幕暗着",
				"anchor_norm": [0.52, 0.56],
				"gesture": "TAP_TOUCH",
				"sfx_id": "sfx_phone_tap",
				"opens_drawer": "phone",
				"boundary_safe": true,
				"tiers": {
					"tier_1_first_look": {
						"subtitle": "手机扣在桌边，没响。",
						"inner_thought": "先喘口气再看消息吧。",
						"state_change": "屏幕轻亮",
					},
					"tier_2_linger_memory": {
						"subtitle": "有一条未读语音。",
						"inner_thought": "不急着回也没关系。",
						"state_change": "微弱提示点",
					},
					"tier_3_warm_afterglow": {
						"subtitle": "把手机放回原处。",
						"inner_thought": "此刻只留给自己。",
						"state_change": "息屏静置",
					},
				},
			},
			{
				"hotspot_id": "hs_tangerine",
				"canonical_prop_id": "prop_tangerine",
				"label": "砂糖橘",
				"hover_whisper": "橘皮微凉",
				"anchor_norm": [0.72, 0.62],
				"gesture": "PEEL",
				"sfx_id": "sfx_peel",
				"opens_drawer": null,
				"boundary_safe": true,
				"tiers": {
					"tier_1_first_look": {
						"subtitle": "桌角滚着两颗小橘子。",
						"inner_thought": "剥开会有一股清甜味。",
						"state_change": "橘皮裂开",
					},
					"tier_2_linger_memory": {
						"subtitle": "指尖沾了一点柑橘香。",
						"inner_thought": "慢一点剥，不赶时间。",
						"state_change": "果瓣舒展",
					},
					"tier_3_warm_afterglow": {
						"subtitle": "橘皮整齐叠在杯垫旁。",
						"inner_thought": "小小的甜味留在了桌上。",
						"state_change": "静置余香",
					},
				},
			},
		],
	}


func _get_sample_scene_dict() -> Dictionary:
	var files: Array[String] = _discover_explore_files()
	if not files.is_empty():
		var loaded: Dictionary = _load_json_dict(files[0])
		if not loaded.is_empty():
			return loaded
	return _make_synthetic_scene_dict()


func _load_script_if_present(res_path: String, module_name: String) -> Script:
	if not ResourceLoader.exists(res_path):
		_record_pending(module_name, res_path)
		return null
	var res: Resource = load(res_path)
	if res == null or not (res is Script):
		_record_fail("%s exists at %s but failed to load as Script" % [module_name, res_path])
		return null
	var script_res: Script = res
	return script_res


func _cleanup_node(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node.has_method("prepare_shutdown"):
		node.call("prepare_shutdown")
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func _measure_visible_hud_area(root_ctrl: Control) -> float:
	var total_area: float = 0.0
	var stack: Array[Node] = []
	for child: Node in root_ctrl.get_children():
		stack.append(child)
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		if current is Control:
			var ctrl: Control = current
			if not ctrl.visible or ctrl.modulate.a <= 0.01:
				continue
			var has_visible_child_ctrl: bool = false
			for sub: Node in ctrl.get_children():
				if sub is Control:
					var sub_ctrl: Control = sub
					if sub_ctrl.visible:
						has_visible_child_ctrl = true
						stack.append(sub_ctrl)
			# Count leaf visible controls or styled panels/buttons/labels to avoid double-counting full-screen containers.
			var rect: Rect2 = ctrl.get_global_rect()
			var is_fullscreen_wrapper: bool = (rect.size.x >= VIEWPORT_SIZE.x * 0.95 and rect.size.y >= VIEWPORT_SIZE.y * 0.95)
			if not is_fullscreen_wrapper and (not has_visible_child_ctrl or ctrl is Panel or ctrl is PanelContainer or ctrl is Button):
				var clipped: Rect2 = rect.intersection(Rect2(Vector2.ZERO, VIEWPORT_SIZE))
				total_area += maxf(0.0, clipped.size.x) * maxf(0.0, clipped.size.y)
		else:
			for sub: Node in current.get_children():
				stack.append(sub)
	return total_area


func _collect_visible_leaf_rects(root_ctrl: Control) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var stack: Array[Node] = []
	for child: Node in root_ctrl.get_children():
		stack.append(child)
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		if current is Control:
			var ctrl: Control = current
			if not ctrl.visible or ctrl.modulate.a <= 0.01:
				continue
			var has_child_ctrl: bool = false
			for sub: Node in ctrl.get_children():
				if sub is Control:
					has_child_ctrl = true
					stack.append(sub)
			var rect: Rect2 = ctrl.get_global_rect()
			var is_fullscreen_wrapper: bool = (rect.size.x >= VIEWPORT_SIZE.x * 0.95 and rect.size.y >= VIEWPORT_SIZE.y * 0.95)
			if not is_fullscreen_wrapper and not has_child_ctrl and rect.size.x > 1.0 and rect.size.y > 1.0:
				rects.append(rect)
	return rects


func _on_signal_0(sig_name: String) -> void:
	_bump_signal(sig_name)


func _on_signal_1(_a: Variant, sig_name: String) -> void:
	_bump_signal(sig_name)


func _on_signal_2(_a: Variant, _b: Variant, sig_name: String) -> void:
	_bump_signal(sig_name)


func _on_signal_3(_a: Variant, _b: Variant, _c: Variant, sig_name: String) -> void:
	_bump_signal(sig_name)


func _on_signal_4(_a: Variant, _b: Variant, _c: Variant, _d: Variant, sig_name: String) -> void:
	_bump_signal(sig_name)


func _bump_signal(sig_name: String) -> void:
	var prev: int = int(_signal_hits.get(sig_name, 0))
	_signal_hits[sig_name] = prev + 1


func _connect_signal_spy(obj: Object, sig_name: String) -> bool:
	if not obj.has_signal(sig_name):
		return false
	var sig_list: Array[Dictionary] = obj.get_signal_list()
	var arg_count: int = 0
	for sig_info: Dictionary in sig_list:
		if str(sig_info.get("name", "")) == sig_name:
			var args_var: Variant = sig_info.get("args", [])
			if args_var is Array:
				var args_arr: Array = args_var
				arg_count = args_arr.size()
			break
	var cb: Callable = Callable(self, "_on_signal_0").bind(sig_name)
	if arg_count == 1:
		cb = Callable(self, "_on_signal_1").bind(sig_name)
	elif arg_count == 2:
		cb = Callable(self, "_on_signal_2").bind(sig_name)
	elif arg_count == 3:
		cb = Callable(self, "_on_signal_3").bind(sig_name)
	elif arg_count >= 4:
		cb = Callable(self, "_on_signal_4").bind(sig_name)
	var err: Error = obj.connect(sig_name, cb)
	return err == OK


func test_explore_json_safe_zones_and_tiers() -> bool:
	var files: Array[String] = _discover_explore_files()
	if files.is_empty():
		_record_pending("ExploreJSONs", EXPLORE_DIR)
		return true

	for path: String in files:
		var data: Dictionary = _load_json_dict(path)
		_assert_true(not data.is_empty(), "%s parses as non-empty JSON object" % path)
		if data.is_empty():
			continue
		_assert_eq(str(data.get("schema", "")), "pkson.v10.free_roam_scene.v1", "%s schema matches" % path)
		var scene_id: String = str(data.get("scene_id", ""))
		_assert_true(not scene_id.is_empty(), "%s has non-empty scene_id" % path)
		_assert_true(str(data.get("display_title", "")).length() <= 12, "%s display_title <= 12 chars" % path)
		_assert_true(str(data.get("entry_whisper", "")).length() <= 22, "%s entry_whisper <= 22 chars" % path)
		_assert_true(str(data.get("guidance_breadcrumb", "")).length() <= 18, "%s guidance_breadcrumb <= 18 chars" % path)

		var doorway_var: Variant = data.get("advance_doorway", {})
		_assert_true(doorway_var is Dictionary, "%s advance_doorway is Dictionary" % path)
		if doorway_var is Dictionary:
			var doorway: Dictionary = doorway_var
			_assert_true(int(doorway.get("min_inspected", 0)) >= 1, "%s advance_doorway.min_inspected >= 1" % path)
			_assert_true(str(doorway.get("ready_whisper", "")).length() <= 22, "%s ready_whisper <= 22 chars" % path)

		var hotspots_var: Variant = data.get("hotspots", [])
		_assert_true(hotspots_var is Array, "%s hotspots is Array" % path)
		if hotspots_var is Array:
			var hotspots: Array = hotspots_var
			_assert_true(hotspots.size() >= 10 and hotspots.size() <= 12, "%s has 10..12 hotspots (got %d)" % [path, hotspots.size()])
			for item: Variant in hotspots:
				if not (item is Dictionary):
					_record_fail("%s hotspot entry is not Dictionary" % path)
					continue
				var hs: Dictionary = item
				var hs_id: String = str(hs.get("hotspot_id", "unknown"))
				_assert_true(str(hs.get("hover_whisper", "")).length() <= 14, "%s/%s hover_whisper <= 14 chars" % [scene_id, hs_id])

				var anchor_var: Variant = hs.get("anchor_norm", [])
				if anchor_var is Array:
					var anchor: Array = anchor_var
					_assert_eq(anchor.size(), 2, "%s/%s anchor_norm has 2 floats" % [scene_id, hs_id])
					if anchor.size() == 2:
						var ax: float = float(anchor[0])
						var ay: float = float(anchor[1])
						_assert_true(ax >= ANCHOR_X_MIN and ax <= ANCHOR_X_MAX, "%s/%s anchor x=%.3f in [0.08, 0.92]" % [scene_id, hs_id, ax])
						_assert_true(ay >= ANCHOR_Y_MIN and ay <= SUBTITLE_SAFE_Y_NORM, "%s/%s anchor y=%.3f in [0.16, 0.78] (clear of subtitle zone y>0.84)" % [scene_id, hs_id, ay])
						_assert_true(not (ax > TOP_RIGHT_BLOCK_X and ay < TOP_RIGHT_BLOCK_Y), "%s/%s anchor clear of top-right corner" % [scene_id, hs_id])
				else:
					_record_fail("%s/%s missing anchor_norm array" % [scene_id, hs_id])

				var tiers_var: Variant = hs.get("tiers", {})
				_assert_true(tiers_var is Dictionary, "%s/%s tiers is Dictionary" % [scene_id, hs_id])
				if tiers_var is Dictionary:
					var tiers: Dictionary = tiers_var
					for tier_key: String in TIER_KEYS:
						_assert_true(tiers.has(tier_key), "%s/%s has %s" % [scene_id, hs_id, tier_key])
						var tier_var: Variant = tiers.get(tier_key, {})
						if tier_var is Dictionary:
							var tier_dict: Dictionary = tier_var
							var sub_txt: String = str(tier_dict.get("subtitle", ""))
							var thought_txt: String = str(tier_dict.get("inner_thought", ""))
							_assert_true(not sub_txt.is_empty() and sub_txt.length() <= 22, "%s/%s/%s subtitle 1..22 chars" % [scene_id, hs_id, tier_key])
							_assert_true(thought_txt.length() <= 34, "%s/%s/%s inner_thought <= 34 chars" % [scene_id, hs_id, tier_key])
	return true


func test_v10_content_registry() -> bool:
	var script_res: Script = _load_script_if_present(PATH_REGISTRY, "V10ContentRegistry")
	if script_res == null:
		return true

	var raw_instance: Variant = script_res.call("new")
	_assert_true(raw_instance is RefCounted, "V10ContentRegistry extends RefCounted")
	if not (raw_instance is RefCounted):
		return true
	var registry: RefCounted = raw_instance

	var required_methods: Array[String] = [
		"get_free_roam_scene",
		"get_expanded_route",
		"get_wechat_threads",
		"get_radio_channels",
		"get_callbacks_for",
		"get_vignettes",
		"get_inventory_summary",
		"clear",
	]
	for method_name: String in required_methods:
		_assert_true(registry.has_method(method_name), "V10ContentRegistry has method %s()" % method_name)

	var summary_var: Variant = registry.call("get_inventory_summary")
	_assert_true(summary_var is Dictionary, "V10ContentRegistry.get_inventory_summary() returns Dictionary")

	# Verify graceful miss tolerance.
	var missing_scene: Variant = registry.call("get_free_roam_scene", "scene_99_does_not_exist")
	_assert_true(missing_scene is Dictionary and (missing_scene as Dictionary).is_empty(), "get_free_roam_scene returns empty Dictionary on unknown scene_id")

	# Verify all landed explore scenes resolve cleanly through the registry.
	var explore_files: Array[String] = _discover_explore_files()
	for path: String in explore_files:
		var raw_scene: Dictionary = _load_json_dict(path)
		var sid: String = str(raw_scene.get("scene_id", ""))
		if sid.is_empty():
			continue
		var fetched: Variant = registry.call("get_free_roam_scene", sid)
		_assert_true(fetched is Dictionary and not (fetched as Dictionary).is_empty(), "V10ContentRegistry resolves landed scene %s" % sid)
		if fetched is Dictionary:
			_assert_eq(fetched.get("hotspots", []), raw_scene.get("hotspots", []), "Guidance pack preserves authored hotspots for %s" % sid)
			_assert_true(not fetched.get("guided_whispers", []).is_empty(), "Scene-specific guidance is attached to %s" % sid)

	# Verify family_boundary_locked filtering on WeChat threads.
	var threads_locked_var: Variant = registry.call("get_wechat_threads", true)
	var threads_open_var: Variant = registry.call("get_wechat_threads", false)
	_assert_true(threads_locked_var is Array, "get_wechat_threads(true) returns Array")
	_assert_true(threads_open_var is Array, "get_wechat_threads(false) returns Array")
	if threads_locked_var is Array:
		var threads_locked: Array = threads_locked_var
		for item: Variant in threads_locked:
			if item is Dictionary:
				var thread_dict: Dictionary = item
				_assert_true(bool(thread_dict.get("family_boundary_safe", true)), "family_boundary_locked=true excludes unsafe WeChat thread")

	# Verify radio, callbacks, and vignettes return clean containers without crashing.
	_assert_true(registry.call("get_radio_channels") is Array, "get_radio_channels() returns Array")
	_assert_true(registry.call("get_vignettes") is Array, "get_vignettes() returns Array")
	_assert_true(registry.call("get_callbacks_for", "chen", "prop_desk_lamp") is Array, "get_callbacks_for() returns Array")

	registry.call("clear")
	var after_clear: Variant = registry.call("get_inventory_summary")
	_assert_true(after_clear is Dictionary, "V10ContentRegistry remains queryable after clear()")
	return true


func test_free_roam_director() -> bool:
	var script_res: Script = _load_script_if_present(PATH_DIRECTOR, "FreeRoamDirector")
	if script_res == null:
		return true

	var raw_instance: Variant = script_res.call("new")
	_assert_true(raw_instance is Node, "FreeRoamDirector extends Node")
	if not (raw_instance is Node):
		return true
	var director: Node = raw_instance
	root.add_child(director)
	await process_frame

	# Idle _process(false) gate.
	_assert_eq(director.is_processing(), false, "FreeRoamDirector gates _process(false) when idle")

	var required_signals: Array[String] = [
		"roam_entered",
		"hotspot_inspected",
		"whisper_requested",
		"drawer_requested",
		"advance_ready_changed",
		"advance_requested",
	]
	_signal_hits.clear()
	for sig_name: String in required_signals:
		_assert_true(director.has_signal(sig_name), "FreeRoamDirector defines signal %s" % sig_name)
		_connect_signal_spy(director, sig_name)

	var scene_data: Dictionary = _get_sample_scene_dict()
	var scene_id: StringName = StringName(str(scene_data.get("scene_id", "scene_02_apt_night_desk")))
	var hotspots_var: Variant = scene_data.get("hotspots", [])
	var hotspots: Array = hotspots_var if hotspots_var is Array else []
	var entered_ok: bool = false
	if director.has_method("enter_free_roam"):
		var res_enter: Variant = director.call("enter_free_roam", scene_id, scene_data)
		entered_ok = bool(res_enter)
	_assert_true(entered_ok, "FreeRoamDirector.enter_free_roam(scene_id, scene_data) succeeds")
	if entered_ok:
		_assert_true(int(_signal_hits.get("roam_entered", 0)) >= 1, "FreeRoamDirector emits roam_entered")
		_assert_eq(director.is_processing(), false, "FreeRoamDirector keeps _process(false) while idling in FREE_ROAM")

	# Drive 3-tier progression (0 -> 1 -> 2 -> 3) on first hotspot, then inspect second hotspot to trigger advance_ready.
	_assert_true(director.has_method("inspect_hotspot"), "FreeRoamDirector exposes inspect_hotspot()")
	if director.has_method("inspect_hotspot") and hotspots.size() >= 2:
		var hs0: Dictionary = hotspots[0]
		var hs1: Dictionary = hotspots[1]
		var hs0_id: StringName = StringName(str(hs0.get("hotspot_id", "")))
		var hs1_id: StringName = StringName(str(hs1.get("hotspot_id", "")))

		director.call("inspect_hotspot", hs0_id, false)
		if director.has_method("get_hotspot_tier"):
			_assert_eq(int(director.call("get_hotspot_tier", hs0_id)), 1, "hotspot tier advances 0 -> 1")
		director.call("inspect_hotspot", hs0_id, false)
		if director.has_method("get_hotspot_tier"):
			_assert_eq(int(director.call("get_hotspot_tier", hs0_id)), 2, "hotspot tier advances 1 -> 2")
		director.call("inspect_hotspot", hs0_id, false)
		if director.has_method("get_hotspot_tier"):
			_assert_eq(int(director.call("get_hotspot_tier", hs0_id)), 3, "hotspot tier advances 2 -> 3")
		director.call("inspect_hotspot", hs0_id, false)
		if director.has_method("get_hotspot_tier"):
			_assert_eq(int(director.call("get_hotspot_tier", hs0_id)), 3, "hotspot tier caps cleanly at 3 after 4th inspect")
		_assert_true(int(_signal_hits.get("hotspot_inspected", 0)) >= 3, "FreeRoamDirector emits hotspot_inspected across 3 tiers")

		director.call("inspect_hotspot", hs1_id, false)
		_assert_true(int(_signal_hits.get("advance_ready_changed", 0)) >= 1, "FreeRoamDirector emits advance_ready_changed after min_inspected hotspots")
		if director.has_method("is_advance_ready"):
			_assert_eq(bool(director.call("is_advance_ready")), true, "FreeRoamDirector.is_advance_ready() becomes true")

		# Verify player can still linger and inspect a 3rd hotspot after advance_ready (no railroad).
		if hotspots.size() >= 3:
			var hs2: Dictionary = hotspots[2]
			var hs2_id: StringName = StringName(str(hs2.get("hotspot_id", "")))
			var before_hits: int = int(_signal_hits.get("hotspot_inspected", 0))
			director.call("inspect_hotspot", hs2_id, false)
			_assert_true(int(_signal_hits.get("hotspot_inspected", 0)) > before_hits, "FreeRoamDirector allows lingering after advance_ready")

	# Verify drawer open/close round-trip and idle _process(false).
	if director.has_method("open_drawer") and director.has_method("close_drawer"):
		var opened: bool = bool(director.call("open_drawer", &"phone"))
		_assert_eq(opened, true, "FreeRoamDirector.open_drawer(&'phone') succeeds from FREE_ROAM")
		_assert_true(int(_signal_hits.get("drawer_requested", 0)) >= 1, "FreeRoamDirector emits drawer_requested")
		_assert_eq(director.is_processing(), false, "FreeRoamDirector stays _process(false) with drawer open")
		var closed: bool = bool(director.call("close_drawer"))
		_assert_eq(closed, true, "FreeRoamDirector.close_drawer() returns to FREE_ROAM")

	# Verify _process(false) remains gated after returning to STORY_BEAT.
	if director.has_method("enter_story_beat"):
		director.call("enter_story_beat")
	await process_frame
	_assert_eq(director.is_processing(), false, "FreeRoamDirector returns to _process(false) in STORY_BEAT")

	_cleanup_node(director)
	await process_frame
	return true


func test_diegetic_guidance_overlay() -> bool:
	var script_res: Script = _load_script_if_present(PATH_GUIDANCE, "DiegeticGuidanceOverlay")
	if script_res == null:
		return true

	var raw_instance: Variant = script_res.call("new")
	_assert_true(raw_instance is Control, "DiegeticGuidanceOverlay extends Control")
	if not (raw_instance is Control):
		return true
	var overlay: Control = raw_instance
	overlay.size = VIEWPORT_SIZE
	root.add_child(overlay)
	await process_frame

	_assert_eq(overlay.mouse_filter, Control.MOUSE_FILTER_IGNORE, "DiegeticGuidanceOverlay root uses MOUSE_FILTER_IGNORE")

	var scene_data: Dictionary = _get_sample_scene_dict()
	var hotspots_var: Variant = scene_data.get("hotspots", [])
	var hotspots: Array = hotspots_var if hotspots_var is Array else []

	if overlay.has_method("load_free_roam_scene"):
		overlay.call("load_free_roam_scene", scene_data, true)
	elif overlay.has_method("set_hotspots"):
		var typed_hotspots: Array[Dictionary] = []
		for item: Variant in hotspots:
			if item is Dictionary:
				typed_hotspots.append(item)
		overlay.call("set_hotspots", typed_hotspots)

	if overlay.has_method("show_whisper_at"):
		overlay.call("show_whisper_at", "灯罩有点暖", Vector2(0.35, 0.44), &"hs_probe")
	if overlay.has_method("set_advance_ready"):
		overlay.call("set_advance_ready", true)

	await process_frame
	var hud_area: float = _measure_visible_hud_area(overlay)
	var hud_ratio: float = hud_area / VIEWPORT_AREA
	_assert_true(hud_ratio <= MAX_HUD_RATIO, "DiegeticGuidanceOverlay HUD occlusion %.4f <= %.2f" % [hud_ratio, MAX_HUD_RATIO])

	if overlay.has_method("measure_occlusion_ratio"):
		var self_ratio: float = float(overlay.call("measure_occlusion_ratio"))
		_assert_true(self_ratio <= MAX_HUD_RATIO, "DiegeticGuidanceOverlay.measure_occlusion_ratio() %.4f <= %.2f" % [self_ratio, MAX_HUD_RATIO])

	# Verify hover whisper stays strictly clear of bottom subtitle zone (y > 0.84).
	if overlay.has_method("get_whisper_rect") and overlay.has_method("is_whisper_visible"):
		if bool(overlay.call("is_whisper_visible")):
			var w_rect_var: Variant = overlay.call("get_whisper_rect")
			if w_rect_var is Rect2:
				var w_rect: Rect2 = w_rect_var
				_assert_true(
					w_rect.end.y <= VIEWPORT_SIZE.y * SUBTITLE_ZONE_START_Y_NORM + 1.0,
					"DiegeticGuidanceOverlay whisper end.y=%.1f clears bottom subtitle zone (<= %.1f)" % [w_rect.end.y, VIEWPORT_SIZE.y * SUBTITLE_ZONE_START_Y_NORM]
				)

	# Verify hotspot tier update and silence hold auto-hide.
	if overlay.has_method("mark_hotspot_inspected") and not hotspots.is_empty():
		var first_hs: Dictionary = hotspots[0]
		var hs_id: StringName = StringName(str(first_hs.get("hotspot_id", "")))
		if hs_id != &"":
			overlay.call("mark_hotspot_inspected", hs_id, 2)
			if overlay.has_method("get_hotspot_tier"):
				_assert_eq(int(overlay.call("get_hotspot_tier", hs_id)), 2, "DiegeticGuidanceOverlay tracks inspected hotspot tier=2")

	if overlay.has_method("set_silence_hold") and overlay.has_method("is_location_visible"):
		overlay.call("set_silence_hold", true, true)
		await process_frame
		_assert_eq(bool(overlay.call("is_location_visible")), false, "DiegeticGuidanceOverlay hides location whisper during silence hold")
		overlay.call("set_silence_hold", false, true)

	# Verify reduced_motion mode gates animation processing cleanly.
	if overlay.has_method("set_reduced_motion"):
		overlay.call("set_reduced_motion", true)
		await process_frame
		_assert_eq(overlay.is_processing(), false, "DiegeticGuidanceOverlay gates _process(false) under reduced_motion")

	_cleanup_node(overlay)
	await process_frame
	return true


func test_free_roam_corner_tray() -> bool:
	var script_res: Script = _load_script_if_present(PATH_CORNER_TRAY, "FreeRoamCornerTray")
	if script_res == null:
		return true

	var raw_instance: Variant = script_res.call("new")
	_assert_true(raw_instance is Control, "FreeRoamCornerTray extends Control")
	if not (raw_instance is Control):
		return true
	var tray: Control = raw_instance
	tray.size = VIEWPORT_SIZE
	root.add_child(tray)
	await process_frame

	if tray.has_method("set_director_mode"):
		tray.call("set_director_mode", "FREE_ROAM", true)
	elif tray.has_method("show_tray"):
		tray.call("show_tray", true)

	await process_frame
	var tray_area: float = _measure_visible_hud_area(tray)
	var tray_ratio: float = tray_area / VIEWPORT_AREA
	_assert_true(tray_ratio <= MAX_TRAY_RATIO, "FreeRoamCornerTray viewport occlusion %.4f <= %.2f" % [tray_ratio, MAX_TRAY_RATIO])
	_assert_true(tray_ratio <= MAX_HUD_RATIO, "FreeRoamCornerTray within <= 16% global HUD budget")

	# Verify font_scale 1.0x / 1.2x / 1.35x stay on-screen and within HUD budget.
	if tray.has_method("set_font_scale"):
		for scale_val: float in [1.0, 1.2, 1.35]:
			tray.call("set_font_scale", scale_val)
			await process_frame
			var scaled_area: float = _measure_visible_hud_area(tray)
			var scaled_ratio: float = scaled_area / VIEWPORT_AREA
			_assert_true(scaled_ratio <= MAX_HUD_RATIO, "FreeRoamCornerTray at %.2fx stays <= 16%% HUD (got %.4f)" % [scale_val, scaled_ratio])
			var rects: Array[Rect2] = _collect_visible_leaf_rects(tray)
			for r: Rect2 in rects:
				_assert_true(
					r.position.x >= -1.0 and r.position.y >= -1.0 and r.end.x <= VIEWPORT_SIZE.x + 1.0 and r.end.y <= VIEWPORT_SIZE.y + 1.0,
					"FreeRoamCornerTray child rect stays inside 1280x720 at %.2fx" % scale_val
				)

	# Verify auto-hide outside FREE_ROAM (STORY_BEAT, SILENCE_HOLD, MODAL).
	if tray.has_method("set_director_mode"):
		tray.call("set_director_mode", "STORY_BEAT", true)
	elif tray.has_method("hide_tray"):
		tray.call("hide_tray", true)
	await process_frame
	var hidden_area: float = _measure_visible_hud_area(tray)
	_assert_true(hidden_area <= 1.0 or not tray.visible, "FreeRoamCornerTray auto-hides cleanly in STORY_BEAT")
	if tray.has_method("should_be_visible"):
		_assert_eq(bool(tray.call("should_be_visible")), false, "FreeRoamCornerTray.should_be_visible() is false in STORY_BEAT")

	if tray.has_method("set_director_mode") and tray.has_method("set_silence_hold_active"):
		tray.call("set_director_mode", "FREE_ROAM", true)
		tray.call("set_silence_hold_active", true, true)
		await process_frame
		_assert_eq(bool(tray.call("should_be_visible")), false, "FreeRoamCornerTray auto-hides during silence hold")
		tray.call("set_silence_hold_active", false, true)

	_cleanup_node(tray)
	await process_frame
	return true


func test_ambient_micro_events() -> bool:
	var script_res: Script = _load_script_if_present(PATH_AMBIENT_EVENTS, "AmbientMicroEvents")
	if script_res == null:
		return true

	var raw_instance: Variant = script_res.call("new")
	_assert_true(raw_instance is Node, "AmbientMicroEvents extends Node")
	if not (raw_instance is Node):
		return true
	var scheduler: Node = raw_instance
	root.add_child(scheduler)
	await process_frame

	# Must be idle-gated when not in FREE_ROAM.
	_assert_eq(scheduler.is_processing(), false, "AmbientMicroEvents starts idle with _process(false)")

	if scheduler.has_method("configure_scene"):
		scheduler.call("configure_scene", &"scene_02_apt_night_desk")
	if scheduler.has_method("set_rng_seed"):
		scheduler.call("set_rng_seed", 202604)
	if scheduler.has_method("set_reduced_motion"):
		scheduler.call("set_reduced_motion", true)
		if scheduler.has_method("is_reduced_motion"):
			_assert_eq(bool(scheduler.call("is_reduced_motion")), true, "AmbientMicroEvents stores reduced_motion=true")
	if scheduler.has_method("set_family_boundary_locked"):
		scheduler.call("set_family_boundary_locked", true)
		if scheduler.has_method("is_family_boundary_locked"):
			_assert_eq(bool(scheduler.call("is_family_boundary_locked")), true, "AmbientMicroEvents locks family_boundary_locked=true")

	# Activate in FREE_ROAM, verify scheduling and whisper budget <= 18 chars, then verify interruption gates _process(false).
	if scheduler.has_method("set_free_roam_active"):
		scheduler.call("set_free_roam_active", true)
		await process_frame
		if scheduler.has_method("can_schedule"):
			_assert_eq(bool(scheduler.call("can_schedule")), true, "AmbientMicroEvents can schedule while peacefully lingering in FREE_ROAM")
		if scheduler.has_method("trigger_next_event_now"):
			var ev_var: Variant = scheduler.call("trigger_next_event_now", true)
			_assert_true(ev_var is Dictionary and not (ev_var as Dictionary).is_empty(), "AmbientMicroEvents triggers micro-event in FREE_ROAM")
			if ev_var is Dictionary:
				var ev: Dictionary = ev_var
				var whisper_txt: String = str(ev.get("whisper", ""))
				_assert_true(whisper_txt.length() <= 18, "AmbientMicroEvents whisper <= 18 chars (got %d)" % whisper_txt.length())

		# Dialogue, silence hold, modal, and pause must all gate _process(false).
		if scheduler.has_method("set_dialogue_active"):
			scheduler.call("set_dialogue_active", true)
			await process_frame
			_assert_eq(scheduler.is_processing(), false, "AmbientMicroEvents gates _process(false) during active dialogue")
			scheduler.call("set_dialogue_active", false)

		if scheduler.has_method("set_silence_hold_active"):
			scheduler.call("set_silence_hold_active", true)
			await process_frame
			_assert_eq(scheduler.is_processing(), false, "AmbientMicroEvents gates _process(false) during silence hold")
			scheduler.call("set_silence_hold_active", false)

		if scheduler.has_method("set_modal_open"):
			scheduler.call("set_modal_open", true)
			await process_frame
			_assert_eq(scheduler.is_processing(), false, "AmbientMicroEvents gates _process(false) during modal overlay")
			scheduler.call("set_modal_open", false)

		scheduler.call("set_free_roam_active", false)
		await process_frame
		_assert_eq(scheduler.is_processing(), false, "AmbientMicroEvents restores _process(false) when leaving FREE_ROAM")

	if scheduler.has_method("audit_audio_buses"):
		var bus_audit_var: Variant = scheduler.call("audit_audio_buses")
		_assert_true(bus_audit_var is Dictionary, "AmbientMicroEvents.audit_audio_buses() returns Dictionary")

	_cleanup_node(scheduler)
	await process_frame
	return true


func test_zero_objectdb_and_orphan_leaks() -> bool:
	await process_frame
	var final_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var final_root_children: int = root.get_child_count()
	_assert_eq(final_orphans - _baseline_orphan_nodes, 0, "zero orphan nodes leaked (delta=0)")
	_assert_eq(final_root_children - _baseline_root_children, 0, "zero residual root children (delta=0)")
	return true
