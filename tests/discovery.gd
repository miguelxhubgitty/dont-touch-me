extends SceneTree

const Game := preload("res://main.tscn")
const Blob := preload("res://scripts/blob.gd")
const Hooks := preload("res://scripts/customization/customization.gd")
const DT := 1.0 / 60.0
const HUM := Blob.SpecialIdle.HUMMING

var view: SubViewport
var actor
var book
var store: Node
var items: Node
var failures := 0
var audio_cleanup := preload("res://tests/audio_test_cleanup.gd").new()

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, caption: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + caption)

func run() -> void:
	if not Hooks.playtest_allowed(OS.is_debug_build(), OS.get_environment("DTM_TEST_PROFILE"), OS.get_user_data_dir()):
		printerr("FAIL: discovery tests need an isolated profile")
		quit(1)
		return
	audio_cleanup.attach(self)
	store = root.get_node("SaveStore")
	items = root.get_node("Customization")
	var mode := OS.get_cmdline_user_args()[0]
	view = SubViewport.new()
	view.size = Vector2i(432, 768) if mode == "first" else Vector2i(1280, 720)
	view.handle_input_locally = true
	root.add_child(view)
	actor = Game.instantiate()
	actor.use_adobe_idle = mode != "bed"
	actor.use_adobe_reactions = mode != "bed"
	view.add_child(actor)
	actor.set_process(false)
	actor.rng.seed = 9
	actor.idle_rng.seed = 18
	if actor.spatial != null:
		actor.spatial.wander_rng.seed = 18
	book = actor.discovery
	await layout()
	if mode == "ordinary":
		check(book == null and actor.spatial == null and not items.is_available("nightcap"), "ordinary play has no developer controls or reward")
	elif book == null:
		check(false, "discovery playtest did not enable the handbook")
	else:
		match mode:
			"first": await first_visit()
			"return": await return_visit()
			"bed": await bed_visit()
			"refused": refused_claims()
			"preowned":
				check(items.grant("nightcap") == 0 and store.flush(), "test fixture has previously owned Nightcap")
				check(book.record("sleeping") and items.count("nightcap") == 1, "existing ownership is not incremented")
			"newer":
				check(not store.can_write("discoveries") and not book.record("sleeping"), "newer discovery section is read-only")
				check(items.count("nightcap") == 0 and not book.receipts.has("sleeping"), "read-only receipt never grants reward")
	await audio_cleanup.finish(self, 1 if failures else 0)

func layout() -> void:
	await process_frame
	await process_frame

func tap(button: Button, mouse := false) -> void:
	if button == null or not button.is_visible_in_tree():
		check(false, "visible handbook control required")
		return
	var parent := button.get_parent()
	while parent != null and not parent is ScrollContainer:
		parent = parent.get_parent()
	if parent is ScrollContainer:
		parent.ensure_control_visible(button)
		await layout()
	var point := button.get_global_transform_with_canvas() * (button.size * 0.5)
	check(Rect2(Vector2.ZERO, Vector2(view.size)).encloses(button.get_global_rect()), "control inside viewport: " + button.text)
	point_input(point, mouse)
	await layout()

func point_input(point: Vector2, mouse: bool) -> void:
	for down in [true, false]:
		if mouse:
			var event := InputEventMouseButton.new()
			event.position = point
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = down
			view.push_input(event, true)
		else:
			var event := InputEventScreenTouch.new()
			event.position = point
			event.pressed = down
			view.push_input(event, true)

func poke() -> void:
	var point: Vector2 = actor.get_global_transform_with_canvas() * (actor.body_position + Vector2(0, -70))
	point_input(point, false)

func tick(count: int) -> void:
	for i in range(count):
		if actor.spatial != null:
			actor.spatial.move(actor, DT, Vector2.ZERO, 0.0)
		actor.advance(DT)

func wait_for(condition: Callable, max_frames: int) -> bool:
	for i in range(max_frames):
		if condition.call():
			return true
		tick(1)
	return condition.call()

func first_visit() -> void:
	check(book.receipts.is_empty() and items.count("nightcap") == 0 and items.wardrobe().is_empty(), "fresh profile has no receipts or grants")
	check(actor.audio_manager.muted and actor.spatial == null, "fresh profile starts silent with ordinary movement")
	await tap(book.handbook, true)
	check(book.book.is_visible_in_tree() and not book.prompt.visible, "mouse opens book and dismisses optional intro")
	check(Rect2(Vector2.ZERO, Vector2(view.size)).encloses(book.settings.panel.get_global_rect()), "open portrait handbook is in bounds")
	poke()
	check(actor.successful_poke_streak == 0 and actor.annoyance == 0, "touch behind open handbook cannot poke")
	await tap(book.actions["personal-space"])
	tick(179)
	check(not book.receipts.has("personal-space"), "quiet watch needs three full seconds")
	tick(1)
	check(book.receipts.has("personal-space") and book.new_notes.has("personal-space"), "poke-free quiet watch earns a new note")
	await tap(book.handbook)
	await tap(book.actions["humming"])
	check(book.hum_requested and not book.panel_open(), "watch now waits for a real idle slot")
	await tap(book.handbook)
	await tap(book.actions["humming"])
	check(book.hum_requested and book.new_notes.is_empty(), "second press keeps one request and seen note clears")
	check(wait_for(func(): return actor.active_idle == HUM, 150), "request uses the ordinary idle scheduler")
	tick(15)
	poke()
	check(actor.idle_time == 0.0 and not book.receipts.has("humming"), "accepted poke cancels humming observation")
	check(wait_for(func(): return actor.idle_time >= 3.0, 190), "poke reaction settles")
	await tap(book.handbook)
	await tap(book.actions["humming"])
	check(wait_for(func(): return actor.active_idle == HUM, 180), "retry reaches full visual humming")
	check(wait_for(func(): return book.receipts.has("humming"), 175), "complete visual humming earns the note with sound off")
	await tap(book.handbook)
	check(book.actions["humming"].text == "Invite a hum", "humming note unlocks invitation")
	await tap(book.actions["humming"], true)
	check(wait_for(func(): return actor.active_idle == HUM, 440), "invitation can request a repeat after the cooldown")
	check(wait_for(func(): return actor.asleep, 1300), "normal floor sleep follows inactivity")
	tick(53)
	check(not book.receipts.has("sleeping") and items.count("nightcap") == 0, "sleep is unrecorded before 0.9 seconds")
	tick(1)
	check(book.receipts.has("sleeping") and items.count("nightcap") == 1 and items.visible().is_empty(), "sleep records one unequipped Nightcap")
	await tap(book.handbook)
	await tap(book.actions["humming"])
	check(actor.asleep and not book.hum_requested and (book.message.text == "Maybe later." or "Maybe later." in book.notices), "sleeping blob declines invitation without waking")
	await tap(book.handbook)
	await tap(book.actions["sleeping"])
	var wardrobe = book.settings.panel.get_node("WardrobeMenu")
	check(wardrobe.is_visible_in_tree(), "sleep entry opens the existing wardrobe")
	await tap(wardrobe.tiles.get("head/nightcap"))
	check(items.visible().get("head") == "wear-nightcap", "earned Nightcap equips through Wardrobe")
	check(book.record("sleeping") and items.count("nightcap") == 1 and store.flush(), "repeat claim is idempotent and equipped state writes")
	print("PASS: muted first visit, optional requests, pokeless quiet watch, floor sleep and wardrobe")

func return_visit() -> void:
	check(not book.prompt.visible and book.new_notes.is_empty(), "restart keeps notes and dismisses first-visit prompt")
	check(book.receipts.has_all(["personal-space", "humming", "sleeping"]), "real restart restores all notes")
	check(items.count("nightcap") == 1 and items.visible().get("head") == "wear-nightcap", "real restart restores one worn Nightcap")
	check(book.record("sleeping") and items.count("nightcap") == 1, "replay after restart grants nothing extra")
	print("PASS: relaunch restores three notes and one worn Nightcap")

func bed_visit() -> void:
	check(items.count("nightcap") == 0 and actor.spatial != null, "combined mode does not pregrant Nightcap")
	await tap(book.handbook)
	await tap(book.actions["humming"])
	check(book.hum_requested, "first request can wait through startup settling")
	check(wait_for(func(): return actor.active_idle == HUM, 300), "settling request reaches the first awake slot")
	actor.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	actor.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	actor.set_process(false)
	tick(165)
	check(not book.receipts.has("humming"), "focus interruption breaks the continuous Humming observation")
	point_input(Vector2(8, 215), true)
	tick(181)
	check(not book.receipts.has("personal-space"), "an empty tap alone does not arm the recovery route")
	poke()
	check(actor.annoyance > 0 and not book.receipts.has("personal-space"), "accepted poke starts an observation, not an immediate discovery")
	check(wait_for(func(): return book.receipts.has("personal-space"), 480), "fallback renderer earns Personal Space after normal decay")
	check(items.place_furniture("bed-demo") == 0, "place a stock bed for the existing activity")
	await layout()
	var activity = actor.spatial.activity
	check(wait_for(func(): return activity.phase == activity.Phase.ENTRY, 1700), "existing bed approach and entry run")
	check(not actor.asleep and items.count("nightcap") == 0, "mattress entry alone earns nothing")
	check(wait_for(func(): return actor.asleep, 230), "actual mattress sleep begins")
	poke()
	check(not actor.asleep and not book.receipts.has("sleeping"), "early poke wakes the blob before the reward")
	check(wait_for(func(): return actor.asleep and activity.phase == activity.Phase.SLEEP, 1800), "blob returns to sleep on the bed")
	check(wait_for(func(): return book.receipts.has("sleeping"), 56) and items.count("nightcap") == 1, "mattress sleep earns the same one-time reward")
	await tap(book.handbook)
	check(Rect2(Vector2.ZERO, Vector2(view.size)).encloses(book.settings.panel.get_global_rect()), "landscape handbook is in bounds")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	view.push_input(escape, true)
	check(not book.panel_open(), "Escape dismisses the book")
	print("PASS: landscape fallback, focus cancellation, poke recovery and uninterrupted mattress sleep")

func refused_claims() -> void:
	var item: Dictionary = items.catalog.items["nightcap"]
	items.catalog.items.erase("nightcap")
	check(not book.record("sleeping"), "unavailable reward refuses the whole claim")
	check(not FileAccess.file_exists(store.save_path) and not book.receipts.has("sleeping"), "unavailable reward writes no receipt or inventory")
	items.catalog.items["nightcap"] = item
	check(store.set_section("customization", items.data) and store.flush(), "test fixture has an initial empty inventory")
	var file := FileAccess.open(store.save_path, FileAccess.READ_WRITE)
	file.seek_end()
	file.store_string("\n")
	file.close()
	check(not book.record("sleeping") and not store.saving_enabled, "external write refuses a pending reward commit")
	check(items.count("nightcap") == 0 and not book.receipts.has("sleeping"), "stale writer publishes neither receipt nor inventory")
