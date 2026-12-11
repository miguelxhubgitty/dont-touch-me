extends "res://scripts/activities/activity.gd"
## Zoomies: a crouch, two or three fast legs through open floor, a landing squash and panting.

const WIND_UP_TIME := 0.54
const SPEED := 486.0
const MIN_LENGTH := 270.0
const BOUNCE := 12.0
const LEG_SLACK := 0.27
## The dash pose (stretch and lean) reaches about 27 px past the widest walking pose, so its lookouts
## stay this far inside the walking band and the anti-clipping push never has to correct it.
const MARGIN := 36.0
const LAND_TIME := 0.36
const PANT_TIME := 1.8
const STREAK := Color(0.32, 0.30, 0.27, 0.45)

## Remaining lookout points after the current leg, and the current leg's time budget.
var legs := PackedVector2Array()
var leg_time := 0.0
var leg_budget := 0.0
var leg_goal := Vector2.ZERO
var leg_left := INF
## Ground distance actually covered during the dash; zoomies only count as seen when it is long enough.
var dash_travel := 0.0
var dash_from := Vector2.ZERO

func receipt() -> String:
	return "zoomies"

func weight() -> int:
	return 1

func allowed_with_reduced_motion() -> bool:
	return false

func target(movement, ground: Vector2) -> Dictionary:
	var loop := zoom_loop(movement, ground)
	return {} if loop.is_empty() else {"loop": loop}

func first_phase() -> int:
	return ctl.Phase.WIND_UP

func begin(movement, chosen: Dictionary) -> void:
	legs = chosen.loop
	movement.route_path.clear()

func ended(_done: bool) -> void:
	legs.clear()

## Two or three lookout points the blob can dash through in the visible band, at least MIN_LENGTH long.
func zoom_loop(movement, ground: Vector2) -> PackedVector2Array:
	var rng: RandomNumberGenerator = ctl.rng
	var viewport: Vector2 = actor.last_size
	var area: Rect2 = movement.bounds(viewport)
	var points := PackedVector2Array()
	for fraction: Vector2 in movement.LOOKOUTS:
		var point: Vector2 = movement.keep_visible(area.position + fraction * area.size, viewport)
		var reach: float = maxf(0.0, movement.visible_limit(point.y, viewport) - MARGIN)
		point.x = clampf(point.x, -reach, reach)
		# At a held close view the blob's own walking stays inside it, so only points it can reach count.
		var reachable: bool = movement.view_step(actor, ground, point, viewport).is_equal_approx(point)
		if reachable and movement.navigation.segment_clear(point, point) and point.distance_to(ground) >= 81.0:
			points.append(point)
	if points.size() < 2:
		return PackedVector2Array()
	for attempt in range(9):
		var order := Array(points)
		for index in range(order.size() - 1, 0, -1):
			var swap := rng.randi_range(0, index)
			var kept: Vector2 = order[index]
			order[index] = order[swap]
			order[swap] = kept
		var count := mini(order.size(), 2 + rng.randi_range(0, 1))
		var loop := PackedVector2Array()
		var from := ground
		var length := 0.0
		for index in range(count):
			var path: PackedVector2Array = movement.navigation.route(from, order[index])
			if path.is_empty():
				break
			length += RoomNavigation.length(from, path)
			loop.append(order[index])
			from = order[index]
		if loop.size() == count and length >= MIN_LENGTH:
			return loop
	return PackedVector2Array()

func step(movement, ground: Vector2, delta: float) -> Vector2:
	var P = ctl.Phase
	match ctl.phase:
		P.WIND_UP:
			if ctl.elapsed >= WIND_UP_TIME:
				ctl.enter(P.DASH)
				dash_travel = 0.0
				dash_from = ground
				_next_leg(movement, ground)
		P.DASH:
			dash_travel += ground.distance_to(dash_from)
			dash_from = ground
			leg_time += delta
			# A leg the band or the view keeps from arriving (no progress, or over its time) ends there.
			var left := ground.distance_to(leg_goal)
			var stalled := left > leg_left - SPEED * delta * 0.5
			leg_left = left
			if (movement.route_path.is_empty() or stalled or leg_time > leg_budget) and not _next_leg(movement, ground):
				movement.route_path.clear()
				if dash_travel < MIN_LENGTH:
					# Kept from really running (the view or the band held it back): no landing, no record.
					ctl.finish(false)
					return ground
				ctl.enter(P.LAND)
				return ground
			return movement.advance_route(ground, SPEED * delta)
		P.LAND:
			if ctl.elapsed >= LAND_TIME:
				ctl.enter(P.PANT)
		P.PANT:
			if ctl.elapsed >= PANT_TIME:
				ctl.finish(true)
	return ground

func _next_leg(movement, ground: Vector2) -> bool:
	while not legs.is_empty():
		var goal := legs[0]
		legs.remove_at(0)
		var path: PackedVector2Array = movement.navigation.route(ground, goal)
		if not path.is_empty():
			movement.use_route(path)
			leg_time = 0.0
			leg_budget = RoomNavigation.length(ground, path) / SPEED + LEG_SLACK
			leg_goal = path[-1]
			leg_left = INF
			return true
	return false

func apply_pose() -> void:
	var P = ctl.Phase
	var t: float = ctl.elapsed
	match ctl.phase:
		P.WIND_UP:
			var crouch := smoothstep(0.0, 0.27, t)
			var toward := _first_leg_direction()
			ctl.shape(Vector2(0.117, -0.144) * crouch)
			actor.body_angle += 0.063 * sin(t * TAU * 4.5) * crouch
			actor.eye_open = maxf(actor.eye_open, 1.22)
			actor.gaze = toward * Vector2(14.0, 5.0)
		P.DASH:
			var walk_dir: Vector2 = actor.spatial.walk_direction
			actor.body_scale *= Vector2(1.108, 0.9)
			actor.body_angle = walk_dir.x * 0.144
			actor.eye_open = maxf(actor.eye_open, 1.18)
			actor.gaze = walk_dir * Vector2(16.0, 6.0)
			actor.body_position.y -= BOUNCE * sin(PI * actor.spatial.walk_fraction)
		P.LAND:
			ctl.shape(Vector2(0.162, -0.18) * sin(PI * clampf(t / LAND_TIME, 0.0, 1.0)))
			actor.eye_open = maxf(actor.eye_open, 1.1)
		P.PANT:
			var settle := 1.0 - smoothstep(PANT_TIME - 0.45, PANT_TIME, t)
			var breath := sin(t * TAU * 3.15)
			ctl.shape(Vector2(0.027, -0.036) * breath * settle)
			actor.contact_squint = maxf(actor.contact_squint, 0.45 * settle)
			actor.gaze = actor.gaze.lerp(Vector2(0.0, -6.0), settle)

func _first_leg_direction() -> Vector2:
	if legs.is_empty():
		return Vector2.RIGHT
	var ground: Vector2 = actor.spatial.ground_point(actor)
	var direction := legs[0] - ground
	return Vector2.RIGHT if direction.is_zero_approx() else direction.normalized()

func draw(canvas: CanvasItem) -> void:
	if ctl.phase != ctl.Phase.DASH or not actor.spatial.walking:
		return
	var back: Vector2 = -actor.spatial.walk_direction
	var side := -1.0 if back.x < 0.0 else 1.0
	var origin: Vector2 = actor.body_position + Vector2(side * 144.0, -90.0)
	for index in range(3):
		var offset := Vector2(side * 9.0 * absf(index - 1), 36.0 * (index - 1))
		var length := 72.0 - 18.0 * absf(index - 1)
		canvas.draw_line(origin + offset, origin + offset + Vector2(side * length, back.y * 9.0), STREAK, 6.0, true)
