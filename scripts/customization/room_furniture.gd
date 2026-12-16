extends Node2D
## Room decor consumes saved placements independently of the blob and its animation.

signal arrangement_changed

const AssetCatalog := preload("res://scripts/customization/asset_catalog.gd")
const WardrobeMenu := preload("res://scripts/customization/wardrobe_menu.gd")
const RoomFloor := preload("res://scripts/room_floor.gd")
const SpatialMovement := preload("res://scripts/spatial_movement.gd")
const RoomActivities := preload("res://scripts/room_activities.gd")
const LAYOUT_PATH := "res://assets/customization/room_layout.json"
const REVIEW_SIZES := [Vector2(720, 1280), Vector2(2276, 1280)]
const HUD_TOP := 162.0
const HUD_BOTTOM := 99.0
const POSITION_STEP := 18.0
const ARRANGE_HINT := "Choose furniture to position it, or drag it on the floor."

class GroundShadow extends Node2D:
	var radii := Vector2.ZERO

	func _draw() -> void:
		RoomFloor.draw_shadow(self, Vector2.ZERO, radii)

class RoomGeometry extends Node2D:
	const OVERSCAN := 0.27
	var room: Node2D

	func _draw() -> void:
		var size := get_viewport_rect().size
		var geometry: Dictionary = room.room_layout.room
		var floor: Rect2 = room.placement_area(size)
		var back := Color(geometry.floor_back_color)
		var front := Color(geometry.floor_front_color)
		# Wall and floor continue past the window's sides so a close view can keep an edge-side blob whole.
		var overscan := size.x * OVERSCAN
		draw_rect(Rect2(-overscan, 0.0, size.x + 2.0 * overscan, size.y + overscan), Color(geometry.wall_color))
		var surface := floor
		if surface.position.x <= 0.0:
			surface = surface.grow_side(SIDE_LEFT, overscan)
		if surface.end.x >= size.x:
			surface = surface.grow_side(SIDE_RIGHT, overscan)
		if surface.end.y >= size.y - room.HUD_BOTTOM - 1.0:
			surface.end.y = size.y + overscan # Below the floor sits behind the dock in the full view.
		draw_polygon(PackedVector2Array([surface.position, Vector2(surface.end.x, surface.position.y),
			surface.end, Vector2(surface.position.x, surface.end.y)]), PackedColorArray([back, back, front, front]))
		draw_rect(Rect2(surface.position - Vector2(0.0, 9.0), Vector2(surface.size.x, 9.0)),
			Color(geometry.baseboard_color))
		draw_line(surface.position, Vector2(surface.end.x, surface.position.y), Color(geometry.seam_color), 2.0)
		_draw_window(room._window_rect(size), geometry)
		if room.arranging:
			if floor.has_area():
				draw_rect(floor, Color(0.27, 0.50, 0.36, 0.10))
				draw_rect(floor, Color(0.27, 0.50, 0.36, 0.44), false, 2.0)

	func _draw_window(reserve: Rect2, geometry: Dictionary) -> void:
		var dimensions := Vector2(minf(171.0, reserve.size.x * 0.88), minf(144.0, reserve.size.y * 0.72))
		var frame := Rect2(reserve.get_center() - dimensions * 0.5, dimensions)
		var glass := frame.grow(-9.0)
		var trim := Color(geometry.window_frame)
		draw_rect(frame, Color(geometry.baseboard_color))
		draw_rect(glass, Color(geometry.window_glass))
		draw_rect(frame, trim, false, 2.0)
		draw_line(Vector2(glass.get_center().x, glass.position.y), Vector2(glass.get_center().x, glass.end.y), trim, 4.0)
		draw_line(Vector2(glass.position.x, glass.get_center().y), Vector2(glass.end.x, glass.get_center().y), trim, 4.0)
		draw_rect(Rect2(frame.position.x - 8.0, frame.end.y, frame.size.x + 16.0, 6.0), trim)

## A prop an activity uses, resting on its piece (book, cup, plate, yarn) in the piece's art space.
## RoomActivities sets how it looks each frame: faded while held, rolled away, steam, crumbs.
class RestProp extends Node2D:
	var prop := ""
	var base := Vector2.ZERO
	var alpha := 1.0
	var shift := Vector2.ZERO
	var state := {}

	func _draw() -> void:
		RoomActivities.draw_rest(self)

class Piece extends Sprite2D:
	var key := ""
	var record: Dictionary
	var layout: Dictionary
	var shadow: GroundShadow
	var rests: Dictionary = {}
	var valid := true

var customization: Node
var settings: Button
var pieces: Dictionary = {}
var sprite: Piece:
	get:
		return pieces.get("floor_left")
var item_layout: Dictionary:
	get:
		return sprite.layout if sprite != null else {}
	set(value):
		if sprite != null:
			sprite.layout = value
var menu := VBoxContainer.new()
var row := HFlowContainer.new()
var notice := Label.new()
var tiles: Dictionary = {}
var room_layout: Dictionary
var movement: SpatialMovement
var room_geometry: RoomGeometry
var arranging := false
var arrange_button: Button
var arrange_panel: PanelContainer
var arrange_actions: HBoxContainer
var add_actions: HFlowContainer
var arrange_note: Label
var remove_button: Button
var move_picker: OptionButton
var position_button: Button
var confirm_button: Button
var selected := ""
var pending_item := ""
var preview: Piece
var positioning := false
var drag_index := -2 # -1 is mouse; a touch uses its finger index.
var grab_offset := Vector2.ZERO
var grab_start := Vector2.ZERO
var candidate := Vector2.ZERO
var candidate_valid := false
var candidate_relocation := Vector2.INF
var add_buttons: Dictionary = {}

func _ready() -> void:
	room_layout = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
	menu.hide()
	add_child(menu)
	menu.add_child(notice)
	row.custom_minimum_size.x = 225.0
	menu.add_child(row)
	get_viewport().size_changed.connect(_layout_changed)
	_setup.call_deferred()

func _setup() -> void:
	customization = get_node_or_null("/root/Customization")
	settings = get_node_or_null("../SoundHUD/VolumeButton")
	if customization == null or settings == null or not settings.has_method("add_menu"):
		return
	menu.name = "RoomMenu"
	var label := Label.new()
	label.text = "Furniture"
	menu.add_child(label)
	menu.move_child(label, 0)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.custom_minimum_size.x = 234
	remove_child(menu)
	settings.add_menu("Room", menu, func(): return not customization.furniture_options().is_empty())
	menu.visibility_changed.connect(func(): if menu.is_visible_in_tree(): _refresh_menu())
	customization.placement_changed.connect(_sync_sprite)
	if movement != null:
		_setup_arrange()
	settings.get_parent().menu_header(menu, "Room")
	_sync_sprite()

func _layout_changed() -> void:
	cancel_drag()
	_position_pieces()
	if arranging:
		_fit_arrange_panel()
		_refresh_arrange_buttons()

func _position_pieces() -> void:
	for piece: Piece in pieces.values():
		_project_piece(piece, get_viewport_rect().size)
	if movement != null:
		movement.refresh_navigation(get_viewport_rect().size)
	if room_geometry != null:
		room_geometry.queue_redraw()

func _project_piece(piece: Piece, size: Vector2) -> void:
	var layout: Dictionary = piece.layout
	var placement: Dictionary = layout.placement
	var zone: Dictionary = room_layout.zones[placement.zone]
	var fit := _fit_scale(piece, size)
	var anchor = piece.record.anchor
	var x := maxf(size.x * float(placement.lateral_fraction), -piece.offset.x * fit + 18.0)
	piece.position = Vector2(x, size.y * float(zone.ground_fraction)) if anchor == null else Vector2(anchor[0], anchor[1]) * size
	var ground := SpatialMovement.ground_from_view(piece.position, size)
	var factor := fit * _piece_depth_scale(piece, size)
	piece.scale = Vector2.ONE * factor
	piece.valid = _fits_placement(piece, size)
	piece.visible = piece.valid or arranging
	piece.modulate = Color.WHITE if piece.valid else Color(1.0, 0.39, 0.39, 0.62)
	if _wall_piece(piece):
		piece.z_index = -1100
	elif _floor_covering(piece):
		piece.z_index = -1000
	else:
		piece.z_index = (1 if ground.y >= 0.0 else -1) * clampi(int(layout.render_order), 1, 64)
	if piece.shadow != null:
		piece.shadow.radii = piece.region_rect.size.x * Vector2(layout.shadow_width_fraction, layout.shadow_depth_fraction)
		piece.shadow.queue_redraw()

func _fit_scale(piece: Piece, size: Vector2) -> float:
	if movement != null and not _wall_piece(piece):
		return float(piece.layout.get("spatial_base_scale", piece.layout.scale))
	var cap := size.x * float(piece.layout.max_viewport_width_fraction) / piece.region_rect.size.x
	return minf(float(piece.layout.scale), cap)

func _piece_depth_scale(piece: Piece, size: Vector2, measure_perspective := false) -> float:
	if movement == null or _wall_piece(piece):
		return 1.0
	var depth := SpatialMovement.ground_from_view(piece.position, size).y
	return movement.room_scale(depth, size, measure_perspective)

func _window_rect(size: Vector2) -> Rect2:
	var reserve: Array = room_layout.window_reserve
	return Rect2(Vector2(reserve[0], reserve[1]) * size, Vector2(reserve[2], reserve[3]) * size)

func _art_rect(piece: Piece) -> Rect2:
	return piece.transform * piece.get_rect()

func _wall_piece(piece: Piece) -> bool:
	return piece.layout.get("surface", "floor") == "wall"

func _floor_covering(piece: Piece) -> bool:
	return piece.layout.get("surface") == "floor_covering"

func _solid_floor(piece: Piece) -> bool:
	return not _wall_piece(piece) and not _floor_covering(piece)

func placement_area(size: Vector2) -> Rect2:
	return RoomFloor.floor_rect(size, room_layout.room).intersection(_art_safe_area(size))

func _art_safe_area(size: Vector2) -> Rect2:
	return Rect2(0.0, HUD_TOP, size.x, maxf(0.0, size.y - HUD_TOP - HUD_BOTTOM))

func _fits_placement(piece: Piece, size: Vector2, editor_hud := false) -> bool:
	var art := _art_rect(piece)
	var wall := _wall_piece(piece)
	if movement != null and not wall:
		var factor := _fit_scale(piece, size) * maxf(1.0, _piece_depth_scale(piece, size, true))
		art = Transform2D(0.0, Vector2.ONE * factor, 0.0, piece.position) * piece.get_rect()
	var footprint := Rect2()
	if wall:
		var back := RoomFloor.floor_rect(size, room_layout.room).position.y
		if art.end.y > back or _window_rect(size).intersects(art):
			return false
	else:
		var floor := _footprint(piece, size)
		var floor_top := SpatialMovement.project_ground(floor.position, size)
		footprint = Rect2(floor_top, SpatialMovement.project_ground(floor.end, size) - floor_top)
		if not placement_area(size).grow(0.01).encloses(footprint):
			return false
	if not _art_safe_area(size).encloses(art):
		return false
	if editor_hud and arrange_panel != null and arrange_panel.visible:
		var panel := arrange_panel.get_global_rect()
		panel.position.x += (size.x - get_viewport_rect().size.x) * 0.5
		if panel.intersects(art) or (not wall and panel.intersects(footprint)):
			return false
	return true

func spatial_approach() -> Dictionary:
	var anchors := spatial_approaches()
	return anchors[0] if not anchors.is_empty() else {}

func navigation_id() -> String:
	var ids := PackedStringArray()
	for piece: Piece in pieces.values():
		if piece.valid and _solid_floor(piece):
			ids.append(piece.key + "/" + piece.record.item)
	return "|".join(ids)

func navigation_footprints() -> Array[Rect2]:
	var occupied: Array[Rect2] = []
	for piece: Piece in pieces.values():
		if piece.valid and _solid_floor(piece):
			occupied.append(_footprint(piece, get_viewport_rect().size))
	return occupied

func _footprint(piece: Piece, size: Vector2) -> Rect2:
	var shape: Array = piece.layout.footprint
	var ground := SpatialMovement.ground_from_view(piece.position, size)
	return Rect2(ground + Vector2(shape[0], shape[1]), Vector2(shape[2], shape[3]))

func spatial_approaches() -> Array[Dictionary]:
	var anchors: Array[Dictionary] = []
	for piece: Piece in pieces.values():
		if not piece.valid or not _solid_floor(piece):
			continue
		var ground := SpatialMovement.ground_from_view(piece.position, get_viewport_rect().size)
		var configured: Array = piece.layout.get("approaches", [])
		if configured.is_empty() and piece.layout.has("approach_anchor"):
			configured = [{"name": "default", "offset": piece.layout.approach_anchor}]
		for anchor: Dictionary in configured:
			var offset: Array = anchor.offset
			var entry: Array = anchor.get("entry_offset", [0, 0])
			anchors.append({"id": piece.key, "item": piece.record.item, "name": anchor.name,
				"point": ground + Vector2(offset[0], offset[1]), "entry_offset": Vector2(entry[0], entry[1])})
	return anchors

## Floor points beside each placed piece that rests this prop, with the side the prop is on from there.
## Floor coverings (the woven mat) count too: the blob stands on them.
func activity_spots(prop: String) -> Array[Dictionary]:
	var spots: Array[Dictionary] = []
	var size := get_viewport_rect().size
	for piece: Piece in pieces.values():
		if not piece.valid or not piece.rests.has(prop) or _wall_piece(piece) or movement == null:
			continue
		var ground := SpatialMovement.ground_from_view(piece.position, size)
		for offset: Array in piece.layout.rests[prop].stands:
			var point := ground + Vector2(offset[0], offset[1])
			# Only spots in the blob's own visible band, so the whole activity stays on screen.
			if movement.navigation.segment_clear(point, point) and movement.bounds(size).has_point(point) \
				and absf(point.x) <= movement.visible_limit(point.y, size):
				spots.append({"id": piece.key, "item": piece.record.item, "point": point, "side": -signf(float(offset[0]))})
	return spots

## The same spot if the piece is still placed there, or empty once it moved or left.
func activity_spot(prop: String, key: String, point: Vector2) -> Dictionary:
	for spot: Dictionary in activity_spots(prop):
		if spot.id == key and spot.point.is_equal_approx(point):
			return spot
	return {}

func reading_spots() -> Array[Dictionary]:
	return activity_spots("book")

func sleep_target(spatial: SpatialMovement, anchor_name: String, key := "") -> Dictionary:
	for target in spatial_approaches():
		var piece: Piece = pieces[target.id]
		if target.name == anchor_name and (key.is_empty() or key == target.id) and piece.layout.has("sleep"):
			return _mattress_target(spatial, target, piece)
	return {}

func _mattress_target(spatial: SpatialMovement, target: Dictionary, piece: Piece) -> Dictionary:
	var size := get_viewport_rect().size
	var data: Dictionary = piece.layout.sleep
	var contact: Array = data.mattress_contact
	var footprint: Array = piece.layout.ground_anchor
	var bed := SpatialMovement.ground_from_view(piece.position, size)
	var offset: Vector2 = target.entry_offset
	var mattress_depth := bed.y + float(data.mattress_depth) + offset.y
	# Scale the art-space contact and lateral pose offset at the bed's depth.
	# The ground approach, depth offset and collision footprint stay in room units.
	var depth_scale := _piece_depth_scale(piece, size)
	var contact_offset := Vector2(contact[0] - footprint[0], contact[1] - footprint[1]) * _fit_scale(piece, size)
	var contact_view := piece.position + (contact_offset + Vector2(offset.x, 0)) * depth_scale
	var mattress := Vector2(SpatialMovement.ground_from_view(contact_view, size).x, mattress_depth)
	var ground_view := SpatialMovement.project_ground(mattress, size)
	target.mattress = mattress
	target.height = (ground_view.y - contact_view.y) / spatial.room_scale(mattress_depth, size)
	return target if target.height > 0.0 else {}

func set_spatial_projection(spatial: SpatialMovement) -> void:
	movement = spatial
	if room_geometry == null:
		room_geometry = RoomGeometry.new()
		room_geometry.room = self
		room_geometry.z_index = -1200
		room_geometry.z_as_relative = false
		add_child(room_geometry)
	_position_pieces()
	if settings != null and arrange_panel == null:
		_setup_arrange()

func sync_spatial_display(actor_ground_row: float, occupant_id := "") -> void:
	var size := get_viewport_rect().size
	for piece: Piece in pieces.values():
		if not _wall_piece(piece) and not is_equal_approx(piece.scale.x, _fit_scale(piece, size) * _piece_depth_scale(piece, size)):
			_project_piece(piece, size)
	var ordered: Array = pieces.values().filter(_solid_floor)
	ordered.sort_custom(func(a: Piece, b: Piece):
		return a.key < b.key if is_equal_approx(a.position.y, b.position.y) else a.position.y < b.position.y)
	for index in range(ordered.size()):
		var piece: Piece = ordered[index]
		piece.z_index = 2 * (index + 1) if piece.position.y >= actor_ground_row else 2 * (index - ordered.size() - 1)
		if piece.key == occupant_id:
			piece.z_index = -2

func _sync_sprite() -> void:
	for piece: Piece in pieces.values():
		piece.free()
	pieces.clear()
	var records: Dictionary = customization.visible_room()
	for key: String in records:
		var piece := _make_piece(key, records[key])
		if piece == null:
			continue
		if _solid_floor(piece):
			piece.shadow = GroundShadow.new()
			piece.shadow.z_index = -1
			piece.add_child(piece.shadow)
		for prop: String in piece.layout.get("rests", {}):
			var at: Array = piece.layout.rests[prop].at
			var foot: Array = piece.layout.ground_anchor
			var rest := RestProp.new()
			rest.prop = prop
			rest.base = Vector2(at[0] - foot[0], at[1] - foot[1])
			rest.position = rest.base
			piece.rests[prop] = rest
			piece.add_child(rest)
		add_child(piece)
		pieces[key] = piece
	_position_pieces()
	if movement != null:
		movement.activity.placement_changed(get_parent(), movement)
		movement.sync_display(get_parent())
	_refresh_arrange_buttons()

func _make_piece(key: String, record: Dictionary) -> Piece:
	var layout: Dictionary = room_layout.items.get(record.item, {})
	var texture: Texture2D = _asset(record.item).get("texture")
	if layout.is_empty() or texture == null:
		return null
	var piece := Piece.new()
	piece.key = key
	piece.record = record
	piece.layout = layout.duplicate(true)
	piece.texture = texture
	piece.centered = false
	piece.region_enabled = true
	piece.z_as_relative = false
	var bounds: Array = layout.art_bounds
	piece.region_rect = Rect2(bounds[0], bounds[1], bounds[2], bounds[3])
	var foot: Array = layout.ground_anchor
	piece.offset = piece.region_rect.position - Vector2(foot[0], foot[1])
	return piece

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
	var arrangement: Array = customization.visible_room().values()
	if movement == null:
		_add_tile("", "Empty", placed.is_empty(), locked)
	for id in customization.furniture_options():
		var in_use: bool = arrangement.any(func(record): return record.item == id) if movement != null else placed == id
		_add_tile(id, customization.display_name(id), in_use, locked)

func _add_tile(id: String, title: String, in_use: bool, locked: bool) -> void:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2(127, 111)
	button.icon = _asset(id).get("texture") if not id.is_empty() else preload("res://assets/ui/navigation/empty.png")
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.add_theme_constant_override("icon_max_width", 72)
	button.toggle_mode = true
	button.set_pressed_no_signal(in_use)
	button.tooltip_text = title + (" · Placed in the room" if in_use and not id.is_empty() else "")
	button.disabled = locked
	settings.connect_menu_button(button, _choose.bind(id))
	row.add_child(button)
	tiles[id] = button

func _choose(id: String) -> void:
	if movement != null:
		_enter_arrange()
		if not id.is_empty() and customization.available_to_place(id) > 0:
			_select_item(id)
		return
	if customization.can_change():
		customization.place_furniture(id)
	_refresh_menu.call_deferred()

func _setup_arrange() -> void:
	arrange_button = _arrange_button(menu, "Arrange", _enter_arrange)
	menu.move_child(arrange_button, 0)
	arrange_panel = PanelContainer.new()
	arrange_panel.theme = settings.get_parent().skin
	arrange_actions = HBoxContainer.new()
	add_actions = HFlowContainer.new()
	arrange_note = Label.new()
	arrange_note.add_theme_font_size_override("font_size", 21)
	arrange_note.custom_minimum_size.x = 320.0
	arrange_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var content := VBoxContainer.new()
	arrange_panel.add_child(content)
	content.add_child(arrange_actions)
	content.add_child(add_actions)
	content.add_child(arrange_note)
	arrange_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_arrange_button(arrange_actions, "Done", _finish_arrange)
	remove_button = _arrange_button(arrange_actions, "Remove selected", _remove_selected)
	var placement_actions := HFlowContainer.new()
	content.add_child(placement_actions)
	content.move_child(placement_actions, 2)
	move_picker = OptionButton.new()
	move_picker.custom_minimum_size.y = 54.0
	move_picker.add_theme_font_size_override("font_size", 21)
	move_picker.item_selected.connect(_select_placed)
	placement_actions.add_child(move_picker)
	position_button = _arrange_button(placement_actions, "Position", _start_positioning)
	confirm_button = _arrange_button(placement_actions, "Place here", _confirm_position)
	get_parent().get_node("SoundHUD").add_child(arrange_panel)
	arrange_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	arrange_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	arrange_panel.offset_top = 81.0
	arrange_panel.hide()
	settings.panel.visibility_changed.connect(func():
		if arranging and settings.panel.visible:
			_finish_arrange())

func _arrange_button(container: Control, label: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.add_theme_font_size_override("font_size", 21)
	button.custom_minimum_size.y = 54.0
	container.add_child(button)
	settings.connect_menu_button(button, action)
	return button

func _refresh_arrange_buttons() -> void:
	if arrange_panel == null:
		return
	for id: String in customization.furniture_options():
		if not add_buttons.has(id):
			add_buttons[id] = _arrange_button(add_actions, "+ " + customization.display_name(id), _select_item.bind(id))
		add_buttons[id].disabled = not customization.can_change() or customization.available_to_place(id) == 0
	move_picker.clear()
	move_picker.add_item("Select placed furniture")
	move_picker.set_item_disabled(0, true)
	for key in pieces:
		var piece: Piece = pieces[key]
		move_picker.add_item(customization.display_name(piece.record.item))
		var index := move_picker.item_count - 1
		move_picker.set_item_metadata(index, key)
		if key == selected:
			move_picker.select(index)
	move_picker.disabled = pieces.is_empty() or not customization.can_change()
	var has_selection := pieces.has(selected) or not pending_item.is_empty()
	position_button.disabled = not has_selection or not customization.can_change()
	position_button.visible = not positioning
	confirm_button.visible = positioning
	remove_button.disabled = not pieces.has(selected) or not customization.can_change()
	arrange_panel.reset_size()

func _enter_arrange() -> void:
	if not customization.can_change():
		return
	arranging = true
	settings.panel.hide()
	movement.show_help(false)
	selected = ""
	pending_item = ""
	get_parent().intro_alpha = 0.0
	arrange_note.text = ARRANGE_HINT
	_fit_arrange_panel()
	_refresh_arrange_buttons()
	arrange_panel.show()
	arrange_actions.get_child(0).grab_focus()
	arrangement_changed.emit()
	_position_pieces()

func _fit_arrange_panel() -> void:
	arrange_note.custom_minimum_size.x = clampf(get_viewport_rect().size.x - 54.0, 270.0, 486.0)

func _finish_arrange() -> void:
	cancel_drag()
	arranging = false
	movement.show_help(true)
	arrange_panel.hide()
	arrangement_changed.emit()
	_position_pieces()

func _select_item(id: String) -> void:
	cancel_drag()
	selected = ""
	pending_item = id
	arrange_note.text = "%s selected. Start a drag on the floor or choose Position." % customization.display_name(id)
	_refresh_arrange_buttons()
	position_button.grab_focus()

func _select_placed(index: int) -> void:
	cancel_drag()
	pending_item = ""
	selected = str(move_picker.get_item_metadata(index))
	arrange_note.text = "Choose Position to move this furniture, or remove it."
	_refresh_arrange_buttons()
	position_button.grab_focus()

func _start_positioning() -> void:
	var existing: Piece = pieces.get(selected)
	var id: String = existing.record.item if existing != null else pending_item
	if id.is_empty():
		return
	var origin := existing.position if existing != null else placement_area(get_viewport_rect().size).get_center()
	if not _open_preview({"item": id, "anchor": null}, origin):
		return
	positioning = true
	grab_offset = Vector2.ZERO
	_update_drag(origin)
	_refresh_arrange_buttons()
	confirm_button.grab_focus()

func _confirm_position() -> void:
	if not positioning or preview == null:
		return
	if _commit_preview():
		cancel_drag()
		_refresh_arrange_buttons()
		arrange_actions.get_child(0).grab_focus()

func _remove_selected() -> void:
	cancel_drag()
	if customization.remove_room_placement(selected) == 0:
		selected = ""
		arrange_note.text = "Furniture removed"
	else:
		arrange_note.text = "Placement could not be saved"
	_refresh_arrange_buttons()

func cancel_drag() -> void:
	drag_index = -2
	positioning = false
	if is_instance_valid(preview):
		preview.free()
		preview = null

func _begin_drag(point: Vector2, pointer: int) -> void:
	selected = ""
	var record: Dictionary
	grab_offset = Vector2.ZERO
	if pending_item.is_empty():
		var hit: Piece
		for piece: Piece in pieces.values():
			if piece.visible and _art_rect(piece).has_point(point) and (hit == null or piece.z_index >= hit.z_index):
				hit = piece
		if hit == null:
			_refresh_arrange_buttons()
			return
		selected = hit.key
		record = hit.record.duplicate(true)
		grab_offset = hit.position - point
	else:
		record = {"item": pending_item, "anchor": null}
	if not _open_preview(record, point):
		return
	drag_index = pointer
	_update_drag(point)
	_refresh_arrange_buttons()

func _open_preview(record: Dictionary, point: Vector2) -> bool:
	preview = _make_piece(selected, record)
	if preview == null:
		return false
	grab_start = point
	add_child(preview)
	return true

func _update_drag(point: Vector2) -> void:
	candidate = (point + grab_offset) / get_viewport_rect().size
	preview.record.anchor = [candidate.x, candidate.y]
	_project_piece(preview, get_viewport_rect().size)
	candidate_valid = _valid_preview()
	preview.z_index = 1000
	preview.visible = true
	preview.modulate = Color(0.67, 1.0, 0.76, 0.67) if candidate_valid else Color(1.0, 0.39, 0.39, 0.72)
	if positioning:
		arrange_note.text = "Use arrows or tap to position. %s" % ("Choose Place here to save." if candidate_valid else "This spot is blocked.")
	else:
		arrange_note.text = "Release to place" if candidate_valid else "This position is blocked"

func _valid_preview() -> bool:
	candidate_relocation = Vector2.INF
	if not customization.can_change():
		return false
	var live_size := get_viewport_rect().size
	var actor = get_parent()
	var wall := _wall_piece(preview)
	for size: Vector2 in [live_size] + REVIEW_SIZES:
		_project_piece(preview, size)
		var valid := _fits_placement(preview, size, true)
		var occupied := Rect2() if wall else _footprint(preview, size)
		for piece: Piece in pieces.values():
			if piece.key == selected or _wall_piece(piece) != wall or _floor_covering(piece) != _floor_covering(preview):
				continue
			# Evaluate the saved projection without moving the visible scene.
			var projected := _make_piece(piece.key, piece.record)
			_project_piece(projected, size)
			if (_art_rect(preview).intersects(_art_rect(projected)) if wall else occupied.intersects(_footprint(projected, size))):
				valid = false
			projected.free()
		if not valid:
			_project_piece(preview, live_size)
			return false
	_project_piece(preview, live_size)
	if not _solid_floor(preview):
		return true
	var live := _footprint(preview, live_size).grow(movement.navigation.CLEARANCE + movement.navigation.CONTACT_GAP * 0.5)
	var floor := movement.ground_point(actor)
	var phase := movement.activity.phase
	var using_furniture: bool = phase in [movement.FurnitureActivity.Phase.ENTRY, movement.FurnitureActivity.Phase.SLEEP, movement.FurnitureActivity.Phase.EXIT]
	if using_furniture:
		# A bed edit may release its sleeper, but must leave the old landing clear.
		return not live.has_point(floor) and (selected == movement.activity.id or not live.has_point(floor + movement.activity.offset))
	if live.has_point(floor):
		if actor.asleep or actor.reaction != 0 or actor.jump_returning:
			return false
		var occupied: Array[Rect2] = [_footprint(preview, live_size)]
		for piece: Piece in pieces.values():
			if piece.key != selected and piece.valid and _solid_floor(piece):
				occupied.append(_footprint(piece, live_size))
		candidate_relocation = movement.navigation.nearest_free(floor, movement.bounds(live_size), occupied)
		return candidate_relocation.is_finite()
	return true

func _end_drag(point: Vector2, cancelled := false) -> void:
	if not cancelled and (not pending_item.is_empty() or point.distance_to(grab_start) > 2.0):
		_update_drag(point)
		_commit_preview()
	else:
		arrange_note.text = ARRANGE_HINT
	cancel_drag()
	_refresh_arrange_buttons()

func _commit_preview() -> bool:
	if not candidate_valid:
		arrange_note.text = "This position is blocked. Choose a clear floor spot."
		return false
	if customization.save_room_placement(selected, preview.record.item, candidate) != 0:
		arrange_note.text = "Placement could not be saved"
		return false
	if candidate_relocation.is_finite():
		movement.relocate_from_placement(get_parent(), candidate_relocation)
	arrange_note.text = "A little spot for tea. Let’s see what happens." if pending_item == "side-table" else "Placement saved"
	pending_item = ""
	return true

# Start drags only after HUD controls have had first use of input.
func arrange_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if preview != null or not pending_item.is_empty():
			cancel_drag()
			pending_item = ""
			arrange_note.text = "Placement cancelled"
			_refresh_arrange_buttons()
			arrange_actions.get_child(0).grab_focus()
		else:
			_finish_arrange()
	elif drag_index == -2 and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if positioning:
				_update_drag(event.position)
			else:
				_begin_drag(event.position, -1)
		elif event is InputEventScreenTouch and event.pressed and not event.canceled:
			if positioning:
				_update_drag(event.position)
			else:
				_begin_drag(event.position, event.index)

# Capture the active pointer even if it ends over a HUD control.
func _input(event: InputEvent) -> void:
	if not arranging or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if positioning and event is InputEventKey and event.pressed:
		var direction := Vector2.ZERO
		match event.keycode:
			KEY_LEFT: direction = Vector2.LEFT
			KEY_RIGHT: direction = Vector2.RIGHT
			KEY_UP: direction = Vector2.UP
			KEY_DOWN: direction = Vector2.DOWN
		if direction != Vector2.ZERO:
			var point := preview.position + direction * POSITION_STEP
			_update_drag(point.clamp(Vector2.ZERO, get_viewport_rect().size))
			get_viewport().set_input_as_handled()
			return
	if drag_index == -2:
		return
	if drag_index == -1 and event is InputEventMouseMotion:
		_update_drag(event.position)
	elif drag_index == -1 and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			_end_drag(event.position)
	elif event is InputEventScreenDrag and event.index == drag_index:
		_update_drag(event.position)
	elif event is InputEventScreenTouch and event.index == drag_index:
		if event.canceled or not event.pressed:
			_end_drag(event.position, event.canceled)
	else:
		return
	get_viewport().set_input_as_handled()
