extends SceneTree

const Game := preload("res://main.tscn")
const Blob := preload("res://scripts/blob.gd")
const Activity := preload("res://scripts/customization/furniture_activity.gd")
const Customization := preload("res://scripts/customization/customization.gd")
const BED := "bed-demo"
const STOOL := "stool-stock-demo"
const STEP := 1.0 / 60.0
var failures := 0
var audio_cleanup := preload("res://tests/audio_test_cleanup.gd").new()

func _initialize() -> void:
	run.call_deferred()

func check(result: bool, message: String) -> void:
	if not result:
		failures += 1
		printerr("FAIL: " + message)

func tick(actor: Node2D) -> void:
	actor.spatial.move(actor, STEP, Vector2.ZERO, 0.0)
	actor.advance(STEP)

func wait_for_phase(actor: Node2D, phase: Activity.Phase, ticks: int) -> bool:
	for frame in range(ticks):
		tick(actor)
		if actor.spatial.activity.phase == phase:
			return true
	return false

func screen_origin(actor: Node2D) -> Vector2:
	return actor.get_global_transform_with_canvas() * actor.body_position

func arm_sleep(actor: Node2D) -> void:
	actor.idle_time = Blob.SLEEP_AFTER - STEP * 0.5
	actor.active_idle = Blob.SpecialIdle.NONE
	actor.next_idle_at = Blob.SLEEP_AFTER

func run() -> void:
	if not Customization.playtest_allowed(OS.is_debug_build(), OS.get_environment("DTM_TEST_PROFILE"), OS.get_user_data_dir()):
		check(false, "bed suite requires an isolated debug profile")
		quit(1)
		return
	audio_cleanup.attach(self)
	var customization := root.get_node("Customization")
	for key: String in customization.visible_room():
		customization.remove_room_placement(key)
	check(customization.grant(BED) == 0, "test bed granted")
	check(customization.grant(STOOL) == 0, "stock stool granted")
	for dimensions in [Vector2i(432, 768), Vector2i(1280, 720)]:
		for authored in [false, true]:
			for perspective in [false, true]:
				await exercise(customization, dimensions, authored, perspective)
	await navigation_cases(customization)
	preload("res://tests/save_test_cleanup.gd").discard(self)
	await audio_cleanup.finish(self, 1 if failures else 0)

func navigation_cases(customization: Node) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	view.handle_input_locally = true
	root.add_child(view)
	var actor := Game.instantiate()
	view.add_child(actor)
	actor.set_process(false)
	await process_frame
	actor._enable_spatial_room(true)
	var motion: Blob.SpatialMovement = actor.spatial
	var room := actor.get_node("RoomFurniture")
	for item: String in [BED, STOOL]:
		customization.place_furniture(item)
		check_manual_collision(actor, item)
	customization.place_furniture(BED)
	var placement_points := {
		"front": Vector2(0, 276), "back": Vector2(0, 45),
		"left": Vector2(-260, 179), "right": Vector2(260, 179)
	}
	for side: String in placement_points:
		motion.reset()
		actor.asleep = false
		actor.idle_time = 0.0
		actor._reset_special_idle()
		set_ground(actor, placement_points[side])
		var target := motion.shortest_approach(actor, true)
		check(target.get("name", "") == side, "selects shortest approach on " + side)
		arm_sleep(actor)
		tick(actor)
		check(wait_for_phase(actor, Activity.Phase.SLEEP, 216), "enters bed from " + side)
		check(motion.activity.anchor_name == side, "keeps paired entry anchor on " + side)
		var entry: Dictionary = room.sleep_target(motion, side)
		var contact := Blob.SpatialMovement.project_ground(entry.mattress, actor.last_size)
		contact.y -= entry.height * motion.room_scale(entry.mattress.y, actor.last_size)
		check(screen_origin(actor).distance_to(contact) < 1.0, "hop lands at configured contact on " + side)
		var displayed_offset: float = contact.x - room.sprite.position.x
		check(is_equal_approx(displayed_offset, float(entry.entry_offset.x) * room.sprite.scale.x / 1.35),
			"lateral mattress contact scales with furniture on " + side)

	motion.reset()
	actor.asleep = false
	actor.idle_time = 0.0
	actor._reset_special_idle()
	var start := Vector2(0, 45)
	set_ground(actor, start)
	var front: Dictionary = room.sleep_target(motion, "front")
	motion.refresh_navigation(actor.last_size)
	var revision := motion.navigation.revision
	check(not motion.navigation.segment_clear(start, front.point), "direct route crosses the occupied footprint")
	var detour := motion.navigation.route(start, front.point)
	check(detour.size() > 1, "AStarGrid2D finds a detour around the bed")
	motion.use_route(detour)
	motion.wander = Blob.SpatialMovement.Wander.WALK
	motion.wander_target = front.point
	for frame in range(300):
		var previous := motion.ground_point(actor)
		tick(actor)
		check(motion.navigation.segment_clear(previous, motion.ground_point(actor)), "wander never crosses occupied cells")
		if motion.wander == Blob.SpatialMovement.Wander.OBSERVE:
			break
	check(motion.ground_point(actor).is_equal_approx(front.point), "wandering reaches its destination via the detour")

	set_ground(actor, start)
	motion.use_route(detour)
	motion.wander = Blob.SpatialMovement.Wander.WALK
	room.sprite.position.x += 180.0
	tick(actor)
	check(motion.navigation.revision > revision and motion.route_revision == motion.navigation.revision, "repositioning invalidates and recalculates an active route")
	check(motion.navigation.footprints[0].get_center().x > 170.0, "the moved footprint follows the furniture")
	check_manual_collision(actor, "repositioned bed")
	customization.place_furniture("")
	tick(actor)
	check(motion.navigation.footprints.is_empty(), "removal clears occupancy")
	check(motion.navigation.route(start, front.point).size() == 1, "clear room uses a straight path")
	set_ground(actor, start)
	motion.move(actor, 0.5, Vector2.DOWN, 0.0)
	check(motion.ground_point(actor).y > 180.0, "manual travel crosses the old footprint after removal")
	var overlay_key := InputEventKey.new()
	overlay_key.physical_keycode = KEY_N
	overlay_key.pressed = true
	view.push_input(overlay_key, true)
	check(motion.overlay.visible, "N toggles the developer-only path overlay")
	view.free()
	await process_frame

func check_manual_collision(actor: Node2D, label: String) -> void:
	var motion: Blob.SpatialMovement = actor.spatial
	motion.refresh_navigation(actor.last_size)
	var solid := motion.navigation.footprints[0].grow(motion.navigation.CLEARANCE)
	var center := solid.get_center()
	for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var edge := center + side * solid.size * 0.5
		set_ground(actor, edge + side * 18.0)
		motion.move(actor, 0.5, -side, 0.0)
		var contact := motion.ground_point(actor)
		check(contact.distance_to(edge) < 0.2 and not solid.has_point(contact), label + " blocks manual walking at " + str(side))
		motion.move(actor, STEP, side, 0.0)
		var area := motion.bounds(actor.last_size)
		var expected := (contact + side * motion.WALK_SPEED * STEP).clamp(area.position, area.end)
		check(motion.ground_point(actor).is_equal_approx(expected), label + " allows retreat up to the room boundary")
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var vertex := center + corner * solid.size * 0.5
		var start := vertex + corner * 12.0
		set_ground(actor, start)
		for frame in range(6):
			var previous := motion.ground_point(actor)
			motion.move(actor, STEP, -corner, 0.0)
			check(motion.navigation.segment_clear(previous, motion.ground_point(actor)), label + " blocks the diagonal corner " + str(corner))
	set_ground(actor, solid.position + Vector2(3.0, solid.size.y * 0.5))
	motion.move(actor, STEP, Vector2.RIGHT, 0.0)
	check(is_equal_approx(motion.ground_point(actor).x, solid.position.x + 3.0), label + " cannot walk deeper after an overlap")
	motion.move(actor, STEP, Vector2.LEFT, 0.0)
	check(motion.ground_point(actor).x < solid.position.x, label + " can retreat after an overlap")

func set_ground(actor: Node2D, point: Vector2) -> void:
	actor.spatial.depth = point.y
	actor.set_spatial_ground(Blob.SpatialMovement.project_ground(point, actor.last_size))
	actor._update_pose()

func exercise(customization: Node, dimensions: Vector2i, authored: bool, perspective: bool) -> void:
	var view := SubViewport.new()
	view.size = dimensions
	view.handle_input_locally = true
	root.add_child(view)
	var actor := Game.instantiate()
	actor.use_adobe_idle = authored
	actor.use_adobe_reactions = authored
	view.add_child(actor)
	actor.set_process(false)
	actor.audio_manager.muted = false
	actor.audio_manager.trace_enabled = true
	actor.rng.seed = 9
	actor.idle_rng.seed = 9
	await process_frame
	actor._enable_spatial_room(true)
	var motion: Blob.SpatialMovement = actor.spatial
	var activity: Activity = motion.activity
	var room := actor.get_node("RoomFurniture")
	check(customization.place_furniture(BED) == 0, "place bed in the existing slot")
	motion.perspective = perspective
	tick(actor)
	arm_sleep(actor)
	tick(actor)
	check(activity.phase == Activity.Phase.APPROACH and not actor.asleep, "existing sleep gate starts the shared approach")
	tick(actor)
	check(motion.walking and motion.walk_hop > 0.0, "bed approach uses the approved walking cycle")
	check(wait_for_phase(actor, Activity.Phase.ENTRY, 216), "reaches entry within the trip budget")
	var previous := screen_origin(actor)
	var max_step := 0.0
	while activity.phase == Activity.Phase.ENTRY:
		tick(actor)
		var current := screen_origin(actor)
		max_step = maxf(max_step, current.distance_to(previous))
		previous = current
	check(actor.asleep and activity.phase == Activity.Phase.SLEEP and activity.trip_time <= Activity.TRIP_LIMIT, "enters normal sleep once within budget")
	check(max_step < 12.0, "entry moves continuously")
	var texture_contact := Vector2(128, 71) - Vector2(128, 134)
	var expected: Vector2 = room.sprite.position + texture_contact * room.sprite.scale
	check(screen_origin(actor).distance_to(expected) < 1.0, "body sits on its mattress contact in projected pixels")
	check(room.sprite.z_index < actor.z_index, "sleeper renders over mattress")
	check(actor.audio_manager.trace.count("sleep.enter") == 1, "existing sleep entry cue plays once")
	var before := screen_origin(actor)
	var event := InputEventScreenTouch.new()
	event.position = before + Vector2(0, -70) * actor.scale
	event.pressed = true
	view.push_input(event, true)
	check(actor.reaction == Blob.Reaction.WAKE and not actor.asleep, "a routed poke starts the normal WAKE")
	check(actor.successful_poke_streak == 1 and activity.phase == Activity.Phase.EXIT, "sleeping poke counts once and exits")
	check(screen_origin(actor).distance_to(before) < 1.0, "wake begins at the displayed elevated position")
	previous = screen_origin(actor)
	max_step = 0.0
	for frame in range(120):
		tick(actor)
		var current := screen_origin(actor)
		max_step = maxf(max_step, current.distance_to(previous))
		previous = current
	check(max_step < 16.0 and activity.phase == Activity.Phase.NONE and is_zero_approx(activity.support), "WAKE and exit reach floor continuously")
	check(actor.audio_manager.trace.count("sleep.enter") == 1 and not actor.asleep, "nothing puts the waking blob back to sleep")

	arm_sleep(actor)
	tick(actor)
	check(wait_for_phase(actor, Activity.Phase.ENTRY, 216), "second approach reaches entry")
	for frame in range(9):
		tick(actor)
	check(not actor.touch_at(Vector2(-80, -80)) and activity.phase == Activity.Phase.ENTRY, "miss leaves entry running")
	before = screen_origin(actor)
	check(actor.touch_at(before + Vector2(0, -70) * actor.scale), "elevated entry accepts a body poke")
	check(actor.reaction != Blob.Reaction.WAKE and actor.reaction != Blob.Reaction.NONE and not actor.asleep, "interrupted entry uses an awake reaction")
	check(screen_origin(actor).distance_to(before) < 1.0, "entry interruption has no position snap")
	for frame in range(300):
		tick(actor)

	arm_sleep(actor)
	tick(actor)
	check(activity.phase == Activity.Phase.APPROACH, "bed available for another attempt")
	customization.place_furniture(STOOL)
	tick(actor)
	check(actor.asleep and activity.phase == Activity.Phase.NONE and activity.support == 0.0, "replaced bed falls back to floor sleep without a retry")
	check(actor.audio_manager.trace.count("sleep.enter") == 2, "floor fallback plays the unchanged cue once")
	var floor_origin := screen_origin(actor)
	check(actor.touch_at(floor_origin + Vector2(0, -70) * actor.scale), "floor wake accepts the same poke")
	for frame in range(120):
		tick(actor)
	customization.place_furniture(BED)
	room.item_layout = room.item_layout.duplicate(true)
	room.item_layout.approaches = [{"name": "unreachable", "offset": [9000, 0]}]
	arm_sleep(actor)
	tick(actor)
	check(actor.asleep and activity.phase == Activity.Phase.NONE, "unreachable bed falls back immediately")
	customization.place_furniture("")
	customization.place_furniture(BED)
	check(actor.touch_at(screen_origin(actor) + Vector2(0, -70) * actor.scale), "wake for timeout test")
	for frame in range(120):
		tick(actor)
	arm_sleep(actor)
	tick(actor)
	activity.trip_time = Activity.TRIP_LIMIT
	tick(actor)
	check(actor.asleep and activity.phase == Activity.Phase.NONE, "trip deadline falls back without retry")
	check(actor.touch_at(screen_origin(actor) + Vector2(0, -70) * actor.scale), "wake for sleeping removal test")
	for frame in range(120):
		tick(actor)
	arm_sleep(actor)
	tick(actor)
	check(wait_for_phase(actor, Activity.Phase.SLEEP, 216), "replaced bed can be used in the next idle period")
	var count: int = actor.audio_manager.trace.count("sleep.enter")
	customization.place_furniture("")
	check(not actor.asleep and activity.startled and activity.phase == Activity.Phase.EXIT, "removed bed immediately startles its sleeper")
	check(wait_for_phase(actor, Activity.Phase.NONE, 60) and not actor.asleep, "sleeper remains awake after settling")
	check(actor.audio_manager.trace.count("sleep.enter") == count, "removal during sleep plays no extra sleep or wake transition")
	customization.place_furniture(BED)
	motion.depth = -90.0
	actor.set_spatial_ground(Blob.SpatialMovement.project_ground(Vector2(0, motion.depth), actor.last_size))
	arm_sleep(actor)
	tick(actor)
	tick(actor)
	check(activity.phase == Activity.Phase.APPROACH and motion.walking, "another sleep approach starts")
	check(actor.touch_at(screen_origin(actor) + Vector2(0, -70) * actor.scale), "walking sleeper accepts poke")
	check(activity.phase == Activity.Phase.NONE and not motion.walking and actor.reaction != Blob.Reaction.NONE, "poke cancels approach with no stale entry")
	for frame in range(300):
		tick(actor)
	customization.place_furniture("")
	motion.elevation = 54.0
	arm_sleep(actor)
	for frame in range(30):
		tick(actor)
	check(actor.asleep and is_zero_approx(motion.elevation), "floor sleep also settles manual developer lift")
	view.free()
	await process_frame
