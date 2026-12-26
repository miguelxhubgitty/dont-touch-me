extends RefCounted
## Joint angles in radians. The fist orbits the shoulder. The rigid weapon's
## local +Z runs from pommel to tip. A positive dip lowers the point.
class Pose:
	var twist := 0.0
	var yaw := 0.0
	var dip := 0.0
	var lift := 0.81
	var roll := PI/2
	var lean := 0.0
	var shift := 0.0
	var squash := 0.0
	var rise := 0.0
	var depth := 0.0
	var stare := 0.0
	var gaze := 0.0
	var glare := 1.0
	var lid := 1.0

	func toward(b: Pose, weight: float) -> Pose:
		var p := Pose.new()
		p.twist = lerpf(twist,b.twist,weight)
		p.yaw = lerpf(yaw,b.yaw,weight)
		p.dip = lerpf(dip,b.dip,weight)
		p.lift = lerpf(lift,b.lift,weight)
		p.roll = lerp_angle(roll,b.roll,weight)
		p.lean = lerpf(lean,b.lean,weight)
		p.shift = lerpf(shift,b.shift,weight)
		p.squash = lerpf(squash,b.squash,weight)
		p.rise = lerpf(rise,b.rise,weight)
		p.depth = lerpf(depth,b.depth,weight)
		p.stare = lerpf(stare,b.stare,weight)
		p.gaze = lerpf(gaze,b.gaze,weight)
		p.glare = lerpf(glare,b.glare,weight)
		p.lid = lerpf(lid,b.lid,weight)
		return p

static func drawn() -> Pose:
	var p := Pose.new()
	p.twist = -1.08
	p.yaw = -1.08
	p.dip = -1.26
	p.roll = PI/2+0.9*p.yaw
	p.gaze = -0.036
	return p

static func loaded(d: Vector2, lane: float) -> Pose:
	var p := Pose.new()
	var side := -d.x if d.x!=0 else d.y
	p.twist = side*0.954
	p.yaw = side*1.647
	p.dip = -0.189
	p.shift = side*0.135
	p.lean = side*0.216
	p.squash = 0.117
	if d.y>0:
		p.lift = 0.81 if d.x==0 else 1.17
		p.twist = side*(0.72 if d.x==0 else 0.99)
		p.yaw = side*1.17
		p.dip = -0.684 if d.x==0 else -0.945
		p.squash = -0.054
	elif d.y<0:
		p.lift = 0.765
		p.yaw = side*1.854
		p.dip = 0.135
		p.squash = 0.198
		p.twist = side*0.936
	p.roll = PI/2+0.9*p.yaw
	p.gaze = side*0.063
	p.shift -= lane*(0.9 if d.y<0 else 0.45)
	return p

# A in the comparison keeps the old rightward stroke.
static func original(u: float) -> Pose:
	var p := Pose.new()
	var arc := u*(1.0+0.18*(1.0-u))
	var bow := sin(PI*u)
	p.twist = -0.774+1.29*arc
	p.yaw = -1.152+2.34*u
	p.dip = -0.261+0.54*arc+0.288*bow
	p.lift = 0.81+0.108*bow
	p.lean = -0.216+0.45*arc
	p.shift = -0.135+0.27*arc
	p.squash = -0.036*bow+0.063*u
	p.roll = PI/2+0.9*p.yaw
	p.gaze = p.twist*0.063
	return p

# Lead with the hand. As the wrist turns, the blade still extends back
# across the view at impact. Straight cuts need less travel toward the lens
# than a wide horizontal because the grip already reaches farther forward.
static func swing(d: Vector2, u: float, lane: float) -> Pose:
	var p := Pose.new()
	var arc := u*(1.0+0.18*(1.0-u))
	var down := d.y>0
	if d.y==0:
		# The original C stroke, reflected for a backhand.
		var bow := sin(PI*u)
		p.twist = d.x*(-0.774+1.80*arc)
		p.yaw = d.x*(-1.152+0.396*u)
		p.dip = -0.261+0.081*bow-0.009*u
		p.roll = d.x*lerpf(PI/2-0.9*1.152,-0.18,arc)
		p.lift = 0.81-0.045*u
		p.shift = d.x*(-0.135+0.279*arc)
		p.lean = d.x*(-0.216+0.468*arc)
		p.squash = -0.036*bow+0.045*u
		p.gaze = -d.x*0.774*0.063*(1.0-u)
		p.depth = 2.16*u*u
	elif d.x==0:
		p.twist = d.y*lerpf(0.234,0.18,arc)
		p.yaw = -d.y*lerpf(0.099,0.153,arc)
		p.dip = lerpf(-0.702,-0.414,arc) if down else lerpf(0.495,0.342,arc)
		p.lift = lerpf(0.81,0.522,arc) if down else lerpf(1.35,1.701,arc)
		p.squash = lerpf(-0.054,0.099,arc) if down else lerpf(0.135,-0.09,arc)
		p.lean = d.y*0.09
		p.shift = d.y*0.045
		p.depth = (1.35 if down else 1.26)*u*u
	else:
		p.twist = d.x*lerpf(-0.63,0.693,arc)
		p.yaw = -d.x*(lerpf(0.873,0.54,u) if down else lerpf(0.621,0.486,u))
		p.dip = lerpf(-0.783,-0.387,arc) if down else lerpf(0.522,0.333,arc)
		p.lift = lerpf(1.197,0.576,arc) if down else lerpf(1.368,1.701,arc)
		p.squash = lerpf(-0.054,0.09,arc) if down else lerpf(0.135,-0.09,arc)
		p.roll = -d.x*d.y*PI/4
		p.lean = d.x*lerpf(-0.216,0.162,arc)
		p.shift = d.x*lerpf(-0.135,0.135,arc)
		p.depth = 1.62*u*u
	# Commit from the current flank, converge at impact. Recoiling from
	# this same pose returns the whole rig to the planted lane.
	p.shift -= lane*lerpf(0.63,1.0,u*u)
	return p

# Continue past the viewer only after a missed block.
static func finish(d: Vector2, lane: float) -> Pose:
	var p := Pose.new()
	if d.y==0:
		p = original(1.0)
		p.twist = d.x*1.53
		p.yaw = d.x*0.63
		p.dip = 0.171
		p.roll = -d.x*0.54
		p.shift = d.x*0.27
		p.lean *= d.x
		p.gaze *= d.x
	elif d.x==0:
		p.twist = d.y*0.45
		p.yaw = d.y*0.135
		p.dip = 0.225 if d.y>0 else -0.45
		p.lift = 0.765 if d.y>0 else 0.864
		p.squash = 0.117*d.y
		p.lean = d.y*0.09
	else:
		p.twist = d.x*1.17
		p.yaw = d.x*0.54
		p.dip = 0.198 if d.y>0 else -0.54
		p.lift = 0.765 if d.y>0 else 1.17
		p.roll = -d.x*d.y*PI/4
		p.shift = d.x*0.099
		p.lean = d.x*0.198
		p.squash = 0.09*d.y
	p.shift -= lane
	return p

static func recoil(side: float, more: bool, perfect: bool) -> Pose:
	var p := Pose.new()
	p.twist = side*(1.08 if more else 1.35)
	p.yaw = side*(0.99 if more else 1.458)
	p.dip = -0.63 if more else (-0.36 if perfect else -0.765)
	p.lift = 0.99 if more else 0.81
	p.roll = PI/2+0.9*p.yaw
	p.stare = 0.0 if more else (1.0 if perfect else 0.81)
	p.glare = 1.0-p.stare
	p.lean = side*(0.144 if more else 0.081)
	p.squash = 0.117 if more else -0.054
	return p
