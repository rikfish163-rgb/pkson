extends SceneTree

## Headless unit test covering ALL 5 Soft-Anchored Fusion acts & 5 tactile verbs.

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: " + msg)


func _run() -> void:
	var acts: Array[Dictionary] = FusionTypes.get_act_definitions()
	_check(acts.size() == 5, "Expected 5 acts, got %d" % acts.size())

	var prev_hearts: int = 20
	var prev_growth: float = 0.72
	var verb_set: Dictionary = {}
	for act: Dictionary in acts:
		var stage_id: String = String(act.get("stage_id", ""))
		_check(FileAccess.file_exists("res://assets/scenes/%s.png" % stage_id), "Missing plate: %s" % stage_id)
		_check(not FusionTypes.has_forbidden_glyph(String(act.get("subtitle", ""))), "Forbidden glyph in subtitle")
		for c_raw: Variant in act.get("cards", []):
			var c: Dictionary = c_raw as Dictionary
			verb_set[int(c.get("verb", -1))] = true
			var h: int = int(c.get("hearts_after", 0))
			var g: float = float(c.get("growth_after", 0.0))
			_check(h > prev_hearts, "Hearts must increase: %d <= %d" % [h, prev_hearts])
			_check(g > prev_growth, "Growth must increase: %f <= %f" % [g, prev_growth])
			prev_hearts = h
			prev_growth = g
			_check(not FusionTypes.has_forbidden_glyph(String(c.get("harsh_text", ""))), "Forbidden glyph in harsh_text")
			_check(not FusionTypes.has_forbidden_glyph(String(c.get("warm_text", ""))), "Forbidden glyph in warm_text")
	_check(verb_set.size() == 5, "All 5 distinct verbs must be defined, got %d" % verb_set.size())
	_check(prev_hearts == 54, "Must culminate at 54 hearts, got %d" % prev_hearts)

	# 1. STRIKE test (reversible + full)
	var sc: FusionWordCard = FusionWordCard.new()
	root.add_child(sc)
	await process_frame
	sc.configure((acts[0]["cards"] as Array)[0] as Dictionary, 1, true)
	sc.set_anchor_center(Vector2(420.0, 400.0))
	await process_frame
	_send_drag(sc, Vector2(30.0, 40.0), Vector2(60.0, 40.0))
	_check(not sc.is_completed(), "Short strike must cancel")
	_send_drag(sc, Vector2(20.0, 40.0), Vector2(240.0, 40.0))
	_check(sc.is_completed(), "Full strike must complete")
	sc.queue_free()

	# 2. WEDGE test (early release bounces, full pry latches)
	var wc := FusionSpecialCards.WedgeCard.new()
	root.add_child(wc)
	await process_frame
	_send_drag(wc, Vector2(230.0, 46.0), Vector2(230.0, 68.0))
	_check(not wc.is_completed(), "Shallow wedge must NOT latch")
	_send_drag(wc, Vector2(230.0, 46.0), Vector2(230.0, 128.0))
	_check(wc.is_completed(), "Deep wedge pry must latch open")
	wc.queue_free()

	# 3. REORDER test (snap home)
	var rc := FusionSpecialCards.ReorderCard.new()
	root.add_child(rc)
	await process_frame
	_send_drag(rc, Vector2(378.0, 56.0), Vector2(236.0, 56.0))
	_check(rc.is_completed(), "Dragging shy tile into warm slot must complete")
	rc.queue_free()

	# 4. HOLD_CUT test (symptom regrows AFTER real 1.4s timer, root cut finishes)
	var hc := FusionSpecialCards.HoldCutCard.new()
	root.add_child(hc)
	await process_frame
	_send_click(hc, Vector2(280.0, 50.0))
	_check(not hc.has_regrown_once() and not hc.is_completed(), "Symptom click must start regen timer before marking regrown")
	hc._process(1.5)
	_check(hc.has_regrown_once() and not hc.is_completed(), "After 1.5s, symptom must have genuinely regrown")
	_send_drag(hc, Vector2(34.0, 50.0), Vector2(168.0, 50.0))
	_check(hc.is_completed(), "Cutting root qualifier must complete HoldCutCard")
	hc.queue_free()

	# 5. WAX_SEAL test (tap_replace_drag parity)
	var wax := FusionSpecialCards.WaxSealCard.new()
	wax.tap_replace_drag = true
	root.add_child(wax)
	await process_frame
	_send_click(wax, Vector2(130.0, 92.0))
	_check(wax.is_completed(), "WaxSealCard must complete cleanly")
	wax.queue_free()

	await process_frame
	print("FUSION_LOGIC_TEST: passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _send_click(ctrl: Control, pos: Vector2) -> void:
	var p := InputEventMouseButton.new()
	p.button_index = MOUSE_BUTTON_LEFT
	p.pressed = true
	p.position = pos
	ctrl._gui_input(p)
	var r := InputEventMouseButton.new()
	r.button_index = MOUSE_BUTTON_LEFT
	r.pressed = false
	r.position = pos
	ctrl._gui_input(r)


func _send_drag(ctrl: Control, a: Vector2, b: Vector2) -> void:
	var p := InputEventMouseButton.new()
	p.button_index = MOUSE_BUTTON_LEFT
	p.pressed = true
	p.position = a
	ctrl._gui_input(p)
	for i: int in range(1, 6):
		var m := InputEventMouseMotion.new()
		m.position = a.lerp(b, float(i) / 5.0)
		ctrl._gui_input(m)
	var r := InputEventMouseButton.new()
	r.button_index = MOUSE_BUTTON_LEFT
	r.pressed = false
	r.position = b
	ctrl._gui_input(r)
