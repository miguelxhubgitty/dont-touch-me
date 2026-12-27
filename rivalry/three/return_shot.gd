extends RefCounted
## The drill and the ordinary duel share one throw, projection and bat.
## The host owns the clock, pointer, counter window and all scoring.
const Props := preload("res://three/fort_props.gd")
const Motion := preload("res://three/strokes.gd")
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
	d.wind = WIND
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
	d.phase = WIND-0.72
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
	d.anchor = near
	stroke = d.trace[0].direction_to(p)
	origin = props.ball.position
	return_spin = props.ball.rotation.z
	fresh = false
	if clean:
		d.tactics.blocked(false)
		if d.mixed:
			d.scraps.earn(d,0)
			d.record.data.blocks += 1
			d.checkpoint()
	d.change("block" if clean else "glance")
	d.cue("jump_land",1.44 if clean else 0.99)
	d.pose()

func step(d,prev: float):
	var f: float = d.phase
	match d.mode:
		"brace":
			if prev<0.72 and f>=0.72: d.cue("box_raise",0.81)
			if f>=WIND:
				d.change("cut")
				fresh = false
				d.trace.clear()
				d.cue("slide",0.99)
		"cut":
			if prev<REACH and f>=REACH: d.cue("sign_settle",1.53)
			if f>=END:
				fresh = false
				d.resolve("miss")
		"block":
			if prev<RETURN and f>=RETURN:
				soaked = true
				d.cue("squish",0.81)
			if f>=RETURN+SPLIT: d.change("reply")
		"glance":
			if f>=0.63: d.resolve("away")

func incoming(d,t: float) -> Vector3:
	if t>=REACH: return RANGE_IN.lerp(RANGE_OUT,clampf((t-REACH)/0.90,0,1))
	var u := t/REACH
	var height := lerpf(0.63,1.35,smoothstep(360,684,d.screen.y/d.unit))
	return LAUNCH.lerp(RANGE_IN,u)+Vector3.UP*height*4*u*(1-u)

func projectile(d):
	var f: float = d.phase
	var at := LAUNCH
	var spin := 0.0
	var size := 0.0
	var squash := 0.0
	var fist := LAUNCH
	var reach := 0.0
	var amount := 0.0
	var tip: Vector2 = d.screen/2+Vector2(108,90)*d.unit
	var grip := Vector2(0.54,1)
	var still: bool = d.record.data.calm
	match d.mode:
		"brace":
			var lift := smoothstep(0.90,1.44,f)
			var pull := sin(PI*smoothstep(1.26,WIND,f))
			size = lift*(1+0.36*pull)
			at += Vector3(0.36*pull,-0.36*pull-0.72*(1-lift),-0.54*pull)
			at.x *= side
			fist = at
			reach = lift
			var strain := sin(PI*clampf((f-1.26)/0.81,0,1))
			squash = -0.135*strain
			spin = side*(-0.27*pull+0.18*sin(18*f)*strain)
			amount = smoothstep(1.26,1.89,f)
		"cut":
			at = incoming(d,f)
			at.x *= side
			fist += Vector3(-0.54,0.18,0.27)*smoothstep(0,0.27,f)
			fist.x *= side
			reach = 1.0-smoothstep(0.09,0.36,f)
			amount = 1.0
			spin = -side*0.36*sin(f*6.3)
			squash = 0.099*sin(PI*clampf((f-REACH+0.09)/0.27,0,1))
			squash += 0.081*sin(f*18)*maxf(0,1-f/REACH)
			size = 1.0
			if fresh:
				var settle := smoothstep(0.09,0.27,d.clock-d.sample_time) if d.pointer==d.NONE else 0.0
				tip = swing_tip.lerp(tip,settle)
				grip = handle.lerp(grip,settle)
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
	props.hand(fist,reach)
	props.toss(at,0 if still else spin,size,0 if still else squash)
	centre = d.camera.unproject_position(at)
	radius = centre.distance_to(d.camera.unproject_position(at+Vector3.RIGHT*Props.RADIUS))
	props.swing(d.camera,tip,grip,amount)

func pose(d) -> Motion.Pose:
	var f: float = d.phase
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
		if f>=RETURN: _splash(d,d.camera.unproject_position(TARGET),(f-RETURN)/SPLIT,false)
		return "Right back!"
	return ""

func _drop(h,at: Vector2,size: float,alpha: float,angle: float):
	if size<0.5 or alpha<=0.0: return
	var down := Vector2.DOWN.rotated(angle)
	var ink := Color("3488ad",alpha)
	var light := Color("75def4",alpha)
	h.draw_line(at-down*size,at,light,size*1.08,true)
	h.draw_circle(at,size,ink,true,-1,true)
	h.draw_circle(at-down*size*0.18,size*0.87,light,true,-1,true)
	h.draw_circle(at-Vector2(0.31,0.36)*size,size*0.27,Color("f3fdff",alpha),true,-1,true)

func _splash(d,at: Vector2,t: float,lens: bool):
	var r := 171.0 if lens else 99.0
	var fade := 1.0-smoothstep(0.36,0.99,t)
	if d.record.data.calm:
		_drop(d.hud,at+Vector2(0,72*d.unit),12*d.unit,fade,0)
		return
	for i in (27 if lens else 18):
		var angle := TAU*i/(27.0 if lens else 18.0)
		var dir := Vector2.from_angle(angle)
		var spread := r*(0.54+0.117*(i%5))*smoothstep(-0.18,0.72,t)
		var pos: Vector2 = at+(dir*spread+Vector2.DOWN*81*t*t)*d.unit
		var size: float = (5+(i%4)*2.7)*d.unit*(1.35 if lens else 0.81)
		if pos.y>60*d.unit and pos.y<d.screen.y-48*d.unit:
			_drop(d.hud,pos,size,fade*0.90,angle-PI/2)
	if not lens:
		for i in 2:
			var pt: Vector2 = at+Vector2((i*2-1)*27,18)*d.unit
			d.hud.draw_arc(pt,54*d.unit*smoothstep(-0.09,0.45,t),PI,TAU,24,Color("74cce7",fade),6*d.unit,true)

func dripping(d):
	if not soaked or d.mode not in ["reply","hit","escape"]: return
	var fade := 1.0 if d.mode=="reply" else 1.0-smoothstep(0.0,0.45,d.phase)
	var still: bool = d.record.data.calm
	var h: Node2D = d.hud
	for i in 5:
		var u := 0.45 if still else fmod(d.clock*1.53+i*0.387,1.0)
		var x: float = [-0.81,-0.54,-0.108,0.54,0.81][i]
		var top := 1.77-absf(x)*0.72
		var y := top-u*u*(top+0.09)*(0.54 if i==2 else 1.0)
		var pos: Vector2 = d.camera.unproject_position(d.rig.actor.to_global(Vector3(x,y,0.774)))
		_drop(h,pos,(2.7+1.35*sin(PI*u))*d.unit,fade*(1-smoothstep(0.81,1,u)),0)
