class_name CondensationPainter
extends Node

## Maintains a live R8 ImageTexture condensation wipe mask (`1.0` = fog, `0.0` = wiped clear)
## compatible with `res://shaders/condensation_wipe.gdshader` (`uniform sampler2D wipe_mask`).
## GPU texture upload happens ONLY when strokes or throttled refog mutate pixels (never per idle frame).

signal wipe_progress_changed(cleared_ratio: float, normalized_progress: float)
signal wipe_threshold_reached(cleared_ratio: float)
signal mask_updated(texture: ImageTexture)

const DEFAULT_UNIFORM_NAME: StringName = &"wipe_mask"
const REFOG_UPLOAD_INTERVAL_SEC: float = 0.125 # ~8 Hz max during slow refog
const SELF_TEACH_SLIT_DURATION_SEC: float = 0.85

@export var mask_size: Vector2i = Vector2i(512, 288)
@export var reference_viewport_size: Vector2 = Vector2(1280.0, 720.0)
@export_range(8.0, 96.0, 1.0) var brush_radius_px: float = 28.0
@export_range(0.1, 1.0, 0.05) var brush_strength: float = 0.88
@export_range(0.01, 0.95, 0.01) var target_clear_ratio: float = 0.08
@export_range(16.0, 640.0, 4.0) var target_wipe_distance_px: float = 96.0
@export var refog_enabled: bool = false
@export_range(4.0, 60.0, 1.0) var refog_delay_sec: float = 24.0
@export_range(0.005, 0.25, 0.005) var refog_rate_per_sec: float = 0.035
@export var reduced_motion: bool = false

var _initialized: bool = false
var _bytes: PackedByteArray = PackedByteArray()
var _mask_image: Image = null
var _mask_texture: ImageTexture = null
var _bound_material: ShaderMaterial = null
var _bound_uniform: StringName = DEFAULT_UNIFORM_NAME

var _max_fog_sum: int = 1
var _fog_sum: int = 1
var _baseline_cleared_ratio: float = 0.0
var _total_wipe_distance_px: float = 0.0
var _threshold_emitted: bool = false
var _dirty: bool = false
var _idle_since_wipe_sec: float = 0.0
var _refog_accum_sec: float = 0.0
var _refog_byte_carry: float = 0.0

var _slit_active: bool = false
var _slit_elapsed_sec: float = 0.0
var _slit_saved_indices: PackedInt32Array = PackedInt32Array()
var _slit_saved_values: PackedByteArray = PackedByteArray()


func _ready() -> void:
	ensure_initialized()


func _process(delta: float) -> void:
	if not _initialized:
		return
	if _slit_active:
		_step_self_teach_slit(delta)
	if refog_enabled and not reduced_motion:
		step_refog(delta)


func _exit_tree() -> void:
	prepare_shutdown()


func ensure_initialized() -> void:
	if _initialized:
		return
	initialize(mask_size, false)


func initialize(size: Vector2i = Vector2i(512, 288), with_old_trace: bool = false) -> void:
	var clamped_w: int = clampi(size.x, 32, 1024)
	var clamped_h: int = clampi(size.y, 32, 1024)
	mask_size = Vector2i(clamped_w, clamped_h)
	var pixel_count: int = clamped_w * clamped_h
	_bytes = PackedByteArray()
	_bytes.resize(pixel_count)
	_bytes.fill(255)
	_max_fog_sum = maxi(1, pixel_count * 255)
	_fog_sum = _max_fog_sum
	_baseline_cleared_ratio = 0.0
	_total_wipe_distance_px = 0.0
	_threshold_emitted = false
	_idle_since_wipe_sec = 0.0
	_refog_accum_sec = 0.0
	_refog_byte_carry = 0.0
	_slit_active = false
	_slit_saved_indices.clear()
	_slit_saved_values.clear()

	_mask_image = Image.create_from_data(clamped_w, clamped_h, false, Image.FORMAT_R8, _bytes)
	_mask_texture = ImageTexture.create_from_image(_mask_image)
	_initialized = true
	_dirty = false

	if with_old_trace:
		add_preexisting_trace()
	_apply_bound_texture()


func bind_canvas_item(item: CanvasItem, uniform_name: StringName = DEFAULT_UNIFORM_NAME) -> void:
	ensure_initialized()
	if item == null:
		return
	if item.material is ShaderMaterial:
		bind_material(item.material as ShaderMaterial, uniform_name)


func bind_material(material: ShaderMaterial, uniform_name: StringName = DEFAULT_UNIFORM_NAME) -> void:
	ensure_initialized()
	_bound_material = material
	_bound_uniform = uniform_name if uniform_name != &"" else DEFAULT_UNIFORM_NAME
	_apply_bound_texture()


func set_reduced_motion(enabled: bool) -> void:
	reduced_motion = enabled
	if _slit_active and enabled:
		_restore_self_teach_slit()
	if _bound_material != null:
		_bound_material.set_shader_parameter(&"reduced_motion", enabled)


func reset_fog(with_old_trace: bool = false) -> void:
	ensure_initialized()
	_slit_active = false
	_slit_saved_indices.clear()
	_slit_saved_values.clear()
	_bytes.fill(255)
	_fog_sum = _max_fog_sum
	_baseline_cleared_ratio = 0.0
	_total_wipe_distance_px = 0.0
	_threshold_emitted = false
	_idle_since_wipe_sec = 0.0
	_refog_accum_sec = 0.0
	_refog_byte_carry = 0.0
	_dirty = true
	if with_old_trace:
		add_preexisting_trace()
	else:
		flush_texture()
	wipe_progress_changed.emit(0.0, 0.0)


## Seeds a subtle older wipe streak on the right side of the glass (per art/05 §2.3)
## without granting premature completion progress.
func add_preexisting_trace() -> void:
	ensure_initialized()
	var prev_dist: float = _total_wipe_distance_px
	_stamp_stroke_uv_internal(Vector2(0.70, 0.34), Vector2(0.75, 0.56), 16.0, 0.38)
	_total_wipe_distance_px = prev_dist
	_baseline_cleared_ratio = _raw_cleared_ratio()
	flush_texture()


## Paints a single soft radial clear dab in normalized UV space [0..1]. Returns normalized progress.
func paint_uv(uv: Vector2, radius_px: float = -1.0, strength: float = -1.0) -> float:
	return paint_stroke_uv(uv, uv, radius_px, strength)


## Paints a continuous interpolated clear stroke between two UV points. Flushes texture once if mutated.
func paint_stroke_uv(from_uv: Vector2, to_uv: Vector2, radius_px: float = -1.0, strength: float = -1.0) -> float:
	ensure_initialized()
	if _slit_active:
		_restore_self_teach_slit()
	_idle_since_wipe_sec = 0.0
	_refog_accum_sec = 0.0

	var use_radius: float = radius_px if radius_px > 0.0 else brush_radius_px
	var use_strength: float = clampf(strength if strength > 0.0 else brush_strength, 0.05, 1.0)

	var changed: bool = _stamp_stroke_uv_internal(from_uv, to_uv, use_radius, use_strength)
	var delta_px: Vector2 = Vector2(
		(to_uv.x - from_uv.x) * reference_viewport_size.x,
		(to_uv.y - from_uv.y) * reference_viewport_size.y
	)
	var step_len: float = delta_px.length()
	if step_len > 0.001:
		_total_wipe_distance_px += step_len

	if changed:
		flush_texture()
		_emit_progress_signals()
	return get_progress()


## Converts two local coordinates inside `surface_rect` to UV and paints the stroke.
func paint_stroke_in_rect(
	from_local: Vector2,
	to_local: Vector2,
	surface_rect: Rect2,
	radius_px: float = -1.0,
	strength: float = -1.0
) -> float:
	ensure_initialized()
	if surface_rect.size.x <= 1.0 or surface_rect.size.y <= 1.0:
		return get_progress()
	var from_uv: Vector2 = Vector2(
		clampf((from_local.x - surface_rect.position.x) / surface_rect.size.x, 0.0, 1.0),
		clampf((from_local.y - surface_rect.position.y) / surface_rect.size.y, 0.0, 1.0)
	)
	var to_uv: Vector2 = Vector2(
		clampf((to_local.x - surface_rect.position.x) / surface_rect.size.x, 0.0, 1.0),
		clampf((to_local.y - surface_rect.position.y) / surface_rect.size.y, 0.0, 1.0)
	)
	var use_radius: float = radius_px if radius_px > 0.0 else brush_radius_px
	var use_strength: float = clampf(strength if strength > 0.0 else brush_strength, 0.05, 1.0)
	if _slit_active:
		_restore_self_teach_slit()
	_idle_since_wipe_sec = 0.0
	_refog_accum_sec = 0.0

	var changed: bool = _stamp_stroke_uv_internal(from_uv, to_uv, use_radius, use_strength)
	var local_dist: float = from_local.distance_to(to_local)
	if local_dist > 0.001:
		_total_wipe_distance_px += local_dist
	if changed:
		flush_texture()
		_emit_progress_signals()
	return get_progress()


## Accessibility parity (`tap_replace_drag = true`): paints a single natural curved hand swipe
## across the glass so tap-to-wipe produces the exact same cleared arc and completion signal.
func apply_tap_clear_arc(center_uv: Vector2 = Vector2(0.5, 0.48)) -> float:
	ensure_initialized()
	if _slit_active:
		_restore_self_teach_slit()
	_idle_since_wipe_sec = 0.0
	var cx: float = clampf(center_uv.x, 0.2, 0.8)
	var cy: float = clampf(center_uv.y, 0.2, 0.8)
	var pts: Array[Vector2] = [
		Vector2(clampf(cx - 0.16, 0.05, 0.95), clampf(cy + 0.06, 0.05, 0.95)),
		Vector2(clampf(cx - 0.05, 0.05, 0.95), clampf(cy - 0.05, 0.05, 0.95)),
		Vector2(clampf(cx + 0.08, 0.05, 0.95), clampf(cy - 0.03, 0.05, 0.95)),
		Vector2(clampf(cx + 0.17, 0.05, 0.95), clampf(cy + 0.04, 0.05, 0.95)),
	]
	var changed: bool = false
	for i: int in range(pts.size() - 1):
		if _stamp_stroke_uv_internal(pts[i], pts[i + 1], brush_radius_px * 1.25, 0.92):
			changed = true
	_total_wipe_distance_px = maxf(_total_wipe_distance_px, target_wipe_distance_px)
	if changed:
		flush_texture()
	_emit_progress_signals()
	return get_progress()


## 1-second diegetic self-teaching slit (art/05 §2.3): gently parts an 18 px vertical slit
## for ~0.85 s then heals it back without overwriting player wipes. Zero text.
func play_self_teach_slit() -> void:
	ensure_initialized()
	if reduced_motion or _total_wipe_distance_px > 2.0 or _slit_active:
		return
	_slit_saved_indices.clear()
	_slit_saved_values.clear()
	var w: int = mask_size.x
	var h: int = mask_size.y
	var cx: int = int(roundf(float(w) * 0.52))
	var half_w: int = maxi(2, int(roundf(9.0 / maxf(reference_viewport_size.x, 1.0) * float(w))))
	var y_start: int = int(roundf(float(h) * 0.32))
	var y_end: int = int(roundf(float(h) * 0.62))
	for y: int in range(y_start, y_end):
		var ty: float = float(y - y_start) / maxf(float(y_end - y_start), 1.0)
		var env_y: float = sin(ty * PI)
		for x: int in range(maxi(0, cx - half_w), mini(w, cx + half_w + 1)):
			var dx: float = absf(float(x - cx)) / maxf(float(half_w), 1.0)
			var falloff: float = (1.0 - dx * dx) * env_y
			if falloff <= 0.05:
				continue
			var idx: int = y * w + x
			var old_val: int = _bytes[idx]
			_slit_saved_indices.append(idx)
			_slit_saved_values.append(old_val)
			var new_val: int = clampi(old_val - int(roundf(165.0 * falloff)), 0, 255)
			if new_val != old_val:
				_bytes[idx] = new_val
				_dirty = true
	if _dirty:
		_slit_active = true
		_slit_elapsed_sec = 0.0
		flush_texture()


## Throttled slow refog after `refog_delay_sec` of inactivity. Never uploads when fully fogged.
func step_refog(delta_sec: float) -> void:
	ensure_initialized()
	if delta_sec <= 0.0 or _fog_sum >= _max_fog_sum:
		return
	_idle_since_wipe_sec += delta_sec
	if _idle_since_wipe_sec < refog_delay_sec:
		return
	_refog_accum_sec += delta_sec
	if _refog_accum_sec < REFOG_UPLOAD_INTERVAL_SEC:
		return
	var step_sec: float = _refog_accum_sec
	_refog_accum_sec = 0.0
	_refog_byte_carry += refog_rate_per_sec * 255.0 * step_sec
	var add_step: int = int(floorf(_refog_byte_carry))
	if add_step <= 0:
		return
	_refog_byte_carry -= float(add_step)
	var mutated: bool = false
	var count: int = _bytes.size()
	for i: int in range(count):
		var v: int = _bytes[i]
		if v < 255:
			var next_v: int = mini(255, v + add_step)
			_bytes[i] = next_v
			_fog_sum += (next_v - v)
			mutated = true
	if mutated:
		_dirty = true
		flush_texture()
		wipe_progress_changed.emit(get_cleared_ratio(), get_progress())


## Uploads `_bytes` into the live `ImageTexture` ONLY when dirty. Returns true iff uploaded.
func flush_texture() -> bool:
	ensure_initialized()
	if not _dirty:
		return false
	_mask_image.set_data(mask_size.x, mask_size.y, false, Image.FORMAT_R8, _bytes)
	_mask_texture.update(_mask_image)
	_dirty = false
	_apply_bound_texture()
	mask_updated.emit(_mask_texture)
	return true


func get_texture() -> ImageTexture:
	ensure_initialized()
	return _mask_texture


func get_mask_image() -> Image:
	ensure_initialized()
	return _mask_image


func get_cleared_ratio() -> float:
	ensure_initialized()
	return clampf(_raw_cleared_ratio() - _baseline_cleared_ratio, 0.0, 1.0)


func get_total_wipe_distance_px() -> float:
	return _total_wipe_distance_px


func get_progress() -> float:
	ensure_initialized()
	var area_prog: float = get_cleared_ratio() / maxf(target_clear_ratio, 0.001)
	var dist_prog: float = _total_wipe_distance_px / maxf(target_wipe_distance_px, 1.0)
	return clampf(maxf(area_prog, dist_prog), 0.0, 1.0)


func is_threshold_reached() -> bool:
	return _threshold_emitted or get_progress() >= 1.0


## Reads fog intensity (`0.0` clear .. `1.0` full fog) at normalized UV for deterministic tests.
func sample_fog_at_uv(uv: Vector2) -> float:
	ensure_initialized()
	var px: int = clampi(int(roundf(clampf(uv.x, 0.0, 1.0) * float(mask_size.x - 1))), 0, mask_size.x - 1)
	var py: int = clampi(int(roundf(clampf(uv.y, 0.0, 1.0) * float(mask_size.y - 1))), 0, mask_size.y - 1)
	return float(_bytes[py * mask_size.x + px]) / 255.0


func prepare_shutdown() -> void:
	if _slit_active:
		_restore_self_teach_slit()
	_bound_material = null
	set_process(false)


func _stamp_stroke_uv_internal(from_uv: Vector2, to_uv: Vector2, radius_px: float, strength: float) -> bool:
	var w: int = mask_size.x
	var h: int = mask_size.y
	var rx: float = maxf(2.0, (radius_px / maxf(reference_viewport_size.x, 1.0)) * float(w))
	var ry: float = maxf(2.0, (radius_px / maxf(reference_viewport_size.y, 1.0)) * float(h))

	var p0: Vector2 = Vector2(clampf(from_uv.x, 0.0, 1.0) * float(w - 1), clampf(from_uv.y, 0.0, 1.0) * float(h - 1))
	var p1: Vector2 = Vector2(clampf(to_uv.x, 0.0, 1.0) * float(w - 1), clampf(to_uv.y, 0.0, 1.0) * float(h - 1))
	var dist_mask_px: float = p0.distance_to(p1)
	var spacing: float = maxf(1.5, minf(rx, ry) * 0.35)
	var steps: int = maxi(1, int(ceilf(dist_mask_px / spacing)))
	var any_changed: bool = false

	for i: int in range(steps + 1):
		var t: float = float(i) / float(steps)
		var c: Vector2 = p0.lerp(p1, t)
		if _stamp_dab(c.x, c.y, rx, ry, strength):
			any_changed = true
	if any_changed:
		_dirty = true
	return any_changed


func _stamp_dab(cx: float, cy: float, rx: float, ry: float, strength: float) -> bool:
	var w: int = mask_size.x
	var h: int = mask_size.y
	var min_x: int = maxi(0, int(floorf(cx - rx)))
	var max_x: int = mini(w - 1, int(ceilf(cx + rx)))
	var min_y: int = maxi(0, int(floorf(cy - ry)))
	var max_y: int = mini(h - 1, int(ceilf(cy + ry)))
	var inv_rx: float = 1.0 / maxf(rx, 0.001)
	var inv_ry: float = 1.0 / maxf(ry, 0.001)
	var mutated: bool = false

	for y: int in range(min_y, max_y + 1):
		var ny: float = (float(y) - cy) * inv_ry
		var ny2: float = ny * ny
		if ny2 >= 1.0:
			continue
		var row_offset: int = y * w
		for x: int in range(min_x, max_x + 1):
			var nx: float = (float(x) - cx) * inv_rx
			var d2: float = nx * nx + ny2
			if d2 >= 1.0:
				continue
			var idx: int = row_offset + x
			var old_val: int = _bytes[idx]
			if old_val == 0:
				continue
			var d: float = sqrt(d2)
			# Smooth cubic feather keeps a wet condensation rim at the brush boundary.
			var falloff: float = 1.0 - d * d * (3.0 - 2.0 * d)
			var delta_byte: int = int(roundf(255.0 * strength * falloff))
			if delta_byte <= 0:
				continue
			var new_val: int = maxi(0, old_val - delta_byte)
			if new_val != old_val:
				_bytes[idx] = new_val
				_fog_sum += (new_val - old_val)
				mutated = true
	return mutated


func _step_self_teach_slit(delta: float) -> void:
	_slit_elapsed_sec += delta
	if _slit_elapsed_sec >= SELF_TEACH_SLIT_DURATION_SEC:
		_restore_self_teach_slit()


func _restore_self_teach_slit() -> void:
	if not _slit_active:
		return
	var count: int = _slit_saved_indices.size()
	for i: int in range(count):
		var idx: int = _slit_saved_indices[i]
		if idx >= 0 and idx < _bytes.size():
			_bytes[idx] = _slit_saved_values[i]
	_slit_active = false
	_slit_saved_indices.clear()
	_slit_saved_values.clear()
	_dirty = true
	flush_texture()


func _raw_cleared_ratio() -> float:
	return clampf(1.0 - float(_fog_sum) / float(_max_fog_sum), 0.0, 1.0)


func _emit_progress_signals() -> void:
	var cleared: float = get_cleared_ratio()
	var prog: float = get_progress()
	wipe_progress_changed.emit(cleared, prog)
	if not _threshold_emitted and prog >= 1.0:
		_threshold_emitted = true
		wipe_threshold_reached.emit(cleared)


func _apply_bound_texture() -> void:
	if _bound_material != null and _mask_texture != null:
		_bound_material.set_shader_parameter(_bound_uniform, _mask_texture)
		_bound_material.set_shader_parameter(&"reduced_motion", reduced_motion)
