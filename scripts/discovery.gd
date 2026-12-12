extends Node
## Observes normal room behavior and owns the handbook's saved receipts.

const AssetCatalog := preload("res://scripts/customization/asset_catalog.gd")
const SECTION := "discoveries"
const VERSION := 1
const HUMMING := "humming"
const SLEEPING := "sleeping"
const SPACE := "personal-space"
const STRETCH := "big-stretch"
const DUET := "tune-together"
const READING := "reading"
const ZOOMIES := "zoomies"
const TEA := "tea"
const SNACK := "snack"
const KNITTING := "knitting"
const NIGHTCAP := "nightcap"
const REWARDS := {SLEEPING: NIGHTCAP, STRETCH: "soft-scarf", DUET: "side-table"}
const REWARD_MENUS := {SLEEPING: "Wardrobe", STRETCH: "Wardrobe", DUET: "Room"}
const INTRO_SEEN := "intro_seen"
const SLEEP_SECONDS := 0.9
const SPACE_SECONDS := 3.0
const NOTICE_SECONDS := 3.6
const NOTES := {
	HUMMING: ["Humming", "While it's awake, watch its eyes and body.", "Three little bobs."],
	SLEEPING: ["Sleeping", "Stay a while and see what it does when it gets tired.", "It gets there on its own. You earned a Nightcap."],
	SPACE: ["Personal Space", "Give it a quiet moment while it's awake.", "A little room goes a long way."],
	STRETCH: ["The Big Stretch", "Watch what it does when it has a quiet moment to itself.", "A long stretch from top to bottom. You earned a Soft Scarf."],
	DUET: ["A Tune Together", "Trade a tune all the way to the end. Play at least one note on your turn.", "You both played a part. You earned a Side Table."],
	READING: ["A Good Book", "Place a side table or stool, then leave it a quiet moment.", "It picks up the book on its own and turns the pages itself."],
	ZOOMIES: ["Zoomies", "Every so often, a wide-awake blob needs to run it off.", "Laps first, questions later."],
	TEA: ["Tea Break", "Put a side table in the room and wait quietly.", "Two careful sips, then a very satisfied sigh."],
	SNACK: ["A Little Snack", "Lay a woven mat down and give it a quiet moment.", "Three bites and a happy wiggle. The plate fills itself again."],
	KNITTING: ["Knit One", "Place a stool and let it settle in.", "A few rows and one runaway ball of yarn."],
}
## Autonomous activities, recorded the first time the player sees one through.
const ACTIVITY_NOTES := [READING, ZOOMIES, TEA, SNACK, KNITTING]

var actor
var settings
var store: Node
var customization: Node
var receipts: Dictionary
var new_notes: Dictionary = {}
var reveal
var pending: Array[String] = []
var returning_results := false
var toast_entry := ""
var read_note: Button
var thumbnail: TextureRect
var read_times := {}
var unread_dot: Label
var _read_new_notes := false
var hum_requested := false
var watching_hum := false
var requested_hum_playing := false
var watching_stretch := false
var watching_space := false
var quiet_seconds := 0.0
var sleep_seconds := 0.0
var focused := true
var m3: Node
var intro_pending := false
var discovery_messages: Dictionary = {}

var book := VBoxContainer.new()
var book_scroll := ScrollContainer.new()
var book_page := VBoxContainer.new()
var handbook: Button
var actions: Dictionary = {}
var entries: Dictionary = {}
var visible_notes: Array
var reading: Label
var prompt := PanelContainer.new()
var toast := PanelContainer.new()
var message: Label
var notices: Array[String] = []
var notice_time := 0.0

func setup(blob, controls) -> void:
	actor = blob
	settings = controls
	store = get_node("/root/SaveStore")
	customization = get_node("/root/Customization")
	receipts = store.register(SECTION, VERSION, {}, validate)
	visible_notes = NOTES.keys().filter(func(id): return id not in [STRETCH, DUET] + ACTIVITY_NOTES or customization.player_session)
	_build_book()
	_build_notices()
	settings.panel.visibility_changed.connect(_panel_changed)
	if actor.spatial != null:
		actor.spatial.furniture.arrangement_changed.connect(_arrangement_changed)

func enable_m3() -> void:
	intro_pending = false
	prompt.hide()
	m3 = preload("res://scripts/onboarding.gd").new()
	add_child(m3)
	m3.setup(self)
	if customization.player_session:
		reveal = preload("res://scripts/reward_reveal.gd").new()
		reveal.setup(self)
		for id in visible_notes:
			if receipts.get(id, {}).get("pending") in ["major", "note"]:
				new_notes[id] = true
				pending.append(id)
		returning_results = not pending.is_empty()
		_refresh_book()

func celebrating() -> bool:
	return reveal != null and reveal.visible

func store_open() -> bool:
	return m3 != null and m3.store_card.visible

static func validate(data) -> bool:
	if not data is Dictionary:
		return false
	for id in NOTES:
		if data.has(id):
			var receipt = data[id]
			if not receipt is Dictionary or (REWARDS.has(id) and receipt.get("reward") != REWARDS[id]):
				return false
	return true

func _build_book() -> void:
	book.name = "DiscoveryHandbook"
	book_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	book_scroll.follow_focus = true
	book_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	book_scroll.add_child(book_page)
	book.add_child(book_scroll)
	book_page.minimum_size_changed.connect(settings.get_parent().request_layout)
	for id in visible_notes:
		entries[id] = _label(book_page, "")
		actions[id] = _button(book_page, "", _choose.bind(id))
		if id in ACTIVITY_NOTES:
			actions[id].hide()
	reading = _label(book_page, "Reading the blob\nIf it pulls away or looks bothered, pause and let it settle.")
	handbook = settings.add_menu("Handbook", book, func(): return true)
	settings.get_parent().menu_header(book, "Handbook")
	book.visibility_changed.connect(_book_changed)
	_refresh_book()

func fit_book(available: float) -> void:
	var fixed: float = book.get_combined_minimum_size().y - book_scroll.get_combined_minimum_size().y
	var height := maxf(54.0, available - fixed - 54.0)
	book_scroll.custom_minimum_size.y = minf(height, 630.0 if m3 != null else book_page.get_combined_minimum_size().y)

func _build_notices() -> void:
	var hud: Node = settings.get_parent()
	hud.discovery = self
	prompt.theme = hud.skin
	toast.theme = hud.skin
	toast.add_theme_stylebox_override("panel", hud.RoomTheme.surface(hud.RoomTheme.PAPER, 18, 9))
	var row := VBoxContainer.new()
	prompt.add_child(row)
	_label(row, "What does the blob do when you give it a little room?")
	var buttons := HBoxContainer.new()
	row.add_child(buttons)
	_button(buttons, "Open Handbook", func(): handbook.pressed.emit())
	_button(buttons, "Skip", _dismiss_prompt)
	prompt.gui_input.connect(func(event):
		if event is InputEventScreenTouch or event is InputEventScreenDrag:
			prompt.accept_event())
	hud.add_child(prompt)
	intro_pending = receipts.is_empty()
	prompt.visible = intro_pending
	if customization.player_session:
		var strip := HBoxContainer.new()
		toast.add_child(strip)
		thumbnail = hud.RoomTheme.illustration(hud.RoomTheme.ICONS["Handbook"], 54)
		strip.add_child(thumbnail)
		thumbnail.hide()
		message = _label(strip, "")
		read_note = _button(strip, "Read", _read_toast)
		read_note.hide()
		unread_dot = hud.RoomTheme.heading("●", 21)
		unread_dot.add_theme_color_override("font_color", Color("a34d2c"))
		unread_dot.position = Vector2(73, -8)
		unread_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		handbook.add_child(unread_dot)
		unread_dot.hide()
	else:
		message = _label(toast, "")
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(toast)
	toast.hide()
	hud.request_layout()

func _dismiss_prompt() -> void:
	if not intro_pending:
		return
	intro_pending = false
	prompt.hide()
	var draft := receipts.duplicate(true)
	draft[INTRO_SEEN] = true
	if store.set_section(SECTION, draft):
		receipts = draft

func _label(parent: Control, caption: String) -> Label:
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size.x = 300.0
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func _button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 54.0
	settings.connect_menu_button(button, action)
	parent.add_child(button)
	return button

func position_notices(safe: Rect2) -> void:
	for panel in [prompt, toast]:
		panel.reset_size()
		panel.position = Vector2(safe.get_center().x - panel.size.x * 0.5, safe.position.y + 18.0)
	if m3 != null:
		m3.place_cards(safe)
	if reveal != null:
		reveal.size = get_viewport().get_visible_rect().size

func _refresh_book() -> void:
	for id in visible_notes:
		var note: Array = NOTES[id]
		var title: String = note[0] + (" (new)" if new_notes.has(id) else "")
		entries[id].text = title + "\n" + note[2 if receipts.has(id) else 1]
	actions[HUMMING].text = "Invite a hum" if receipts.has(HUMMING) else "Watch for a hum"
	for id in REWARDS:
		if actions.has(id):
			actions[id].text = "View in " + REWARD_MENUS[id]
			actions[id].visible = receipts.has(id) and customization.count(REWARDS[id]) > 0
	actions[SPACE].text = "Watch quietly"
	actions[SPACE].visible = not receipts.has(SPACE)
	reading.visible = receipts.has(SPACE)
	if unread_dot != null:
		unread_dot.visible = not new_notes.is_empty()
	handbook.tooltip_text = "" if new_notes.is_empty() else "New discoveries"
	if actor.companion != null:
		actor.companion.refresh_book()
	if m3 != null and m3.expanded != null and book.is_visible_in_tree():
		m3.expanded.refresh()
	settings.get_parent().request_layout()

func _book_changed() -> void:
	if book.is_visible_in_tree():
		_dismiss_prompt()
		_refresh_book()
		if m3 != null:
			m3.book_opened()
		else:
			(actions[HUMMING] as Button).grab_focus.call_deferred()
	elif reveal == null and _read_new_notes and (m3 == null or m3.saw_discoveries):
		new_notes.clear()
		_refresh_book()
		if not panel_open() and m3 == null:
			handbook.grab_focus.call_deferred()
	_read_new_notes = book.is_visible_in_tree()
	if m3 != null and not _read_new_notes:
		m3.book_closed()

func _panel_changed() -> void:
	if settings.panel.visible:
		cancel_observation()
	if m3 == null:
		sync_notices()

func room_arranging() -> bool:
	return actor.spatial != null and actor.spatial.furniture.arranging

func _arrangement_changed() -> void:
	if m3 != null:
		m3._sync_hint()
	else:
		sync_notices()

func sync_notices() -> void:
	var shown: bool = not settings.get_parent().observing and not room_arranging() and not panel_open()
	prompt.visible = shown and intro_pending
	toast.visible = shown and not celebrating() and notice_time > 0.0
	if m3 != null and actor.spatial != null:
		actor.spatial.show_help(not store_open() and not m3.hint.visible and not toast.visible \
			and shown)

func guide_pending() -> bool:
	return intro_pending or (m3 != null and m3.has_guide_prompt())

func blocks_activity_offer() -> bool:
	return guide_pending() or celebrating() or (not pending.is_empty() and not settings.get_parent().observing) \
		or (notice_time > 0.0 and discovery_messages.has(message.text)) \
		or notices.any(func(caption): return discovery_messages.has(caption))

func panel_open() -> bool:
	return settings.panel.visible

func dismiss_book() -> void:
	settings.panel.hide()
	if m3 == null and handbook.visible:
		handbook.grab_focus()

func _choose(id: String) -> void:
	dismiss_book()
	match id:
		HUMMING:
			request_hum()
		SPACE:
			watching_space = true
			quiet_seconds = 0.0
		SLEEPING, STRETCH, DUET:
			open_item_menu(REWARD_MENUS[id])

func request_hum() -> bool:
	if actor.active_idle == actor.SpecialIdle.HUMMING or hum_requested:
		return true
	if actor.relationship != null and receipts.has(HUMMING) \
		and actor.annoyance > actor.relationship.approach_annoyance_limit:
		_notice("Maybe later. It wants some room.")
		return false
	if not _room_visible() or actor.asleep or actor.sleep_due(actor.idle_time) or _busy():
		_notice("Maybe later.")
		return false
	hum_requested = true
	return true

func open_item_menu(title: String) -> void:
	for button in settings.get_parent().customization_bar.get_children():
		if button.text == title and button.visible:
			button.pressed.emit()
			return

func _room_visible() -> bool:
	return focused and actor.is_visible_in_tree() and not panel_open() and not store_open()

func _busy() -> bool:
	return actor.reaction != actor.Reaction.NONE or actor.jump_returning \
		or (actor.spatial != null and (actor.spatial.walking or actor.spatial.elevation > 0.0))

func cancel_observation(left_room := false) -> void:
	if watching_hum and m3 != null:
		m3.hum_interrupted()
	watching_hum = false
	requested_hum_playing = false
	watching_stretch = false
	quiet_seconds = 0.0
	sleep_seconds = 0.0
	if left_room:
		_decline_request()

func _decline_request() -> void:
	if hum_requested:
		hum_requested = false
		_notice("Maybe later.")
		if m3 != null:
			m3.hum_interrupted()

func room_tapped(accepted: bool) -> void:
	quiet_seconds = 0.0
	if accepted:
		if watching_hum and m3 != null:
			m3.hum_interrupted()
		watching_space = true
		watching_hum = false
		requested_hum_playing = false
		watching_stretch = false
		sleep_seconds = 0.0
		_decline_request()

func select_hum(eligible: bool) -> bool:
	if not hum_requested or not eligible or not _room_visible() or _busy():
		return false
	hum_requested = false
	requested_hum_playing = true
	return true

func reserves_humming() -> bool:
	return (hum_requested or requested_hum_playing) and _room_visible()

func hum_started() -> void:
	watching_hum = _room_visible()

func hum_ended(completed: bool) -> void:
	if completed and watching_hum and _room_visible():
		if m3 != null and receipts.has(HUMMING):
			m3.known_hum_observed()
		else:
			record(HUMMING)
	elif watching_hum and m3 != null:
		m3.hum_interrupted()
	watching_hum = false
	requested_hum_playing = false

func activity_finished(id: String) -> void:
	if id in ACTIVITY_NOTES and not receipts.has(id) and _room_visible():
		record(id)

func stretch_started() -> void:
	watching_stretch = STRETCH in visible_notes and not receipts.has(STRETCH) and _room_visible()

func stretch_ended(completed: bool) -> void:
	if completed and watching_stretch and _room_visible():
		record(STRETCH)
	watching_stretch = false

func advance_observation(delta: float, was_asleep: bool) -> void:
	if not _room_visible():
		cancel_observation(not focused or not actor.is_visible_in_tree())
		return
	if actor.asleep or actor.sleep_due(actor.idle_time):
		_decline_request()
	if was_asleep and actor.asleep and not receipts.has(SLEEPING) and sleep_seconds < SLEEP_SECONDS:
		sleep_seconds += delta
		if sleep_seconds + 0.000001 >= SLEEP_SECONDS:
			sleep_seconds = SLEEP_SECONDS
			record(SLEEPING)
	elif not actor.asleep:
		sleep_seconds = 0.0
	if watching_space and not receipts.has(SPACE):
		quiet_seconds += delta
		if quiet_seconds + 0.000001 >= SPACE_SECONDS and not actor.asleep and actor.annoyance <= 0.0 and not _busy():
			watching_space = false
			record(SPACE)

func can_claim_reward(id: String) -> bool:
	return id in visible_notes and not receipts.has(id) and store.can_write(SECTION) \
		and customization.can_change() and customization.is_available(REWARDS[id])

func record(id: String, related_sections: Dictionary = {}) -> bool:
	if id not in visible_notes:
		return false
	if receipts.has(id):
		return true
	var draft := receipts.duplicate(true)
	var reward: String = REWARDS.get(id, "")
	draft[id] = {} if reward.is_empty() else {"reward": reward}
	if reveal != null:
		var first := not visible_notes.any(func(key): return receipts.has(key))
		draft[id]["pending"] = "major" if first or id == HUMMING or not reward.is_empty() else "note"
	var sections := related_sections.duplicate()
	sections[SECTION] = draft
	var saved: bool
	if not reward.is_empty():
		saved = customization.commit_reward(reward, sections)
	else:
		saved = store.commit_sections(sections)
	if not saved:
		_notice("This discovery couldn't be saved.")
		return false
	receipts = draft
	intro_pending = false
	prompt.hide()
	if not reward.is_empty():
		customization.announce_reward()
	new_notes[id] = true
	_refresh_book()
	if reveal != null:
		pending.append(id)
		m3.discovery_saved(id)
		return true
	var caption: String = NOTES[id][0] + ". " + NOTES[id][2]
	discovery_messages[caption] = true
	if actor.companion != null:
		actor.companion.withdraw_offer()
	_notice(caption)
	if m3 != null:
		m3.discovery_saved(id)
	return true

func show_notice(caption: String) -> void:
	_notice(caption)

func _notice(caption: String) -> void:
	if caption != message.text or not toast.visible:
		if notices.is_empty() or notices.back() != caption:
			notices.append(caption)
	_show_next_notice()

func _show_next_notice() -> void:
	if notice_time > 0.0 or notices.is_empty():
		return
	if actor.relationship != null and actor.relationship.holds_notices():
		return # Shown once the approach, contact or refusal line has finished.
	if celebrating():
		return
	toast_entry = ""
	if read_note != null:
		read_note.hide()
		thumbnail.hide()
	message.text = notices.pop_front()
	notice_time = NOTICE_SECONDS
	sync_notices()
	settings.get_parent().request_layout()

# A reminder is disposable. The discovery and any item have already been committed.
func acknowledge(ids: Array) -> void:
	var draft := receipts.duplicate(true)
	for id in ids:
		if new_notes.has(id):
			draft[id].erase("pending")
			new_notes.erase(id)
			pending.erase(id)
			read_times.erase(id)
	if store.set_section(SECTION, draft):
		receipts = draft
	_refresh_book()

func _read_visible(delta: float) -> void:
	var seen := []
	var viewport := book_scroll.get_global_rect()
	for id in new_notes:
		var entry: Label = entries[id]
		if not entry.is_visible_in_tree() or not viewport.encloses(entry.get_global_rect()):
			read_times.erase(id)
			continue
		read_times[id] = read_times.get(id, 0.0) + delta
		if read_times[id] >= 0.54:
			seen.append(id)
	if not seen.is_empty():
		acknowledge(seen)

func _read_toast() -> void:
	var id := toast_entry
	notice_time = 0.0
	sync_notices()
	m3._open_book("Discoveries", id, handbook)

func _present_result() -> void:
	var hud = settings.get_parent()
	if not _room_visible() or hud.observing or room_arranging() or notice_time > 0 or not notices.is_empty():
		return
	var relation = actor.relationship
	if actor.reaction != actor.Reaction.NONE or actor.jump_returning or actor.companion.holds_idle() \
		or actor.spatial.activities.active() or actor.spatial.activity.startled or actor.spatial.walking \
		or relation.is_interacting() or relation.pointer != relation.NO_POINTER or settings.menu_touch_button != null \
		or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_action_pressed("ui_accept"):
		return
	var id := pending[0]
	for candidate in pending:
		if REWARDS.has(candidate):
			id = candidate
			break
		if receipts[candidate].get("pending") == "major":
			id = candidate
	var grouped := pending.size() > 1 or returning_results
	pending.clear()
	returning_results = false
	if receipts[id].get("pending") == "major":
		reveal.present(id, grouped)
		m3._sync_hint()
	else:
		var caption: String = NOTES[id][0] + "  ·  New discovery\n" + NOTES[id][2]
		if grouped:
			caption = "New in your Handbook\n" + NOTES[id][0]
		discovery_messages[caption] = true
		_notice(caption)
		toast_entry = id
		if actor.room_sound != null:
			actor.room_sound.queue_ui("discovery.found")
		thumbnail.texture = m3.expanded.picture(id)
		thumbnail.show()
		read_note.show()
		hud.request_layout()

func _process(delta: float) -> void:
	if reveal != null:
		if not focused or celebrating():
			return
		if book.is_visible_in_tree() and not new_notes.is_empty():
			_read_visible(delta)
		else:
			read_times.clear()
		if not pending.is_empty():
			_present_result()
		if not toast_entry.is_empty() and notice_time > 0.0:
			if not toast.visible or read_note.has_focus():
				return
			if not settings.get_parent().reduce_motion:
				thumbnail.pivot_offset = thumbnail.size * 0.5
				thumbnail.scale = Vector2.ONE * (1.0 + 0.18 * sin(PI * smoothstep(0, 0.45, NOTICE_SECONDS - notice_time)))
	if notice_time <= 0.0 and not notices.is_empty():
		_show_next_notice()
	if notice_time > 0.0:
		notice_time -= delta
		if notice_time <= 0.0:
			sync_notices()
			settings.get_parent().request_layout()
			_show_next_notice()
