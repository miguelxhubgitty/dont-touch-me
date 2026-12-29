extends RefCounted
## Grow the existing cheek guard into a readable charge, with one judged crossing.
const WARN := 0.54
const END := 1.44
const RECOVER := 0.45
var raised := false
var spent := false
var side := 1
var origin := Vector2.ZERO
var rim := 0.0
var toss := 1
var missed := false

func eligible(d) -> bool:
	return d.mixed and not d.practice_feints and not d.boxing and not d.more and not d.perfect and not d.plan.easy and d.tactics.turns>=5 and not spent

func charge(d):
	raised = false
	spent = true
	side = d.guard
	d.trace.clear()
	d.start = d.current
	d.change("bash")
	d.cue("cover",0.9)
	d.pose()

func step(d,prev: float):
	if d.mode=="bash":
		if prev<WARN and d.phase>=WARN: d.cue("jab",0.81)
		if d.phase>=END:
			missed = true
			d.guard = 0
			d.resolve("miss")
	elif d.phase>=RECOVER:
		d.guard = 0
		d.trace.clear()
		d.change("reply")
		d.pose()

func swipe(d,p: Vector2):
	if d.paused or d.trace.is_empty() or d.phase<WARN or d.phase>=END: return
	var a: Vector2 = d.trace[-1]
	if a.is_equal_approx(p): return
	if d.clock-d.sample_time>0.18: d.trace = PackedVector2Array([a])
	d.sample_time = d.clock
	d.trace.append(p)
	var delta: Vector2 = p-d.trace[0]
	if absf(delta.x)<36*d.unit or absf(delta.x)<absf(delta.y): return
	var near := Geometry2D.get_closest_point_to_segment(origin,a,p)
	if near.distance_to(origin)>rim: return
	d.anchor = near
	toss = 1 if delta.x>0 else -1
	d.tactics.blocked(false)
	if d.mixed: d.tempo.block()
	d.record.data.blocks += 1
	d.challenges.event(d.record.data,1)
	d.checkpoint()
	d.trace.clear()
	d.start = d.current
	d.change("topple")
	d.impact(0.063)
	d.cue("perfect")
	d.pose()

func perform(d,p):
	var t: float = d.phase
	var strength := 0.36 if d.record.data.calm else 1.0
	if d.mode=="bash":
		var pull := sin(PI*smoothstep(0,WARN,t))
		var drive := smoothstep(WARN,END,t)
		p.lean += strength*(0.18*pull-0.12*drive)*side
		p.gaze = 0.135*side*pull
		p.squash += 0.18*pull-0.099*drive
		p.depth += 0.54*drive
		p.glare = 1
	else:
		var u := smoothstep(0,RECOVER,t)
		var fall := sin(PI*u)*strength
		p.lean += 0.45*toss*fall
		p.squash += 0.36*fall
		p.rise += 0.18*fall
		p.stare = 1
		p.glare = 0

func place(d):
	var t: float = d.phase
	if d.mode=="topple":
		var u := smoothstep(0,RECOVER,t)
		var pt: Vector2 = origin+Vector2(toss*(d.screen.x*0.72)*u,-81*d.unit*sin(PI*u))
		if d.record.data.calm: pt = origin
		var basis: Basis = d.camera.basis.rotated(d.camera.basis.z,-toss*u*3.6)
		var unit: float = d.camera.project_position(pt+Vector2.RIGHT*rim,1.35).distance_to(d.camera.project_position(pt,1.35))
		d.disc.transform = Transform3D(basis.scaled(Vector3.ONE*unit*maxf(0.01,1-u)),d.camera.project_position(pt,1.35))
		return
	var drive := smoothstep(WARN,END,t)
	var pull := sin(PI*smoothstep(0,WARN,t))
	var start: Vector3 = d.rig.actor.to_global(Vector3(side*(0.324+0.18*pull),0.90,1.08))
	var pos := start.lerp(Vector3(0,1.15,3.18),drive)
	var size := lerpf(0.558,0.45,drive)
	d.disc.transform = Transform3D(d.camera.basis.scaled(Vector3.ONE*size),pos)
	origin = d.camera.unproject_position(pos)
	rim = origin.distance_to(d.camera.unproject_position(d.disc.to_global(Vector3.RIGHT)))

func draw(d) -> String:
	if d.mode=="topple": return "Off balance!"
	if d.phase<WARN: return "Here comes the shield…"
	var colour := Color("fff4ce")
	d.hud.draw_arc(origin,rim+4*d.unit,0,TAU,54,d.TEAL,6*d.unit,true)
	d.hud.draw_arc(origin,rim+4*d.unit,0,TAU,54,colour,3*d.unit,true)
	if not d.tactics.rival.guides(d): return ""
	for dir in [-1,1]:
		var tip: Vector2 = origin+Vector2.RIGHT*rim*dir*0.72
		for sign_y in [-1,1]:
			d.hud.draw_line(tip,tip+Vector2(-dir,sign_y)*rim*0.27,colour,3*d.unit,true)
	return "Swipe across the shield!"
