extends SceneTree
## godot --headless --path . -s res://tests/test_lifecycle_core.gd

const _GuardScript := preload("res://scripts/core/lifecycle_guard.gd")
const _TierScript := preload("res://scripts/core/render_tier_manager.gd")
const _BakerScript := preload("res://scripts/core/tile_texture_baker.gd")
var _fails := 0
var _hook_order: Array = []


func _check(c: bool, msg: String) -> void:
	if not c:
		_fails += 1
		print("FAIL: ", msg)


func _init() -> void:
	var g = _GuardScript.new()
	g.perform_quit = false
	root.add_child(g)
	var n := Node.new()
	root.add_child(n)
	var tw = g.track_tween(n, n.create_tween())
	tw.tween_interval(10.0)
	_check(g.active_tween_count() == 1, "tween tracked")
	g.track_timer(create_timer(5.0))
	var vp := SubViewport.new()
	root.add_child(vp)
	g.register_subviewport(vp)
	g.register_shutdown_hook(func() -> void: _hook_order.append("hook"))
	g.kill_all_tweens()
	_check(not tw.is_valid() and g.active_tween_count() == 0, "tweens killed")
	var done := [false]
	g.quit_flushed.connect(func(_c: int) -> void: done[0] = true)
	var f0 := Engine.get_process_frames()
	g.request_quit(self, 3)
	await process_frame
	_check(not done[0], "not flushed after 1 frame")
	await process_frame
	await process_frame
	_check(done[0], "flushed after frames")
	_check(Engine.get_process_frames() - f0 >= 2, "two frames elapsed")
	_check(_hook_order == ["hook"], "hook ran once")
	_check(not is_instance_valid(vp), "viewport freed")
	var r = _TierScript.new()
	root.add_child(r)
	_check(r.tier == 0, "headless -> LOW")
	r.apply_settings({"reduced_motion": true})
	_check(r.particle_budget() == 8, "reduced motion budget")
	_check(Engine.time_scale == 1.0, "time_scale untouched")
	var b = _BakerScript.new()
	root.add_child(b)
	var tex: ImageTexture = await b.bake("字", null, 32)
	_check(tex != null and tex.get_width() == 128, "headless fallback texture")
	_check(b.pool_size() == 0, "no pool in headless")
	b.queue_free()
	n.queue_free()
	r.queue_free()
	g.queue_free()
	await process_frame
	print("LIFECYCLE_CORE ", "PASS" if _fails == 0 else "FAIL")
	quit(1 if _fails > 0 else 0)
