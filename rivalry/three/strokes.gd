extends RefCounted
## Joint angles in radians. The fist orbits the shoulder. The rigid weapon's
## local +Z runs from pommel to tip. A positive dip lowers the point.
const Blade := preload("model.gd")
const EYE := Vector3(0,1.27,4.86)
const LOOK := Vector3(0,1,0)
const ARM := 1.026
const GUARD := 0.252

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
	if d.y!=0: return aligned(d,0.0,lane,true)
	var p := Pose.new()
	var side := -d.x if d.x!=0 else d.y
	p.twist = side*0.954
	p.yaw = side*1.647
	p.dip = -0.189
	p.shift = side*0.135
	p.lean = side*0.216
	p.squash = 0.117
	p.roll = PI/2+0.9*p.yaw
	p.gaze = side*0.063
	p.shift -= lane*0.45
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
	if d.y!=0: return aligned(d,u,lane)
	var p := Pose.new()
	var arc := u*(1.0+0.18*(1.0-u))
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
	# Commit from the current flank, converge at impact. Recoiling from
	# this same pose returns the whole rig to the planted lane.
	p.shift -= lane*lerpf(0.63,1.0,u*u)
	return p

# Keep the guard and the clipped tip in a plane through the eye. Its
# projection is the chosen direction in either orientation. The weapon still
# rotates in depth, so its reach and foreshortening come from the mesh.
static func aligned(d: Vector2, u: float, lane: float, loading := false, follow := 0.0) -> Pose:
	var p := Pose.new()
	var diagonal := d.x!=0
	var t := u*(1.0+0.18*(1.0-u))
	var axis := Vector3(d.x,-d.y,0).normalized()
	var across := Vector3(1,d.x*d.y,0).normalized()
	var view := Basis.looking_at(LOOK-EYE,Vector3.UP)
	var pitch := lerpf(0.738,0.48,t) if diagonal else lerpf(0.63,0.45,t)
	# A rising diagonal starts above the floor, even with the bevel facing down.
	var reach := (0.63 if d.y>0 else 0.522) if diagonal else 0.432
	var travel := lerpf(-reach,-0.036,t)
	p.depth = (1.53 if diagonal else 1.35)*u*u
	p.squash = lerpf(-0.054,0.099,t)*d.y
	p.lean = d.x*lerpf(-0.18,0.18,t)
	p.twist = (d.x*0.54*t if diagonal else 0.045*d.y)-lane*0.36*(1.0-t)
	if loading:
		travel -= 0.018
		pitch += 0.045
	if follow>0:
		pitch = lerpf(pitch,-0.45,follow)
		var pass_by := follow*(2.0-follow) if diagonal else follow
		travel = lerpf(travel,0.54 if diagonal else 0.396,pass_by)
		p.depth *= 1.0-follow
		if diagonal: p.twist = lerpf(p.twist,d.x*0.18,follow)
	# The actual tip is off the model axis. Correct for it at the wrist.
	var forward := Vector3.BACK*cos(pitch)-axis*sin(pitch)
	var basis := view*Basis(across.cross(forward),across,forward)
	basis = basis*Basis(Vector3.RIGHT,atan2(Blade.TIP.y,Blade.LENGTH-GUARD))
	var angles := basis.get_euler()
	p.dip = angles.x
	p.yaw = angles.y
	p.roll = angles.z
	# Solve the shoulder position along the ray to the tip. Keep the
	# existing fixed reach from shoulder to fist, including during squash.
	var arm := ARM*(1.0+0.54*p.squash)
	var ray := view*(Vector3.FORWARD+axis*travel)
	var tip_offset := basis*Blade.TIP
	var distance := (p.depth+arm*cos(p.twist)+tip_offset.z-EYE.z)/ray.z
	var fist := EYE+ray*distance-tip_offset
	p.shift = fist.x-lane-0.51*p.lean-arm*sin(p.twist)
	p.lift = fist.y/(1.0-p.squash)
	return p

# Continue past the viewer only after a missed block.
static func follow_through(start: Pose, d: Vector2, lane: float, amount: float) -> Pose:
	if d.y!=0: return aligned(d,1.0,lane,false,amount)
	var p := original(1.0)
	p.twist = d.x*1.53
	p.yaw = d.x*0.63
	p.dip = 0.171
	p.roll = -d.x*0.54
	p.shift = d.x*0.27
	p.lean *= d.x
	p.gaze *= d.x
	p.shift -= lane
	return start.toward(p,amount)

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
