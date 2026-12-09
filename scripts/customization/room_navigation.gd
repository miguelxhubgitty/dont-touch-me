extends RefCounted
## X/Z routing for autonomous movement. Rendering and physical reactions stay separate.

const CELL_SIZE := 18.0
const CLEARANCE := 9.0
const CONTACT_GAP := 0.05

var grid := AStarGrid2D.new()
var area := Rect2()
var footprints: Array[Rect2] = []
var revision := 0
var _placement := ""

func refresh(bounds: Rect2, occupied: Array[Rect2], placement: String) -> void:
	if revision > 0 and area == bounds and footprints == occupied and _placement == placement:
		return
	area = bounds
	footprints = occupied
	_placement = placement
	revision += 1
	var count := Vector2i(ceil(area.size.x / CELL_SIZE), ceil(area.size.y / CELL_SIZE))
	grid.region = Rect2i(Vector2i.ZERO, count + Vector2i.ONE)
	grid.offset = area.position
	grid.cell_size = area.size / Vector2(count.max(Vector2i.ONE))
	# A collapsed room axis still has one node.
	grid.cell_size = grid.cell_size.max(Vector2.ONE)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for z in range(grid.region.size.y):
		for x in range(grid.region.size.x):
			var cell := Vector2i(x, z)
			var point := grid.get_point_position(cell)
			grid.set_point_solid(cell, not segment_clear(point, point))

func segment_clear(start: Vector2, finish: Vector2) -> bool:
	for footprint in footprints:
		if _entry_fraction(start, finish, footprint.grow(CLEARANCE)) != INF:
			return false
	return true

static func _entry_fraction(start: Vector2, finish: Vector2, rect: Rect2) -> float:
	var entry := 0.0
	var exit := 1.0
	var motion := finish - start
	for axis in range(2):
		if is_zero_approx(motion[axis]):
			if start[axis] < rect.position[axis] or start[axis] > rect.end[axis]:
				return INF
		else:
			var first: float = (rect.position[axis] - start[axis]) / motion[axis]
			var last: float = (rect.end[axis] - start[axis]) / motion[axis]
			entry = maxf(entry, minf(first, last))
			exit = minf(exit, maxf(first, last))
			if entry > exit:
				return INF
	return entry

func _sweep(start: Vector2, finish: Vector2) -> Vector2:
	var motion := finish - start
	var length := motion.length()
	if is_zero_approx(length):
		return start
	var first_hit := INF
	for footprint in footprints:
		var solid := footprint.grow(CLEARANCE)
		# A placement change or legacy reaction may leave the actor inside a footprint.
		# In that case walking may retreat through the nearest edge.
		if _entry_fraction(start, start, solid) == 0.0 and _moves_out(start, motion, solid):
			continue
		first_hit = minf(first_hit, _entry_fraction(start, finish, solid))
	return finish if first_hit == INF else start.lerp(finish, maxf(0.0, first_hit - CONTACT_GAP / length))

static func _moves_out(point: Vector2, motion: Vector2, rect: Rect2) -> bool:
	var left := point.x - rect.position.x
	var right := rect.end.x - point.x
	var back := point.y - rect.position.y
	var front := rect.end.y - point.y
	var nearest := minf(minf(left, right), minf(back, front))
	return (left == nearest and motion.x < 0.0 or right == nearest and motion.x > 0.0
		or back == nearest and motion.y < 0.0 or front == nearest and motion.y > 0.0)

func walk_step(start: Vector2, finish: Vector2) -> Vector2:
	var next := _sweep(start, finish)
	if not next.is_equal_approx(start) or is_equal_approx(start.x, finish.x) or is_equal_approx(start.y, finish.y):
		return next
	var across := _sweep(start, Vector2(finish.x, start.y))
	var depth := _sweep(start, Vector2(start.x, finish.y))
	return across if start.distance_squared_to(across) >= start.distance_squared_to(depth) else depth

# The nearest free point is the original point, an obstacle edge projection,
# or an intersection of obstacle and/or room edges.
static func nearest_free(origin: Vector2, limits: Rect2, occupied: Array[Rect2]) -> Vector2:
	var clamped := origin.clamp(limits.position, limits.end)
	var solids: Array[Rect2] = []
	for footprint in occupied:
		solids.append(footprint.grow(CLEARANCE + CONTACT_GAP))
	var xs := [clamped.x, limits.position.x, limits.end.x]
	var zs := [clamped.y, limits.position.y, limits.end.y]
	for solid in solids:
		xs.append_array([solid.position.x, solid.end.x])
		zs.append_array([solid.position.y, solid.end.y])
	var best := Vector2.INF
	var best_distance := INF
	for x: float in xs:
		for z: float in zs:
			var point := Vector2(x, z)
			var distance := origin.distance_squared_to(point)
			if distance >= best_distance or point != point.clamp(limits.position, limits.end):
				continue
			if solids.any(func(solid): return (solid as Rect2).grow(-CONTACT_GAP * 0.5).has_point(point)):
				continue
			best = point
			best_distance = distance
			if is_zero_approx(distance):
				return best
	return best

func _nearest_node(point: Vector2) -> Vector2i:
	var near := Vector2i(((point - grid.offset) / grid.cell_size).round())
	var best := Vector2i(-1, -1)
	var distance := INF
	for z in range(-1, 2):
		for x in range(-1, 2):
			var id := near + Vector2i(x, z)
			if not grid.region.has_point(id) or grid.is_point_solid(id):
				continue
			var candidate := grid.get_point_position(id)
			var squared := point.distance_squared_to(candidate)
			if squared < distance and segment_clear(point, candidate):
				best = id
				distance = squared
	return best

func route(start: Vector2, goal: Vector2) -> PackedVector2Array:
	if not goal.is_equal_approx(goal.clamp(area.position, area.end)):
		return PackedVector2Array()
	if segment_clear(start, goal):
		return PackedVector2Array([goal])
	var first := _nearest_node(start)
	var last := _nearest_node(goal)
	if first.x < 0 or last.x < 0:
		return PackedVector2Array()
	var points := grid.get_point_path(first, last)
	if points.is_empty():
		return points
	points.append(goal)
	var path := PackedVector2Array()
	var cursor := 0
	while cursor < points.size():
		var next := points.size() - 1
		while next >= cursor and not segment_clear(start, points[next]):
			next -= 1
		if next < cursor:
			return PackedVector2Array()
		start = points[next]
		path.append(start)
		cursor = next + 1
	return path

static func length(start: Vector2, path: PackedVector2Array) -> float:
	var total := 0.0
	for point in path:
		total += start.distance_to(point)
		start = point
	return total
