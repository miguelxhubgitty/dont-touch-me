extends RefCounted
## Small, unlit meshes. Paint the planes of the steel and the brass directly
## so the palette stays close to the illustrated character on Web and desktop.

const INK := Color("202124")
const IVORY := Color("fffdf8")
const BRASS := Color("e9b465")
const LENGTH := 2.07
const TIP := Vector3(0,0.078,LENGTH)
const BODY := preload("res://assets/blob/body.png")

var actor := Node3D.new()
var eyes := ImmediateMesh.new()
var shoulder := Node3D.new()
var fist := Node3D.new()
var sword := Node3D.new()
var book := Node3D.new()
var covers := [Node3D.new(),Node3D.new()]
var hands := [Node3D.new(),Node3D.new()]
var base_shadow: Node3D
var book_shadow: Node3D
var blade_shadow: Node3D
var flash: Node3D
var profile := PackedFloat32Array()
var paint := StandardMaterial3D.new()

func build(room: Node3D):
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_box(room,Vector3(0,-0.065,8),Vector3(90,0.13,25),Color("efdfcd"))
	_box(room,Vector3(0,0.018,-4.49),Vector3(90,0.036,0.018),Color("d9c3ad"))
	base_shadow = _shade(room,Vector2(3.0,1.94),0.24)
	book_shadow = _shade(room,Vector2(1.68,0.72),0.21)
	blade_shadow = _shade(room,Vector2(0.74,LENGTH*1.44),0.13)
	room.add_child(actor)
	_body()
	_attach(actor,eyes,Vector3.ZERO).material_override = paint
	room.add_child(book)
	_book()
	room.add_child(shoulder)
	shoulder.add_child(fist)
	fist.add_child(sword)
	_ball(fist,Vector3.ZERO,Vector3(0.207,0.194,0.195),INK)
	_weapon()

func _attach(parent: Node3D, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	parent.add_child(instance)
	instance.position = at
	return instance

func _solid(parent: Node3D, mesh: PrimitiveMesh, at: Vector3, tint: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = tint
	mesh.material = material
	return _attach(parent,mesh,at)

func _box(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _solid(parent,mesh,at,color)

func _ball(parent: Node3D, at: Vector3, radius: Vector3, color: Color):
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 24
	mesh.rings = 12
	_solid(parent,mesh,at,color).scale = radius

func _shade(parent: Node3D, size: Vector2, opacity: float) -> Node3D:
	var texture := GradientTexture2D.new()
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5,0.5)
	texture.fill_to = Vector2(1,0.5)
	texture.gradient = Gradient.new()
	texture.gradient.offsets = PackedFloat32Array([0,0.54,0.78,1])
	texture.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0.75),Color(1,1,1,0.36),Color(1,1,1,0)])
	var mesh := PlaneMesh.new()
	mesh.size = size
	var node := _solid(parent,mesh,Vector3.ZERO,Color(Color("563524"),opacity))
	node.material_override = mesh.material
	node.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	node.material_override.albedo_texture = texture
	return node

# A brass-rimmed, padded disc. The match projects the same rim for taps.
func buckler(room: Node3D) -> Node3D:
	var disc := Node3D.new()
	room.add_child(disc)
	_ball(disc,Vector3.ZERO,Vector3(1,1,0.09),Color("603f2a"))
	_ball(disc,Vector3(0,0,0.045),Vector3(0.963,0.963,0.09),BRASS)
	_ball(disc,Vector3(0,0,0.081),Vector3(0.819,0.819,0.135),Color("285157"))
	_ball(disc,Vector3(0,0.036,0.117),Vector3(0.765,0.765,0.117),Color("437477"))
	_ball(disc,Vector3(0,0,0.198),Vector3(0.342,0.342,0.18),Color("ad672d"))
	_ball(disc,Vector3(0,0.045,0.216),Vector3(0.306,0.306,0.18),BRASS)
	for i in 6:
		var v := Vector2.from_angle(TAU*i/6)*0.648
		_ball(disc,Vector3(v.x,v.y,0.198),Vector3.ONE*0.054,IVORY)
	disc.visible = false
	return disc

# Revolve horizontal slices of the original ink silhouette around the vertical
# axis. The same radii describe the solid body for the player's tap ray.
func _body():
	var image := BODY.get_image()
	if image.is_compressed(): image.decompress()
	var rect := image.get_used_rect()
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RINGS := 54
	const SIDES := 72
	for i in RINGS+1:
		var y := rect.end.y-1-roundi((rect.size.y-1)*float(i)/RINGS)
		var left := rect.position.x
		while left<rect.end.x and image.get_pixel(left,y).a<0.5: left+=1
		var right := rect.end.x-1
		while right>left and image.get_pixel(right,y).a<0.5: right-=1
		var radius := 0.0 if i==0 or i==RINGS else (right-left+1)*1.8/rect.size.y*0.5
		profile.append(radius)
		var h := float(i)/RINGS
		for j in SIDES:
			var v := Vector2.from_angle(TAU*j/SIDES)
			var light := clampf(h*0.87-v.x*0.23+v.y*0.08,0,1)
			mesh.set_color(Color("18191d").lerp(Color("2d2e32"),light))
			mesh.add_vertex(Vector3(v.x*radius,h*1.8,v.y*radius*0.81))
			if i>0:
				var a := i*SIDES+j
				var b := i*SIDES+(j+1)%SIDES
				for k in [a,b,b-SIDES,a,b-SIDES,a-SIDES]: mesh.add_index(k)
	mesh.set_material(paint)
	_attach(actor,mesh.commit(),Vector3.ZERO)

func radius_at(y: float) -> float:
	var h := clampf(y/1.8,0,1)*(profile.size()-1)
	var i := mini(floori(h),profile.size()-2)
	return lerpf(profile[i],profile[i+1],h-i)

# White patches wrap over the surface, with a single sloped upper lid per eye.
func expression(gaze: Vector2, lid: float, glare: float, surprise: float, wink := 0.0, grin := 0.0):
	eyes.clear_surfaces()
	eyes.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	eyes.surface_set_color(IVORY)
	for side in [-1,1]:
		var centre := Vector2(0.306*side,1.242)+gaze
		var curve := maxf(grin,wink if side>0 else 0)
		if curve>0.001:
			_arc_eye(centre,curve,lid,surprise,glare,side)
			continue
		var prev := Vector2.ZERO
		var opening := lid
		for j in 37:
			var v := Vector2.from_angle(TAU*j/36)
			v.y = minf(v.y,lerpf(1.0,0.37+side*v.x*0.59,glare))
			var p := centre+v*Vector2(0.108,0.171*opening)*(1.0+0.21*surprise)
			if j>0:
				for at: Vector2 in [centre,prev,p]:
					var r := radius_at(at.y)
					var depth := 0.81*sqrt(maxf(0,r*r-at.x*at.x))
					eyes.surface_add_vertex(Vector3(at.x,at.y,depth+0.014))
			prev = p
	eyes.surface_end()

# A closed eye curves along the ink body. Paired strips keep the inside
# of the arch open when the white patch narrows to a smile.
func _arc_eye(at: Vector2, amount: float, lid: float, surprise: float, glare: float, side: int):
	var left := Vector2.ZERO
	var right := Vector2.ZERO
	for j in 19:
		var x := cos(PI*j/18)
		var p := at+Vector2(x*lerpf(0.108*(1+0.21*surprise),0.135,amount),amount*(0.108*(1-x*x)-0.018))
		var half_h := sin(PI*j/18)*lerpf(lid*0.171*(1+0.21*surprise),0.031,amount)
		var a := p+Vector2.UP*half_h
		var edge := lerpf(1.0,0.37+side*x*0.59,glare*(1-amount))
		var b := p-Vector2.UP*minf(half_h,edge*0.171*lid*(1.0+0.21*surprise))
		if j>0:
			for v: Vector2 in [left,right,a,a,right,b]:
				var r := radius_at(v.y)
				var z := 0.81*sqrt(maxf(0,r*r-v.x*v.x))
				eyes.surface_add_vertex(Vector3(v.x,v.y,z+0.018))
		left = a
		right = b

func _book():
	# The spine and cloth covers face the player. Pages always face the reader.
	for i in 2:
		var side := i*2-1
		var leaf: Node3D = covers[i]
		book.add_child(leaf)
		_box(leaf,Vector3(0.277*side,0,0),Vector3(0.55,0.71,0.063), Color("30575a") if i==0 else Color("417173"))
		_box(leaf,Vector3(0.271*side,0.014,-0.068),Vector3(0.517,0.729,0.081),Color("ffebc7"))
		_box(leaf,Vector3(0.27*side,0.384,-0.069),Vector3(0.52,0.009,0.081),IVORY)
		_box(leaf,Vector3(0.068*side,0,0.034),Vector3(0.012,0.68,0.009),Color("73918a"))
		leaf.add_child(hands[i])
		hands[i].position = Vector3(0.521*side,-0.08,0.027)
		_ball(hands[i],Vector3.ZERO,Vector3(0.109,0.135,0.104),Color("191a1d"))
	_box(book,Vector3.ZERO,Vector3(0.084,0.72,0.105),Color("254447"))
	for y in [-0.279,0.279]:
		_box(book,Vector3(0,y,0.054),Vector3(0.085,0.027,0.009),BRASS)
	_box(covers[1],Vector3(0.108,-0.365,-0.048),Vector3(0.058,0.216,0.018),Color("ca6040"))

func _quad(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color):
	mesh.set_color(color)
	for v in [a,b,c,a,c,d]: mesh.add_vertex(v)

# The model's +Z axis runs from the fist through the centre of the blade.
# Three chamfers, a ridge and a clipped tip give it a silhouette from either side.
func _weapon():
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := []
	for row in [[0.248,0.135,0.0],[0.39,0.15,0.0],[1.71,0.156,0.0],[1.8,0.144,0.012],[LENGTH,0.042,TIP.y]]:
		var ring := PackedVector3Array()
		for p in [Vector2(0,-1),Vector2(0.036,-0.79),Vector2(0.066,0.12),Vector2(0.03,0.8),Vector2(0,1),Vector2(-0.03,0.8),Vector2(-0.066,0.12),Vector2(-0.036,-0.79)]:
			ring.append(Vector3(p.x,p.y*row[1]*1.17+row[2],row[0]))
		rings.append(ring)
	var colors := ["fffdf3","7297ae","d7ebf1","39526d","456179","d9edf2","8aa5b8","fbf8ed"]
	for j in 8:
		var k := (j+1)%8
		for i in rings.size()-1:
			var a: PackedVector3Array = rings[i]
			var b: PackedVector3Array = rings[i+1]
			var face := Color(colors[j]).lightened(0.135 if i==2 else 0.0)
			_quad(mesh,a[j],a[k],b[k],b[j],face)
			if j==0:
				# A narrow edge separates the bright bevel from the cream wall.
				var lip := Vector3(0,0.015,0)
				_quad(mesh,a[0]-lip,b[0]-lip,b[0],a[0],Color("364857"))
		mesh.set_color(Color("486579"))
		mesh.add_vertex(rings[-1][j])
		mesh.add_vertex(rings[-1][k])
		mesh.add_vertex(TIP)
	mesh.set_material(paint)
	_attach(sword,mesh.commit(),Vector3.ZERO)
	# Leather, brass and a dark lip under the blade.
	_box(sword,Vector3(0,0,-0.009),Vector3(0.11,0.12,0.522),Color("6a4032"))
	for i in [-2,2]:
		_box(sword,Vector3(0,0,0.099*i),Vector3(0.126,0.137,0.028),BRASS)
	_ball(sword,Vector3(0,0,-0.27),Vector3.ONE*0.09,Color("472e25"))
	_ball(sword,Vector3(0,0,-0.288),Vector3.ONE*0.078,BRASS)
	_box(sword,Vector3(0,0,0.241),Vector3(0.156,0.828,0.108),Color("9f5a2a"))
	_box(sword,Vector3(0,0,0.262),Vector3(0.171,0.81,0.084),BRASS)
	for side in [-1,1]:
		_ball(sword,Vector3(0,0.405*side,0.243),Vector3.ONE*0.09,Color("aa6327"))
		_ball(sword,Vector3(0,0.406*side,0.269),Vector3.ONE*0.08,Color("fbd18a"))
		_ball(sword,Vector3(0.085*side,0,0.252),Vector3.ONE*0.083,Color("82502a"))
		_ball(sword,Vector3(0.121*side,0,0.252),Vector3.ONE*0.052,Color("ffdd93"))
	flash = _box(sword,Vector3.ZERO,Vector3(0.135,0.216,0.054),Color("fbfffe"))
	flash.rotation.x = -0.39
