extends Node
## A view over the discovery, companion, and customization owners.

const SECTIONS := ["Discoveries", "Activities", "Preferences", "Items", "Memories"]

var discovery
var guide
var scroll: ScrollContainer
var page: VBoxContainer
var headings: Dictionary = {}
var index: Dictionary = {}
var activity_clue: Label
var preference: Label
var items: Label
var wardrobe: Button
var furniture: Button
var replay: Button

func setup(observer, onboarding) -> void:
	discovery = observer
	guide = onboarding
	var companion: Node = observer.actor.companion
	var back: Button = observer.book.get_child(-1)
	back.text = "Back to room"
	if companion != null:
		scroll = companion.book_scroll
		page = companion.book_page
	else:
		scroll = ScrollContainer.new()
		page = VBoxContainer.new()
		scroll.follow_focus = true
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var entries: Array = observer.book.get_children()
		scroll.add_child(page)
		observer.book.add_child(scroll)
		observer.book.move_child(scroll, 0)
		for child in entries:
			if child != back:
				child.reparent(page, false)
	scroll.custom_minimum_size.x = 354.0
	var original := page.get_children()
	var title_row: Control = original[0]
	title_row.reparent(observer.book, false)
	observer.book.move_child(title_row, 0)
	var navigation := GridContainer.new()
	navigation.columns = 3
	observer.book.add_child(navigation)
	observer.book.move_child(navigation, 1)
	for title in SECTIONS:
		var jump: Button = discovery._button(navigation, title, open_section.bind(title))
		jump.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		index[title] = jump

	var notes := _section("Discoveries")
	for entry in original.slice(1):
		if companion == null or entry != companion.book_section:
			entry.reparent(notes, false)
	for entry in discovery.entries.values():
		_focusable(entry)
	var activities := _section("Activities")
	activity_clue = discovery._label(activities, "")
	if companion != null:
		companion.book_section.reparent(activities, false)
		companion.refresh_book()
	preference = discovery._label(_section("Preferences"), "")
	var belongings := _section("Items")
	items = discovery._label(belongings, "")
	wardrobe = discovery._button(belongings, "View in Wardrobe", discovery.open_item_menu.bind("Wardrobe"))
	furniture = discovery._button(belongings, "View in Furniture", discovery.open_item_menu.bind("Furniture"))
	discovery._label(_section("Memories"), "Shared story moments will appear here.")
	var help_card := _section("Help")
	discovery._label(help_card, "Watch to learn what the blob does on its own. You can also tap or click to see how it reacts. Discoveries appear in the Handbook.")
	replay = discovery._button(help_card, "Replay guide", guide.start_guide.bind(true))
	refresh()

func _section(title: String) -> VBoxContainer:
	var group := VBoxContainer.new()
	page.add_child(group)
	var heading: Label = discovery._label(group, title)
	heading.add_theme_font_size_override("font_size", 21)
	_focusable(heading)
	headings[title] = heading
	return group

func _focusable(label: Label) -> void:
	label.focus_mode = Control.FOCUS_ALL
	var outline := StyleBoxFlat.new()
	outline.bg_color = Color.TRANSPARENT
	outline.border_color = Color.WHITE
	outline.set_border_width_all(2)
	label.focus_entered.connect(func(): label.add_theme_stylebox_override("normal", outline))
	label.focus_exited.connect(func(): label.remove_theme_stylebox_override("normal"))

func open_section(title: String, discovery_id := "") -> void:
	if not discovery.book.is_visible_in_tree():
		return
	if title == "Discoveries":
		guide.saw_discoveries = true
	var heading: Control = headings[title]
	if title == "Help":
		replay.grab_focus()
	elif not discovery_id.is_empty():
		var entry: Control = discovery.entries[discovery_id]
		entry.grab_focus()
		heading = entry
	else:
		heading.grab_focus()
	scroll.scroll_vertical = roundi(heading.global_position.y - page.global_position.y)

func place(safe: Rect2, bottom: float) -> void:
	var fixed: float = discovery.book.get_combined_minimum_size().y - scroll.get_combined_minimum_size().y
	var available := maxf(54.0, bottom - safe.position.y - discovery.settings.size.y - fixed - 56.0)
	scroll.custom_minimum_size.y = minf(available, page.get_combined_minimum_size().y)
	if discovery.book.is_visible_in_tree():
		discovery.settings.panel.reset_size()

func refresh() -> void:
	var companion: Node = discovery.actor.companion
	var preferred: String = companion.preferred_tune() if companion != null else ""
	preference.text = "You’re still getting to know each other."
	if not preferred.is_empty():
		preference.text = "Often offers " + companion.TUNES[preferred][0] + "."
	if companion == null:
		activity_clue.text = "Shared activities appear here when available."
	elif companion.knows_hum():
		activity_clue.text = "Take turns with the blob. Either of you can stop."
	else:
		activity_clue.text = "Discover Humming to try trading a tune."
	_refresh_items()
	discovery.settings.get_parent().request_layout()

func _refresh_items() -> void:
	var owned: Node = discovery.customization
	var lines := PackedStringArray()
	var outfits: Array = owned.wardrobe()
	for row in outfits:
		for id in row.items:
			lines.append(_item_name(id) + (" (worn)" if row.worn == id else ""))
	var furnishings: Array = owned.furniture_options()
	var placements: Array = owned.visible_room().values()
	furnishings.sort_custom(func(a, b): return owned.display_name(a).naturalnocasecmp_to(owned.display_name(b)) < 0)
	for id in furnishings:
		var placed := placements.filter(func(value): return value.item == id).size()
		lines.append(_item_name(id) + (" (%d placed)" % placed if placed > 0 else ""))
	items.text = "\n".join(lines) if not lines.is_empty() else "Watch the blob sleep to discover the Nightcap."
	wardrobe.visible = not outfits.is_empty()
	furniture.visible = not furnishings.is_empty()

func _item_name(id: String) -> String:
	var count: int = discovery.customization.count(id)
	return discovery.customization.display_name(id) + (" ×%d" % count if count > 1 else "")
