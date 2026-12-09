extends SceneTree

const Game := preload("res://main.tscn")
const Blob := preload("res://scripts/blob.gd")
const Spatial := preload("res://scripts/spatial_movement.gd")
const Customization := preload("res://scripts/customization/customization.gd")
const STOOL := "stool-stock-demo"
const STEP := 1.0 / 60.0
var failures := 0
var audio_cleanup := preload("res://tests/audio_test_cleanup.gd").new()

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: " + message)

func poke(view: SubViewport, actor: Node2D, touch: bool) -> void:
	var point: Vector2 = actor.get_global_transform_with_canvas() * (actor.body_position + Vector2(0, -70))
	if touch:
		var event := InputEventScreenTouch.new()
		event.position = point
		event.pressed = true
		view.push_input(event, true)
	else:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = true
		view.push_input(event, true)

func press(view: SubViewport, key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	view.push_input(event, true)

func run() -> void:
	if not Customization.playtest_allowed(OS.is_debug_build(), OS.get_environment("DTM_TEST_PROFILE"), OS.get_user_data_dir()):
		check(false, "spatial suite requires isolated debug profile")
		quit(1)
		return
	var customization := root.get_node("Customization")
	audio_cleanup.attach(self)
	check(customization.grant(STOOL) == 0, "grant stock stool")
	check(customization.grant("hat-stock-demo") == 0 and customization.equip("hat-stock-demo") == 0, "equip stock hat")
	for dimensions in [Vector2i(432, 768), Vector2i(1280, 720)]:
		for authored in [true, false]:
			await exercise(customization, dimensions, authored)
	await audio_cleanup.finish(self, 1 if failures else 0)

func exercise(customization: Node, dimensions: Vector2i, authored: bool) -> void:
	var view := SubViewport.new()
	view.size = dimensions
	view.handle_input_locally = true
	root.add_child(view)
	var actor := Game.instantiate()
	actor.use_adobe_idle = authored
	actor.use_adobe_reactions = authored
	view.add_child(actor)
	actor.set_process(false)
	await process_frame
	check(actor.spatial == null, "normal debug session has no spatial controls")
	actor._enable_spatial_playtest()
	var motion: Spatial = actor.spatial
	var room := actor.get_node("RoomFurniture")
	check(actor.scale == Vector2.ONE and not motion.perspective, "orthographic default")
	check(actor.attachments != null, "wardrobe stays equipped")
	check(Spatial.project_ground(Vector2.ZERO, actor.last_size).is_equal_approx(actor.anchor), "original baseline")
	customization.place_furniture("")
	motion.request_approach(actor)
	check(motion.target_id.is_empty(), "empty room has no target")
	check(customization.place_furniture(STOOL) == 0, "place stock stool")
	actor.advance(STEP)
	check(room.sprite.visible and room.sprite.z_index > 0, "stool draws in front at original depth")
	motion.move(actor, 1.0, Vector2(0, 1), 0.0)
	actor.advance(STEP)
	check(room.sprite.z_index < 0, "near-side movement brings blob in front of stool")
	var on_floor: Vector2 = actor.anchor
	motion.move(actor, 0.3, Vector2.ZERO, 1.0)
	actor.advance(STEP)
	check(actor.anchor == on_floor and motion.elevation > 0.0 and room.sprite.z_index < 0, "lift leaves ground order fixed")
	var high_origin: Vector2 = actor.get_global_transform_with_canvas() * actor.body_position
	check(high_origin.y < on_floor.y, "lift projects upward")
	var fixed_anchor: Dictionary = room.spatial_approach()
	press(view, KEY_P)
	actor.advance(STEP)
	check(actor.scale.x > 1.0, "optional scale extends to actor and hit transform")
	check(room.spatial_approach().point == fixed_anchor.point, "perspective leaves the furniture approach anchor fixed")
	poke(view, actor, not authored)
	check(actor.successful_poke_streak == 1, "projected body receives exactly one accepted hit")
	check(motion.lowering, "accepted hit settles lifted actor")
	for tick in range(240):
		motion.move(actor, STEP, Vector2.ZERO, 0.0)
		actor.advance(STEP)
	check(is_zero_approx(motion.elevation) and not motion.lowering, "continuous lift settles")
	var approach: Dictionary = room.spatial_approach()
	press(view, KEY_F)
	check(not motion.target_id.is_empty(), "stock approach accepted")
	for tick in range(300):
		motion.move(actor, STEP, Vector2.ZERO, 0.0)
		actor.advance(STEP)
	check(actor.anchor.is_equal_approx(Spatial.project_ground(approach.point, actor.last_size)), "arrived at configured furniture anchor")
	check(actor.reaction == Blob.Reaction.NONE, "approach starts no furniture activity")
	check(actor.contains_touch(actor.get_global_transform_with_canvas() * (actor.body_position + Vector2(0, -70))), "arrived pose remains touchable")
	# A second authored offset uses the same movement path.
	room.item_layout = room.item_layout.duplicate(true)
	room.item_layout.approach_anchor = [126, -36]
	var alternate: Dictionary = room.spatial_approach()
	motion.request_approach(actor)
	for tick in range(90):
		motion.move(actor, STEP, Vector2.ZERO, 0.0)
		actor.advance(STEP)
	check(actor.anchor.is_equal_approx(Spatial.project_ground(alternate.point, actor.last_size)), "second anchor uses the same mover")
	room.item_layout.approach_anchor = [9000, 0]
	motion.request_approach(actor)
	check(motion.target_id.is_empty(), "unreachable anchor rejected")
	room.item_layout.approach_anchor = [108, 0]
	motion.request_approach(actor)
	customization.place_furniture("")
	var start: Vector2 = actor.anchor
	motion.move(actor, STEP, Vector2.ZERO, 0.0)
	check(motion.target_id.is_empty() and actor.anchor == start, "removed target cancels before travel")
	customization.place_furniture(STOOL)
	motion.request_approach(actor)
	actor.advance(STEP)
	poke(view, actor, authored)
	check(motion.target_id.is_empty() and actor.reaction != Blob.Reaction.NONE, "accepted poke cancels approach and starts a normal reaction")
	var depth: float = motion.depth
	motion.move(actor, STEP, Vector2(0, -1), 0.0)
	actor.advance(STEP)
	check(motion.depth == depth, "manual travel respects reaction ownership")
	view.size = Vector2i(274, 540)
	actor._resize()
	check(is_zero_approx(motion.depth) and actor.anchor.is_equal_approx(Spatial.project_ground(Vector2.ZERO, actor.last_size)), "resize safely returns to baseline")
	check(customization.visible_placement() == STOOL and customization.visible().has("head"), "spatial state leaves saved placement and equipment intact")
	view.free()
	await process_frame
