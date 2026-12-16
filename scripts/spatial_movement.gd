extends RefCounted
## Room travel for the isolated playtest. The blob still owns all reaction paths.

const Floor := preload("res://scripts/room_floor.gd")
const FurnitureActivity := preload("res://scripts/customization/furniture_activity.gd")
const RoomNavigation := preload("res://scripts/customization/room_navigation.gd")
const RoomActivities := preload("res://scripts/room_activities.gd")
const WALK_SPEED := 288.0
const LIFT_SPEED := 180.0
const ROOM_HEIGHT := 1280.0
const STRIDE_LENGTH := 99.0
const HOP_HEIGHT := 9.0
const WANDER_SPEED := 153.0
## Free walking keeps the walking and idle poses whole in the full view. The widest of them reaches
## about 121 x 1.09 = 132 pixels from the center at depth scale 1; the rest is margin. Wider poses
## (touch reactions, leaning into contact) are kept whole by keep_pose_whole() instead, so they need
## not narrow the floor.
const VISIBLE_HALF_WIDTH := 135.0
const VISIBLE_MARGIN := 9.0
## Displayed silhouette: the outline's half-width (117 x 1.035), the puffer spikes and the head height.
const BODY_HALF_WIDTH := 121.0
const SPIKE_LENGTH := 18.0
const BODY_HEIGHT := 192.0
const LOOKOUTS := [
	Vector2(0.27, 0.13), Vector2(0.73, 0.18), Vector2(0.42, 0.10),
	Vector2(0.58, 0.77), Vector2(0.19, 0.65), Vector2(0.81, 0.71),
	Vector2(0.34, 0.49), Vector2(0.66, 0.48),
]

enum Wander { WAIT, WALK, OBSERVE, REST }

class Decoration extends Node2D:
	var actor: Node2D
	var title: bool

	func _draw() -> void:
		if title:
			actor._draw_intro(self)
		else:
			var movement = actor.spatial
			actor._draw_ground_shadow(self, movement.elevation + movement.walk_hop + movement.activity.support, movement.display_ground_offset)

class NavigationOverlay extends Node2D:
	var actor: Node2D

	func _draw() -> void:
		var movement = actor.spatial
		var size: Vector2 = actor.last_size
		for footprint: Rect2 in movement.navigation.footprints:
			var top: Vector2 = movement.project_ground(footprint.position, size)
			var rect := Rect2(top, movement.project_ground(footprint.end, size) - top)
			draw_rect(rect, Color(0.80, 0.22, 0.18, 0.22))
			draw_rect(rect, Color("#a43f34"), false, 2.0)
		var line := PackedVector2Array([movement.project_ground(movement.ground_point(actor), size)])
		if movement.route_revision == movement.navigation.revision:
			for point: Vector2 in movement.route_path:
				line.append(movement.project_ground(point, size))
		if line.size() > 1:
			draw_polyline(line, Color("#087d80"), 4.0, true)
		for anchor: Dictionary in movement.furniture.spatial_approaches():
			var point: Vector2 = movement.project_ground(anchor.point, size)
			draw_circle(point, 5.0, Color("#087d80"))
			draw_string(ThemeDB.fallback_font, point + Vector2(8, -5), anchor.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#244649"))
			var entry: Dictionary = movement.furniture.sleep_target(movement, anchor.name, anchor.id)
			if not entry.is_empty():
				var ground: Vector2 = movement.project_ground(entry.mattress, size)
				var contact := ground - Vector2(0, entry.height * movement.room_scale(entry.mattress.y, size))
				draw_line(ground, contact, Color(0.63, 0.34, 0.08, 0.58), 1.0)
				draw_circle(contact, 5.0, Color("#a05b16"), false, 2.0)

var depth := 0.0
var elevation := 0.0
var target_id := ""
var target_item := ""
var lowering := false
var perspective := true
var diagnostics := false
var walking := false
var walk_hop := 0.0
var walk_fraction := 0.0
var walk_direction := Vector2.ZERO
var wander := Wander.WAIT
var wander_rng := RandomNumberGenerator.new()
var wander_time := -1.0
var wander_target := Vector2.ZERO
var wander_legs := 0
var observe_duration := 1.0
var activity := FurnitureActivity.new()
var activities := RoomActivities.new()
var navigation := RoomNavigation.new()
var route_path := PackedVector2Array()
var route_revision := -1
var overlay := NavigationOverlay.new()
var display_ground_offset := Vector2.ZERO
var layout: Dictionary
var furniture: Node2D
var help := Label.new()
var title := Decoration.new()
var shadow := Decoration.new()
var status := ""
var displayed_viewport := Vector2.ZERO

func setup(actor: Node2D, room: Node2D, hud: CanvasLayer, show_diagnostics: bool) -> void:
	diagnostics = show_diagnostics
	furniture = room
	layout = room.room_layout.spatial
	room.set_as_top_level(true)
	room.set_spatial_projection(self)
	for decoration in [title, shadow]:
		decoration.actor = actor
		decoration.top_level = true
		decoration.z_as_relative = false
		actor.add_child(decoration)
	title.title = true
	title.z_index = -100
	shadow.z_index = -1
	overlay.actor = actor
	overlay.top_level = true
	overlay.z_as_relative = false
	overlay.z_index = 100
	overlay.hide()
	actor.add_child(overlay)
	help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_color_override("font_color", Color("#514b45"))
	help.add_theme_font_size_override("font_size", 16)
	hud.add_child(help)
	help.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	help.offset_top = 107.0
	help.offset_bottom = 161.0
	show_help(true)
	perspective = not diagnostics or "--dtm-spatial-orthographic" not in OS.get_cmdline_user_args()
	wander_rng.randomize()
	activities.setup(actor)

func show_help(shown: bool) -> void:
	help.visible = diagnostics and shown

static func project_ground(point: Vector2, viewport: Vector2) -> Vector2:
	return Vector2(viewport.x * 0.5 + point.x, Floor.baseline(viewport.y) + point.y * viewport.y / ROOM_HEIGHT)

static func ground_from_view(point: Vector2, viewport: Vector2) -> Vector2:
	return Vector2(point.x - viewport.x * 0.5, (point.y - Floor.baseline(viewport.y)) * ROOM_HEIGHT / viewport.y)

func bounds(viewport: Vector2) -> Rect2:
	var plane: Rect2 = furniture.placement_area(viewport)
	var start := ground_from_view(plane.position, viewport)
	return Rect2(start, ground_from_view(plane.end, viewport) - start)

## Half the width the blob may walk at a depth: the floor, narrowed only where its widest pose at that
## depth's perspective scale would reach past the window. Furniture placement keeps the whole floor.
func visible_limit(at_depth: float, viewport: Vector2) -> float:
	var area := bounds(viewport)
	var reach := viewport.x * 0.5 - VISIBLE_MARGIN - VISIBLE_HALF_WIDTH * room_scale(at_depth, viewport)
	return clampf(reach, 0.0, maxf(-area.position.x, area.end.x))

func keep_visible(point: Vector2, viewport: Vector2) -> Vector2:
	var area := bounds(viewport)
	var depth_z := clampf(point.y, area.position.y, area.end.y)
	var limit := visible_limit(depth_z, viewport)
	var kept := Vector2(clampf(point.x, maxf(area.position.x, -limit), minf(area.end.x, limit)), depth_z)
	kept.y = minf(kept.y, controls_front(kept, viewport))
	return kept

## The deepest the blob may stand at this point without its widest pose reaching behind Closer and
## Farther in the full view: in front of them only to either side, otherwise anywhere on the floor.
func controls_front(point: Vector2, viewport: Vector2) -> float:
	var actor := furniture.get_parent() as Node2D
	var relation = actor.relationship if actor != null else null
	var area := bounds(viewport)
	var controls: Rect2 = relation.control_rect() if relation != null else Rect2()
	if not controls.has_area():
		return area.end.y
	var front := ground_from_view(Vector2(0.0, controls.position.y - VISIBLE_MARGIN), viewport).y
	var reach := controls.size.x * 0.5 + VISIBLE_HALF_WIDTH * room_scale(front, viewport)
	if absf(viewport.x * 0.5 + point.x - controls.get_center().x) >= reach:
		return area.end.y
	return clampf(front, area.position.y, area.end.y)

## A free walking step may not leave the visible band. A blob already outside it (after a rotation or
## a reaction) is drawn back by at most the step's own length, so it never jumps.
func visible_step(ground: Vector2, next: Vector2, viewport: Vector2) -> Vector2:
	var area := bounds(viewport)
	next = next.clamp(area.position, area.end)
	var step := ground.distance_to(next)
	var reach := maxf(visible_limit(next.y, viewport), absf(ground.x) - step)
	next.x = clampf(next.x, -reach, reach)
	next.y = minf(next.y, maxf(controls_front(next, viewport), ground.y - step))
	return next

## How far the displayed silhouette reaches from its center, at this display scale.
func pose_half_width(actor: Node2D, factor: float) -> float:
	var width: float = (BODY_HALF_WIDTH + SPIKE_LENGTH * actor.spike_extension) * absf(actor.body_scale.x)
	var lean: float = BODY_HEIGHT * absf(actor.body_scale.y) * absf(sin(actor.body_angle))
	return (width * absf(cos(actor.body_angle)) + lean) * factor

## A pose that widens the blob near the window edge (a touch reaction, leaning into contact) pushes it
## off the edge, so the whole blob stays in the full view without narrowing the walkable floor. The
## deliberate exits (the run and the free jump), furniture routes and furniture poses are left alone.
## The view itself never moves for this.
func keep_pose_whole(actor: Node2D, factor: float) -> void:
	if actor.reaction == actor.Reaction.RUN or (actor.free_jump_enabled \
		and (actor.jump_returning or actor.reaction == actor.Reaction.JUMP)) or not activity.docked_id().is_empty():
		return
	# Routes to furniture (and the bed approach) may use the whole floor, so they are never pushed back.
	if not target_id.is_empty() or activity.phase != FurnitureActivity.Phase.NONE or activities.whole_floor():
		return
	var width: float = actor.last_size.x
	var half := pose_half_width(actor, factor)
	var low := VISIBLE_MARGIN + half
	var high := width - VISIBLE_MARGIN - half
	var center: float = actor.body_position.x
	var kept: float = width * 0.5 if low > high else clampf(center, low, high)
	if is_equal_approx(kept, center):
		return
	# The push obeys the same footprints and floor as walking: it stops at furniture clearance and the
	# floor edge, so it never carries the blob (or the end of a slide) into a bed or off the floor. Where
	# furniture blocks it, part of the pose may still reach past the window.
	refresh_navigation(actor.last_size)
	var area := bounds(actor.last_size)
	var shift := kept - center
	for x: float in [actor.anchor.x, actor.destination.x]:
		var start := Vector2(x - width * 0.5, depth)
		var goal := Vector2(clampf(start.x + shift, area.position.x, area.end.x), depth)
		var allowed := navigation.walk_step(start, goal).x - start.x
		shift = 0.0 if signf(allowed) != signf(shift) else signf(shift) * minf(absf(shift), absf(allowed))
	if not is_zero_approx(shift):
		actor.shift_reaction(shift)

## At a close step, the blob's own walking stays inside the view the player chose, so the camera never
## has to follow it. A blob already outside that view (after a reaction) is only kept from going further.
func view_step(actor: Node2D, ground: Vector2, next: Vector2, viewport: Vector2) -> Vector2:
	var relation = actor.relationship
	var view: Rect2 = relation.held_view_rect() if relation != null else Rect2()
	if not view.has_area():
		return next
	var size := room_scale(next.y, viewport)
	# The same rectangle the held view frames: with headroom when that fits, otherwise the silhouette.
	var body: Rect2 = relation.FRAME if relation.FRAME.size.y * size <= view.size.y else relation.BODY
	var now := project_ground(ground, viewport)
	var low := minf(view.position.x - body.position.x * size, now.x)
	var high := maxf(view.end.x - body.end.x * size, now.x)
	next.x = clampf(viewport.x * 0.5 + next.x, low, high) - viewport.x * 0.5
	var at := project_ground(next, viewport)
	if (next.y > ground.y and at.y + body.end.y * size > view.end.y) \
		or (next.y < ground.y and at.y + body.position.y * size < view.position.y):
		next.y = ground.y
	return next

func room_scale(at_depth: float, viewport: Vector2, measure_perspective := false) -> float:
	if not perspective and not measure_perspective:
		return 1.0
	var area := bounds(viewport)
	var limit := area.position.y if at_depth < 0.0 else area.end.y
	var scale_limit := float(layout.scale_range[0 if at_depth < 0.0 else 1])
	if is_zero_approx(limit):
		return 1.0
	return lerpf(1.0, scale_limit, clampf(at_depth / limit, 0.0, 1.0))

func relocate_from_placement(actor: Node2D, point: Vector2) -> void:
	depth = point.y
	actor.set_spatial_ground(project_ground(point, actor.last_size))
	actor._update_pose()
	actor.queue_redraw()

func reset() -> void:
	depth = 0.0
	elevation = 0.0
	lowering = false
	target_id = ""
	status = ""
	walking = false
	walk_hop = 0.0
	route_path.clear()
	activities.interrupt()
	_defer_wander()
	var actor := furniture.get_parent() as Node2D
	if activity.phase == FurnitureActivity.Phase.SLEEP and actor.last_size != displayed_viewport:
		_resize_sleeping_position(actor)
	else:
		activity.reset()

func _resize_sleeping_position(actor: Node2D) -> void:
	var viewport: Vector2 = actor.last_size
	# The actor resize can run before the room's viewport notification.
	furniture._position_pieces()
	var target: Dictionary = furniture.sleep_target(self, activity.anchor_name, activity.id)
	var limits := bounds(viewport)
	var landing := Vector2.ZERO
	if target.get("item", "") == activity.item and limits.grow(0.01).has_point(target.point) \
			and navigation.segment_clear(target.point, target.point):
		landing = target.point
		activity.landing = landing
		activity.offset = target.mattress - landing
		activity.support = target.height
		status = "Sleeping in bed"
	else:
		var piece = furniture.pieces.get(activity.id)
		var origin: Vector2 = ground_from_view(piece.position, viewport) if piece != null else Vector2.ZERO
		var free := RoomNavigation.nearest_free(origin, limits, navigation.footprints)
		if free.is_finite():
			landing = free
		activity.reset()
	depth = landing.y
	actor.set_spatial_ground(project_ground(landing, viewport))

func on_poke() -> void:
	activities.interrupt()
	if not target_id.is_empty():
		status = "Approach interrupted"
	target_id = ""
	lowering = elevation > 0.0
	walking = false
	route_path.clear()
	if activity.phase in [FurnitureActivity.Phase.APPROACH, FurnitureActivity.Phase.ENTRY, FurnitureActivity.Phase.SLEEP]:
		status = ""
	activity.on_poke()
	_defer_wander()

func finish_nap() -> void:
	activity.finish_nap()
	activities.restart_window()
	_defer_wander()

func request_approach(actor: Node2D) -> void:
	if activity.phase != FurnitureActivity.Phase.NONE:
		return
	var target := shortest_approach(actor)
	if actor.reaction != 0 or actor.jump_returning or actor.asleep:
		status = "Wait until the blob is awake and settled"
	elif target.is_empty():
		status = "No reachable furniture anchor"
	else:
		target_id = target.id
		target_item = target.item
		use_route(target.path)
		lowering = elevation > 0.0
		status = "Approaching furniture"
		actor.intro_alpha = 0.0
		_defer_wander()

func refresh_navigation(viewport: Vector2) -> void:
	navigation.refresh(bounds(viewport), furniture.navigation_footprints(), furniture.navigation_id())

func shortest_approach(actor: Node2D, for_sleep := false, placement_id := "") -> Dictionary:
	refresh_navigation(actor.last_size)
	var origin := ground_point(actor)
	var best: Dictionary = {}
	var least := INF
	for anchor: Dictionary in furniture.spatial_approaches():
		if not placement_id.is_empty() and placement_id != anchor.id:
			continue
		var target: Dictionary = furniture.sleep_target(self, anchor.name, anchor.id) if for_sleep else anchor
		if target.is_empty():
			continue
		var path := navigation.route(origin, target.point)
		if path.is_empty():
			continue
		var travel := RoomNavigation.length(origin, path)
		if travel < least:
			best = target
			best.path = path
			best.distance = travel
			least = travel
	return best

func use_route(path: PackedVector2Array) -> void:
	route_path = path
	route_revision = navigation.revision

func advance_route(ground: Vector2, distance: float) -> Vector2:
	if route_path.is_empty():
		return ground
	var next := ground.move_toward(route_path[0], distance)
	if next.is_equal_approx(route_path[0]):
		route_path.remove_at(0)
	return next

func move(actor: Node2D, delta: float, direction: Vector2, lift: float) -> void:
	refresh_navigation(actor.last_size)
	activities.advance_effects(delta)
	var was_walking := walking
	walking = false
	walk_hop = move_toward(walk_hop, 0.0, 90.0 * delta)
	if lowering:
		elevation = move_toward(elevation, 0.0, LIFT_SPEED * delta)
		lowering = elevation > 0.0
	if activity.advance(actor, self, delta, was_walking):
		return
	var sleep_due: bool = actor.asleep or (actor.sleep_due(actor.idle_time + delta) \
		and (actor.companion == null or not was_walking))
	if actor.reaction != 0 or actor.jump_returning or sleep_due:
		activities.interrupt()
		if sleep_due:
			wander = Wander.REST
			lowering = elevation > 0.0
		if not target_id.is_empty():
			target_id = ""
			status = "Approach cancelled"
		route_path.clear()
		return
	var viewport: Vector2 = actor.last_size
	var ground := ground_point(actor)
	var next := ground
	var manual := not direction.is_zero_approx() or not is_zero_approx(lift)
	# Only the blob's own walking keeps the visible band. Routes to furniture may use the whole floor,
	# so every anchor stays reachable, and the diagnostic controls may place it anywhere.
	var whole_floor := manual or not target_id.is_empty()
	if manual or not target_id.is_empty() or (actor.relationship != null and actor.relationship.is_retreating()):
		activities.interrupt()
	if manual:
		target_id = ""
		route_path.clear()
		status = ""
		actor.intro_alpha = 0.0
		_defer_wander()
		next += direction.limit_length() * WALK_SPEED * delta
		if not lowering:
			elevation = clampf(elevation + lift * LIFT_SPEED * delta, 0.0, float(layout.max_elevation))
	elif not target_id.is_empty():
		if route_revision != navigation.revision:
			var target := shortest_approach(actor, false, target_id)
			use_route(target.get("path", PackedVector2Array()) if target.get("item", "") == target_item else PackedVector2Array())
		if route_path.is_empty():
			target_id = ""
			status = "Furniture anchor unavailable"
		elif not lowering:
			next = advance_route(ground, WALK_SPEED * delta)
			if route_path.is_empty():
				target_id = ""
				status = "At furniture anchor"
	elif actor.relationship != null and actor.relationship.is_retreating() and is_zero_approx(elevation):
		next = actor.relationship.retreat_step(ground, delta)
		_defer_wander()
	elif activities.active() and is_zero_approx(elevation):
		if not activities.may_continue(self):
			activities.interrupt()
			return
		activities.clock += delta
		next = activities.step(self, ground, delta)
		whole_floor = activities.whole_floor()
		if next.is_equal_approx(ground):
			return
		actor.intro_alpha = 0.0
	elif is_zero_approx(elevation):
		var can_wander: bool = actor.idle_time < 12.0
		if actor.relationship != null and actor.relationship.holds_idle():
			return
		if wander != Wander.WALK and actor.discovery != null and actor.discovery.reserves_humming():
			return
		if actor.companion != null:
			if actor.companion.holds_idle() or not actor.companion.room_visible():
				return
			can_wander = not actor.companion.rest.drowsy() and actor.companion.rest.wake_remaining <= 0.0
			activities.clock += delta
			if can_wander and (actor.relationship == null or not actor.relationship.is_interacting()) \
				and activities.try_start(self):
				return
		next = _wander_step(ground, bounds(viewport), can_wander, delta, viewport)
		if next.is_equal_approx(ground):
			return
		actor.intro_alpha = 0.0
	else:
		return
	var area := bounds(viewport)
	var kept := next.clamp(area.position, area.end) if whole_floor \
		else view_step(actor, ground, visible_step(ground, next, viewport), viewport)
	if not whole_floor and kept.distance_to(ground) < 0.5 * next.distance_to(ground):
		# Mostly blocked at the edge of the view or the band: end this leg instead of creeping along it.
		route_path.clear()
		if actor.relationship != null:
			actor.relationship.retreat_path.clear()
	apply_ground_travel(actor, ground, kept, was_walking)

func ground_point(actor: Node2D) -> Vector2:
	return Vector2(actor.anchor.x - actor.last_size.x * 0.5, depth)

func apply_ground_travel(actor: Node2D, ground: Vector2, next: Vector2, was_walking: bool) -> void:
	next = navigation.walk_step(ground, next)
	var travel := next - ground
	if not travel.is_zero_approx():
		walking = true
		walk_direction = travel.normalized()
		if not was_walking:
			# Pick up a half-landed stride on its way down instead of snapping to the floor.
			walk_fraction = 1.0 - asin(sqrt(walk_hop / HOP_HEIGHT)) / PI if walk_hop > 0.0 else 0.0
		walk_fraction = fposmod(walk_fraction + travel.length() / STRIDE_LENGTH, 1.0)
		var rise := sin(PI * walk_fraction)
		walk_hop = HOP_HEIGHT * rise * rise
	depth = next.y
	actor.set_spatial_ground(project_ground(next, actor.last_size))

func walk_shape() -> Vector2:
	var squash := pow(cos(PI * walk_fraction), 8.0) * 0.045
	var stretch := walk_hop / HOP_HEIGHT * 0.027
	return Vector2(1.0 + squash - stretch * 0.55, 1.0 - squash + stretch)

func _defer_wander() -> void:
	wander = Wander.WAIT
	wander_time = -1.0
	wander_legs = 0

func _choose_lookout(ground: Vector2, area: Rect2, viewport: Vector2) -> bool:
	var candidates: Array[PackedVector2Array] = []
	for fraction: Vector2 in LOOKOUTS:
		var point := keep_visible(area.position + fraction * area.size, viewport)
		var path := navigation.route(ground, point)
		var length := RoomNavigation.length(ground, path)
		if length >= 81.0 and length <= 405.0:
			candidates.append(path)
	if candidates.is_empty():
		wander = Wander.REST
		return false
	var path := candidates[wander_rng.randi_range(0, candidates.size() - 1)]
	wander_target = path[-1]
	use_route(path)
	status = ""
	wander = Wander.WALK
	wander_legs += 1
	return true

func _wander_step(ground: Vector2, area: Rect2, can_start: bool, delta: float, viewport: Vector2) -> Vector2:
	match wander:
		Wander.WAIT:
			if wander_time < 0.0:
				wander_time = wander_rng.randf_range(6.3, 9.0)
			wander_time = maxf(0.0, wander_time - delta)
			if is_zero_approx(wander_time):
				if can_start:
					_choose_lookout(ground, area, viewport)
				else:
					wander = Wander.REST
		Wander.WALK:
			if route_revision != navigation.revision:
				use_route(navigation.route(ground, wander_target))
				if route_path.is_empty():
					wander = Wander.REST
					return ground
			var next := advance_route(ground, WANDER_SPEED * delta)
			if route_path.is_empty():
				wander = Wander.OBSERVE
				wander_time = wander_rng.randf_range(1.35, 2.25)
				observe_duration = wander_time
			return next
		Wander.OBSERVE:
			wander_time = maxf(0.0, wander_time - delta)
			if is_zero_approx(wander_time):
				if wander_legs == 1 and can_start and wander_rng.randf() < 0.36:
					_choose_lookout(ground, area, viewport)
				else:
					wander = Wander.REST
	return ground

func observing_gaze() -> Vector2:
	var progress := clampf(1.0 - wander_time / observe_duration, 0.0, 1.0)
	var sweep := sin(TAU * progress) * sin(PI * progress)
	var side := -1.0 if walk_direction.x < 0.0 else 1.0
	return walk_direction * Vector2(7.0, 3.6) + Vector2(13.5 * side * sweep, -4.5 * sin(PI * progress))

func sync_display(actor: Node2D) -> void:
	displayed_viewport = actor.last_size
	var factor := room_scale(depth + activity.offset.y, actor.last_size)
	keep_pose_whole(actor, factor)
	var pivot := Vector2(actor.body_position.x, actor.anchor.y)
	display_ground_offset = Vector2(activity.offset.x, activity.offset.y * actor.last_size.y / ROOM_HEIGHT)
	actor.scale = Vector2.ONE * factor
	actor.position = pivot * (1.0 - factor) + display_ground_offset - Vector2(0.0, (elevation + walk_hop + activity.support) * factor)
	var docked := activity.docked_id()
	furniture.sync_spatial_display(actor.anchor.y + display_ground_offset.y, docked)
	activities.update_rests(furniture)
	activities.prop.queue_redraw()
	shadow.z_index = -1 if docked.is_empty() else -4
	title.queue_redraw()
	shadow.queue_redraw()
	if not diagnostics:
		return
	if overlay.visible:
		overlay.queue_redraw()
	var caption := status if not status.is_empty() else ["", "Exploring", "Looking around", "Resting"][wander] as String
	help.text = "WASD move   Q/E lift   F approach   P perspective   N paths\nX %d   Z %d   Y %d   ·   %s%s" % [
		roundi(actor.body_position.x + display_ground_offset.x - actor.last_size.x * 0.5), roundi(depth + activity.offset.y),
		roundi(actor.reaction_elevation + elevation + activity.support), "Perspective" if perspective else "Orthographic",
		"" if caption.is_empty() else "   ·   " + caption]
