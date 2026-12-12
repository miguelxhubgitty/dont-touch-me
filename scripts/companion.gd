extends Node
## One optional room activity. The actor still owns movement, sleep poses, and hit handling.

const SECTION := "companion"
const TUNES := {
	"up-and-back": ["Up and Back", [0, 1, 0]],
	"step-up": ["Step Up", [0, 0, 1]],
}
const NOTES := ["● Low", "▲ High"]
const GLYPHS := ["●", "▲"]
## Offer bubble: the highest it may sit below the top controls, its gap from the blob, and its tail.
const OFFER_TOP := 72.0
const OFFER_GAP := 9.0
const OFFER_TAIL := 12.0
enum Phase { ROOM, OFFER, LISTEN, HANDOFF, REPLY, ACKNOWLEDGE }

var rest := preload("res://scripts/companion_rest.gd").new()
var timing = rest.timing
var actor
var book
var settings
var store: Node
var memory: Dictionary
var phase := Phase.ROOM
var offer_below := false
var room_time := 0.0
var next_offer := 0.0
var next_ask := 0.0
var phase_time := 0.0
var preferred_offer_count := 0
var next_unlearned_tune := ""
var returning_tune := ""
var familiar_offer := false
var tune := ""
var duet_id := ""
var chosen := false
var untimed := false
var round_index := 0
var call_slot := -1
var reply: Array[int] = [-1, -1, -1]
var heard_reply := false
var reply_window_open := false
var panel := PanelContainer.new()
var caption := Label.new()
var notation := HBoxContainer.new()
var note_slots: Array[Label] = []
var active_note_style := StyleBoxFlat.new()
var offer_row := HBoxContainer.new()
var reply_row := HBoxContainer.new()
var stop: Button
var low: Button
var high: Button
var skip_reply: Button
var activity_menu := VBoxContainer.new()
var activities: Button
var journal := Label.new()
var mode_button: Button
var tone := AudioStreamPlayer.new()
var sounds: Array[AudioStreamWAV] = []

func setup(blob, handbook, controls) -> void:
	actor = blob
	book = handbook
	settings = controls
	store = get_node("/root/SaveStore")
	memory = store.register(SECTION, 1, {"last": {}, "choices": []}, validate)
	if book.customization.player_session and not memory.last.is_empty():
		returning_tune = preferred_tune()
		if returning_tune.is_empty():
			returning_tune = memory.last.tune
	rest.rng.randomize()
	rest.restart()
	next_offer = timing.first_offer_at
	add_child(tone)
	tone.bus = "CharacterSFX"
	tone.volume_db = -12.0
	sounds = [_note_sound(261.63, 0.09), _note_sound(392.0, 0.25)]
	_build_panel()
	_build_book()
	settings.panel.visibility_changed.connect(func():
		if settings.panel.visible:
			interrupt())

static func validate(data) -> bool:
	if not data is Dictionary or not data.get("last") is Dictionary or not data.get("choices") is Array:
		return false
	var last: Dictionary = data.last
	return (last.is_empty() or (last.get("id") is String and TUNES.has(last.get("tune")))) \
		and data.choices.size() <= 2 and data.choices.all(func(id): return TUNES.has(id))

func _build_panel() -> void:
	panel.name = "CompanionDuet"
	panel.theme = settings.get_parent().skin
	panel.draw.connect(_draw_offer_tail)
	var content := VBoxContainer.new()
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.custom_minimum_size.x = 330.0
	caption.add_theme_font_size_override("font_size", 24)
	content.add_child(caption)
	content.add_child(notation)
	notation.alignment = BoxContainer.ALIGNMENT_CENTER
	active_note_style.bg_color = Color("e8cdaa")
	active_note_style.set_corner_radius_all(9)
	for i in range(3):
		var slot := Label.new()
		slot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slot.custom_minimum_size = Vector2(95, 37)
		slot.add_theme_font_size_override("font_size", 25)
		notation.add_child(slot)
		note_slots.append(slot)
	panel.add_child(content)
	for row in [offer_row, reply_row]:
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		content.add_child(row)
	_button(offer_row, "Play", accept)
	_button(offer_row, "Later", interrupt)
	low = _button(reply_row, NOTES[0], play_note.bind(0))
	high = _button(reply_row, NOTES[1], play_note.bind(1))
	skip_reply = _button(reply_row, "Pass", _pass_reply)
	stop = _button(content, "Stop", interrupt)
	for button in [low, high, skip_reply]:
		button.custom_minimum_size = Vector2(99, 56)
		button.add_theme_font_size_override("font_size", 21)
	stop.custom_minimum_size.y = 48
	panel.gui_input.connect(func(event):
		if event is InputEventScreenTouch or event is InputEventScreenDrag:
			panel.accept_event())
	var hud: Node = settings.get_parent()
	hud.companion = self
	panel.hide()
	hud.add_child(panel)

func _build_book() -> void:
	activity_menu.name = "ActivitiesMenu"
	activity_menu.add_child(journal)
	journal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	journal.custom_minimum_size.x = 300.0
	var choices := HBoxContainer.new()
	for id in TUNES:
		_button(choices, TUNES[id][0], ask.bind(id)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	activity_menu.add_child(choices)
	mode_button = _button(activity_menu, "", _toggle_timing)
	activities = settings.add_menu("Activities", activity_menu, knows_hum)
	settings.get_parent().menu_header(activity_menu, "Activities")
	refresh_book()

func _button(parent: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 54
	settings.connect_menu_button(button, action)
	parent.add_child(button)
	return button

func place_panel(safe_rect: Rect2, bottom: float) -> void:
	panel.reset_size()
	var center := Vector2(safe_rect.get_center().x, bottom)
	var transform: Transform2D = actor.get_global_transform_with_canvas()
	var subject: Vector2 = transform * (actor.body_position - Vector2(0.0, 184.0))
	offer_below = false
	if phase == Phase.OFFER:
		center.x = clampf(subject.x, safe_rect.position.x + panel.size.x * 0.5 + 18.0,
			safe_rect.end.x - panel.size.x * 0.5 - 18.0)
	panel.position = center - Vector2(panel.size.x * 0.5, panel.size.y + 18.0)
	if phase == Phase.OFFER:
		_place_offer(safe_rect, bottom, transform)
	if duet_active():
		var body: Rect2 = transform * Rect2(actor.body_position - Vector2(110.0, 165.0), Vector2(220.0, 180.0))
		if Rect2(panel.position, panel.size).intersects(body):
			if safe_rect.size.x >= 950.0:
				panel.position.x = safe_rect.position.x + 18.0 if body.get_center().x > safe_rect.get_center().x \
					else safe_rect.end.x - panel.size.x - 18.0
			else:
				panel.position.y = maxf(safe_rect.position.y + 81.0, body.position.y - panel.size.y - 18.0)
	panel.queue_redraw()

## The offer keeps a clear gap from everything the blob draws, including a hat. It sits above the
## head when that fits below the top controls; otherwise (a close view) in the band between the
## blob's feet and the approach controls; only if neither fits does it keep the highest place.
func _place_offer(safe_rect: Rect2, bottom: float, transform: Transform2D) -> void:
	var head: float = (transform * Vector2(actor.body_position.x, blob_top())).y
	var feet: float = (transform * actor.body_position).y
	var highest := safe_rect.position.y + OFFER_TOP
	var above := minf(head - OFFER_GAP - OFFER_TAIL, bottom - OFFER_GAP) - panel.size.y
	if above >= highest:
		panel.position.y = above
	elif bottom - OFFER_GAP - (feet + OFFER_GAP + OFFER_TAIL) >= panel.size.y:
		panel.position.y = feet + OFFER_GAP + OFFER_TAIL
		offer_below = true
	else:
		panel.position.y = highest

## Highest drawn point of the blob and anything it wears, in the actor's space.
func blob_top() -> float:
	if actor.attachments != null:
		return actor.attachments.visual_top()
	return actor.body_position.y - 192.0 * actor.body_scale.y

func _draw_offer_tail() -> void:
	if phase != Phase.OFFER:
		return
	var subject: Vector2 = actor.get_global_transform_with_canvas() * actor.body_position
	var x := clampf(subject.x - panel.position.x, 30.0, panel.size.x - 30.0)
	var fill: Color = settings.get_parent().RoomTheme.PAPER
	var edge := 1.0 if offer_below else panel.size.y - 1.0
	var tip := edge - OFFER_TAIL if offer_below else edge + OFFER_TAIL
	panel.draw_colored_polygon(PackedVector2Array([Vector2(x - 11.0, edge), Vector2(x + 11.0, edge),
		Vector2(x, tip)]), fill)

func refresh_book() -> void:
	if mode_button == null:
		return
	journal.text = "Trade a tune\nTake turns with the blob. Either of you can stop."
	if book.customization.player_session:
		journal.text = "Trade a tune\nTake turns for three rounds. Play at least one note on your turn. Either of you can stop."
	if not memory.last.is_empty():
		journal.text += "\nLast duet: " + TUNES[memory.last.tune][0]
	if book.m3 == null and preferred_tune() != "":
		journal.text += "\nOften offers " + TUNES[preferred_tune()][0]
	mode_button.text = "Duet timing: Untimed" if untimed else "Duet timing: Timed"
	settings.refresh_customization_entries()
	settings.get_parent().request_layout()

func _toggle_timing() -> void:
	untimed = not untimed
	refresh_book()

func knows_hum() -> bool:
	return book.receipts.has("humming")

func preferred_tune() -> String:
	return memory.choices[0] if memory.choices.size() == 2 and memory.choices[0] == memory.choices[1] else ""

func recover_duet_reward() -> void:
	if not str(memory.last.get("id", "")).is_empty() and book.can_claim_reward(book.DUET):
		book.record(book.DUET)

func _other_tune(id: String) -> String:
	return "step-up" if id == "up-and-back" else "up-and-back"

func _offered_tune() -> String:
	var preference := preferred_tune()
	if preference != "":
		var result := _other_tune(preference) if preferred_offer_count % 3 == 2 else preference
		preferred_offer_count += 1
		return result
	if next_unlearned_tune == "":
		next_unlearned_tune = _other_tune(memory.last.get("tune", ""))
	var result := next_unlearned_tune
	next_unlearned_tune = _other_tune(result)
	return result

func room_visible() -> bool:
	return book.focused and actor.is_visible_in_tree() and not settings.panel.visible and not get_tree().paused \
		and (actor.spatial == null or not actor.spatial.furniture.arranging)

func _grounded() -> bool:
	return actor.spatial == null or (not actor.spatial.walking and actor.spatial.elevation <= 0.0 \
		and actor.spatial.activity.phase == actor.spatial.activity.Phase.NONE and actor.spatial.target_id.is_empty())

func _free() -> bool:
	return room_visible() and not rest.drowsy() and rest.wake_remaining <= 0.0 and not actor.asleep \
		and (actor.relationship == null or not actor.relationship.is_interacting()) \
		and actor.annoyance <= 0.0 and actor.active_idle == actor.SpecialIdle.NONE \
		and actor.reaction == actor.Reaction.NONE and not actor.jump_returning and _grounded()

func try_offer() -> bool:
	if phase != Phase.ROOM or room_time < next_offer or not knows_hum() or book.hum_requested \
		or book.blocks_activity_offer() or not _free() or rest.near_sleep():
		return false
	tune = _offered_tune()
	familiar_offer = not returning_tune.is_empty()
	if familiar_offer:
		tune = returning_tune
		returning_tune = ""
		if preferred_tune().is_empty():
			next_unlearned_tune = _other_tune(tune)
	phase = Phase.OFFER
	phase_time = 0.0
	_refresh_panel()
	return true

func accept() -> void:
	if phase == Phase.OFFER and _free():
		_start(false)
	elif phase == Phase.OFFER:
		interrupt()

func can_ask() -> bool:
	return phase == Phase.ROOM and room_time >= next_ask and knows_hum() and not book.hum_requested and _free()

func ask(id: String) -> void:
	book.dismiss_book()
	if not can_ask():
		book.show_notice(_retry_cue())
		return
	tune = id
	_start(true)

func _retry_cue() -> String:
	if actor.asleep or rest.drowsy() or rest.wake_remaining > 0.0:
		return "Maybe later. Ask when it’s awake and settled."
	if actor.relationship != null and actor.annoyance > 0.0:
		return "Maybe later. It wants some room."
	if room_time < next_ask:
		return "Maybe later. Give it a short break, then ask again."
	return "Maybe later. Ask when it’s still and calm."

func withdraw_offer() -> void:
	if phase == Phase.OFFER:
		interrupt()

func _start(explicit: bool) -> void:
	duet_id = Crypto.new().generate_random_bytes(12).hex_encode()
	chosen = explicit
	round_index = 0
	heard_reply = false
	phase_time = 0.0
	_listen()
	stop.grab_focus.call_deferred()

func _listen() -> void:
	phase = Phase.LISTEN
	call_slot = 0
	reply = [-1, -1, -1]
	_play(TUNES[tune][1][0])
	_refresh_panel()

func duet_active() -> bool:
	return phase >= Phase.LISTEN

func holds_idle() -> bool:
	return phase != Phase.ROOM

func hum_beat() -> float:
	return phase_time / timing.beat_seconds if phase == Phase.LISTEN else -1.0

func nod() -> float:
	if phase != Phase.ACKNOWLEDGE or not reply.any(func(note): return note >= 0):
		return 0.0
	return sin(PI * clampf(phase_time / timing.acknowledgement_seconds, 0.0, 1.0))

func interrupt() -> void:
	if phase == Phase.ROOM:
		return
	next_offer = room_time + (timing.after_decline if phase == Phase.OFFER else timing.after_duet)
	next_ask = room_time + timing.ask_cooldown
	phase = Phase.ROOM
	tone.stop()
	_refresh_panel()

func advance(delta: float) -> bool:
	if actor.audio_manager.muted:
		tone.stop()
	if not room_visible():
		interrupt()
		return false
	room_time += delta
	var natural_wake := rest.advance(delta, actor.asleep, actor.relationship != null and actor.relationship.holds_rest())
	if phase == Phase.ROOM:
		return natural_wake
	if not _grounded() or actor.reaction != actor.Reaction.NONE or actor.jump_returning:
		interrupt()
		return natural_wake
	phase_time += delta
	var phrase: float = timing.beat_seconds * 3.0
	match phase:
		Phase.OFFER:
			if phase_time >= timing.offer_seconds or rest.drowsy():
				interrupt()
		Phase.LISTEN:
			if phase_time >= phrase:
				_transition(Phase.HANDOFF, phrase)
			else:
				var slot := floori(phase_time / timing.beat_seconds)
				if call_slot != slot:
					call_slot = slot
					_play(TUNES[tune][1][slot])
					_refresh_panel()
		Phase.HANDOFF:
			if phase_time >= timing.handoff_seconds:
				_transition(Phase.REPLY, timing.handoff_seconds)
				low.grab_focus()
		Phase.REPLY:
			if not untimed and phase_time >= phrase:
				_transition(Phase.ACKNOWLEDGE, phrase)
			elif not untimed:
				var slot := floori(phase_time / timing.beat_seconds)
				var open := _reply_window(slot)
				if call_slot != slot or open != reply_window_open:
					call_slot = slot
					reply_window_open = open
					_refresh_panel()
		Phase.ACKNOWLEDGE:
			if phase_time >= timing.acknowledgement_seconds:
				phase_time -= timing.acknowledgement_seconds
				round_index += 1
				if round_index == 3:
					_finish()
				else:
					_listen()
	return natural_wake

func _transition(next: Phase, duration: float) -> void:
	phase = next
	phase_time -= duration
	call_slot = 0
	reply_window_open = false
	_refresh_panel()

func play_note(note: int) -> void:
	if phase != Phase.REPLY:
		return
	var slot := reply.find(-1) if untimed else floori(phase_time / timing.beat_seconds)
	if slot < 0 or slot >= reply.size() or reply[slot] != -1:
		return
	if not untimed and not _reply_window(slot):
		return
	reply[slot] = note
	heard_reply = true
	_play(note)
	if untimed and slot == reply.size() - 1:
		_pass_reply()
	else:
		_refresh_panel()

func _reply_window(slot: int) -> bool:
	var middle: float = (slot + 0.5) * timing.beat_seconds
	return absf(phase_time - middle) <= timing.reply_grace + 0.000001

func _pass_reply() -> void:
	if untimed and phase == Phase.REPLY:
		_transition(Phase.ACKNOWLEDGE, phase_time)

func _finish() -> void:
	if phase != Phase.ACKNOWLEDGE or round_index != 3:
		return
	interrupt()
	if not heard_reply and book.customization.player_session:
		book.show_notice("Try a note on your turn. Untimed lets you take your time.")
	if not heard_reply or memory.last.get("id") == duet_id:
		return
	var draft := memory.duplicate(true)
	draft.last = {"id": duet_id, "tune": tune}
	if chosen:
		draft.choices.append(tune)
		if draft.choices.size() > 2:
			draft.choices.pop_front()
	var awards_table: bool = book.can_claim_reward(book.DUET)
	var sections := {SECTION: draft}
	var saved: bool = book.record(book.DUET, sections) if awards_table else store.commit_sections(sections)
	if saved:
		var previous_preference := preferred_tune()
		memory = draft
		if preferred_tune() != previous_preference:
			preferred_offer_count = 0
			next_unlearned_tune = ""
		refresh_book()
		if not awards_table:
			book.show_notice("We traded a tune.")
	else:
		book.show_notice("This duet couldn't be saved.")

func _refresh_panel() -> void:
	panel.visible = phase != Phase.ROOM and not settings.get_parent().observing
	if not panel.visible:
		return
	offer_row.visible = phase == Phase.OFFER
	reply_row.visible = duet_active()
	stop.visible = duet_active()
	low.disabled = phase != Phase.REPLY
	high.disabled = phase != Phase.REPLY
	skip_reply.visible = untimed
	skip_reply.disabled = phase != Phase.REPLY
	var title: String = TUNES[tune][0]
	match phase:
		Phase.OFFER: caption.text = "♫ %s again?" % title if familiar_offer else "♫ Trade a tune? · " + title
		Phase.LISTEN: caption.text = "Listen · " + title
		Phase.HANDOFF, Phase.REPLY: caption.text = "Your turn"
		Phase.ACKNOWLEDGE: caption.text = "♪" if reply.any(func(note): return note >= 0) else "Listen again" if round_index < 2 else "All done"
	if book.customization.player_session and duet_active():
		caption.text += "    ·    %d/3" % (round_index + 1)
	notation.visible = duet_active()
	for i in range(3):
		var expected: int = TUNES[tune][1][i]
		var mark := "·"
		if phase != Phase.LISTEN or i <= call_slot:
			mark = GLYPHS[expected]
		if reply[i] >= 0:
			mark += " ✓" if reply[i] == expected else " / " + GLYPHS[reply[i]]
		var cursor := reply.find(-1) if untimed else call_slot
		var slot := note_slots[i]
		var active := phase == Phase.REPLY and i == cursor and (untimed or reply_window_open)
		slot.text = "[" + mark + "]" if active else mark
		if active:
			slot.add_theme_stylebox_override("normal", active_note_style)
			slot.add_theme_color_override("font_color", Color("25231e"))
		else:
			slot.remove_theme_stylebox_override("normal")
			slot.remove_theme_color_override("font_color")
	settings.get_parent().request_layout()

func _play(note: int) -> void:
	if room_visible() and not actor.audio_manager.muted:
		tone.stream = sounds[note]
		tone.play()

static func _note_sound(frequency: float, overtone: float) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.mix_rate = 22050
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	var frames := roundi(stream.mix_rate * 0.18)
	var samples := PackedByteArray()
	samples.resize(frames * 2)
	for i in range(frames):
		var progress := float(i) / frames
		var envelope := minf(1.0, i / 150.0) * pow(1.0 - progress, 2.0)
		var wave := TAU * frequency * i / stream.mix_rate
		var sample := (sin(wave) + overtone * sin(2.0 * wave) * (1.0 - progress)) * envelope
		samples.encode_s16(i * 2, roundi(11000.0 * sample))
	stream.data = samples
	return stream
