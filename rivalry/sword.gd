extends RefCounted
## One performance in the room's 450-unit playfield. Positive pitch brings the tip
## towards the viewer. Both the projected faces and the swipe target use point().

const INK = Color("202124")
const PAGE = Color("fffdf8")
const BRASS = Color("d8a355")
const STEEL = Color("8199ac")
const LIGHT = Color("d1dfe7")
const LENS := 348.0
const CENTRE := Vector2(225, 244)
const TIP := Vector3(193,3,3)
const WIND := 0.81
const HOLD := 0.09
const BOUNCE := 0.18
const OUTLINE = [[25,-14],[142,-18],[159,-17],[193,2],[194,7],[192,10],[157,16],[25,14]]
# Screen travel is chosen once per wind-up, independently of the blob's last dodge.
const CUTS := [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP,
	Vector2(1,1), Vector2(-1,1), Vector2(1,-1), Vector2(-1,-1)]

# Time from lift, weight shift, width, height, lean, rise, swing position, pitch, roll.
# Swing position goes from -1 to +1 in front of him while the edge is live.
const SWING = [
	[-0.90, 0.0, 149.0, 122.0,   2.0, 0.0, -0.18, -1.54, 1.4],
	[-0.57, 0.0, 160.0, 105.0, -18.0, 0.0, -0.27, -1.54, 1.4],
	[-0.39,-6.0, 134.0, 127.0,   4.0, 6.0, -0.45, -1.36, 1.2],
	[-0.25,-9.0, 159.0, 103.0,  15.0, 0.0, -0.55, -1.08, 0.9],
	[0.0,  -9.0, 144.0, 111.0, -10.0, 0.0, -1.02, -0.54, 0.31],
	[0.07, -9.0, 155.0,  94.0, -20.0, 0.0, -0.99, -0.51, 0.24],
	[0.23, -5.0, 124.0, 128.0, -22.0, 0.0, -0.81, -0.39, 0.42],
	[0.41, -4.0, 161.0,  89.0,  11.0, 0.0, -0.90, -0.48, 0.39],
	[0.61,-12.0, 126.0, 126.0, -18.0, 0.0, -1.08, -0.71, 0.78],
	[0.72,-16.0, 132.0, 112.0, -31.0, 0.0, -1.12, -0.89, 1.18],
	[0.81,-18.0, 152.0,  92.0, -30.0, 0.0, -1.18, -0.95, 1.24],
	[0.90,-15.0, 131.0, 124.0, -12.0, 0.0, -1.15, -0.45, 1.02],
	[0.99,-12.0, 128.0, 121.0, -14.0, 0.0, -1.00,  0.69, 0.33],
	[1.26, -6.0, 131.0, 118.0,  -5.0, 0.0, -0.44,  0.83, 0.14],
	[1.44,  0.0, 129.0, 121.0,   4.0, 0.0,  0.00,  0.88, 0.0],
	[1.62,  6.0, 135.0, 113.0,  13.0, 0.0,  0.44,  0.83,-0.11],
	[1.89, 12.0, 139.0, 109.0,  24.0, 0.0,  1.00,  0.69,-0.24],
]
# On impact the last three columns become offsets from the actual contact.
const RECOIL = [
	[0.0],
	[0.045,  0.0, 145.0,  99.0,  5.0,  0.0, -0.036, 0.0, 0.14],
	[0.11, -13.0, 120.0, 126.0,-22.0, 10.0, -0.24, -0.27,0.54],
	[0.18, -24.0, 123.0, 128.0,-30.0, 13.0, -0.45, -0.81,0.81],
	[0.285,-27.0, 164.0,  83.0,-12.0,  0.0, -0.54, -1.26,0.90],
	[0.43, -27.0, 126.0, 121.0,  3.0,  0.0, -0.54, -1.26,0.90],
	[0.605,-26.0, 138.0, 107.0, -2.0,  0.0, -0.54, -1.26,0.90],
	[0.755,-26.0, 142.0, 102.0,  2.0,  0.0, -0.54, -1.26,0.90],
	[0.855,-26.0, 136.0, 110.0,  1.0,  0.0, -0.54, -1.26,0.90],
	[1.35, -26.0, 139.0, 109.0,  0.0,  0.0, -0.54, -1.26,0.90],
]
const MISS = [
	[0.0],
	[0.09, 18.0, 141.0, 101.0, 23.0, 0.0, 0.135, 0.0, -0.27],
	[0.18, 21.0, 149.0,  91.0, 11.0, 0.0, 0.225,-0.45,-0.54],
	[0.32, 21.0, 124.0, 101.0,  0.0, 0.0, 0.27, -1.44,-0.81],
]

var flat := "--flat" in OS.get_cmdline_user_args()
var active := false
var behind := false
var facing := 1
var direction := Vector2.RIGHT
var stow_reach := 0.0
var grip := Vector2.ZERO
var foot := Vector2.ZERO
var size := Vector2.ZERO
var lean := 0.0
var angles := Vector3.ZERO
var edge := PackedVector2Array()
var glint := 0.0
var gold := false
var startled := 0.0
var reach := 1.0
var start_x := 225.0
var entry_size := Vector2.ZERO
var drawing_again := false
var stowing := false
var stow_grip := Vector2.ZERO
var stow_angle := 0.0
var stow_started := 0.0
var caught := []
var current := []
var last_tip := Vector2.ZERO
var miss_line := PackedVector2Array()

func begin(room, index: int):
	direction = CUTS[index % CUTS.size()].normalized()
	facing = -1 if direction.x<0 or direction==Vector2.UP else 1
	start_x = room.pos.x
	drawing_again = not active
	entry_size = size if active else room.rival.body_size(room)
	miss_line.clear()

func catch_pose():
	caught = current.duplicate()
	caught[0] = 0.0

func _sample(keys: Array, t: float, first: Array = []) -> Array:
	var i := 0
	while i + 2 < keys.size() and t > keys[i+1][0]:
		i += 1
	var a: Array = first if i == 0 and not first.is_empty() else keys[i]
	var b: Array = keys[i+1]
	var u := clampf(inverse_lerp(a[0], b[0], t), 0, 1)
	# Keep the steel moving through the fast cut and the slow crossing.
	if a[0] < WIND or not first.is_empty():
		u = smoothstep(0, 1, u)
	var row := [t]
	for j in range(1, a.size()):
		row.append(lerpf(a[j], b[j], u))
	return row

# Author the horizontal swing at the point the player follows. The tip curls
# out from eye height, then runs low across his front. The wrist leads up.
func _low_cut(t: float, roll: float, fold: float, tucked: Vector2):
	var bend := Vector2(103,272)
	var tip: Vector2
	if t < 1.0/3:
		tip = Vector2(101,211).bezier_interpolate(Vector2(76,237),Vector2(74,261),bend,t*3)
	else:
		tip = bend.bezier_interpolate(Vector2(161,294),Vector2(261,291),Vector2(333,292),(t*3-1)*0.5)
	var turn := clampf(t,0,1)
	var hand := Vector2(234,274).bezier_interpolate(Vector2(189,261),Vector2(99,99),Vector2(198,216),turn)
	# Show more of the edge as the point comes towards us.
	roll = 0.63 + roll*0.54 + 0.36*sin(PI*turn)
	var shaft := Vector3(tip.x-hand.x,tip.y-hand.y,0)
	# Invert point(): the camera ray through the drawn tip meets the sphere
	# swept by the rigid sword. Use the intersection closer to the player.
	if not flat:
		var ray := Vector3(tip.x-CENTRE.x,tip.y-CENTRE.y,-LENS).normalized()
		var closest := shaft.slide(ray)
		shaft = closest - ray*sqrt(maxf(0,TIP.length_squared()-closest.length_squared()))
	# Account for the small offset of the clipped point on the front face.
	var side := Vector2(TIP.y,TIP.z).rotated(roll)
	var projected := Vector2(shaft.x,shaft.y)
	var forward := sqrt(maxf(0,projected.length_squared()-side.x*side.x))
	var yaw := projected.angle()-atan2(side.x,forward)
	var pitch := 0.0 if flat else atan2(shaft.z,forward)-atan2(side.y,TIP.x)
	angles = Vector3(yaw,pitch,roll)
	reach = (forward/TIP.x if flat else 1.0)*(1.0-fold)
	hand.x = CENTRE.x + (hand.x-CENTRE.x)*facing
	grip = hand.lerp(foot+tucked,fold)

func _sweep(u: float, pitch: float, roll: float, fold: float, loading: bool):
	var tucked := Vector2(facing*27,-72)
	if loading:
		var side := 1 if direction.y<0 and direction.x!=0 else -1
		tucked = Vector2(side*facing*63,-54)
	if is_zero_approx(direction.y):
		_low_cut((u+1)*0.5,roll,fold,tucked)
		return
	var travel := Vector2(absf(direction.x),direction.y)
	var vertical := is_zero_approx(travel.x)
	var blade := Vector2.RIGHT if vertical else Vector2(travel.y,-travel.x)
	var arc := u*(0.18 if vertical else 0.234)
	var axis := blade*cos(arc) + travel*sin(arc)
	var hand := Vector2(0,212 if vertical else 234)
	hand += travel*u*(49 if vertical else 54)
	hand -= blade*(63 if vertical else 60)
	# Bring diagonal cuts towards the viewer to keep the tip clear of the HUD.
	if not vertical:
		pitch += smoothstep(0,0.54,pitch)*(0.081+0.162*u*u-0.054*travel.y*u)
		fold = maxf(fold,0.072*smoothstep(1.0,1.18,absf(u)))
	hand.x = CENTRE.x + hand.x*facing
	grip = hand.lerp(foot+tucked,fold)
	angles = Vector3(axis.angle(), pitch, roll)
	reach = 1.0-fold

func _reaction(keys: Array, elapsed: float, ordinary_block := false):
	var origin := caught.duplicate()
	for j in [6,7,8]: origin[j] = 0.0
	current = _sample(keys,elapsed,origin)
	for j in [6,7,8]: current[j] += caught[j]
	current[6] = clampf(current[6],-1.18,1.23)
	if elapsed>0.0: gold = false
	if ordinary_block:
		current[1] = lerpf(current[1],caught[1],0.36)
		current[5] *= 0.54

func update(room):
	var mode: String = room.mode
	var phase: float = room.phase
	var was_active := active
	active = false
	if room.mixed:
		stowing = false
		return
	# Finish withdrawing the prop behind his shoulder as the normal actor takes over.
	# This is cosmetic. The visible guard and the body already accept the next input.
	if mode in ["guard","hit","result"] and (mode != "result" or room.you==10):
		if was_active:
			stow_grip = grip - foot
			stow_angle = angles.y
			stow_reach = reach
			stow_started = room.clock
		var elapsed: float = room.clock-stow_started
		stowing = (was_active or stowing) and elapsed < BOUNCE
		if stowing:
			var u := smoothstep(0,BOUNCE,elapsed)
			foot = room.pos + Vector2(0,44)
			grip = foot + stow_grip.lerp(Vector2(facing*21,-72),u)
			angles.y = lerpf(stow_angle,-1.54,u)
			reach = stow_reach*(1.0-u)
			gold = false
		return
	stowing = false
	var t: float = phase / room.pace()
	var release := 0.0
	match mode:
		"glare": t = phase - 0.9
		"windup": pass
		"attack": t += WIND
		"clash", "counter":
			release = maxf(0, phase - HOLD) if mode == "clash" else BOUNCE + phase
			if caught.is_empty():
				return
			t = 0.0
		"boast", "result":
			if miss_line.is_empty() or phase >= 0.32:
				return
			t = 0.0
		_: return
	active = true
	var fold := 0.0
	if mode in ["clash", "counter"]:
		_reaction(RECOIL, release, not room.perfect)
		fold = smoothstep(0.036,0.27,release)
	elif mode in ["boast", "result"]:
		_reaction(MISS,phase)
		fold = smoothstep(0.09,0.32,phase)
	else:
		current = _sample(SWING,t)
		glint = smoothstep(WIND+0.09,WIND+room.IMPACT,t)
		gold = mode == "attack" and phase >= room.GOLD_START * room.pace()
		fold = 1.0 - smoothstep(-0.45,-0.09,t)
		# Keep the blade pulled back during the load, then extend into the slow pass.
		fold = maxf(fold,0.27*(1.0-smoothstep(WIND+0.09,WIND+room.SLOW_START,t)))
	var motion := 0.26 if room.reduced else 1.0
	var weight := 0.36 if is_zero_approx(direction.x) else 1.0
	var x: float = CENTRE.x + current[1]*facing*weight
	size = Vector2(current[2],current[3])
	if mode in ["glare","windup"]:
		var enter := smoothstep(-0.9,-0.45,t) if mode=="glare" else smoothstep(0,0.36,t)
		x = lerpf(start_x,x,enter)
		size = entry_size.lerp(size,enter)
		if mode=="windup" and drawing_again:
			fold = maxf(fold,1.0-enter)
	room.pos.x = x
	foot = Vector2(x,room.pos.y+44-current[5]*motion)
	lean = current[4]*facing*motion*weight
	_sweep(current[6],current[7],current[8],fold,mode in ["glare","windup","attack"])
	startled = smoothstep(0,0.09,release) * (1.0-smoothstep(0.90,1.35,release))
	behind = (mode=="glare" and t < -0.27) or release > 0.135
	# Exclude the guard, cap and hidden heel. This is the longitudinal seam of the actual face.
	edge = PackedVector2Array([point(36,0,3),point(185,4,3)])
	last_tip = point(TIP.x,TIP.y,TIP.z)
	if mode in ["boast","result"] and phase<=0.09 and (last_tip-miss_line[-1]).dot(direction)>0.0:
		miss_line.append(last_tip)

func miss():
	caught = SWING[-1].duplicate()
	caught[0] = 0.0
	miss_line = PackedVector2Array([last_tip])

func point(length: float, breadth := 0.0, thickness := 0.0) -> Vector2:
	var axis := Vector2.from_angle(angles.x)
	var cross_section := Vector2(breadth, thickness).rotated(angles.z)
	var depth := Vector2(length*reach, cross_section.y).rotated(angles.y)
	var forward := length*reach*cos(minf(0,angles.y)) if flat else depth.x
	var offset := axis*forward + Vector2(-axis.y,axis.x)*cross_section.x
	var at := grip + Vector2(facing*offset.x,offset.y)
	return at if flat else CENTRE + (at-CENTRE)*(LENS/(LENS-depth.y))

func body_transform() -> Transform2D:
	return Transform2D(Vector2(size.x/235,0),Vector2(-lean/192,size.y/192),foot)

# Work in signed distances to the moving visible seam. A finger must supply
# real crosswise motion. A stationary pointer cannot win by waiting for the blade.
func crossing(a: Vector2, b: Vector2, previous: PackedVector2Array) -> Variant:
	var delta := b-a
	var axis := (edge[1]-edge[0]).normalized()
	var travel := axis.cross(delta)
	if delta.length_squared() < 0.0001 or absf(travel) < 0.42*delta.length():
		return null
	var last := previous if previous.size() == 2 else edge
	var old_axis := (last[1]-last[0]).normalized()
	var before := old_axis.cross(a-last[0])
	var after := axis.cross(b-edge[0])
	if before*after > 0 or (after-before)*travel <= 0:
		return null
	var f := clampf(-before/(after-before),0,1)
	var start := last[0].lerp(edge[0],f)
	var end := last[1].lerp(edge[1],f)
	var along := (a.lerp(b,f)-start).dot(end-start)/(end-start).length_squared()
	if along < 0.0 or along > 1.0:
		return null
	# Validate at the instant of crossing. Between sparse touch events the
	# displayed edge can travel entirely past the start of the swipe segment.
	var contact := start.lerp(end,along)
	if contact.distance_to(a.lerp(b,f))>9.0:
		return null
	# Hold the current pose with the spark on the same point of the steel.
	return edge[0].lerp(edge[1],along)

func _face(canvas: CanvasItem, coords: Array, color: Color):
	var poly := PackedVector2Array()
	for v in coords:
		poly.append(point(v[0],v[1],3))
	if Geometry2D.triangulate_polygon(poly).size() > 0:
		canvas.draw_colored_polygon(poly,color)

func _draw_edges(canvas: CanvasItem):
	# Join the projected faces along the outer silhouette. Cap the corners so
	# the clipped point stays blunt even during the narrow, edge-on turn.
	var vertices := PackedVector2Array()
	for v in OUTLINE:
		vertices.append(point(v[0],v[1],3))
		if not flat: vertices.append(point(v[0],v[1],-3))
	var rim := Geometry2D.convex_hull(vertices)
	if rim.size()<4: return
	rim.resize(rim.size()-1)
	canvas.draw_colored_polygon(rim,Color("64788a"))
	for i in rim.size():
		canvas.draw_line(rim[i-1],rim[i],INK,4,true)
		canvas.draw_circle(rim[i],2,INK,true,-1,true)

func _star(canvas: CanvasItem, at: Vector2, radius: float, color: Color):
	var rays := PackedVector2Array()
	for i in 8:
		rays.append(at + Vector2.from_angle(i*PI/4+0.18) * (radius if i%2==0 else radius*0.18))
	canvas.draw_colored_polygon(rays,color)

func draw_weapon(canvas: CanvasItem):
	if reach <= 0.06:
		return
	var shoulder := body_transform()*Vector2(clampf((grip.x-foot.x)/54,-1,1)*69,-77)
	canvas.draw_line(shoulder,grip,INK,24,true)
	var axis := (point(72)-grip).normalized()
	var across := Vector2(-axis.y,axis.x)
	var guard := point(24)
	# Keep a readable leather wrap between the soft fist and pommel even end-on.
	var end := grip - axis*maxf(37,point(-42).distance_to(grip))
	canvas.draw_line(end,guard,INK,16,true)
	canvas.draw_line(end,guard,Color("754c3a"),11,true)
	for i in 3:
		var band := end+axis*(9+i*6)
		canvas.draw_line(band-across*4-axis*2,band+across*4+axis*2,Color("d4a575"),2,true)
	canvas.draw_circle(end,10,INK,true,-1,true)
	canvas.draw_circle(end,7.5,BRASS,true,-1,true)
	canvas.draw_circle(end-Vector2(2,3),1.9,PAGE,true,-1,true)

	_draw_edges(canvas)
	_face(canvas,OUTLINE,STEEL)
	_face(canvas,[[25,-14],[142,-18],[159,-17],[193,2],[194,7],[156,0],[25,0]],LIGHT)
	_face(canvas,[[25,10],[156,11],[193,5],[192,10],[157,16],[25,14]],Color("ffdc83") if gold else PAGE)
	canvas.draw_line(point(36,-10,3),point(151,-14,3),Color("f7fbff"),1.6,true)
	var k := 56 + glint*84
	_face(canvas,[[k-14,10],[k-4,10],[k+8,-14],[k-2,-14]],Color("fffdf8ad"))
	_face(canvas,[[k,10],[k+3,10],[k+15,-14],[k+12,-14]],Color("fffdf8aa"))
	for i in OUTLINE.size():
		var v: Array = OUTLINE[i]
		var prev: Array = OUTLINE[i-1]
		canvas.draw_line(point(prev[0],prev[1],3),point(v[0],v[1],3),INK,2.7,true)
	if gold:
		var glint_at := point(172,11,3)
		_star(canvas,glint_at,13,INK)
		_star(canvas,glint_at,10,Color("ffe292"))
		_star(canvas,glint_at+Vector2(12*facing,-7),4,INK)

	# A flared brass crossguard with a dark rim keeps the heel separate from the hand.
	var ends := [point(24,-32),point(24,32)]
	canvas.draw_line(ends[0],ends[1],INK,16,true)
	canvas.draw_line(ends[0],ends[1],BRASS,10,true)
	for pt in ends:
		canvas.draw_circle(pt,8,INK,true,-1,true)
		canvas.draw_circle(pt,5.25,BRASS,true,-1,true)
	canvas.draw_line(ends[0]+axis*1.5,guard+axis*1.5,Color("ffdf9e"),2,true)
	canvas.draw_circle(guard,9,INK,true,-1,true)
	canvas.draw_circle(guard,6,Color("ebb768"),true,-1,true)
	canvas.draw_circle(grip,15,INK,true,-1,true)
	canvas.draw_arc(grip+Vector2(0,1),10,-2.2,-1.03,10,Color("545359"),1.8,true)

func draw_face(canvas: CanvasItem):
	# Keep his eyes clear of the near edge even when the hand is foreshortened.
	var shape := body_transform()
	for side in [-1,1]:
		var centre := shape * Vector2(side*36+facing*5,-116)
		var half := size*Vector2(0.055,0.11)
		half.y *= 1.0+0.25*startled
		var points := PackedVector2Array()
		for i in 36:
			var unit := Vector2.from_angle(TAU*i/36)
			unit.y = maxf(unit.y,lerpf(-0.52-side*unit.x*0.59,-1.0,startled))
			points.append(centre+unit*half)
		canvas.draw_colored_polygon(points,PAGE)
		points.append(points[0])
		canvas.draw_polyline(points,PAGE,1.0,true)

func draw_impact(canvas: CanvasItem, at: Vector2, phase: float, perfect: bool):
	var f := clampf(phase/0.27,0,1)
	var accent := Color("ffda85") if perfect else Color("88d9cb")
	if phase < 0.15:
		_star(canvas,at,33-f*24,INK)
		_star(canvas,at,29-f*24,PAGE)
	for i in 7:
		var ray := Vector2.from_angle(TAU*i/7+0.23)
		var start := at+ray*(18+f*45)
		var end := start+ray*(1-f)*(18+i%3*6)
		canvas.draw_line(start,end,Color(INK,1-f),5,true)
		canvas.draw_line(start,end,Color(accent,1-f),2.5,true)
