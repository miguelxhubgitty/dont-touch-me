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

static func loaded(d: Vector2) -> Pose:
	var p := Pose.new()
	var side := -d.x if d.x!=0 else d.y
	p.twist = side*0.954
	p.yaw = side*1.647
	p.dip = -0.189
	p.shift = side*0.135
	p.lean = side*0.216
	p.squash = 0.117
	if d.y>0:
		p.lift = 1.242
		p.twist = side*(0.72 if d.x==0 else 0.99)
		p.yaw = side*1.17
		p.dip = -1.17 if d.x==0 else -0.945
		p.squash = -0.054
	elif d.y<0:
		p.lift = 0.54
		p.dip = 0.117
		p.squash = 0.198
		p.twist = side*0.936
	p.roll = PI/2+0.9*p.yaw
	p.gaze = side*0.063
	return p

# The fast launch reaches u=0. The intercept runs from 0 to 1.
static func swing(d: Vector2, u: float) -> Pose:
	var p := Pose.new()
	var arc := u*(1.0+0.18*(1.0-u))
	var bow := sin(PI*u)
	if d.y==0:
		# Horizontal, tip forward and low as the wrist crosses his front.
		var backhand := 1.0 if d.x<0 else 0.0
		p.twist = d.x*(-0.774+1.29*arc+0.126*backhand*bow)
		p.yaw = d.x*(-1.152+2.34*u)
		p.dip = -0.261+0.54*arc+0.288*bow-0.072*backhand*bow
		p.lift = 0.81+0.108*bow+0.054*backhand
		p.lean = d.x*(-0.216+0.45*arc)
		p.shift = d.x*(-0.135+0.27*arc)
		p.squash = -0.036*bow+0.063*u
	elif d.x==0:
		# Offset the vertical arc so that the edge stays broad even when
		# pointing forwards. A chop drives down, a rising cut leaves the floor.
		var high := 1.0-arc if d.y>0 else arc
		var side := d.y
		p.twist = side*(0.648+0.108*high)
		p.yaw = side*(0.684+0.216*high)
		p.dip = 0.198-1.17*high
		p.lift = 0.702+0.495*high
		p.lean = side*(0.18*high-0.135)
		p.shift = side*0.054
		p.squash = 0.135-0.189*high
		p.rise = 0.135*bow if d.y<0 else 0.0
	else:
		# The tip passes above the hand on the diagonal. Lead the pitch
		# change with the wrist so the edge never aims down the lens.
		var low := arc if d.y>0 else 1.0-arc
		p.twist = d.x*(-0.81+1.53*arc)
		p.yaw = d.x*d.y*(-1.08+2.16*low+0.513*sin(PI*low))
		p.dip = -0.99+1.188*low-0.243*sin(PI*low)
		p.lift = 1.107-0.405*low+0.09*bow
		p.lean = d.x*(0.432*arc-0.216)
		p.shift = d.x*(0.324*arc-0.162)
		p.squash = -0.045+0.171*low
		p.rise = 0.108*bow if d.y<0 else 0.0
	if d.x!=0 and d.y!=0:
		p.roll = -PI/2-1.35*p.yaw
	else:
		p.roll = PI/2+0.9*p.yaw
	p.gaze = clampf(p.twist*0.063,-0.063,0.063)
	return p

static func recoil(side: float, more: bool, perfect: bool) -> Pose:
	var p := Pose.new()
	p.twist = side*(1.08 if more else 1.35)
	p.yaw = side*(0.99 if more else 1.458)
	p.dip = -1.08 if more else (-0.36 if perfect else -0.765)
	p.lift = 1.107 if more else 0.81
	p.roll = PI/2+0.9*p.yaw
	p.stare = 0.0 if more else (1.0 if perfect else 0.81)
	p.glare = 1.0-p.stare
	p.lean = side*(0.144 if more else 0.081)
	p.squash = 0.117 if more else -0.054
	return p
