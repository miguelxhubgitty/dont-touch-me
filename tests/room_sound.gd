extends SceneTree
## Room soundscape (plans/audio-pass.md): bank/manifest consistency, the fallback without the
## purchased files, mute and pause gating, take variation, the character budget, one UI sound per
## frame, music stepping aside for melodies, and the event map's optional licensed takes.
var audio_cleanup = preload("res://tests/audio_test_cleanup.gd").new()
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		print("FAIL: ", label)

func tone() -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	stream.data = PackedByteArray()
	stream.data.resize(2205 * 2)
	return stream

func run() -> void:
	audio_cleanup.attach(self)
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/audio/licensed_audio.json"))
	var listed := {}
	for entry in manifest.files:
		listed["res://audio/licensed/" + entry.out] = true
	for source in manifest.sources.values():
		check(str(source.sha256).length() == 64 and source.license != "", "source recorded: " + source.title)
	var bank: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://audio/room_sounds.json"))
	var events_map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://audio/blob_events.json"))
	var referenced := []
	for cue in bank.events.values():
		referenced.append_array(cue.takes)
		check(cue.bus in ["CharacterSFX", "UserSFX"], "event bus is a saved-volume bus")
	referenced.append_array(bank.ambience.takes)
	referenced.append_array(bank.music.takes)
	for cue in events_map.events.values():
		referenced.append_array(cue.get("takes", []))
	check(listed.size() == manifest.files.size(), "licensed filenames are unique")
	for path in listed:
		check(path in referenced, "every imported take is reachable: " + path)
	for path in referenced:
		check(listed.has(path), "take is in the licensed manifest: " + path)
	check(bank.ambience.bus == "Environment" and bank.music.bus == "Music", "loops use the Environment and Music buses")

	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var sound = game.room_sound
	var audio = game.audio_manager
	check(sound != null and sound.get_parent() == game, "room sound attached to the blob")
	var present := 0
	for path in referenced:
		if ResourceLoader.exists(path): present += 1
	check(present == 0 or present == referenced.size(), "licensed bank is absent or complete")
	print("Licensed takes on disk: ", present, " of ", referenced.size())
	# Fallback: with no purchased files nothing plays and nothing errors.
	audio.muted = false
	audio.focused = true
	sound.time = 100.0
	if present == 0:
		check(sound.available() == 0, "no takes without the purchased files")
		check(not sound.play("ui.click"), "events stay silent without takes")
		check(audio.takes.is_empty(), "event map keeps its own streams without the purchased files")

	# Inject generated takes so the rules are tested the same way in CI and locally.
	for id in ["walk.step", "ui.click", "ui.menu_open", "tea.sip", "snack.bite", "read.page"]:
		sound.events[id].streams = [tone(), tone(), tone(), tone()]
	var gameplay_rng: int = game.rng.state

	audio.muted = true
	check(not sound.play("ui.click"), "muted: no room sounds")
	audio.muted = false
	audio.focused = false
	check(not sound.play("ui.click"), "unfocused: no room sounds")
	audio.focused = true

	var previous := -1
	var repeated := false
	for i in 40:
		sound.time += 1.0
		check(sound.play("ui.click"), "click plays after its cooldown")
		var take: int = sound.last_take["ui.click"]
		repeated = repeated or take == previous
		previous = take
	check(not repeated, "never the same take twice in a row")
	check(not sound.play("ui.click"), "cooldown holds a repeat in the same moment")

	sound.time += 5.0
	sound.recent.clear()
	var budget := 0
	for id in ["walk.step", "tea.sip", "snack.bite", "read.page"]:
		if sound.play(id): budget += 1
	check(budget == sound.BUDGET, "character budget caps simultaneous sounds")
	sound.time += 1.0

	sound.pending_ui = ""
	sound.queue_ui("ui.click")
	sound.queue_ui("ui.menu_open")
	sound.queue_ui("ui.slider")
	check(sound.pending_ui == "ui.menu_open", "the most meaningful UI sound wins the frame")
	sound.pending_ui = ""

	# Buttons are heard from their input; their pressed connections stay as the game made them.
	for id in ["ui.toggle_on", "ui.toggle_off"]:
		sound.events[id].streams = [tone(), tone()]
	sound.trace_enabled = true
	var button := Button.new()
	button.size = Vector2(90, 45)
	game.add_child(button)
	var toggle := Button.new()
	toggle.toggle_mode = true
	toggle.size = Vector2(90, 45)
	game.add_child(toggle)
	await process_frame
	check(button.pressed.get_connections().is_empty(), "room sound never connects to pressed")
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = Vector2(9, 9)
	sound.time += 1.0
	button.gui_input.emit(release)
	await process_frame
	check(sound.trace.back() == "ui.click", "a mouse release on a button clicks")
	var lift := InputEventScreenTouch.new()
	lift.position = Vector2(9, 9)
	sound.time += 1.0
	button.gui_input.emit(lift)
	await process_frame
	check(sound.trace.size() == 2 and sound.trace.back() == "ui.click", "a touch release on a button clicks")
	toggle.button_pressed = true
	sound.time += 1.0
	toggle.gui_input.emit(release)
	await process_frame
	check(sound.trace.back() == "ui.toggle_on", "a toggle switched on sounds as on")
	var outside := release.duplicate()
	outside.position = Vector2(900, 900)
	sound.time += 1.0
	button.gui_input.emit(outside)
	await process_frame
	check(sound.trace.size() == 3, "a release outside the button is silent")
	button.queue_free()
	toggle.queue_free()

	check(not sound._music_held(), "music free in a quiet room")
	game.active_idle = game.SpecialIdle.HUMMING
	check(sound._music_held(), "music steps aside while the blob hums")
	game.active_idle = game.SpecialIdle.NONE

	audio.muted = true
	await process_frame
	var silent: bool = not sound.music.playing and not sound.ambience.playing
	for pool in sound.pools.values():
		for player in pool:
			silent = silent and not player.playing
	check(silent, "muting stops every room sound and loop")
	check(game.rng.state == gameplay_rng, "room sounds never draw gameplay randomness")

	# The event map's optional takes: random, no immediate repeat, same level and rate limits.
	audio.muted = false
	audio.takes["blink.contact"] = [tone(), tone(), tone()]
	previous = -1
	repeated = false
	for i in 20:
		audio.tick(0.2)
		check(audio.play_event("blink.contact"), "contact take plays")
		repeated = repeated or audio.last_take["blink.contact"] == previous
		previous = audio.last_take["blink.contact"]
		check(absf(audio.players.contact.volume_db - float(audio.events["blink.contact"].volume_db)) <= 0.60001, "takes keep the cue level")
	check(not repeated, "event map takes never repeat back to back")
	check(not audio.play_event("blink.contact"), "contact rate limit still applies to takes")
	audio.muted = true
	game.queue_free()
	print("Room sound checks passed: ", failures == 0)
	await audio_cleanup.finish(self, 0 if failures == 0 else 1)
