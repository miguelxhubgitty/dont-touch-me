extends RefCounted
## The returning rival keeps an eye on the player over his book or tea.
const RIM := Color("fff2d8")
const CLAY := Color("b65536")
var mug := Node3D.new()
var hands := Node3D.new()
var steam: Array[Node3D] = []
var shadow: Node3D

func build(room: Node3D, rig):
	room.add_child(mug)
	mug.add_child(hands)
	shadow = rig._shade(room,Vector2(1.08,0.81),0.24)
	var handle := TorusMesh.new()
	handle.inner_radius = 0.09
	handle.outer_radius = 0.171
	rig._solid(mug,handle,Vector3(0.351,0,0),CLAY).rotation.x = PI/2
	for row in [[0.315,0.252,0.405,0.0,CLAY],[0.318,0.318,0.045,0.198,RIM],
			[0.28,0.28,0.009,0.222,Color("633926")],[0.252,0.252,0.054,-0.216,RIM],
			[0.297,0.291,0.036,0.045,rig.BRASS]]:
		var band := CylinderMesh.new()
		band.top_radius = row[0]
		band.bottom_radius = row[1]
		band.height = row[2]
		rig._solid(mug,band,Vector3(0,row[3],0),row[4])
	for side in [-1,1]:
		rig._ball(hands,Vector3(0.288*side,-0.072,0.126),Vector3(0.099,0.108,0.108),rig.INK)
		var curl := Node3D.new()
		mug.add_child(curl)
		steam.append(curl)
		for i in 9:
			rig._ball(curl,Vector3(0.027*sin(i*0.6),i*0.0225,0),Vector3(0.014,0.021,0.014),RIM)

func place(rig, has_tea: bool, shown: bool, hold: float, look: float, bet: int, clock: float):
	mug.visible = shown
	var hand := hold if has_tea else 0.0
	var sip := smoothstep(0.18,0.9,sin(clock*1.53-0.9))*hand
	var side := bet if absi(bet)==1 else 0
	var peek := look*(0.81+0.18*sin(clock*2.7)) if bet else 0.0
	var glance := side*peek
	var check := peek if bet==2 else 0.0
	var tilt := peek if bet==3 else 0.0
	mug.position = Vector3(1.98*(1-hand)+0.477*glance*hand,
			0.252+0.351*hand+0.207*sip+0.225*peek*hand+0.36*sin(PI*hand),
			0.18+1.08*hand+0.189*sin(PI*hand))
	mug.rotation = Vector3(-0.234*sip,-0.126*(1-hand),-0.144*glance*hand)
	hands.visible = hand>0.54
	shadow.visible = shown and hand<0.45
	shadow.position = Vector3(mug.position.x,0.009,mug.position.z)
	for i in 2:
		var t := fmod(clock*0.63+0.5*i,1.0)
		steam[i].position = Vector3((i-0.5)*0.162+0.036*sin(TAU*t),0.234+0.27*t,0.054)
		steam[i].scale = Vector3.ONE*(0.009+0.99*sin(PI*t))
	if not has_tea and peek>0:
		rig.book.position += Vector3(0.351*glance,0.207*peek,0.054*peek)
		rig.book.rotation.z += 0.207*glance
	if look>0 and (has_tea or bet):
		var blink := smoothstep(0.0,0.09,absf(fmod(clock,3.87)-2.43))
		var lid := lerpf(1.0,0.09+0.91*blink,look)
		lid *= 1.0-0.72*sip*(1.0-peek)-0.36*check
		var gaze := Vector2(0.117*glance+0.054*sin(clock*2.7)*look*(1-peek),0.063*peek-0.054*look)
		rig.expression(gaze,lid,tilt,0.27*peek)

# A counter only ever tests the body. This wind-up duck travels below it.
func duck(hud: Node2D, at: Vector2, size: float, t: float, reverse := false):
	var outline := Color("6c3926")
	var yellow := Color("ffdc74")
	var hub := Color("296b66")
	hud.draw_set_transform(at,sin(t*13.5)*0.09,Vector2(-size if reverse else size,size))
	hud.draw_line(Vector2(-9,-4),Vector2(-12,-20),outline,2.7,true)
	for side in [-1,1]:
		var loop := Vector2(-12+side*4*cos(t*12),-18)
		hud.draw_arc(loop,4,0,TAU,18,outline,2.25,true)
	for x in [-10,9]:
		hud.draw_circle(Vector2(x,12),6,hub,true,-1,true)
		hud.draw_circle(Vector2(x,12),2,RIM,true,-1,true)
	for stroke in [2.0,0.0]:
		var ink := outline if stroke>0 else yellow
		hud.draw_line(Vector2(-9,2),Vector2(8,2),ink,19+2*stroke,true)
		hud.draw_circle(Vector2(-9,2),9.5+stroke,ink,true,-1,true)
		hud.draw_circle(Vector2(8,2),9.5+stroke,ink,true,-1,true)
		hud.draw_circle(Vector2(10,-9),9+stroke,ink,true,-1,true)
	hud.draw_circle(Vector2(12,-11),2.25,outline,true,-1,true)
	hud.draw_line(Vector2(17,-6),Vector2(24,-6),CLAY,5,true)
	hud.draw_arc(Vector2(-3,-2),8,0,PI,18,Color("d08331"),3,true)
	hud.draw_set_transform(Vector2.ZERO)
