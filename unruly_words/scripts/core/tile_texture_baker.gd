class_name TileTextureBaker
extends Node
## Pool of max 2 SubViewports (UPDATE_ONCE). bake() returns a detached ImageTexture.

const MAX_POOL := 2

var _free: Array[SubViewport] = []
var _all: Array[SubViewport] = []
var _waiters: int = 0


func is_rendering_available() -> bool:
	return DisplayServer.get_name() != "headless"


func pool_size() -> int:
	return _all.size()


func bake(text: String, font: Font, font_size: int, size: Vector2i = Vector2i(128, 128)) -> ImageTexture:
	if not is_rendering_available() or not is_inside_tree():
		return _fallback(size)
	var vp := await _acquire()
	if vp == null:
		return _fallback(size)
	vp.size = size
	for c in vp.get_children():
		c.queue_free()
	var lbl := Label.new()
	lbl.text = text
	if font != null:
		lbl.add_theme_font_override("font", font)
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.size = Vector2(size)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vp.add_child(lbl)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var tex: ImageTexture = null
	if is_instance_valid(vp):
		var img := vp.get_texture().get_image()
		if img != null:
			tex = ImageTexture.create_from_image(img)
		lbl.queue_free()
		_free.append(vp)
	return tex if tex != null else _fallback(size)


func clear() -> void:
	for vp in _all:
		if is_instance_valid(vp):
			if vp.get_parent() != null:
				vp.get_parent().remove_child(vp)
			vp.free()
	_all.clear()
	_free.clear()


func _acquire() -> SubViewport:
	while _free.is_empty() and _all.size() >= MAX_POOL:
		if not is_inside_tree():
			return null
		await get_tree().process_frame
	if not _free.is_empty():
		return _free.pop_back()
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	_all.append(vp)
	return vp


func _fallback(size: Vector2i) -> ImageTexture:
	var img := Image.create(maxi(size.x, 1), maxi(size.y, 1), false, Image.FORMAT_RGBA8)
	return ImageTexture.create_from_image(img)


func _exit_tree() -> void:
	clear()
