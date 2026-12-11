extends SceneTree

const Game := preload("res://main.tscn")
const Blob := preload("res://scripts/blob.gd")
const Activity := preload("res://scripts/customization/furniture_activity.gd")
const StockBed := "bed-demo"
const StockStool := "stool-stock-demo"
const STEP := 1.0 / 60.0
var cleanup := preload("res://tests/audio_test_cleanup.gd").new()
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: " + reason)

func mouse(view: SubViewport, point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	view.push_input(event, true)

func motion(view: SubViewport, point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	view.push_input(event, true)

func finger(view: SubViewport, point: Vector2, pressed: bool, cancelled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 2
	event.position = point
	event.pressed = pressed
	event.canceled = cancelled
	view.push_input(event, true)

func tick(actor: Node2D) -> void:
	actor.spatial.move(actor, STEP, Vector2.ZERO, 0.0)
	actor.advance(STEP)

func run() -> void:
	if not Blob.CustomizationHooks.playtest_allowed(OS.is_debug_build(), OS.get_environment("DTM_TEST_PROFILE"), OS.get_user_data_dir()):
		quit(1)
		return
	cleanup.attach(self)
	var custom := root.get_node("Customization")
	for id in custom.visible_room():
		custom.remove_room_placement(id)
	custom.grant(StockBed)
	custom.grant(StockStool)
	var view := SubViewport.new()
	view.size = Vector2i(720, 1280)
	view.handle_input_locally = true
	root.add_child(view)
	var actor := Game.instantiate()
	view.add_child(actor)
	actor.set_process(false)
	await process_frame
	actor._enable_spatial_room(true)
	var room := actor.get_node("RoomFurniture")
	room.menu.get_child(0).pressed.emit()
	check(room.arranging and room.arrange_panel.visible, "Arrange control opens dedicated editor")
	room._select_item(StockBed)
	var bed_point := Vector2(396, 1038)
	mouse(view, bed_point, true)
	check(room.preview != null and room.candidate_valid and room.pieces.is_empty(), "valid preview does not change live room")
	mouse(view, bed_point, false)
	check(room.pieces.size() == 1, "mouse commits bed")
	var bed: String = room.pieces.keys()[0]
	room._select_item(StockStool)
	var stool_point := Vector2(130, 1025)
	finger(view, stool_point, true)
	var drag := InputEventScreenDrag.new()
	drag.index = 2
	drag.position = stool_point + Vector2(9, 0)
	view.push_input(drag, true)
	check(room.preview != null and room.candidate_valid, "touch moves a valid preview")
	finger(view, drag.position, false)
	check(room.pieces.size() == 2 and room.navigation_footprints().size() == 2, "touch commits same-room stool and bed")
	var from := Vector2(-156, 270)
	var goal := Vector2(181, 270)
	var detour: PackedVector2Array = actor.spatial.navigation.route(from, goal)
	check(detour.size() > 1, "shared grid finds a detour in the two-piece layout")
	for waypoint in detour:
		check(actor.spatial.navigation.segment_clear(from, waypoint), "detour clears all pieces")
		from = waypoint
	var stool: String = room.pieces.keys().filter(func(key): return key != bed)[0]
	stool_point = room.pieces[stool].position
	var saved: Dictionary = custom.visible_room()
	mouse(view, stool_point - Vector2(0, 20), true)
	motion(view, bed_point - Vector2(0, 20))
	check(room.preview != null and not room.candidate_valid, "overlapping drop previews invalid")
	mouse(view, bed_point - Vector2(0, 20), false)
	check(custom.visible_room() == saved, "overlapping drop keeps saved layout")
	for blocked: Vector2 in [Vector2(145, 365), Vector2(145, 440), Vector2(25, 1040), Vector2(180, 1208)]:
		mouse(view, stool_point - Vector2(0, 20), true)
		motion(view, blocked - Vector2(0, 20))
		check(room.preview != null and not room.candidate_valid and room.preview.modulate.g < 0.4, "wall, seam, edge or HUD violation turns preview red")
		mouse(view, blocked - Vector2(0, 20), false)
		check(custom.visible_room() == saved, "boundary violation never commits")
	mouse(view, stool_point - Vector2(0, 20), true)
	motion(view, stool_point + Vector2(10, -20))
	var store := root.get_node("SaveStore")
	store.saving_enabled = false
	mouse(view, stool_point + Vector2(10, -20), false)
	check(custom.visible_room() == saved, "refused write keeps live and saved placements")
	store.saving_enabled = true
	finger(view, stool_point - Vector2(0, 20), true)
	finger(view, stool_point - Vector2(0, 20), false, true)
	check(room.preview == null and custom.visible_room() == saved, "cancelled touch keeps layout")
	mouse(view, stool_point - Vector2(0, 20), true)
	motion(view, Vector2(148, 720))
	check(room.preview != null and room.candidate_valid, "placement is allowed in the formerly excluded middle of the floor")
	motion(view, Vector2(140, 435))
	var far_preview: float = room.preview.scale.x
	motion(view, Vector2(140, 1110))
	var near_preview: float = room.preview.scale.x
	var preview_depth := Blob.SpatialMovement.ground_from_view(room.preview.position, actor.last_size).y
	check(near_preview / far_preview > 1.6 and is_equal_approx(near_preview / 1.188, actor.spatial.room_scale(preview_depth, actor.last_size)),
		"the same depth scale updates the preview during the drag")
	check(room.pieces[stool].position == stool_point, "drag scaling leaves the committed geometry unchanged")
	var cancel := InputEventKey.new()
	cancel.keycode = KEY_ESCAPE
	cancel.pressed = true
	view.push_input(cancel, true)
	check(room.preview == null and custom.visible_room() == saved, "cancelled preview leaves the layout unchanged")
	check(room.room_geometry != null and room.placement_area(Vector2(view.size)).position.y > 430.0,
		"room geometry and editor use the same wall and floor boundary")
	var floor_area: Rect2 = room.placement_area(Vector2(view.size))
	var spatial_floor: Rect2 = actor.spatial.bounds(actor.last_size)
	check(Blob.SpatialMovement.project_ground(spatial_floor.position, actor.last_size).is_equal_approx(floor_area.position)
		and Blob.SpatialMovement.project_ground(spatial_floor.end, actor.last_size).is_equal_approx(floor_area.end),
		"navigation reaches all four visible floor edges")
	move_piece(view, room, stool, Vector2(360, floor_area.position.y + 18.0))
	check(room.pieces[stool].valid, "stool can stand directly against the back wall in front of the reserved window")
	var old_floor: Vector2 = actor.spatial.ground_point(actor)
	move_piece(view, room, stool, actor.anchor)
	var relocated: Vector2 = actor.spatial.ground_point(actor)
	check(actor.spatial.navigation.segment_clear(relocated, relocated), "placing beneath the standing blob moves it to clear floor")
	check(absf(old_floor.distance_to(relocated) - 27.05) < 0.2 and actor.successful_poke_streak == 0, "relocation uses the nearest clear edge without a poke")
	move_piece(view, room, stool, stool_point)
	var normalized_stool: Vector2 = stool_point / Vector2(view.size)
	room.room_layout.items[StockStool].surface = "wall"
	check(custom.save_room_placement(stool, StockStool, Vector2(0.18, 0.27)) == 0, "set a test wall decoration")
	tick(actor)
	check(room.pieces[stool].valid and room.pieces[stool].z_index < room.pieces[bed].z_index
		and room.pieces[stool].z_index < actor.z_index and room.navigation_footprints().size() == 1,
		"wall decoration draws behind floor objects and never blocks the floor")
	room.room_layout.items[StockStool].erase("surface")
	check(custom.save_room_placement(stool, StockStool, normalized_stool) == 0, "restore stock floor piece")
	actor.spatial.depth = 0.0
	actor.set_spatial_ground(Blob.SpatialMovement.project_ground(Vector2.ZERO, actor.last_size))
	actor._update_pose()
	saved = custom.visible_room()
	var actor_screen: Vector2 = actor.get_global_transform_with_canvas() * (actor.body_position + Vector2(0, -70))
	mouse(view, actor_screen, true)
	mouse(view, actor_screen, false)
	finger(view, actor_screen, true)
	finger(view, actor_screen, false)
	check(actor.successful_poke_streak == 0 and actor.annoyance == 0.0 and actor.reaction == 0, "arrangement absorbs mouse and touch pokes")
	view.size = Vector2i(2276, 1280)
	await process_frame
	actor._resize()
	check(custom.visible_room() == saved and room.pieces.size() == 2, "orientation reprojects both placements without a save change")
	check(room.pieces[bed].position.is_equal_approx(Vector2(saved[bed].anchor[0], saved[bed].anchor[1]) * Vector2(view.size)), "bed anchor projects in landscape")
	view.size = Vector2i(720, 1280)
	await process_frame
	actor._resize()
	room._finish_arrange()
	actor.idle_time = Blob.SLEEP_AFTER - STEP * 0.5
	actor.next_idle_at = Blob.SLEEP_AFTER
	tick(actor)
	check(actor.spatial.activity.phase == Activity.Phase.APPROACH and actor.spatial.activity.id == bed, "sleep approach tracks a particular placement")
	room._enter_arrange()
	var new_bed := Vector2(408, 1044)
	move_piece(view, room, bed, new_bed)
	room._finish_arrange()
	tick(actor)
	check(actor.spatial.activity.phase == Activity.Phase.APPROACH and actor.spatial.activity.id == bed, "moving the approached bed replans to the same placement")
	for frame in range(216):
		tick(actor)
		if actor.asleep:
			break
	check(actor.asleep and actor.spatial.activity.phase == Activity.Phase.SLEEP, "replanned approach reaches mattress")
	var resting_time: float = actor.idle_time
	var occupied_layout: Dictionary = custom.visible_room()
	for dimensions: Vector2i in [Vector2i(2276, 1280), Vector2i(720, 1280)]:
		view.size = dimensions
		await process_frame
		actor._resize()
		var target: Dictionary = room.sleep_target(actor.spatial, actor.spatial.activity.anchor_name, bed)
		check(actor.asleep and actor.spatial.activity.docked_id() == bed and not target.is_empty(),
			"resizing keeps the sleeping blob attached to the same arranged bed")
		if not target.is_empty():
			var contact := Blob.SpatialMovement.project_ground(target.mattress, actor.last_size)
			contact.y -= target.height * actor.spatial.room_scale(target.mattress.y, actor.last_size)
			check((actor.get_global_transform_with_canvas() * actor.body_position).distance_to(contact) < 1.0,
				"sleeping body meets the reprojected mattress on the first frame")
		check(actor.idle_time == resting_time and custom.visible_room() == occupied_layout,
			"resizing preserves the sleep clock and saved layout")
		tick(actor)
		check(actor.asleep and actor.spatial.activity.docked_id() == bed, "sleep remains attached on the next frame")
		resting_time = actor.idle_time
	check_startle(view, actor, room, bed, new_bed + Vector2(18, 0))
	arm_sleep(actor)
	check(wait_for_sleep(actor), "sleeps again after short move")
	check_startle(view, actor, room, bed, Vector2(498, 1098))
	arm_sleep(actor)
	check(wait_for_sleep(actor), "sleeps again after long move")
	check_startle(view, actor, room, bed, Vector2.ZERO, true)
	actor.spatial.depth = 0.0
	actor.set_spatial_ground(Blob.SpatialMovement.project_ground(Vector2.ZERO, actor.last_size))
	actor._update_pose()
	actor.spatial.sync_display(actor)
	room._enter_arrange()
	room._select_item(StockBed)
	mouse(view, new_bed, true)
	mouse(view, new_bed, false)
	var beds: Array = room.pieces.keys().filter(func(key): return key != stool)
	check(beds.size() == 1, "restores the bed for entry interruption")
	if beds.is_empty():
		view.free()
		await cleanup.finish(self, 1)
		return
	bed = beds[0]
	room._finish_arrange()
	actor.idle_time = Blob.SLEEP_AFTER - STEP * 0.5
	actor.next_idle_at = Blob.SLEEP_AFTER
	for frame in range(216):
		tick(actor)
		if actor.spatial.activity.phase == Activity.Phase.ENTRY:
			break
	for frame in range(5):
		tick(actor)
	var support: float = actor.spatial.activity.support
	check(support > 0.0 and actor.spatial.activity.phase == Activity.Phase.ENTRY, "entry is elevated before the edit")
	room._enter_arrange()
	move_piece(view, room, bed, Vector2(498, 1098))
	room._finish_arrange()
	check(actor.spatial.activity.phase == Activity.Phase.EXIT and actor.spatial.activity.support == support, "moving during entry settles from current height")
	for frame in range(60):
		tick(actor)
	var floor_hit: Vector2 = actor.get_global_transform_with_canvas() * (actor.body_position + Vector2(0, -70))
	check(actor.touch_at(floor_hit), "normal poke begins a fresh idle window")
	for frame in range(125):
		tick(actor)
	room._enter_arrange()
	move_piece(view, room, bed, Vector2(408, 1130))
	room._finish_arrange()
	arm_sleep(actor)
	check(wait_for_sleep(actor), "bed works at a depth beyond the former walking limit")
	check(actor.spatial.activity.landing.y > (0.8 - Blob.RoomFloor.BASELINE_FRACTION) * actor.spatial.ROOM_HEIGHT,
		"sleep approach uses a floor anchor beyond the old depth limit")
	await check_furnished_edge(view, actor, room, bed)
	view.free()
	await process_frame
	preload("res://tests/save_test_cleanup.gd").discard(self)
	await cleanup.finish(self, 1 if failures else 0)

func arm_sleep(actor: Node2D) -> void:
	actor.idle_time = Blob.SLEEP_AFTER - STEP * 0.5
	actor.active_idle = Blob.SpecialIdle.NONE
	actor.next_idle_at = Blob.SLEEP_AFTER

func wait_for_sleep(actor: Node2D) -> bool:
	for frame in range(216):
		tick(actor)
		if actor.asleep:
			return actor.spatial.activity.phase == Activity.Phase.SLEEP
	return false

func check_startle(view: SubViewport, actor: Node2D, room: Node, bed: String, goal: Vector2, remove := false) -> void:
	var old_floor: Vector2 = actor.spatial.ground_point(actor)
	var before: Vector2 = actor.get_global_transform_with_canvas() * actor.body_position
	var support: float = actor.spatial.activity.support
	room._enter_arrange()
	if remove:
		room.selected = bed
		room._remove_selected()
	else:
		move_piece(view, room, bed, goal)
	var after: Vector2 = actor.get_global_transform_with_canvas() * actor.body_position
	check(not actor.asleep and actor.spatial.activity.startled and actor.eye_open > 1.2, "occupied edit opens eyes immediately")
	check(before.distance_to(after) < 1.0 and actor.spatial.activity.support == support, "occupied edit preserves initial pose location")
	var peak := support
	for frame in range(40):
		actor._process(STEP)
		peak = maxf(peak, actor.spatial.activity.support)
	check(peak > support and not actor.spatial.activity.startled, "brief hop plays while Arrange is still open")
	check(actor.spatial.ground_point(actor).is_equal_approx(old_floor) and actor.spatial.activity.offset.is_zero_approx(),
		"settles at old landing without following edited bed")
	check(actor.annoyance == 0.0 and actor.successful_poke_streak == 0 and actor.idle_time == 0.0, "editing wakes without simulating a poke")
	room._finish_arrange()

## The widest reactions at the walking band's edge, with a bed just inward of the blob: the push that keeps
## the pose in the window must stop at the bed's clearance, and the bed must stay reachable.
func check_furnished_edge(view: SubViewport, actor: Node2D, room: Node, bed: String) -> void:
	var spatial = actor.spatial
	var size: Vector2 = actor.last_size
	var footprint: Rect2 = room._footprint(room.pieces[bed], size)
	var depth: float = footprint.get_center().y
	var edge: float = spatial.visible_limit(depth, size)
	var solid_end: float = footprint.end.x + spatial.navigation.CLEARANCE
	room._enter_arrange()
	move_piece(view, room, bed, room.pieces[bed].position + Vector2(edge - 2.0 - solid_end, 0.0))
	room._finish_arrange()
	footprint = room._footprint(room.pieces[bed], size)
	solid_end = footprint.end.x + spatial.navigation.CLEARANCE
	for frame in range(60):
		tick(actor)
	actor.wake_from_furniture_edit()
	spatial.activity.reset()
	spatial.elevation = 0.0
	spatial.lowering = false
	spatial.depth = depth
	actor.set_spatial_ground(Blob.SpatialMovement.project_ground(Vector2(edge, depth), size))
	var before: Dictionary = spatial.shortest_approach(actor, true, bed)
	var reachable := not before.is_empty()
	check(reachable and edge - solid_end > 0.0 and edge - solid_end < 3.0,
		"a bed sits just inward of the band edge and is reachable: gap %.1f" % (edge - solid_end))
	for which: int in [Blob.Reaction.PUFFER_HUFF, Blob.Reaction.FLATTEN]:
		spatial.depth = depth
		actor.set_spatial_ground(Blob.SpatialMovement.project_ground(Vector2(edge, depth), size))
		actor._update_pose()
		spatial.sync_display(actor)
		actor.begin_reaction(which, actor.get_global_transform_with_canvas() * actor.body_position)
		var inside := 0
		var nearest := INF
		for frame in range(180):
			tick(actor)
			var ground: Vector2 = spatial.ground_point(actor)
			nearest = minf(nearest, ground.x - solid_end)
			if not spatial.navigation.segment_clear(ground, ground):
				inside += 1
			if actor.reaction == Blob.Reaction.NONE:
				break
		check(actor.reaction == Blob.Reaction.NONE and inside == 0 and nearest >= -0.01,
			"reaction %d at a furnished edge never pushes into the bed: %d frames inside, closest %.2f" % [which, inside, nearest])
	var after: Dictionary = spatial.shortest_approach(actor, true, bed)
	var limit: float = Activity.TRIP_LIMIT * spatial.WALK_SPEED - Activity.ENTRY_TIME * spatial.WALK_SPEED
	check(not after.is_empty() and absf(after.get("distance", INF) - before.get("distance", 0.0)) <= 3.0
		and (after.get("distance", INF) <= limit) == (before.get("distance", INF) <= limit),
		"the bed stays reachable on the same route after the widest reactions: %.1f -> %.1f" % [
			before.get("distance", INF), after.get("distance", INF)])
	actor.idle_time = 0.0
	actor.next_idle_at = 1000.0
	spatial.request_approach(actor)
	for frame in range(900):
		tick(actor)
		if spatial.status == "At furniture anchor":
			break
	check(spatial.status == "At furniture anchor", "it then walks to furniture from that edge: " + spatial.status)

func move_piece(view: SubViewport, room: Node, key: String, goal: Vector2) -> void:
	var grab := Vector2(0, -28)
	mouse(view, room.pieces[key].position + grab, true)
	motion(view, goal + grab)
	check(room.preview != null and room.candidate_valid, "selected piece previews a valid move")
	mouse(view, goal + grab, false)
	check(room.pieces[key].position.distance_to(goal) < 0.2, "move commits the same stable piece")
