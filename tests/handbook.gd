extends "res://tests/discovery.gd"

var onboarding: Node

func run() -> void:
	if not Hooks.playtest_allowed(OS.is_debug_build(), OS.get_environment("DTM_TEST_PROFILE"), OS.get_user_data_dir()):
		quit(1)
		return
	audio_cleanup.attach(self)
	store = root.get_node("SaveStore")
	items = root.get_node("Customization")
	var mode := OS.get_cmdline_user_args()[0]
	view = SubViewport.new()
	view.size = Vector2i(1280, 720) if mode in ["returning", "skip", "uncertain"] else Vector2i(432, 768)
	view.handle_input_locally = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	actor = Game.instantiate()
	actor.use_adobe_idle = mode != "returning"
	actor.use_adobe_reactions = mode != "returning"
	view.add_child(actor)
	actor.set_process(false)
	actor.rng.seed = 9
	actor.idle_rng.seed = 18
	if actor.spatial != null:
		actor.spatial.wander_rng.seed = 18
	book = actor.discovery
	onboarding = book.m3 if book != null else null
	await layout()
	if mode == "isolation":
		check(onboarding == null, "M3 flag alone keeps the normal game mode")
	elif onboarding == null:
		check(false, "M3 is active")
	else:
		match mode:
			"fresh": await fresh_store()
			"complete": await first_discovery()
			"returning": await returning()
			"quiet": await quiet_discovery()
			"skip":
				check(onboarding.store_card.visible, "wide fresh profile has Store")
				await capture("store-wide")
				await press(KEY_ESCAPE)
				check(not onboarding.store_card.visible and not onboarding.guiding and onboarding.help.is_visible_in_tree(), "Escape skips both Store and guide")
				check(book.receipts.get(onboarding.CHOICE) == onboarding.DISMISSED, "skipping is saved")
			"skipped":
				check(not onboarding.store_card.visible and not onboarding.guiding, "skip survives a new process")
				await open_help()
				await tap(onboarding.replay)
				check(onboarding.guiding and onboarding.replaying, "skipped player can replay")
				await tap(onboarding.skip_guide)
				check(book.receipts.get(onboarding.CHOICE) == onboarding.DISMISSED, "replay keeps prior first-visit choice")
			"uncertain":
				check(not store.can_write(book.SECTION) and not onboarding.store_card.visible, "future-version discoveries go straight to the room")
				await open_help()
	print("M3 %s: %d failure(s)" % [mode, failures])
	await audio_cleanup.finish(self, 1 if failures else 0)

func press(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = pressed
		view.push_input(event, true)
	await layout()

func fresh_store() -> void:
	check(onboarding.store_card.visible and not book.prompt.visible and actor.audio_manager.muted, "fresh M3 uses the Store with sound off")
	check(onboarding.meet.has_focus() and not onboarding.help.is_visible_in_tree(), "Store focuses its primary action and covers room controls")
	await capture("store")
	actor.advance(5.0)
	check(actor.idle_time == 0.0 and actor.companion.room_time == 0.0, "modal Store pauses the actor and companion clocks")
	poke()
	check(actor.successful_poke_streak == 0, "Store consumes room touches")
	await press(KEY_ENTER)
	check(not onboarding.store_card.visible and onboarding.hint.visible and onboarding.help.is_visible_in_tree(),
		"keyboard Meet opens the room and guide")
	check(book.receipts.get(onboarding.CHOICE) == onboarding.GUIDED, "guided choice is already durable")

func first_discovery() -> void:
	check(not onboarding.store_card.visible and onboarding.guiding and onboarding.hint.visible, "unfinished guide resumes without replaying the Store")
	await capture("guide")
	await tap(onboarding.watch)
	check(book.hum_requested, "guide queues the existing Humming action")
	check(wait_for(func(): return book.receipts.has(book.HUMMING), 1800), "muted natural Humming registers")
	await layout()
	check(onboarding.reveal.is_visible_in_tree() and onboarding.revealed == book.HUMMING, "saved discovery offers a link to its entry")
	var partner: Node = actor.companion
	partner.next_offer = partner.room_time
	check(not partner.try_offer(), "pending discovery prevents a simultaneous invitation")
	await tap(onboarding.reveal, true)
	check(book.book_scroll.get_global_rect().encloses(book.entries[book.HUMMING].get_global_rect()),
		"first Handbook link displays the focused discovery")
	await press(KEY_ESCAPE)
	onboarding._show_entry(book.HUMMING)
	await layout()
	await check_furniture_from_discovery()
	await tap(onboarding.reveal, true)
	check(book.book.is_visible_in_tree() and book.entries[book.HUMMING].has_focus(), "discovery link focuses the actual note")
	await capture("discoveries")
	var bounds: Rect2 = book.settings.panel.get_global_rect()
	check(Rect2(Vector2.ZERO, Vector2(view.size)).encloses(bounds), "portrait book stays inside the HUD (%s)" % bounds)
	poke()
	check(actor.successful_poke_streak == 0 and actor.audio_manager.muted, "book navigation and touches do not poke or toggle audio")
	await press(KEY_ESCAPE)
	check(not book.panel_open() and book.handbook.has_focus(), "Escape returns focus to the Handbook button")
	book._process(book.NOTICE_SECONDS)
	check(wait_for(func(): return partner.phase == partner.Phase.OFFER, 650),
		"the invitation can appear at a calm opening after the discovery prompt and notice are done")

func check_furniture_from_discovery() -> void:
	var room: Node = actor.spatial.furniture
	var button: Button
	for entry in book.settings.extra_entries:
		if entry[0].text == "Room":
			button = entry[0]
	await tap(button, true)
	var style: StyleBoxFlat = book.settings.panel.get_theme_stylebox("panel")
	check(style.bg_color.a == 1.0, "furniture menu is opaque")
	await tap(room.tiles["bed-demo"], true)
	check(room.arranging and room.pending_item == "bed-demo", "mouse tile enters Arrange and selects its furniture")
	check(not onboarding.hint.visible and not book.toast.visible and "Start a drag on the floor" in room.arrange_note.text,
		"Arrange clears the discovery prompt and tells the player where to drag")
	await tap(room.arrange_actions.get_child(0), true)
	check(not room.arranging and onboarding.reveal.is_visible_in_tree(), "Done restores the pending discovery link")

func open_help() -> void:
	await tap(onboarding.help, true)
	check(not book.book.is_visible_in_tree() and onboarding.replay.has_focus(), "Help owns and focuses replay independently")

func quiet_discovery() -> void:
	await tap(onboarding.meet)
	await tap(book.handbook, true)
	await tap(book.actions[book.SPACE])
	tick(180)
	await layout()
	check(book.receipts.has(book.SPACE) and not book.receipts.has(book.HUMMING), "first discovery can be Personal Space")
	check(onboarding.revealed == book.SPACE and not onboarding.guiding, "alternate first discovery completes the guide")
	await open_help()
	await press(KEY_ESCAPE)
	check(book.new_notes.has(book.SPACE), "opening the Help card does not mark discoveries read")

func returning() -> void:
	check(not onboarding.store_card.visible and not onboarding.guiding, "old progress enters the room directly")
	var before: Dictionary = {"discoveries": book.receipts.duplicate(true), "inventory": items.data.duplicate(true),
		"companion": actor.companion.memory.duplicate(true)}
	check(before.discoveries.has("humming") and items.count("nightcap") == 1 and actor.companion.preferred_tune() == "step-up",
		"returning profile retains real discoveries, reward, and learned preference")
	await tap(book.handbook)
	var page_top: float = book.settings.panel.get_global_rect().position.y
	for title in onboarding.expanded.SECTIONS:
		onboarding.expanded.scroll.scroll_vertical = 0
		await layout()
		await tap(onboarding.expanded.index[title])
		check(onboarding.expanded.headings[title].has_focus(), "section index focuses " + title)
		check(is_equal_approx(page_top, book.settings.panel.get_global_rect().position.y), "Handbook tabs stay in place while switching")
		if title in ["Preferences", "Memories"]:
			await capture(title.to_lower())
	check("Step Up" in onboarding.expanded.preference.text and "Step Up" in onboarding.expanded.memory.text,
		"the sections show the saved preference and remembered duet")
	var bounds: Rect2 = book.settings.panel.get_global_rect()
	check(Rect2(Vector2.ZERO, Vector2(view.size)).encloses(bounds), "landscape Handbook stays on-screen")
	await press(KEY_ESCAPE)
	await observation()
	await open_help()
	await capture("help")
	await press(KEY_ESCAPE)
	check(onboarding.help.has_focus(), "closing the book restores Help focus")
	await open_help()
	await press(KEY_ENTER)
	check(onboarding.replaying and onboarding.watch.text == "Invite a hum", "keyboard replay reads the existing discovery")
	await tap(onboarding.watch)
	check(wait_for(func(): return onboarding.revealed == book.HUMMING, 1100), "actual completed replay points to the saved note")
	check(book.receipts == before.discoveries and items.data == before.inventory and actor.companion.memory == before.companion,
		"replay leaves receipts, inventory, and learned preferences intact")

func observation() -> void:
	var hud: Node = book.settings.get_parent()
	await tap(book.settings, true)
	check(book.settings.settings_menu.is_visible_in_tree(), "Settings has its own page")
	for child in book.settings.settings_menu.get_children():
		if child is Button and child.text == "Accessibility":
			await tap(child, true)
			break
	var observe: Button
	for menu in book.settings.panel.get_children():
		if menu.visible:
			for child in menu.get_children():
				if child is Button and child.text == "Observe without HUD":
					observe = child
	await tap(observe, true)
	check(hud.observing and not hud.customization_bar.visible and hud.restore.visible and not book.panel_open(),
		"observation dismisses the page and hides the dock")
	var clock: float = actor.companion.room_time
	tick(15)
	check(actor.companion.room_time > clock, "observation leaves ordinary room time running")
	await press(KEY_ESCAPE)
	check(not hud.observing and hud.customization_bar.visible and not hud.restore.visible,
		"Escape restores the dock")

func capture(name: String) -> void:
	var folder := OS.get_environment("DTM_M3_CAPTURE")
	if not folder.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		check(view.get_texture().get_image().save_png(folder.path_join(name + ".png")) == OK, "save rendered review frame")
