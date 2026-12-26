extends Node

const MD_PATH := "user://soul.md"

var entries: Array[Dictionary] = []

func reset_run() -> void:
	entries.clear()

func record_act(act_index: int, struck_text: String, kept_text: String, tag: String) -> void:
	var item := {
		"act": act_index,
		"tag": tag,
		"struck": struck_text,
		"kept": kept_text,
	}
	for i in range(entries.size()):
		if entries[i].act == act_index:
			entries[i] = item
			_save_md()
			return
	entries.append(item)
	entries.sort_custom(func(a, b): return int(a.act) < int(b.act))
	_save_md()

func format_plain_text() -> String:
	var dt := Time.get_date_dict_from_system()
	var lines: Array[String] = ["《字不听话》· 我改过的三句话", "%04d.%02d.%02d" % [dt.year, dt.month, dt.day], ""]
	for e in entries:
		lines.append("【%s】" % e.tag)
		lines.append("划掉：%s" % e.struck)
		lines.append("留下：%s" % e.kept)
		lines.append("")
	return "\n".join(lines).strip_edges()

func _save_md() -> void:
	var f := FileAccess.open(MD_PATH, FileAccess.WRITE)
	if f == null:
		return
	var dt := Time.get_date_dict_from_system()
	var md := "# 我改过的三句话\n\n> 记录于 %04d.%02d.%02d · 游戏《字不听话》\n\n" % [dt.year, dt.month, dt.day]
	for e in entries:
		md += "## %s\n- ~~%s~~\n- **%s**\n\n" % [e.tag, e.struck, e.kept]
	f.store_string(md)
	f.flush()

func copy_to_clipboard() -> void:
	DisplayServer.clipboard_set(format_plain_text())

func save_receipt_png(viewport: Viewport, crop_rect: Rect2) -> String:
	var img := viewport.get_texture().get_image()
	if img == null:
		return ""
	var scale_x := float(img.get_width()) / float(viewport.get_visible_rect().size.x)
	var scale_y := float(img.get_height()) / float(viewport.get_visible_rect().size.y)
	var r := Rect2i(
		clampi(int(crop_rect.position.x * scale_x), 0, img.get_width() - 1),
		clampi(int(crop_rect.position.y * scale_y), 0, img.get_height() - 1),
		clampi(int(crop_rect.size.x * scale_x), 1, img.get_width()),
		clampi(int(crop_rect.size.y * scale_y), 1, img.get_height())
	)
	r.size.x = mini(r.size.x, img.get_width() - r.position.x)
	r.size.y = mini(r.size.y, img.get_height() - r.position.y)
	var cropped := img.get_region(r)
	var dt := Time.get_datetime_dict_from_system()
	var img_path := "user://my_three_sentences_%04d%02d%02d_%02d%02d%02d.png" % [dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second]
	var err := cropped.save_png(img_path)
	if err != OK:
		return ""
	return ProjectSettings.globalize_path(img_path)
