extends Node3D
## A three-gesture story. The only copy of the stroke lives on this sheet.
const Page := preload("res://scripts/letter_page.gd")
const Sheet := Vector2(1.91,1.04)
const Height := .019
const Fold := Rect2(200,247,1040,400)
signal prompt(text: String)
signal sealed(at: Vector3)
signal finished
signal light_changed(phase: String)
var page := Page.new()
var hinge: Node3D
var busy := false
var dragging := false
var start: Vector2
var fold := 0.0:
	set(value):
		fold = value
		hinge.rotation.x = PI * .94 * value
var pen: Node3D
var _hold_started := 0

func _ready() -> void:
	_mount(page, self, Page.SIZE, Vector3(0,Height,0))
	pen = preload("res://scripts/model_slots.gd").make("cursor_red", Vector3(.045,.119,.036))
	add_child(pen)
	_move_pen(Vector2(332,430))
	prompt.emit("横划虚线上的字，留下今晚想做的事")
	AudioDirector.play("forecast",-15.,0)

func _mount(content: Control, parent: Node3D, pixels: Vector2, at: Vector3) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(pixels)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	parent.add_child(vp)
	content.size = pixels
	vp.add_child(content)
	var plane := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = pixels * Sheet / Page.SIZE
	plane.mesh = mesh
	plane.position = at
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = vp.get_texture()
	mat.albedo_color = Color("C2BBB6") if OS.has_feature("mobile") else Color("E5DAD3")
	mat.roughness = 1.
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.metallic_specular = .08
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	plane.material_override = mat
	parent.add_child(plane)

func _on_desk(p: Vector2) -> Vector3:
	var local := (p/Page.SIZE - Vector2(.5,.5))*Sheet
	return Vector3(local.x,Height,local.y)

func _move_pen(p: Vector2) -> void:
	pen.position = _on_desk(p)+Vector3.UP*.003
	pen.visible = true

func to_paper(camera: Camera3D, screen: Vector2) -> Vector2:
	var hit: Vector3 = Plane(Vector3.UP,Height).intersects_ray(camera.project_ray_origin(screen),camera.project_ray_normal(screen))
	return (Vector2(hit.x,hit.z)/Sheet+Vector2(.5,.5))*Page.SIZE

func down(p: Vector2) -> void:
	if busy: return
	start = p
	match page.page:
		Page.Side.SUPPER:
			dragging = Page.STRIKE.grow_individual(260,70,380,70).has_point(p)
		Page.Side.NOTE:
			dragging = Fold.grow(45).has_point(p)
		Page.Side.LOVE:
			dragging = p.distance_to(Page.BLANK) <= 155.
			page.pressed = dragging
			_hold_started = Time.get_ticks_msec()
	if dragging: move(p)

func move(p: Vector2) -> void:
	if busy: return
	_move_pen(p)
	if not dragging: return
	match page.page:
		Page.Side.SUPPER:
			var q := Vector2(clampf(p.x,365,933), 339+clampf((p.y-339)*.54,-24.,24.))
			if page.stroke.is_empty() or page.stroke[-1].distance_to(q)>1.:
				if page.stroke.size()==1: AudioDirector.play("scratch",-5.,.04)
				page.stroke.append(q)
				page.paint()
		Page.Side.NOTE:
			fold = clampf((p.y-start.y)/360.,0.,1.)
		Page.Side.LOVE:
			if p.distance_to(Page.BLANK)>175.: cancel()

func cancel() -> void:
	dragging = false
	if busy: return
	if page.page == Page.Side.NOTE:
		fold = 0.
	elif page.page == Page.Side.SUPPER:
		page.stroke.clear()
	else:
		page.ink = 0.
		page.pressed = false
	page.paint()

func up(p: Vector2) -> void:
	if busy or not dragging: return
	move(p)
	if not dragging: return
	if page.page == Page.Side.LOVE:
		_update_hold(0.)
		if busy: return
	dragging = false
	match page.page:
		Page.Side.SUPPER:
			if absf(page.stroke[-1].x-page.stroke[0].x)<310.:
				cancel()
				prompt.emit("从「改」划到「再」，再松手")
				return
			_commit_supper()
		Page.Side.NOTE:
			if fold<.29:
				cancel()
				prompt.emit("按住纸条，往自己这边拉")
				return
			_open_note()
		Page.Side.LOVE:
			cancel()
			prompt.emit("在空格里多停一会儿，直到红线填满")

func _begin_change() -> Tween:
	busy = true
	pen.visible = false
	prompt.emit("")
	return create_tween()

func _reveal(progress: float) -> void:
	page.reveal = progress
	page.paint()

func _commit_supper() -> void:
	var tw := _begin_change()
	tw.tween_interval(.52)
	tw.tween_callback(func(): light_changed.emit("lamp"))
	tw.tween_method(_reveal,0.,1.,1.4)
	tw.tween_callback(func(): AudioDirector.play("ceramic_tap",-9.))
	tw.tween_interval(4.8)
	tw.tween_callback(_show_note)

func _show_note() -> void:
	AudioDirector.play("paper_rustle")
	light_changed.emit("night")
	page.page = Page.Side.NOTE
	page.reveal = 0.
	page.paint()
	hinge = Node3D.new()
	hinge.position = _on_desk(Vector2(720,Fold.end.y))+Vector3.UP*.012
	add_child(hinge)
	var flap := Page.new()
	flap.page = Page.Side.FLAP
	_mount(flap,hinge,Fold.size,Vector3(0,0,-Fold.size.y*Sheet.y/Page.SIZE.y*.5))
	busy = false
	prompt.emit("按住那张纸条，向下展开")

func _echo(progress: float) -> void:
	page.ink = progress
	var point := page.stroke[mini(floori(progress*page.stroke.size()),page.stroke.size()-1)]
	_move_pen(Vector2(261,549)+(point-Vector2(365,344))*(43./82.))
	page.paint()

func _open_note() -> void:
	var tw := _begin_change()
	AudioDirector.play("paper_rustle",-4.)
	tw.tween_property(self,"fold",1.,.48).set_trans(Tween.TRANS_SINE)
	tw.tween_property(hinge,"position:z",1.42,.65).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(hinge.queue_free)
	tw.tween_interval(1.9)
	tw.tween_callback(func(): AudioDirector.play("scratch",-4.,0.,.93))
	tw.tween_method(_echo,0.,1.,1.06)
	tw.tween_callback(func():
		pen.visible = false
		light_changed.emit("lamp"))
	tw.tween_method(_reveal,0.,1.,.84)
	tw.tween_interval(5.7)
	tw.tween_callback(_show_love)

func _show_love() -> void:
	page.page = Page.Side.LOVE
	page.ink = 0.
	page.reveal = 0.
	page.paint()
	light_changed.emit("morning")
	AudioDirector.play("page_flip",-9.)
	_move_pen(Page.BLANK+Vector2(0,46))
	prompt.emit("在空格里按住一秒，写完这句话")
	busy = false

func _process(delta: float) -> void:
	if not dragging or page.page != Page.Side.LOVE: return
	_update_hold(delta)

func _update_hold(delta: float) -> void:
	# A slow frame can encompass both a touch-down and its release.
	var elapsed := (Time.get_ticks_msec()-_hold_started)/1000.
	page.ink = minf(1.,maxf(page.ink+delta/.8,elapsed/.8))
	page.paint()
	if page.ink < 1.: return
	dragging = false
	var tw := _begin_change()
	AudioDirector.play("key_slam",-12.)
	sealed.emit(_on_desk(Vector2(1216,604)))
	tw.tween_method(_reveal,0.,1.,.52)
	tw.tween_interval(2.0)
	tw.tween_callback(func(): finished.emit())
