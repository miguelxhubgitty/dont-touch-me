extends Node
## Handbook presentation over the existing discovery and companion records.

const RoomTheme := preload("res://scripts/room_ui_theme.gd")
const AssetCatalog := preload("res://scripts/customization/asset_catalog.gd")
const SECTIONS := ["Discoveries", "Preferences", "Memories"]

var discovery
var guide
var scroll: ScrollContainer
var page: VBoxContainer
var headings: Dictionary = {}
var index: Dictionary = {}
var groups: Dictionary = {}
var cards: Dictionary = {}
var preference: Label
var memory: Label
var progress: Label
var follow_up: Button

func setup(observer, onboarding) -> void:
	discovery = observer
	guide = onboarding
	scroll = observer.book_scroll
	page = observer.book_page
	var original := page.get_children()
	var navigation := HBoxContainer.new()
	observer.book.add_child(navigation)
	observer.book.move_child(navigation, 1)
	var selection := ButtonGroup.new()
	for title in SECTIONS:
		var jump: Button = discovery._button(navigation, title, open_section.bind(title))
		jump.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		jump.add_theme_font_size_override("font_size", 19)
		jump.toggle_mode = true
		jump.button_group = selection
		index[title] = jump

	var notes := _section("Discoveries")
	if discovery.customization.player_session:
		progress = discovery._label(notes, "")
		follow_up = discovery._button(notes, "", _follow_up)
	for id in discovery.visible_notes:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", RoomTheme.surface(RoomTheme.CREAM, 16, 12))
		var row := HBoxContainer.new()
		var illustration := picture(id)
		if illustration != null:
			row.add_child(RoomTheme.illustration(illustration))
		var body := VBoxContainer.new()
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(body)
		var entry: Label = discovery.entries[id]
		entry.custom_minimum_size.x = 0
		entry.reparent(body, false)
		var action: Button = discovery.actions[id]
		action.reparent(body, false)
		_focusable(entry)
		card.add_child(row)
		cards[id] = card
		notes.add_child(card)
	for entry in original:
		if entry.get_parent() == page:
			entry.reparent(notes, false)
	preference = discovery._label(_section("Preferences"), "")
	memory = discovery._label(_section("Memories"), "")
	_select_section("Discoveries")
	refresh()

func _section(title: String) -> VBoxContainer:
	var group := VBoxContainer.new()
	page.add_child(group)
	var heading := RoomTheme.heading(title, 27)
	group.add_child(heading)
	_focusable(heading)
	headings[title] = heading
	groups[title] = group
	return group

func _focusable(label: Label) -> void:
	label.focus_mode = Control.FOCUS_ALL
	var outline := RoomTheme.surface(Color.TRANSPARENT, 8, 0)
	outline.border_color = RoomTheme.SELECTED
	outline.set_border_width_all(2)
	label.focus_entered.connect(func(): label.add_theme_stylebox_override("normal", outline))
	label.focus_exited.connect(func(): label.remove_theme_stylebox_override("normal"))

func _select_section(title: String) -> void:
	for candidate in groups:
		groups[candidate].visible = candidate == title
		index[candidate].set_pressed_no_signal(candidate == title)

func open_section(title: String, discovery_id := "") -> void:
	if not discovery.book.is_visible_in_tree():
		return
	_select_section(title)
	if title == "Discoveries":
		guide.saw_discoveries = true
	var anchor: Control = headings[title] if discovery_id.is_empty() else discovery.entries[discovery_id]
	anchor.grab_focus()
	scroll.scroll_vertical = 0
	discovery.settings.get_parent().request_layout()
	# The first open lays out wrapped labels after the scroll viewport receives its width.
	await get_tree().process_frame
	await get_tree().process_frame
	if anchor.is_visible_in_tree() and anchor.has_focus():
		var target: Control = cards.get(discovery_id, anchor)
		scroll.ensure_control_visible(target if target.size.y <= scroll.size.y else anchor)

func picture(id: String) -> Texture2D:
	if RoomTheme.DISCOVERIES.has(id):
		return RoomTheme.DISCOVERIES[id]
	var reward: String = discovery.REWARDS.get(id, "")
	if reward.is_empty():
		return RoomTheme.ICONS["Handbook"]
	var item: Dictionary = discovery.customization.catalog.item(reward)
	return AssetCatalog.resolve(item.get("asset_id", "")).get("texture")

func _follow_up() -> void:
	discovery.dismiss_book()
	if not discovery.receipts.has(discovery.HUMMING):
		guide.start_guide(false)
	elif discovery.receipts.has(discovery.DUET) and discovery.customization.available_to_place("side-table") > 0:
		discovery.actor.spatial.furniture._choose("side-table")
	else:
		discovery.actor.companion.activities.pressed.emit()

func _progress() -> void:
	var count := 0
	for id in discovery.visible_notes:
		if discovery.receipts.has(id):
			count += 1
	var tune := int(discovery.receipts.has(discovery.HUMMING)) + int(discovery.receipts.has(discovery.DUET))
	headings.Discoveries.text = "Discoveries   ·   %d" % count
	progress.text = "Our first tune    %d of 2" % tune
	if tune == 2:
		if discovery.customization.available_to_place("side-table") > 0:
			follow_up.text = "Place Side Table"
		else:
			follow_up.text = "Play again"
			if not discovery.receipts.has(discovery.TEA):
				progress.text += "\nIt sometimes takes tea at the table."
	else:
		progress.text += "\nPlay together to earn a Side Table."
		follow_up.text = "Choose a tune" if discovery.receipts.has(discovery.HUMMING) else "Show me how"

func refresh() -> void:
	if progress != null:
		_progress()
	var companion: Node = discovery.actor.companion
	var preferred: String = companion.preferred_tune() if companion != null else ""
	preference.text = "You’re still getting to know each other."
	if not preferred.is_empty():
		preference.text = "Often offers " + companion.TUNES[preferred][0] + "."
	if discovery.actor.relationship != null:
		var note: String = discovery.actor.relationship.handbook_note()
		preference.text = note if preferred.is_empty() else preference.text + "\n\n" + note
	memory.text = "Shared moments will appear here."
	if companion != null and not companion.memory.last.is_empty():
		memory.text = "Last duet: " + companion.TUNES[companion.memory.last.tune][0]
	discovery.settings.get_parent().request_layout()
