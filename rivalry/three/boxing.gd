extends RefCounted
## The same camera projects both the pad and its contact area.
const Feint := preload("feint.gd")
enum { RISE, JAB, HOOK }
const NAMES := ["Uppercut", "Jab", "Hook"]
const HELP := ["Uppercut · Swipe sideways", "Jab · Tap the glove", "Hook · Swipe up or down"]
const RECOVER := 0.45
var gloves: Array[Node3D] = []
var center := Vector2.ZERO
var radius := 0.0
var hand := 1
var punch := RISE
var from_lane := 0.0
var saved: Array[Vector3] = []
var launch: Array[Vector3] = []
var arms: Array[Node3D] = []
var stored_depth := 0.0
var stored_lean := 0.0
var stored_squash := 0.0
var stored_rise := 0.0
var stored_pitch := 0.0
var stored_scale := 1.0

func hold(p):
	remember()
	stored_depth = p.depth
	stored_lean = p.lean
	stored_squash = p.squash
	stored_rise = p.rise
	stored_pitch = gloves[1 if hand>0 else 0].rotation.x
	stored_scale = gloves[0].scale.x

func accepts(delta: Vector2) -> bool:
	if punch==JAB: return false
	return absf(delta.x)>absf(delta.y)*1.08 if punch==RISE else absf(delta.y)>absf(delta.x)*1.08

# Use the visible circle for every glove, even when hints have faded.
func target_radius(unit: float) -> float:
	return maxf(radius+5*unit,radius*1.08)

func guide(d):
	var h: Node2D = d.hud
	var r := target_radius(d.unit)
	var color: Color = d.Model.BRASS if d.phase>=d.PERFECT else d.Model.IVORY
	h.draw_arc(center,r,0,TAU,64,Color("83342a"),6*d.unit,true)
	h.draw_arc(center,r,0,TAU,64,color,3*d.unit,true)
	if punch==JAB:
		var ring := 0.36 if d.record.data.calm else lerpf(0.63,0.27,smoothstep(0.18,0.9,d.phase))
		h.draw_arc(center,r*ring,0,TAU,45,color,3*d.unit,true)
		h.draw_circle(center,4*d.unit,color)
	else:
		var axis := Vector2.RIGHT if punch==RISE else Vector2.DOWN
		var end := axis*r*0.72
		h.draw_line(center-end,center+end,color,3*d.unit,true)
		for side in [-1,1]:
			for step in [-1,1]:
				h.draw_line(center+side*end,center+side*end*0.54+step*end.orthogonal()*0.45,color,3*d.unit,true)

func build(room, rig):
	for side in [-1,1]:
		var arm := Node3D.new()
		room.add_child(arm)
		arm.visible = false
		rig._ball(arm,Vector3.ZERO,Vector3.ONE,rig.INK)
		arms.append(arm)
		var g := Node3D.new()
		room.add_child(g)
		gloves.append(g)
		g.visible = false
		var red := Color("bd493d")
		var dark := Color("783130")
		rig._ball(g,Vector3(0,-0.225,-0.09),Vector3(0.252,0.144,0.216),dark)
		rig._ball(g,Vector3(0,-0.225,-0.072),Vector3(0.243,0.108,0.225),Color("ffedce"))
		rig._ball(g,Vector3(0,-0.018,0),Vector3(0.333,0.306,0.306),dark)
		rig._ball(g,Vector3(0,0.018,0.018),Vector3(0.324,0.297,0.306),red)
		rig._ball(g,Vector3(-0.234*side,-0.09,0.144),Vector3(0.126,0.162,0.135),dark)
		rig._ball(g,Vector3(-0.234*side,-0.081,0.162),Vector3(0.117,0.153,0.135),Color("df6050"))
		rig._ball(g,Vector3(0.081*side,0.18,0.243),Vector3(0.081,0.031,0.025),Color("ffad89"))
		saved.append(Vector3.ZERO)
		launch.append(Vector3.ZERO)

func remember():
	for i in 2: saved[i] = gloves[i].position

func windup(kind: int, side: int, lane: float):
	punch = kind
	hand = side
	from_lane = lane
	remember()
	for i in 2:
		var sign_x := 2*i-1
		launch[i] = Vector3(0.675*sign_x,0.63,2.07)
		if sign_x==side:
			launch[i] = [Vector3(0.54*side,0.396,2.07),Vector3(0.63*side,1.08,2.25),Vector3(1.08*side,1.08,1.89)][kind]

func flight(u: float) -> Vector3:
	var t := 1.0-pow(1.0-u,1.53 if punch!=JAB else 2.34)
	var at := launch[1 if hand>0 else 0].lerp(Vector3(0,1.17,3.78),t)
	if punch==RISE: at.y -= 0.225*sin(PI*u)
	if punch==HOOK:
		at.x -= 0.54*hand*sin(PI*u)*u
		at.y += 0.18*sin(PI*u)
	return at

func stow():
	for i in 2:
		gloves[i].visible = false
		arms[i].visible = false

func training(d,amount: float):
	# Rehearse a one-two between visits. No live target until the duel starts.
	var t := 0.0 if d.record.data.calm else fmod(d.clock,3.6)
	var lean := 0.0
	for i in 2:
		var side := 2*i-1
		var u := clampf((t-0.54*i)/0.54,0,1)
		var jab := sin(PI*smoothstep(0,1,u))*amount
		lean -= side*0.12*jab
		var g := gloves[i]
		g.position = Vector3((0.72-0.36*jab)*side,0.72+0.27*jab,0.99+1.26*jab)
		g.rotation = Vector3(-0.36*jab,0,0.18*side)
		g.scale = Vector3.ONE*maxf(0.01,amount)
		g.visible = amount>0.01
		arms[i].visible = false
	d.rig.actor.basis.y.x += lean
	if amount>0.9:
		d.rig.expression(Vector2(lean,0),1,0.72,0)

func on_bait(d, point: Vector2) -> bool:
	for g in gloves:
		var at: Vector2 = d.camera.unproject_position(g.position)
		var rim: Vector2 = d.camera.unproject_position(g.position+Vector3.RIGHT*0.36)
		if point.distance_to(at)<=at.distance_to(rim): return true
	return false

func decoy(kind: int, side: int, guard: Vector3) -> Vector3:
	match kind:
		Feint.JAB:
			return Vector3(0.108*side,1.17,3.24) if side!=hand else Vector3(0.81*side,0.54,1.98)
		Feint.DIP:
			return Vector3(0.54*side,0.315,2.34) if side!=hand else Vector3(0.54*side,1.08,2.07)
		Feint.PEEK: return Vector3(0.315*side,1.35,2.16)
		Feint.RETREAT: return Vector3(0.855*side,0.45,1.26)
	return guard

func pose(d,p):
	var f: float = d.phase
	var brace: bool = d.mode=="brace"
	var out: bool = d.mode in ["miss","hit","escape","guarded"]
	var pull := smoothstep(0,0.54,f) if out else 0.0
	var load_t := smoothstep(0,d.wind,f) if brace else 1.0
	var entering: bool = brace and d.cut==0 and not d.plan.get("recue",false)
	var rush := smoothstep(0,0.54,f) if entering else 1.0
	var fake: bool = brace and d.trick!=Feint.NONE
	var bait := Feint.bait(f) if fake else 0.0
	if fake: load_t = smoothstep(Feint.RESET,d.wind,f)
	var time: float = f if d.mode=="cut" else d.caught
	var u := clampf((time-d.OPEN)/(d.IMPACT-d.OPEN),0,1) if d.mode in ["cut","block"] else 0.0
	var recoil := smoothstep(0.108,RECOVER,f) if d.mode=="block" else (0.0 if brace or d.mode=="cut" else 1.0)
	var reach := rush*(1.0-pull)
	d.x = from_lane*(1-rush)
	var return_depth := 0.216 if d.perfect else 0.90
	p.depth = lerpf(1.08,return_depth,recoil)*reach
	if brace and not entering: p.depth = lerpf(d.start.depth,1.08,load_t)
	if d.mode=="cut": p.depth += 0.27*smoothstep(0,0.81,u)
	if d.mode=="block":
		p.depth = lerpf(stored_depth,return_depth,recoil)
	if out:
		p.depth = stored_depth*(1-pull)
	if d.mode=="toy":
		var relax := smoothstep(0,0.36,f)
		p.depth = lerpf(stored_depth,0.90,relax)
		p.squash -= stored_squash*relax
		p.lean -= stored_lean*relax
	p.rise += 0.216*sin(PI*rush)+0.18*sin(PI*pull)
	p.squash += reach*(0.24 if punch==RISE else 0.09)*load_t*(1.0-smoothstep(0,0.54,u))*(1-recoil)
	p.lean += (0.27 if punch==HOOK else 0.162)*hand*reach*(load_t-2.0*u)*(1-recoil)
	if fake:
		p.gaze = -hand*0.09*bait
		match d.trick:
			Feint.JAB:
				p.lean -= 0.216*hand*bait
				p.depth += 0.27*bait
			Feint.DIP:
				p.lean -= 0.252*hand*bait
				p.squash += 0.315*bait
			Feint.PEEK:
				p.squash -= 0.09*bait
				p.stare = bait
			Feint.RETREAT:
				p.depth -= 0.99*bait
				p.rise += 0.144*sin(PI*bait)
				p.squash += 0.135*bait
	if d.mode=="cut":
		p.rise += (0.225 if punch==RISE else 0.063)*sin(PI*u)
		p.squash -= 0.09*sin(PI*u)
		p.gaze = -hand*0.081*u
	if brace and d.plan.get("recue",false):
		var recover := smoothstep(0,0.54,load_t)
		p.rise = lerpf(d.start.rise,p.rise,recover)
		p.squash = lerpf(d.start.squash,p.squash,recover)
		p.lean = lerpf(d.start.lean,p.lean,recover)
	if out:
		p.lean += stored_lean*(1-pull) if d.mode!="hit" else 0.0
		p.rise += stored_rise*(1-pull)
		p.squash += stored_squash*(1-pull) if d.mode!="hit" else 0.0
	if d.mode=="block":
		var bump := sin(PI*recoil)
		p.lean = stored_lean*(1-recoil)-hand*0.27*bump
		p.squash = stored_squash*(1-recoil)+0.18*bump
		p.rise = stored_rise*(1-recoil)+(0.36 if d.perfect else 0.126)*bump
		p.lid = 1-0.9*sin(PI*recoil)
		p.stare = recoil
	if d.mode=="reply":
		p.stare = 1.0
		p.glare = 0
	for i in 2:
		var g := gloves[i]
		var side := 2*i-1
		var active := side==hand
		var rest := Vector3(side*0.99,0.54,1.08+p.depth)
		var pos := launch[i]
		if brace:
			var guard := Vector3(0.342*side,0.99,2.16)
			var entry := Vector3(from_lane+side*0.495,0.675,0.405) if entering else saved[i]
			if fake:
				guard = Vector3(0.675*side,0.81,2.07)
				pos = entry.lerp(guard,rush).lerp(decoy(d.trick,side,guard),bait).lerp(pos,load_t)
			else:
				pos = entry.lerp(guard,smoothstep(0,0.54,load_t)).lerp(pos,smoothstep(0.54,1,load_t))
		elif d.mode=="cut":
			if active: pos = flight(u)
		elif d.mode=="block":
			pos = saved[i].lerp(rest,recoil)
			if active:
				var cheek := Vector3(0.216*side,0.90,0.963+p.depth)
				pos = saved[i].lerp(cheek,smoothstep(0,0.54,recoil)).lerp(rest,smoothstep(0.54,1,recoil))
		elif d.mode=="toy":
			pos = saved[i].lerp(rest,smoothstep(0,0.36,f))
		elif out:
			# Tuck the gloves back into the silhouette before shrinking them.
			pos = saved[i].lerp(Vector3(side*0.495,0.675,0.405),pull)
		else: pos = rest
		g.position = pos
		g.rotation.z = side*(-0.27 if active and punch==HOOK else 0.18)
		if fake and active and punch==HOOK: g.rotation.z = side*lerpf(0.18,-0.27,load_t)
		g.rotation.x = -0.72*(1-recoil)*u if active else 0.0
		if active and out: g.rotation.x = stored_pitch*(1-pull)
		if fake and d.trick==Feint.JAB and not active: g.rotation.x = -0.504*bait
		var size := smoothstep(0,0.27,f) if entering else 1.0
		if fake and d.trick==Feint.DRAW: size = smoothstep(0.72,1.08,f)
		if out: size = 1.0-smoothstep(0.18,0.54,f)
		if d.mode=="toy": size = lerpf(stored_scale,1.0,smoothstep(0,0.36,f))
		var arm := arms[i]
		var shoulder := Vector3(d.x+0.63*side+p.lean*0.72,0.72*(1-p.squash)+p.rise,p.depth+0.27)
		var length := shoulder.distance_to(pos)
		arm.visible = size>0.09 and length>0.18
		if arm.visible:
			var z := shoulder.direction_to(pos)
			var right := Vector3.UP.cross(z).normalized()
			if right.is_zero_approx(): right = Vector3.RIGHT
			arm.transform = Transform3D(Basis(right*0.126*size,z.cross(right)*0.126*size,z*length*0.54),shoulder.lerp(pos,0.5))
		g.visible = size>0.01
		g.scale = Vector3.ONE*maxf(size,0.01)
		if active:
			center = d.camera.unproject_position(pos)
			radius = center.distance_to(d.camera.unproject_position(pos+Vector3.RIGHT*0.333))
