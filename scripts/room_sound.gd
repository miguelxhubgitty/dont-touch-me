extends Node
## Room soundscape (plans/audio-pass.md): purchased foley, UI, ambience and music layered over
## the blob's own event map (scripts/audio_manager.gd). It only observes game state and signals;
## it never changes gameplay. Every take lives in the gitignored audio/licensed/ folder: missing
## takes are skipped, so without the purchased files (CI, a fresh clone) the room stays as before.

## Every sound this layer starts: the bank event (or "ambience"/"music"), its take, pitch and level.
signal played(id: String, stream: AudioStream, pitch: float, volume_db: float)

const BANK_PATH := "res://audio/room_sounds.json"
const Relationship := preload("res://scripts/relationship.gd")
## No more than this many character one-shots inside BUDGET_WINDOW seconds.
const BUDGET := 3
const BUDGET_WINDOW := 0.45
const PLAYERS := {"CharacterSFX": 4, "UserSFX": 2}
## Signals during setup (move-in items, restored layouts) are not player actions.
const SETTLE_SECONDS := 1.8
const PET_STROKE := 90.0
## One user-interface sound per frame: the most meaningful one wins, so a button that opens a
## menu, or equips an item, is heard once rather than as a click plus the result.
const UI_PRIORITY := {"discovery.found": 9, "reward.reveal": 9, "achievement": 9, "wardrobe.equip": 6,
	"wardrobe.unequip": 6, "furniture.place": 6, "ui.book": 5, "ui.menu_open": 4, "ui.menu_close": 4,
	"ui.notice": 3, "ui.toggle": 2, "ui.click": 1, "ui.slider": 0}

var actor: Node2D
var audio: Node
var events: Dictionary = {}
var ambience_cue: Dictionary = {}
var music_cue: Dictionary = {}
var rng := RandomNumberGenerator.new()
var time := 0.0
var last_take: Dictionary = {}
var last_played: Dictionary = {}
var recent: Array[float] = []
var pools: Dictionary = {}
var ambience := AudioStreamPlayer.new()
var music := AudioStreamPlayer.new()
var audible_since := -1.0
var music_next := -1.0
var music_level := -80.0
var music_track := -1
var pending_ui := ""
var toggled_button: BaseButton
var trace_enabled := false
var trace: Array[String] = []

# Observed state from the previous frame.
var _pet_mark := 0.0
var _result_voice: AudioStreamPlayer
var _panel_open := false
var _book_open := false
var _receipts := -1
var _notices := 0
var _visible: Dictionary = {}
var _equipment_emitted := false

func setup(blob: Node2D, manager: Node) -> void:
	actor = blob
	audio = manager
	process_mode = Node.PROCESS_MODE_PAUSABLE
	rng.randomize()
	add_child(ambience)
	add_child(music)
	music.finished.connect(_music_finished)
	# Exports leave the bank out until release audio review approves the purchased sounds
	# (plans/stage-4-audio-export-hygiene.md): then the room is simply as before.
	if not FileAccess.file_exists(BANK_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(BANK_PATH))
	if not parsed is Dictionary or not parsed.get("events") is Dictionary:
		push_error("Invalid room sound bank; room sounds disabled")
		return
	for id in parsed.events:
		var cue: Dictionary = parsed.events[id]
		cue.streams = _load_takes(cue.get("takes", []))
		events[id] = cue
	# Long loops are listed now and loaded only when they first play.
	ambience_cue = parsed.get("ambience", {})
	ambience_cue.streams = _present(ambience_cue.get("takes", []))
	music_cue = parsed.get("music", {})
	music_cue.streams = _present(music_cue.get("takes", []))
	for bus in PLAYERS:
		pools[bus] = []
		for i in PLAYERS[bus]:
			var player := AudioStreamPlayer.new()
			player.bus = bus
			add_child(player)
			pools[bus].append(player)
	ambience.bus = str(ambience_cue.get("bus", "Environment"))
	music.bus = str(music_cue.get("bus", "Music"))
	_connect_signals()
	if actor.has_signal("animation_marker"):
		actor.connect("animation_marker", _on_marker)

static func _load_takes(paths: Array) -> Array:
	var loaded := []
	for path in paths:
		if str(path).begins_with("res://audio/licensed/") and ResourceLoader.exists(path):
			var stream = load(path)
			if stream is AudioStream:
				loaded.append(stream)
	return loaded

static func _present(paths: Array) -> Array:
	return paths.filter(func(path): return str(path).begins_with("res://audio/licensed/") and ResourceLoader.exists(path))

static func _loop(path: String, looping: bool) -> AudioStream:
	var stream = load(path)
	if stream is AudioStream and "loop" in stream:
		stream.loop = looping
	return stream if stream is AudioStream else null

## Takes found on disk, for diagnostics and tests.
func available() -> int:
	var count: int = ambience_cue.get("streams", []).size() + music_cue.get("streams", []).size()
	for cue in events.values():
		count += cue.streams.size()
	return count

func audible() -> bool:
	return audio != null and not audio.muted and audio.focused and is_inside_tree() and not get_tree().paused

## Queues a user-interface sound for the end of this frame (see UI_PRIORITY).
func queue_ui(id: String) -> void:
	if pending_ui.is_empty() or UI_PRIORITY.get(id, 0) > UI_PRIORITY.get(pending_ui, 0):
		pending_ui = id

## Plays one bank event: a random take (never the same twice running), light pitch and level
## variation, a per-event cooldown and a shared budget for character sounds.
func play(id: String) -> bool:
	if not events.has(id) or not audible():
		return false
	var cue: Dictionary = events[id]
	if cue.streams.is_empty() or time - float(last_played.get(id, -100.0)) < float(cue.cooldown) - 0.000001:
		return false
	var bus := str(cue.bus)
	if bus == "CharacterSFX":
		while not recent.is_empty() and time - recent[0] > BUDGET_WINDOW:
			recent.pop_front()
		if recent.size() >= BUDGET:
			return false
		recent.append(time)
	var choices: Array = cue.streams
	var index := rng.randi_range(0, choices.size() - 1)
	if choices.size() > 1 and index == last_take.get(id, -1):
		index = (index + 1 + rng.randi_range(0, choices.size() - 2)) % choices.size()
	last_take[id] = index
	var player := _free_player(bus)
	if player == _result_voice:
		_result_voice = null
	player.stream = choices[index]
	var spread := float(cue.pitch)
	player.pitch_scale = 1.0 + rng.randf_range(-spread, spread)
	player.volume_db = float(cue.volume_db) + rng.randf_range(-1.0, 1.0)
	if id in ["achievement", "reward.reveal", "discovery.found"] and _celebrating():
		_result_voice = player
	player.play()
	last_played[id] = time
	played.emit(id, player.stream, player.pitch_scale, player.volume_db)
	if trace_enabled:
		trace.append(id)
		if trace.size() > 512: trace.pop_front()
	return true

func _free_player(bus: String) -> AudioStreamPlayer:
	var oldest: AudioStreamPlayer = pools[bus][0]
	for player: AudioStreamPlayer in pools[bus]:
		if not player.playing:
			return player
		if player.get_playback_position() > oldest.get_playback_position():
			oldest = player
	return oldest

func stop_result() -> void:
	if _result_voice != null:
		_result_voice.stop()
		_result_voice = null

func stop_all() -> void:
	_result_voice = null
	pending_ui = ""
	for pool in pools.values():
		for player: AudioStreamPlayer in pool:
			player.stop()
	ambience.stop()
	music.stop()
	audible_since = -1.0
	music_next = -1.0

func _any_playing() -> bool:
	if ambience.playing or music.playing:
		return true
	for pool in pools.values():
		for player: AudioStreamPlayer in pool:
			if player.playing: return true
	return false

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_EXIT_TREE:
		stop_all()

func _process(delta: float) -> void:
	time += delta
	if actor == null or audio == null:
		return
	if not audible():
		if audible_since >= 0.0 or _any_playing():
			stop_all()
		_observe(false)
		pending_ui = ""
		return
	if audible_since < 0.0:
		audible_since = time
		music_next = time + float(music_cue.get("start_after", 9.0))
	_update_loops(delta)
	_observe(true)
	if _celebrating():
		pending_ui = "" # The reveal owns the downbeat, including deferred receipts.
		return
	if pending_ui == "ui.toggle":
		# Resolved now: a toggle flips after its own input handler has run.
		var on := is_instance_valid(toggled_button) and toggled_button.button_pressed
		pending_ui = "ui.toggle_on" if on else "ui.toggle_off"
	if not pending_ui.is_empty():
		play(pending_ui)
	pending_ui = ""

# --- Ambience and music ---------------------------------------------------------------

func _asleep() -> bool:
	return actor.idle_stage == actor.IdleStage.ASLEEP

## Music steps aside for the blob's own melodies: humming and the companion duet.
func _celebrating() -> bool:
	return actor.discovery != null and actor.discovery.celebrating()

func _music_held() -> bool:
	if _celebrating() or actor.active_idle == actor.SpecialIdle.HUMMING:
		return true
	return actor.companion != null and actor.companion.duet_active()

func _update_loops(delta: float) -> void:
	var streams: Array = ambience_cue.get("streams", [])
	if not streams.is_empty():
		if not ambience.playing and time - audible_since >= float(ambience_cue.start_after):
			ambience.stream = _loop(streams[rng.randi_range(0, streams.size() - 1)], true)
			ambience.volume_db = -80.0
			if ambience.stream != null:
				ambience.play()
				played.emit("ambience", ambience.stream, 1.0, float(ambience_cue.volume_db))
		var target := float(ambience_cue.volume_db) + (float(ambience_cue.sleep_db) if _asleep() else 0.0)
		ambience.volume_db = move_toward(ambience.volume_db, target, 80.0 / float(ambience_cue.fade) * delta)
	var tracks: Array = music_cue.get("streams", [])
	if tracks.is_empty():
		return
	var held := _music_held()
	if not music.playing and not held and music_next >= 0.0 and time >= music_next:
		var next := rng.randi_range(0, tracks.size() - 1)
		if tracks.size() > 1 and next == music_track:
			next = (next + 1) % tracks.size()
		music_track = next
		music.stream = _loop(tracks[next], false)
		music_level = -80.0
		music.volume_db = music_level
		if music.stream == null:
			_music_finished()
			return
		music.play()
		played.emit("music", music.stream, 1.0, float(music_cue.volume_db))
	if music.playing:
		var target := -80.0 if held else float(music_cue.volume_db) + (float(music_cue.sleep_db) if _asleep() else 0.0)
		var fade := float(music_cue.fade_out) if target < music_level else float(music_cue.fade_in)
		music_level = move_toward(music_level, target, 80.0 / fade * delta)
		music.volume_db = music_level
		if held and music_level <= -79.0:
			music.stop()
			_music_finished()

func _music_finished() -> void:
	var gap: Array = music_cue.get("gap", [36, 72])
	music_next = time + rng.randf_range(float(gap[0]), float(gap[1]))

# --- Observing the room -------------------------------------------------------------

## The actor emits after sampling its visible pose. Do not infer a second contact
## from a timer, a redraw or a second observer of the same activity phase.
func _on_marker(cue: StringName) -> void:
	if _celebrating():
		return
	match cue:
		&"bed.land":
			play("bed.enter")
		&"pet.begin":
			_pet_mark = actor.relationship.pointer_travel
		&"pet.end":
			var relation = actor.relationship
			if relation.contact_completed and relation.phase in [Relationship.Phase.MORE, Relationship.Phase.AFTER]:
				play("pet.happy")
		_:
			# Unmapped visual cues (e.g. retreat.start) intentionally stay silent.
			if events.has(String(cue)):
				play(String(cue))

func _observe(sounding: bool) -> void:
	# Stroke distance belongs to the pointer, independent of the animation clock.
	var relation = actor.relationship
	if relation != null and relation.phase == Relationship.Phase.PET and relation.pointer_travel - _pet_mark >= PET_STROKE:
		_pet_mark = relation.pointer_travel
		if sounding:
			play("pet.stroke")
	_observe_menus(sounding)

func _observe_menus(sounding: bool) -> void:
	var discovery = actor.discovery
	var volume := actor.get_node_or_null("SoundHUD/VolumeButton")
	var panel_open: bool = volume != null and volume.panel != null and volume.panel.visible
	if panel_open != _panel_open and sounding:
		queue_ui("ui.menu_open" if panel_open else "ui.menu_close")
	_panel_open = panel_open
	if discovery == null:
		return
	var book_open: bool = discovery.book.is_visible_in_tree()
	if book_open and not _book_open and sounding:
		queue_ui("ui.book")
	_book_open = book_open
	var receipts: int = discovery.receipts.size()
	var found := _receipts >= 0 and receipts > _receipts and time >= SETTLE_SECONDS
	if found and sounding and discovery.reveal == null:
		queue_ui("discovery.found")
	_receipts = receipts
	var notices: int = discovery.notices.size()
	if notices > _notices and not found and sounding and time >= SETTLE_SECONDS:
		queue_ui("ui.notice")
	_notices = notices

# --- Signals: buttons, sliders, wardrobe and furniture ---------------------------------

func _connect_signals() -> void:
	get_tree().node_added.connect(_watch)
	for node in actor.find_children("*", "Control", true, false):
		_watch(node)
	var customization := get_node_or_null("/root/Customization")
	if customization != null:
		customization.equipment_changed.connect(_equipment_changed)
		customization.placement_changed.connect(_placement_changed)
		_visible = customization.visible().duplicate()

## Buttons are heard from their input, not their pressed signal: touch menus activate through
## gui_input (audio_volume_controls.connect_menu_button), and pressed connections stay untouched.
func _watch(node: Node) -> void:
	if node is BaseButton and not node.gui_input.is_connected(_button_input):
		node.gui_input.connect(_button_input.bind(node))
	elif node is Slider and not node.value_changed.is_connected(_slider_moved):
		node.value_changed.connect(_slider_moved)

func _button_input(event: InputEvent, button: BaseButton) -> void:
	if button.disabled:
		return
	var released := false
	if event is InputEventMouseButton:
		released = event.button_index == MOUSE_BUTTON_LEFT and not event.pressed
	elif event is InputEventScreenTouch:
		released = not event.pressed and not event.canceled
	elif event.is_action_pressed("ui_accept") and not event.is_echo():
		released = true
	if not released or (event is InputEventMouse and not Rect2(Vector2.ZERO, button.size).has_point(event.position)):
		return
	if button.toggle_mode:
		toggled_button = button
		queue_ui("ui.toggle")
	else:
		queue_ui("ui.click")

func _slider_moved(_value: float) -> void:
	queue_ui("ui.slider")

func _equipment_changed(visible: Dictionary) -> void:
	_equipment_emitted = true
	var put_on := false
	var taken_off := false
	for slot in visible:
		if _visible.get(slot, "") != visible[slot]:
			put_on = true
	for slot in _visible:
		if not visible.has(slot):
			taken_off = true
	_visible = visible.duplicate()
	if time < SETTLE_SECONDS:
		return
	if put_on: queue_ui("wardrobe.equip")
	elif taken_off: queue_ui("wardrobe.unequip")

func _placement_changed() -> void:
	var wardrobe := _equipment_emitted
	_equipment_emitted = false
	if not wardrobe and time >= SETTLE_SECONDS:
		queue_ui("furniture.place")
