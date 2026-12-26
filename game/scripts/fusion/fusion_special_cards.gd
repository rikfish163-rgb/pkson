class_name FusionSpecialCards
extends RefCounted

## Modular tactile card mechanics for Acts 2–5 of Soft-Anchored Fusion:
##   - WedgeCard    (Act 2B): elastic seam "今晚 | 明天" pried open to unfurl "留一份给"
##   - ReorderCard  (Act 3) : shy-fleeing "谢谢你" tile dragged gently into "顺手多的，[  ]"
##   - HoldCutCard  (Act 4) : regenerating symptom "不够懂事" until root "你总是" is cut
##   - WaxSealCard  (Act 5) : 0.85s hold-to-stamp 54-heart wax seal with concentric ripple
## Strictly lxgw_wenkai.ttf, zero forbidden glyphs, zero numeric HUD clutter.


class BaseSpecialCard extends Control:
	signal card_completed(card_id: String, verb: int, screen_center: Vector2, tag: int)
	signal hover_changed(card_id: String, hovered: bool, verb: int)
	signal stroke_progressed(card_id: String, screen_pos: Vector2, tag: int, should_stamp: bool)
	signal stroke_cancelled(card_id: String, tag: int)
	signal sub_feedback(cue: String)

	var card_id: String = ""
	var verb: int = 0
	var sfx_id: String = "sfx_paper_rustle"
	var stamp_tag: int = 1
	var reduced_motion: bool = false
	var tap_replace_drag: bool = false
	var _completed: bool = false
	var _font: Font = null
	var _time: float = 0.0
	var _reveal_t: float = 0.0
	var _pop_t: float = 0.0

	func _init() -> void:
		if ResourceLoader.exists(FusionTypes.FONT_PATH):
			_font = load(FusionTypes.FONT_PATH) as Font
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func() -> void: hover_changed.emit(card_id, true, verb))
		mouse_exited.connect(func() -> void: hover_changed.emit(card_id, false, verb))

	func is_completed() -> bool:
		return _completed

	func _step_common(delta: float) -> void:
		_time += delta
		if _pop_t > 0.0:
			_pop_t = maxf(0.0, _pop_t - delta * 6.0)
			var p: float = sin(_pop_t * PI) * (0.02 if reduced_motion else 0.055)
			scale = Vector2(1.0 + p, 1.0 - p * 0.55)
		elif scale != Vector2.ONE:
			scale = Vector2.ONE
		if _completed and _reveal_t < 1.0:
			_reveal_t = minf(1.0, _reveal_t + delta * (4.0 if reduced_motion else 2.6))
			queue_redraw()

	func _draw_paper_box(rect: Rect2, border_active: bool) -> void:
		draw_rect(Rect2(rect.position + Vector2(0.0, 6.0), rect.size), Color(0.14, 0.09, 0.06, 0.24), true)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.996, 0.974, 0.916, 0.97) if (_completed or border_active) else Color(0.976, 0.949, 0.894, 0.95)
		sb.border_color = Color(0.84, 0.28, 0.24, 0.86) if (border_active and not _completed) else Color(0.60, 0.49, 0.39, 0.72)
		sb.set_border_width_all(2 if (border_active and not _completed) else 1)
		sb.set_corner_radius_all(14)
		draw_style_box(sb, rect)

	func _draw_text_centered(txt: String, center: Vector2, fsize: int, col: Color) -> void:
		if _font == null:
			return
		var sz: Vector2 = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
		var asc: float = _font.get_ascent(fsize)
		draw_string(_font, Vector2(center.x - sz.x * 0.5, center.y + asc * 0.34), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)

	func _draw_hint_pill(txt: String, center: Vector2, fsize: int = 16) -> void:
		if _font == null or txt.is_empty():
			return
		var sz: Vector2 = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
		var rect := Rect2(Vector2(center.x - sz.x * 0.5 - 16.0, center.y - 15.0), Vector2(sz.x + 32.0, 30.0))
		var psb := StyleBoxFlat.new()
		psb.bg_color = Color(0.15, 0.11, 0.08, 0.78)
		psb.border_color = Color(0.95, 0.85, 0.70, 0.36)
		psb.set_border_width_all(1)
		psb.set_corner_radius_all(15)
		draw_style_box(psb, rect)
		_draw_text_centered(txt, center, fsize, Color(0.99, 0.96, 0.90, 0.98))


class WedgeCard extends BaseSpecialCard:
	## Elastic seam "今晚 | 明天": press & drag downward/outward >= 58% to pry open;
	## releasing early bounces shut with rubbery spring tension.
	const LATCH_RATIO: float = 0.58
	var _dragging: bool = false
	var _drag_origin: Vector2 = Vector2.ZERO
	var _open_t: float = 0.0
	var _open_vel: float = 0.0

	func _ready() -> void:
		size = Vector2(460.0, 152.0)
		custom_minimum_size = size
		pivot_offset = size * 0.5

	func get_drag_endpoints_screen() -> Dictionary:
		var g: Rect2 = get_global_rect()
		var cx: float = g.position.x + g.size.x * 0.5
		return {
			"start": Vector2(cx, g.position.y + 46.0),
			"end": Vector2(cx, g.position.y + 124.0),
		}

	func get_open_ratio() -> float:
		return _open_t

	func _process(delta: float) -> void:
		_step_common(delta)
		if not _completed and not _dragging:
			# Rubbery spring back when released before latch threshold
			var force: float = -_open_t * 68.0 - _open_vel * 8.5
			_open_vel += force * minf(delta, 0.03)
			_open_t = clampf(_open_t + _open_vel * minf(delta, 0.03), 0.0, 1.0)
			if absf(_open_t) > 0.002 or absf(_open_vel) > 0.002:
				queue_redraw()
		elif not _completed:
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if _completed:
			return
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					if tap_replace_drag:
						_latch_open()
						accept_event()
						return
					_dragging = true
					_drag_origin = mb.position
					_open_vel = 0.0
					accept_event()
				elif _dragging:
					_dragging = false
					if _open_t >= LATCH_RATIO:
						_latch_open()
					else:
						stroke_cancelled.emit(card_id, stamp_tag)
						sub_feedback.emit("elastic_snap")
					accept_event()
		elif event is InputEventMouseMotion and _dragging:
			var mm: InputEventMouseMotion = event as InputEventMouseMotion
			var dy: float = maxf(0.0, mm.position.y - _drag_origin.y)
			var dx: float = absf(mm.position.x - _drag_origin.x) * 0.75
			_open_t = clampf(maxf(dy, dx) / 76.0, 0.0, 1.0)
			stroke_progressed.emit(card_id, get_global_transform_with_canvas() * mm.position, stamp_tag, _open_t > 0.25)
			if _open_t >= 0.96:
				_dragging = false
				_latch_open()
			queue_redraw()
			accept_event()

	func _latch_open() -> void:
		_completed = true
		_open_t = 1.0
		_pop_t = 1.0
		card_completed.emit(card_id, verb, get_global_rect().get_center(), stamp_tag)
		queue_redraw()

	func _draw() -> void:
		var spread: float = lerpf(0.0, 88.0, _open_t if not _completed else maxf(_open_t, _reveal_t))
		var left_rect := Rect2(Vector2(size.x * 0.5 - 118.0 - spread, 12.0), Vector2(114.0, 74.0))
		var right_rect := Rect2(Vector2(size.x * 0.5 + 4.0 + spread, 12.0), Vector2(114.0, 74.0))

		# Elastic warm threads stretching across the seam
		if spread > 6.0:
			var gap_col := Color(0.86, 0.36, 0.26, clampf(0.28 + _open_t * 0.5, 0.0, 0.85))
			for row_y: float in [28.0, 49.0, 70.0]:
				draw_line(Vector2(left_rect.end.x - 2.0, row_y), Vector2(right_rect.position.x + 2.0, row_y), gap_col, 2.0, true)

		# Center seam truth unfurling smoothly as the wedge opens!
		if spread > 20.0 or _completed:
			var mid_a: float = clampf((spread - 20.0) / 60.0, 0.0, 1.0)
			var mid_rect := Rect2(Vector2(size.x * 0.5 - 82.0, 16.0), Vector2(164.0, 66.0))
			var msb := StyleBoxFlat.new()
			msb.bg_color = Color(0.996, 0.962, 0.860, mid_a * 0.96)
			msb.border_color = Color(0.86, 0.38, 0.24, mid_a * 0.72)
			msb.set_border_width_all(2)
			msb.set_corner_radius_all(12)
			draw_style_box(msb, mid_rect)
			_draw_text_centered("留一份给", mid_rect.get_center(), 24, Color(0.62, 0.19, 0.14, mid_a))

		_draw_paper_box(left_rect, _dragging)
		_draw_paper_box(right_rect, _dragging)
		_draw_text_centered("今晚", left_rect.get_center(), 26, Color(0.24, 0.18, 0.15, 1.0))
		_draw_text_centered("明天", right_rect.get_center(), 26, Color(0.24, 0.18, 0.15, 1.0))

		if not _completed:
			var pulse: float = 0.5 + 0.5 * sin(_time * 3.0) if not reduced_motion else 0.5
			var seam_x: float = size.x * 0.5
			draw_line(Vector2(seam_x, 12.0), Vector2(seam_x, 86.0), Color(0.82, 0.28, 0.22, 0.65 + pulse * 0.25), 4.0, true)
			var arrow_y: float = 124.0 + (sin(_time * 3.4) * 3.0 if not reduced_motion else 0.0)
			_draw_hint_pill("按住红缝往下撑开", Vector2(seam_x, arrow_y), 16)
		else:
			_draw_hint_pill("已留给明早 ♥", Vector2(size.x * 0.5, 126.0), 16)


class ReorderCard extends BaseSpecialCard:
	## Playful shy-fleeing tile "谢谢你" dragged gently into "顺手多的，[  ]".
	var _tile_pos: Vector2 = Vector2(316.0, 22.0)
	var _tile_home: Vector2 = Vector2(316.0, 22.0)
	var _tile_size: Vector2 = Vector2(126.0, 68.0)
	var _slot_rect: Rect2 = Rect2(Vector2(174.0, 22.0), Vector2(126.0, 68.0))
	var _dragging: bool = false
	var _drag_offset: Vector2 = Vector2.ZERO
	var _shy_cd: float = 0.0

	func _ready() -> void:
		size = Vector2(490.0, 146.0)
		custom_minimum_size = size
		pivot_offset = size * 0.5

	func get_tile_drag_endpoints_screen() -> Dictionary:
		var g: Rect2 = get_global_rect()
		return {
			"start": g.position + _tile_pos + _tile_size * 0.5,
			"end": g.position + _slot_rect.get_center(),
		}

	func _process(delta: float) -> void:
		_step_common(delta)
		if _shy_cd > 0.0:
			_shy_cd = maxf(0.0, _shy_cd - delta)
		if not _completed and not _dragging and not reduced_motion:
			_tile_pos = _tile_pos.lerp(_tile_home, clampf(delta * 4.5, 0.0, 1.0))
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if _completed:
			return
		var tile_rect := Rect2(_tile_pos, _tile_size)
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed and tile_rect.grow(10.0).has_point(mb.position):
					if tap_replace_drag:
						_snap_home()
						accept_event()
						return
					_dragging = true
					_drag_offset = mb.position - _tile_pos
					accept_event()
				elif not mb.pressed and _dragging:
					_dragging = false
					var center: Vector2 = _tile_pos + _tile_size * 0.5
					if center.distance_to(_slot_rect.get_center()) <= 78.0:
						_snap_home()
					else:
						if reduced_motion:
							_tile_pos = _tile_home
						stroke_cancelled.emit(card_id, stamp_tag)
					queue_redraw()
					accept_event()
		elif event is InputEventMouseMotion:
			var mm: InputEventMouseMotion = event as InputEventMouseMotion
			if _dragging:
				_tile_pos = Vector2(
					clampf(mm.position.x - _drag_offset.x, 12.0, size.x - _tile_size.x - 12.0),
					clampf(mm.position.y - _drag_offset.y, 10.0, size.y - _tile_size.y - 34.0)
				)
				stroke_progressed.emit(card_id, get_global_transform_with_canvas() * (_tile_pos + _tile_size * 0.5), stamp_tag, false)
				if (_tile_pos + _tile_size * 0.5).distance_to(_slot_rect.get_center()) <= 44.0:
					_dragging = false
					_snap_home()
				queue_redraw()
				accept_event()
			elif not reduced_motion and _shy_cd <= 0.0:
				# Playful tiny shy dodge when approaching fast without holding
				var tcenter: Vector2 = _tile_pos + _tile_size * 0.5
				var dist: float = mm.position.distance_to(tcenter)
				if dist < 58.0 and dist > 26.0 and mm.relative.length() > 14.0:
					var away: Vector2 = (tcenter - mm.position).normalized() * 14.0
					_tile_pos.x = clampf(_tile_pos.x + away.x, 286.0, size.x - _tile_size.x - 12.0)
					_tile_pos.y = clampf(_tile_pos.y + away.y * 0.6, 12.0, 42.0)
					_shy_cd = 0.25
					queue_redraw()

	func _snap_home() -> void:
		_completed = true
		_tile_pos = _slot_rect.position
		_pop_t = 1.0
		card_completed.emit(card_id, verb, get_global_rect().get_center(), stamp_tag)
		queue_redraw()

	func _draw() -> void:
		# Outer warm strip anchor
		var strip_rect := Rect2(Vector2(8.0, 10.0), Vector2(308.0, 92.0))
		_draw_paper_box(strip_rect, _dragging)
		_draw_text_centered("顺手多的，", Vector2(92.0, 56.0), 24, Color(0.24, 0.18, 0.15, 1.0))

		# Target warm slot
		var slot_sb := StyleBoxFlat.new()
		slot_sb.bg_color = Color(0.95, 0.89, 0.78, 0.65)
		slot_sb.border_color = Color(0.84, 0.34, 0.24, 0.78)
		slot_sb.set_border_width_all(2)
		slot_sb.set_corner_radius_all(10)
		draw_style_box(slot_sb, _slot_rect)
		if not _completed:
			_draw_text_centered("拖到这里", _slot_rect.get_center(), 15, Color(0.62, 0.36, 0.28, 0.82))

		# Subtle fading cold decoy below (zero penalty, shows contrast)
		if not _completed:
			_draw_text_centered("不用麻烦", Vector2(380.0, 114.0), 17, Color(0.82, 0.80, 0.76, 0.44))

		# Shy draggable warm tile "谢谢你"
		var tr := Rect2(_tile_pos, _tile_size)
		var tsb := StyleBoxFlat.new()
		tsb.bg_color = Color(0.998, 0.968, 0.902, 0.99)
		tsb.border_color = Color(0.85, 0.28, 0.22, 0.92) if (_dragging or _completed) else Color(0.76, 0.48, 0.34, 0.86)
		tsb.set_border_width_all(2)
		tsb.set_corner_radius_all(12)
		draw_rect(Rect2(tr.position + Vector2(0.0, 5.0), tr.size), Color(0.14, 0.08, 0.05, 0.22), true)
		draw_style_box(tsb, tr)
		_draw_text_centered("谢谢你", tr.get_center(), 25, Color(0.58, 0.18, 0.13, 1.0))

		var cap: String = "轻轻拖进空位，接住这份好意" if not _completed else "接住了这份暖 ♥"
		_draw_hint_pill(cap, Vector2(210.0, 128.0), 16)


class HoldCutCard extends BaseSpecialCard:
	## Regenerating pressure sentence: cutting symptom "不够懂事" makes it regrow in 1.4s!
	## Cutting the root qualifier "你总是" snaps the root and reveals "我有自己的步调".
	var _root_rect := Rect2(Vector2(24.0, 16.0), Vector2(150.0, 68.0))
	var _sym_rect := Rect2(Vector2(198.0, 16.0), Vector2(186.0, 68.0))
	var _dragging_root: bool = false
	var _root_progress: float = 0.0
	var _drag_min_x: float = 0.0
	var _drag_max_x: float = 0.0
	var _symptom_fade: float = 0.0
	var _regen_timer: float = 0.0
	var _hint_msg: String = "先试试划掉刺耳的话"
	var _regrew_once: bool = false
	var _shake_t: float = 0.0
	var _root_points: PackedVector2Array = PackedVector2Array()

	func _ready() -> void:
		size = Vector2(408.0, 132.0)
		custom_minimum_size = size
		pivot_offset = size * 0.5

	func get_symptom_center_screen() -> Vector2:
		return get_global_rect().position + _sym_rect.get_center()

	func get_root_drag_endpoints_screen() -> Dictionary:
		var g: Rect2 = get_global_rect()
		var y: float = g.position.y + _root_rect.get_center().y
		return {
			"start": Vector2(g.position.x + _root_rect.position.x + 12.0, y),
			"end": Vector2(g.position.x + _root_rect.end.x - 10.0, y),
		}

	func has_regrown_once() -> bool:
		return _regrew_once

	func _process(delta: float) -> void:
		_step_common(delta)
		if _shake_t > 0.0:
			_shake_t = maxf(0.0, _shake_t - delta * 4.5)
			queue_redraw()
		if _regen_timer > 0.0 and not _completed:
			_regen_timer -= delta
			_symptom_fade = clampf(_regen_timer / 1.4, 0.0, 1.0)
			if _regen_timer <= 0.0:
				_symptom_fade = 0.0
				_shake_t = 1.0
				_regrew_once = true
				_hint_msg = "根没断，它又长回来了 → 划断「你总是」"
				sub_feedback.emit("symptom_regrew")
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if _completed:
			return
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					if _sym_rect.has_point(mb.position):
						_symptom_fade = 1.0
						_regen_timer = 1.4
						_hint_msg = "好像剪了表层……"
						queue_redraw()
						accept_event()
						return
					if _root_rect.grow(10.0).has_point(mb.position):
						if tap_replace_drag:
							_cut_root()
							accept_event()
							return
						_dragging_root = true
						_drag_min_x = mb.position.x
						_drag_max_x = mb.position.x
						_root_progress = 0.0
						_root_points.clear()
						_root_points.append(mb.position)
						accept_event()
				elif _dragging_root:
					_dragging_root = false
					if _root_progress >= 0.55:
						_cut_root()
					else:
						_root_points.clear()
						_root_progress = 0.0
						stroke_cancelled.emit(card_id, stamp_tag)
					queue_redraw()
					accept_event()
		elif event is InputEventMouseMotion and _dragging_root:
			var mm: InputEventMouseMotion = event as InputEventMouseMotion
			_drag_min_x = minf(_drag_min_x, mm.position.x)
			_drag_max_x = maxf(_drag_max_x, mm.position.x)
			_root_progress = clampf((_drag_max_x - _drag_min_x) / maxf(76.0, _root_rect.size.x - 24.0), 0.0, 1.0)
			_root_points.append(Vector2(clampf(mm.position.x, _root_rect.position.x, _root_rect.end.x), clampf(mm.position.y, _root_rect.position.y + 8.0, _root_rect.end.y - 8.0)))
			stroke_progressed.emit(card_id, get_global_transform_with_canvas() * mm.position, stamp_tag, true)
			if _root_progress >= 0.90:
				_dragging_root = false
				_cut_root()
			queue_redraw()
			accept_event()

	func _cut_root() -> void:
		_completed = true
		_pop_t = 1.0
		_hint_msg = "根断了，终于可以按自己的步调呼吸 ♥"
		card_completed.emit(card_id, verb, get_global_rect().get_center(), stamp_tag)
		queue_redraw()

	func _draw() -> void:
		if not _completed:
			# Root-to-symptom dark crimson vein
			var vein_col := Color(0.60, 0.24, 0.24, 0.78)
			draw_line(Vector2(_root_rect.end.x - 2.0, 50.0), Vector2(_sym_rect.position.x + 2.0, 50.0), vein_col, 4.0, true)

			# Root qualifier tag (crimson-slate accent to subtly cue "the root")
			var rsb := StyleBoxFlat.new()
			rsb.bg_color = Color(0.95, 0.89, 0.87, 0.97)
			rsb.border_color = Color(0.76, 0.22, 0.20, 0.90)
			rsb.set_border_width_all(2)
			rsb.set_corner_radius_all(12)
			draw_rect(Rect2(_root_rect.position + Vector2(0.0, 5.0), _root_rect.size), Color(0.14, 0.08, 0.06, 0.22), true)
			draw_style_box(rsb, _root_rect)
			_draw_text_centered("你总是", _root_rect.get_center(), 26, Color(0.54, 0.14, 0.14, 1.0))

			# Symptom tag (fades temporarily, shakes on regrow!)
			var sx: float = sin(_shake_t * PI * 6.0) * 6.0 * _shake_t if not reduced_motion else 0.0
			var sr := Rect2(_sym_rect.position + Vector2(sx, 0.0), _sym_rect.size)
			var s_alpha: float = clampf(1.0 - _symptom_fade * 0.82, 0.18, 1.0)
			var ssb := StyleBoxFlat.new()
			ssb.bg_color = Color(0.976, 0.949, 0.894, 0.95 * s_alpha)
			ssb.border_color = Color(0.55, 0.48, 0.44, 0.72 * s_alpha)
			ssb.set_border_width_all(1)
			ssb.set_corner_radius_all(12)
			draw_style_box(ssb, sr)
			_draw_text_centered("不够懂事", sr.get_center(), 25, Color(0.24, 0.19, 0.17, s_alpha))

			if _root_points.size() >= 2:
				draw_polyline(_root_points, Color(0.84, 0.16, 0.16, 0.94), 6.0, true)
		else:
			var done_rect := Rect2(Vector2(28.0, 14.0), Vector2(size.x - 56.0, 74.0))
			_draw_paper_box(done_rect, false)
			_draw_text_centered("我有自己的步调", done_rect.get_center(), 29, Color(0.58, 0.18, 0.13, 1.0))

		_draw_hint_pill(_hint_msg, Vector2(size.x * 0.5, 114.0), 16)


class WaxSealCard extends BaseSpecialCard:
	## Hold 0.85s to press the 54-heart seal onto the morning note.
	const HOLD_SEC: float = 0.85
	var _holding: bool = false
	var _hold_t: float = 0.0

	func _ready() -> void:
		size = Vector2(260.0, 210.0)
		custom_minimum_size = size
		pivot_offset = size * 0.5

	func get_seal_center_screen() -> Vector2:
		return get_global_rect().position + Vector2(size.x * 0.5, 92.0)

	func _process(delta: float) -> void:
		_step_common(delta)
		if _completed:
			return
		if _holding:
			_hold_t = minf(1.0, _hold_t + delta / HOLD_SEC)
			queue_redraw()
			if _hold_t >= 1.0:
				_holding = false
				_completed = true
				_pop_t = 1.0
				card_completed.emit(card_id, verb, get_seal_center_screen(), stamp_tag)
				queue_redraw()
		elif _hold_t > 0.0:
			_hold_t = maxf(0.0, _hold_t - delta * 2.2)
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if _completed:
			return
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					if tap_replace_drag:
						_completed = true
						_hold_t = 1.0
						_pop_t = 1.0
						card_completed.emit(card_id, verb, get_seal_center_screen(), stamp_tag)
						queue_redraw()
						accept_event()
						return
					_holding = true
					stroke_progressed.emit(card_id, get_seal_center_screen(), stamp_tag, true)
					accept_event()
				elif _holding:
					_holding = false
					if _hold_t < 1.0:
						stroke_cancelled.emit(card_id, stamp_tag)
					accept_event()

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, 92.0)
		var base_r: float = 62.0 + (sin(_time * 2.4) * 2.5 if (not _completed and not reduced_motion) else 0.0)
		# Warm dark shadow ring so the seal pops crisply against bright sunlit windows
		draw_circle(c + Vector2(0.0, 6.0), base_r + 6.0, Color(0.18, 0.11, 0.08, 0.30))
		draw_circle(c, base_r + 12.0, Color(0.98, 0.76, 0.50, 0.24 + _hold_t * 0.26))
		# Cream wax disc base with bold terracotta rim
		draw_circle(c, base_r, Color(0.976, 0.942, 0.880, 0.98))
		if _hold_t > 0.01 and not _completed:
			draw_arc(c, base_r + 4.0, -PI * 0.5, -PI * 0.5 + TAU * _hold_t, 48, Color(0.76, 0.20, 0.16, 0.96), 8.0, true)
		else:
			draw_arc(c, base_r, 0.0, TAU, 48, Color(0.74, 0.24, 0.18, 0.88), 4.0, true)

		if _completed:
			draw_circle(c, base_r - 4.0, Color(0.74, 0.20, 0.16, 0.98))
			draw_arc(c, base_r - 13.0, 0.0, TAU, 48, Color(0.98, 0.82, 0.58, 0.84), 2.5, true)
			_draw_text_centered("早安", c, 30, Color(1.0, 0.95, 0.88, 1.0))
			_draw_hint_pill("已盖章封存 ♥", Vector2(c.x, 184.0), 16)
		else:
			_draw_text_centered("♥", c - Vector2(0.0, 12.0), 36, Color(0.74, 0.19, 0.16, 0.96))
			_draw_text_centered("封存早安", c + Vector2(0.0, 22.0), 17, Color(0.30, 0.15, 0.12, 0.98))
			_draw_hint_pill("长按盖下火漆印", Vector2(c.x, 184.0), 16)
