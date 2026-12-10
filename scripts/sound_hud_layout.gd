extends CanvasLayer

const HudSafeArea := preload("res://scripts/hud_safe_area.gd")
const MARGIN := 20.0
const PANEL_GAP := 8.0
const MIN_DESKTOP_HEIGHT := 540

@onready var sound: Button = $SoundButton
@onready var volume: Button = $VolumeButton
var customization_bar := HBoxContainer.new()
var discovery: Node
var companion: Node
var readable_panel := _readable_panel_style()

static func _readable_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("383632")
	style.set_corner_radius_all(5)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, 12.0)
	return style

func _ready() -> void:
	customization_bar.name = "CustomizationBar"
	add_child(customization_bar)
	_connect_layout.call_deferred()
	if not _uses_safe_area() and OS.has_feature("pc") and get_viewport() is Window:
		var window := get_window()
		window.min_size.y = maxi(window.min_size.y, MIN_DESKTOP_HEIGHT)

func _connect_layout() -> void:
	get_viewport().size_changed.connect(_refresh)
	volume.panel.visibility_changed.connect(_refresh)
	volume.panel.resized.connect(_refresh)
	customization_bar.minimum_size_changed.connect(request_layout)
	_refresh()

func request_layout() -> void:
	_refresh.call_deferred()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and is_node_ready() and _uses_safe_area():
		_refresh()

func _uses_safe_area() -> bool:
	return OS.has_feature("android") or (OS.has_feature("ios") and OS.has_feature("manual_ios_orientation"))

func _refresh() -> void:
	if volume.panel == null:
		return
	var viewport := get_viewport().get_visible_rect()
	_place(HudSafeArea.from_window(get_viewport(), get_window()) if _uses_safe_area() else viewport)

func _place(safe_rect: Rect2) -> void:
	var panel: PanelContainer = volume.panel
	var room_menu := panel.get_node_or_null("RoomMenu") as Control
	var expanded_book: bool = discovery != null and discovery.m3 != null and discovery.book.is_visible_in_tree()
	var readable := expanded_book or (room_menu != null and room_menu.is_visible_in_tree())
	var using_readable := panel.get_theme_stylebox("panel") == readable_panel
	if readable and not using_readable:
		panel.add_theme_stylebox_override("panel", readable_panel)
	elif using_readable and not readable:
		panel.remove_theme_stylebox_override("panel")
	if discovery != null:
		discovery.position_notices(safe_rect)
	var top := safe_rect.position.y + MARGIN
	var side_margin := clampf((safe_rect.size.x - volume.size.x - sound.size.x) * 0.5, 0.0, MARGIN)
	volume.position = Vector2(safe_rect.position.x + side_margin, top)
	sound.position = Vector2(safe_rect.end.x - side_margin - sound.size.x, top)
	var bottom := safe_rect.end.y - MARGIN
	if get_node_or_null("DeveloperAnnoyanceMeter") != null:
		bottom -= 27.0
	customization_bar.reset_size()
	customization_bar.position = Vector2(safe_rect.get_center().x - customization_bar.size.x * 0.5, bottom - customization_bar.size.y)
	if companion != null:
		companion.place_panel(safe_rect, customization_bar.position.y)
	if discovery != null and discovery.m3 != null:
		discovery.m3.expanded.place(safe_rect, customization_bar.position.y)
	if not panel.visible:
		return
	var panel_size := panel.size.max(panel.get_combined_minimum_size())
	var anchor: Button = volume.panel_anchor
	var anchor_rect := anchor.get_global_rect()
	var preferred_left := anchor_rect.position.x if anchor == volume else anchor_rect.get_center().x - panel_size.x * 0.5
	if expanded_book:
		preferred_left = safe_rect.get_center().x - panel_size.x * 0.5
	var left := clampf(preferred_left, safe_rect.position.x,
		maxf(safe_rect.position.x, safe_rect.end.x - panel_size.x))
	var below := anchor_rect.end.y + PANEL_GAP
	var above := anchor_rect.position.y - panel_size.y - PANEL_GAP
	var panel_top := maxf(safe_rect.position.y, above) if anchor != volume or below + panel_size.y > safe_rect.end.y and above >= safe_rect.position.y else below
	panel.position = Vector2(left, panel_top) - volume.position
