extends RefCounted
## Optional furniture sleep transition. The room owns placement; the blob owns sleep and pokes.

enum Phase { NONE, APPROACH, ENTRY, SLEEP, EXIT }

const TRIP_LIMIT := 3.6
const ENTRY_TIME := 0.45
const EXIT_TIME := 0.72
const ENTRY_HOP := 18.0
const STARTLE_TIME := 0.54

var phase := Phase.NONE
var id := ""
var item := ""
var anchor_name := ""
var landing := Vector2.ZERO
var declined := false
var elapsed := 0.0
var trip_time := 0.0
var offset := Vector2.ZERO
var support := 0.0
var exit_offset := Vector2.ZERO
var exit_support := 0.0
var startled := false

func reset() -> void:
	phase = Phase.NONE
	id = ""
	anchor_name = ""
	declined = false
	offset = Vector2.ZERO
	support = 0.0
	startled = false

func defer_sleep(actor: Node2D, movement) -> bool:
	if phase != Phase.NONE:
		return phase in [Phase.APPROACH, Phase.ENTRY]
	if declined or movement.elevation > 0.0:
		return false
	var target: Dictionary = movement.shortest_approach(actor, true)
	if not _accept_route(movement, target, TRIP_LIMIT):
		return false
	phase = Phase.APPROACH
	trip_time = 0.0
	movement.target_id = ""
	movement.status = "Walking to bed"
	return true

func _accept_route(movement, target: Dictionary, budget: float) -> bool:
	if target.is_empty() or target.distance / movement.WALK_SPEED + ENTRY_TIME > budget:
		return false
	id = target.id
	item = target.item
	anchor_name = target.name
	landing = target.point
	movement.use_route(target.path)
	return true

func on_poke() -> void:
	declined = false
	if phase in [Phase.APPROACH, Phase.ENTRY, Phase.SLEEP]:
		_leave()

func finish_nap() -> void:
	if phase == Phase.SLEEP:
		_leave()

func _leave() -> void:
	if offset.is_zero_approx() and is_zero_approx(support):
		phase = Phase.NONE
		id = ""
		return
	exit_offset = offset
	exit_support = support
	elapsed = 0.0
	phase = Phase.EXIT

func placement_changed(actor: Node2D, movement) -> void:
	if phase not in [Phase.ENTRY, Phase.SLEEP]:
		return
	var target: Dictionary = movement.furniture.sleep_target(movement, anchor_name, id)
	if target.get("item", "") != item or not landing.is_equal_approx(target.point):
		_abandon(actor, movement)

func _abandon(actor: Node2D, movement) -> void:
	var was_asleep: bool = actor.asleep and phase == Phase.SLEEP
	declined = true
	_leave()
	movement.route_path.clear()
	movement.status = ""
	if was_asleep:
		startled = true
		actor.wake_from_furniture_edit()

func advance(actor: Node2D, movement, delta: float, was_walking: bool) -> bool:
	if phase == Phase.NONE:
		return false
	if phase == Phase.EXIT:
		var duration := STARTLE_TIME if startled else EXIT_TIME
		elapsed = minf(duration, elapsed + delta)
		var remaining := 1.0 - smoothstep(0.0, duration, elapsed)
		offset = exit_offset * remaining
		var hop := ENTRY_HOP * sin(PI * elapsed / duration) if startled else 0.0
		support = exit_support * remaining + hop
		if elapsed >= duration:
			phase = Phase.NONE
			id = ""
			if startled:
				declined = false # The startled wake began a new idle window.
			startled = false
			support = 0.0
			movement.status = ""
		return true

	if phase == Phase.APPROACH and movement.route_revision != movement.navigation.revision:
		var revised: Dictionary = movement.shortest_approach(actor, true, id)
		if revised.get("item", "") != item or not _accept_route(movement, revised, TRIP_LIMIT - trip_time):
			declined = true
			_leave()
			movement.route_path.clear()
			movement.status = ""
			return true
	var target: Dictionary = movement.furniture.sleep_target(movement, anchor_name, id)
	if target.get("item", "") != item or not landing.is_equal_approx(target.point):
		_abandon(actor, movement)
		return true
	if phase in [Phase.APPROACH, Phase.ENTRY]:
		trip_time += delta
		if trip_time > TRIP_LIMIT:
			declined = true
			_leave()
			movement.route_path.clear()
			movement.status = ""
			return true
	if phase == Phase.APPROACH:
		var ground: Vector2 = movement.ground_point(actor)
		var next: Vector2 = movement.advance_route(ground, movement.WALK_SPEED * delta)
		movement.apply_ground_travel(actor, ground, next, was_walking)
		if movement.route_path.is_empty():
			phase = Phase.ENTRY
			elapsed = 0.0
			movement.status = "Climbing onto bed"
	else:
		elapsed = minf(ENTRY_TIME, elapsed + delta)
		var blend := smoothstep(0.0, ENTRY_TIME, elapsed)
		offset = (target.mattress - target.point) * blend
		support = target.height * blend + ENTRY_HOP * pow(sin(PI * elapsed / ENTRY_TIME), 2.0)
		if elapsed >= ENTRY_TIME:
			phase = Phase.SLEEP
			movement.status = "Sleeping in bed"
	return true

func docked_id() -> String:
	return id if not startled and phase in [Phase.ENTRY, Phase.SLEEP, Phase.EXIT] and support > 0.0 else ""
