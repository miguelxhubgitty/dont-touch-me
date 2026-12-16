extends SceneTree

const Game := preload("res://main.tscn")
const Blob := preload("res://scripts/blob.gd")
const Hooks := preload("res://scripts/customization/customization.gd")
const IdleFixture := preload("res://tests/idle_fixture.gd")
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

func is_isolated_profile(mode: String) -> bool:
	var root_variable := "DTM_PLAYER_PROBE_ROOT" if mode.begins_with("player") else "DTM_TEST_PROFILE"
	return Hooks.playtest_allowed(OS.is_debug_build(), OS.get_environment(root_variable), OS.get_user_data_dir())

func run() -> void:
	var mode := OS.get_cmdline_user_args()[0]
	var ordinary_player := mode.begins_with("player")
	if not is_isolated_profile(mode):
		printerr("FAIL: discovery tests need an isolated profile")
		quit(1)
		return
	audio_cleanup.attach(self)
	store = root.get_node("SaveStore")
	items = root.get_node("Customization")
	view = SubViewport.new()
	if ordinary_player:
		view.size = Vector2i(720, 1280) if mode == "player" else Vector2i(2276, 1280)
		if not OS.get_environment("DTM_PLAYER_SCREENSHOTS").is_empty():
			view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	else:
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
	if ordinary_player:
		await player_visit(mode == "player-return")
	elif mode == "ordinary":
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

func dismiss_result(id: String) -> void:
	await layout()
	check(book.celebrating() and book.reveal.current == id, "reward pause for " + id)
	if book.celebrating():
		await tap(book.reveal.later, true)
		check(not book.celebrating() and not book.receipts[id].has("pending"), "Later keeps the receipt and acknowledges the result")

func player_visit(returning: bool) -> void:
	if book == null or book.m3 == null or actor.spatial == null or actor.companion == null or actor.relationship == null:
		check(false, "the Windows player launch enables the whole room")
		return
	var room = actor.get_node("RoomFurniture")
	check(items.is_available("nightcap"), "the regular player can claim a Nightcap")
	check(actor.audio_manager.muted and actor.use_adobe_idle and actor.use_adobe_reactions and actor.spatial.perspective,
		"muted defaults, authored renderer and approved perspective survive ordinary startup")
	if not returning:
		check(book.store_open() and items.visible_room().is_empty() and items.wardrobe().is_empty(), "fresh player sees Store and empty room")
		check(not FileAccess.file_exists(store.save_path), "unanswered introduction does not write starting progress")
		await capture_player("01-portrait-store")
		await tap(book.m3.skip, true)
	check(not book.store_open(), "return to room without reopening the Store")
	for id in ["bed-demo", "stool-stock-demo", "day-cap", "woven-mat"]:
		check(items.count(id) == 1, "exactly one starter: " + id)
	check(items.count("hat-stock-demo") == 0, "no prototype hat")
	for key in [KEY_F, KEY_P, KEY_N]:
		press_key(key)
	check(not actor.spatial.diagnostics and not actor.spatial.help.visible and not actor.spatial.overlay.visible,
		"no diagnostics are visible after F, P, or N")
	check(actor.spatial.target_id.is_empty() and actor.spatial.perspective and actor.use_adobe_idle,
		"developer arguments and hotkeys do not change the ordinary room")
	check(actor.get_node("SoundHUD").get_node_or_null("DeveloperAnnoyanceMeter") == null, "no developer meter")
	if returning:
		check(book.receipts.has_all(["humming", "sleeping", "personal-space", book.STRETCH]) and room.pieces.size() == 3,
			"separate landscape launch restores the notes and room")
		check(items.count("nightcap") == 1 and items.visible().get("head") == "wear-nightcap"
			and items.count("soft-scarf") == 1 and items.visible().get("neck") == "wear-soft-scarf",
			"separate landscape launch restores a worn Nightcap and scarf")
		await capture_player("03-landscape-return")
		await tap(book.handbook, true)
		book.m3.expanded.open_section("Discoveries", book.STRETCH)
		await layout()
		await capture_player("04-landscape-handbook")
		check(book.book.is_visible_in_tree() and book.record("sleeping"), "restored Handbook opens and a second receipt is idempotent")
		await tap(dock("Room"), true)
		await tap(room.arrange_button, true)
		var saved: Dictionary = items.visible_room()
		var bed = room.pieces.values().filter(func(piece): return piece.record.item == "bed-demo")[0]
		point_input(bed.position - Vector2(0, 75), true)
		await tap(room.position_button, true)
		press_key(KEY_RIGHT)
		check(room.positioning and room.preview != null, "existing furniture can be repositioned in landscape without dragging")
		press_key(KEY_ESCAPE)
		check(room.preview == null and items.visible_room() == saved, "cancel keeps the returning layout")
		print("PASS: ordinary landscape relaunch, persisted progress and developer isolation")
		return
	await tap(book.handbook, true)
	await tap(book.actions["personal-space"], true)
	check(wait_for(func(): return book.receipts.has("personal-space"), 240), "ordinary quiet watch earns Personal Space")
	await dismiss_result(book.SPACE)
	await tap(book.handbook, true)
	await tap(book.actions["humming"], true)
	actor.spatial.wander_time = 0.08
	check(wait_for(func(): return book.receipts.has("humming"), 480), "ordinary visual Humming earns a muted discovery")
	await dismiss_result(book.HUMMING)
	check(not actor.spatial.walking, "a requested hum finishes before an early autonomous walk")
	check(wait_for(func(): return actor.spatial.wander == actor.spatial.Wander.REST, 660), "autonomous wandering resumes after the requested hum")
	await earn_stretch()

	var previous_streak: int = actor.successful_poke_streak
	await tap(dock("Room"), true)
	await tap(room.arrange_button, true)
	await tap(room.add_buttons["bed-demo"], true)
	press_key(KEY_ENTER)
	await layout()
	check(room.positioning and room.preview != null and room.confirm_button.has_focus(), "keyboard starts and focuses the placement preview")
	if room.preview == null:
		return
	var before: Vector2 = room.preview.position
	press_key(KEY_DOWN)
	check(room.preview.position.y > before.y and items.visible_room().is_empty(), "arrow key moves only the preview")
	point_input(Vector2(8, 520), true)
	check(not room.candidate_valid and room.preview.modulate.g < 0.5, "blocked tap makes the preview red")
	press_key(KEY_ENTER)
	check(items.visible_room().is_empty(), "confirm cannot commit a blocked preview")
	point_input(Vector2(429, 958), false)
	check(room.candidate_valid, "pressing the floor positions the bed without a drag")
	press_key(KEY_ENTER)
	await layout()
	check(room.pieces.size() == 1 and actor.successful_poke_streak == previous_streak, "keyboard confirmation saves the bed without poking")

	await tap(room.add_buttons["stool-stock-demo"], true)
	press_key(KEY_ENTER)
	await layout()
	point_input(Vector2(148, 967), true)
	check(room.candidate_valid, "stool has a clear floor position")
	await capture_player("02-portrait-arrange")
	press_key(KEY_ENTER)
	await layout()
	check(room.pieces.size() == 2, "the same room retains both placed pieces")
	var solid_floor: Array = room.navigation_footprints().duplicate()
	await tap(room.add_buttons["woven-mat"], true)
	press_key(KEY_ENTER)
	await layout()
	point_input(Vector2(426, 980), true)
	check(room.candidate_valid, "woven mat can sit under a placed bed")
	press_key(KEY_ENTER)
	await layout()
	var mat: Array = room.pieces.values().filter(func(piece): return piece.record.item == "woven-mat")
	check(mat.size() == 1 and mat[0].z_index < actor.z_index and room.navigation_footprints() == solid_floor,
		"woven mat renders behind occupants and leaves navigation unchanged")
	await tap(room.arrange_actions.get_child(0), true)
	while book.notice_time > 0.0:
		book._process(book.NOTICE_SECONDS + 0.01)
	check(wait_for(func(): return book.receipts.has("sleeping"), 7800), "ordinary visible sleep earns Sleeping")
	await dismiss_result(book.SLEEPING)
	check(items.count("nightcap") == 1, "Sleeping commits exactly one Nightcap")
	check(actor.spatial.activity.docked_id() != "", "placed bed supports ordinary mattress sleep")
	await capture_player("05-portrait-mattress")
	await tap(dock("Wardrobe"), true)
	var wardrobe = book.settings.panel.get_node_or_null("WardrobeMenu")
	if wardrobe != null:
		await tap(wardrobe.tiles.get("head/day-cap"), true)
		await tap(wardrobe.tiles.get("neck/soft-scarf"), true)
		await capture_player("06-portrait-wardrobe")
		await tap(dock("Wardrobe"), true)
		check(wait_for(func(): return not actor.asleep, 1400), "ordinary nap ends before the outfit review")
		while book.notice_time > 0.0:
			book._process(book.NOTICE_SECONDS + 0.01)
		await capture_player("07-portrait-day-outfit")
		actor.use_adobe_idle = false
		actor.use_adobe_reactions = false
		tick(1)
		check(not actor.uses_authored_visual() and actor.attachments.equipped.has_all(["head", "neck"]),
			"the cap and scarf remain equipped in the procedural renderer")
		await capture_player("10-portrait-fallback-outfit")
		actor.use_adobe_idle = true
		actor.use_adobe_reactions = true
		tick(1)
		await tap(dock("Wardrobe"), true)
		await tap(wardrobe.tiles.get("head/nightcap"), true)
	check(items.visible().get("head") == "wear-nightcap" and store.flush(), "player equips and saves the earned Nightcap")
	print("PASS: ordinary portrait Store, muted discoveries, accessible Arrange and earned wardrobe")

func earn_stretch() -> void:
	# Schedule the real existing idle at an eligible slot, then interrupt it through normal input.
	check(wait_for(func(): return actor.active_idle == Blob.SpecialIdle.NONE, 280), "idle slot available for Stretch")
	IdleFixture.arm(actor, Blob.SpecialIdle.STRETCH, actor.idle_time + DT)
	tick(18)
	check(actor.active_idle == Blob.SpecialIdle.STRETCH, "scheduled natural Stretch begins")
	poke()
	check(not book.receipts.has(book.STRETCH) and items.count("soft-scarf") == 0, "interrupted Stretch has no reward")
	actor.next_idle_at = INF
	check(wait_for(func(): return actor.idle_time >= 4.5 and actor.reaction == Blob.Reaction.NONE and actor.active_idle == Blob.SpecialIdle.NONE and not actor.spatial.walking, 480),
		"the blob settles after the interruption")
	actor.last_special_idle = Blob.SpecialIdle.NONE
	IdleFixture.arm(actor, Blob.SpecialIdle.STRETCH, actor.idle_time + DT)
	tick(48)
	await capture_player("08-portrait-stretch")
	check(wait_for(func(): return book.receipts.has(book.STRETCH), 90), "fully observed Stretch earns the note")
	await dismiss_result(book.STRETCH)
	check(items.count("soft-scarf") == 1 and book.record(book.STRETCH) and items.count("soft-scarf") == 1,
		"Stretch records exactly one Soft Scarf")

func dock(title: String) -> Button:
	for entry in book.settings.extra_entries:
		if entry[0].text == title:
			return entry[0]
	return null

func press_key(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		view.push_input(event, true)

func capture_player(name: String) -> void:
	var destination := OS.get_environment("DTM_PLAYER_SCREENSHOTS")
	if destination.is_empty():
		return
	await RenderingServer.frame_post_draw
	check(view.get_texture().get_image().save_png(destination.path_join(name + ".png")) == OK, "captured " + name)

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
