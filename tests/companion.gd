extends "res://tests/discovery.gd"
## Drive the real scene and use the same viewport input as the discovery tests.

const Companion := preload("res://scripts/companion.gd")
const Phase := Companion.Phase
var partner: Node

func tick(count: int) -> void:
	for i in range(count):
		if book.celebrating() and book.reveal.current in [book.SLEEPING, book.STRETCH]:
			book.reveal.later.pressed.emit() # Incidental rewards during long cooldowns.
		super.tick(1)
		book._process(DT)

func run() -> void:
	var mode := OS.get_cmdline_user_args()[0]
	if not is_isolated_profile(mode):
		quit(1)
		return
	audio_cleanup.attach(self)
	store = root.get_node("SaveStore")
	items = root.get_node("Customization")
	view = SubViewport.new()
	view.size = Vector2i(432, 768) if mode == "duet" else Vector2i(1280, 720)
	if mode in ["player-duet", "player-tune"]:
		view.size = Vector2i(720, 1280)
	view.handle_input_locally = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	actor = Game.instantiate()
	actor.use_adobe_idle = mode != "bed"
	actor.use_adobe_reactions = mode != "bed"
	view.add_child(actor)
	actor.set_process(false)
	actor.rng.seed = 9
	actor.idle_rng.seed = 18
	partner = actor.companion
	book = actor.discovery
	await layout()
	if mode == "isolation":
		check(partner == null and actor.spatial == null, "companion flag alone does not enable developer features")
	elif partner == null:
		check(false, "companion playtest active")
	else:
		partner.rest.rng.seed = 9
		match mode:
			"player-tune": await first_tune()
			"player-catchup": await catch_up()
			"player-duet":
				actor.spatial.wander_rng.seed = 18
				await tap(book.m3.skip, true)
				await visit()
				await place_reward_table()
			"player-memory":
				if book.celebrating():
					await dismiss_result(book.DUET) # recovered legacy reward
				check(not book.store_open() and partner.preferred_tune() == "step-up"
					and partner.memory.last.get("tune") == "step-up", "ordinary restart keeps the learned tune and shared memory")
				check(items.count("side-table") == 1 and book.receipts.has(book.DUET), "one table and duet receipt restore")
				check(wait_for(func(): return partner.phase == Phase.OFFER, 1600), "returning blob offers a familiar tune naturally")
				check(partner.familiar_offer and partner.tune == "step-up" and "again?" in partner.caption.text,
					"returning offer makes the saved preference visible")
				await capture_player("09-landscape-familiar-tune")
				await tap(partner.offer_row.get_child(1), true)
				check(partner.phase == Phase.ROOM and items.count("side-table") == 1, "declining the familiar offer preserves autonomy and reward")
				await tap(book.handbook, true)
				book.m3.expanded.open_section("Discoveries", book.DUET)
				await layout()
				book.book_scroll.ensure_control_visible(book.actions[book.DUET])
				await layout()
				await capture_player("11-landscape-duet-reward")
				await tap(book.actions[book.DUET], true)
				check(book.settings.panel_anchor.text == "Room", "the duet reward links to Room")
			"duet": await visit()
			"resume": await resume()
			"floor": await floor_rest()
			"bed": await bed_rest()
	await audio_cleanup.finish(self, 1 if failures else 0)

func first_tune() -> void:
	var guide = book.m3
	var stage = book.reveal
	var sound = actor.room_sound
	sound.trace_enabled = true
	actor.audio_manager.set_focused(true)
	actor.audio_manager.muted = false
	await tap(guide.meet, true)
	check("0 of 2" in guide.goal.text and "Side Table" in guide.instruction.text, "first goal explains the prize")
	await capture_player("goal")
	await tap(guide.watch, true)
	check(wait_for(book.celebrating, 720), "visual hum opens the first result")
	if not book.celebrating():
		return
	await layout()
	check(stage.current == book.HUMMING and stage.use_now.text == "Choose a tune", "Humming links to Activities")
	check_reveal_audio("achievement")
	await reveal_frames("hum")
	var before: float = actor.clock
	var room_time: float = partner.room_time
	poke()
	press_key(KEY_G)
	actor.advance(9.0)
	check(actor.clock == before and partner.room_time == room_time and actor.successful_poke_streak == 0, "celebration holds room input and both clocks")
	await tap(stage.use_now)
	check(partner.activity_menu.is_visible_in_tree(), "shortcut opens the real tune choices")
	await capture_player("choices")
	await tap(partner.mode_button)
	await tap(partner.activity_menu.get_child(2).get_child(1), true)
	check(partner.untimed and partner.phase == Phase.LISTEN, "ordinary choice accepted")
	await answer_untimed()
	await layout()
	check(book.celebrating() and stage.current == book.DUET and items.count("side-table") == 1, "duet celebration is tied to the saved reward")
	if not book.celebrating():
		return
	check_reveal_audio("reward.reveal")
	await reveal_frames("table")
	await tap(stage.use_now, true)
	check(sound._result_voice == null and not stage.chime.playing, "Place now ends the reveal sound")
	actor.audio_manager.muted = true
	var room = actor.spatial.furniture
	check(room.arranging and room.pending_item == "side-table", "Place now preselects the table")
	await capture_player("arrange")
	press_key(KEY_ESCAPE)
	press_key(KEY_ESCAPE)
	await layout()
	check(not room.arranging and items.available_to_place("side-table") == 1, "cancelling leaves the table in inventory")
	await tap(book.handbook, true)
	await layout()
	check("2 of 2" in guide.expanded.progress.text, "achievement survives cancelling placement")
	await capture_player("progress")
	press_key(KEY_ESCAPE)
	await layout()
	# Leave an earned item unseen and exit. The next process must show it once.
	var hud = actor.get_node("SoundHUD")
	hud.set_observation(true)
	check(book.record(book.SLEEPING), "receive an item in observation")
	await layout()
	check(not book.celebrating() and book.receipts[book.SLEEPING].has("pending"), "observation defers results")
	check(store.flush(), "pending discovery saved")

func check_reveal_audio(id: String) -> void:
	var sound = actor.room_sound
	var stage = book.reveal
	check(sound._music_held(), "reveal holds the background track")
	stage._process(stage.REVEAL_BEAT)
	stage._process(0.0)
	sound._process(DT)
	check(not sound.trace.has("discovery.found"), "no receipt jingle underneath " + id)
	if sound.events[id].streams.is_empty():
		check(stage.pending_cue.is_empty() and not sound.trace.has(id), "no licensed cue on fallback")
	else:
		check(sound.trace.count(id) == 1 and not stage.chime.playing, "one purchased " + id)
		check(sound._result_voice != null and sound._result_voice.bus == "UserSFX", "licensed result on saved UI bus")

func catch_up() -> void:
	var stage = book.reveal
	check(book.celebrating() and stage.current == book.SLEEPING and items.count("nightcap") == 1,
		"new process catches up on an unseen item")
	if not book.celebrating():
		return
	await reveal_frames("cap")
	await tap(stage.use_now, true)
	check(items.visible().get("head") == "wear-nightcap" and items.count("nightcap") == 1, "Wear now equips a single earned item")
	check(not book.receipts[book.SLEEPING].has("pending"), "acknowledged item has no reminder")
	book._process(4)
	var hud = actor.get_node("SoundHUD")
	if not OS.get_environment("DTM_TUNE_FRAMES").is_empty():
		hud.reduce_motion = false
	else:
		hud.reduce_motion = true
	check(book.record(book.STRETCH), "second reward committed")
	await layout()
	if hud.reduce_motion:
		check(book.celebrating() and stage.elapsed == stage.END and not stage.chime.playing, "reduced motion and mute give immediate static result")
	else:
		await reveal_frames("scarf")
	press_key(KEY_ESCAPE)
	await layout()
	check(not book.celebrating() and book.record(book.STRETCH) and items.count("soft-scarf") == 1, "escape preserves one accessory")
	check(store.flush(), "user choice saved")

func reveal_frames(prefix: String) -> void:
	var result = book.reveal
	var bounds := Rect2(Vector2.ZERO, Vector2(view.size))
	var bottom := 0.0
	for control in [result.badge, result.title, result.prize, result.detail, result.row]:
		var rect: Rect2 = control.get_global_rect()
		check(bounds.encloses(rect) and rect.position.y >= bottom, "reward text and actions fit in order: %s %s" % [prefix, rect])
		bottom = rect.end.y
	check(result.title.get_global_rect().end.y < view.size.y / 2.0 - 20 - result._radius(), "art clears the title")
	var folder := OS.get_environment("DTM_TUNE_FRAMES")
	if folder.is_empty():
		return
	var stage = book.reveal
	stage.set_process(false)
	check(stage.chime.stream.save_to_wav(folder.path_join("answer.wav")) == OK, "preview score")
	for frame in range(46):
		stage.elapsed = frame / 30.0
		stage.queue_redraw()
		await RenderingServer.frame_post_draw
		check(view.get_texture().get_image().save_png(folder.path_join("%s-%02d.png" % [prefix, frame])) == OK, "preview frame")
	if prefix == "scarf":
		for frame in range(90):
			stage.elapsed = 0.27 + frame * 0.002
			stage.queue_redraw()
			await RenderingServer.frame_post_draw
	stage.set_process(true)

func visit() -> void:
	check(actor.audio_manager.muted and not partner.knows_hum(), "fresh muted room needs the Humming discovery")
	check(not partner.activities.visible, "locked Activities has no dock control")
	await tap(book.handbook)
	await tap(book.actions["humming"])
	check(wait_for(partner.knows_hum, 600), "full solo hum still earns T02")
	if items.player_session:
		await dismiss_result(book.HUMMING)
	check(partner.activities.visible, "Humming unlocks the independent Activities menu")
	check(wait_for(func(): return partner.phase == Phase.OFFER, 1600), "blob initiates the duet")
	check(partner.room_time >= partner.timing.first_offer_at, "first offer waits at least eighteen seconds")
	await layout()
	await tap(partner.offer_row.get_child(0), true)
	check(partner.phase == Phase.LISTEN and not partner.chosen, "accept a spontaneous offer")
	await answer_timed()
	check(not partner.memory.last.is_empty() and partner.memory.choices.is_empty(), "spontaneous duet records a memory without teaching a preference")
	if items.player_session:
		var promoted: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(store.save_path)).sections
		check(promoted.companion.data.last == partner.memory.last
			and promoted.discoveries.data[book.DUET].reward == "side-table"
			and promoted.customization.data.owned["side-table"] == 1,
			"one real save promotion contains the first duet memory, note and table")
		await dismiss_result(book.DUET)
	var prior: Dictionary = partner.memory.duplicate(true)
	partner._finish()
	check(partner.memory == prior, "repeated finalize keeps the same record")
	check(wait_for(func(): return partner.phase == Phase.OFFER, 6800), "second spontaneous invitation after cooldown and rest")
	await layout()
	await tap(partner.offer_row.get_child(1))
	check(partner.phase == Phase.ROOM and is_equal_approx(partner.next_offer - partner.room_time, 54.0), "Later dismisses the offer and starts its cooldown")
	await ask_for_step_up()
	check(partner.phase == Phase.ROOM and partner.memory == prior, "requested too soon and declined without a memory change")
	var retry := "Maybe later. Give it a short break, then ask again."
	check(book.message.text == retry or retry in book.notices, "cooldown refusal tells the player when to retry")
	for index in range(2):
		check(wait_for(func(): return partner.room_time >= partner.next_ask and partner._free(), 5500), "blob can eventually accept the player's request")
		await ask_for_step_up(index == 0)
		check(partner.phase == Phase.LISTEN and partner.chosen and partner.untimed, "player-selected tune begins in untimed mode")
		await answer_untimed()
	check(partner.preferred_tune() == "step-up" and partner.memory.choices == ["step-up", "step-up"], "two explicit duets learn the preference")
	check(wait_for(func(): return partner.phase == Phase.OFFER, 6500), "learned preference gets a later offer")
	check(partner.tune == "step-up", "learned tune influences the next offer")
	await layout()
	await tap(partner.offer_row.get_child(0))
	prior = partner.memory.duplicate(true)
	poke()
	check(partner.phase == Phase.ROOM and actor.reaction != Blob.Reaction.NONE and partner.memory == prior,
		"accepted poke stops the duet and preserves the prior memory")
	print("PASS: mutual invitations, timed and untimed duets, learned preference, and normal poke interruption")

func place_reward_table() -> void:
	var room = actor.get_node("RoomFurniture")
	check(items.count("side-table") == 1, "repeat duets never duplicate the table")
	await tap(dock("Room"), true)
	await tap(room.arrange_button, true)
	await tap(room.add_buttons.get("side-table"), true)
	press_key(KEY_ENTER)
	await layout()
	point_input(Vector2(512, 943), true)
	check(room.candidate_valid, "earned side table fits in the room")
	press_key(KEY_ENTER)
	await layout()
	check(room.navigation_footprints().size() == 1, "the side table has a solid navigation footprint")
	await tap(room.arrange_actions.get_child(0), true)
	check(store.flush(), "side-table placement persisted")

func ask_for_step_up(enable_untimed := false) -> void:
	await tap(partner.activities)
	if enable_untimed:
		await tap(partner.mode_button)
	await tap(partner.activity_menu.get_child(2).get_child(1))

func answer_timed() -> void:
	check(wait_for(func(): return partner.phase == Phase.REPLY, 250), "timed handoff reaches the reply")
	check(partner.phase_time < 0.08, "before the first response window")
	partner.play_note(0)
	check(partner.reply[0] == -1, "early press does not count")
	tick(7)
	await layout()
	check(partner.note_slots[0].has_theme_stylebox_override("normal") and partner.low.size.y >= 56.0,
		"timed reply highlights the active slot and gives the note a larger target")
	await capture("timed")
	await tap(partner.low)
	check(partner.reply[0] == 0 and actor.successful_poke_streak == 0, "one note enters the timed slot without a poke")
	await tap(partner.high, true)
	check(partner.reply[0] == 0, "second press in slot is ignored")
	check(wait_for(func(): return partner.phase == Phase.ROOM, 1300), "timed duet finishes without needing perfect replies")

func answer_untimed() -> void:
	for round_number in range(3):
		check(wait_for(func(): return partner.phase == Phase.REPLY, 325), "untimed handoff reaches the reply")
		tick(181)
		check(partner.phase == Phase.REPLY and partner.reply == [-1, -1, -1], "untimed response waits")
		await layout()
		if round_number == 0:
			await capture("untimed")
			await tap(partner.low, true)
			check(partner.reply[0] == 0, "untimed answer ignores the beat deadline")
		await tap(partner.skip_reply)
	check(wait_for(func(): return partner.phase == Phase.ROOM, 100), "untimed duet finishes using Pass")

func resume() -> void:
	check(not actor.asleep and partner.phase == Phase.ROOM and partner.room_time == 0.0, "restart restores no transient activity")
	check(partner.preferred_tune() == "step-up", "a real restart keeps the preference")
	await tap(partner.activities)
	await capture("memory")
	var handbook_bounds: Rect2 = book.settings.panel.get_global_rect()
	check(Rect2(Vector2.ZERO, Vector2(view.size)).encloses(handbook_bounds) and handbook_bounds.end.y <= book.settings.get_parent().customization_bar.position.y,
		"wide Activities menu stays above the bottom controls (%s, dock %s)" % [handbook_bounds, book.settings.get_parent().customization_bar.position])
	check("Last duet: Step Up" in partner.journal.text and "Often offers Step Up" in partner.journal.text, "wide Activities menu shows saved memory and preference")
	var prior: Dictionary = partner.memory.duplicate(true)
	check(book.receipts.has("humming") and items.count("nightcap") == 1, "existing T02 discoveries and earned reward survive")
	await ask_for_retry(prior)

func ask_for_retry(prior: Dictionary) -> void:
	await tap(partner.activity_menu.get_child(2).get_child(0))
	check(partner.phase == Phase.LISTEN, "player can ask again after restart")
	actor.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	actor.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	actor.set_process(false)
	check(partner.phase == Phase.ROOM and partner.memory == prior, "focus interruption keeps the previous completed record")
	check(wait_for(func(): return partner.room_time >= partner.next_ask and partner._free(), 1200), "activity can resume after focus")
	partner.ask("up-and-back")
	view.size = Vector2i(1024, 720)
	actor._resize()
	check(partner.phase == Phase.ROOM and partner.memory == prior, "resize interrupts cleanly")
	check(wait_for(func(): return partner.room_time >= partner.next_ask and partner._free(), 1200), "activity can resume after resize")
	partner.ask("up-and-back")
	var file := FileAccess.open(store.save_path, FileAccess.READ_WRITE)
	file.seek_end()
	file.store_string("\n")
	file.close()
	await answer_timed()
	check(partner.memory == prior and not store.saving_enabled, "stale save refuses both the memory and preference changes")
	print("PASS: relaunch, focus and resize interruption, and stale memory write refusal")

func floor_rest() -> void:
	partner.rest.awake_seconds = 72.0
	tick(1081)
	check(not actor.asleep and not partner.rest.drowsy(), "quiet at eighteen seconds stays awake")
	var before: float = partner.room_time
	await tap(book.handbook)
	tick(120)
	check(partner.room_time == before, "menus pause the rest clock")
	book.dismiss_book()
	tick(3720 - 1081)
	check(not actor.asleep, "awake period has not expired at 62 seconds")
	check(wait_for(func(): return partner.rest.drowsy(), 660), "quiet becomes drowsy around 72 seconds")
	tick(420)
	poke()
	tick(125)
	check(not actor.asleep and partner.rest.drowsy(), "an accepted poke delays rest without resetting drowsiness")
	check(wait_for(func(): return actor.asleep, 650), "floor sleep follows a quiet gap")
	var slept_at: float = partner.room_time
	tick(53)
	check(items.count("nightcap") == 0, "nightcap needs the full visible sleep observation")
	tick(3)
	check(items.count("nightcap") == 1, "T02 sleep observation still grants one cap")
	tick(1016)
	check(actor.asleep, "nap lasts the configured eighteen seconds")
	check(wait_for(func(): return not actor.asleep, 20), "floor nap ends without a poke")
	check(actor.reaction == Blob.Reaction.NONE and partner.rest.wake_remaining > 0.0, "natural wake opens eyes without the poke reaction")
	print("PASS: floor sleep at %.2f room seconds after a late poke, then natural wake after %.2f seconds" %
		[slept_at, partner.room_time - slept_at])

func bed_rest() -> void:
	check(actor.spatial != null and items.place_furniture("bed-demo") == 0, "bed fixture equips the existing furniture")
	await layout()
	var motion = actor.spatial
	motion.depth = -90.0
	actor.set_spatial_ground(Blob.SpatialMovement.project_ground(Vector2(0, motion.depth), actor.last_size))
	partner.rest.awake_seconds = -partner.timing.drowsy_seconds
	actor.idle_time = 9.0
	check(wait_for(func(): return actor.asleep, 230), "M2 uses existing bed approach and entry")
	check(motion.activity.phase == motion.activity.Phase.SLEEP and motion.activity.support > 0.0, "mattress sleep is supported")
	check(wait_for(func(): return not actor.asleep, 1090), "natural bed wake after the nap")
	check(motion.activity.phase == motion.activity.Phase.EXIT and not motion.activity.startled, "bed wake uses the elevated exit without startle")
	check(wait_for(func(): return motion.activity.phase == motion.activity.Phase.NONE, 60), "exit safely reaches the floor")
	check(items.count("nightcap") == 1, "bed sleep earns the same one-time Nightcap")
	print("PASS: M2 bed sleep and natural elevated exit in the procedural renderer")

func capture(tag: String) -> void:
	var folder := OS.get_environment("DTM_M2_CAPTURE")
	if not folder.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var frame := view.get_texture().get_image()
		check(frame.save_png(folder.path_join("%s-%dx%d.png" % [tag, view.size.x, view.size.y])) == OK, "save rendered review frame")
