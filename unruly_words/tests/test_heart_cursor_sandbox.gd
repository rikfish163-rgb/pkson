extends SceneTree

const SANDBOX_SCENE: PackedScene = preload("res://scenes/heart_cursor_sandbox.tscn")
var _checks: int = 0
var _root: Node
var _failed: bool = false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	await process_frame
	_root = SANDBOX_SCENE.instantiate() as Node
	root.add_child(_root)
	await process_frame
	_check(int(_root.call("get_heart_count")) == 42, "heart count")
	_root.call("load_stage", 1)
	_root.call("simulate_hover_target")
	_check(int(_root.call("get_cursor_morph_state")) == 1, "stage one pen morph")
	_root.call("simulate_swipe", 0.0, 0.25, 8)
	_root.call("simulate_swipe_release")
	_check(not bool(_root.call("is_stage_completed")), "short swipe retreats")
	_root.call("simulate_swipe", 0.0, 0.85, 12)
	_check(int(_root.call("get_active_stamp_count")) > 0, "heart trail stamps")
	_root.call("simulate_swipe_release")
	_check(bool(_root.call("is_stage_completed")), "stage one completion")
	_check(String(_root.call("get_revealed_text")) == "今天，先吃口热的。", "stage one revealed text")
	_root.call("load_stage", 2)
	_root.call("simulate_hover_target")
	_check(int(_root.call("get_cursor_morph_state")) == 1, "stage two pen morph")
	_root.call("simulate_swipe", 0.0, 0.85, 12)
	_root.call("simulate_swipe_release")
	_check(bool(_root.call("is_stage_completed")), "stage two completion")
	_check(String(_root.call("get_revealed_text")) == "其实很想有人陪", "stage two revealed text")
	_root.call("load_stage", 3)
	_root.call("simulate_hover_target")
	_check(int(_root.call("get_cursor_morph_state")) == 2, "stage three wedge morph")
	_root.call("simulate_wedge_drag", 0.35, true)
	_check(not bool(_root.call("is_stage_completed")), "short wedge springs back")
	_root.call("simulate_wedge_drag", 0.75, true)
	_check(bool(_root.call("is_stage_completed")), "stage three completion")
	_check(String(_root.call("get_revealed_text")) == "有一点累，但撑住了", "stage three revealed text")
	_check_no_forbidden_nodes(root)
	_root.call("cleanup")
	_root.queue_free()
	await process_frame
	await process_frame
	if _failed:
		quit(1)
	else:
		print("HEART_SANDBOX_PASS checks=" + str(_checks))
		quit(0)

func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failed = true
		push_error("heart sandbox check failed: " + label)

func _check_no_forbidden_nodes(node: Node) -> void:
	var node_name: String = node.name.to_lower()
	var forbidden_bar: String = "voice" + "_" + "bar"
	_check(node_name != forbidden_bar, "no voice bar node")
	_check(node_name != "mic", "no mic node")
	_check(node_name != "wechat", "no wechat node")
	for child: Node in node.get_children():
		_check_no_forbidden_nodes(child)
