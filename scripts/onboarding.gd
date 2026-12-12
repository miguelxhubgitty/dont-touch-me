extends Node
## The guide presents the existing discovery actions. Receipts remain owned by Discovery.

const CHOICE := "visit_guide"
const GUIDED := "guided"
const DISMISSED := "dismissed"
const ATTENDANT := "Welcome to the Blob Store. This little one has a mind of its own. Give it some room and you’ll start to see what it likes. Keep this Handbook for what you find out."
const HINT := "Find out one thing about the blob. Watch its eyes and body when it hums."
const WATCHING := "Give it a moment. Look for three little bobs."
const LATER := "Try when it’s awake and settled."

var discovery
var settings
var expanded: Node
var replay: Button
var store_card := ColorRect.new()
var attendant := PanelContainer.new()
var meet: Button
var skip: Button
var help: Button
var hint := PanelContainer.new()
var instruction: Label
var watch: Button
var skip_guide: Button
var reveal: Button
var guiding := false
var replaying := false
var revealed := ""
var saw_discoveries := false
var opening := "Discoveries"
var opening_entry := ""
var invoker: Button
var card_style: StyleBox
var goal: Label
var player := false
var next_step := false
enum GoalAction { HUM, TUNE, QUIET, ROOM }
var goal_action := GoalAction.HUM

func setup(observer) -> void:
	discovery = observer
	player = discovery.customization.player_session
	settings = observer.settings
	discovery.actor.intro_alpha = 0.0
	card_style = settings.get_parent().readable_panel
	expanded = preload("res://scripts/expanded_handbook.gd").new()
	add_child(expanded)
	expanded.setup(discovery, self)
	var hud: Node = settings.get_parent()
	var help_menu := VBoxContainer.new()
	help_menu.name = "HelpMenu"
	discovery._label(help_menu, "Watch the blob to learn what it does on its own. Tap or click to see how it reacts.")
	discovery._label(help_menu, "Discoveries go in the Handbook. If the blob pulls away or looks bothered, give it a moment.")
	replay = discovery._button(help_menu, "Replay guide", start_guide.bind(true))
	help = settings.add_menu("Help", help_menu, func(): return true)
	hud.menu_header(help_menu, "Help")
	help_menu.visibility_changed.connect(func():
		if help_menu.is_visible_in_tree():
			replay.grab_focus.call_deferred())
	help.name = "HandbookHelp"
	help.tooltip_text = "Replay the discovery guide"
	help.custom_minimum_size.x = 67.0
	_build_store(hud)
	_build_hint(hud)
	settings.panel.visibility_changed.connect(_sync_hint)
	var choice: String = discovery.receipts.get(CHOICE, "") if discovery.receipts.get(CHOICE) is String else ""
	var recognized: bool = discovery.store.has_loaded_profile() or not discovery.receipts.is_empty() \
		or FileAccess.file_exists(hud.sound.settings_path) or FileAccess.file_exists(settings.settings_path)
	var fresh: bool = not recognized and discovery.store.can_write(discovery.SECTION) and discovery.store.notice.is_empty()
	store_card.visible = fresh
	if fresh:
		_room_controls(false)
		meet.grab_focus.call_deferred()
	elif player and choice == GUIDED and not discovery.receipts.has(discovery.DUET):
		if discovery.receipts.has(discovery.HUMMING):
			next_step = true
		else:
			start_guide(false)
	elif choice == GUIDED and not discovery.NOTES.keys().any(func(id): return discovery.receipts.has(id)):
		start_guide(false)
	_sync_hint()
	hud.request_layout()

func add_relationship_help() -> void:
	var page := replay.get_parent() as VBoxContainer
	var note: Label = discovery._label(page, "Choose Closer or press G to approach. Farther gives it space. If it welcomes contact, hold and rub across the blob to pet. Release to stop. A quick tap or click still pokes.")
	page.move_child(note, replay.get_index())

func _build_store(hud: Node) -> void:
	store_card.name = "BlobStore"
	store_card.color = settings.get_parent().RoomTheme.CREAM
	store_card.focus_mode = Control.FOCUS_NONE
	_block_touch(store_card)
	store_card.add_child(attendant)
	attendant.theme = hud.skin
	attendant.add_theme_stylebox_override("panel", card_style)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	attendant.add_child(content)
	var identity := HBoxContainer.new()
	identity.add_child(hud.RoomTheme.illustration(hud.RoomTheme.DISCOVERIES["personal-space"], 76))
	var title: Label = hud.RoomTheme.heading("Blob Store", 37)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	identity.add_child(title)
	content.add_child(identity)
	discovery._label(content, ATTENDANT)
	var row := HBoxContainer.new()
	content.add_child(row)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	meet = discovery._button(row, "Meet the blob", leave_store.bind(true))
	skip = discovery._button(row, "Skip", leave_store.bind(false))
	skip.custom_minimum_size.x = 67.0
	hud.add_child(store_card)

func _build_hint(hud: Node) -> void:
	hint.name = "DiscoveryGuide"
	hint.theme = hud.skin
	hint.add_theme_stylebox_override("panel", card_style)
	_block_touch(hint)
	var content := VBoxContainer.new()
	hint.add_child(content)
	if player:
		var header := HBoxContainer.new()
		content.add_child(header)
		header.add_child(hud.RoomTheme.illustration(expanded.picture(discovery.DUET), 54))
		goal = hud.RoomTheme.heading("Our first tune", 27)
		goal.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		header.add_child(goal)
		hint.minimum_size_changed.connect(hud.request_layout)
	instruction = discovery._label(content, "")
	var row := HFlowContainer.new()
	content.add_child(row)
	watch = discovery._button(row, "Watch for a hum", _request)
	reveal = discovery._button(row, "Find it in your Handbook", _open_result)
	skip_guide = discovery._button(row, "Skip guide", dismiss_guide)
	hud.add_child(hint)

func _block_touch(control: Control) -> void:
	control.gui_input.connect(func(event):
		if event is InputEventScreenTouch or event is InputEventScreenDrag:
			control.accept_event())

func place_cards(safe: Rect2) -> void:
	store_card.position = safe.position
	store_card.size = safe.size
	attendant.size.x = minf(480.0, safe.size.x - 36.0)
	attendant.size.y = attendant.get_combined_minimum_size().y
	attendant.position = (safe.size - attendant.size) * 0.5
	hint.size.x = minf(478.0, safe.size.x - 36.0)
	hint.size.y = hint.get_combined_minimum_size().y
	var top: float = safe.position.y + 18.0
	if discovery.toast.visible:
		top = maxf(top, discovery.toast.position.y + discovery.toast.size.y + 8.0)
	hint.position = Vector2(safe.get_center().x - hint.size.x * 0.5, top)

func leave_store(guide: bool) -> void:
	if not store_card.visible:
		return
	_save_choice(GUIDED if guide else DISMISSED)
	discovery.customization.grant_move_in_items()
	store_card.hide()
	_room_controls(true)
	discovery.actor.audio_manager.play_event("user.game_start")
	if guide:
		start_guide(false)
		watch.grab_focus()
	else:
		_sync_hint()
		discovery.handbook.grab_focus()

func _room_controls(shown: bool) -> void:
	settings.get_parent().set_room_controls(shown)

func _save_choice(choice: String) -> void:
	if discovery.receipts.get(CHOICE) == choice:
		return
	var draft: Dictionary = discovery.receipts.duplicate(true)
	draft[CHOICE] = choice
	if discovery.store.commit_sections({discovery.SECTION: draft}):
		discovery.receipts = draft

func start_guide(replay: bool) -> void:
	if discovery.panel_open():
		discovery.dismiss_book()
	replaying = replay
	guiding = true
	revealed = ""
	instruction.text = "Invite a hum and watch for three little bobs." if discovery.receipts.has(discovery.HUMMING) else HINT
	_sync_hint()
	if replay:
		watch.grab_focus.call_deferred()

func dismiss_guide() -> void:
	if (guiding or next_step) and not replaying:
		_save_choice(DISMISSED)
	guiding = false
	next_step = false
	revealed = ""
	_sync_hint()
	help.grab_focus()

func _request() -> void:
	if player and not replaying:
		match goal_action:
			GoalAction.TUNE:
				discovery.actor.companion.activities.pressed.emit()
				return
			GoalAction.QUIET:
				discovery._choose(discovery.SPACE)
				return
			GoalAction.ROOM:
				discovery.open_item_menu("Room")
				return
	instruction.text = WATCHING if discovery.request_hum() else LATER
	settings.get_parent().request_layout()

func hum_interrupted() -> void:
	if guiding and instruction.text == WATCHING:
		instruction.text = LATER
		settings.get_parent().request_layout()

func known_hum_observed() -> void:
	if guiding and replaying:
		_show_entry(discovery.HUMMING)

func discovery_saved(id: String) -> void:
	if player:
		if id == discovery.HUMMING or id == discovery.DUET or (guiding and not replaying):
			guiding = false
			replaying = false
			next_step = discovery.receipts.get(CHOICE) == GUIDED and not discovery.receipts.has(discovery.DUET)
			_sync_hint()
		return
	if guiding and (not replaying or id == discovery.HUMMING):
		_show_entry(id)

func _show_entry(id: String) -> void:
	var had_focus: bool = watch.has_focus() or skip_guide.has_focus()
	guiding = false
	revealed = id
	_sync_hint()
	if had_focus:
		reveal.grab_focus.call_deferred()

func has_guide_prompt() -> bool:
	return guiding or not revealed.is_empty()

func _sync_hint() -> void:
	hint.visible = not settings.get_parent().observing and not store_card.visible and not discovery.panel_open() \
		and not discovery.room_arranging() and (has_guide_prompt() or next_step)
	discovery.sync_notices()
	instruction.visible = guiding
	watch.visible = guiding
	watch.text = "Invite a hum" if discovery.receipts.has(discovery.HUMMING) else "Watch for a hum"
	reveal.visible = not revealed.is_empty()
	skip_guide.text = "Skip guide" if guiding else "Dismiss"
	if player:
		goal.get_parent().visible = not replaying and revealed.is_empty()
		_update_goal()
	settings.get_parent().request_layout()

# The second step is a suggestion. It must yield to the companion and never reserve a turn.
func _process(_delta: float) -> void:
	if player and (guiding or next_step):
		_update_goal()

func _update_goal() -> void:
	if replaying or not (guiding or next_step):
		return
	var actor = discovery.actor
	var partner = actor.companion
	var available: bool = not settings.get_parent().observing and not store_card.visible \
		and not discovery.panel_open() and not discovery.room_arranging() and not discovery.toast.visible \
		and partner.phase == partner.Phase.ROOM and not discovery.celebrating() \
		and (actor.relationship == null or not actor.relationship.is_interacting())
	hint.visible = available
	if not available:
		return
	var known: bool = discovery.receipts.has(discovery.HUMMING)
	goal.text = "Our first tune    ·    " + ("1 of 2" if known else "0 of 2")
	instruction.show()
	watch.visible = not discovery.hum_requested and not discovery.watching_hum \
		and not (discovery.watching_space and not discovery.receipts.has(discovery.SPACE))
	skip_guide.text = "Maybe later"
	if discovery.hum_requested or discovery.watching_hum:
		var beat := clampi(floori((actor.idle_time - actor.special_idle_started) / actor.HUMMING_BEAT + 0.5), 0, 3)
		instruction.text = "Watch closely…" if not discovery.watching_hum else "Little bobs    " + "●  ".repeat(beat) + "○  ".repeat(3 - beat)
	elif discovery.watching_space and not discovery.receipts.has(discovery.SPACE):
		instruction.text = "Giving it space    " + "●  ".repeat(mini(3, floori(discovery.quiet_seconds)))
	elif actor.asleep or partner.rest.drowsy() or partner.rest.wake_remaining > 0:
		instruction.text = "It’s resting. Try a tune once it’s awake."
		goal_action = GoalAction.ROOM
	elif known and not partner.can_ask():
		instruction.text = partner._retry_cue()
		goal_action = GoalAction.QUIET if actor.annoyance > 0 and not discovery.receipts.has(discovery.SPACE) else GoalAction.ROOM
	elif not known and discovery._busy():
		instruction.text = "Watch for a hum once it settles."
		goal_action = GoalAction.ROOM
	else:
		instruction.text = "Take turns for three rounds to earn a Side Table." if known else "Play together to earn a Side Table. First, look for three little bobs."
		goal_action = GoalAction.TUNE if known else GoalAction.HUM
	watch.text = ["Watch for a hum", "Choose a tune", "Watch quietly", "Open Room"][goal_action]

func _open_result() -> void:
	var id := revealed
	revealed = ""
	_sync_hint()
	_open_book("Discoveries", id, discovery.handbook)

func _open_book(section: String, entry: String, source: Button) -> void:
	opening = section
	opening_entry = entry
	invoker = source
	if discovery.book.is_visible_in_tree():
		book_opened()
	else:
		discovery.handbook.pressed.emit()

func book_opened() -> void:
	expanded.refresh()
	expanded.open_section.call_deferred(opening, opening_entry)
	opening = "Discoveries"
	opening_entry = ""

func book_closed() -> void:
	if not discovery.panel_open():
		var target: Button = invoker if invoker != null else discovery.handbook
		target.grab_focus.call_deferred()
	saw_discoveries = false
	invoker = null
