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
	actor._enable_spatial_playtest()
	var room := actor.get_node("RoomFurniture")
	room.menu.get_child(0).pressed.emit()
	check(room.arranging and room.arrange_panel.visible, "Arrange control opens dedicated editor")
	room._select_item(StockBed)
	var bed_point := Vector2(396, 922)
	mouse(view, bed_point, true)
	check(room.preview != null and room.candidate_valid and room.pieces.is_empty(), "valid preview does not change live room")
	mouse(view, bed_point, false)
	check(room.pieces.size() == 1, "mouse commits bed")
	var bed: String = room.pieces.keys()[0]
	room._select_item(StockStool)
	var stool_point := Vector2(130, 972)
	finger(view, stool_point, true)
	var drag := InputEventScreenDrag.new()
	drag.index = 2
	drag.position = stool_point + Vector2(9, 0)
	view.push_input(drag, true)
	check(room.preview != null and room.candidate_valid, "touch moves a valid preview")
	finger(view, drag.position, false)
	check(room.pieces.size() == 2 and room.navigation_footprints().size() == 2, "touch commits same-room stool and bed")
	var from := Vector2(0, 0)
	var goal := Vector2(0, 270)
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
	var actor_screen: Vector2 = actor.get_global_transform_with_canvas() * (actor.body_position + Vector2(0, -70))
	mouse(view, actor_screen, true)
	mouse(view, actor_screen, false)
	finger(view, actor_screen, true)
	finger(view, actor_screen, false)
	check(actor.successful_poke_streak == 0 and actor.annoyance == 0.0 and actor.reaction == 0, "arrangement absorbs mouse and touch pokes")
	view.size = Vector2i(1280, 720)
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
	var new_bed := Vector2(432, 966)
	move_piece(view, room, bed, new_bed)
	room._finish_arrange()
	tick(actor)
	check(actor.spatial.activity.phase == Activity.Phase.APPROACH and actor.spatial.activity.id == bed, "moving the approached bed replans to the same placement")
	for frame in range(216):
		tick(actor)
		if actor.asleep:
			break
	check(actor.asleep and actor.spatial.activity.phase == Activity.Phase.SLEEP, "replanned approach reaches mattress")
	room._enter_arrange()
	move_piece(view, room, bed, Vector2(499, 575))
	room._finish_arrange()
	var support: float = actor.spatial.activity.support
	tick(actor)
	check(actor.asleep and actor.spatial.activity.phase == Activity.Phase.EXIT and actor.spatial.activity.support == support, "moving occupied bed starts exit from the prior height")
	for frame in range(60):
		tick(actor)
	check(actor.asleep and is_zero_approx(actor.spatial.activity.support), "occupied move keeps sleeper continuous to the floor")
	var poke: Vector2 = actor.get_global_transform_with_canvas() * (actor.body_position + Vector2(0, -70))
	check(actor.touch_at(poke), "wake from existing floor position")
	for frame in range(120):
		tick(actor)
	room._enter_arrange()
	move_piece(view, room, bed, new_bed)
	room._finish_arrange()
	actor.idle_time = Blob.SLEEP_AFTER - STEP * 0.5
	actor.next_idle_at = Blob.SLEEP_AFTER
	for frame in range(216):
		tick(actor)
		if actor.spatial.activity.phase == Activity.Phase.ENTRY:
			break
	for frame in range(5):
		tick(actor)
	support = actor.spatial.activity.support
	check(support > 0.0 and actor.spatial.activity.phase == Activity.Phase.ENTRY, "entry is elevated before the edit")
	room._enter_arrange()
	move_piece(view, room, bed, Vector2(499, 575))
	room._finish_arrange()
	tick(actor)
	check(actor.spatial.activity.phase == Activity.Phase.EXIT and actor.spatial.activity.support == support, "moving during entry settles from current height")
	view.free()
	await process_frame
	await cleanup.finish(self, 1 if failures else 0)

func move_piece(view: SubViewport, room: Node, key: String, goal: Vector2) -> void:
	var grab := Vector2(0, -28)
	mouse(view, room.pieces[key].position + grab, true)
	motion(view, goal + grab)
	check(room.preview != null and room.candidate_valid, "selected piece previews a valid move")
	mouse(view, goal + grab, false)
	check(room.pieces[key].position.distance_to(goal) < 0.2, "move commits the same stable piece")
