class_name FusionWordCard
extends Control

## Tactile Warm-Paper Word Strip using Logical Subtraction Editing:
## renders a single natural sentence [harsh_text][warm_text] (e.g. "淋雨算了，别" + "撑开伞").
## Dragging the 3D red heart-pen across the prefix leaves crimson brush ink + heart stamps
## that dissolve TOGETHER with the crossed-out clause while the surviving truth glides cleanly
## to center with a subtle 35ms squash-pop — zero words appearing out of thin air.

signal stroke_started(card_id: String, verb: int)
signal stroke_progressed(card_id: String, screen_pos: Vector2, tag: int, should_stamp: bool)
signal stroke_cancelled(card_id: String, tag: int)
signal stroke_path_recorded(card_id: String, norm_points: PackedVector2Array)
signal card_completed(card_id: String, verb: int, screen_center: Vector2, tag: int)
signal hover_changed(card_id: String, hovered: bool, verb: int)

const CARD_SIZE: Vector2 = Vector2(360.0, 98.0)
const STRIKE_COMPLETE_RATIO: float = 0.50
const STAMP_SPACING_PX: float = 28.0

const COLOR_PAPER: Color = Color(0.976, 0.949, 0.894, 0.95)
const COLOR_PAPER_WARM: Color = Color(0.996, 0.974, 0.916, 0.98)
const COLOR_BORDER: Color = Color(0.600, 0.490, 0.388, 0.72)
const COLOR_BORDER_ACTIVE: Color = Color(0.840, 0.280, 0.240, 0.88)
const COLOR_INK_DARK: Color = Color(0.240, 0.188, 0.158, 0.92)
const COLOR_INK_WARM: Color = Color(0.580, 0.176, 0.138, 1.0)
const COLOR_STRIKE_RED: Color = Color(0.820, 0.180, 0.160, 0.92)
const COLOR_GUIDE_ROSE: Color = Color(0.820, 0.340, 0.300, 0.52)

var card_id: String = ""
var verb: int = FusionTypes.VerbKind.STRIKE
var harsh_text: String = ""
var warm_text: String = ""
var hint_text: String = ""
var sfx_id: String = "sfx_paper_rustle"
var stamp_tag: int = 1
var is_primary_focus: bool = false
var anxious_jitter: bool = false
var tap_replace_drag: bool = false
var reduced_motion: bool = false

var _completed: bool = false
var _dragging: bool = false
var _hovered: bool = false
var _drag_min_x: float = 0.0
var _drag_max_x: float = 0.0
var _drag_coverage: float = 0.0
var _stroke_points: PackedVector2Array = PackedVector2Array()
var _last_stamp_pos: Vector2 = Vector2(-999.0, -999.0)
var _reveal_t: float = 0.0
var _pop_t: float = 0.0
var _time: float = 0.0
var _hover_lift: float = 0.0
var _prefix_width: float = 196.0
var _warm_width: float = 112.0

var _font: Font = null
var _harsh_label: Label = null
var _warm_label: Label = null
var _hint_label: Label = null
var _base_pos: Vector2 = Vector2.ZERO
var _has_base_pos: bool = false


func _ready() -> void:
	custom_minimum_size = CARD_SIZE
	size = CARD_SIZE
	pivot_offset = CARD_SIZE * 0.5
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if ResourceLoader.exists(FusionTypes.FONT_PATH):
		_font = load(FusionTypes.FONT_PATH) as Font
	_build_labels()
	if not mouse_entered.is_connected(_on_mouse_entered):
		mouse_entered.connect(_on_mouse_entered)
	if not mouse_exited.is_connected(_on_mouse_exited):
		mouse_exited.connect(_on_mouse_exited)
	_base_pos = position
	_has_base_pos = true


func configure(def: Dictionary, tag: int, primary: bool = false) -> void:
	card_id = String(def.get("id", "card"))
	verb = int(def.get("verb", FusionTypes.VerbKind.STRIKE))
	harsh_text = String(def.get("harsh_text", ""))
	warm_text = String(def.get("warm_text", ""))
	hint_text = String(def.get("hint_text", "划掉前半句"))
	sfx_id = String(def.get("sfx", "sfx_paper_rustle"))
	stamp_tag = tag
	is_primary_focus = primary
	_recompute_clause_widths()
	reset_card()


func set_anchor_center(center_px: Vector2) -> void:
	_base_pos = center_px - CARD_SIZE * 0.5
	position = _base_pos
	_has_base_pos = true


func reset_card() -> void:
	_completed = false
	_dragging = false
	_drag_coverage = 0.0
	_drag_min_x = 0.0
	_drag_max_x = 0.0
	_stroke_points.clear()
	_last_stamp_pos = Vector2(-999.0, -999.0)
	_reveal_t = 0.0
	_pop_t = 0.0
	scale = Vector2.ONE
	_sync_labels()
	queue_redraw()


func is_completed() -> bool:
	return _completed


func get_drag_coverage() -> float:
	return _drag_coverage


func get_strike_drag_endpoints_screen() -> Dictionary:
	var g: Rect2 = get_global_rect()
	var y: float = g.position.y + g.size.y * 0.41
	var total_w: float = _prefix_width + _warm_width
	var start_x: float = g.position.x + (size.x - total_w) * 0.5 + 8.0
	var end_x: float = start_x + maxf(96.0, _prefix_width - 10.0)
	return {"start": Vector2(start_x, y), "end": Vector2(end_x, y)}


func _recompute_clause_widths() -> void:
	var fs: int = 25
	if _font != null:
		_prefix_width = _font.get_string_size(harsh_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 6.0
		_warm_width = _font.get_string_size(warm_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 8.0
	else:
		_prefix_width = float(harsh_text.length()) * 25.0
		_warm_width = float(warm_text.length()) * 25.0


func _build_labels() -> void:
	_harsh_label = _make_label("HarshLabel", COLOR_INK_DARK, 25)
	_warm_label = _make_label("WarmLabel", COLOR_INK_WARM, 25)
	_hint_label = _make_label("HintLabel", Color(0.55, 0.34, 0.28, 0.88), 15)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.position = Vector2(12.0, CARD_SIZE.y - 30.0)
	_hint_label.size = Vector2(CARD_SIZE.x - 24.0, 24.0)
	add_child(_harsh_label)
	add_child(_warm_label)
	add_child(_hint_label)
	_sync_labels()


func _make_label(nm: String, col: Color, fsize: int) -> Label:
	var lbl: Label = Label.new()
	lbl.name = nm
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_font_size_override("font_size", fsize)
	if _font != null:
		lbl.add_theme_font_override("font", _font)
	return lbl


func _sync_labels() -> void:
	if _harsh_label == null:
		return
	var total_w: float = _prefix_width + _warm_width
	var start_x: float = (size.x - total_w) * 0.5
	var center_warm_x: float = (size.x - _warm_width) * 0.5
	var ease_t: float = 1.0 - pow(1.0 - _reveal_t, 3.0)

	_harsh_label.text = harsh_text
	_harsh_label.position = Vector2(start_x - ease_t * 18.0, 14.0)
	_harsh_label.size = Vector2(_prefix_width + 8.0, 50.0)
	_harsh_label.modulate.a = clampf(1.0 - _reveal_t * 1.45, 0.0, 1.0)

	_warm_label.text = warm_text
	_warm_label.position = Vector2(lerpf(start_x + _prefix_width, center_warm_x, ease_t), 14.0)
	_warm_label.size = Vector2(_warm_width + 24.0, 50.0)
	var warm_scale_col: Color = Color(0.28, 0.21, 0.17, 1.0).lerp(COLOR_INK_WARM, ease_t)
	_warm_label.add_theme_color_override("font_color", warm_scale_col)
	_warm_label.add_theme_font_size_override("font_size", int(round(lerpf(25.0, 30.0, ease_t))))
	if _completed and _reveal_t >= 0.99:
		_warm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_warm_label.position.x = 12.0
		_warm_label.size.x = CARD_SIZE.x - 24.0
	else:
		_warm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	_hint_label.text = (hint_text + " →") if not _completed else "已留下 ♥"
	_hint_label.modulate.a = 0.88 if not _completed else 0.78


func _process(delta: float) -> void:
	_time += delta
	var target_lift: float = (-6.0 if (_hovered and not _completed) else 0.0)
	if is_primary_focus and not _completed and not _dragging and not reduced_motion:
		target_lift += sin(_time * 2.5) * 2.2
	_hover_lift = lerpf(_hover_lift, target_lift, clampf(delta * 10.0, 0.0, 1.0))
	if _has_base_pos:
		var jx: float = (sin(_time * 28.0) * 2.4 if (anxious_jitter and not _completed and not _dragging and not reduced_motion) else 0.0)
		position.x = _base_pos.x + jx
		position.y = _base_pos.y + _hover_lift

	if _pop_t > 0.0:
		_pop_t = maxf(0.0, _pop_t - delta * 6.5)
		var pulse: float = sin(_pop_t * PI) * (0.02 if reduced_motion else 0.055)
		scale = Vector2(1.0 + pulse, 1.0 - pulse * 0.6)
	elif scale != Vector2.ONE:
		scale = Vector2.ONE

	if _completed and _reveal_t < 1.0:
		_reveal_t = minf(1.0, _reveal_t + delta * (4.0 if reduced_motion else 2.5))
		_sync_labels()
		queue_redraw()
	elif not _completed and is_primary_focus and not reduced_motion:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if _completed:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if tap_replace_drag:
					_complete_now()
					accept_event()
					return
				var total_w: float = _prefix_width + _warm_width
				var px0: float = (size.x - total_w) * 0.5
				var px1: float = px0 + _prefix_width
				var start_cx: float = clampf(mb.position.x, px0, px1)
				_dragging = true
				_stroke_points.clear()
				_drag_min_x = start_cx
				_drag_max_x = start_cx
				_drag_coverage = 0.0
				_last_stamp_pos = Vector2(-999.0, -999.0)
				_append_stroke_point(mb.position)
				stroke_started.emit(card_id, verb)
				accept_event()
			elif _dragging:
				_dragging = false
				if _drag_coverage >= STRIKE_COMPLETE_RATIO:
					_complete_now()
				else:
					_stroke_points.clear()
					_drag_coverage = 0.0
					stroke_cancelled.emit(card_id, stamp_tag)
					queue_redraw()
				accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var total_w: float = _prefix_width + _warm_width
		var px0: float = (size.x - total_w) * 0.5
		var px1: float = px0 + _prefix_width
		var cx: float = clampf(mm.position.x, px0, px1)
		_drag_min_x = minf(_drag_min_x, cx)
		_drag_max_x = maxf(_drag_max_x, cx)
		var span: float = maxf(0.0, _drag_max_x - _drag_min_x)
		_drag_coverage = clampf(span / maxf(76.0, _prefix_width - 12.0), 0.0, 1.0)
		_append_stroke_point(mm.position)
		if _drag_coverage >= 0.94:
			_dragging = false
			_complete_now()
		else:
			queue_redraw()
		accept_event()


func _append_stroke_point(local_pos: Vector2) -> void:
	var clamped: Vector2 = Vector2(clampf(local_pos.x, 16.0, size.x - 16.0), clampf(local_pos.y, 18.0, size.y - 34.0))
	_stroke_points.append(clamped)
	var global_pt: Vector2 = get_global_transform_with_canvas() * clamped
	var should_stamp: bool = _last_stamp_pos.distance_to(clamped) >= STAMP_SPACING_PX
	if should_stamp:
		_last_stamp_pos = clamped
	stroke_progressed.emit(card_id, global_pt, stamp_tag, should_stamp)


func _complete_now() -> void:
	if _completed:
		return
	_completed = true
	_drag_coverage = 1.0
	_pop_t = 1.0
	if _stroke_points.size() >= 2:
		var norm_pts: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in _stroke_points:
			norm_pts.append(Vector2(clampf(p.x / maxf(1.0, size.x), 0.0, 1.0), clampf(p.y / maxf(1.0, size.y), 0.0, 1.0)))
		stroke_path_recorded.emit(card_id, norm_pts)
	_sync_labels()
	card_completed.emit(card_id, verb, get_global_rect().get_center(), stamp_tag)
	queue_redraw()


func _on_mouse_entered() -> void:
	_hovered = true
	hover_changed.emit(card_id, true, verb)
	queue_redraw()


func _on_mouse_exited() -> void:
	_hovered = false
	hover_changed.emit(card_id, false, verb)
	queue_redraw()


func _draw() -> void:
	var rect: Rect2 = Rect2(Vector2.ZERO, size)
	draw_rect(Rect2(Vector2(0.0, 6.0), size), Color(0.14, 0.09, 0.06, 0.24), true)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = COLOR_PAPER_WARM if (_completed or _hovered) else COLOR_PAPER
	sb.border_color = COLOR_BORDER_ACTIVE if ((_hovered or _dragging) and not _completed) else COLOR_BORDER
	sb.set_border_width_all(2 if (_dragging or is_primary_focus) and not _completed else 1)
	sb.set_corner_radius_all(12)
	draw_style_box(sb, rect)

	var accent_col: Color = Color(0.86, 0.30, 0.24, 0.72) if _completed else Color(0.82, 0.56, 0.38, 0.36)
	draw_line(Vector2(24.0, 10.0), Vector2(size.x - 24.0, 10.0), accent_col, 2.0, true)

	# Subtle leader dot pointing down toward the painted object in the watercolor plate
	draw_line(Vector2(size.x * 0.5, size.y), Vector2(size.x * 0.5, size.y + 14.0), Color(0.95, 0.88, 0.76, 0.55), 1.5, true)
	draw_circle(Vector2(size.x * 0.5, size.y + 15.0), 3.0, Color(0.92, 0.44, 0.36, 0.75))

	# Gentle animated strike guide strictly across the harsh prefix zone only!
	if not _completed and not _dragging:
		var total_w: float = _prefix_width + _warm_width
		var gx0: float = (size.x - total_w) * 0.5 + 4.0
		var gx1: float = gx0 + maxf(64.0, _prefix_width - 10.0)
		var gy: float = size.y * 0.41
		var guide_a: float = 0.62 if is_primary_focus else 0.30
		draw_line(Vector2(gx0, gy), Vector2(gx1, gy), Color(COLOR_GUIDE_ROSE.r, COLOR_GUIDE_ROSE.g, COLOR_GUIDE_ROSE.b, guide_a), 2.0, true)
		if is_primary_focus and not reduced_motion:
			var phase: float = fmod(_time * 0.65, 1.0)
			draw_circle(Vector2(lerpf(gx0, gx1, phase), gy), 4.5, Color(0.86, 0.24, 0.22, 0.82))

	if _stroke_points.size() >= 2:
		var alpha: float = clampf(1.0 - _reveal_t * 1.55, 0.0, 1.0)
		if alpha > 0.02:
			draw_polyline(_stroke_points, Color(COLOR_STRIKE_RED.r, COLOR_STRIKE_RED.g, COLOR_STRIKE_RED.b, COLOR_STRIKE_RED.a * alpha), 6.5, true)
