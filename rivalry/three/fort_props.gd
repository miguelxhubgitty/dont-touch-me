extends RefCounted
## Temporary unlit props for the one-throw study. All positions are world-space
## except the bat, whose sweet spot follows the player's actual screen stroke.
const VELVET := Color("487f81")
const WOOD := Color("bf7949")
const TRIM := Color("794530")
const GOLD := Color("f9c663")
const RADIUS := 0.261
var cushions: Array[Node3D] = []
var plank := Node3D.new()
var ball := Node3D.new()
var bat := Node3D.new()
var fist := Node3D.new()
var arm := Node3D.new()
var shadow: Node3D
var shade: Node3D

func build(room, rig):
	shadow = rig._shade(room,Vector2(4.05,1.26),0.27)
	shade = rig._shade(room,Vector2(0.9,0.45),0.18)
	for side in [-1,1]:
		var pad := Node3D.new()
		cushions.append(pad)
		room.add_child(pad)
		var cover := VELVET if side<0 else Color("708aab")
		rig._ball(pad,Vector3.ZERO,Vector3(0.819,0.54,0.405),cover.darkened(0.27))
		rig._ball(pad,Vector3(0,0.036,0.036),Vector3(0.81,0.522,0.405),cover)
		for corner in [-1,1]:
			rig._ball(pad,Vector3(corner*0.666,0.288,0),Vector3(0.135,0.18,0.126),cover)
		rig._ball(pad,Vector3(0,0.162,0.405),Vector3(0.054,0.045,0.036),cover.darkened(0.24))
	room.add_child(plank)
	rig._box(plank,Vector3.ZERO,Vector3(2.97,0.504,0.18),TRIM)
	rig._box(plank,Vector3(0,0.027,0.054),Vector3(2.934,0.414,0.108),WOOD)
	rig._box(plank,Vector3(0,0.189,0.117),Vector3(2.844,0.036,0.018),Color("e4aa6b"))
	for side in [-1,1]:
		rig._ball(plank,Vector3(1.287*side,0.036,0.117),Vector3(0.063,0.063,0.027),TRIM)
		rig._box(plank,Vector3(0.756*side,-0.054,0.117),Vector3(0.405,0.018,0.009),TRIM)
	# Oversized cloth popper. A striped seam and curled ribbon show its spin.
	room.add_child(arm)
	room.add_child(fist)
	rig._ball(arm,Vector3.ZERO,Vector3.ONE,rig.INK)
	rig._ball(fist,Vector3.ZERO,Vector3(0.207,0.194,0.195),rig.INK)
	room.add_child(ball)
	rig._ball(ball,Vector3.ZERO,Vector3.ONE*RADIUS,Color("803635"))
	rig._ball(ball,Vector3(0,0.018,0.009),Vector3.ONE*0.252,Color("d9513c"))
	rig._ball(ball,Vector3.ZERO,Vector3(0.27,0.09,0.27),GOLD)
	rig._ball(ball,Vector3(-0.081,0.153,0.18),Vector3(0.063,0.027,0.036),Color("ffaf84"))
	rig._box(ball,Vector3(0,0.27,0),Vector3(0.135,0.09,0.162),TRIM)
	for j in 3:
		var tail = rig._box(ball,Vector3(0.027*j,0.324+0.054*j,0),Vector3(0.09,0.045,0.045),GOLD)
		tail.rotation.z = -0.63 if j==1 else 0.63
	# Local +Y runs down the bat toward the hand. Its origin is the barrel.
	room.add_child(bat)
	var offset := -0.225
	for profile in [Vector3(0.117,0.108,0.54),Vector3(0.108,0.045,0.36),Vector3(0.045,0.045,0.27),Vector3(0.072,0.072,0.063)]:
		var tube := CylinderMesh.new()
		tube.top_radius = profile.y
		tube.bottom_radius = profile.x
		tube.height = profile.z
		rig._solid(bat,tube,Vector3(0,offset+profile.z/2,0),VELVET if offset>0.63 else WOOD)
		offset += profile.z
	rig._ball(bat,Vector3(0,-0.225,0),Vector3(0.117,0.054,0.117),Color("dd9861"))
	for y in [-0.135,-0.063]:
		var stripe := CylinderMesh.new()
		stripe.top_radius = 0.117
		stripe.bottom_radius = 0.117
		stripe.height = 0.036
		rig._solid(bat,stripe,Vector3(0,y,0),GOLD)

func cover(amount: float, burst: float, scatter: float):
	shadow.visible = amount>0 and scatter<1
	shadow.position = Vector3(0,0.009,-0.18)
	shadow.scale = Vector3(maxf(0.01,amount*(1.0-scatter)),1,1)
	var size := amount*(1.0-scatter)
	for i in 2:
		var side := 2*i-1
		var pad := cushions[i]
		pad.visible = size>0.01
		pad.position = Vector3(side*(0.756+2.34*(1-amount)+2.16*burst),0.54+0.27*sin(PI*amount)+0.81*sin(PI*burst),-0.27+0.54*burst)
		pad.rotation.z = side*(0.117+0.45*(1-amount)-1.44*burst)
		pad.scale = Vector3.ONE*maxf(0.01,size)
	plank.visible = size>0.01
	plank.position = Vector3(-1.89*burst,0.342+0.9*sin(PI*amount)+1.08*sin(PI*burst),0.18+0.72*burst)
	plank.rotation.z = -0.063+0.36*(1-amount)+1.35*burst
	plank.scale = Vector3.ONE*maxf(0.01,size)

func hand(point: Vector3, amount: float):
	fist.visible = amount>0.01
	arm.visible = fist.visible
	if not fist.visible: return
	var shoulder := Vector3(0.45,0.9,-1.26)
	fist.position = shoulder.lerp(point-Vector3(0.045,0.27,0.018),amount)
	fist.scale = Vector3.ONE*amount
	var z := shoulder.direction_to(fist.position)
	var x := Vector3.UP.cross(z).normalized()
	arm.transform = Transform3D(Basis(x*0.108*amount,z.cross(x)*0.108*amount,z*shoulder.distance_to(fist.position)*0.54),shoulder.lerp(fist.position,0.5))

func toss(at: Vector3, spin: float, size: float, squash: float):
	ball.visible = size>0.01
	shade.visible = ball.visible and at.z<2.7
	shade.position = Vector3(at.x,0.018,at.z)
	shade.scale = Vector3.ONE*maxf(0.01,size*(1.0-smoothstep(2.16,2.7,at.z)))
	ball.position = at
	ball.rotation.z = spin
	ball.scale = Vector3(1.0+squash,1.0-squash,1)*maxf(size,0.01)

func swing(camera: Camera3D, tip: Vector2, handle: Vector2, amount: float):
	bat.visible = amount>0.01
	if not bat.visible: return
	const GAP := 0.63
	bat.position = camera.project_position(tip,GAP)
	var down := (camera.project_position(tip+handle,GAP)-bat.position).normalized()
	var normal := camera.global_basis.z
	bat.basis = Basis(down.cross(normal),down,normal).scaled(Vector3.ONE*0.342*amount)
