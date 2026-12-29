extends RefCounted
## First-person feedback in screen space. The duel has already judged the stroke.
const INK := Color("29292d")
const GRIP := Color("267971")
const GOLD := Color("edb658")
const LIGHT := Color("fff6d9")

static func draw(d):
	var block: bool = d.mode=="block" and not d.boxing and not d.ranged and not d.parry_axis.is_zero_approx()
	var hit: bool = d.mode=="hit" and not d.record.data.tricked
	if not (block or hit) or d.phase>=0.27: return
	var h: Node2D = d.hud
	var point: Vector2 = d.anchor if block else d.screen/2+d.last_poke*d.unit
	var out := smoothstep(0.045,0.27,d.phase)
	if d.record.data.calm:
		h.draw_arc(point,15*d.unit,0,TAU,27,Color(GRIP,1-out),4*d.unit,true)
		return
	if d.ranged: return # ReturnShot reuses the actual 3D bat.
	if block:
		var axis: Vector2 = d.parry_axis
		var kick := 1.53 if d.perfect else 1.0
		var skew := 1 if axis.x>=0 else -1
		# Cross the accepted anchor on frame zero. Slide through, then peel away.
		var slide := 27*smoothstep(0,0.09,d.phase)-180*out*out
		var at: Vector2 = point+(axis*slide+axis.orthogonal()*skew*63*out*kick)*d.unit
		h.draw_set_transform(at,axis.angle()+skew*out*kick*0.54,Vector2.ONE*d.unit*(1-out*out))
		blade(h,d.perfect,d.record.data.style and (d.record.data.dares & 1)!=0)
	else:
		var side := 1 if point.x>=d.screen.x/2 else -1
		var at: Vector2 = point+Vector2(side*90*out,126*out*out)*d.unit
		var size := (1-out*out)*(1+0.18*sin(PI*out))
		h.draw_set_transform(at,side*(-0.54+0.45*out),Vector2.ONE*d.unit*size)
		if d.boxing: glove(h,d.record.data.style and (d.record.data.dares & 4)!=0)
		else: pommel(h)
	h.draw_set_transform(Vector2.ZERO)

static func blade(h: Node2D,perfect: bool,jade := false):
	var tip := Vector2(126,0)
	var base := Vector2(-126,0)
	var shape := PackedVector2Array([base+Vector2(0,-15),Vector2(90,-9),tip,Vector2(90,9),base+Vector2(0,15)])
	h.draw_colored_polygon(shape,Color("309275") if jade else Color("84a8b5"))
	h.draw_colored_polygon(PackedVector2Array([base,shape[0],shape[1],tip]),LIGHT if perfect else Color("e2f5fa"))
	h.draw_line(base,tip,GOLD if perfect else Color("ffffff"),3,true)
	shape.append(shape[0])
	h.draw_polyline(shape,INK,3,true)
	h.draw_line(base,Vector2(-225,0),INK,24,true)
	h.draw_line(base,Vector2(-222,0),GRIP,17,true)
	for i in 5:
		h.draw_line(Vector2(-153-13*i,-8),Vector2(-159-13*i,8),INK,3,true)
	h.draw_line(base+Vector2(0,-42),base+Vector2(0,42),INK,16,true)
	h.draw_line(base+Vector2(0,-39),base+Vector2(0,39),GOLD,10,true)
	for at in [base,Vector2(-222,0)]:
		h.draw_circle(at,15,INK,true,-1,true)
		h.draw_circle(at,12,GOLD,true,-1,true)
		h.draw_circle(at-Vector2(3,3),5,LIGHT,true,-1,true)
	if perfect:
		for i in 4:
			var ray := Vector2.from_angle(PI/4+PI*i/2)
			h.draw_line(ray*18,ray*63,GOLD,7,true)
			h.draw_line(ray*18,ray*54,LIGHT,3,true)

static func pommel(h: Node2D):
	h.draw_line(Vector2.ZERO,Vector2(0,81),INK,30,true)
	h.draw_line(Vector2.ZERO,Vector2(0,81),GRIP,21,true)
	for y in [36,51,66]:
		h.draw_line(Vector2(-11,y-6),Vector2(11,y+6),INK,4,true)
	h.draw_line(Vector2(-45,81),Vector2(45,81),INK,16,true)
	h.draw_line(Vector2(-42,81),Vector2(42,81),GOLD,9,true)
	h.draw_circle(Vector2.ZERO,29,INK,true,-1,true)
	h.draw_circle(Vector2.ZERO,26,GOLD,true,-1,true)
	h.draw_arc(Vector2.ZERO,20,-2.7,-1.17,18,LIGHT,5,true)
	h.draw_circle(Vector2.ZERO,12,GRIP,true,-1,true)
	h.draw_circle(Vector2(-3,-3),4,LIGHT,true,-1,true)

static func glove(h: Node2D,ice := false):
	h.draw_rect(Rect2(-27,33,54,39),INK)
	h.draw_rect(Rect2(-23,36,46,32),GRIP)
	h.draw_line(Vector2(-22,58),Vector2(22,58),LIGHT,6,true)
	for at in [Vector2(0,9),Vector2(-27,24)]:
		var radius := 36 if at.x==0 else 16
		h.draw_circle(at,radius+3,INK,true,-1,true)
		h.draw_circle(at,radius,Color("6399c4") if ice else Color("bf5344"),true,-1,true)
	h.draw_arc(Vector2(0,9),28,-2.52,-1.26,18,LIGHT if ice else Color("ffb789"),5,true)
