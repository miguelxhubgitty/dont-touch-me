extends RefCounted
## The decoy is preparation only. Neither the fake nor the reset has a hit window.
const Motion := preload("res://three/strokes.gd")
enum { NONE, BLADE, JAB, DIP, PEEK, RETREAT }
const START := 0.54
const STOP := 0.81
const RESET := 1.17
const RELOAD := 0.54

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
