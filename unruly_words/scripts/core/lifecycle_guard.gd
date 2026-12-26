class_name LifecycleGuard
extends Node
## AppRoot child. Tracks tweens/timers/SubViewports and runs the 4-step quit flush (M19 §4).

signal quit_flushed(exit_code: int)

## Set false in tests to run the flush without ending the process.
var perform_quit: bool = true
var _tweens: Array[Tween] = []
var _timers: Array[SceneTreeTimer] = []
var _viewports: Array = []
var _hooks: Array[Callable] = []
var _quitting: bool = false


func track_tween(owner_node: Node, tw: Tween) -> Tween:
	if tw == null:
		return null
	if owner_node != null and is_instance_valid(owner_node):
		tw.bind_node(owner_node)
	_prune()
	_tweens.append(tw)
	return tw


func track_timer(timer: SceneTreeTimer) -> SceneTreeTimer:
	if timer != null:
		_timers.append(timer)
	return timer


func register_subviewport(vp: SubViewport) -> void:
	if vp != null and not _viewports.has(vp):
		_viewports.append(vp)


func unregister_subviewport(vp: SubViewport) -> void:
	_viewports.erase(vp)


func register_shutdown_hook(hook: Callable) -> void:
	if hook.is_valid() and not _hooks.has(hook):
		_hooks.append(hook)


func active_tween_count() -> int:
	_prune()
	return _tweens.size()


func kill_all_tweens() -> void:
	for tw in _tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_tweens.clear()
	# SceneTreeTimer has no cancel API: drop every timeout connection instead.
	for t in _timers:
		if t != null:
			for c in t.timeout.get_connections():
				t.timeout.disconnect(c["callable"])
	_timers.clear()


func teardown_scene_objects() -> void:
	kill_all_tweens()
	for vp in _viewports:
		if is_instance_valid(vp):
			if vp.get_parent() != null:
				vp.get_parent().remove_child(vp)
			vp.free()
	_viewports.clear()


## Steps 2-4 of the quit flow. Step 1 (InputRouter/FSM halt) belongs to AppRoot.
func request_quit(tree: SceneTree, exit_code: int = 0) -> void:
	if _quitting:
		return
	_quitting = true
	teardown_scene_objects()
	_run_shutdown_chain()
	if tree != null:
		await tree.process_frame
		await tree.process_frame
	quit_flushed.emit(exit_code)
	if perform_quit and tree != null:
		tree.quit(exit_code)


func _run_shutdown_chain() -> void:
	var root := get_tree().root if is_inside_tree() else null
	_call_autoload(root, "AudioDirector", "prepare_shutdown")
	_call_autoload(root, "SoulLedger", "flush_and_clear")
	for h in _hooks:
		if h.is_valid():
			h.call()
	_hooks.clear()
	_call_autoload(root, "EventBus", "disconnect_all_bridges")


func _call_autoload(root: Node, autoload: String, method: String) -> void:
	if root == null:
		return
	var n := root.get_node_or_null(autoload)
	if n != null and n.has_method(method):
		n.call(method)


func _prune() -> void:
	_tweens = _tweens.filter(func(t: Tween) -> bool: return t != null and t.is_valid())


func _exit_tree() -> void:
	teardown_scene_objects()
