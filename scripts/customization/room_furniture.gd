extends Node2D
## Room decor consumes saved placements independently of the blob and its animation.

const AssetCatalog := preload("res://scripts/customization/asset_catalog.gd")
const WardrobeMenu := preload("res://scripts/customization/wardrobe_menu.gd")
const RoomFloor := preload("res://scripts/room_floor.gd")
const SpatialMovement := preload("res://scripts/spatial_movement.gd")
const LAYOUT_PATH := "res://assets/customization/room_layout.json"

var customization: Node
var settings: Button
var sprite := Sprite2D.new()
var menu := VBoxContainer.new()
var row := HFlowContainer.new()
var notice := Label.new()
var tiles: Dictionary = {}
var room_layout: Dictionary
var item_layout: Dictionary
var shadow_radii := Vector2.ZERO
var spatial_scale := 1.0
var spatial_max_scale := 1.0

func _ready() -> void:
	sprite.centered = false
	sprite.region_enabled = true
	sprite.z_as_relative = false
	room_layout = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
	add_child(sprite)
	menu.hide()
	add_child(menu)
	menu.add_child(notice)
	row.custom_minimum_size.x = 225.0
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
	settings.add_menu("Furniture", menu, func(): return not customization.furniture_options().is_empty())
	menu.visibility_changed.connect(func(): if menu.visible: _refresh_menu())
	customization.placement_changed.connect(_sync_sprite)
	_sync_sprite()

func _position_sprite() -> void:
	if sprite.texture == null:
		queue_redraw()
		return
	var size := get_viewport_rect().size
	var placement: Dictionary = item_layout.placement
	var zone: Dictionary = room_layout.zones[placement.zone]
	var width_cap := size.x * float(item_layout.max_viewport_width_fraction) / sprite.region_rect.size.x
	var fitted_scale := minf(float(item_layout.scale), width_cap / spatial_max_scale)
	var x := maxf(size.x * float(placement.lateral_fraction), -sprite.offset.x * fitted_scale * spatial_max_scale + 18.0)
	var scale_factor := fitted_scale * spatial_scale
	sprite.scale = Vector2.ONE * scale_factor
	var width := sprite.region_rect.size.x * scale_factor
	sprite.position = Vector2(x, size.y * float(zone.ground_fraction))
	var band: Array = room_layout.movement_band
	var reserve: Array = room_layout.window_reserve
	var window := Rect2(Vector2(reserve[0], reserve[1]) * size, Vector2(reserve[2], reserve[3]) * size)
	var art := sprite.transform * sprite.get_rect()
	var in_zone: bool = zone.ground_fraction < band[0] if placement.zone == "upper" else zone.ground_fraction > band[1]
	sprite.visible = in_zone and not art.intersects(window)
	# Order within each zone is item data; the zone determines which side of the blob draws.
	sprite.z_index = int(zone.depth_sign) * clampi(int(item_layout.render_order), 1, 64)
	shadow_radii = width * Vector2(item_layout.shadow_width_fraction, item_layout.shadow_depth_fraction)
	queue_redraw()

func spatial_approach() -> Dictionary:
	var anchors := spatial_approaches()
	return anchors[0] if not anchors.is_empty() else {}

func navigation_id() -> String:
	return customization.visible_placement() if customization != null and sprite.texture != null and sprite.visible else ""

func navigation_footprints() -> Array[Rect2]:
	var occupied: Array[Rect2] = []
	if not navigation_id().is_empty() and item_layout.has("footprint"):
		var shape: Array = item_layout.footprint
		var ground := SpatialMovement.ground_from_view(sprite.position, get_viewport_rect().size)
		occupied.append(Rect2(ground + Vector2(shape[0], shape[1]), Vector2(shape[2], shape[3])))
	return occupied

func spatial_approaches() -> Array[Dictionary]:
	var anchors: Array[Dictionary] = []
	var id := navigation_id()
	if id.is_empty():
		return anchors
	var ground := SpatialMovement.ground_from_view(sprite.position, get_viewport_rect().size)
	var configured: Array = item_layout.get("approaches", [])
	if configured.is_empty() and item_layout.has("approach_anchor"):
		configured = [{"name": "default", "offset": item_layout.approach_anchor}]
	for anchor: Dictionary in configured:
		var offset: Array = anchor.offset
		var entry: Array = anchor.get("entry_offset", [0, 0])
		anchors.append({"id": id, "name": anchor.name, "point": ground + Vector2(offset[0], offset[1]),
			"entry_offset": Vector2(entry[0], entry[1])})
	return anchors

func sleep_target(movement: SpatialMovement, anchor_name: String) -> Dictionary:
	if not item_layout.has("sleep"):
		return {}
	for target in spatial_approaches():
		if target.name == anchor_name:
			return _mattress_target(movement, target)
	return {}

func _mattress_target(movement: SpatialMovement, target: Dictionary) -> Dictionary:
	var size := get_viewport_rect().size
	var data: Dictionary = item_layout.sleep
	var contact: Array = data.mattress_contact
	var footprint: Array = item_layout.ground_anchor
	var bed := SpatialMovement.ground_from_view(sprite.position, size)
	var offset: Vector2 = target.entry_offset
	var mattress_depth := bed.y + float(data.mattress_depth) + offset.y
	# Resolve the visual contact with the same cap and depth scale as the sprite.
	var width_cap := size.x * float(item_layout.max_viewport_width_fraction) / sprite.region_rect.size.x
	var art_scale := minf(float(item_layout.scale), width_cap / spatial_max_scale) * movement.room_scale(bed.y, size)
	var contact_view := sprite.position + Vector2(contact[0] - footprint[0], contact[1] - footprint[1]) * art_scale + Vector2(offset.x, 0)
	var mattress := Vector2(SpatialMovement.ground_from_view(contact_view, size).x, mattress_depth)
	var ground_view := SpatialMovement.project_ground(mattress, size)
	target.mattress = mattress
	target.height = (ground_view.y - contact_view.y) / movement.room_scale(mattress_depth, size)
	return target if target.height > 0.0 else {}

func set_spatial_projection(max_scale: float) -> void:
	spatial_max_scale = max_scale
	_position_sprite()

func sync_spatial_display(actor_ground_row: float, movement: SpatialMovement, occupant_id := "") -> void:
	if sprite.texture == null:
		return
	var size := get_viewport_rect().size
	var ground := SpatialMovement.ground_from_view(sprite.position, size)
	var factor := movement.room_scale(ground.y, size)
	if not is_equal_approx(factor, spatial_scale):
		spatial_scale = factor
		_position_sprite()
	var order := clampi(int(item_layout.render_order), 1, 64)
	# At an equal ground row the item's configured order breaks the tie.
	sprite.z_index = order + 2 if sprite.position.y >= actor_ground_row else order - 67
	if not occupant_id.is_empty() and occupant_id == customization.visible_placement():
		sprite.z_index = -2
	z_index = sprite.z_index - 1

func _draw() -> void:
	if sprite.texture == null or not sprite.visible:
		return
	draw_set_transform(sprite.position, 0.0, shadow_radii)
	draw_circle(Vector2.ZERO, 1.0, RoomFloor.SHADOW_COLOR)

func _sync_sprite() -> void:
	var id: String = customization.visible_placement()
	item_layout = room_layout.items.get(id, {})
	sprite.texture = null if item_layout.is_empty() else _asset(id).get("texture")
	if sprite.texture != null:
		var bounds: Array = item_layout.art_bounds
		sprite.region_rect = Rect2(bounds[0], bounds[1], bounds[2], bounds[3])
		var foot: Array = item_layout.ground_anchor
		sprite.offset = sprite.region_rect.position - Vector2(foot[0], foot[1])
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
