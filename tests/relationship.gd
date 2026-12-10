extends "res://tests/discovery.gd"

const Relationship := preload("res://scripts/relationship.gd")
const Phase := Relationship.Phase
var relation: Node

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
	check(relation.phase == Phase.WATCH and relation.action.disabled, "keyboard starts at a respectful distance")
	var dock_position: Vector2 = actor.get_node("SoundHUD").dock.position
	tick(24)
	var approach_zoom: float = view.canvas_transform.x.length()
	check(approach_zoom > 1.01 and approach_zoom < 1.18
		and actor.get_node("SoundHUD").dock.position == dock_position, "approach eases in with a fixed dock")
	await capture_player("01-portrait-approach")
	tick(83)
	check(relation.action.disabled and not relation.facts.approached, "advance is unavailable before 1.8 seconds")
	tick(2)
	await layout()
	await tap(relation.action)
	check(relation.phase == Phase.MOVE, "simulated touch deliberately moves closer")
	tick(21)
	check(view.canvas_transform.x.length() > approach_zoom, "moving closer increases framing gradually")
	tick(32)
	check(not relation.facts.approached, "approach is not saved before reaching its end")
	tick(2)
	await layout()
	check(relation.phase == Phase.SPACE and relation.facts.approached and not relation.comfortable(),
		"first completed approach records one fact and establishes a boundary")
	await tap(relation.leave, true)
	check(relation.comfortable() and relation.facts.gave_space and relation.phase == Phase.AFTER,
		"honoring the boundary is a distinct saved fact")
	var saved: Dictionary = relation.facts.duplicate()
	tick(110)
	check(view.canvas_transform.is_equal_approx(Transform2D.IDENTITY), "giving space restores the base camera")
	await layout()
	await tap(relation.action, true)
	check(relation.phase == Phase.SPACE, "trust does not bypass a recent request for space")
	await tap(relation.leave)
	check(relation.facts == saved, "repeat boundary response grants no additional progress")
	await rub(false)
	release_contact(false)
	check(relation.phase == Phase.AFTER or relation.phase == Phase.ROOM, "a rub without current consent grants no contact")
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
	await tap(relation.action, true)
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
	check(book.receipts.has(book.SPACE) and book.toast.visible and relation.prompt.visible,
		"passive discovery feedback keeps the approach available")
	tick(1)
	await layout()
	await reach_near("after poke recovery")
	start_contact(true)
	tick(18)
	check(relation.phase == Phase.NEAR, "holding still does not pet")
	release_contact(true)
	check(relation.phase == Phase.NEAR and actor.annoyance == 0.0, "a long stationary hold does not poke")
	await rub(true)
	check(relation.phase == Phase.PET and actor.annoyance == 0.0 and actor.reaction == Blob.Reaction.NONE,
		"a qualified mouse rub starts physical petting")
	book._process(book.NOTICE_SECONDS)
	tick(36)
	check(absf(actor.body_angle) >= 0.09 and actor.idle_scale_offset.y < -0.04,
		"petting settles into a readable lean and squash")
	await capture_player("02-landscape-physical-petting")
	tick(88)
	check(relation.phase == Phase.PET, "physical contact continues while held")
	release_contact(true)
	await layout()
	check(relation.phase == Phase.AFTER and "settles beside" in relation.caption.text, "uninterrupted pet shows brief contentment")
	await capture_player("03-landscape-release")
	var after_release: float = view.canvas_transform.x.length()
	tick(110)
	check(view.canvas_transform.is_equal_approx(Transform2D.IDENTITY) and after_release > 1.0,
		"release returns smoothly from the closer view")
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
	actor.companion.rest.awake_seconds = 0.0
	await tap(relation.action)
	check(relation.phase == Phase.SPACE, "drowsiness takes priority even at high trust")
	await press(KEY_ESCAPE)
	actor.companion.rest.awake_seconds = 100.0
	actor.companion.room_time = 27.0
	actor.clock = relation.next_approach
	tick(1)
	check(relation.try_welcome() and "Come a little closer" in relation.caption.text, "comfortable blob initiates a voluntary welcome")
	tick(30)
	check(view.canvas_transform.x.length() > 1.01, "the voluntary welcome also eases the camera in")
	relation.hud.reduce_motion = true
	tick(1)
	check(view.canvas_transform.is_equal_approx(Transform2D.IDENTITY) and relation.phase == Phase.WATCH,
		"reduced motion keeps the room framing while the welcome stays active")
	relation.hud.reduce_motion = false
	tick(30)
	view.size = Vector2i(720, 1280)
	actor._resize()
	await layout()
	check(relation.phase == Phase.ROOM and not relation.try_welcome() and relation.facts == before
		and view.canvas_transform.is_equal_approx(Transform2D.IDENTITY),
		"resize cancels the welcome and it cannot earn points or repeat on this visit")

func reach_near(context: String) -> void:
	await tap(relation.action, true)
	check(relation.phase == Phase.WATCH,
		"%s waits nearby: phase=%s cue=%s annoyance=%s idle=%s reaction=%s walking=%s cooldown=%s" % [
			context, relation.phase, relation.caption.text, actor.annoyance, actor.active_idle, actor.reaction,
			actor.spatial.walking, relation.next_approach - actor.clock])
	tick(110)
	await layout()
	await tap(relation.action)
	tick(56)
	await layout()
	check(relation.phase == Phase.NEAR and not relation.action.visible and "Hold and gently rub" in relation.caption.text,
		"slow approach grants explicit permission for a physical gesture")
	check(view.canvas_transform.x.length() > 1.14 and actor.contains_touch(body_contact(0.0)),
		"the visible body remains hittable through the closer camera")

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
	var point := body_contact(44.0)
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
	await layout()

func future() -> void:
	check(not store.can_write(Relationship.SECTION) and relation.facts == Relationship.DEFAULTS,
		"future relationship section is read-only")
	relation._remember("approached")
	check(relation.save_failed and not relation.facts.approached, "unconfirmed facts are not published")

func legacy() -> void:
	check(relation.facts == Relationship.DEFAULTS and not relation.comfortable(), "an older save starts with no approach fact")
	check(book.receipts.has(book.SLEEPING) and items.count("nightcap") == 1 and actor.companion.preferred_tune() == "step-up",
		"older discoveries, rewards and learned preference still load")
