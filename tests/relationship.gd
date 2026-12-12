extends "res://tests/discovery.gd"

const Relationship := preload("res://scripts/relationship.gd")
const Phase := Relationship.Phase
var relation: Node
## The farthest the blob's widest pose reached past the window during its own walking (pixels).
var pose_excess := -INF
var view_excess := -INF
var view_frames := 0
var view_pans := 0
var ambient_width := 0.0

func run() -> void:
	var mode := OS.get_cmdline_user_args()[0]
	if not is_isolated_profile(mode):
		quit(1)
		return
	audio_cleanup.attach(self)
	store = root.get_node("SaveStore")
	items = root.get_node("Customization")
	view = SubViewport.new()
	view.size = Vector2i(432, 768) if mode in ["visit", "player-visit"] else Vector2i(1280, 720)
	if mode == "first-minutes":
		view.size = Vector2i(720, 1280) # The game's logical portrait size, as a new player sees it.
	view.handle_input_locally = true
	if not OS.get_environment("DTM_PLAYER_SCREENSHOTS").is_empty():
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	actor = Game.instantiate()
	actor.use_adobe_idle = mode != "return"
	actor.use_adobe_reactions = mode != "return"
	view.add_child(actor)
	actor.set_process(false)
	actor.rng.seed = 9
	actor.idle_rng.seed = 18
	book = actor.discovery
	relation = actor.relationship
	await layout()
	if mode == "isolation":
		check(relation == null and actor.get_node_or_null("SoundHUD/DeveloperAnnoyanceMeter") == null,
			"relationship flag alone adds no feature or meter")
	elif relation == null or not actor.audio_manager.muted:
		check(false, "isolated muted relationship game should be active")
	else:
		match mode:
			"visit", "player-visit": await visit()
			"return", "player-return": await returning()
			"legacy": legacy()
			"future": await future()
			"first-minutes": await first_minutes()
	print("Relationship %s: %d failure(s)" % [mode, failures])
	await audio_cleanup.finish(self, 1 if failures else 0)

func press(key: Key) -> void:
	for held in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = held
		view.push_input(event, true)
	await layout()

func visit() -> void:
	check(book.m3.store_card.visible and not relation.prompt.visible, "Store blocks relationship controls")
	await tap(book.m3.skip, true)
	check(relation.prompt.visible and not relation.comfortable(), "fresh room offers approach without trust")
	check_tiers()
	var meter := actor.get_node_or_null("SoundHUD/DeveloperAnnoyanceMeter") as ProgressBar
	if items.player_session:
		check(meter == null, "the ordinary player cannot see a developer meter")
	else:
		check(meter != null and meter.visible and meter.size.y >= 16.0 and Rect2(Vector2.ZERO, Vector2(view.size)).encloses(meter.get_global_rect()),
			"meter is readable and within the portrait HUD")
	tick(60)
	check(relation.facts == Relationship.DEFAULTS, "quiet time adds no relationship fact")
	await press(KEY_G)
	check(relation.phase == Phase.WATCH and relation.closer.disabled and not relation.farther.disabled,
		"keyboard starts at a respectful distance with both controls in place")
	var dock_position: Vector2 = actor.get_node("SoundHUD").dock.position
	tick(24)
	var approach_zoom: float = view.canvas_transform.x.length()
	check(approach_zoom > 1.12 and approach_zoom < 1.18
		and actor.get_node("SoundHUD").dock.position == dock_position, "approach eases in with a fixed dock")
	await capture_player("01-portrait-approach")
	tick(83)
	check(relation.closer.disabled and not relation.facts.approached, "advance is unavailable before 1.8 seconds")
	tick(2)
	await layout()
	await tap(relation.closer)
	check(relation.phase == Phase.MOVE, "simulated touch deliberately moves closer")
	tick(21)
	check(view.canvas_transform.x.length() > approach_zoom, "moving closer increases framing gradually")
	tick(32)
	check(not relation.facts.approached, "approach is not saved before reaching its end")
	var before_refusal: Vector2 = actor.spatial.ground_point(actor)
	tick(2)
	await layout()
	check(relation.phase == Phase.SPACE and relation.facts.approached and not relation.comfortable(),
		"first completed approach records one fact and establishes a boundary")
	check("Choose Farther" in relation.caption.text, "the first boundary says how to earn trust: " + relation.caption.text)
	tick(65)
	check(is_equal_approx(view.canvas_transform.x.length(), 1.36) and relation.phase == Phase.SPACE
		and actor.spatial.ground_point(actor).distance_to(before_refusal) >= 45.0,
		"an awake refusal walks away without taking control of the camera")
	await capture_player("02-portrait-refusal")
	await tap(relation.farther, true)
	check(relation.comfortable() and relation.facts.gave_space and relation.phase == Phase.AFTER,
		"honoring the boundary is a distinct saved fact")
	var saved: Dictionary = relation.facts.duplicate()
	tick(110)
	check(is_equal_approx(view.canvas_transform.x.length(), 1.18), "one Farther press steps back to the middle view")
	await layout()
	if book.celebrating():
		await dismiss_result(book.STRETCH)
	await tap(relation.farther, true)
	tick(110)
	check(view.canvas_transform.is_equal_approx(Transform2D.IDENTITY), "giving space restores the base camera")
	await layout()
	await tap(relation.closer, true)
	check(relation.phase == Phase.SPACE and "Try again in" in relation.caption.text,
		"trust does not bypass a recent request for space, and the wait is stated: " + relation.caption.text)
	await tap(relation.farther)
	check(relation.facts == saved, "repeat boundary response grants no additional progress")
	await rub(false)
	release_contact(false)
	check(relation.phase == Phase.AFTER or relation.phase == Phase.ROOM, "a rub without current consent grants no contact")
	check("wants space" in relation.caption.text and relation.refusal_time > 0.0, "a new unwanted rub responds visibly")
	check(actor.annoyance == 0.0 and actor.successful_poke_streak == 0, "an uninvited rub never becomes a poke")

func check_tiers() -> void:
	for sample in [[0.0, 0], [20.0, 0], [20.1, 1], [50.0, 1], [50.1, 2], [80.0, 2], [80.1, 3], [100.0, 3]]:
		actor.annoyance = sample[0]
		check(actor.tier() == sample[1], "original annoyance tier at %s" % sample[0])
	actor.annoyance = 0.0

func returning() -> void:
	check(not book.m3.store_card.visible and relation.comfortable(), "separate launch restores lasting comfort")
	check(relation.phase == Phase.ROOM and actor.annoyance == 0.0, "transient interaction state does not carry across launches")
	actor.next_idle_at = 1000.0
	actor.companion.rest.awake_seconds = 100.0
	var before: Dictionary = relation.facts.duplicate()
	actor.annoyance = 51.0
	await tap(relation.closer, true)
	check(relation.phase == Phase.SPACE and "wants some room" in relation.caption.text, "comfortable player can still see an irritated refusal")
	await press(KEY_ESCAPE)
	actor.advance(18.0)
	await layout()
	check(actor.annoyance == 0.0 and relation.facts == before, "existing decay recovers willingness without losing trust")
	await reach_near("first visit after restart")
	var before_poke: int = actor.successful_poke_streak
	poke()
	check(relation.phase == Phase.ROOM and actor.successful_poke_streak == before_poke + 1 and actor.reaction != Blob.Reaction.NONE,
		"a quick body poke cancels the close invitation and triggers the usual reaction")
	check(relation.facts == before, "poking changes no lasting relationship fact")
	actor.next_idle_at = 1000.0
	actor.advance(18.0)
	if items.player_session:
		await layout()
		if book.celebrating():
			await dismiss_result(book.SPACE)
		else:
			check(book.toast.visible and book.receipts.has(book.SPACE), "subsequent discovery uses a passive card")
		check(relation.prompt.visible, "approach remains available after discovery")
	else:
		check(book.receipts.has(book.SPACE) and book.toast.visible and relation.prompt.visible,
			"passive discovery feedback keeps the approach available")
	tick(1)
	await layout()
	await reach_near("after poke recovery")
	start_contact(true)
	tick(18)
	check(relation.phase == Phase.NEAR, "holding still does not pet")
	contact_button(body_contact(-44.0), true, false)
	check(relation.phase == Phase.NEAR and actor.annoyance == 0.0, "a long stationary hold does not poke")
	await rub(true)
	check(relation.phase == Phase.PET and actor.annoyance == 0.0 and actor.reaction == Blob.Reaction.NONE,
		"a qualified mouse rub starts physical petting")
	book._process(book.NOTICE_SECONDS)
	tick(7)
	check(actor.body_angle > 0.09 and actor.idle_scale_offset.y < -0.08 and actor.contact_squint > 0.9,
		"the first rub creates a deep squash and curved eyes in the stroke direction")
	await capture_player("03-landscape-rub-right")
	stroke(true, -44.0)
	tick(9)
	check(actor.body_angle < -0.09 and actor.contact_squint > 0.9,
		"reversing the rub reverses the rock without breaking contact")
	await capture_player("04-landscape-rub-left")
	await capture_rub_motion()
	actor.next_idle_at = actor.idle_time
	for stroke_index in range(42):
		stroke(true, 44.0 if stroke_index % 2 == 0 else -44.0)
		tick(27)
	check(relation.phase == Phase.PET and actor.active_idle == Blob.SpecialIdle.NONE
		and actor.contact_squint > 0.95, "sustained rubbing outlasts the old timeout and prevents unrelated idle poses")
	actor.next_idle_at = 1000.0
	release_contact(true)
	tick(16)
	await layout()
	check(relation.phase == Phase.MORE and "Another rub" in relation.caption.text and actor.eye_open > 1.0,
		"the blob clearly asks for another rub while willing")
	await capture_player("05-landscape-another-rub")
	await rub(true)
	tick(12)
	check(relation.phase == Phase.PET and actor.contact_squint > 0.95, "the invited repeat restores the sustained pet pose")
	release_contact(true)
	await layout()
	check(relation.phase == Phase.AFTER and "settles beside" in relation.caption.text, "the repeat ends with a break")
	for attempt in range(2):
		start_contact(true)
		stroke(true, 44.0)
		release_contact(true)
		tick(16)
		check("wants space" in relation.caption.text and relation.refusal_time > 0.45
			and actor.annoyance == 0.0 and relation.facts == before, "unwanted repeat %d restarts the refusal cue" % attempt)
	await capture_player("07-landscape-refusal")
	var after_release: Transform2D = view.canvas_transform
	tick(110)
	check(view.canvas_transform.is_equal_approx(after_release) and after_release.x.length() > 1.17
		and is_zero_approx(actor.contact_squint), "release ends the animation and leaves the player's framing")
	await tap(book.handbook, true)
	tick(12)
	check(book.book.is_visible_in_tree() and view.canvas_transform.is_equal_approx(after_release),
		"opening a menu does not change the player's chosen camera distance")
	await tap(book.handbook, true)
	await layout()
	await step_back()
	check(view.canvas_transform.is_equal_approx(Transform2D.IDENTITY), "Farther deliberately widens after contact")
	await layout()
	actor.clock = relation.next_approach
	await reach_near("simulated touch after the cooldown")
	await rub(false)
	check(relation.phase == Phase.PET and actor.annoyance == 0.0, "simulated touch drag starts contact")
	var outside := InputEventScreenDrag.new()
	outside.position = Vector2(3.0, 3.0)
	outside.index = 1
	view.push_input(outside, true)
	check(relation.phase == Phase.AFTER, "leaving the blob's silhouette ends contact")
	release_contact(false)
	check(actor.annoyance == 0.0, "dragging out and releasing does not poke")
	tick(110)
	await layout()
	await step_back()
	actor.companion.rest.awake_seconds = 0.0
	await tap(relation.closer)
	check(relation.phase == Phase.SPACE, "drowsiness takes priority even at high trust")
	await press(KEY_ESCAPE)
	actor.companion.rest.awake_seconds = 100.0
	tick(110)
	await layout()
	actor.companion.room_time = 27.0
	actor.clock = relation.next_approach
	check(wait_for(func(): return not actor.spatial.walking, 300), "let any autonomous stroll finish")
	var before_welcome: Transform2D = view.canvas_transform
	var before_level: int = relation.camera_level
	check(relation.try_welcome() and "Come a little closer" in relation.caption.text,
		"comfortable blob initiates a voluntary welcome: phase=%s awake=%s walk=%s welcomed=%s cue=%s" % [
			relation.phase, actor.companion.rest.awake_seconds, actor.spatial.walking, relation.welcomed, relation.caption.text])
	tick(30)
	# Containment may still follow the blob as it settles; the welcome itself never changes the step.
	check(is_equal_approx(view.canvas_transform.x.length(), before_welcome.x.length())
		and relation.camera_level == before_level,
		"a voluntary welcome keeps the chosen distance: %s -> %s" % [before_welcome, view.canvas_transform])
	relation.hud.reduce_motion = true
	await layout()
	await tap(relation.closer, true)
	tick(56)
	await rub(true)
	tick(8)
	check(is_equal_approx(view.canvas_transform.x.length(), 1.36) and relation.phase == Phase.PET
		and actor.contact_squint > 0.9 and is_zero_approx(actor.body_angle),
		"reduced motion applies the chosen view instantly and keeps the readable contact cue")
	await capture_player("06-landscape-reduced-motion")
	actor.companion.rest.awake_seconds = 0.0
	tick(1)
	check(relation.phase == Phase.SPACE and relation.refusal_time > 0.0 and "wants space" in relation.caption.text
		and actor.annoyance == 0.0 and relation.facts == before, "a tired blob visibly withdraws during an active hold")
	release_contact(true)
	actor.companion.rest.awake_seconds = 100.0
	tick(1)
	relation.hud.reduce_motion = false
	tick(30)
	view.size = Vector2i(720, 1280)
	actor._resize()
	tick(45)
	await layout()
	check(relation.phase == Phase.ROOM and not relation.try_welcome() and relation.facts == before
		and is_equal_approx(view.canvas_transform.x.length(), 1.36) and actor.contains_touch(body_contact(0.0)),
		"resize keeps the chosen proximity and hit alignment without keeping the old consent")

func reach_near(context: String) -> void:
	await step_back()
	await tap(relation.closer, true)
	check(relation.phase == Phase.WATCH,
		"%s waits nearby: phase=%s cue=%s annoyance=%s idle=%s reaction=%s walking=%s cooldown=%s" % [
			context, relation.phase, relation.caption.text, actor.annoyance, actor.active_idle, actor.reaction,
			actor.spatial.walking, relation.next_approach - actor.clock])
	tick(110)
	await layout()
	await tap(relation.closer)
	tick(56)
	await layout()
	check(relation.phase == Phase.NEAR and relation.closer.disabled and not relation.farther.disabled
		and "Hold and gently rub" in relation.caption.text,
		"slow approach grants explicit permission for a physical gesture")
	check(view.canvas_transform.x.length() > 1.34 and actor.contains_touch(body_contact(0.0)),
		"the visible body remains hittable through the closer camera")
	check_framing(context)

func step_back() -> void:
	for _step in range(relation.camera_level):
		await tap(relation.farther, true)
	tick(75)
	await layout()

func body_contact(x: float) -> Vector2:
	return actor.get_global_transform_with_canvas() * (actor.body_position + Vector2(x, -74.0))

func start_contact(mouse: bool) -> void:
	contact_button(body_contact(-44.0), mouse, true)

func release_contact(mouse: bool) -> void:
	contact_button(body_contact(44.0), mouse, false)

func contact_button(point: Vector2, mouse: bool, pressed: bool) -> void:
	if mouse:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		view.push_input(event, true)
	else:
		var event := InputEventScreenTouch.new()
		event.position = point
		event.index = 1
		event.pressed = pressed
		view.push_input(event, true)

func rub(mouse: bool) -> void:
	start_contact(mouse)
	tick(14)
	stroke(mouse, 44.0)
	await layout()

func stroke(mouse: bool, x: float) -> void:
	var point := body_contact(x)
	if mouse:
		var event := InputEventMouseMotion.new()
		event.position = point
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		view.push_input(event, true)
	else:
		var event := InputEventScreenDrag.new()
		event.position = point
		event.index = 1
		view.push_input(event, true)

func capture_rub_motion() -> void:
	if OS.get_environment("DTM_PLAYER_SCREENSHOTS").is_empty():
		return
	for frame in range(36):
		stroke(true, -44.0 * cos(TAU * frame / 18.0))
		tick(2)
		await capture_player("motion-%02d" % frame)

func future() -> void:
	check(not store.can_write(Relationship.SECTION) and relation.facts == Relationship.DEFAULTS,
		"future relationship section is read-only")
	relation._remember("approached")
	check(relation.save_failed and not relation.facts.approached, "unconfirmed facts are not published")

func legacy() -> void:
	check(relation.facts == Relationship.DEFAULTS and not relation.comfortable(), "an older save starts with no approach fact")
	check(book.receipts.has(book.SLEEPING) and items.count("nightcap") == 1 and actor.companion.preferred_tune() == "step-up",
		"older discoveries, rewards and learned preference still load")

## A new player who follows the on-screen lines reaches consensual petting within the first minutes,
## with the scheduler, wandering and idles all running.
func tick(count: int) -> void:
	for i in range(count):
		var view: Rect2 = relation.held_view_rect() if relation != null else Rect2()
		var before := _view_reach(view)
		super.tick(1)
		_measure_pose()
		var room = actor.spatial
		var own_movement: bool = room != null and (room.walking or room.activities.active())
		if view.has_area() and own_movement:
			view_frames += 1
			if not relation.held_view_rect().is_equal_approx(view) and relation.held_level == relation.camera_level:
				view_pans += 1 # The held view moved after the blob's own movement.
			if room.walking and room.target_id.is_empty():
				view_excess = maxf(view_excess, _view_reach(view) - maxf(before, 0.0))

## How far the framed body reaches outside a close view; negative while it is inside.
func _view_reach(view: Rect2) -> float:
	var room = actor.spatial
	if room == null or not view.has_area():
		return 0.0
	var size: Vector2 = actor.last_size
	var feet: Vector2 = room.project_ground(room.ground_point(actor), size)
	var scale: float = room.room_scale(room.depth, size)
	var body := Rect2(feet + Relationship.BODY.position * scale, Relationship.BODY.size * scale)
	return maxf(maxf(view.position.x - body.position.x, body.end.x - view.end.x),
		maxf(view.position.y - body.position.y, body.end.y - view.end.y))

## Records how far the displayed blob reaches past the window, and the widest walking or idle pose.
func _measure_pose() -> void:
	var room = actor.spatial
	if room == null or actor.reaction == actor.Reaction.RUN or not room.activity.docked_id().is_empty():
		return
	var half: float = room.pose_half_width(actor, actor.scale.x)
	var center: float = actor.body_position.x
	var excess := maxf(-(center - half), center + half - actor.last_size.x)
	pose_excess = maxf(pose_excess, excess)
	# Room activities have their own, wider poses: zoomies keep their lookouts inside the band instead,
	# and the whole-window check above still covers them.
	if actor.reaction == actor.Reaction.NONE and not actor.jump_returning and not room.activities.active() \
		and relation.phase in [Phase.ROOM, Phase.WATCH] and relation.refusal_time <= 0.0:
		ambient_width = maxf(ambient_width, half / actor.scale.x)

func check_walking_band() -> void:
	var room = actor.spatial
	var size: Vector2 = actor.last_size
	var area: Rect2 = room.bounds(size)
	var plane: Rect2 = room.furniture.placement_area(size)
	check(area.position.x == room.ground_from_view(plane.position, size).x and area.size.x == plane.size.x,
		"furniture keeps the whole floor")
	var widths: Array[float] = []
	for depth: float in [area.position.y, 0.0, area.end.y]:
		var right: Vector2 = room.keep_visible(Vector2(area.end.x * 2.0, depth), size)
		var left: Vector2 = room.keep_visible(Vector2(area.position.x * 2.0, depth), size)
		var reach: float = size.x * 0.5 - room.VISIBLE_MARGIN - room.VISIBLE_HALF_WIDTH * room.room_scale(depth, size)
		check(is_equal_approx(right.x, clampf(reach, 0.0, area.end.x)) and is_equal_approx(left.x, -right.x),
			"the walking pose stays inside the window at depth %.0f: %.1f of %.1f" % [depth, right.x, reach])
		widths.append(right.x)
	check(widths[0] > widths[2], "the back of the room keeps more walking width than the front: %s" % [widths])
	print("Walking width at back, middle, front: %d%%, %d%%, %d%% of the floor" % [
		roundi(100.0 * widths[0] / area.end.x), roundi(100.0 * widths[1] / area.end.x), roundi(100.0 * widths[2] / area.end.x)])
	var outside := Vector2(area.end.x, 0.0)
	var drawn: Vector2 = room.visible_step(outside, outside + Vector2(0.0, 9.0), size)
	check(widths[1] >= area.end.x or (drawn.x < outside.x and outside.x - drawn.x <= 9.01),
		"a blob outside the band walks back in gradually: %s" % [drawn])

## The widest reaction at the front edge of the walking band pushes the blob off the window edge.
func check_reaction_edge() -> void:
	var room = actor.spatial
	var size: Vector2 = actor.last_size
	var area: Rect2 = room.bounds(size)
	var edge: Vector2 = room.keep_visible(Vector2(area.end.x * 2.0, area.end.y), size)
	room.depth = edge.y
	actor.set_spatial_ground(room.project_ground(edge, size))
	tick(1)
	var before := pose_excess
	pose_excess = -INF
	actor.begin_reaction(actor.Reaction.PUFFER_HUFF, actor.get_global_transform_with_canvas() * actor.body_position)
	check(wait_for(func(): return actor.reaction == actor.Reaction.NONE, 200), "the puffer huff finishes")
	tick(1)
	var ground: Vector2 = room.ground_point(actor)
	check(pose_excess <= 0.0 and ground.x < edge.x - 1.0,
		"a puffer huff at the edge stays whole by moving off the edge: %.1f px past, %.1f -> %.1f" % [
			pose_excess, edge.x, ground.x])
	pose_excess = maxf(before, pose_excess)

## At a close step, a wander leg that the player's view mostly blocks ends instead of creeping sideways
## forever: the view limit removes nearly the whole step, and the shrinking remainder never arrives.
func check_blocked_leg() -> void:
	var room = actor.spatial
	actor.companion.interrupt()
	tick(30)
	var view: Rect2 = relation.held_view_rect()
	for leg in range(2):
		var ground: Vector2 = room.ground_point(actor)
		var inward := signf(view.get_center().x - (actor.last_size.x * 0.5 + ground.x))
		room.wander = room.Wander.WALK
		room.wander_target = ground + Vector2(inward * leg, 900.0 if leg == 0 else 150.0)
		room.route_revision = room.navigation.revision
		room.route_path = PackedVector2Array([room.wander_target])
		actor.idle_time = 0.0
		if leg == 0:
			wait_for(func(): return room.route_path.is_empty(), 600) # Walk forward to the edge of the view.
		else:
			tick(1)
	check(view.has_area() and room.route_path.is_empty() and relation.held_view_rect().is_equal_approx(view),
		"a leg the player's view mostly blocks ends at once, without a pan: route=%s" % [room.route_path])

## The selected close view stays put when the blob's own movement leaves it partly or fully outside,
## and follows only a reaction the player caused.
func check_stationary_outside() -> void:
	var room = actor.spatial
	actor.companion.interrupt()
	tick(30)
	var view: Rect2 = relation.held_view_rect()
	var shift: Vector2 = relation.held_shift
	var ground: Vector2 = room.ground_point(actor)
	room.relocate_from_placement(actor, Vector2(view.end.x - actor.last_size.x * 0.5, ground.y))
	tick(30)
	check(view.has_area() and relation.held_shift.is_equal_approx(shift) and relation.held_view_rect().is_equal_approx(view),
		"a blob its own walk left at the edge of the close view does not pan it: %s -> %s" % [shift, relation.held_shift])
	actor.begin_reaction(actor.Reaction.PUFFER_HUFF, actor.get_global_transform_with_canvas() * actor.body_position)
	tick(30)
	check(not relation.held_shift.is_equal_approx(shift), "a poke reaction there still brings it back into frame")
	wait_for(func(): return actor.reaction == actor.Reaction.NONE, 200)

func check_retreat() -> void:
	var origin: Vector2 = actor.spatial.ground_point(actor)
	var path: PackedVector2Array = relation.retreat_path.duplicate()
	check(not path.is_empty() and is_equal_approx(path[-1].x, origin.x) and path[-1].y < origin.y,
		"a refusal walks straight back, away from the player: %s from %s" % [path, origin])
	tick(30)
	var held: Vector2 = relation.held_shift
	var level: int = relation.camera_level
	check(wait_for(func(): return not relation.is_retreating(), 400), "the retreat finishes")
	tick(30)
	await layout()
	check(relation.camera_level == level and relation.held_shift.distance_to(held) < 0.5,
		"the view holds still while it backs away: %s -> %s" % [held, relation.held_shift])
	check_framing("after backing away")

func check_offer_clear(context: String) -> void:
	var partner = actor.companion
	var transform: Transform2D = actor.get_global_transform_with_canvas()
	var top: float = (transform * Vector2(actor.body_position.x, partner.blob_top())).y
	var feet: float = (transform * actor.body_position).y
	var bubble: Rect2 = partner.panel.get_global_rect()
	var clear: bool = bubble.position.y - partner.OFFER_TAIL >= feet + 1.0 if partner.offer_below \
		else bubble.end.y + partner.OFFER_TAIL <= top - 1.0
	check(clear and bubble.end.y <= relation.prompt.get_global_rect().position.y + 1.0,
		"%s: the offer keeps clear of the blob and the controls: %s, blob %.0f-%.0f, prompt %s, view %s" % [
			context, bubble, top, feet, relation.prompt.get_global_rect(), view.size])

func first_minutes() -> void:
	await tap(book.m3.skip, true)
	check_walking_band()
	check(relation.prompt.visible and not relation.comfortable(), "a fresh room starts without trust")
	var started: float = actor.clock
	var asked_space := false
	var framed_steps := {}
	while relation.phase != Phase.NEAR and actor.clock - started < 180.0:
		var line: String = relation.caption.text if relation.caption.visible else ""
		if relation.camera_level > 0 and relation.phase in [Phase.WATCH, Phase.MOVE] and not framed_steps.has(relation.camera_level):
			tick(60)
			await layout()
			framed_steps[relation.camera_level] = true
			check_framing("first approach at step %d" % relation.camera_level)
		elif relation.phase == Phase.SPACE and "Choose Farther" in line:
			if not asked_space:
				await check_retreat()
			asked_space = true
			await tap(relation.farther, true)
		elif not relation.closer.disabled and (relation.phase == Phase.WATCH
			or (relation.phase == Phase.ROOM and (line.is_empty() or "Closer" in line))):
			await tap(relation.closer, true)
		tick(15)
		await layout()
	var seconds: float = actor.clock - started
	check(relation.phase == Phase.NEAR and asked_space and relation.comfortable() and seconds <= 120.0,
		"following the prompts reaches an invitation within two minutes: %.0f s, phase=%s line=%s" % [
			seconds, relation.phase, relation.caption.text])
	print("First-minutes invitation after %.1f s of play" % seconds)
	check(not relation.closer.disabled or relation.camera_level == Relationship.CLOSEST, "Closer is not stranded")
	tick(45)
	await layout()
	check_framing("closest invitation")
	check(relation.ready_glow > 0.99, "a warm floor glow marks the invitation")
	actor.next_idle_at = 1000.0
	await rub(true)
	check(relation.phase == Phase.PET, "the first consensual rub is accepted")
	var angles: Array[float] = []
	for sample in range(14):
		tick(18)
		angles.append(actor.body_angle)
	check(relation.phase == Phase.PET and actor.contact_squint > 0.9 and angles.max() - angles.min() > 0.03,
		"a still, held pet keeps a contented sway: %s" % [angles])
	var rest = actor.companion.rest
	var awake: float = rest.awake_seconds
	rest.awake_seconds = 0.5
	tick(60)
	check(relation.phase == Phase.PET and is_equal_approx(rest.awake_seconds, 0.5) and not rest.drowsy(),
		"an accepted pet holds ordinary tiredness until it finishes: %.2f s left, phase=%s" % [rest.awake_seconds, relation.phase])
	var held: float = relation.rest_hold
	relation.rest_hold = Relationship.REST_HOLD_LIMIT
	check(not relation.holds_rest(), "the hold on tiredness is limited, so rest still comes")
	relation.rest_hold = held
	rest.awake_seconds = awake
	await layout()
	check("loving this" in relation.caption.text, "sustained petting is acknowledged: " + relation.caption.text)
	release_contact(true)
	tick(16)
	await layout()
	check(relation.phase == Phase.MORE and actor.eye_open > 1.0, "a willing release invites one more rub")
	await rub(true)
	release_contact(true)
	await layout()
	check(relation.phase == Phase.AFTER, "the repeat ends in a short break")
	tick(60)
	check(is_zero_approx(relation.ready_glow), "the glow fades once the invitation ends")
	tick(110)
	start_contact(true)
	var cues := 0
	var last := 0.0
	for motion in range(27):
		stroke(true, 44.0 if motion % 2 == 0 else -44.0)
		tick(9)
		if relation.refusal_time > last + 0.5:
			cues += 1
		last = relation.refusal_time
	release_contact(true)
	await layout()
	check(cues >= 3 and actor.annoyance == 0.0 and actor.successful_poke_streak == 0
		and "Try again in" in relation.caption.text,
		"rubbing on through a refusal keeps turning away and states the wait: cues=%d line=%s" % [cues, relation.caption.text])
	actor.clock = relation.next_approach
	tick(200)
	await layout()
	check(relation.phase == Phase.ROOM and not relation.closer.disabled and relation.camera_level == Relationship.CLOSEST,
		"Closer stays available at the closest view")
	book.hum_requested = true
	await tap(relation.closer, true)
	check(relation.phase == Phase.ROOM and "humming" in relation.caption.text and not relation.closer.disabled,
		"a busy blob explains itself without locking the approach: " + relation.caption.text)
	book.hum_requested = false
	tick(240)
	await layout()
	var rested: float = actor.companion.rest.awake_seconds
	actor.companion.rest.awake_seconds = actor.companion.rest.INVITE_LEAD - 1.0
	await tap(relation.closer, true)
	check(relation.phase == Phase.ROOM and "getting sleepy" in relation.caption.text and not relation.closer.disabled,
		"a blob nearing sleep invites nothing and says why: " + relation.caption.text)
	actor.companion.rest.awake_seconds = maxf(rested, 60.0)
	relation.hint_time = 0.0
	tick(1)
	await tap(relation.closer, true)
	check(relation.phase == Phase.WATCH, "a settled blob can be approached again from the closest view")
	book.show_notice("Queued note.")
	book._process(book.NOTICE_SECONDS)
	await layout()
	check(book.message.text != "Queued note." and book.notices.has("Queued note."),
		"a discovery notice waits while the approach line is shown")
	await press(KEY_ESCAPE)
	for shown in range(6):
		book._process(DT)
		if book.message.text == "Queued note.":
			break
		book._process(book.NOTICE_SECONDS)
	await layout()
	check(book.toast.visible and book.message.text == "Queued note.", "the waiting notice appears afterwards")
	book._process(book.NOTICE_SECONDS)
	await step_back()
	var partner = actor.companion
	book.receipts["humming"] = {}
	partner.room_time = 1000.0
	partner.next_offer = 0.0
	actor.clock = relation.next_approach
	await tap(relation.closer, true)
	await press(KEY_ESCAPE)
	check(relation.camera_level == 1 and relation.caption.visible, "a status line is showing before the offer")
	check(wait_for(func(): return not actor.spatial.walking and actor.active_idle == Blob.SpecialIdle.NONE, 600),
		"it settles before the offer")
	var lead: float = partner.rest.awake_seconds
	partner.rest.awake_seconds = partner.rest.INVITE_LEAD - 1.0
	check(not partner.try_offer(), "no activity offer when it is nearly sleepy")
	partner.rest.awake_seconds = maxf(lead, 60.0)
	check(partner.try_offer(), "an activity offer appears")
	tick(1)
	await layout()
	await layout()
	check(relation.prompt.visible and not relation.closer.disabled and not relation.caption.visible,
		"Closer and Farther stay available beside an activity offer")
	check(partner.panel.get_global_rect().end.y <= relation.prompt.get_global_rect().position.y + 1.0,
		"the offer sits above the distance controls")
	check_offer_clear("first step")
	await tap(relation.closer, true)
	tick(60)
	await layout()
	check_offer_clear("closest step")
	check(partner.phase == partner.Phase.OFFER and relation.camera_level == 2 and relation.phase == Phase.ROOM
		and relation.closer.disabled, "during an offer Closer changes only the view, up to the closest step")
	await tap(relation.farther, true)
	check(relation.camera_level == 1, "Farther steps back during an offer")
	var settings: Button = actor.get_node("SoundHUD").volume
	check(settings.tooltip_text.is_empty() and settings.text == "Settings", "labeled dock buttons add no covering tooltip")
	check_blocked_leg()
	check_reaction_edge()
	print("Close-view walking frames measured: %d" % view_frames)
	check(view_frames > 0 and view_pans == 0 and view_excess <= 0.5,
		"at a close step its own walking stays inside the player's view, which never pans after it: %d pans, %.1f px" % [
			view_pans, view_excess])
	check_stationary_outside()
	check(pose_excess > -INF and pose_excess <= 0.0,
		"walking, idles, contact and reactions keep the whole blob inside the window: %.1f px" % pose_excess)
	check(ambient_width <= actor.spatial.VISIBLE_HALF_WIDTH,
		"the walking band covers every pose outside reactions, contact, refusals and activities: %.1f px" % ambient_width)

func check_framing(context: String) -> void:
	var frame: Rect2 = actor.get_global_transform_with_canvas() * Rect2(actor.anchor + Relationship.BODY.position,
		Relationship.BODY.size)
	var screen := Rect2(Vector2.ZERO, Vector2(view.size))
	check(screen.encloses(frame) and frame.end.y <= relation.prompt.get_global_rect().position.y + 1.0,
		"%s keeps the whole blob clear of the edges and controls: %s in %s" % [context, frame, screen])
