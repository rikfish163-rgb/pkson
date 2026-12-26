extends Control
## Ink coordinates are shared by the sheet, the pen and the ray hit test.
const FONT := preload("res://assets/fonts/PaperDesk.ttf")
const INK := Color("242D37")
const RED := Color("B33727")
const PENCIL := Color("6A5044")
const RULE := Color("B89E78",.44)
const SIZE := Vector2(1440,780)
const BLANK := Vector2(468,445)
const STRIKE := Rect2(354,252,572,157)
enum Side { SUPPER, NOTE, LOVE, FLAP }
var page := Side.SUPPER
var stroke := PackedVector2Array()
var reveal := 0.0
var ink := 0.0
var pressed := false
var paper := preload("res://scripts/model_slots.gd").make_paper_texture(Color("F8E6BF"),.083)

func paint() -> void:
	queue_redraw()
	(get_viewport() as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE

func _text(t: String, x: float, y: float, px: int, color := INK, centered := false) -> void:
	if centered: x -= FONT.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5
	draw_set_transform(Vector2(x,y),0.,Vector2(1.,1.16))
	draw_string(FONT,Vector2.ZERO,t,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)
	draw_set_transform(Vector2.ZERO)

func _stroke(points: PackedVector2Array, color: Color, width: float) -> void:
	draw_polyline(points,color,width,true)

func _dumpling(at: Vector2, angle: float, scale_by: float) -> void:
	draw_set_transform(at,angle,Vector2.ONE*scale_by)
	var dough := PackedVector2Array([Vector2(-56,15), Vector2(-46,-2),Vector2(-38,-16),Vector2(-31,-16),Vector2(-23,-25),Vector2(-12,-23),Vector2(-3,-30),Vector2(7,-25),Vector2(14,-27),Vector2(25,-21),Vector2(28,-14),Vector2(40,-11),Vector2(54,15),Vector2(39,23),Vector2(9,28),Vector2(-29,26),Vector2(-56,15)])
	draw_colored_polygon(dough,Color("FFEDBD"))
	_stroke(dough,PENCIL,3.)
	for x in range(-36,37,12):
		draw_line(Vector2(x,absf(x)*.39-20),Vector2(x*.8,absf(x)*.38-8),PENCIL,2.8,true)
	draw_set_transform(Vector2.ZERO)

func _bowl() -> void:
	var c := Vector2(1200,593)
	var edge := PackedVector2Array()
	for i in range(33):
		var a := PI*i/32.
		edge.append(c+Vector2(108*cos(a),89*sin(a)))
	draw_colored_polygon(edge, Color("A8C7BB"))
	_stroke(edge, INK,4)
	draw_set_transform(c,0,Vector2(1,.31))
	draw_circle(Vector2.ZERO,108,Color("FFDC8B"))
	draw_arc(Vector2.ZERO,108,0,TAU,60,INK,7,true)
	draw_set_transform(Vector2.ZERO)
	_dumpling(c+Vector2(-44,-7),-.22,.70)
	_dumpling(c+Vector2(25,-12),.21,.78)
	for k in range(2):
		draw_line(c+Vector2(44+k*10,-11),c+Vector2(100+k*18,-116),PENCIL,6,true)
	for i in range(3):
		var steam := PackedVector2Array()
		for j in range(25):
			steam.append(c + Vector2(-56+31*i+7*sin(j*.21+i),-43-j*2.7))
		_stroke(steam,Color(PENCIL,.7),3.0)

func _draw() -> void:
	draw_texture_rect(paper,Rect2(Vector2.ZERO,size),true)
	if page == Side.FLAP:
		draw_rect(Rect2(Vector2.ZERO,size),Color("CE9556",.28))
		draw_rect(Rect2(24,23,size.x-48,size.y-46),Color(PENCIL,.32),false,2)
		_text("给又忘了吃饭的你",size.x*.5,182,76,INK,true)
		_text("向下展开",size.x*.5,278,40,RED,true)
		_stroke([Vector2(496,311),Vector2(520,327),Vector2(544,311)], RED,5)
		draw_colored_polygon([Vector2(size.x,0),Vector2(size.x,92),Vector2(size.x-92,0)],Color("BC6A43"))
		return
	for y in range(166,742,110):
		draw_line(Vector2(38,y),Vector2(1402,y),RULE,1.4,true)
	for x in [111,117]:
		draw_line(Vector2(x,12),Vector2(x,768),Color(RED,.4),1.6,true)
	for y in range(77,757,75):
		draw_circle(Vector2(48,y),11,Color("B9916C"))
		draw_circle(Vector2(48,y+3),10,Color("54483E"))
	var heading := ["周日   /   23 : 47","一周后   /   23 : 47","次日清晨   /   07 : 20"][page] as String
	_text(heading,163,107,39,PENCIL)
	_text("0%d   /   03" % (page+1),1160,108,38,RED)
	draw_line(Vector2(164,132),Vector2(1332,132),Color(RED,.7),2,true)
	match page:
		Side.SUPPER:
			_text("第六版，又退回来了。",178,230,48,PENCIL)
			var shrink := smoothstep(.18,.68,reveal)
			var pen := Vector2(283,375)
			_text("先",pen.x+291*shrink,pen.y,82)
			_text("改完第七版，再",pen.x+82,pen.y,82,Color(INK,1.-shrink))
			_text("吃饭。",pen.x+656-283*shrink,pen.y,82)
			if shrink < 1.:
				draw_dashed_line(Vector2(365,398),Vector2(932,398),Color(RED,.72*(1.-shrink)),3,13,true,true)
				if stroke.size()>1: _stroke(stroke,Color(RED,1.-shrink),9.)
			if reveal>.60:
				var f := smoothstep(.60,.94,reveal)
				_text("那天夜里，我包了两份馄饨。",195,563,54,Color(INK,f))
				_text("吃了一份，冻了一份。",195,667,47,Color(PENCIL,f))
				_bowl()
			else:
				_text("晚饭",1176,627,39,Color(PENCIL,.82))
				draw_rect(Rect2(1113,592,38,38),PENCIL,false,2.5)
		Side.NOTE:
			_text("冰箱上贴着一张纸。",176,231,47,PENCIL)
			_text("冷冻室第二层。十二只馄饨。",218,358,63)
			_text("老规矩，醋多一点。",218,461,56)
			_text("先改完第七版，再吃饭。",218,566,43,Color(PENCIL,.76))
			var echo := PackedVector2Array()
			for i in range(ceili(stroke.size()*ink)):
				echo.append(Vector2(261,549)+(stroke[i]-Vector2(365,344))*(43./82.))
			if echo.size()>1: _stroke(echo,RED,5.)
			if reveal > 0.0: _text("—— 上周日的我",978,667,62,Color(RED,reveal),true)
		Side.LOVE:
			_text("想起你教我包的第一只馄饨。",174,230,50,PENCIL)
			_text("漏了馅，你说，就当喝汤。",174,302,50,PENCIL)
			var p := BLANK
			if reveal < 1.0:
				draw_rect(Rect2(p-Vector2(92,90),Vector2(184,180)),Color(RED,.68),false,3.)
				draw_line(p+Vector2(-90,90),p+Vector2(-90+180*ink,90),RED,10,true)
				if pressed: draw_circle(p,76*ink,Color(RED,.12))
			if reveal > 0.: _text("我",p.x,p.y+61,150,Color(RED,reveal),true)
			_text("爱 你 。",p.x+125,p.y+61,150)
			_dumpling(Vector2(1219,606),.2,1.25)
			if reveal>=1.:
				_text("给很想念的你",192,665,51,PENCIL)
				draw_arc(Vector2(1216,604),99,.25,TAU+.18,60,RED,5,true)
				draw_arc(Vector2(1216,604),90,0,TAU,60,RED,2,true)
