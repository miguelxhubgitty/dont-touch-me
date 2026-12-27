extends RefCounted
## The same camera projects both the pad and its contact area.
enum { RISE, JAB, HOOK }
const NAMES := ["Uppercut", "Jab", "Hook"]
var gloves: Array[Node3D] = []
var center := Vector2.ZERO
var radius := 0.0
var hand := 1
var punch := RISE
var from_lane := 0.0
var saved: Array[Vector3] = []
var launch: Array[Vector3] = []

func build(room, rig):
	for side in [-1,1]:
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
	var t := 1.0-pow(1.0-u,1.8)
	var at := launch[1 if hand>0 else 0].lerp(Vector3(0,1.17,3.78),t)
	if punch==RISE: at.y += lerpf(-0.18,0.27,u)*sin(PI*u)
	if punch==HOOK:
		at.x -= 0.27*hand*sin(PI*u)
		at.y += 0.18*sin(PI*u)
	return at

func pose(d,p):
	var f: float = d.phase
	var brace: bool = d.mode=="brace"
	var out: bool = d.mode in ["miss","hit","escape","guarded"]
	var pull := smoothstep(0,0.54,f) if out else 0.0
	var load_t := smoothstep(0,d.wind,f) if brace else 1.0
	var rush := smoothstep(0,0.54,f) if brace and d.cut==0 else 1.0
	var time: float = f if d.mode=="cut" else d.caught
	var u := clampf((time-d.OPEN)/(d.IMPACT-d.OPEN),0,1) if d.mode in ["cut","block"] else 0.0
	var recoil := smoothstep(0.09,d.RECOVER,f) if d.mode=="block" else (0.0 if brace or d.mode=="cut" else 1.0)
	var reach := rush*(1.0-pull)
	d.x = from_lane*(1-rush)
	p.depth = reach*1.08*(1.0-(0.81 if d.perfect else 0.18)*recoil)
	p.rise += 0.216*sin(PI*rush)+0.18*sin(PI*pull)
	p.squash += reach*(0.24 if punch==RISE else 0.09)*load_t*(1.0-smoothstep(0,0.54,u))*(1-recoil)
	p.lean += 0.126*hand*reach*(load_t-2.0*u)*(1-recoil)
	if d.mode=="block":
		p.lean -= hand*0.18*sin(PI*recoil)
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
			var entry := Vector3(from_lane+side*0.81,0.36,0.81) if d.cut==0 else saved[i]
			pos = entry.lerp(guard,smoothstep(0,0.54,load_t)).lerp(pos,smoothstep(0.54,1,load_t))
		elif d.mode=="cut":
			if active: pos = flight(u)
		elif d.mode=="block":
			pos = saved[i].lerp(rest,recoil)
			if active: pos += Vector3(-0.36*side,0.18,-0.54)*sin(PI*recoil)
		elif out: pos = saved[i].lerp(Vector3(side,0.27,0.63),pull)
		else: pos = rest
		g.position = pos
		g.rotation.z = side*(-0.27 if active and punch==HOOK else 0.18)
		g.rotation.x = -0.72*(1-recoil)*u if active else 0.0
		var size := (smoothstep(0,0.27,f) if brace and d.cut==0 else 1.0)*(1.0-pull)
		g.visible = size>0.01
		g.scale = Vector3.ONE*maxf(size,0.01)
		if active:
			center = d.camera.unproject_position(pos)
			radius = center.distance_to(d.camera.unproject_position(pos+Vector3.RIGHT*0.333))
