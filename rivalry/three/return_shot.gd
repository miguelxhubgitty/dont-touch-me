extends RefCounted
## The drill and the ordinary duel share one throw, projection and bat.
## The host owns the clock, pointer, counter window and all scoring.
const Props := preload("fort_props.gd")
const Motion := preload("strokes.gd")
const WIND := 2.07
const REACH := 0.81
const END := REACH+0.90
const RETURN := 0.63
const SPLIT := 0.63
const LAUNCH := Vector3(0.81,1.71,-0.36)
const RANGE_IN := Vector3(0.126,1.026,3.51)
const RANGE_OUT := Vector3(0.036,0.945,3.825)
const TARGET := Vector3(0,1.35,-0.45)
var props := Props.new()
var root := Node3D.new()
var centre := Vector2.ZERO
var radius := 0.0
var origin := Vector3.ZERO
var return_spin := 0.0
var stroke := Vector2.RIGHT
var swing_tip := Vector2.ZERO
var handle := Vector2(0.54,1)
var fresh := false
var from_lane := 0.0
var soaked := false
var side := 1
var speed := 1.0

func build(d):
	d.add_child(root)
	props.build(root,d.rig)
	root.visible = false

func begin(d, hand: int):
	root.visible = true
	side = hand
	soaked = false
	from_lane = d.x
	d.start = d.current
	speed = 0.81 if d.plan.easy else 1.0
	d.wind = WIND+(0.81 if d.plan.get("dummy_throw",false) else 0.0)
	d.trick = d.Feint.NONE
	d.change("brace")
	d.jab_ready = false
	d.trail.clear()
	d.trace.clear()
	fresh = false

func recue(d):
	if d.mode!="cut": return
	d.clear_pointer()
	fresh = false
	d.change("brace")
	d.phase = d.wind-0.72
	d.pose()

func press(d,p: Vector2):
	if d.mode!="cut" or d.phase<REACH: return
	fresh = true
	swing_tip = p
	handle = Vector2(-0.54 if p.x<centre.x else 0.54,1)
	d.trace.append(p)
	d.sample_time = d.clock

func drag(d,p: Vector2):
	if d.paused or not fresh or d.mode!="cut" or d.trace.is_empty(): return
	var a: Vector2 = d.trace[-1]
	if a.is_equal_approx(p): return
	if d.clock-d.sample_time>0.18:
		d.trace.clear()
		d.trace.append(a)
	d.trace.append(p)
	if d.trace.size()>24: d.trace.remove_at(0)
	d.sample_time = d.clock
	swing_tip = p
	if d.trace[0].distance_to(p)<27*d.unit: return
	var near := Geometry2D.get_closest_point_to_segment(centre,a,p)
	var gap := near.distance_to(centre)/radius
	if gap>1.0: return
	# Test the nearest point on the stroke. An incoming slow sweep must
	# be allowed to reach the centre before judging it a grazing hit.
	var clean := gap<=0.72
	if not clean and (p-centre).dot(p-a)<0: return
	if not clean and d.tricks.use(d,d.Memory.REFLECT): clean = true
	d.anchor = near
	stroke = d.trace[0].direction_to(p)
	origin = props.ball.position
	return_spin = props.ball.rotation.z
	fresh = false
	if clean:
		d.tactics.blocked(false)
		if d.mixed: d.tempo.block()
		if d.mixed:
			d.challenges.returned(d.record.data)
			d.scraps.earn(d,0)
			d.record.data.blocks += 1
			d.checkpoint()
	d.change("block" if clean else "glance")
	d.impact(0.045)
	d.cue("bat",1.17 if clean else 0.90)
	d.pose()

func step(d,prev: float):
	var f: float = d.phase
	match d.mode:
		"brace":
			if prev<0.72 and f>=0.72: d.cue("cover",0.90)
			if prev<1.62 and f>=1.62 and d.wind>WIND: d.cue("bait",0.9)
			if f>=d.wind:
				d.change("cut")
				fresh = false
				d.trace.clear()
				d.cue("toss",0.99)
		"cut":
			if prev<REACH and f>=REACH: d.cue("drip",1.35)
			if f>=END:
				fresh = false
				d.resolve("miss")
		"block":
			if prev<RETURN and f>=RETURN:
				soaked = true
				d.cue("water",0.99)
			if prev<RETURN+0.54 and f>=RETURN+0.54: d.cue("drip",0.90)
			if f>=RETURN+SPLIT: d.change("reply")
		"glance":
			if f>=0.63: d.resolve("away")

func incoming(d,t: float) -> Vector3:
	if t>=REACH: return RANGE_IN.lerp(RANGE_OUT,clampf((t-REACH)/0.90,0,1))
	var u := t/REACH
	var height := lerpf(0.63,1.35,smoothstep(360,684,d.screen.y/d.unit))
	return LAUNCH.lerp(RANGE_IN,u)+Vector3.UP*height*4*u*(1-u)

# The balloon stays in his hand. Rewind the pull before the real toss.
func throw_time(d) -> float:
	if d.mode!="brace" or d.wind<=WIND or d.phase<=1.62: return d.phase
	if d.phase<2.07: return lerpf(1.62,1.26,smoothstep(1.62,2.07,d.phase))
	return d.phase-0.81

func projectile(d):
	var f := throw_time(d)
	var at := LAUNCH
	var spin := 0.0
	var size := 0.0
	var squash := 0.0
	var fist := LAUNCH
	var reach := 0.0
	var amount := 0.0
	var tip := Vector2.ZERO
	var grip := Vector2(0.54,1)
	var still: bool = d.record.data.calm
	match d.mode:
		"brace":
			var lift := smoothstep(0.90,1.44,f)
			var pull := sin(PI*smoothstep(1.26,WIND,f))
			size = lift*(1+0.36*pull)
			at += Vector3(0.36*pull,-0.36*pull-0.72*(1-lift),-0.54*pull)
			if d.wind>WIND:
				var fake := sin(PI*smoothstep(1.44,2.07,d.phase))
				at += Vector3(-0.45,0.09,1.08)*fake
			at.x *= side
			fist = at
			reach = lift
			var strain := sin(PI*clampf((f-1.26)/0.81,0,1))
			squash = -0.135*strain
			spin = side*(-0.27*pull+0.18*sin(18*f)*strain)
		"cut":
			at = incoming(d,f)
			at.x *= side
			fist += Vector3(-0.54,0.18,0.27)*smoothstep(0,0.27,f)
			fist.x *= side
			reach = 1.0-smoothstep(0.09,0.36,f)
			spin = -side*0.36*sin(f*6.3)
			squash = 0.099*sin(PI*clampf((f-REACH+0.09)/0.27,0,1))
			squash += 0.081*sin(f*18)*maxf(0,1-f/REACH)
			size = 1.0
			if fresh and d.trace.size()>1 and d.trace[0].distance_to(swing_tip)>=27*d.unit:
				var away := smoothstep(0.045,0.18,d.clock-d.sample_time)
				tip = swing_tip+d.trace[0].direction_to(swing_tip)*54*d.unit*away
				grip = handle
				amount = 1.0-away
		"block","glance":
			var u := clampf(f/RETURN,0,1)
			var follow := smoothstep(0.045,0.36,f)
			tip = d.anchor+stroke*162*d.unit*follow
			grip = handle.rotated(stroke.x*0.54*follow)
			amount = 1.0-smoothstep(0.144,0.45,f)
			if d.mode=="block":
				at = origin.lerp(TARGET,u*u)+Vector3(stroke.x,-stroke.y,0)*0.36*sin(PI*u)+Vector3.UP*0.36*sin(PI*u)
				size = 1.0-smoothstep(RETURN-0.045,RETURN+0.045,f)
			else:
				at = origin+Vector3(stroke.x,-stroke.y,-0.27)*3.6*u
				size = 1.0-smoothstep(0.45,0.63,f)
			spin = return_spin-1.8*stroke.x*u
			squash = 0.27*sin(PI*clampf(f/0.135,0,1))
		"hit":
			# The same barrel comes back for a short tap, then sweeps clear.
			var out := smoothstep(0.045,0.27,f)
			tip = d.screen/2+(d.last_poke+Vector2(126*out,72*out*out))*d.unit
			grip = Vector2(0.72,1).rotated(0.9*out)
			amount = 0.72*(1-out)
	props.hand(fist,reach)
	props.toss(at,0 if still else spin,size,0 if still else squash)
	centre = d.camera.unproject_position(at)
	radius = centre.distance_to(d.camera.unproject_position(at+Vector3.RIGHT*Props.RADIUS))
	props.surf.visible = d.record.data.style and (d.record.data.dares & 2)!=0
	props.swing(d.camera,tip,grip,0.0 if still else amount)

func pose(d) -> Motion.Pose:
	var f := throw_time(d)
	var retreat := smoothstep(0,0.63,f) if d.mode=="brace" else 1.0
	var fort := smoothstep(0.27,0.81,f) if d.mode=="brace" else 1.0
	var burst := smoothstep(RETURN,RETURN+SPLIT,f) if d.mode=="block" else 0.0
	var scatter := 0.0
	if d.mode in ["reply","hit","escape"]:
		fort = 0
		retreat = 0
	elif d.mode=="block": retreat *= 1.0-burst
	elif d.mode in ["miss","away"]:
		scatter = smoothstep(0.18,d.SETTLE,f)
		retreat *= 1.0-scatter
	props.cover(fort,burst,maxf(burst,scatter))
	var p := Motion.drawn()
	d.x = from_lane*(1-retreat) if d.mode=="brace" else 0.0
	p.depth = -1.35*retreat
	p.rise = (0.09 if d.record.data.calm else 0.315)*sin(PI*retreat)
	p.gaze = 0
	match d.mode:
		"brace":
			p.squash = 0.405*sin(PI*smoothstep(0.54,1.44,f))
			var strain := sin(PI*smoothstep(1.26,WIND,f))
			p.lean = side*0.225*strain
			p.squash += 0.126*strain
			p.gaze = side*0.108*sin(PI*smoothstep(0.9,1.89,f))
			p.lid = 1.0-0.72*strain
			p = d.start.toward(p,smoothstep(0,0.27,f))
		"cut":
			p.lean = -side*0.216*sin(PI*clampf(f/0.45,0,1))
		"block":
			p.stare = smoothstep(0,0.27,f)
			p.glare = 1-p.stare
			var soak := clampf((f-RETURN)/SPLIT,0,1)
			p.squash = 0.54*sin(PI*clampf(soak/0.54,0,1))-0.099*sin(PI*smoothstep(0.54,1,soak))
			p.rise *= smoothstep(0.27,0.54,soak)
			p.lid = 1.0-0.945*sin(PI*smoothstep(0,0.72,soak))
		"glance","miss":
			p.stare = sin(PI*clampf(f/(0.63 if d.mode=="glance" else d.SETTLE),0,1))
			p.lean = 0.18*p.stare
		"reply":
			p.stare = 1.0-smoothstep(0.36,0.9,f)
			p.glare = 1-p.stare
			p.lid = 1.0-0.945*sin(PI*smoothstep(0.09,0.54,f))
		"hit","escape":
			p.stare = d.start.stare*(1.0-smoothstep(0,0.54,f))
			p.glare = 1-p.stare
			var pulse := sin(PI*clampf(f/0.36,0,1))
			p.lid = lerpf(d.start.lid,1,smoothstep(0,0.18,f))
			if d.mode=="hit":
				p.lid *= 1-0.945*pulse
				p.squash = 0.216*pulse
				p.rise += 0.18*pulse
			else: p.lean = -0.18*pulse
	projectile(d)
	return p

func draw(d) -> String:
	var h: Node2D = d.hud
	var f: float = d.phase
	if d.mode=="brace" or (d.mode=="cut" and f<REACH):
		return "Wait for the ring" if d.practice_return or d.visit==0 else ""
	if d.mode=="cut":
		var r: float = radius+6*d.unit
		h.draw_arc(centre,r,0,TAU,64,Color("194969"),7*d.unit,true)
		h.draw_arc(centre,r,0,TAU,64,d.Model.IVORY,3*d.unit,true)
		if not d.tactics.rival.guides(d): return ""
		for sign_x in [-1,1]:
			var tip := centre+Vector2(r*0.72*sign_x,0)
			for j in [-1,1]:
				h.draw_line(tip,tip+Vector2(-12*sign_x,j*9)*d.unit,d.Model.IVORY,3*d.unit,true)
		return "Swipe through it!"
	if d.mode=="glance" or d.mode=="away": return "Glanced away · No point"
	if d.mode=="miss":
		_splash(d,d.screen/2,f/d.SETTLE,true)
		return "He got you!"
	if d.mode=="block":
		if f>=RETURN:
			_splash(d,d.camera.unproject_position(TARGET),(f-RETURN)/SPLIT,false)
		elif f<0.225 and not d.record.data.calm:
			var u := f/0.225
			for i in [-1,1]:
				var normal: Vector2 = stroke.orthogonal()*i
				var pt: Vector2 = d.anchor+(normal*(9+36*u)+stroke*27*u)*d.unit
				drop(h,pt,5*d.unit*(1-u*u),0.90,normal.angle()-PI/2)
		return "Right back!"
	return ""

func drop(h,at: Vector2,size: float,alpha: float,angle: float):
	if size<0.5 or alpha<=0.0: return
	var down := Vector2.DOWN.rotated(angle)
	var side_y := down.orthogonal()
	var ink := Color("267d9f",alpha)
	var light := Color("75def4",alpha)
	var crest := at-down*size*1.62
	h.draw_colored_polygon(PackedVector2Array([crest,at-side_y*size,at+side_y*size]),ink)
	h.draw_circle(at,size,ink,true,-1,true)
	h.draw_colored_polygon(PackedVector2Array([crest+down*size*0.27,at-side_y*size*0.81,at+side_y*size*0.81]),light)
	h.draw_circle(at,size*0.81,light,true,-1,true)
	h.draw_circle(at-Vector2(0.27,0.27)*size,size*0.27,Color("f3fdff",alpha),true,-1,true)

# Two loose crests fall away to the sides, leaving his face in view.
func _wave(d,at: Vector2,t: float,lens: bool):
	var bloom := smoothstep(-0.09,0.45,t)
	var opacity := 0.90*(1.0-smoothstep(0.27,0.72,t))
	if opacity<=0: return
	var size: float = d.unit*(1.89 if lens else 1.0)
	for i in [-1,1]:
		var rim := PackedVector2Array()
		var edge := PackedVector2Array()
		for k in 28:
			var u := float(k)/27
			var x := 9.0+u*81.0+36*t
			if lens: x += 18.0
			var y := (9.0-42*u-18*sin(PI*u)-9*sin(PI*3*u)*u)*bloom
			y += 108*t*t*(0.45+u)+i*9.0*u
			var top := at+Vector2(i*x*bloom,y)*size
			rim.append(top)
			edge.append(top+Vector2.DOWN*(2+27*sin(PI*u))*size*(1-t))
		edge.reverse()
		var sheet := rim+edge
		d.hud.draw_colored_polygon(sheet,Color("4cbcdf",opacity))
		d.hud.draw_polyline(rim,Color("267d9f",opacity),6*size,true)
		d.hud.draw_polyline(rim,Color("bcf7fa",opacity),3.6*size,true)
		d.hud.draw_circle(rim[-1],6.3*size,Color("77d9ed",opacity),true,-1,true)

func _splash(d,at: Vector2,t: float,lens: bool):
	var fade := 1.0-smoothstep(0.54,0.99,t)
	if d.record.data.calm:
		for i in [-1,1]: drop(d.hud,at+Vector2(81*i,18)*d.unit,12*d.unit,fade,0)
		return
	_wave(d,at,t,lens)
	for i in (18 if lens else 12):
		var u := clampf(t-0.027*(i%5),0,1)
		var mag := 1.71 if lens else 1.0
		var sign_x := 1 if i%2 else -1
		var speed_x := 45.0+(i*37%72)
		var speed_y := 36.0+(i*27%90)
		var x := (18.0+speed_x*smoothstep(0,0.81,u))*sign_x
		var y := -speed_y*2.16*u+189*u*u+9*(i%4)
		var pos: Vector2 = at+Vector2(x,y)*mag*d.unit
		var size: float = (2.7+(i%4)*1.35)*d.unit*mag*smoothstep(0,0.09,u)
		var angle := Vector2(sign_x*speed_x,-speed_y*2.16+378*u).angle()-PI/2
		if pos.y>72*d.unit and pos.y<d.screen.y-54*d.unit:
			drop(d.hud,pos,size,fade,angle)

func dripping(d):
	if not soaked or d.mode not in ["block","reply","hit","escape"]: return
	var age: float = (d.phase-RETURN)/SPLIT if d.mode=="block" else 1.0
	var fade := smoothstep(0.27,0.81,age)
	if d.mode in ["hit","escape"]: fade *= 1.0-smoothstep(0.0,0.45,d.phase)
	if fade<=0.0: return
	var still: bool = d.record.data.calm
	var h: Node2D = d.hud
	var floor_at: Vector2 = d.camera.unproject_position(Vector3(0,0,0))
	for i in [-1,1]:
		h.draw_set_transform(floor_at+Vector2(i*54,9+6*i)*d.unit,0,Vector2(1,0.18))
		h.draw_circle(Vector2.ZERO,27*d.unit,Color("52bcdb",0.54*fade),true,-1,true)
		h.draw_arc(Vector2.ZERO,22*d.unit,0,PI*0.54,15,Color("ffffff",fade),2*d.unit,true)
		h.draw_set_transform(Vector2.ZERO)
	for i in 5:
		var u := 0.45 if still else fmod(d.clock*1.17+i*0.387,1.0)
		var x: float = [-0.81,-0.58,-0.108,0.58,0.81][i]
		var top := 1.71-absf(x)*0.63
		var y := top-u*u*(top+0.09)*(0.45 if i==2 else 1.0)
		var pos: Vector2 = d.camera.unproject_position(d.rig.actor.to_global(Vector3(x,y,0.774)))
		drop(h,pos,(2.7+1.35*sin(PI*u))*d.unit,fade*(1-smoothstep(0.81,1,u)),0)
