extends Node3D

const DeskWorld := preload("res://scripts/desk_world.gd")
const ModelSlots := preload("res://scripts/model_slots.gd")
const LevelData := preload("res://scripts/level_data.gd")

const Letter := preload("res://scripts/letter.gd")
signal returned_home
enum Phase { TITLE, PLAY, ENTER_READY, END, LETTER }
var letter: Letter

const COL_INK := Color("241A25")
const COL_MUTED := Color("675D64")
const COL_RED := Color("B7392D")
const COL_AMBER := Color("F1C56B")
const COL_CREAM := Color("FFF5E7")
const COL_RAIL := Color("112133",.85)

var desk_world: Node3D
var act_root: Node3D
var fx_root: Node3D
var hud_layer: CanvasLayer
var font_main: Font
var font_bold: Font
var font_display: Font

# Protagonist: Pure-Mouse Unnamed Red Cursor (ZERO WASD!)
var cursor_node: Node3D
var cursor_body: Node3D
var halo1: Node3D
var halo2: Node3D
var slash_trail: MeshInstance3D
var marquee_mesh: MeshInstance3D

var cur_pos := Vector2(0.0, 0.25)
var mouse_desk := Vector2(0.0, 0.25)
var prev_mouse_desk := Vector2(0.0, 0.25)
var mouse_speed := 0.0
var cur_sound_pitch := 1.18
var cur_sound_vol := -7.0
var love_level := 1

# Pure-Mouse Interaction States
var lmb_down := false
var rmb_down := false
var lmb_start_desk := Vector2.ZERO
var dragging_tile_idx := -1
var prying_seam := false
var boxing := false
var box_start := Vector2.ZERO
var box_end := Vector2.ZERO
var boxed_tile_idxs: Array[int] = []
var dragging_boxed := false
var box_drag_last := Vector2.ZERO
var l6_hold_t := 0.0
var l6_hold_start := -1

# Level & Puzzle State
var phase: Phase = Phase.TITLE
var level_idx := 0 # 0..5 for Levels 1..6
var level_idle_t := 0.0
var level_solved := false
var clock := 0.0
var hitstop_active := false
var capture_mode := false
var active_tweens: Array[Tween] = []
var enter_cap_home_y := 0.046

# Dynamic Puzzle Tiles & Markers
var tiles: Array[Dictionary] = []
var slot_markers: Array[Dictionary] = []
var seam_gap := 0.0
var seam_wedged := false
var seam_close_t := 0.0
var seam_bar_root: Node3D
var seam_bar_fill: MeshInstance3D
var l1_regen_timer := 0.0
var l1_regen_pending := false
var l4_magnet_active := true
var threads: Array[MeshInstance3D] = []
var l6_hold_ring: MeshInstance3D

# HUD refs
var home_btn: Button
var box_btn: Button
var full_hud: Control
var choices: Control
var journal_panel: Control
var level_badge: Label
var tip_label: Label
var quote_banner: Panel
var quote_lbl: Label
var quote_t := 0.0
var title_panel: Control
var end_panel: Control
var next_btn_panel: Control
var hint_btn: Button
var reset_btn: Button
var mute_btn: Button

var receipt_vp: SubViewport
var receipt_card_3d: Node3D

# ============================================================
# LIFECYCLE
# ============================================================
func _ready() -> void:
	get_tree().auto_accept_quit = false
	_load_fonts()
	desk_world = DeskWorld.new()
	add_child(desk_world)
	act_root = Node3D.new()
	add_child(act_root)
	fx_root = Node3D.new()
	add_child(fx_root)

	_build_cursor_tools()
	_build_hud()
	_setup_export_viewports()

	var args := OS.get_cmdline_user_args()
	if "--letter" in args:
		_start_letter()
		return
	if "--smoke-test" in args:
		capture_mode = true
		call_deferred("_run_smoke_test")
		return
	if "--capture-shots" in args:
		capture_mode = true
		call_deferred("_run_capture_shots")
		return

	_goto_phase(Phase.TITLE)

func _load_fonts() -> void:
	font_main = preload("res://assets/fonts/PaperDesk.ttf")
	font_bold = font_main
	font_display = font_main

# ============================================================
# PROTAGONIST RED CURSOR + SLASH TRAIL + MARQUEE BOX
# ============================================================
func _build_cursor_tools() -> void:
	cursor_node = Node3D.new()
	add_child(cursor_node)
	var m := ModelSlots.make("cursor_red", Vector3(0.052, 0.16, 0.052))
	cursor_node.add_child(m)
	cursor_body = m.find_child("BodyPivot", true, false) as Node3D
	if cursor_body == null: cursor_body = m
	halo1 = cursor_node.find_child("Halo1", true, false) as Node3D
	halo2 = cursor_node.find_child("Halo2", true, false) as Node3D

	slash_trail = MeshInstance3D.new()
	var sbm := BoxMesh.new()
	sbm.size = Vector3(1.0, 0.008, 1.0)
	slash_trail.mesh = sbm
	slash_trail.material_override = ModelSlots.make_material(Color("FF5B45"), 0.2, 0.0, Color("FF4830"), 1.3)
	slash_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slash_trail.visible = false
	add_child(slash_trail)

	marquee_mesh = MeshInstance3D.new()
	var mbm := BoxMesh.new()
	mbm.size = Vector3(1.0, 0.012, 1.0)
	marquee_mesh.mesh = mbm
	var mmat := ModelSlots.make_material(Color(0.92, 0.28, 0.20, 0.24), 0.3, 0.0, Color("FF5A42"), 0.65)
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	marquee_mesh.material_override = mmat
	marquee_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marquee_mesh.visible = false
	add_child(marquee_mesh)

	var cap: Node3D = desk_world.get_enter_cap()
	if cap != null:
		enter_cap_home_y = cap.position.y

func _apply_love_level(lv: int, celebrate: bool = false) -> void:
	love_level = clampi(lv, 1, 4)
	var st: Dictionary = LevelData.get_love_level(love_level)
	cur_sound_pitch = float(st["pitch"])
	cur_sound_vol = float(st["vol"])
	var w: float = float(st["w"])
	var h_scl: float = float(st["h"]) / 0.16
	cursor_body.scale = Vector3(w, h_scl, w)
	if halo1 != null: halo1.visible = (love_level >= 2)
	if halo2 != null: halo2.visible = (love_level >= 3)
	desk_world.set_love_meter(float(love_level) / 4.0)
	if celebrate and not capture_mode:
		_trigger_hitstop(0.05)
		desk_world.shake(0.014)
		AudioDirector.play("unlock", cur_sound_vol, 0.04, cur_sound_pitch)
		_spawn_shockwave(cur_pos, Color("FFD466"), 0.36)
		desk_world.set_lamp_boost(0.24 * float(love_level - 1))

# ============================================================
# MINIMAL HUD
# ============================================================
func _hud_style(bg: Color, r: int = 8, border_c: Color = Color(0.15, 0.12, 0.1, 0.24), bw: int = 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(r)
	if bw > 0:
		s.set_border_width_all(bw)
		s.border_color = border_c
	return s

func _btn(parent: Control, text: String, x: float, y: float, w: float, cb: Callable, color := COL_RAIL, px := 22, h := 50) -> Button:
	var b := Button.new()
	b.text = text
	b.position = Vector2(x,y)
	b.size = Vector2(w,h)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", font_main)
	b.add_theme_font_size_override("font_size", px)
	b.focus_mode = Control.FOCUS_NONE
	var fg := COL_INK if color == COL_CREAM or color == COL_AMBER else COL_CREAM
	for st in ["normal","hover","pressed"]:
		var c := color
		if st == "hover": c = color.lightened(.095)
		elif st == "pressed": c = color.darkened(.12)
		var style := _hud_style(c,7,Color(COL_CREAM,.25),1)
		style.shadow_color = Color("100F20",.29)
		style.shadow_size = 5
		style.shadow_offset = Vector2(0,3)
		b.add_theme_stylebox_override(st,style)
		b.add_theme_color_override("font_color" if st=="normal" else "font_"+st+"_color",fg)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _label(parent: Control, rect: Rect2, px: int, color := COL_CREAM) -> Label:
	var l := Label.new()
	l.size = rect.size
	l.position = rect.position
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font",font_main)
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",color)
	parent.add_child(l)
	return l

func _group(root: Control) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size = Vector2(1280,720)
	root.add_child(c)
	return c

func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	add_child(hud_layer)
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.size = Vector2(1280,720)
	hud_layer.add_child(root)
	var shade := TextureRect.new()
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := GradientTexture2D.new()
	tex.gradient = Gradient.new()
	tex.gradient.offsets = PackedFloat32Array([0.,.18,.74,.91,1.])
	tex.gradient.colors = PackedColorArray([Color("091323",.48),Color("101927",0.),Color("101927",0.),Color("0B1324",.65),Color("08101B",.87)])
	tex.fill_to = Vector2.DOWN
	shade.texture = tex
	shade.size = root.size
	root.add_child(shade)

	home_btn = _btn(root,"合上",32,23,96,_go_home)
	mute_btn = _btn(root,"声音开",1136,23,112,func():
		AudioDirector.set_muted(not AudioDirector.is_muted())
		mute_btn.text = "已静音" if AudioDirector.is_muted() else "声音开")
	mute_btn.visible = AudioDirector.has_output
	title_panel = _group(root)
	_btn(title_panel,"三笔短笺",397,608,230,_start_letter,COL_RED,29,68)
	_btn(title_panel,"六关故事",653,608,230,_start_fresh_run,COL_CREAM,29,68)
	var subtitle := _label(title_panel,Rect2(260,518,760,57),29,COL_CREAM)
	subtitle.text = "有些话，要划掉几个字才说得出口。"

	full_hud = _group(root)
	level_badge = _label(full_hud,Rect2(141,23,274,50),22)
	level_badge.add_theme_stylebox_override("normal",_hud_style(COL_RAIL,7))
	_btn(full_hud,"手账",803,23,98,_open_journal)
	hint_btn = _btn(full_hud,"提示",914,23,98,func():
		AudioDirector.play("click",-8.)
		_show_quote(LevelData.LEVEL_META[level_idx].hint,6.),COL_AMBER)
	reset_btn = _btn(full_hud,"重试",1025,23,98,func():
		AudioDirector.play("page_flip",-7.)
		_load_level(level_idx))
	box_btn = _btn(full_hud,"框选",682,23,108,func():
		box_mode = not box_mode
		box_btn.text = "取消框选" if box_mode else "框选",COL_CREAM,20)
	tip_label = _label(root,Rect2(45,628,1190,76),27)
	tip_label.add_theme_constant_override("outline_size",7)
	tip_label.add_theme_color_override("font_outline_color",Color("151721",.75))
	next_btn_panel = _btn(root,"下一页  →",543,565,194,_advance,COL_RED,23,55)
	next_btn_panel.visible = false
	end_panel = _group(root)
	_btn(end_panel,"回看手账",234,617,182,_open_journal)
	_btn(end_panel,"保存回执",440,617,182,_on_save_receipt_png)
	_btn(end_panel,"复制「我爱你」",646,617,218,_take_letter,COL_RED)
	_btn(end_panel,"留在这里",888,617,160,_leave_here,COL_CREAM)
	choices = _group(root)
	_btn(choices,"留在这里",381,628,234,_leave_here,COL_CREAM,25,61)
	_btn(choices,"复制「我爱你」",644,628,257,_take_letter,COL_RED,25,61)
	choices.visible = false
	quote_banner = Panel.new()
	quote_banner.position = Vector2(32,635)
	quote_banner.size = Vector2(1216,70)
	quote_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quote_banner.add_theme_stylebox_override("panel", _hud_style(Color("101C2A",.98),8,Color(COL_AMBER,.28)))
	quote_banner.visible = false
	root.add_child(quote_banner)
	quote_lbl = _label(quote_banner,Rect2(12,0,1192,70),24,Color("FFEDC9"))
	quote_lbl.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	journal_panel = _group(root)
	journal_panel.visible = false
	journal_panel.mouse_filter = Control.MOUSE_FILTER_STOP

func _update_hud_state() -> void:
	var in_play := phase in [Phase.PLAY,Phase.ENTER_READY]
	title_panel.visible = phase == Phase.TITLE
	home_btn.visible = not title_panel.visible
	full_hud.visible = in_play
	end_panel.visible = phase == Phase.END
	choices.visible = false
	journal_panel.visible = false
	box_btn.visible = in_play and level_idx in [3,4]
	box_mode = false
	box_btn.text = "框选"

func _set_tip(t: String) -> void:
	tip_label.text = t
	tip_label.visible = not t.is_empty()

func _show_quote(t: String, dur: float = 3.6) -> void:
	quote_lbl.text = t
	quote_banner.visible = true
	quote_t = dur

func _go_home() -> void:
	AudioDirector.play("paper_rustle",-7.)
	if has_meta("v8_embedded_track"):
		returned_home.emit()
		return
	_goto_phase(Phase.TITLE)

func _start_letter() -> void:
	_clear_act()
	phase = Phase.LETTER
	_update_hud_state()
	desk_world.set_camera_preset("LETTER",capture_mode)
	desk_world.set_light_phase("night",.45)
	desk_world.set_love_meter(0.)
	desk_world.enter_key_root.visible = false
	desk_world.set_parallax(Vector2.ZERO)
	cursor_node.visible = false
	letter = Letter.new()
	letter.prompt.connect(_set_tip)
	letter.light_changed.connect(func(moment):
		desk_world.set_light_phase(moment,1.25)
		if moment == "lamp" and desk_world.souvenirs_root.get_child_count()==0:
			desk_world.spawn_souvenir("noodle_bowl",0))
	letter.sealed.connect(_stamp_paper)
	letter.finished.connect(func():
		choices.visible = true)
	act_root.add_child(letter)

func _stamp_paper(at: Vector3) -> void:
	var stamp: Node3D = desk_world.stamp_root
	var home := stamp.position
	var tw := _track_tw(create_tween())
	tw.tween_property(stamp,"position",at+Vector3.UP*.25,.36).set_trans(Tween.TRANS_SINE)
	tw.tween_property(stamp,"position",at,.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): AudioDirector.play("thud",-10.))
	tw.tween_property(stamp,"position",at+Vector3.UP*.22,.26)
	tw.tween_property(stamp,"position",home,.38).set_trans(Tween.TRANS_SINE)

func _take_letter() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		_show_quote("这台设备不支持复制，可以直接截屏。")
		return
	DisplayServer.clipboard_set("我爱你")
	_close_letter("已复制「我爱你」。要不要发，留给你决定。")

func _leave_here() -> void:
	_close_letter("留在这里就好。")

func _close_letter(message: String) -> void:
	choices.visible = false
	end_panel.visible = false
	quote_banner.visible = false
	_set_tip(message)
	AudioDirector.play("paper_rustle",-9.)

func _advance() -> void:
	AudioDirector.play("page_flip",-7.)
	_load_level(level_idx+1)

func _open_journal() -> void:
	_cancel_pointer()
	for child in journal_panel.get_children():
		child.queue_free()
	var scrim := ColorRect.new()
	scrim.size = journal_panel.size
	scrim.color = Color("101C2A",.82)
	journal_panel.add_child(scrim)
	var paper := Panel.new()
	paper.position = Vector2(219,55)
	paper.size = Vector2(842,605)
	paper.add_theme_stylebox_override("panel",_hud_style(COL_CREAM,5))
	journal_panel.add_child(paper)
	_label(paper,Rect2(34,20,770,60),36,COL_INK).text = "这一路，留下的字"
	var row := 0
	for entry in SoulLedger.entries:
		var y := 100+row*140
		_label(paper,Rect2(34,y,600,33),22,Color("9D3824")).text = entry.tag
		_label(paper,Rect2(34,y+35,600,42),23,Color("766457")).text = entry.struck
		_label(paper,Rect2(34,y+78,600,46),27,COL_INK).text = entry.kept
		_btn(paper,"移除",672,y+35,122, _confirm_removal.bind(entry.act))
		row+=1
	if row == 0:
		_label(paper,Rect2(28,210,786,100),27,COL_INK).text = "这一页还是空的。"
	_btn(paper,"回到桌边",326,524,190,func(): journal_panel.visible=false,COL_RED)
	journal_panel.visible = true

func _confirm_removal(act: int) -> void:
	var panel := journal_panel.get_child(-1) as Panel
	for child in panel.get_children(): child.queue_free()
	_label(panel,Rect2(21,158,800,120),28,COL_INK).text = "从手账和桌面移除这一页？\n之前保存的图片会保留。"
	_btn(panel,"返回",201,358,190,_open_journal)
	_btn(panel,"确认移除",450,358,190,func():
		if SoulLedger.remove_act(act) != OK:
			_show_quote("保存失败，手账未改动。")
			journal_panel.visible = false
			return
		for child in desk_world.souvenirs_root.get_children():
			if child.get_meta("act")==act: child.queue_free()
		if phase == Phase.END: _render_receipt_content(receipt_vp)
		_open_journal(),COL_RED)

# ============================================================
# 3D WORD TILES, IRON BOLTS, SLOTS & FX
# ============================================================
func _make_text_decal(txt: String, w: float, h: float, vp_sz: Vector2i, font_px: int, fg: Color, bg: Color) -> MeshInstance3D:
	var vp := SubViewport.new()
	vp.size = vp_sz
	vp.transparent_bg = (bg.a < 0.01)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	act_root.add_child(vp)
	if bg.a >= 0.01:
		var cr := ColorRect.new()
		cr.color = bg
		cr.size = Vector2(vp_sz)
		vp.add_child(cr)
	var lb := Label.new()
	lb.text = txt
	lb.size = Vector2(vp_sz)
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lb.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	lb.add_theme_font_override("font", font_display)
	lb.add_theme_font_size_override("font_size", font_px)
	lb.add_theme_color_override("font_color", fg)
	lb.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.08, 0.26))
	lb.add_theme_constant_override("outline_size", 4)
	vp.add_child(lb)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(w, h)
	mi.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = vp.get_texture()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if bg.a < 0.01:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _spawn_word_tile(id: String, txt: String, pos2: Vector2, sz: Vector3, body_col: Color, txt_col: Color, face_bg: Color, font_px: int = 62, opts: Dictionary = {}) -> Dictionary:
	var root := Node3D.new()
	root.position = Vector3(pos2.x, 0.010, pos2.y)
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	box.mesh = bm
	var emit_c: Color = opts.get("emit", Color.BLACK) as Color
	box.material_override = ModelSlots.make_material(body_col, 0.50, 0.08, emit_c, 0.38 if emit_c != Color.BLACK else 0.0)
	box.position.y = sz.y * 0.5
	root.add_child(box)

	# Raised face plate gives every word a physical paper edge instead of a flat decal.
	var face_plate := MeshInstance3D.new()
	var face_mesh := BoxMesh.new()
	face_mesh.size = Vector3(sz.x * 0.92, 0.008, sz.z * 0.88)
	face_plate.mesh = face_mesh
	face_plate.material_override = ModelSlots.make_material(body_col.darkened(0.20), 0.72, 0.0)
	face_plate.position = Vector3(0.0, sz.y + 0.003, 0.0)
	face_plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(face_plate)

	var vp_w := maxi(180, int(round(sz.x * 960.0)))
	var vp_h := maxi(160, int(round(sz.z * 960.0)))
	var type_size := mini(roundi(font_px*1.23),int(vp_w*.94/maxi(1,txt.length())))
	var top := _make_text_decal(txt, sz.x * 0.90, sz.z * 0.86, Vector2i(vp_w, vp_h), type_size, txt_col, face_bg)
	top.position = Vector3(0.0, sz.y + 0.008, 0.0)
	root.add_child(top)

	# Visual iron rivets on bolted tiles (Level 2「不」!)
	if bool(opts.get("bolted", false)):
		var iron := ModelSlots.make_material(Color("4C5258"), 0.25, 0.88)
		for sx in [-1.0, 1.0]:
			for sz_i in [-1.0, 1.0]:
				var bolt := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.014; cm.bottom_radius = 0.016; cm.height = 0.018
				bolt.mesh = cm
				bolt.material_override = iron
				bolt.position = Vector3(sx * (sz.x * 0.40), sz.y + 0.008, sz_i * (sz.z * 0.36))
				root.add_child(bolt)

	root.add_child(ModelSlots.make_contact_shadow(sz.x * 1.2, sz.z * 1.2, 0.30))
	act_root.add_child(root)

	var rec: Dictionary = {
		"id": id, "text": txt, "node": root, "box": box, "pos": pos2, "home": pos2,
		"half": Vector2(sz.x * 0.5, sz.z * 0.5), "sz": sz, "alive": true,
		"slashable": bool(opts.get("slashable", false)),
		"draggable": bool(opts.get("draggable", false)),
		"bolted": bool(opts.get("bolted", false)),
		"boxable": bool(opts.get("boxable", false)),
		"shy": bool(opts.get("shy", false)),
		"body_col": body_col, "hint_key": bool(opts.get("hint_key", false)),
		"vel": Vector2.ZERO
	}
	tiles.append(rec)
	return rec

func _spawn_slot_marker(id: String, label_txt: String, pos2: Vector2, sz2: Vector2, col: Color = Color("DFAA46")) -> Dictionary:
	var root := Node3D.new()
	root.position = Vector3(pos2.x, 0.010, pos2.y)
	var pad := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(sz2.x, 0.008, sz2.y)
	pad.mesh = bm
	pad.material_override = ModelSlots.make_material(col, 0.38, 0.35, col, 0.42)
	root.add_child(pad)
	if label_txt != "":
		var dc := _make_text_decal(label_txt, sz2.x * 0.85, sz2.y * 0.85, Vector2i(200, 200), 82, Color(0.24, 0.16, 0.06, 0.72), Color(0, 0, 0, 0))
		dc.position.y = 0.006
		root.add_child(dc)
	act_root.add_child(root)
	var s := {"id": id, "node": root, "pad": pad, "pos": pos2, "half": sz2 * 0.5}
	slot_markers.append(s)
	return s

func _split_and_remove_tile(t: Dictionary) -> void:
	t["alive"] = false
	var p2: Vector2 = t["pos"] as Vector2
	var sz: Vector3 = t["sz"] as Vector3
	var col: Color = t["body_col"] as Color
	(t["node"] as Node3D).queue_free()
	_trigger_hitstop(0.05)
	desk_world.shake(0.012)
	AudioDirector.play("crack", cur_sound_vol, 0.06, cur_sound_pitch)
	# Two physical spinning split halves flying cleanly off the page!
	for side in [-1.0, 1.0]:
		var hf := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(sz.x * 0.46, sz.y * 0.9, sz.z * 0.9)
		hf.mesh = bm
		hf.material_override = ModelSlots.make_material(col, 0.55, 0.08)
		hf.position = Vector3(p2.x + side * sz.x * 0.24, 0.05, p2.y)
		fx_root.add_child(hf)
		var tw := hf.create_tween().set_parallel()
		tw.tween_property(hf, "position", Vector3(p2.x + side * 0.48, 0.01, p2.y + randf_range(-0.22, 0.22)), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(hf, "rotation_degrees", Vector3(randf_range(-35, 35), side * 140.0, side * 75.0), 0.42)
		tw.tween_property(hf, "scale", Vector3.ONE * 0.05, 0.44)
		tw.finished.connect(hf.queue_free)

func _spawn_shockwave(pos2: Vector2, col: Color, max_r: float = 0.36) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.095; tm.outer_radius = 0.100
	mi.mesh = tm
	var mat := ModelSlots.make_material(col, 0.2, 0.0, col, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color.a = 0.62
	mi.material_override = mat
	mi.position = Vector3(pos2.x, 0.022, pos2.y)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx_root.add_child(mi)
	var tw := mi.create_tween().set_parallel()
	tw.tween_property(mi, "scale", Vector3(max_r / 0.10, 1.0, max_r / 0.10), 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.32)
	tw.finished.connect(mi.queue_free)

func _spawn_confetti_3d(origin: Vector3, count: int = 130) -> void:
	var colors := [Color("E6533E"), Color("F2B950"), Color("5AB59D"), Color("F3ECDC"), Color("EE8E52")]
	for col in colors:
		var cp := CPUParticles3D.new()
		cp.position = origin
		cp.one_shot = true; cp.emitting = true
		cp.amount = maxi(8, int(ceil(float(count) / float(colors.size()))))
		cp.lifetime = 1.7; cp.explosiveness = 0.96
		var bm := BoxMesh.new()
		bm.size = Vector3(0.028, 0.018, 0.004)
		cp.mesh = bm
		cp.material_override = ModelSlots.make_material(col, 0.45, 0.05, col, 0.20, null, true)
		cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cp.direction = Vector3(0.0, 1.0, -0.25)
		cp.spread = 60.0
		cp.initial_velocity_min = 0.85; cp.initial_velocity_max = 1.95
		cp.gravity = Vector3(0.0, -2.5, 0.0)
		cp.angle_min = -180.0; cp.angle_max = 180.0
		cp.particle_flag_rotate_y = true
		fx_root.add_child(cp)
		var tw := cp.create_tween()
		tw.tween_interval(2.0); tw.tween_callback(cp.queue_free)

func _trigger_hitstop(dur: float) -> void:
	if hitstop_active or capture_mode: return
	hitstop_active = true
	if desk_world != null and "vfx_coordinator" in desk_world and desk_world.vfx_coordinator != null and desk_world.vfx_coordinator.has_method("trigger_board_hitstop"):
		desk_world.vfx_coordinator.call("trigger_board_hitstop", dur)
	var timer := get_tree().create_timer(dur, true, false, true)
	timer.timeout.connect(func(): hitstop_active = false)

func _track_tw(tw: Tween) -> Tween:
	active_tweens.append(tw)
	return tw

func _clear_fx() -> void:
	for c in fx_root.get_children():
		fx_root.remove_child(c); c.queue_free()

func _clear_act() -> void:
	_cancel_pointer()
	quote_t = 0.
	_clear_fx()
	for tw in active_tweens:
		if tw and tw.is_valid(): tw.kill()
	active_tweens.clear()
	tiles.clear(); slot_markers.clear(); threads.clear()
	dragging_tile_idx = -1; prying_seam = false; boxing = false
	boxed_tile_idxs.clear(); dragging_boxed = false
	seam_gap = 0.0; seam_wedged = false; seam_close_t = 0.0
	seam_bar_root = null; seam_bar_fill = null; l6_hold_ring = null
	l1_regen_pending = false; l1_regen_timer = 0.0; l4_magnet_active = true; l6_hold_t = 0.0
	level_solved = false; level_idle_t = 0.0
	slash_trail.visible = false; marquee_mesh.visible = false
	next_btn_panel.visible = false; quote_banner.visible = false
	for c in act_root.get_children():
		act_root.remove_child(c); c.queue_free()

func _start_fresh_run() -> void:
	SoulLedger.reset_run()
	desk_world.clear_souvenirs()
	_clear_fx()
	_apply_love_level(1, false)
	_load_level(0)

# ============================================================
# PHASE & 6-LEVEL PUZZLE BUILDERS
# ============================================================
func _goto_phase(next_p: Phase) -> void:
	phase = next_p
	_update_hud_state()
	if next_p == Phase.TITLE:
		_clear_act()
		desk_world.clear_souvenirs()
		desk_world.enter_key_root.visible = true
		desk_world.set_lamp_boost(0.)
		desk_world.stamp_root.position=DeskWorld.STAMP_HOME
		_apply_love_level(1, false)
		desk_world.set_camera_preset("TITLE", capture_mode)
		desk_world.set_light_phase("night", 0.0 if capture_mode else 0.7)
		_set_tip("")
		var chars := ["字", "不", "听", "话"]
		for i in range(4):
			var t := _spawn_word_tile("t%d" % i, chars[i], Vector2(-0.42 + float(i) * 0.28, -0.02), Vector3(0.24, 0.23, 0.28), Color("C9A678"), COL_INK, COL_CREAM, 128)
			(t["node"] as Node3D).rotation_degrees = Vector3(69.0, -4.0+i*2., [4.,-6.,2.,-4.][i])
		cursor_node.visible = true
		cur_pos = Vector2(0.627, 0.18)
		_sync_cursor()
	elif next_p == Phase.END:
		_clear_act()
		desk_world.set_camera_preset("END", capture_mode)
		desk_world.set_light_phase("morning", 0.0 if capture_mode else 0.9)
		_build_end_receipt()

func _load_level(idx: int) -> void:
	level_idx = idx
	phase = Phase.PLAY
	_clear_act()
	_update_hud_state()
	desk_world.set_camera_preset("EDITOR", capture_mode)
	var meta: Dictionary = LevelData.LEVEL_META[idx] as Dictionary
	desk_world.set_light_phase(["night","lamp","lamp","dusk","dusk","morning"][idx], 0.0 if capture_mode else 0.9)
	level_badge.text = str(meta["name"])
	_set_tip(str(meta["tip"]))
	cursor_node.visible = true
	cur_pos = Vector2(0.62, 0.36)
	mouse_desk = cur_pos
	prev_mouse_desk = cur_pos
	_sync_cursor()

	match idx:
		0: _build_l1_regen()
		1: _build_l2_iron_flip()
		2: _build_l3_period_wedge()
		3: _build_l4_magnet_box()
		4: _build_l5_shy_box()
		5: _build_l6_cursor_wo()

# Level 1: 「总觉得」+「我什么都没做好」 (RegenSource!)
func _build_l1_regen() -> void:
	_spawn_word_tile("l1_root", "总觉得", Vector2(-0.48, -0.04), Vector3(0.30, 0.095, 0.18), Color("6B342E"), COL_CREAM, Color("4C231F"), 64, {"slashable": true, "emit": Color("C84232"), "hint_key": true})
	_spawn_word_tile("l1_wo", "我", Vector2(-0.18, -0.04), Vector3(0.18, 0.09, 0.18), Color("D9B982"), COL_INK, COL_CREAM, 76)
	_spawn_word_tile("l1_bad", "什么都没做好", Vector2(0.28, -0.04), Vector3(0.58, 0.095, 0.18), Color("36302D"), COL_CREAM, Color("26211F"), 58, {"slashable": true})

# Level 2: 「我」「不(铁钉)」「值得」「被爱」 -> 拖「我」跨过「不」变成「不，我值得被爱」！
func _build_l2_iron_flip() -> void:
	_spawn_word_tile("l2_wo", "我", Vector2(-0.56, -0.04), Vector3(0.20, 0.10, 0.20), Color("E5B654"), COL_INK, Color("FAF0D4"), 88, {"draggable": true, "emit": Color("E5A43C"), "hint_key": true})
	_spawn_word_tile("l2_bu", "不", Vector2(-0.24, -0.04), Vector3(0.22, 0.11, 0.20), Color("3A3C40"), COL_CREAM, Color("26282B"), 88, {"bolted": true})
	_spawn_word_tile("l2_zhide", "值得", Vector2(0.16, -0.04), Vector3(0.30, 0.095, 0.20), Color("D9B982"), COL_INK, COL_CREAM, 72)
	_spawn_word_tile("l2_beiai", "被爱", Vector2(0.52, -0.04), Vector3(0.30, 0.095, 0.20), Color("D9B982"), COL_INK, COL_CREAM, 72)
	_spawn_slot_marker("l2_target", "", Vector2(-0.04, -0.04), Vector2(0.22, 0.22), Color(0.88, 0.68, 0.28, 0.35))

# Level 3: 「没」「事」「，」「你忙吧」「。」 -> 撑开「没｜事」(5秒缓合)，拖「。」卡进字缝当门楔！
func _build_l3_period_wedge() -> void:
	if love_level < 2: _apply_love_level(2, false)
	_spawn_word_tile("l3_mei", "没", Vector2(-0.40, -0.06), Vector3(0.22, 0.105, 0.22), Color("C9A678"), COL_INK, COL_CREAM, 92)
	_spawn_word_tile("l3_shi", "事", Vector2(-0.14, -0.06), Vector3(0.22, 0.105, 0.22), Color("C9A678"), COL_INK, COL_CREAM, 92)
	_spawn_word_tile("l3_rest", "，你忙吧", Vector2(0.28, -0.06), Vector3(0.46, 0.095, 0.20), Color("B0A596"), COL_MUTED, Color("E5DBC9"), 64)
	_spawn_word_tile("l3_dot", "。", Vector2(0.64, -0.06), Vector3(0.17, 0.10, 0.18), Color("E5B654"), COL_INK, Color("FAF0D4"), 102, {"draggable": true, "emit": Color("E5A43C"), "hint_key": true})
	_spawn_slot_marker("l3_seam", "", Vector2(-0.27, -0.06), Vector2(0.12, 0.24), Color("F2B84B"))

	# Visual slow-close bar above seam
	seam_bar_root = Node3D.new()
	seam_bar_root.position = Vector3(-0.27, 0.16, -0.22)
	var bg := MeshInstance3D.new()
	var bgm := BoxMesh.new(); bgm.size = Vector3(0.32, 0.022, 0.018)
	bg.mesh = bgm; bg.material_override = ModelSlots.make_material(Color("241F1B"), 0.7, 0.0)
	seam_bar_root.add_child(bg)
	seam_bar_fill = MeshInstance3D.new()
	var fm := BoxMesh.new(); fm.size = Vector3(0.30, 0.014, 0.022)
	seam_bar_fill.mesh = fm; seam_bar_fill.material_override = ModelSlots.make_material(Color("FFD264"), 0.2, 0.0, Color("FFBD3C"), 1.0)
	seam_bar_root.add_child(seam_bar_fill)
	seam_bar_root.visible = false
	act_root.add_child(seam_bar_root)

# Level 4: 磁吸团「不用麻烦了」吸住「顺」「路」 -> 右键拖框扔出桌边，再划开「顺｜路」！
func _build_l4_magnet_box() -> void:
	if love_level < 3: _apply_love_level(3, false)
	l4_magnet_active = true
	_spawn_word_tile("l4_shun", "顺", Vector2(-0.32, -0.14), Vector3(0.24, 0.105, 0.22), Color("C9A678"), COL_INK, COL_CREAM, 96, {"slashable": true})
	_spawn_word_tile("l4_lu", "路", Vector2(-0.05, -0.14), Vector3(0.24, 0.105, 0.22), Color("C9A678"), COL_INK, COL_CREAM, 96, {"slashable": true})
	_spawn_word_tile("l4_mag", "不用麻烦了", Vector2(0.18, 0.22), Vector3(0.54, 0.11, 0.18), Color("4C4542"), COL_CREAM, Color("342F2D"), 58, {"boxable": true, "bolted": false, "emit": Color("7A6B66"), "hint_key": true})
	_spawn_slot_marker("l4_trash", "扔出桌边", Vector2(0.86, 0.22), Vector2(0.24, 0.34), Color("C86452"))

	var thread_mat := ModelSlots.make_material(Color("963424"),.48,0.,Color("DF6736"),.3)
	for _i in range(12):
		var dash := MeshInstance3D.new()
		var dash_shape := BoxMesh.new()
		dash_shape.size = Vector3(.009,.007,.031)
		dash.mesh = dash_shape
		dash.material_override = thread_mat
		dash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		act_root.add_child(dash)
		threads.append(dash)

func _update_threads() -> void:
	if not l4_magnet_active:
		for dash in threads: dash.visible = false
		return
	var target: Vector3 = tiles[2].node.position + Vector3.UP*.115
	for i in range(threads.size()):
		var dash := threads[i]
		var source: Vector3 = tiles[i%2].node.position + Vector3.UP*.115
		dash.visible = source.distance_to(target)>.12
		if dash.visible:
			dash.position = source.lerp(target,(floorf(i*.5)+1.)/7.)
			dash.rotation.y = atan2(target.x-source.x,target.z-source.z)

# Level 5: 「算了」「好肉麻」+ 害羞逃跑「爱」 + 「我很【　】你」
func _build_l5_shy_box() -> void:
	if love_level < 3: _apply_love_level(3, false)
	_spawn_word_tile("l5_pre", "我很", Vector2(-0.46, -0.32), Vector3(0.26, 0.095, 0.18), Color("D9B982"), COL_INK, COL_CREAM, 72)
	_spawn_slot_marker("l5_blank", "？", Vector2(-0.14, -0.32), Vector2(0.22, 0.20), Color("E8AC44"))
	_spawn_word_tile("l5_suf", "你。", Vector2(0.16, -0.32), Vector3(0.22, 0.095, 0.18), Color("D9B982"), COL_INK, COL_CREAM, 72)
	_spawn_word_tile("l5_b1", "算了", Vector2(-0.34, 0.08), Vector3(0.26, 0.105, 0.16), Color("6B342E"), COL_CREAM, Color("4C231F"), 62, {"slashable": true})
	_spawn_word_tile("l5_b2", "好肉麻", Vector2(0.22, 0.08), Vector3(0.30, 0.105, 0.16), Color("6B342E"), COL_CREAM, Color("4C231F"), 62, {"slashable": true})
	_spawn_word_tile("l5_ai", "爱", Vector2(0.0, 0.30), Vector3(0.20, 0.105, 0.20), Color("E5B654"), COL_INK, Color("FAF0D4"), 92, {"boxable": true, "shy": true, "emit": Color("FFBA42"), "hint_key": true})

# Level 6: 「【　】爱你。」 + 诱饵「以后」「改天」「大家」 -> 红光标自己进空格长按 0.8s 化作「我」并砸回车！
func _build_l6_cursor_wo() -> void:
	if love_level < 3: _apply_love_level(3, false)
	_spawn_slot_marker("l6_blank", "", Vector2(-0.36, -0.10), Vector2(0.26, 0.24), Color("F2B84B"))
	_spawn_word_tile("l6_rest", "爱你。", Vector2(0.14, -0.10), Vector3(0.54, 0.105, 0.22), Color("DFB054"), COL_INK, Color("FAF0D4"), 84, {"emit": Color("F0AC3E")})
	_spawn_word_tile("l6_d1", "以后", Vector2(-0.50, 0.28), Vector3(0.26, 0.09, 0.16), Color("B0A596"), COL_MUTED, Color("E5DBC9"), 62, {"draggable": true})
	_spawn_word_tile("l6_d2", "改天", Vector2(0.0, 0.28), Vector3(0.26, 0.09, 0.16), Color("B0A596"), COL_MUTED, Color("E5DBC9"), 62, {"draggable": true})
	_spawn_word_tile("l6_d3", "大家", Vector2(0.50, 0.28), Vector3(0.26, 0.09, 0.16), Color("B0A596"), COL_MUTED, Color("E5DBC9"), 62, {"draggable": true})

	l6_hold_ring = MeshInstance3D.new()
	var tm := TorusMesh.new(); tm.inner_radius = 0.11; tm.outer_radius = 0.135
	l6_hold_ring.mesh = tm
	l6_hold_ring.material_override = ModelSlots.make_material(Color("FF624A"), 0.2, 0.0, Color("FF523C"), 1.2)
	l6_hold_ring.position = Vector3(-0.36, 0.025, -0.10)
	l6_hold_ring.scale = Vector3(0.1, 1.0, 0.1)
	l6_hold_ring.visible = false
	act_root.add_child(l6_hold_ring)

func _complete_level(new_lv: int = 0) -> void:
	if level_solved: return
	level_solved = true
	var meta: Dictionary = LevelData.LEVEL_META[level_idx] as Dictionary
	if new_lv > love_level:
		_apply_love_level(new_lv, true)
	else:
		AudioDirector.play("unlock", cur_sound_vol, 0.04, cur_sound_pitch)
		_spawn_shockwave(cur_pos, Color("FFD466"), 0.36)
	_show_quote(str(meta["quote"]), 4.5)
	desk_world.spawn_souvenir(str(meta["prop"]), level_idx, capture_mode).set_meta("act",meta.act)

	if level_idx == 1:
		SoulLedger.record_act(1, str(LevelData.JOURNAL_DEFAULTS["a1_struck"]), str(LevelData.JOURNAL_DEFAULTS["a1_kept"]), "一 · 看见自己")
	elif level_idx == 3:
		SoulLedger.record_act(2, str(LevelData.JOURNAL_DEFAULTS["a2_struck"]), str(LevelData.JOURNAL_DEFAULTS["a2_kept"]), "二 · 认出被爱")

	if level_idx < 5:
		next_btn_panel.visible = true
	else:
		# Level 6 solved -> Enter key glows ready to be physically slammed!
		phase = Phase.ENTER_READY
		cursor_node.visible = false
		_set_tip("按下右边的红色回车键。")

func _slam_enter_finale() -> void:
	if phase != Phase.ENTER_READY: return
	phase = Phase.END
	full_hud.visible = false
	_set_tip("")
	AudioDirector.play("key_slam", 0.0)
	AudioDirector.play("slam_confetti", -2.0)
	desk_world.shake(0.024)
	var cap: Node3D = desk_world.get_enter_cap()
	if cap != null:
		var stw := _track_tw(create_tween())
		stw.tween_property(cap, "position:y", enter_cap_home_y - 0.028, 0.06)
		stw.tween_property(cap, "position:y", enter_cap_home_y, 0.24).set_trans(Tween.TRANS_ELASTIC)
	_spawn_confetti_3d(Vector3(0.42, 0.28, 0.0), 140)
	var discarded := PackedStringArray()
	for tile in tiles:
		if not tile.alive and tile.draggable: discarded.append(tile.text)
	var original: String = LevelData.JOURNAL_DEFAULTS.a3_struck if discarded.is_empty() else "、".join(discarded)
	SoulLedger.record_act(3, original, LevelData.JOURNAL_DEFAULTS.a3_kept, "三 · 敢说出口")
	_show_quote("「我爱你。」", 3.0)
	if not capture_mode:
		var tw := _track_tw(create_tween())
		tw.tween_interval(1.5)
		tw.tween_callback(func(): _goto_phase(Phase.END))

# ============================================================
# PURE-MOUSE INPUT & PUZZLE CAUSALITY
# ============================================================
func _ray_to_desk(screen_pos: Vector2) -> Vector2:
	var cam: Camera3D = desk_world.get_camera()
	var ro: Vector3 = cam.project_ray_origin(screen_pos)
	var rd: Vector3 = cam.project_ray_normal(screen_pos)
	var hit: Variant = Plane(Vector3.UP, 0.085).intersects_ray(ro, rd)
	if hit == null: return mouse_desk
	var v3: Vector3 = hit as Vector3
	return Vector2(clampf(v3.x, -1.35, 1.35), clampf(v3.z, -0.82, 0.82))

func _find_tile_at(p2: Vector2, pad_mult: float = 1.35) -> int:
	for i in range(tiles.size() - 1, -1, -1):
		var t: Dictionary = tiles[i]
		if not bool(t["alive"]): continue
		var tp: Vector2 = t["pos"] as Vector2
		var th: Vector2 = (t["half"] as Vector2) * pad_mult
		if absf(p2.x - tp.x) <= th.x and absf(p2.y - tp.y) <= th.y:
			return i
	return -1

func _find_tile_by_id(tid: String) -> Dictionary:
	for i in range(tiles.size()-1,-1,-1):
		if tiles[i].id == tid: return tiles[i]
	return {}

var touch_id := -1
var touch_input := false
var box_mode := false
var still_time := 0.

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		await AudioDirector.finish()
		get_tree().quit()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		_cancel_pointer()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		if journal_panel.visible: journal_panel.visible=false
		elif phase == Phase.TITLE:
			await AudioDirector.finish()
			get_tree().quit()
		else: _go_home()

func _cancel_pointer() -> void:
	lmb_down = false
	l6_hold_start = -1
	l6_hold_t = 0.0
	rmb_down = false
	dragging_boxed = false
	dragging_tile_idx = -1
	boxing = false
	prying_seam = false
	touch_id = -1
	slash_trail.visible = false
	marquee_mesh.visible = false
	if phase == Phase.LETTER and is_instance_valid(letter): letter.cancel()

# Capture the release even if a drag ends over a button. Only begin on the desk.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.index == touch_id and not event.pressed:
		touch_id = -1
		if event.canceled: _cancel_pointer()
		else: _pointer_up(event.position,rmb_down)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and not event.pressed and touch_id == -1:
		if event.button_index == MOUSE_BUTTON_LEFT and (lmb_down or (box_mode and rmb_down) or (phase==Phase.LETTER and letter.dragging)):
			_pointer_up(event.position,false)
		elif event.button_index == MOUSE_BUTTON_RIGHT and rmb_down:
			_pointer_up(event.position,true)

func _unhandled_input(event: InputEvent) -> void:
	if journal_panel.visible or phase not in [Phase.LETTER, Phase.PLAY, Phase.ENTER_READY]: return
	if event is InputEventScreenTouch:
		if not event.pressed or touch_id != -1: return
		touch_input = true
		touch_id = event.index
		_pointer_down(event.position,false)
	elif event is InputEventScreenDrag:
		if event.index == touch_id: _pointer_move(event.position)
	elif touch_id == -1 and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseMotion:
			_pointer_move(event.position)
		elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			touch_input = false
			_pointer_down(event.position,event.button_index==MOUSE_BUTTON_RIGHT)

func _pointer_down(pos: Vector2, right: bool) -> void:
	if phase == Phase.LETTER:
		if not right: letter.down(letter.to_paper(desk_world.cam,pos))
		return
	mouse_desk = _ray_to_desk(pos)
	prev_mouse_desk = mouse_desk
	cur_pos = mouse_desk
	still_time = 0.
	if right or box_mode: _on_rmb_down(mouse_desk)
	else:
		_on_lmb_down(mouse_desk)
		if level_idx == 5 and phase == Phase.PLAY: _update_final_hold(0.)

func _pointer_move(pos: Vector2) -> void:
	if phase == Phase.LETTER:
		letter.move(letter.to_paper(desk_world.cam,pos))
		return
	mouse_desk = _ray_to_desk(pos)
	if not touch_input: desk_world.set_parallax(pos/get_viewport().get_visible_rect().size*2.-Vector2.ONE)

func _pointer_up(pos: Vector2, right: bool) -> void:
	if phase == Phase.LETTER:
		letter.up(letter.to_paper(desk_world.cam,pos))
		return
	mouse_desk = _ray_to_desk(pos)
	if right or box_mode:
		box_end = mouse_desk
		_on_rmb_up(mouse_desk)
		box_mode = false
		box_btn.text = "框选"
	else:
		if dragging_boxed: _move_box()
		_on_lmb_up(mouse_desk)

func _move_box() -> void:
	var dm := mouse_desk - box_drag_last
	box_drag_last = mouse_desk
	for bi in boxed_tile_idxs:
		var t: Dictionary = tiles[bi]
		var np: Vector2 = t.pos + dm
		t.pos = np
		(t.node as Node3D).position = Vector3(np.x, .06, np.y)

func _on_lmb_down(p2: Vector2) -> void:
	lmb_down = true
	lmb_start_desk = p2
	if phase == Phase.ENTER_READY:
		if p2.distance_to(Vector2(DeskWorld.ARENA_HALF_X + 0.16, 0.0)) < 0.30:
			_slam_enter_finale()
		return
	if phase != Phase.PLAY or level_solved: return

	# If we have boxed tiles already captured, clicking near them drags the whole box!
	if boxed_tile_idxs.size() > 0:
		for bi in boxed_tile_idxs:
			if bi < tiles.size() and bool(tiles[bi]["alive"]) and p2.distance_to(tiles[bi]["pos"] as Vector2) < 0.34:
				dragging_boxed = true
				box_drag_last = p2
				AudioDirector.play("click", cur_sound_vol)
				return
		boxed_tile_idxs.clear()

	# Level 3 seam pry check (generous 1.4x zone between 没 & 事!)
	if level_idx == 2 and not seam_wedged and p2.distance_to(Vector2(-0.27, -0.06)) < 0.16:
		prying_seam = true
		AudioDirector.play("scratch", -8.0, 0.06, 0.95)
		return

	# Check draggable tile pickup
	var ti := _find_tile_at(p2, 1.30)
	if ti >= 0 and bool(tiles[ti]["draggable"]):
		dragging_tile_idx = ti
		AudioDirector.play("click", cur_sound_vol, 0.06, cur_sound_pitch)

func _on_lmb_up(p2: Vector2) -> void:
	# Account for the last segment when a whole swipe fits between physics ticks.
	if phase == Phase.PLAY and not level_solved:
		if level_idx == 5: _update_final_hold(0.)
		elif _can_slash() and p2.distance_to(prev_mouse_desk) > .02:
			_sweep(prev_mouse_desk, p2)
	lmb_down = false
	l6_hold_start = -1
	l6_hold_t = 0.0
	slash_trail.visible = false
	if prying_seam:
		prying_seam = false
		if seam_gap > 0.35 and not seam_wedged:
			seam_close_t = 5.0 # Generous 5s window!
	if dragging_boxed:
		dragging_boxed = false
		_check_boxed_drop()
	if dragging_tile_idx >= 0:
		var idx := dragging_tile_idx
		dragging_tile_idx = -1
		_check_tile_drop(idx, p2)

func _on_rmb_down(p2: Vector2) -> void:
	rmb_down = true
	if phase != Phase.PLAY or level_solved: return
	if love_level < 3:
		_show_quote("这一页只要划字或拖字。", 2.0)
		return
	boxing = true
	box_start = p2
	box_end = p2
	boxed_tile_idxs.clear()

func _on_rmb_up(_p2: Vector2) -> void:
	rmb_down = false
	if not boxing: return
	boxing = false
	marquee_mesh.visible = false
	var min_x := minf(box_start.x, box_end.x) - 0.08
	var max_x := maxf(box_start.x, box_end.x) + 0.08
	var min_z := minf(box_start.y, box_end.y) - 0.08
	var max_z := maxf(box_start.y, box_end.y) + 0.08
	boxed_tile_idxs.clear()
	for i in range(tiles.size()):
		var t: Dictionary = tiles[i]
		if not bool(t["alive"]) or not bool(t["boxable"]): continue
		var tp: Vector2 = t["pos"] as Vector2
		if tp.x >= min_x and tp.x <= max_x and tp.y >= min_z and tp.y <= max_z:
			boxed_tile_idxs.append(i)
	if boxed_tile_idxs.size() > 0:
		AudioDirector.play("unlock", -4.0, 0.04, 1.15)
		_show_quote("圈住了，按住红框里的字拖走。", 2.4)

func _can_slash() -> bool:
	return lmb_down and dragging_tile_idx < 0 and not prying_seam and not dragging_boxed

func _sweep(a: Vector2, b: Vector2) -> void:
	var samples := maxi(3,ceili(a.distance_to(b)/.08))
	for i in range(1, samples+1):
		if not lmb_down or level_solved: break
		_try_slash_at(a.lerp(b, float(i)/samples))

func _try_slash_at(p2: Vector2) -> void:
	var ti := _find_tile_at(p2, 1.15)
	if ti < 0: return
	var t: Dictionary = tiles[ti]
	if bool(t["bolted"]):
		AudioDirector.play("boing", -3.0, 0.06, 1.3)
		desk_world.shake(0.008)
		_show_quote("「%s」被铁钉死死钉住了，划不动！试试拖动别的字？" % str(t["text"]), 2.6)
		lmb_down = false
		return
	if not bool(t["slashable"]): return

	# Level 4 magnet protection check!
	if level_idx == 3 and (str(t["id"]) == "l4_shun" or str(t["id"]) == "l4_lu") and l4_magnet_active:
		AudioDirector.play("boing", -4.0, 0.06, 1.2)
		_show_quote("先框选「不用麻烦了」，把它拖到桌边。", 2.8)
		lmb_down = false
		return

	_split_and_remove_tile(t)
	level_idle_t = 0.0

	# Level 1 causality: RegenSource「总觉得」!
	if level_idx == 0:
		if str(t["id"]) == "l1_bad" and _find_tile_by_id("l1_root").alive:
			l1_regen_pending = true
			l1_regen_timer = 0.95
			_show_quote("只要「总觉得」还在，后面的话就会长回来。", 2.6)
		elif _find_tile_by_id("l1_bad").alive:
			_show_quote("再划掉「什么都没做好」。", 2.6)
		else:
			l1_regen_pending = false
			_spawn_word_tile("l1_good", "煮面加俩蛋", Vector2(0.24, -0.04), Vector3(0.46, 0.10, 0.18), Color("E5B654"), COL_INK, Color("FAF0D4"), 62, {"emit": Color("F0AC3E")})
			_complete_level(0)
	elif level_idx == 3 and (str(t["id"]) == "l4_shun" or str(t["id"]) == "l4_lu"):
		var other_id := "l4_lu" if str(t["id"]) == "l4_shun" else "l4_shun"
		var ot := _find_tile_by_id(other_id)
		if not ot.is_empty() and bool(ot["alive"]): _split_and_remove_tile(ot)
		_spawn_word_tile("l4_truth", "反方向坐了三站地铁", Vector2(-0.18, -0.14), Vector3(0.76, 0.11, 0.20), Color("E5B654"), COL_INK, Color("FAF0D4"), 56, {"emit": Color("F0AC3E")})
		_complete_level(0)

func _check_tile_drop(idx: int, p2: Vector2) -> void:
	var t: Dictionary = tiles[idx]
	if not bool(t["alive"]): return
	var tid: String = str(t["id"])
	level_idle_t = 0.0

	# Level 2: Drag「我」right of bolted「不」-> 「不，我值得被爱」!
	if level_idx == 1 and tid == "l2_wo":
		if p2.x > -0.20 and absf(p2.y + 0.04) < 0.26:
			t["pos"] = Vector2(-0.04, -0.04)
			(t["node"] as Node3D).position = Vector3(-0.04, 0.010, -0.04)
			var bu := _find_tile_by_id("l2_bu")
			if not bu.is_empty():
				bu["pos"] = Vector2(-0.34, -0.04)
				(bu["node"] as Node3D).position = Vector3(-0.34, 0.010, -0.04)
			var zd := _find_tile_by_id("l2_zhide")
			if not zd.is_empty(): (zd["node"] as Node3D).position.x = 0.24
			var ba := _find_tile_by_id("l2_beiai")
			if not ba.is_empty(): (ba["node"] as Node3D).position.x = 0.58
			_complete_level(2)
			return

	# Level 3: Drop「。」into open「没｜事」gap as physical doorstop!
	if level_idx == 2 and tid == "l3_dot":
		if seam_gap > 0.30 and p2.distance_to(Vector2(-0.27, -0.06)) < 0.26:
			seam_wedged = true
			seam_gap = 1.0
			seam_bar_root.visible = false
			t["pos"] = Vector2(-0.27, -0.06)
			t["draggable"] = false
			(t["node"] as Node3D).position = Vector3(-0.27, 0.010, -0.06)
			AudioDirector.play("thud", -2.0)
			_spawn_word_tile("l3_truth", "其实我在等你", Vector2(-0.27, 0.22), Vector3(0.56, 0.11, 0.19), Color("E5B654"), COL_INK, Color("FAF0D4"), 62, {"emit": Color("F0AC3E")})
			_complete_level(3)
			return

	# Level 6: Decoys shatter in blank!
	if level_idx == 5 and (tid == "l6_d1" or tid == "l6_d2" or tid == "l6_d3"):
		if p2.distance_to(Vector2(-0.36, -0.10)) < 0.26:
			_split_and_remove_tile(t)
			var msg := "「%s」碎了。试试在空格里直接按住一秒。" % str(t["text"])
			_show_quote(msg, 3.6)
			return

	# Snap gently back to desk plane
	var clamped := Vector2(clampf(p2.x, -0.92, 0.92), clampf(p2.y, -0.48, 0.48))
	t["pos"] = clamped
	(t["node"] as Node3D).position = Vector3(clamped.x, 0.010, clamped.y)

func _check_boxed_drop() -> void:
	for bi in boxed_tile_idxs:
		if bi >= tiles.size() or not bool(tiles[bi]["alive"]): continue
		var t: Dictionary = tiles[bi]
		var tp: Vector2 = t["pos"] as Vector2
		if level_idx == 3 and str(t["id"]) == "l4_mag":
			if tp.x > 0.68 or tp.x < -0.90 or absf(tp.y) > 0.44:
				_split_and_remove_tile(t)
				l4_magnet_active = false
				_show_quote("现在，划开「顺路」看看。", 3.0)
				return
		elif level_idx == 4 and str(t["id"]) == "l5_ai":
			if tp.distance_to(Vector2(-0.14, -0.32)) < 0.26:
				t["pos"] = Vector2(-0.14, -0.32)
				t["shy"] = false; t["boxable"] = false
				(t["node"] as Node3D).position = Vector3(-0.14, 0.010, -0.32)
				boxed_tile_idxs.clear()
				_complete_level(0)
				return
		# Keep a missed drop within reach for another drag.
		t.pos = tp.clamp(Vector2(-.78,-.42),Vector2(.78,.42))
		(t.node as Node3D).position = Vector3(t.pos.x,.010,t.pos.y)

# ============================================================
# 60Hz PHYSICS & ANIMATION LOOP
# ============================================================
func _sync_cursor() -> void:
	cursor_node.position = Vector3(cur_pos.x, 0.012, cur_pos.y)
	desk_world.cursor_light.position = Vector3(cur_pos.x, 0.15, cur_pos.y)
	if halo1 != null and halo1.visible: halo1.rotation_degrees.y = clock * 75.0
	if halo2 != null and halo2.visible: halo2.rotation_degrees.y = -clock * 110.0

func _physics_process(delta: float) -> void:
	clock += delta
	if quote_t > 0.0:
		quote_t -= delta
		if quote_t <= 0.0: quote_banner.visible = false

	if phase == Phase.LETTER or journal_panel.visible: return
	if phase == Phase.TITLE:
		if not capture_mode: cur_pos.x = .623 + sin(clock * 2.2) * .014
		_sync_cursor()
		return
	if phase == Phase.END:
		_sync_cursor()
		return

	# Pure-mouse smooth cursor follow (ZERO WASD!)
	var step := mouse_desk - prev_mouse_desk
	mouse_speed = step.length() / maxf(delta, 0.001)
	if not boxing:
		cur_pos = cur_pos.lerp(mouse_desk, clampf(delta * 24.0, 0.0, 1.0))
	cursor_body.rotation.z = lerpf(cursor_body.rotation.z, clampf(-step.x * 8.0, -0.38, 0.38), clampf(delta * 14.0, 0.0, 1.0))
	_sync_cursor()

	if phase == Phase.ENTER_READY:
		var cap: Node3D = desk_world.get_enter_cap()
		if cap != null: cap.position.y = enter_cap_home_y + sin(clock * 8.0) * 0.008
		return

	if level_idx == 3: _update_threads()
	if level_solved: return
	if touch_id>=0 and lmb_down and level_idx in [3,4] and not dragging_boxed:
		if lmb_start_desk.distance_to(mouse_desk)>.045: still_time = -1.
		if still_time>=0.:
			still_time += delta
			if still_time>=.28:
				lmb_down = false
				_on_rmb_down(lmb_start_desk)
				_show_quote("框选中，拖出红框后松手。",1.3)
	level_idle_t += delta

	# Gentle breathing highlight after 14s idle
	if level_idle_t > 14.0:
		var pulse := 0.012 * (0.5 + 0.5 * sin(clock * 5.0))
		for t in tiles:
			if bool(t["alive"]) and bool(t["hint_key"]):
				(t["node"] as Node3D).position.y = 0.010 + pulse

	# 1. Fast Swipe Slash Blade (3-step swept sampling along ACTUAL raw mouse segment — zero lag whiff!)
	var prev_m := prev_mouse_desk
	if _can_slash() and mouse_speed > 0.55:
		var p0 := Vector3(prev_m.x, 0.15, prev_m.y)
		var p1 := Vector3(mouse_desk.x, 0.15, mouse_desk.y)
		var d := p0.distance_to(p1)
		if d > 0.015:
			slash_trail.visible = true
			slash_trail.position = (p0 + p1) * 0.5
			slash_trail.scale = Vector3(0.014, 1.0, minf(d * 1.6, 0.36))
			slash_trail.look_at(p1, Vector3.UP)
		_sweep(prev_m, mouse_desk)
	else:
		slash_trail.visible = false
	prev_mouse_desk = mouse_desk

	# 2. Single Tile Drag
	if dragging_tile_idx >= 0 and dragging_tile_idx < tiles.size():
		var t: Dictionary = tiles[dragging_tile_idx]
		if bool(t["alive"]):
			var np := (t["pos"] as Vector2).lerp(mouse_desk, clampf(delta * 18.0, 0.0, 1.0))
			t["pos"] = np
			(t["node"] as Node3D).position = Vector3(np.x, 0.065, np.y)

	# 3. Right-Click Marquee Box + Boxed Drag
	if boxing:
		box_end = mouse_desk
		var cx := (box_start.x + box_end.x) * 0.5
		var cz := (box_start.y + box_end.y) * 0.5
		var bw := maxf(0.04, absf(box_end.x - box_start.x))
		var bz := maxf(0.04, absf(box_end.y - box_start.y))
		marquee_mesh.visible = true
		marquee_mesh.position = Vector3(cx, 0.025, cz)
		marquee_mesh.scale = Vector3(bw, 1.0, bz)
	elif dragging_boxed:
		_move_box()
	if not boxing and not boxed_tile_idxs.is_empty():
		var held: Dictionary = tiles[boxed_tile_idxs[0]]
		marquee_mesh.visible = held.alive
		marquee_mesh.position = Vector3(held.pos.x,.018,held.pos.y)
		marquee_mesh.scale = Vector3(held.sz.x+.08,1.,held.sz.z+.08)
	elif not boxing:
		marquee_mesh.visible = false

	# 4. Level-Specific Live Mechanics
	if level_idx == 0 and l1_regen_pending:
		l1_regen_timer -= delta
		if l1_regen_timer <= 0.0:
			l1_regen_pending = false
			var root_t := _find_tile_by_id("l1_root")
			if not root_t.is_empty() and bool(root_t["alive"]):
				_spawn_word_tile("l1_bad", "什么都没做好", Vector2(0.28, -0.04), Vector3(0.58, 0.095, 0.18), Color("36302D"), COL_CREAM, Color("26211F"), 58, {"slashable": true})
				AudioDirector.play("boing", -6.0)
	elif level_idx == 2:
		var holding_dot := (dragging_tile_idx >= 0 and str(tiles[dragging_tile_idx]["id"]) == "l3_dot")
		if prying_seam:
			seam_gap = minf(1.0, seam_gap + delta * 1.45)
			seam_close_t = 5.0
		elif not seam_wedged and seam_gap > 0.0:
			# Pause closing while player carries「。」near the gap — zero hand-speed frustration!
			if not (holding_dot and mouse_desk.distance_to(Vector2(-0.27, -0.06)) < 0.55):
				seam_close_t = maxf(0.0, seam_close_t - delta)
				seam_gap = clampf(seam_close_t / 5.0, 0.0, 1.0)
		var mei := _find_tile_by_id("l3_mei")
		var shi := _find_tile_by_id("l3_shi")
		if not mei.is_empty() and not shi.is_empty():
			var spread := seam_gap * 0.14
			(mei["node"] as Node3D).position.x = -0.40 - spread
			(shi["node"] as Node3D).position.x = -0.14 + spread
		if seam_bar_root != null:
			seam_bar_root.visible = (seam_gap > 0.05 and not seam_wedged)
			seam_bar_fill.scale.x = maxf(0.04, seam_gap)
	elif level_idx == 4:
		# Shy fleeing「爱」(only freezes when「爱」ITSELF is actually captured in boxed_tile_idxs!)
		var ai_idx := -1
		for i in range(tiles.size()):
			if str(tiles[i]["id"]) == "l5_ai": ai_idx = i; break
		if ai_idx >= 0:
			var ai: Dictionary = tiles[ai_idx]
			if bool(ai["alive"]) and bool(ai["shy"]) and not (ai_idx in boxed_tile_idxs):
				var ap: Vector2 = ai["pos"] as Vector2
				var diff := ap - cur_pos
				if diff.length() < 0.34 and not boxing and (not touch_input or touch_id>=0):
					var flee_dir := diff.normalized() if diff.length() > 0.01 else Vector2.RIGHT
					ap = Vector2(clampf(ap.x + flee_dir.x * 0.85 * delta, -0.78, 0.78), clampf(ap.y + flee_dir.y * 0.85 * delta, -0.12, 0.44))
					ai["pos"] = ap
					(ai["node"] as Node3D).position = Vector3(ap.x, 0.010, ap.y)
	elif level_idx == 5:
		_update_final_hold(delta)

func _update_final_hold(delta: float) -> void:
	if not lmb_down or dragging_tile_idx >= 0 or mouse_desk.distance_to(Vector2(-.36,-.10)) >= .22:
		l6_hold_start = -1
		l6_hold_t = 0.
		l6_hold_ring.visible = false
		return
	var now := Time.get_ticks_msec()
	if l6_hold_start < 0: l6_hold_start = now
	l6_hold_t = maxf(l6_hold_t + delta, (now-l6_hold_start)/1000.)
	l6_hold_ring.visible = l6_hold_t < .8
	if l6_hold_ring.visible:
		var radius := .3 + .9*l6_hold_t/.8
		l6_hold_ring.scale = Vector3(radius,1.,radius)
	else:
		_spawn_word_tile("l6_wo", "我", Vector2(-0.36, -0.10), Vector3(0.24, 0.12, 0.22), Color("DC4233"), Color("FFF5E0"), Color("C83526"), 102, {"emit": Color("FF5C42")})
		_complete_level(4)

# ============================================================
# END: HD 《爱意回执单》
# ============================================================
func _build_end_receipt() -> void:
	_set_tip("")
	cursor_node.visible = true
	cur_pos = Vector2(-0.57, 0.08)
	_sync_cursor()
	_apply_love_level(4, false)
	_render_receipt_content(receipt_vp)

	receipt_card_3d = Node3D.new()
	receipt_card_3d.position = Vector3(0.02, 0.0, 0.14)
	receipt_card_3d.rotation_degrees = Vector3(-12.0, -2.0, 0.0)
	receipt_card_3d.scale = Vector3(1.18,1.15,1.)
	act_root.add_child(receipt_card_3d)

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(0.55,0.64,0.014)
	body.mesh = bm; body.material_override = ModelSlots.make_material(Color("F0E8D6"), 0.72, 0.0)
	body.position.y = 0.02; receipt_card_3d.add_child(body)

	var frame := MeshInstance3D.new()
	var fbm := BoxMesh.new(); fbm.size = Vector3(0.57,0.66,0.011)
	frame.mesh = fbm; frame.material_override = ModelSlots.make_material(Color("7D5A3C"), 0.54, 0.08)
	frame.position = Vector3(0.0, 0.02, -0.005); receipt_card_3d.add_child(frame)

	var face := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(0.54, 0.63)
	face.mesh = pm; face.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var fm := StandardMaterial3D.new()
	fm.albedo_texture = receipt_vp.get_texture()
	fm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	face.material_override = fm; face.position = Vector3(0.0, 0.02, 0.009)
	receipt_card_3d.add_child(face)

	var rtw := _track_tw(create_tween().set_parallel())
	rtw.tween_property(body, "position:y", 0.31, 0.48).set_trans(Tween.TRANS_BACK)
	rtw.tween_property(frame, "position:y", 0.31, 0.48).set_trans(Tween.TRANS_BACK)
	rtw.tween_property(face, "position:y", 0.31, 0.48).set_trans(Tween.TRANS_BACK)

func _setup_export_viewports() -> void:
	receipt_vp = _create_receipt_vp(Vector2i(1024, 1360))

func _create_receipt_vp(sz: Vector2i) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = sz; vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	return vp

func _render_receipt_content(vp: SubViewport) -> void:
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	for c in vp.get_children():
		vp.remove_child(c); c.queue_free()
	var s: float = float(vp.size.x) / 512.0
	var bg := ColorRect.new(); bg.color = Color("F5EEE0"); bg.size = Vector2(vp.size); vp.add_child(bg)
	var border := Panel.new()
	border.position = Vector2(18, 18) * s; border.size = Vector2(476, 644) * s
	border.add_theme_stylebox_override("panel", _hud_style(Color("FAF5EA"), int(10 * s), Color(COL_INK, 0.18), maxi(1, int(2 * s))))
	vp.add_child(border)
	var title := Label.new()
	title.text = "爱意回执单"; title.position = Vector2(36, 32) * s; title.size = Vector2(320, 48) * s
	title.add_theme_font_override("font", font_bold); title.add_theme_font_size_override("font_size", int(30 * s))
	title.add_theme_color_override("font_color", COL_INK); border.add_child(title)
	var dt := Time.get_date_dict_from_system()
	var sp := Panel.new()
	sp.position = Vector2(368, 22) * s; sp.size = Vector2(82, 82) * s; sp.pivot_offset = Vector2(41, 41) * s; sp.rotation = 0.16
	sp.add_theme_stylebox_override("panel", _hud_style(Color(COL_RED, 0.08), int(41 * s), COL_RED, maxi(2, int(3 * s))))
	border.add_child(sp)
	var slb := Label.new()
	slb.text = "已落笔\n%02d.%02d" % [dt.month, dt.day]; slb.set_anchors_preset(Control.PRESET_FULL_RECT)
	slb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; slb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	slb.add_theme_font_override("font", font_bold); slb.add_theme_font_size_override("font_size", int(15 * s))
	slb.add_theme_color_override("font_color", COL_RED); sp.add_child(slb)

	var y := 112.0
	for i in range(SoulLedger.entries.size()):
		var e: Dictionary = SoulLedger.entries[i]
		var tag := Label.new(); tag.text = str(e["tag"]); tag.position = Vector2(34, y) * s; tag.size = Vector2(280, 24) * s
		tag.add_theme_font_override("font", font_bold); tag.add_theme_font_size_override("font_size", int(21 * s))
		tag.add_theme_color_override("font_color", COL_RED); border.add_child(tag)
		var old_lb := Label.new(); old_lb.text = str(e["struck"]); old_lb.position = Vector2(34, y + 25) * s; old_lb.size = Vector2(408, 30) * s
		old_lb.add_theme_font_override("font", font_main); old_lb.add_theme_font_size_override("font_size", int(23 * s))
		old_lb.add_theme_color_override("font_color", COL_MUTED); border.add_child(old_lb)
		var strike := ColorRect.new(); strike.color = Color(COL_RED, 0.72); strike.position = Vector2(32, y + 40) * s
		strike.size = Vector2(font_main.get_string_size(e.struck,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x + 4.0, 1.6) * s; border.add_child(strike)
		var hl := ColorRect.new(); hl.color = Color(242 / 255.0, 214 / 255.0, 140 / 255.0, 0.85); hl.position = Vector2(30, y + 60) * s; hl.size = Vector2(416, 56) * s; border.add_child(hl)
		var kept := Label.new(); kept.text = str(e["kept"]); kept.position = Vector2(38, y + 64) * s; kept.size = Vector2(400, 50) * s
		kept.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY; kept.add_theme_font_override("font", font_bold)
		kept.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		kept.add_theme_font_size_override("font_size", int(26 * s)); kept.add_theme_color_override("font_color", COL_INK); border.add_child(kept)
		if i < SoulLedger.entries.size()-1:
			var div := ColorRect.new(); div.color = Color(COL_MUTED, 0.22); div.position = Vector2(34, y + 132) * s; div.size = Vector2(408, 1.5) * s; border.add_child(div)
		y += 148.0

	var foot := Label.new()
	foot.text = ""
	foot.position = Vector2(34, 587) * s
	foot.size = Vector2(408, 30) * s
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_theme_font_override("font", font_main)
	foot.add_theme_font_size_override("font_size", int(21 * s))
	foot.add_theme_color_override("font_color", COL_INK)
	border.add_child(foot)

func save_receipt_png(path: String) -> Error:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := receipt_vp.get_texture().get_image()
	if img == null: return ERR_CANT_ACQUIRE_RESOURCE
	return img.save_png(path)

func _on_save_receipt_png() -> void:
	var dt := Time.get_datetime_dict_from_system()
	var path := "user://my_three_sentences_%04d%02d%02d_%02d%02d%02d.png" % [dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second]
	var result := await save_receipt_png(path)
	if result == OK:
		var abs_p := ProjectSettings.globalize_path(path)
		AudioDirector.play("unlock", -4.0)
		if OS.has_feature("mobile"):
			_show_quote("已保存到应用私有目录。想留在相册，可以直接截屏。")
		else:
			_show_quote("已保存高清回执  " + abs_p.get_file())
			OS.shell_open(abs_p.get_base_dir())
	elif result == ERR_CANT_ACQUIRE_RESOURCE:
		_show_quote("未能读取图片，请稍后重试。")
	else:
		_show_quote("保存失败，请检查设备可用空间。")

# ============================================================
# --smoke-test & --capture-shots (8 Forward+ 1280x720 shots)
# ============================================================
func _run_smoke_test() -> void:
	var r: Dictionary = {
		"ok": true, "l1_regen_works": false, "l1_root_clears": false,
		"l2_iron_blocks": false, "l2_reorder_lv2": false, "l3_wedge_lv3": false,
		"l4_magnet_blocks": false, "l4_box_slash": false, "l5_shy_flees": false,
		"l5_box_trap_slot": false, "l6_decoy_shatters": false, "l6_cursor_wo_lv4": false,
		"l6_enter_slammed": false, "receipt_rows": 0
	}
	var dt := 1.0 / 60.0
	_start_fresh_run()

	# L1: slash bad before root -> regens; slash root then bad -> clears!
	_try_slash_at(Vector2(0.28, -0.04))
	r["l1_regen_works"] = l1_regen_pending
	for _s in range(65): _physics_process(dt)
	_try_slash_at(Vector2(-0.48, -0.04))
	_try_slash_at(Vector2(0.28, -0.04))
	r["l1_root_clears"] = level_solved

	# L2: iron bolt blocks slash; drag「我」past「不」-> Lv.2!
	_load_level(1)
	_try_slash_at(Vector2(-0.24, -0.04))
	r["l2_iron_blocks"] = bool(_find_tile_by_id("l2_bu")["alive"])
	_check_tile_drop(0, Vector2(-0.04, -0.04))
	r["l2_reorder_lv2"] = (level_solved and love_level == 2)

	# L3: pry seam -> drop「。」-> Lv.3!
	_load_level(2)
	seam_gap = 0.9
	_check_tile_drop(3, Vector2(-0.27, -0.06))
	r["l3_wedge_lv3"] = (level_solved and seam_wedged and love_level == 3)

	# L4: magnet blocks slash; box drop off desk -> slash succeeds!
	_load_level(3)
	_try_slash_at(Vector2(-0.32, -0.14))
	r["l4_magnet_blocks"] = bool(_find_tile_by_id("l4_shun")["alive"])
	boxed_tile_idxs = [2]
	tiles[2]["pos"] = Vector2(0.86, 0.22)
	_check_boxed_drop()
	_try_slash_at(Vector2(-0.32, -0.14))
	r["l4_box_slash"] = level_solved

	# L5: shy「爱」flees direct cursor; remote box traps & slots it!
	_load_level(4)
	var ai0: Vector2 = _find_tile_by_id("l5_ai")["pos"] as Vector2
	cur_pos = ai0 + Vector2(-0.10, 0.0); mouse_desk = cur_pos
	for _s in range(15): _physics_process(dt)
	r["l5_shy_flees"] = ((_find_tile_by_id("l5_ai")["pos"] as Vector2).distance_to(ai0) > 0.05)
	boxed_tile_idxs = [4]
	tiles[4]["pos"] = Vector2(-0.14, -0.32)
	_check_boxed_drop()
	r["l5_box_trap_slot"] = level_solved

	# L6: decoy shatters; cursor holds in blank ->「我」+ Lv.4 -> slam Enter!
	_load_level(5)
	_check_tile_drop(1, Vector2(-0.36, -0.10))
	r["l6_decoy_shatters"] = (not bool(tiles[1]["alive"]))
	cur_pos = Vector2(-0.36, -0.10); mouse_desk = cur_pos; lmb_down = true
	for _s in range(55): _physics_process(dt)
	lmb_down = false
	r["l6_cursor_wo_lv4"] = (love_level == 4 and phase == Phase.ENTER_READY)
	_slam_enter_finale()
	r["l6_enter_slammed"] = (phase == Phase.END)
	r["receipt_rows"] = SoulLedger.entries.size()

	r["ok"] = (
		bool(r["l1_regen_works"]) and bool(r["l1_root_clears"]) and bool(r["l2_iron_blocks"]) and
		bool(r["l2_reorder_lv2"]) and bool(r["l3_wedge_lv3"]) and bool(r["l4_magnet_blocks"]) and
		bool(r["l4_box_slash"]) and bool(r["l5_shy_flees"]) and bool(r["l5_box_trap_slot"]) and
		bool(r["l6_decoy_shatters"]) and bool(r["l6_cursor_wo_lv4"]) and bool(r["l6_enter_slammed"]) and
		int(r["receipt_rows"]) == 3
	)
	print("V7_SMOKE_JSON:" + JSON.stringify(r))
	get_tree().quit(0 if bool(r["ok"]) else 1)

func _run_capture_shots() -> void:
	var out_dir := ProjectSettings.globalize_path("user://shots_v7")
	print("Screenshots ", out_dir)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var save := func(fname: String):
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir + "/" + fname)

	_goto_phase(Phase.TITLE)
	await save.call("01_title.png")

	_start_fresh_run()
	cur_pos = Vector2(-0.44, 0.14); _sync_cursor()
	await save.call("02_l1_regen.png")

	_load_level(1)
	cur_pos = Vector2(-0.56, -0.04); _sync_cursor()
	await save.call("03_l2_iron_flip.png")
	_check_tile_drop(0, Vector2(-0.04, -0.04))

	_load_level(2)
	seam_gap = 0.85
	(tiles[0]["node"] as Node3D).position.x = -0.52
	(tiles[1]["node"] as Node3D).position.x = -0.02
	seam_bar_root.visible = true; seam_bar_fill.scale.x = 0.85
	cur_pos = Vector2(0.56, 0.04); _sync_cursor()
	await save.call("04_l3_period_wedge.png")
	_check_tile_drop(3, Vector2(-0.27, -0.06))

	_load_level(3)
	marquee_mesh.visible = true
	marquee_mesh.position = Vector3(0.18, 0.025, 0.22); marquee_mesh.scale = Vector3(0.66, 1.0, 0.28)
	cur_pos = Vector2(0.50, 0.34); _sync_cursor()
	await save.call("05_l4_magnet_box.png")
	SoulLedger.record_act(2, str(LevelData.JOURNAL_DEFAULTS["a2_struck"]), str(LevelData.JOURNAL_DEFAULTS["a2_kept"]), "二 · 认出被爱")

	_load_level(4)
	cur_pos = Vector2(-0.24, 0.34); _sync_cursor()
	await save.call("06_l5_shy_box.png")

	_load_level(5)
	_spawn_word_tile("l6_wo", "我", Vector2(-0.36, -0.10), Vector3(0.24, 0.12, 0.22), Color("DC4233"), Color("FFF5E0"), Color("C83526"), 102, {"emit": Color("FF5C42")})
	_apply_love_level(4, false)
	phase = Phase.ENTER_READY
	_slam_enter_finale()
	await get_tree().create_timer(0.35).timeout
	await save.call("07_l6_finale.png")

	_goto_phase(Phase.END)
	_clear_fx()
	await get_tree().create_timer(0.85).timeout
	await save.call("08_end_receipt.png")
	await AudioDirector.finish()
	get_tree().quit(0)
