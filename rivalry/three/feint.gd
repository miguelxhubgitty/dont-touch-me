extends RefCounted
## The decoy is preparation only. Neither the fake nor the reset has a hit window.
const Motion := preload("strokes.gd")
enum { NONE, BLADE, JAB, DIP, PEEK, RETREAT, BLUFF, DRAW }
const START := 0.54
const STOP := 0.81
const RESET := 1.17
const RELOAD := 0.54

static func bluff(d) -> Motion.Pose:
	# Drop the blade, peek at the player and reset. Only the fresh lift
	# after RESET can become a live cut.
	var t: float = d.phase
	var lure := Motion.drawn()
	var side := signf(d.direction().x)
	if side==0: side = 1.0
	lure.lift -= 0.36
	lure.roll = 0.09
	lure.glare = 0
	match d.plan.bluff:
		0: # heavy lids, drooping weapon
			lure.lid = 0.09
			lure.squash = 0.36
			lure.lean = 0.18*side
		1: # a flag, with the blade still in hand
			lure.lid = 0.45
			lure.dip = -0.09
			lure.yaw = -1.98
			lure.roll = PI/2
			lure.lift = 0.675
			lure.squash = 0.18
		2: # deliberately offer a cheek
			lure.lean = -0.36*side
			lure.stare = 1.0
			lure.twist = side*0.90
	var peek := smoothstep(0.54,0.81,t)
	lure.gaze = side*0.18*peek
	lure.lid = lerpf(lure.lid,0.81,peek)
	var p: Motion.Pose = d.start.toward(lure,smoothstep(0,START,t))
	p = p.toward(Motion.drawn(),smoothstep(STOP,RESET,t))
	return p.toward(Motion.loaded(d.direction(),d.x),smoothstep(RESET,RESET+RELOAD,t))

static func flag(d):
	var amount := smoothstep(0.18,0.45,d.phase)*(1-smoothstep(STOP,RESET,d.phase))
	# Do not submit a collapsed quad at the first or last subpixel of the wave.
	if amount*d.unit<0.045: return
	var pos: Vector2 = d.camera.unproject_position(d.rig.actor.to_global(Vector3(-0.63,1,0)))
	var tip: Vector2 = pos+Vector2(-9,-81)*d.unit*amount
	var wave := 0.0 if d.record.data.calm else 4.5*sin(12*d.phase)
	var cloth := PackedVector2Array([tip,tip+Vector2(-36,wave)*d.unit*amount,tip+Vector2(-36,24+wave)*d.unit*amount,tip+Vector2(3,24)*d.unit*amount])
	d.hud.draw_line(pos,tip,d.Model.INK,3*d.unit,true)
	d.hud.draw_colored_polygon(cloth,Color.WHITE)
	cloth.append(tip)
	d.hud.draw_polyline(cloth,d.Model.INK,2*d.unit,true)

static func bait(t: float) -> float:
	return smoothstep(START,STOP-0.045,t)*(1.0-smoothstep(STOP,RESET-0.045,t))

static func blade(start: Motion.Pose, real: Vector2, lane: float, t: float) -> Motion.Pose:
	# Threaten from the other side, abort before the crossing, check the wrist
	# above the shoulder, then wind up again along the actual attack axis.
	var false_cut := -real
	var ready := Motion.loaded(false_cut,lane)
	var check := Motion.drawn()
	var side := signf(ready.twist)
	check.twist = side*0.81
	check.yaw = side*0.72
	check.roll = PI/2-0.72*check.yaw
	check.lean = side*0.09
	check.gaze = 0
	var p := start.toward(ready,smoothstep(0,START,t))
	p = p.toward(Motion.swing(false_cut,0.36,lane),smoothstep(START,STOP-0.045,t))
	p = p.toward(check,smoothstep(STOP,RESET-0.045,t))
	return p.toward(Motion.loaded(real,lane),smoothstep(RESET,RESET+RELOAD,t))

# Keep the same reset duration either way. The face gives away his delight
# only after a real gesture, while the weapon is out of play.
static func react(p: Motion.Pose, t: float, fell_for_it: bool, calm: bool) -> float:
	var read := sin(PI*clampf((t-START)/(RESET-START),0,1))
	p.lid -= 0.36*read
	if not fell_for_it: return 0.0
	var grin := smoothstep(STOP,STOP+0.135,t)*(1.0-smoothstep(RESET,RESET+0.18,t))
	p.glare *= 1.0-grin
	p.stare = lerpf(p.stare,1,grin)
	p.lid = lerpf(p.lid,1,grin)
	p.lean += (0.063 if calm else 0.18)*grin
	if not calm:
		p.rise += 0.117*grin
		p.squash += 0.081*grin*sin(TAU*(t-STOP)/0.36)
	return grin
