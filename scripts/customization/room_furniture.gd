extends Node2D
## Room decor consumes saved placements independently of the blob and its animation.

const AssetCatalog := preload("res://scripts/customization/asset_catalog.gd")
const WardrobeMenu := preload("res://scripts/customization/wardrobe_menu.gd")
const FLOOR_ANCHOR := Vector2(0.21, 0.72)

var customization: Node
var settings: Button
var sprite := Sprite2D.new()
var menu := VBoxContainer.new()
var row := HFlowContainer.new()
var notice := Label.new()
var tiles: Dictionary = {}

func _ready() -> void:
	sprite.centered = false
	sprite.scale = Vector2.ONE * 0.42
	add_child(sprite)
	menu.hide()
	add_child(menu)
	menu.add_child(notice)
	menu.add_child(row)
	get_viewport().size_changed.connect(_position_sprite)
	_setup.call_deferred()

func _setup() -> void:
	customization = get_node_or_null("/root/Customization")
	settings = get_node_or_null("../SoundHUD/VolumeButton")
	if customization == null or settings == null or not settings.has_method("add_menu"):
		return
	menu.name = "RoomMenu"
	var label := Label.new()
	label.text = "Floor Left"
	menu.add_child(label)
	menu.move_child(label, 0)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.custom_minimum_size.x = 234
	remove_child(menu)
	settings.add_menu("Room", menu, func(): return not customization.furniture_options().is_empty())
	menu.visibility_changed.connect(func(): if menu.visible: _refresh_menu())
	customization.placement_changed.connect(_sync_sprite)
	_sync_sprite()

func _position_sprite() -> void:
	sprite.position = get_viewport_rect().size * FLOOR_ANCHOR

func _sync_sprite() -> void:
	var asset := _asset(customization.visible_placement())
	sprite.texture = asset.get("texture")
	if sprite.texture != null:
		sprite.offset = -asset.pivot
	_position_sprite()

func _asset(id: String) -> Dictionary:
	return {} if id.is_empty() else AssetCatalog.resolve(customization.catalog.item(id).asset_id)

func _refresh_menu() -> void:
	for child in row.get_children():
		child.free()
	tiles.clear()
	var locked: bool = not customization.can_change()
	var store = get_node_or_null("/root/SaveStore")
	notice.visible = locked
	notice.text = WardrobeMenu.LOCKED_NEWER if store != null and (store.saving_enabled or store.newer_save) else WardrobeMenu.LOCKED_SAVING
	var placed: String = customization.visible_placement()
	_add_tile("", "Empty", placed, locked)
	for id in customization.furniture_options():
		_add_tile(id, customization.display_name(id), placed, locked)

func _add_tile(id: String, title: String, placed: String, locked: bool) -> void:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2(108, 90)
	button.icon = _asset(id).get("texture")
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.add_theme_constant_override("icon_max_width", 72)
	button.toggle_mode = true
	button.set_pressed_no_signal(placed == id)
	button.disabled = locked
	settings.connect_menu_button(button, _choose.bind(id))
	row.add_child(button)
	tiles[id] = button

func _choose(id: String) -> void:
	if customization.can_change():
		customization.place_furniture(id)
	_refresh_menu.call_deferred()
