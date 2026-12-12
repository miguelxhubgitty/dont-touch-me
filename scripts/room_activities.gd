extends RefCounted
## Short autonomous room activities. SpatialMovement owns travel and calls in here only while the blob
## is free; the blob keeps reactions, rest and consent. This controller owns scheduling, the furniture
## approach and interruption; each routine (scripts/activities/) owns its phases, pose and props.
## See plans/room-activities.md and plans/room-activities-batch2.md.

enum Kind { NONE, READ, ZOOM, TEA, EAT, KNIT }
enum Phase { NONE, APPROACH, REACH, READ, RETURN, WIND_UP, DASH, LAND, PANT,
	BLOW, SIP, SIGH, SIT, BITE, CHEW, SAVOR, KNIT }

const RoomNavigation := preload("res://scripts/customization/room_navigation.gd")
const Read := preload("res://scripts/activities/read.gd")
const Zoom := preload("res://scripts/activities/zoom.gd")
const Tea := preload("res://scripts/activities/tea.gd")
const Snack := preload("res://scripts/activities/snack.gd")
const Knit := preload("res://scripts/activities/knit.gd")
const FIRST_PAUSE := 18.0
const PAUSE := Vector2(27.0, 45.0)
const RETRY := 9.0
## Existing scheduling wins: no activity starts when an offer or welcome is due within this long
## (about the longest activity), so neither is pushed back by one.
const SCHEDULE_LEAD := 13.5
## Furniture routines start only from this close (room units of travel).
const READ_REACH := 405.0
const ZOOM_SPEED := Zoom.SPEED
const ZOOM_MIN := Zoom.MIN_LENGTH
## Draw order matters for seeded runs: routines are offered in this order.
const ORDER := [Kind.READ, Kind.ZOOM, Kind.TEA, Kind.EAT, Kind.KNIT]

## Held props, speed lines and falling crumbs, drawn in the blob's own (unscaled) space just above its body.
class Prop extends Node2D:
	var activities

	func _draw() -> void:
		activities.draw_prop(self)

var kind := Kind.NONE
var phase := Phase.NONE
var last_kind := Kind.NONE
var interrupted := false
var retry_after_wake := false
var elapsed := 0.0
var clock := 0.0
## Always runs (unlike clock), for effects that outlast an activity: crumbs fading, steam recovering.
var effects_time := 0.0
var next_at := FIRST_PAUSE
var rng := RandomNumberGenerator.new()
var completed := Kind.NONE
## Tests and previews only: when not empty, only these kinds may start.
var allowed: Array = []
## Furniture routines: the piece, its stand point and which side of the blob the prop is on.
var piece_id := ""
var stand := Vector2.ZERO
var side := 1.0
var routines := {}
var prop := Prop.new()
var actor: Node2D

func setup(blob: Node2D) -> void:
	actor = blob
	rng.randomize()
	prop.activities = self
	prop.name = "ActivityProp"
	prop.z_index = 2
	actor.add_child(prop)
	for pair in [[Kind.READ, Read], [Kind.ZOOM, Zoom], [Kind.TEA, Tea], [Kind.EAT, Snack], [Kind.KNIT, Knit]]:
		var routine = pair[1].new()
		routine.ctl = self
		routines[pair[0]] = routine

func routine():
	return routines.get(kind)

func active() -> bool:
	return kind != Kind.NONE

func holds_idle() -> bool:
	return active()

## Routes to furniture may use the whole floor; zoomies keep the blob's own walking band.
func whole_floor() -> bool:
	return active() and not routine().rest_name().is_empty()

func pause(seconds := -1.0) -> void:
	next_at = clock + (rng.randf_range(PAUSE.x, PAUSE.y) if seconds < 0.0 else seconds)

func restart_window() -> void:
	retry_after_wake = interrupted
	pause(FIRST_PAUSE)

func reduce_motion() -> bool:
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
	if actor.discovery.settings.get_parent().observing and actor.discovery.blocks_activity_offer():
		return false
	var soon: float = partner.room_time + SCHEDULE_LEAD
	if partner.phase == partner.Phase.ROOM and partner.knows_hum() and soon >= partner.next_offer:
		return true
	var relation = actor.relationship
	return relation != null and not relation.hud.observing and not relation.welcomed and relation.comfortable() and soon >= relation.welcome_at

func try_start(movement) -> bool:
	if not ready_to_start(movement):
		return false
	var ground: Vector2 = movement.ground_point(actor)
	var options: Array = []
	var targets := {}
	for candidate: Kind in ORDER:
		var each = routines[candidate]
		if (candidate == last_kind and not retry_after_wake) or (not allowed.is_empty() and candidate not in allowed) \
				or (reduce_motion() and not each.allowed_with_reduced_motion()):
			continue
		var found: Dictionary = each.target(movement, ground)
		if found.is_empty():
			continue
		targets[candidate] = found
		if candidate == last_kind:
			continue # Only retry a cancelled routine when nothing else is reachable.
		for draw in range(each.weight()):
			options.append(candidate)
	if options.is_empty() and targets.has(last_kind):
		options.append(last_kind)
	if options.is_empty():
		pause(RETRY)
		return false
	var choice: Kind = options[rng.randi_range(0, options.size() - 1)]
	start(movement, choice, targets[choice])
	return true

## The nearest reachable spot beside a piece that rests this prop, with its route.
func furniture_target(movement, ground: Vector2, rest: String) -> Dictionary:
	var best: Dictionary = {}
	var least := READ_REACH
	for spot: Dictionary in movement.furniture.activity_spots(rest):
		var path: PackedVector2Array = movement.navigation.route(ground, spot.point)
		if path.is_empty() and not ground.is_equal_approx(spot.point):
			continue
		var travel := RoomNavigation.length(ground, path)
		if travel <= least:
			least = travel
			best = spot.duplicate()
			best.path = path
	return best

func start(movement, chosen: Kind, target: Dictionary) -> void:
	kind = chosen
	var each = routine()
	if each.rest_name().is_empty():
		each.begin(movement, target)
		enter(each.first_phase())
		return
	piece_id = target.id
	stand = target.point
	side = target.side
	movement.use_route(target.path)
	if target.path.is_empty():
		_arrive(movement, target)
	else:
		enter(Phase.APPROACH)

func _arrive(movement, target: Dictionary) -> void:
	routine().begin(movement, target)
	enter(routine().first_phase())

func enter(next: int) -> void:
	phase = next
	elapsed = 0.0

## Ends without a record; props are back on their furniture. Safe to call when idle.
func interrupt() -> void:
	if not active():
		return
	finish(false)

func finish(done: bool) -> void:
	var each = routine()
	completed = kind if done else Kind.NONE
	last_kind = kind
	interrupted = not done
	retry_after_wake = false
	kind = Kind.NONE
	phase = Phase.NONE
	elapsed = 0.0
	each.ended(done)
	piece_id = ""
	pause()
	prop.queue_redraw()
	if done and actor.discovery != null:
		actor.discovery.activity_finished(each.receipt())

func may_continue(movement) -> bool:
	if actor.relationship != null and actor.relationship.holds_idle():
		return false
	if actor.companion == null or actor.companion.holds_idle() or not actor.companion.room_visible():
		return false
	if actor.discovery != null and actor.discovery.reserves_humming():
		return false
	var rest: String = routine().rest_name()
	return rest.is_empty() or not movement.furniture.activity_spot(rest, piece_id, stand).is_empty()

## One frame of travel or pose time. Returns where the blob's ground point should go this frame.
func step(movement, ground: Vector2, delta: float) -> Vector2:
	elapsed += delta
	if phase == Phase.APPROACH:
		if movement.route_revision != movement.navigation.revision:
			var revised: Dictionary = routine().target(movement, ground)
			if revised.get("id", "") != piece_id or not revised.point.is_equal_approx(stand):
				interrupt()
				return ground
			movement.use_route(revised.path)
		var next: Vector2 = movement.advance_route(ground, movement.WANDER_SPEED * delta)
		if movement.route_path.is_empty():
			_arrive(movement, {"id": piece_id, "point": stand, "side": side})
		return next
	var result: Vector2 = routine().step(movement, ground, delta)
	prop.queue_redraw()
	return result

## Runs every frame the room moves (also between activities) for effects that outlast one.
func advance_effects(delta: float) -> void:
	effects_time += delta

func dashing() -> bool:
	return phase == Phase.DASH

## Reading's page turn (0..1), or -1 between turns or outside reading.
func page_turn() -> float:
	return routines[Kind.READ].page_turn() if kind == Kind.READ else -1.0

## The expressive pose layer; runs after the base pose in both renderers (like Relationship's).
func apply_pose() -> void:
	if active() and phase != Phase.APPROACH:
		routine().apply_pose()

func shape(offset: Vector2) -> void:
	actor.idle_scale_offset += offset
	actor.body_scale += offset * actor.idle_scale_factor

func draw_prop(canvas: CanvasItem) -> void:
	for each in routines.values():
		each.draw_always(canvas)
	if active() and phase != Phase.APPROACH:
		routine().draw(canvas)

## Updates every resting prop on the placed furniture for this frame.
func update_rests(furniture) -> void:
	for piece in furniture.pieces.values():
		for name: String in piece.rests:
			var rest = piece.rests[name]
			for each in routines.values():
				if each.rest_name() == name:
					each.look(rest, active() and routine() == each and piece.key == piece_id)
			rest.position = rest.base + rest.shift
			rest.queue_redraw()

static func draw_rest(rest) -> void:
	match rest.prop:
		"book":
			Read.draw_rest(rest)
		"cup":
			Tea.draw_rest(rest)
		"plate":
			Snack.draw_rest(rest)
		"yarn":
			Knit.draw_rest(rest)
