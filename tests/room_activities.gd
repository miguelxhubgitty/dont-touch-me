extends "res://tests/discovery.gd"
## Reading and zoomies in the ordinary player room (plans/room-activities.md).
## Modes: player-activities (portrait) and player-activities-landscape use the ordinary player profile
## (Windows); "activities" runs the same mechanics with the combined playtest flags on any platform,
## where the two Handbook entries stay hidden as before. DTM_ACTIVITY_FRAMES=<dir> also
## saves numbered frames of each activity for the rendered previews (needs a real renderer).
## A "-procedural" suffix on any mode runs the same checks on the procedural fallback renderer.
## DTM_ACTIVITY_SOUND=1 plays the game's sound (run with a real audio driver) and lists what played.
const Activities := preload("res://scripts/room_activities.gd")
const Kind := Activities.Kind
const APhase := Activities.Phase
const STOOL := "stool-stock-demo"
const TABLE := "side-table"

var room
var motion
var acts
var frames_dir := ""
var frame_index := 0
var focus_losses := 0
var player := true

func run() -> void:
	var mode := OS.get_cmdline_user_args()[0]
	if not is_isolated_profile(mode):
		printerr("FAIL: activity tests need an isolated player profile")
		quit(1)
		return
	audio_cleanup.attach(self)
	store = root.get_node("SaveStore")
	items = root.get_node("Customization")
	frames_dir = OS.get_environment("DTM_ACTIVITY_FRAMES")
	if not frames_dir.is_empty():
		# Capturing frames needs a real window, which takes part in OS focus. Losing focus correctly
		# leaves the room unwatched (activities end and none start), so keep the window out of it.
		root.unfocusable = true
	player = mode.begins_with("player")
	var procedural := mode.ends_with("-procedural")
	var shape := mode.trim_suffix("-procedural")
	view = SubViewport.new()
	view.size = Vector2i(720, 1280) if shape == "player-activities" else (Vector2i(2276, 1280) if player else Vector2i(1280, 720))
	if not frames_dir.is_empty() or not OS.get_environment("DTM_PLAYER_SCREENSHOTS").is_empty():
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.handle_input_locally = true
	root.add_child(view)
	actor = Game.instantiate()
	if procedural:
		actor.use_adobe_idle = false
		actor.use_adobe_reactions = false
	view.add_child(actor)
	actor.set_process(false)
	actor.rng.seed = 9
	actor.idle_rng.seed = 18
	book = actor.discovery
	await layout()
	if actor.spatial == null or actor.companion == null or book == null or book.m3 == null:
		check(false, "the player room enables spatial movement, the companion and the Handbook")
		await audio_cleanup.finish(self, 1)
		return
	check(actor.use_adobe_idle != procedural, "the requested renderer is in use")
	if not OS.get_environment("DTM_ACTIVITY_SOUND").is_empty():
		actor.audio_manager.muted = false
		actor.audio_manager.set_focused(true)
		actor.audio_manager.event_played.connect(func(event_name: String) -> void:
			var during := "none"
			if actor.spatial.activities.active():
				during = Activities.Phase.keys()[actor.spatial.activities.phase]
			print("SOUND %s during %s" % [event_name, during]))
	motion = actor.spatial
	acts = motion.activities
	room = actor.get_node("RoomFurniture")
	motion.wander_rng.seed = 18
	acts.rng.seed = int(OS.get_environment("DTM_ACTIVITY_SEED")) if not OS.get_environment("DTM_ACTIVITY_SEED").is_empty() else 27
	actor.companion.rest.rng.seed = 9
	if book.store_open():
		await tap(book.m3.skip, true)
	if items.count(STOOL) == 0:
		check(items.grant(STOOL) == 0, "a stool for the reading spot")
	check(items.grant(TABLE) == 0, "a side table for the reading spot")
	await reading(mode)
	await zoomies(mode)
	await interruptions()
	choice_rules()
	await zoomies_held_view()
	handbook()
	print("Room activities (%s): %d failure(s)" % [mode, failures])
	await audio_cleanup.finish(self, 1 if failures else 0)

## Puts the blob in the quiet state that may start an activity: awake, rested, no idle, wander finished.
func ready_quiet(exclude: Kind) -> void:
	actor.companion.interrupt()
	actor.companion.rest.awake_seconds = 54.0
	actor.companion.rest.wake_remaining = 0.0
	actor.annoyance = 0.0
	actor.active_idle = Blob.SpecialIdle.NONE
	actor.next_idle_at = actor.idle_time + 60.0
	motion.wander = motion.Wander.REST
	acts.last_kind = exclude
	acts.next_at = acts.clock

func place_only(item: String, point := Vector2.INF) -> void:
	for key: String in items.visible_room():
		items.remove_room_placement(key)
	if not item.is_empty():
		check(items.place_furniture(item) == 0, "placed " + item)
	await layout()
	if point != Vector2.INF:
		point = motion.keep_visible(point, actor.last_size) # Where the blob's own walking can stand.
		motion.depth = point.y
		actor.set_spatial_ground(motion.project_ground(point, actor.last_size))
	motion.refresh_navigation(actor.last_size)

func rest_alpha(key: String) -> float:
	var piece = room.pieces.get(key)
	return piece.book.alpha if piece != null and piece.book != null else -1.0

## A real window can still lose OS focus (another window, or a parallel run). The game then
## treats the room as unwatched and resumes the actor's own processing on focus in; the test
## restores its own clock-driven state instead and reports the loss.
func tick(count: int) -> void:
	if not frames_dir.is_empty() and not book.focused:
		focus_losses += 1
		print("NOTE the preview window lost focus (%d); restoring the test's focus state" % focus_losses)
		book.focused = true
		actor.set_process(false)
	super(count)

func save_frame(prefix: String) -> void:
	if frames_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image: Image = view.get_texture().get_image()
	check(image.save_png(frames_dir.path_join("%s-%04d.png" % [prefix, frame_index])) == OK, "saved a preview frame")
	frame_index += 1

## Ticks while the activity runs, optionally saving every third frame for previews.
func run_activity(prefix: String, limit: int, each: Callable = Callable()) -> void:
	frame_index = 0
	for frame in range(limit):
		tick(1)
		if each.is_valid():
			each.call()
		if not frames_dir.is_empty() and frame % 3 == 0:
			await save_frame(prefix)
		if not acts.active():
			break

func reading(mode: String) -> void:
	await place_only(STOOL)
	var stool_key: String = items.visible_room().keys()[0]
	var spots: Array = room.reading_spots()
	check(spots.size() >= 1 and room.pieces[stool_key].book != null and is_equal_approx(rest_alpha(stool_key), 1.0),
		"a placed stool shows a resting book and offers a reading spot: %d spots" % spots.size())
	var start: Vector2 = spots[0].point + Vector2(-171.0 * spots[0].side, 63.0)
	await place_only(STOOL, start)
	stool_key = items.visible_room().keys()[0]
	ready_quiet(Kind.ZOOM)
	tick(1)
	check(acts.kind == Kind.READ and acts.phase == APhase.APPROACH, "a quiet blob chooses to read when zoomies just ran")
	var phases := {}
	var seen := {"alpha": 1.0, "idle": false, "turned": false}
	var gazes := []
	await run_activity(mode + "-reading", 900, func():
		phases[acts.phase] = true
		seen.alpha = minf(seen.alpha, rest_alpha(stool_key))
		seen.idle = seen.idle or actor.active_idle != Blob.SpecialIdle.NONE
		seen.turned = seen.turned or acts.page_turn() >= 0.0
		if acts.phase == APhase.READ:
			gazes.append(actor.gaze))
	var lowest_alpha: float = seen.alpha
	var idle_started: bool = seen.idle
	var turned: bool = seen.turned
	check(not acts.active() and phases.has(APhase.APPROACH) and phases.has(APhase.REACH) and phases.has(APhase.READ)
		and phases.has(APhase.RETURN), "reading walks over, reaches, reads and returns: %s" % [phases.keys()])

	check(lowest_alpha <= 0.0 and is_equal_approx(rest_alpha(stool_key), 1.0),
		"the book leaves the stool while held and is back afterwards")
	check(turned and not idle_started and gazes.size() > 0 and gazes.all(func(g): return g.y > 0.0),
		"it reads with lowered eyes, turns a page and plays no idle meanwhile: turned=%s idle=%s gazes=%d lowest=%s" % [
			turned, idle_started, gazes.size(), gazes.reduce(func(a, g): return minf(a, g.y), INF)])
	check(book.receipts.has(book.READING) == player, "seeing a whole reading records A Good Book in the player room")
	check(acts.next_at - acts.clock >= Activities.PAUSE.x - 0.01, "a shared pause follows: %.1f s" % (acts.next_at - acts.clock))

func zoomies(mode: String) -> void:
	await place_only(STOOL, Vector2(0.0, 300.0))
	ready_quiet(Kind.READ)
	tick(1)
	check(acts.kind == Kind.ZOOM and acts.phase == APhase.WIND_UP, "after reading, a quiet blob can get the zoomies")
	var phases := {}
	var seen := {"inside": 0, "outside": 0, "fastest": 0.0, "last": motion.ground_point(actor)}
	var area: Rect2 = motion.bounds(actor.last_size).grow(0.5)
	await run_activity(mode + "-zoomies", 900, func():
		phases[acts.phase] = true
		var ground: Vector2 = motion.ground_point(actor)
		seen.fastest = maxf(seen.fastest, ground.distance_to(seen.last) / DT)
		seen.last = ground
		if not motion.navigation.segment_clear(ground, ground):
			seen.inside += 1
		if not area.has_point(ground):
			seen.outside += 1
		var half: float = motion.pose_half_width(actor, actor.scale.x)
		if actor.body_position.x - half < 0.0 or actor.body_position.x + half > actor.last_size.x:
			seen.pushed = seen.get("pushed", 0) + 1)
	var inside: int = seen.inside
	var outside: int = seen.outside
	var fastest: float = seen.fastest
	check(not acts.active() and phases.has(APhase.DASH) and phases.has(APhase.LAND) and phases.has(APhase.PANT),
		"zoomies wind up, dash, land and pant: %s" % [phases.keys()])
	check(fastest > motion.WALK_SPEED and fastest <= Activities.ZOOM_SPEED + 1.0, "the dash outruns walking: %.0f/s" % fastest)
	check(inside == 0 and outside == 0, "zoomies stay on the floor and out of furniture: %d inside, %d outside" % [inside, outside])
	check(seen.get("pushed", 0) == 0, "the dash pose stays whole without the anti-clipping push")
	check(book.receipts.has(book.ZOOMIES) == player, "seeing zoomies through records Zoomies in the player room")

func interruptions() -> void:
	# A poke while reading: the normal reaction plays and the book is back on the stool at once.
	await place_only(STOOL)
	var spot: Dictionary = room.reading_spots()[0]
	await place_only(STOOL, spot.point + Vector2(-90.0 * spot.side, 45.0))
	var stool_key: String = items.visible_room().keys()[0]
	ready_quiet(Kind.ZOOM)
	check(wait_for(func(): return acts.phase == APhase.READ, 900), "reading starts again later")
	poke()
	tick(1)
	check(not acts.active() and actor.reaction != Blob.Reaction.NONE and is_equal_approx(rest_alpha(stool_key), 1.0),
		"a poke ends reading at once, plays the reaction and returns the book")
	tick(240)
	# Opening Arrange ends it the same way, and nothing starts until Done.
	ready_quiet(Kind.ZOOM)
	check(wait_for(func(): return acts.phase == APhase.READ, 900), "reading starts before Arrange opens")
	room._enter_arrange()
	tick(1)
	check(room.arranging and not acts.active() and is_equal_approx(rest_alpha(stool_key), 1.0),
		"opening Arrange ends reading at once and returns the book")
	ready_quiet(Kind.ZOOM)
	tick(180)
	check(not acts.active(), "no activity starts while Arrange is open")
	room._finish_arrange()
	tick(1)
	ready_quiet(Kind.ZOOM)
	check(wait_for(func(): return acts.phase == APhase.READ, 900), "reading resumes after Arrange closes")
	# Moving the furniture away ends it.
	ready_quiet(Kind.ZOOM)
	check(wait_for(func(): return acts.phase == APhase.READ, 900), "reading starts before the stool is removed")
	items.remove_room_placement(stool_key)
	await layout()
	tick(1)
	check(not acts.active(), "removing the stool ends reading")
	# Opening a menu ends zoomies (the room is no longer visible).
	await place_only("", Vector2(0.0, 300.0))
	ready_quiet(Kind.READ)
	check(wait_for(func(): return acts.phase == APhase.DASH, 120), "zoomies start in an empty room")
	await tap(dock("Handbook"), true)
	tick(1)
	check(not acts.active(), "opening the Handbook ends zoomies")
	await tap(dock("Handbook"), true)
	ready_quiet(Kind.READ)
	check(wait_for(func(): return acts.phase == APhase.DASH, 120), "zoomies start before Arrange opens")
	room._enter_arrange()
	tick(1)
	check(room.arranging and not acts.active(), "opening Arrange ends zoomies at once")
	room._finish_arrange()
	# A player approach (relationship hold) ends it too.
	ready_quiet(Kind.READ)
	check(wait_for(func(): return acts.active(), 60), "zoomies start again")
	actor.relationship.phase = actor.relationship.Phase.MOVE
	tick(1)
	check(not acts.active(), "an approach takes priority over an activity")
	actor.relationship.phase = actor.relationship.Phase.ROOM

## At a held close view the blob's own walking stays inside it (SpatialMovement.view_step). Zoomies are
## planned only through points it can reach there, and they record only when the dash really ran
## (Codex review of #107: a held view once let a dash of a few units record Zoomies).
func zoomies_held_view() -> void:
	await place_only("", Vector2.ZERO)
	ready_quiet(Kind.READ)
	actor.next_idle_at = actor.idle_time + 1000.0
	acts.next_at = acts.clock + 1000.0
	var relation = actor.relationship
	for press in range(4):
		if relation.camera_level >= 2:
			break
		await tap(relation.closer, true)
		tick(120)
		await layout()
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	view.push_input(escape, true)
	tick(90)
	await layout()
	check(relation.phase == relation.Phase.ROOM and relation.camera_level == 2 and relation.held_view_rect().has_area(),
		"two Closer presses and Escape leave the room held at the closest view")
	var had: bool = book.receipts.has(book.ZOOMIES)
	var receipt = book.receipts.get(book.ZOOMIES)
	book.receipts.erase(book.ZOOMIES)
	var ground: Vector2 = motion.ground_point(actor)
	var size: Vector2 = actor.last_size
	var planned: PackedVector2Array = acts.zoom_loop(motion, ground)
	check(Array(planned).all(func(point): return motion.view_step(actor, ground, point, size).is_equal_approx(point)),
		"zoomies plan only through points the held view lets the blob reach: %s" % [planned])
	# Whatever the scheduler offers here, it records Zoomies only after a real run.
	ready_quiet(Kind.READ)
	tick(1)
	if acts.kind == Kind.ZOOM:
		check(wait_for(func(): return not acts.active(), 600), "zoomies offered at the held view end")
		check(acts.completed != Kind.ZOOM or acts.dash_travel >= Activities.ZOOM_MIN,
			"zoomies at the held view count only after %d units: ran %.0f" % [Activities.ZOOM_MIN, acts.dash_travel])
	else:
		check(not acts.active(), "with no room to run at the held view, zoomies are not offered")
	# A dash shorter than the loop minimum (here, started directly) ends with no landing and no record.
	acts.interrupt()
	ready_quiet(Kind.READ)
	acts.next_at = acts.clock + 1000.0
	ground = motion.ground_point(actor)
	acts.start_zoomies(motion, PackedVector2Array([ground + Vector2(63.0, 0.0), ground]))
	var landed := {"seen": false}
	check(wait_for(func():
		landed.seen = landed.seen or acts.phase == APhase.LAND
		return not acts.active(), 600), "a short dash ends")
	check(not landed.seen and acts.completed == Kind.NONE and acts.dash_travel < Activities.ZOOM_MIN
		and not book.receipts.has(book.ZOOMIES),
		"a dash shorter than the loop minimum does not land or record Zoomies: ran %.0f" % acts.dash_travel)
	if had:
		book.receipts[book.ZOOMIES] = receipt
	for press in range(4):
		if relation.camera_level <= 0:
			break
		await tap(relation.farther, true)
		tick(120)
		await layout()
	view.push_input(escape, true)
	tick(90)
	await layout()
	check(relation.camera_level == 0, "the view is back to the whole room")

func choice_rules() -> void:
	ready_quiet(Kind.ZOOM)
	actor.get_node("SoundHUD").reduce_motion = true
	tick(1)
	check(not acts.active() and acts.next_at > acts.clock, "with zoomies just done, no table and Reduced Motion, the chance passes")
	actor.get_node("SoundHUD").reduce_motion = false
	ready_quiet(Kind.NONE)
	actor.companion.rest.awake_seconds = 9.0
	tick(1)
	check(not acts.active(), "nothing starts near sleep")
	ready_quiet(Kind.NONE)
	motion.wander = motion.Wander.WAIT
	tick(1)
	check(not acts.active(), "activities wait for the ordinary exploration to finish")

func handbook() -> void:
	if not player:
		check(book.READING not in book.visible_notes and book.ZOOMIES not in book.visible_notes,
			"developer playtests keep their earlier Handbook")
		return
	for id in [book.READING, book.ZOOMIES]:
		check(id in book.visible_notes and book.entries[id].text.begins_with(book.NOTES[id][0])
			and book.NOTES[id][2] in book.entries[id].text, "the Handbook shows " + id + " with its description")
