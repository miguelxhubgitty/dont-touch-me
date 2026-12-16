extends "res://tests/room_activities.gd"
## Deterministic presentation audit on the real room. Only the isolated runner supplies this profile.
var output := ""
var section := ""
var samples := 0
var cuts := {}
var markers: Array[StringName] = []
var shot_center := Vector2.ZERO
var selected := ""

func run() -> void:
	var mode := OS.get_cmdline_user_args()[0]
	if not is_isolated_profile(mode):
		quit(1)
		return
	audio_cleanup.attach(self)
	output = OS.get_environment("DTM_CONTINUITY_FRAMES")
	selected = OS.get_environment("DTM_CONTINUITY_SHOTS")
	if not output.is_empty():
		root.unfocusable = true
	store = root.get_node("SaveStore")
	items = root.get_node("Customization")
	view = SubViewport.new()
	view.size = Vector2i(1280, 720) if "wide" in mode else Vector2i(720, 1280)
	view.handle_input_locally = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	actor = Game.instantiate()
	actor.use_adobe_idle = not mode.ends_with("fallback")
	actor.use_adobe_reactions = actor.use_adobe_idle
	view.add_child(actor)
	actor.set_process(false)
	book = actor.discovery
	motion = actor.spatial
	room = motion.furniture
	acts = motion.activities
	await layout()
	if book.store_open():
		await tap(book.m3.skip, true)
	actor.get_node("SoundHUD").hide()
	actor.intro_alpha = 0
	actor.rng.seed = 9
	actor.idle_rng.seed = 18
	actor.companion.rest.rng.seed = 9
	motion.wander_rng.seed = 18
	acts.rng.seed = 27
	if items.count(TABLE) == 0:
		check(items.grant(TABLE) == 0, "table fixture")
	if items.count(MAT) == 0:
		check(items.grant(MAT) == 0, "mat fixture")
	# Drive the real sound observer on this fixture's clock. CI substitutes short
	# silent samples so timing, budgets and duplicates are still observable.
	var sound = actor.room_sound
	sound.set_process(false)
	actor.audio_manager.muted = false
	actor.audio_manager.set_focused(true)
	sound.trace_enabled = true
	for cue in sound.events.values():
		if cue.streams.is_empty():
			var tone := AudioStreamWAV.new()
			tone.data = PackedByteArray([0, 0, 0, 0])
			cue.streams = [tone]
	actor.animation_marker.connect(func(cue): markers.append(cue))
	await locomotion()
	await naps()
	await expressions()
	await responses()
	await routines()
	quiet()
	shot("yawn_walk")
	actor.active_idle = Blob.SpecialIdle.YAWN
	actor.special_idle_started = actor.idle_time
	await step_frames(48)
	await step_frames(1, Vector2.RIGHT, "yawn_walk")
	check(actor._yawn_opening_ratio(actor.yawn_mouth) > 0.72, "walk picks up the open mouth")
	await step_frames(17, Vector2.RIGHT)
	check(actor.yawn_mouth.is_empty(), "mouth finishes closing on the stride")
	print("Continuity ", mode, " ", JSON.stringify(cuts), " markers ", markers.size())
	for edge in cuts:
		var change: Array = cuts[edge]
		check(change[0] < 0.045 and change[1] < 2.0 and change[2] < 0.027 and change[3] < 0.09
			and change[4] < 0.09 and change[5] < 1.0, "bounded pose change at " + edge + str(change))
	for cue in [&"pet.begin", &"pet.end", &"pet.more", &"pet.refuse", &"bed.land", &"bed.exit",
			&"zoom.launch", &"zoom.land", &"knit.roll"]:
		check(markers.count(cue) == 1, "single cue " + cue)
	for cue in [&"read.page", &"tea.sip", &"tea.blow", &"wake.stir"]:
		check(markers.count(cue) == 2, "two cues " + cue)
	check(markers.has(&"walk.step") and markers.has(&"zoom.step") and markers.has(&"snack.bite"), "visible contacts")
	check(markers.count(&"knit.stitch") == 9, "no needle sounds while watching the yarn")
	for id in ["read.page", "tea.blow", "tea.sip", "tea.cup", "snack.bite", "snack.chew", "knit.stitch",
			"knit.roll", "zoom.step", "zoom.land", "pet.refuse", "wake.stir", "walk.step"]:
		check(sound.trace.count(id) == markers.count(StringName(id)), "single playback per " + id)
	check(sound.trace.count("bed.enter") == 1 and sound.trace.count("pet.happy") == 1, "one landing and happy release")
	check(sound.trace.count("snack.bite") == 3 and sound.trace.count("snack.chew") == 3, "three audible bites and chews")
	print("Contacts ", sound.trace)
	print("Markers ", markers)
	print("Failures ", failures)
	await audio_cleanup.finish(self, 1 if failures else 0)

func quiet() -> void:
	actor.relationship.cancel()
	actor.relationship.welcomed = true
	actor.companion.interrupt()
	actor.companion.next_offer = INF
	actor.companion.rest.restart()
	actor.companion.rest.wake_remaining = 0
	actor.active_idle = Blob.SpecialIdle.NONE
	actor.annoyance = 0
	actor.blink_timer = 90
	actor.blink_remaining = 0
	actor.idle_gaze = Vector2.ZERO
	actor.gaze_timer = 90
	actor.next_idle_at = INF
	acts.next_at = INF
	motion.wander = motion.Wander.WAIT
	motion.wander_time = 90.0

func shot(label: String) -> void:
	section = label
	samples = 0
	shot_center = actor.get_global_transform_with_canvas() * actor.anchor - Vector2(0, 99)

func pose() -> Dictionary:
	var p = actor.display_pose
	if p != null:
		return {"shape": p.shape, "roll": p.roll, "gaze": p.look, "eye": p.aperture, "squint": p.contact, "lift": -p.offset}
	var authored: bool = actor.uses_authored_visual()
	return {"shape": actor.breathing.scale if authored else actor._fallback_body_scale(),
		"roll": actor.breathing.rotation if authored else actor.body_angle,
		"gaze": actor.eyes.position + Vector2(0, 113) if authored else actor.gaze,
		"eye": actor.eyes.scale.y if authored else actor.eye_open,
		"squint": actor.contact_squint, "lift": actor.anchor.y - actor.body_position.y - actor.reaction_elevation}

func step_frames(count: int, travel := Vector2.ZERO, edge := "") -> void:
	for i in range(count):
		if not output.is_empty():
			book.focused = true
			actor.set_process(false)
		var previous := pose()
		motion.move(actor, DT, travel, 0)
		actor.advance(DT)
		actor.room_sound._process(DT)
		if i == 0 and not edge.is_empty():
			measure(edge, previous)
			var count_before := markers.size()
			var displayed := pose()
			actor._update_pose()
			check(markers.size() == count_before and pose() == displayed, "repeat sample " + edge)
			var transform: Transform2D = actor.breathing.get_global_transform_with_canvas() if actor.uses_authored_visual() \
				else actor.get_global_transform_with_canvas() * actor.displayed_transform()
			var center := transform * Vector2(0, -72)
			check(actor.contains_touch(center), "visible center is touchable at " + edge)
		if not output.is_empty() and not section.is_empty() and section in selected.split(",") and samples % 2 == 0:
			view.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			var rect := Rect2i(Vector2i(shot_center) - Vector2i(297, 225), Vector2i(594, 450))
			if section == "bed":
				rect.position.y += 99
			elif section in ["read", "tea", "eat", "knit"]:
				var width := mini(view.size.x, 900)
				rect = Rect2i((view.size.x - width) / 2, int(shot_center.y) - 270, width, 540)
			elif section == "zoom":
				rect = Rect2i(Vector2i.ZERO, view.size)
			rect.position = rect.position.clamp(Vector2i.ZERO, view.size - rect.size)
			var frame := view.get_texture().get_image().get_region(rect)
			check(frame.save_png(output.path_join("%s-%04d.png" % [section, samples / 2])) == OK, "frame saved")
		samples += 1

func measure(label: String, previous: Dictionary) -> void:
	var now := pose()
	cuts[label] = [snappedf(previous.shape.distance_to(now.shape), 0.0001),
		snappedf(previous.gaze.distance_to(now.gaze), 0.01), snappedf(absf(previous.roll - now.roll), 0.001),
		snappedf(absf(previous.eye - now.eye), 0.001), snappedf(absf(previous.squint - now.squint), 0.001),
		snappedf(absf(previous.lift - now.lift), 0.01)]

func locomotion() -> void:
	quiet()
	actor.idle_time = 5.0
	actor.idle_stage = Blob.IdleStage.AWAKE
	actor.active_idle = Blob.SpecialIdle.STRETCH
	actor.special_idle_started = 5.0
	shot("walk")
	await step_frames(49)
	await step_frames(23, Vector2.RIGHT, "stretch_walk")
	await step_frames(21, Vector2.LEFT, "reverse")
	await step_frames(25, Vector2.ZERO, "stop")
	check(not motion.walking and is_zero_approx(motion.walk_hop), "walk lands")
	for idle in [Blob.SpecialIdle.HUMMING, Blob.SpecialIdle.YAWN, Blob.SpecialIdle.MICROSLEEP, Blob.SpecialIdle.FIGHTING_SLEEP]:
		quiet()
		actor.active_idle = idle
		actor.special_idle_started = actor.idle_time
		shot(Blob.SpecialIdle.keys()[idle].to_lower())
		await step_frames(48)
		if idle == Blob.SpecialIdle.YAWN:
			actor.begin_reaction(Blob.Reaction.SQUISH, actor.anchor)
			await step_frames(65)
		else:
			await step_frames(9, Vector2.RIGHT, Blob.SpecialIdle.keys()[idle])
			await step_frames(21, Vector2.LEFT)
			await step_frames(18)

func naps() -> void:
	for bed in [false, true]:
		quiet()
		if bed:
			await place_only("bed-demo")
		actor.idle_time = 18.0
		actor.companion.rest.awake_seconds = -actor.companion.timing.drowsy_seconds + 0.54
		actor.idle_stage = Blob.IdleStage.FALLING_ASLEEP
		shot("bed" if bed else "floor")
		for frame in range(300):
			var previous := pose()
			await step_frames(1)
			if actor.asleep:
				measure(section + "_sleep", previous)
				break
		check(actor.asleep and (not motion.activity.docked_id().is_empty()) == bed, "correct support on sleep")
		await step_frames(36)
		actor.active_idle = Blob.SpecialIdle.SLEEP_TWITCH
		actor.special_idle_started = actor.idle_time
		await step_frames(36)
		actor.companion.rest.nap_elapsed = actor.companion.timing.nap_seconds - 0.001
		await step_frames(1, Vector2.ZERO, section + "_wake")
		await step_frames(63)
		check(not actor.asleep and motion.activity.support == 0.0, "natural wake on floor")
	section = ""
	await place_only("")

func expressions() -> void:
	quiet()
	var r = actor.relationship
	r.facts = {"approached": true, "gave_space": true}
	r.comfortable_at_start = true
	r._enter(r.Phase.NEAR)
	shot("pet")
	await step_frames(32)
	r._enter(r.Phase.PET)
	r.pet_pose = 0.72
	for i in range(54):
		r.rub_direction = Vector2.RIGHT if i < 27 else Vector2.LEFT
		r.rub_strength = 1.0
		await step_frames(1, Vector2.ZERO, "pet_begin" if i == 0 else "")
	check(r.phase == r.Phase.PET and actor.contact_squint > 0.95, "sustained petting")
	r._finish_contact()
	check(r.phase == r.Phase.MORE, "asks for more")
	await step_frames(30, Vector2.ZERO, "more")
	r.cancel()
	await step_frames(24, Vector2.ZERO, "release")
	r._enter(r.Phase.SPACE)
	r._reject_rub(1.0)
	await step_frames(72)
	check(not r.is_retreating(), "retreat settles")

func responses() -> void:
	quiet()
	shot("pokes")
	for which in [Blob.Reaction.DONT, Blob.Reaction.FLATTEN, Blob.Reaction.IRRITATED, Blob.Reaction.SIGN]:
		var previous := pose()
		actor.begin_reaction(which, actor.anchor)
		measure(Blob.Reaction.keys()[which], previous)
		await step_frames(36)
	await step_frames(96)
	section = ""
	for which in Blob.DURATIONS:
		quiet()
		actor.begin_reaction(which, actor.anchor)
		var length := ceili(Blob.DURATIONS[which] / DT)
		await step_frames(length + 1)
		check(actor.reaction == Blob.Reaction.NONE, "reaction duration " + Blob.Reaction.keys()[which])
		await step_frames(36)

func routines() -> void:
	for pair in [[Kind.READ, STOOL, "book"], [Kind.TEA, TABLE, "cup"], [Kind.EAT, MAT, "plate"], [Kind.KNIT, STOOL, "yarn"], [Kind.ZOOM, "", ""]]:
		quiet()
		if pair[1] == "":
			await place_only("", Vector2.ZERO)
		else:
			await stage(pair[1], pair[2])
		ready_quiet(Kind.NONE, pair[0])
		shot(Kind.keys()[pair[0]].to_lower())
		await step_frames(1)
		check(acts.kind == pair[0], "starts " + section)
		for frame in range(800):
			var phase: int = acts.phase
			var previous := pose()
			await step_frames(1)
			if phase != acts.phase:
				measure(section + "_" + APhase.keys()[acts.phase], previous)
			if not acts.active():
				break
		check(acts.completed == pair[0], "completes " + section)
		await step_frames(18)
		section = ""
