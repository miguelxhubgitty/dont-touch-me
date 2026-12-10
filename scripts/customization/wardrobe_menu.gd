extends VBoxContainer
## Uses each item's own image from asset_map.json as its thumbnail. Calls only
## Customization.equip/unequip; knows nothing about files or saving. Rebuilt from Customization
## state after every tap, so what is shown pressed is always what is saved.

const AssetCatalog := preload("res://scripts/customization/asset_catalog.gd")
const TILE := Vector2(130, 114)
const THUMBNAIL := 76
const MAX_HEIGHT := 540.0 # Rows scroll beyond this; the HUD also keeps the panel in the safe area.
const SLOT_NAMES := {"head": "Head", "face": "Face", "neck": "Neck", "back": "Back"}
const LOCKED_NEWER := "Outfits can't be changed: this save is from a newer version."
const LOCKED_SAVING := "Outfits can't be changed: saving is unavailable."

var customization: Node
var settings # audio_volume_controls.gd, for its touch handling
var content := VBoxContainer.new()
var scroll := ScrollContainer.new()
var message := Label.new()
var tiles: Dictionary = {} # "slot/id" ("slot/" for None) -> Button, for tests

func setup(customization_node: Node, settings_button) -> void:
	customization = customization_node
	settings = settings_button
	name = "WardrobeMenu"
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size.x = 292
	add_child(message)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	content.minimum_size_changed.connect(_resize_scroll)
	add_child(scroll)
	visibility_changed.connect(func(): if is_visible_in_tree(): refresh())

func has_items() -> bool:
	return customization != null and not customization.wardrobe().is_empty()

func locked_reason() -> String:
	if customization.can_change():
		return ""
	var store := customization.get_node_or_null("/root/SaveStore")
	return LOCKED_SAVING if store == null or (not store.saving_enabled and not store.newer_save) else LOCKED_NEWER

func refresh() -> void:
	for child in content.get_children():
		child.free()
	tiles.clear()
	var reason := locked_reason()
	message.text = reason
	message.visible = reason != ""
	for row in customization.wardrobe():
		var label := Label.new()
		label.text = SLOT_NAMES.get(row.slot, row.slot.capitalize())
		content.add_child(label)
		var flow := HFlowContainer.new()
		flow.custom_minimum_size.x = 292
		content.add_child(flow)
		var group := ButtonGroup.new()
		group.allow_unpress = true
		_tile(flow, group, row.slot, "", "None", null, row.worn == "", reason != "")
		for id in row.items:
			_tile(flow, group, row.slot, id, customization.display_name(id), _thumbnail(id), row.worn == id, reason != "")
	_resize_scroll()

func _resize_scroll() -> void:
	scroll.custom_minimum_size.y = minf(content.get_combined_minimum_size().y, MAX_HEIGHT)

func fit_menu(available: float) -> void:
	var fixed := get_combined_minimum_size().y - scroll.get_combined_minimum_size().y
	scroll.custom_minimum_size.y = minf(maxf(54.0, available - fixed - 54.0), content.get_combined_minimum_size().y)

func _tile(flow: HFlowContainer, group: ButtonGroup, slot: String, id: String, title: String, icon: Texture2D, worn: bool, locked: bool) -> void:
	var tile := Button.new()
	tile.custom_minimum_size = TILE
	tile.toggle_mode = true
	tile.button_group = group
	tile.set_pressed_no_signal(worn)
	tile.disabled = locked
	tile.text = title
	tile.tooltip_text = title + (" (worn)" if worn else "")
	tile.clip_text = true
	tile.icon = icon if icon != null else preload("res://assets/ui/navigation/empty.png")
	tile.expand_icon = true
	tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	tile.add_theme_constant_override("icon_max_width", THUMBNAIL)
	settings.connect_menu_button(tile, choose.bind(slot, id))
	flow.add_child(tile)
	tiles[slot + "/" + id] = tile

func _thumbnail(id: String) -> Texture2D:
	var asset := AssetCatalog.resolve(customization.catalog.item(id).asset_id)
	return asset.get("texture")

## One tap: wear id in slot, or take the slot's item off (id ""). The tile already worn, or None on
## a slot that already looks empty, changes nothing, so a saved item this build can't show is kept.
func choose(slot: String, id: String) -> int:
	var worn := ""
	for row in customization.wardrobe():
		if row.slot == slot:
			worn = row.worn
	var result := 0
	if id != worn:
		result = customization.unequip(slot) if id == "" else customization.equip(id)
	if is_inside_tree():
		refresh.call_deferred()
	else:
		refresh()
	return result
