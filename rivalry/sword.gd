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
const WIND := 0.81
const HOLD := 0.09
const BOUNCE := 0.18
const OUTLINE = [[25,-14],[142,-18],[159,-17],[193,2],[194,7],[192,10],[157,16],[25,14]]
# Seconds from first lift, root x, width, height, lean, rise, grip x and lift, swing, pitch, roll.
const SWING = [
	[-1.05, 225.0, 149.0, 122.0, 2.0, 0.0, 14.0, 48.0, -0.05, -1.54, 1.4],
	[-0.77, 225.0, 154.0, 117.0, -11.0, 0.0, 14.0, 48.0, -0.05, -1.54, 1.4],
	[-0.57, 222.0, 160.0, 105.0, -18.0, 0.0, 14.0, 48.0, -0.05, -1.54, 1.4],
	[-0.39, 202.0, 134.0, 127.0, 4.0, 6.0, 22.0, 52.0, -0.11, -1.51, 1.4],
	[-0.25, 174.0, 159.0, 103.0, 15.0, 0.0, 49.0, 53.0, -0.06, -1.3, 1.2],
	[-0.11, 163.0, 143.0, 117.0, 3.0, 0.0, 67.0, 48.0, 0.02, -0.72, 0.62],
	[0.0, 158.0, 144.0, 111.0, -10.0, 0.0, 68.0, 32.0, 0.129, -0.28, 0.31],
	[0.07, 158.0, 155.0, 94.0, -20.0, 0.0, 65.0, 33.0, 0.114, -0.25, 0.24],
	[0.23, 155.0, 124.0, 128.0, -22.0, 0.0, 58.0, 68.0, -0.61, -0.15, 0.42],
	[0.28, 155.0, 127.0, 120.0, -16.0, 0.0, 56.0, 62.0, -0.73, -0.13, 0.45],
	[0.41, 156.0, 161.0, 89.0, 11.0, 0.0, 66.0, 32.0, 0.127, -0.26, 0.24],
	[0.465, 156.0, 159.0, 91.0, 8.0, 0.0, 68.0, 34.0, 0.094, -0.26, 0.3],
	[0.61, 152.0, 126.0, 126.0, -18.0, 0.0, 55.0, 65.0, -0.95, -0.39, 0.78],
	[0.72, 145.0, 132.0, 112.0, -31.0, 0.0, 42.0, 64.0, -1.63, -0.74, 1.18],
	[0.81, 143.0, 152.0, 92.0, -30.0, 0.0, 42.0, 49.0, -1.86, -0.685, 1.24],
	[0.862, 143.0, 143.0, 106.0, -17.0, 0.0, 61.0, 65.0, -1.74, -0.72, 1.17],
	[0.917, 147.0, 125.0, 130.0, 9.0, 0.0, 74.0, 75.0, -1.48, -0.16, 0.81],
	[0.962, 150.0, 123.0, 126.0, 21.0, 0.0, 77.0, 68.0, -1.14, 0.37, 0.42],
	[0.99, 151.0, 128.0, 121.0, 23.0, 0.0, 77.0, 62.0, -0.964, 0.59, 0.22],
	[1.26, 152.0, 131.0, 118.0, 24.0, 0.0, 78.0, 60.0, -0.841, 0.745, 0.14],
	[1.62, 154.0, 135.0, 113.0, 23.0, 0.0, 79.0, 56.0, -0.667, 0.96, -0.03],
	[1.89, 155.0, 139.0, 109.0, 24.0, 0.0, 79.0, 52.0, -0.529, 1.085, -0.17],
]
# First row is replaced by the actual intercepted pose, at any time in the window.
const RECOIL = [
	[0.0],
	[0.04, 151.0, 145.0, 99.0, 10.0, 0.0, 73.0, 57.0, -0.91, 0.75, 0.13],
	[0.11, 137.0, 120.0, 126.0, -22.0, 10.0, 61.0, 61.0, -1.47, 0.04, 0.65],
	[0.18, 126.0, 123.0, 128.0, -30.0, 13.0, 54.0, 66.0, -1.85, -0.79, 1.19],
	[0.285, 124.0, 164.0, 83.0, -12.0, 0.0, 58.0, 39.0, -1.98, -1.03, 1.21],
	[0.43, 123.0, 126.0, 121.0, 3.0, 0.0, 65.0, 50.0, -1.42, -1.19, 1.23],
	[0.605, 124.0, 138.0, 107.0, -2.0, 0.0, 66.0, 39.0, -0.45, -0.9, 0.52],
	[0.755, 124.0, 142.0, 102.0, 2.0, 0.0, 67.0, 31.0, 0.148, -0.58, 0.3],
	[0.855, 124.0, 136.0, 110.0, 1.0, 0.0, 65.0, 38.0, -0.065, -0.55, 0.33],
	[0.99, 124.0, 138.0, 107.0, 0.0, 0.0, 65.0, 32.0, 0.142, -0.52, 0.33],
	[1.35, 125.0, 139.0, 109.0, 1.0, 0.0, 65.0, 32.0, 0.142, -0.52, 0.33],
]
const MISS = [
	[0.0],
	[0.09,158.0,141.0,101.0,23.0,0.0,78.0,47.0,-0.21,1.16,-0.26],
	[0.18,161.0,149.0,91.0,11.0,0.0,69.0,35.0,0.23,1.28,-0.54],
	[0.32,160.0,124.0,101.0,0.0,0.0,34.0,37.0,0.35,1.51,-1.34],
]

var flat := "--flat" in OS.get_cmdline_user_args()
var active := false
var behind := false
var facing := 1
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

func begin(room):
	facing = room.side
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
			stow_started = room.clock
		var elapsed: float = room.clock-stow_started
		stowing = (was_active or stowing) and elapsed < BOUNCE
		if stowing:
			var u := smoothstep(0,BOUNCE,elapsed)
			foot = room.pos + Vector2(0,44)
			grip = foot + stow_grip.lerp(Vector2(facing*21,-42),u)
			angles.y = lerpf(stow_angle,-1.54,u)
			reach = 1.0-u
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
	reach = 1.0
	if mode in ["clash", "counter"]:
		current = _sample(RECOIL, release, caught)
		if release > 0.0:
			gold = false
			if not room.perfect:
				# A regular deflection checks the swing. Gold sends him further back.
				current[1] = lerpf(current[1],caught[1],0.36)
				current[5] *= 0.54
	elif mode in ["boast", "result"]:
		current = _sample(MISS, phase, caught)
		reach = 1.0 - smoothstep(0.15,0.32,phase)
		gold = false
	else:
		current = _sample(SWING, t)
		glint = smoothstep(WIND+0.09, WIND+room.IMPACT, t)
		gold = mode == "attack" and phase >= room.GOLD_START * room.pace()
		reach = smoothstep(-0.45,-0.18,t)
	# Alternate shoulders without mirroring the HUD or the player's gesture.
	var x: float = current[1] if facing > 0 else 450.0-current[1]
	if mode in ["windup", "glare"]:
		var fraction := smoothstep(0, 0.27, t) if mode == "windup" else smoothstep(-0.63, -0.09, t)
		x = lerpf(start_x, x, fraction)
		# If he drew from the middle after a reply, keep the tip inside the room.
		if mode == "windup":
			current[9] -= maxf(0, (x - 158 if facing > 0 else 292 - x)) * 0.006
	room.pos.x = x
	var motion := 0.26 if room.reduced else 1.0
	foot = Vector2(x,room.pos.y+44-current[5]*motion)
	size = Vector2(current[2],current[3])
	if mode in ["glare","windup"]:
		var enter := smoothstep(-0.9,-0.63,t) if mode=="glare" else smoothstep(0,0.135,t)
		if mode=="windup" and drawing_again:
			reach *= enter
		size = entry_size.lerp(size,enter)
	lean = current[4] * facing * motion
	grip = foot + Vector2(facing*current[6],-current[7])
	angles = Vector3(current[8],current[9],current[10])
	startled = smoothstep(0,0.09,release) * (1.0-smoothstep(0.90,1.35,release))
	behind = (mode == "glare" and t < -0.14) or (t > 0.54 and t < WIND+0.072) or (release > 0.11 and release < 0.62)
	# Exclude the guard, cap and hidden heel. This is the longitudinal seam of the actual face.
	edge = PackedVector2Array([point(36,0,3),point(185,4,3)])
	last_tip = point(193,3,3)
	if mode in ["boast", "result"] and phase <= 0.16:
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
	var at := edge[0].lerp(edge[1],along)
	if Geometry2D.get_closest_point_to_segment(at,a,b).distance_to(at) > 9.0:
		return null
	return at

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
	var shoulder := body_transform()*Vector2(facing*69,-65)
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
