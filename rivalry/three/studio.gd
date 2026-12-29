extends RefCounted
## A low-contrast floor, sunlit skirting and the windowsill plant earned through play.
var plant: Node3D
var under: Node3D
var leaves: Array[Node3D] = []

# Repeated seams have identical geometry and material. Draw one group per
# colour so a wider room doesn't submit a separate draw for each joint.
func seams(room,points: PackedVector3Array,size: Vector3,tint: Color):
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	var box := BoxMesh.new()
	box.size = size
	box.material = mat
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = box
	batch.instance_count = points.size()
	for i in points.size():
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,points[i]))
	var seams_node := MultiMeshInstance3D.new()
	seams_node.multimesh = batch
	room.add_child(seams_node)

func build(room,r):
	# The hand-painted steel and face use unlit planes. Keep the room in that palette.
	r._box(room,Vector3(0,0.063,-4.54),Vector3(81,0.126,0.09),Color("e6ceaf"))
	r._box(room,Vector3(0,0.135,-4.54),Vector3(81,0.027,0.09),Color("f9ecdc"))
	var rows := PackedVector3Array()
	var joints := PackedVector3Array()
	for i in 5:
		var z := -3.6+i*1.62
		rows.append(Vector3(0,0.0009,z))
		for k in range(-4,5):
			joints.append(Vector3(k*4.5+2.25*(i%2)+1.08,0.0009,z-0.81))
	seams(room,rows,Vector3(72,0.0018,0.018),Color("e6d5c2"))
	seams(room,joints,Vector3(0.012,0.0018,1.62),Color("e9dac8"))
	var glow: Node3D = r._shade(room,Vector2(10,6),0.36)
	glow.position = Vector3(-2.7,0.003,-1.08)
	glow.material_override.albedo_color = Color("fff3cf77")
	under = r._shade(room,Vector2(1.8,0.99),0.36)
	plant = Node3D.new()
	room.add_child(plant)
	plant.position = Vector3(3.42,0,-3.6)
	r._shade(plant,Vector2(1.89,1.08),0.21).position.y = 0.006
	var pot := CylinderMesh.new()
	pot.top_radius = 0.396
	pot.bottom_radius = 0.288
	pot.height = 0.54
	r._solid(plant,pot,Vector3(0,0.27,0),Color("ce8966"))
	r._ball(plant,Vector3(0,0.52,0),Vector3(0.423,0.081,0.423),Color("f3b78f"))
	for i in range(-2,3):
		var leaf := Node3D.new()
		plant.add_child(leaf)
		leaves.append(leaf)
		leaf.position = Vector3(0,0.54,i*0.045)
		var length := 0.63-absf(i)*0.108
		r._ball(leaf,Vector3(0,length,0),Vector3(0.162,length,0.09),Color("678b76") if i%2==0 else Color("91ab87"))

func place(d):
	under.position = d.rig.base_shadow.position+Vector3.UP*0.003
	var lift: float = maxf(d.rig.actor.position.y,0)
	under.scale = Vector3.ONE*maxf(0.36,1-0.63*lift)
	under.material_override.albedo_color = Color(0.27,0.16,0.12,0.36*maxf(0,1-2*lift))
	plant.visible = d.record.data.style and d.record.data.days>0
	if plant.visible:
		var breeze := 0.0 if d.record.data.calm else sin(d.clock*1.8)*0.045
		for i in leaves.size(): leaves[i].rotation.z = (i-2)*0.54+breeze

func ribbon(d):
	var h: Node2D = d.hud
	var mid := Vector2(d.screen.x/2,d.safe_top+33*d.unit)
	for i in 9:
		var n := 1+i
		for side in [-1,1]:
			var score: int = d.tactics.you if side<0 else d.tactics.blob
			var colour: Color = d.TEAL if side<0 else d.RUST
			var pos: Vector2 = mid+Vector2(side*(9+i*9),22)*d.unit
			h.draw_circle(pos,2.7*d.unit,colour if score>=n else Color("dfcfbc"),true,-1,true)
