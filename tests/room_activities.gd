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
const MAT := "woven-mat"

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
	if items.count(MAT) == 0:
		check(items.grant(MAT) == 0, "a woven mat for the snack")
	await reading(mode)
	if player:
		await dismiss_result(book.READING)
	await zoomies(mode)
	await tea(mode)
	await snack(mode)
	await knitting(mode)
	await routine_interruptions()
	await interruptions()
	choice_rules()
	await zoomies_held_view()
	handbook()
	if player:
		await retry_after_wake()
	print("Room activities (%s): %d failure(s)" % [mode, failures])
	await audio_cleanup.finish(self, 1 if failures else 0)

## Puts the blob in the quiet state that may start an activity: awake, rested, no idle, wander finished.
## only: the one kind allowed to start (by default: reading when zoomies are excluded and the reverse,
## so the batch-1 cases choose exactly as before batch 2 added kinds).
func ready_quiet(exclude: Kind, only := Kind.NONE) -> void:
	actor.companion.interrupt()
	actor.companion.rest.awake_seconds = 54.0
	actor.companion.rest.wake_remaining = 0.0
	actor.annoyance = 0.0
	actor.active_idle = Blob.SpecialIdle.NONE
	actor.next_idle_at = actor.idle_time + 60.0
	motion.wander = motion.Wander.REST
	acts.last_kind = exclude
	acts.allowed = [only] if only != Kind.NONE else ([Kind.READ] if exclude == Kind.ZOOM else ([Kind.ZOOM] if exclude == Kind.READ else []))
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
	return piece.rests.book.alpha if piece != null and piece.rests.has("book") else -1.0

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
	check(spots.size() >= 1 and room.pieces[stool_key].rests.has("book") and is_equal_approx(rest_alpha(stool_key), 1.0),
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

func rest(key: String, prop: String):
	var piece = room.pieces.get(key)
	return piece.rests.get(prop) if piece != null else null

## Places one piece and stands the blob a short walk from the first spot for this prop.
func stage(item: String, prop: String) -> String:
	await place_only(item)
	var spots: Array = room.activity_spots(prop)
	check(spots.size() >= 1, "%s offers a spot for the %s" % [item, prop])
	if spots.is_empty():
		return ""
	await place_only(item, spots[0].point + Vector2(-171.0 * spots[0].side, 63.0))
	return items.visible_room().keys()[0]

func tea(mode: String) -> void:
	var key := await stage(TABLE, "cup")
	var cup = rest(key, "cup")
	check(cup != null and is_equal_approx(cup.alpha, 1.0) and rest(key, "book") != null, "the side table rests a cup beside the book")
	ready_quiet(Kind.NONE, Kind.TEA)
	tick(1)
	check(acts.kind == Kind.TEA, "a quiet blob can take a tea break at the side table")
	var phases := {}
	var seen := {"alpha": 1.0, "closed": false, "puffed": false, "book": 1.0}
	await run_activity(mode + "-tea", 900, func():
		phases[acts.phase] = true
		seen.alpha = minf(seen.alpha, cup.alpha)
		seen.book = minf(seen.book, rest(key, "book").alpha)
		seen.closed = seen.closed or (acts.phase == APhase.SIP and actor.eye_open < 0.2)
		seen.puffed = seen.puffed or acts.routines[Kind.TEA].puff() > 0.9)
	check(not acts.active() and [APhase.REACH, APhase.BLOW, APhase.SIP, APhase.SIGH, APhase.RETURN].all(func(p): return phases.has(p)),
		"tea: lift, blow, sip, sigh, put back: %s" % [phases.keys()])
	check(seen.alpha <= 0.0 and is_equal_approx(cup.alpha, 1.0) and is_equal_approx(seen.book, 1.0),
		"the cup leaves the saucer while held and is back afterwards; the book stays put")
	check(seen.closed and seen.puffed, "it blows on the tea and sips with closed eyes")
	tick(2)
	check(cup.state.steam < 0.6, "the cup's steam is thin just after: %.2f" % cup.state.steam)
	tick(300)
	check(is_equal_approx(cup.state.steam, 1.0), "and full again a few seconds later")
	check(book.receipts.has(book.TEA) == player, "a whole tea break records Tea Break in the player room")

func snack(mode: String) -> void:
	var key := await stage(MAT, "plate")
	var plate = rest(key, "plate")
	check(plate != null and is_equal_approx(plate.alpha, 1.0), "the woven mat rests a plate with a biscuit")
	ready_quiet(Kind.NONE, Kind.EAT)
	tick(1)
	check(acts.kind == Kind.EAT, "a quiet blob can have a snack on the mat")
	var eat = acts.routines[Kind.EAT]
	var phases := {}
	var seen := {"alpha": 1.0, "bites": 0, "falling": 0}
	var sequence := []
	var contacts := []
	await run_activity(mode + "-snack", 900, func():
		phases[acts.phase] = true
		seen.alpha = minf(seen.alpha, plate.alpha)
		if acts.phase in [APhase.BITE, APhase.CHEW] and (sequence.is_empty() or sequence.back() != acts.phase):
			sequence.append(acts.phase)
		if eat.bites > seen.bites:
			check(acts.phase == APhase.BITE and absf(acts.elapsed - eat.BITE_TIME * 0.5) <= DT,
				"each crumb burst belongs to a bite midpoint")
			contacts.append(sequence.size())
		seen.bites = maxi(seen.bites, eat.bites)
		seen.falling = maxi(seen.falling, eat.crumbs.size()))
	check(not acts.active() and [APhase.SIT, APhase.BITE, APhase.CHEW, APhase.SAVOR].all(func(p): return phases.has(p)),
		"snack: sit, bite, chew, savour: %s" % [phases.keys()])
	check(sequence == [APhase.BITE, APhase.CHEW, APhase.BITE, APhase.CHEW, APhase.BITE, APhase.CHEW]
		and contacts == [1, 3, 5], "three distinct bites alternate with chews: %s contacts %s" % [sequence, contacts])
	check(seen.bites == 3 and seen.falling >= 6, "three bites, each dropping crumbs: %d bites, %d crumbs" % [seen.bites, seen.falling])
	tick(2)
	var resting: int = plate.state.get("crumbs", []).size()
	check(seen.alpha <= 0.0 and plate.alpha < 1.0 and resting >= 6, "crumbs rest on the mat and the biscuit is not back yet: %d" % resting)
	tick(150)
	check(is_equal_approx(plate.alpha, 1.0), "the biscuit is back on the plate (no depletion)")
	tick(240)
	check(plate.state.get("crumbs", []).is_empty() and eat.crumbs.is_empty(), "the crumbs fade away")
	check(book.receipts.has(book.SNACK) == player, "a whole snack records A Little Snack in the player room")

func knitting(mode: String) -> void:
	var key := await stage(STOOL, "yarn")
	var yarn = rest(key, "yarn")
	check(yarn != null and rest(key, "book") != null, "the stool keeps the book on its seat and yarn at its foot")
	for reduced in [false, true]:
		actor.get_node("SoundHUD").reduce_motion = reduced
		ready_quiet(Kind.NONE, Kind.KNIT)
		tick(1)
		check(acts.kind == Kind.KNIT, "a quiet blob can knit beside the stool")
		var phases := {}
		var seen := {"alpha": 1.0, "rolled": 0.0, "watched": false}
		await run_activity(mode + ("-knit-reduced" if reduced else "-knit"), 900, func():
			phases[acts.phase] = true
			seen.alpha = minf(seen.alpha, yarn.alpha)
			seen.rolled = maxf(seen.rolled, absf(yarn.shift.x))
			seen.watched = seen.watched or acts.routines[Kind.KNIT].watching())
		check(not acts.active() and [APhase.REACH, APhase.KNIT, APhase.RETURN].all(func(p): return phases.has(p)),
			"knitting: pick up, knit, put down: %s" % [phases.keys()])
		check(seen.alpha <= 0.0 and is_equal_approx(yarn.alpha, 1.0) and yarn.shift.is_zero_approx(),
			"the needles leave the ball and come back; the ball is home again")
		if reduced:
			check(is_zero_approx(seen.rolled) and not seen.watched, "with Reduced Motion the ball does not roll")
		else:
			check(seen.rolled >= 9.0 and seen.watched, "the ball rolls off and the blob watches it: %.0f px" % seen.rolled)
		tick(60)
	actor.get_node("SoundHUD").reduce_motion = false
	check(book.receipts.has(book.KNITTING) == player, "a whole knitting session records Knit One in the player room")

## Mid-routine interruptions put every prop back at once.
func routine_interruptions() -> void:
	for case in [[TABLE, "cup", Kind.TEA, APhase.SIP], [MAT, "plate", Kind.EAT, APhase.CHEW], [STOOL, "yarn", Kind.KNIT, APhase.KNIT]]:
		var key := await stage(case[0], case[1])
		ready_quiet(Kind.NONE, case[2])
		check(wait_for(func(): return acts.phase == case[3], 900), "%s reaches %s" % [case[1], APhase.keys()[case[3]]])
		if case[2] == Kind.KNIT:
			check(wait_for(func(): return absf(rest(key, "yarn").shift.x) > 9.0, 240), "the ball is rolling when the poke lands")
		poke()
		tick(1)
		var prop = rest(key, case[1])
		check(not acts.active() and is_equal_approx(prop.alpha, 1.0) and prop.shift.is_zero_approx(),
			"a poke ends the %s routine and puts its prop back at once" % case[1])
		tick(240)
	# Opening a menu or a player approach ends each of them too, with the prop back at once.
	for case in [[TABLE, "cup", Kind.TEA, APhase.BLOW], [MAT, "plate", Kind.EAT, APhase.BITE], [STOOL, "yarn", Kind.KNIT, APhase.KNIT]]:
		var key := await stage(case[0], case[1])
		ready_quiet(Kind.NONE, case[2])
		check(wait_for(func(): return acts.phase == case[3], 900), "%s is under way before the Handbook opens" % case[1])
		await tap(dock("Handbook"), true)
		tick(1)
		check(not acts.active() and is_equal_approx(rest(key, case[1]).alpha, 1.0), "opening the Handbook ends the %s routine" % case[1])
		await tap(dock("Handbook"), true)
		tick(240)
		ready_quiet(Kind.NONE, case[2])
		check(wait_for(func(): return acts.phase == case[3], 900), "%s is under way before an approach" % case[1])
		actor.relationship.phase = actor.relationship.Phase.MOVE
		tick(1)
		check(not acts.active() and is_equal_approx(rest(key, case[1]).alpha, 1.0), "an approach ends the %s routine" % case[1])
		actor.relationship.phase = actor.relationship.Phase.ROOM
		tick(240)
	# Removing the mat mid-snack ends it, and its crumbs go with it.
	var mat := await stage(MAT, "plate")
	ready_quiet(Kind.NONE, Kind.EAT)
	check(wait_for(func(): return acts.phase == APhase.CHEW, 900), "a snack is under way before the mat is removed")
	items.remove_room_placement(mat)
	await layout()
	tick(1)
	check(not acts.active(), "removing the mat ends the snack")
	# Arrange ends a tea break.
	var table := await stage(TABLE, "cup")
	ready_quiet(Kind.NONE, Kind.TEA)
	check(wait_for(func(): return acts.phase == APhase.BLOW, 900), "a tea break is under way before Arrange opens")
	room._enter_arrange()
	tick(1)
	check(not acts.active() and is_equal_approx(rest(table, "cup").alpha, 1.0), "opening Arrange ends a tea break and returns the cup")
	room._finish_arrange()
	tick(1)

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
	var planned: PackedVector2Array = acts.routines[Kind.ZOOM].zoom_loop(motion, ground)
	check(Array(planned).all(func(point): return motion.view_step(actor, ground, point, size).is_equal_approx(point)),
		"zoomies plan only through points the held view lets the blob reach: %s" % [planned])
	# Whatever the scheduler offers here, it records Zoomies only after a real run.
	ready_quiet(Kind.READ)
	tick(1)
	if acts.kind == Kind.ZOOM:
		check(wait_for(func(): return not acts.active(), 600), "zoomies offered at the held view end")
		check(acts.completed != Kind.ZOOM or acts.routines[Kind.ZOOM].dash_travel >= Activities.ZOOM_MIN,
			"zoomies at the held view count only after %d units: ran %.0f" % [Activities.ZOOM_MIN, acts.routines[Kind.ZOOM].dash_travel])
	else:
		check(not acts.active(), "with no room to run at the held view, zoomies are not offered")
	# A dash shorter than the loop minimum (here, started directly) ends with no landing and no record.
	acts.interrupt()
	ready_quiet(Kind.READ)
	acts.next_at = acts.clock + 1000.0
	ground = motion.ground_point(actor)
	acts.start(motion, Kind.ZOOM, {"loop": PackedVector2Array([ground + Vector2(63.0, 0.0), ground])})
	var landed := {"seen": false}
	check(wait_for(func():
		landed.seen = landed.seen or acts.phase == APhase.LAND
		return not acts.active(), 600), "a short dash ends")
	check(not landed.seen and acts.completed == Kind.NONE and acts.routines[Kind.ZOOM].dash_travel < Activities.ZOOM_MIN
		and not book.receipts.has(book.ZOOMIES),
		"a dash shorter than the loop minimum does not land or record Zoomies: ran %.0f" % acts.routines[Kind.ZOOM].dash_travel)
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

func retry_after_wake() -> void:
	await stage(MAT, "plate")
	var hud = actor.get_node("SoundHUD")
	hud.reduce_motion = true
	ready_quiet(Kind.NONE)
	actor.companion.next_offer = INF
	actor.relationship.welcomed = false
	actor.relationship.facts = {"approached": true, "gave_space": true}
	actor.relationship.welcome_at = actor.companion.room_time
	check(acts._scheduled_soon(), "a visible pending welcome reserves time")
	hud.set_observation(true)
	check(not acts._scheduled_soon(), "a hidden welcome cannot reserve the room")
	actor.relationship.welcomed = true
	check(acts.try_start(motion), "sole mat routine is reachable")
	acts.interrupt()
	acts.clock = acts.next_at
	check(not acts.try_start(motion), "no immediate retry when the pause expires")
	acts.restart_window()
	check(not acts.try_start(motion), "wake retains the quiet interval")
	acts.clock = acts.next_at
	check(acts.try_start(motion), "interrupted sole activity is eligible after wake")
	if acts.active():
		acts.finish(true)
		acts.restart_window()
		acts.clock = acts.next_at
		check(not acts.try_start(motion), "a completed routine cannot repeat after wake")

func handbook() -> void:
	if not player:
		check(book.ACTIVITY_NOTES.all(func(id): return id not in book.visible_notes),
			"developer playtests keep their earlier Handbook")
		return
	for id in book.ACTIVITY_NOTES:
		check(not book.actions[id].visible, "passive note has no empty action: " + id)
		check(id in book.visible_notes and book.entries[id].text.begins_with(book.NOTES[id][0])
			and book.NOTES[id][2] in book.entries[id].text, "the Handbook shows " + id + " with its description")
