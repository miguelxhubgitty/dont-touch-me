extends RefCounted
## Short autonomous room activities (reading and zoomies). SpatialMovement owns travel and calls in here
## only while the blob is free; the blob keeps reactions, rest and consent. See plans/room-activities.md.

enum Kind { NONE, READ, ZOOM }
enum Phase { NONE, APPROACH, REACH, READ, RETURN, WIND_UP, DASH, LAND, PANT }

const RoomNavigation := preload("res://scripts/customization/room_navigation.gd")
const FIRST_PAUSE := 18.0
const PAUSE := Vector2(27.0, 45.0)
const RETRY := 9.0
## Existing scheduling wins: no activity starts when an offer or welcome is due within this long
## (about the longest activity), so neither is pushed back by one.
const SCHEDULE_LEAD := 13.5
const READ_REACH := 405.0
const REACH_TIME := 0.63
const READ_TIME := 5.4
const PAGE_TURNS := [1.8, 3.6]
const PAGE_TURN_TIME := 0.45
const LINE_TIME := 0.9
const WIND_UP_TIME := 0.54
const ZOOM_SPEED := 486.0
const ZOOM_MIN := 270.0
const ZOOM_BOUNCE := 12.0
const LEG_SLACK := 0.27
## The dash pose (stretch and lean) reaches about 27 px past the widest walking pose, so its lookouts
## stay this far inside the walking band and the anti-clipping push never has to correct it.
const ZOOM_MARGIN := 36.0
const LAND_TIME := 0.36
const PANT_TIME := 1.8
const COVER := Color("3f6e73")
const COVER_DARK := Color("2c5257")
const PAGE := Color("fffdf8")
const PAGE_SHADE := Color("e8e1d3")
const LINES := Color("aaa395")
const STREAK := Color(0.32, 0.30, 0.27, 0.45)

## Held book and speed lines, drawn in the blob's own (unscaled) space just above its body.
class Prop extends Node2D:
	var activities

	func _draw() -> void:
		activities.draw_prop(self)

var kind := Kind.NONE
var phase := Phase.NONE
var last_kind := Kind.NONE
var elapsed := 0.0
var clock := 0.0
var next_at := FIRST_PAUSE
var rng := RandomNumberGenerator.new()
var completed := Kind.NONE
## Reading: the furniture piece, its stand point and which side of the blob it is on.
var piece_id := ""
var stand := Vector2.ZERO
var side := 1.0
## Zoomies: remaining lookout points after the current leg, and the current leg's time budget.
var legs := PackedVector2Array()
## Ground distance actually covered during the dash; zoomies only count as seen when it is long enough.
var dash_travel := 0.0
var dash_from := Vector2.ZERO
var leg_time := 0.0
var leg_budget := 0.0
var leg_goal := Vector2.ZERO
var leg_left := INF
var prop := Prop.new()
var actor: Node2D

func setup(blob: Node2D) -> void:
	actor = blob
	rng.randomize()
	prop.activities = self
	prop.name = "ActivityProp"
	prop.z_index = 2
	actor.add_child(prop)

func active() -> bool:
	return kind != Kind.NONE

func holds_idle() -> bool:
	return active()

## Routes to furniture may use the whole floor; zoomies keep the blob's own walking band.
func whole_floor() -> bool:
	return kind == Kind.READ

func pause(seconds := -1.0) -> void:
	next_at = clock + (rng.randf_range(PAUSE.x, PAUSE.y) if seconds < 0.0 else seconds)

func restart_window() -> void:
	pause(FIRST_PAUSE)

func _reduce_motion() -> bool:
	var hud := actor.get_node_or_null("SoundHUD")
	return hud != null and bool(hud.get("reduce_motion"))

## Whether a free, awake blob may begin something now (called from wander REST).
func ready_to_start(movement) -> bool:
	if active() or clock < next_at or actor.companion == null:
		return false
	var rest = actor.companion.rest
	return movement.wander == movement.Wander.REST and actor.active_idle == actor.SpecialIdle.NONE \
		and not rest.drowsy() and not rest.near_sleep() and rest.wake_remaining <= 0.0 \
		and actor.annoyance <= 0.0 and not actor.asleep and movement.activity.phase == movement.activity.Phase.NONE \
		and not _scheduled_soon()

func _scheduled_soon() -> bool:
	var partner = actor.companion
	var soon: float = partner.room_time + SCHEDULE_LEAD
	if partner.phase == partner.Phase.ROOM and partner.knows_hum() and soon >= partner.next_offer:
		return true
	var relation = actor.relationship
	return relation != null and not relation.welcomed and relation.comfortable() and soon >= relation.welcome_at

func try_start(movement) -> bool:
	if not ready_to_start(movement):
		return false
	var ground: Vector2 = movement.ground_point(actor)
	var options: Array[Kind] = []
	var reading := reading_target(movement, ground) if last_kind != Kind.READ else {}
	if not reading.is_empty():
		options.append_array([Kind.READ, Kind.READ])
	var loop := PackedVector2Array() if last_kind == Kind.ZOOM or _reduce_motion() else zoom_loop(movement, ground)
	if not loop.is_empty():
		options.append(Kind.ZOOM)
	if options.is_empty():
		pause(RETRY)
		return false
	var choice: Kind = options[rng.randi_range(0, options.size() - 1)]
	if choice == Kind.READ:
		start_reading(movement, reading)
	else:
		start_zoomies(movement, loop)
	return true

func reading_target(movement, ground: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var least := READ_REACH
	for spot: Dictionary in movement.furniture.reading_spots():
		var path: PackedVector2Array = movement.navigation.route(ground, spot.point)
		if path.is_empty() and not ground.is_equal_approx(spot.point):
			continue
		var travel := RoomNavigation.length(ground, path)
		if travel <= least:
			least = travel
			best = spot.duplicate()
			best.path = path
	return best

## Two or three lookout points the blob can dash through in the visible band, at least ZOOM_MIN long.
func zoom_loop(movement, ground: Vector2) -> PackedVector2Array:
	var viewport: Vector2 = actor.last_size
	var area: Rect2 = movement.bounds(viewport)
	var points := PackedVector2Array()
	for fraction: Vector2 in movement.LOOKOUTS:
		var point: Vector2 = movement.keep_visible(area.position + fraction * area.size, viewport)
		var reach: float = maxf(0.0, movement.visible_limit(point.y, viewport) - ZOOM_MARGIN)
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
			var held: Vector2 = order[index]
			order[index] = order[swap]
			order[swap] = held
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
		if loop.size() == count and length >= ZOOM_MIN:
			return loop
	return PackedVector2Array()

func start_reading(movement, target: Dictionary) -> void:
	kind = Kind.READ
	piece_id = target.id
	stand = target.point
	side = target.side
	movement.use_route(target.path)
	_enter(Phase.APPROACH if not target.path.is_empty() else Phase.REACH)

func start_zoomies(movement, loop: PackedVector2Array) -> void:
	kind = Kind.ZOOM
	legs = loop
	movement.route_path.clear()
	_enter(Phase.WIND_UP)

func _enter(next: Phase) -> void:
	phase = next
	elapsed = 0.0

## Ends without a record; the book is back on its furniture. Safe to call when idle.
func interrupt() -> void:
	if not active():
		return
	_finish(false)

func _finish(done: bool) -> void:
	completed = kind if done else Kind.NONE
	last_kind = kind
	kind = Kind.NONE
	phase = Phase.NONE
	elapsed = 0.0
	legs.clear()
	piece_id = ""
	pause()
	prop.queue_redraw()
	if done and actor.discovery != null:
		actor.discovery.activity_finished("reading" if last_kind == Kind.READ else "zoomies")

func may_continue(movement) -> bool:
	if actor.relationship != null and actor.relationship.holds_idle():
		return false
	if actor.companion == null or actor.companion.holds_idle() or not actor.companion.room_visible():
		return false
	if actor.discovery != null and actor.discovery.reserves_humming():
		return false
	if kind == Kind.READ:
		var spot: Dictionary = movement.furniture.reading_spot(piece_id, stand)
		return not spot.is_empty()
	return true

## One frame of travel or pose time. Returns where the blob's ground point should go this frame.
func step(movement, ground: Vector2, delta: float) -> Vector2:
	elapsed += delta
	match phase:
		Phase.APPROACH:
			if movement.route_revision != movement.navigation.revision:
				var revised := reading_target(movement, ground)
				if revised.get("id", "") != piece_id or not revised.point.is_equal_approx(stand):
					interrupt()
					return ground
				movement.use_route(revised.path)
			var next: Vector2 = movement.advance_route(ground, movement.WANDER_SPEED * delta)
			if movement.route_path.is_empty():
				_enter(Phase.REACH)
			return next
		Phase.REACH:
			if elapsed >= REACH_TIME:
				_enter(Phase.READ)
		Phase.READ:
			if elapsed >= READ_TIME:
				_enter(Phase.RETURN)
		Phase.RETURN:
			if elapsed >= REACH_TIME:
				_finish(true)
		Phase.WIND_UP:
			if elapsed >= WIND_UP_TIME:
				_enter(Phase.DASH)
				dash_travel = 0.0
				dash_from = ground
				_next_leg(movement, ground)
		Phase.DASH:
			dash_travel += ground.distance_to(dash_from)
			dash_from = ground
			leg_time += delta
			# A leg the band or the view keeps from arriving (no progress, or over its time) ends there.
			var left := ground.distance_to(leg_goal)
			var stalled := left > leg_left - ZOOM_SPEED * delta * 0.5
			leg_left = left
			if (movement.route_path.is_empty() or stalled or leg_time > leg_budget) and not _next_leg(movement, ground):
				movement.route_path.clear()
				if dash_travel < ZOOM_MIN:
					# Kept from really running (the view or the band held it back): no landing, no record.
					_finish(false)
					return ground
				_enter(Phase.LAND)
				return ground
			var next: Vector2 = movement.advance_route(ground, ZOOM_SPEED * delta)
			return next
		Phase.LAND:
			if elapsed >= LAND_TIME:
				_enter(Phase.PANT)
		Phase.PANT:
			if elapsed >= PANT_TIME:
				_finish(true)
	prop.queue_redraw()
	return ground

func _next_leg(movement, ground: Vector2) -> bool:
	while not legs.is_empty():
		var goal := legs[0]
		legs.remove_at(0)
		var path: PackedVector2Array = movement.navigation.route(ground, goal)
		if not path.is_empty():
			movement.use_route(path)
			leg_time = 0.0
			leg_budget = RoomNavigation.length(ground, path) / ZOOM_SPEED + LEG_SLACK
			leg_goal = path[-1]
			leg_left = INF
			return true
	return false

func dashing() -> bool:
	return phase == Phase.DASH

## 0 at rest on the furniture, 1 held open in front of the blob.
func book_held() -> float:
	match phase:
		Phase.REACH:
			return smoothstep(0.27, 0.54, elapsed)
		Phase.READ:
			return 1.0
		Phase.RETURN:
			return 1.0 - smoothstep(0.09, 0.36, elapsed)
	return 0.0

## How open the held book is (it opens after the lift and closes before going back).
func book_open() -> float:
	match phase:
		Phase.REACH:
			return smoothstep(0.45, REACH_TIME, elapsed)
		Phase.READ:
			return 1.0
		Phase.RETURN:
			return 1.0 - smoothstep(0.0, 0.18, elapsed)
	return 0.0

## Progress (0..1) of a page turn, or -1 between turns.
func page_turn() -> float:
	if phase != Phase.READ:
		return -1.0
	for at: float in PAGE_TURNS:
		if elapsed >= at and elapsed < at + PAGE_TURN_TIME:
			return (elapsed - at) / PAGE_TURN_TIME
	return -1.0

## The expressive pose layer; runs after the base pose in both renderers (like Relationship's).
func apply_pose() -> void:
	if not active():
		return
	match phase:
		Phase.REACH, Phase.RETURN:
			var reach := sin(PI * clampf(elapsed / REACH_TIME, 0.0, 1.0))
			_shape(Vector2(0.036, -0.045) * reach)
			actor.body_angle += side * 0.144 * reach
			actor.gaze = actor.gaze.lerp(Vector2(side * 18.0, 9.0), reach)
			if phase == Phase.RETURN:
				actor.gaze = actor.gaze.lerp(Vector2(0.0, 10.0), 1.0 - reach)
		Phase.READ:
			var turn := page_turn()
			var line := fposmod(elapsed, LINE_TIME) / LINE_TIME
			var scan := lerpf(-9.0, 9.0, smoothstep(0.0, 0.85, line))
			if turn >= 0.0:
				scan = lerpf(9.0, -9.0, smoothstep(0.0, 1.0, turn))
				actor.body_position.y += 3.0 * sin(PI * turn)
			actor.gaze = Vector2(scan, 10.0)
			actor.eye_open = minf(actor.eye_open, 0.78)
			actor.body_angle += 0.027 * sin(elapsed * 1.2)
			_shape(Vector2(0.018, -0.018))
		Phase.WIND_UP:
			var crouch := smoothstep(0.0, 0.27, elapsed)
			var toward := _first_leg_direction()
			_shape(Vector2(0.117, -0.144) * crouch)
			actor.body_angle += 0.063 * sin(elapsed * TAU * 4.5) * crouch
			actor.eye_open = maxf(actor.eye_open, 1.22)
			actor.gaze = toward * Vector2(14.0, 5.0)
		Phase.DASH:
			var walk_dir: Vector2 = actor.spatial.walk_direction
			actor.body_scale *= Vector2(1.108, 0.9)
			actor.body_angle = walk_dir.x * 0.144
			actor.eye_open = maxf(actor.eye_open, 1.18)
			actor.gaze = walk_dir * Vector2(16.0, 6.0)
			actor.body_position.y -= ZOOM_BOUNCE * sin(PI * actor.spatial.walk_fraction)
		Phase.LAND:
			_shape(Vector2(0.162, -0.18) * sin(PI * clampf(elapsed / LAND_TIME, 0.0, 1.0)))
			actor.eye_open = maxf(actor.eye_open, 1.1)
		Phase.PANT:
			var settle := 1.0 - smoothstep(PANT_TIME - 0.45, PANT_TIME, elapsed)
			var breath := sin(elapsed * TAU * 3.15)
			_shape(Vector2(0.027, -0.036) * breath * settle)
			actor.contact_squint = maxf(actor.contact_squint, 0.45 * settle)
			actor.gaze = actor.gaze.lerp(Vector2(0.0, -6.0), settle)

func _shape(offset: Vector2) -> void:
	actor.idle_scale_offset += offset
	actor.body_scale += offset * actor.idle_scale_factor

func _first_leg_direction() -> Vector2:
	if legs.is_empty():
		return Vector2.RIGHT
	var ground: Vector2 = actor.spatial.ground_point(actor)
	var direction := legs[0] - ground
	return Vector2.RIGHT if direction.is_zero_approx() else direction.normalized()

func draw_prop(canvas: CanvasItem) -> void:
	if kind == Kind.READ:
		var held := book_held()
		if held > 0.0:
			var center: Vector2 = actor.body_position + Vector2(side * 9.0 * (1.0 - held), -45.0 + 18.0 * (1.0 - held))
			draw_book(canvas, center, book_open(), page_turn(), held)
	elif kind == Kind.ZOOM and phase == Phase.DASH and actor.spatial.walking:
		var back: Vector2 = -actor.spatial.walk_direction
		var side := -1.0 if back.x < 0.0 else 1.0
		var origin: Vector2 = actor.body_position + Vector2(side * 144.0, -90.0)
		for index in range(3):
			var offset := Vector2(side * 9.0 * absf(index - 1), 36.0 * (index - 1))
			var length := 72.0 - 18.0 * absf(index - 1)
			canvas.draw_line(origin + offset, origin + offset + Vector2(side * length, back.y * 9.0), STREAK, 6.0, true)

## A small book in front of the body: closed (open = 0) or spread across two pages (open = 1).
static func draw_book(canvas: CanvasItem, center: Vector2, open: float, turn: float, alpha: float) -> void:
	var tint := Color(1, 1, 1, alpha)
	var half := Vector2(lerpf(24.0, 45.0, open), 31.5)
	var cover := Rect2(center - half - Vector2(3, 3), (half + Vector2(3, 3)) * 2.0)
	canvas.draw_rect(cover, COVER * tint)
	if open < 0.5:
		canvas.draw_rect(Rect2(cover.position, Vector2(7.0, cover.size.y)), COVER_DARK * tint)
		canvas.draw_rect(Rect2(cover.position + Vector2(14, 18), Vector2(cover.size.x - 24, 4.5)), PAGE_SHADE * tint)
		return
	var pages := Rect2(center - half, half * 2.0)
	canvas.draw_rect(pages, PAGE * tint)
	canvas.draw_line(Vector2(center.x, pages.position.y), Vector2(center.x, pages.end.y), PAGE_SHADE * tint, 3.0)
	for row in range(5):
		var y := pages.position.y + 13.5 + row * 9.0
		for page_side: float in [-1.0, 1.0]:
			var start := center.x + page_side * 7.0
			var stop := center.x + page_side * (half.x - 7.0 - (13.5 if row == 4 else 0.0))
			canvas.draw_line(Vector2(start, y), Vector2(stop, y), LINES * tint, 2.0)
	if turn >= 0.0:
		# The right page lifts and folds over the spine to the left.
		var width := half.x * cos(PI * turn)
		var lift := 9.0 * sin(PI * turn)
		var flap := PackedVector2Array([Vector2(center.x, pages.position.y), Vector2(center.x + width, pages.position.y - lift),
			Vector2(center.x + width, pages.end.y - lift), Vector2(center.x, pages.end.y)])
		canvas.draw_colored_polygon(flap, (PAGE if width >= 0.0 else PAGE_SHADE) * tint)
		canvas.draw_polyline(flap + PackedVector2Array([flap[0]]), PAGE_SHADE * tint, 1.5)

## The book lying closed on its furniture, in the piece's art space (seen from the front and above).
static func draw_rest_book(canvas: CanvasItem, center: Vector2, alpha: float) -> void:
	if alpha <= 0.0:
		return
	var tint := Color(1, 1, 1, alpha)
	canvas.draw_rect(Rect2(center + Vector2(-27, -9), Vector2(54, 13.5)), COVER * tint)
	canvas.draw_rect(Rect2(center + Vector2(-24, -4.5), Vector2(48, 4.5)), PAGE * tint)
	canvas.draw_rect(Rect2(center + Vector2(-27, -9), Vector2(54, 4.5)), COVER_DARK * tint)
