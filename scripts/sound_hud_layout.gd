extends CanvasLayer

const HudSafeArea := preload("res://scripts/hud_safe_area.gd")
const RoomTheme := preload("res://scripts/room_ui_theme.gd")
const MARGIN := 18.0
const MIN_DESKTOP_HEIGHT := 540
const MENU_ORDER := ["Handbook", "Activities", "Wardrobe", "Room", "Settings", "Help"]

@onready var sound: Button = $SoundButton
@onready var volume: Button = $VolumeButton
var customization_bar := Control.new()
var discovery: Node
var companion: Node
var skin := RoomTheme.build()
var readable_panel := RoomTheme.surface()
var dock := Panel.new()
var shade := ColorRect.new()
var restore: Button
var audio_scroll: ScrollContainer
var audio_body: VBoxContainer
var room_controls_visible := true
var observing := false
var reduce_motion := false
var active_page: Control
var transition: Tween
var shade_transition: Tween

func _ready() -> void:
	shade.color = Color("473a291f")
	shade.hide()
	add_child(shade)
	move_child(shade, 0)
	dock.mouse_filter = Control.MOUSE_FILTER_STOP
	dock.add_theme_stylebox_override("panel", RoomTheme.surface(RoomTheme.PAPER, 23, 0))
	add_child(dock)
	move_child(dock, 1)
	customization_bar.name = "CustomizationBar"
	customization_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	customization_bar.theme = skin
	add_child(customization_bar)
	_connect_layout.call_deferred()
	if not _uses_safe_area() and OS.has_feature("pc") and get_viewport() is Window:
		var window := get_window()
		window.min_size.y = maxi(window.min_size.y, MIN_DESKTOP_HEIGHT)

func _connect_layout() -> void:
	if volume.panel == null:
		return
	shade.gui_input.connect(volume._consume_touch.bind(shade))
	for button in [volume, sound]:
		button.theme = skin
		button.remove_theme_stylebox_override("normal")
		button.remove_theme_color_override("font_color")
	volume.remove_theme_font_size_override("font_size")
	volume.text = "Settings"
	RoomTheme.dock_button(volume, "Settings")
	sound.custom_minimum_size = Vector2(60, 60)
	sound.size = sound.custom_minimum_size
	volume.panel.theme = skin
	_setup_settings()
	var wardrobe := volume.panel.get_node_or_null("WardrobeMenu") as VBoxContainer
	if wardrobe != null:
		menu_header(wardrobe, "Wardrobe")
	if discovery == null or discovery.m3 == null:
		var simple_help := VBoxContainer.new()
		var directions := RoomTheme.heading("Watch the blob or tap to see how it reacts.", 23)
		directions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		simple_help.add_child(directions)
		volume.add_menu("Help", simple_help, func(): return true)
		menu_header(simple_help, "Help")
	restore = Button.new()
	restore.text = "Show HUD"
	restore.theme = skin
	restore.custom_minimum_size = Vector2(114, 48)
	restore.hide()
	add_child(restore)
	volume.connect_menu_button(restore, set_observation.bind(false))
	get_viewport().size_changed.connect(_refresh)
	volume.panel.visibility_changed.connect(_refresh)
	volume.panel.resized.connect(request_layout)
	volume.panel.minimum_size_changed.connect(request_layout)
	_update_room_hud()
	_refresh()

func _setup_settings() -> void:
	var root: VBoxContainer = volume.settings_menu
	var audio: VBoxContainer = volume.volume_menu
	root.get_child(0).text = "Audio"
	if volume.orientation_menu == null and OS.has_feature("pc") and get_viewport() is Window \
		and DisplayServer.get_name() != "headless":
		var orientation := VBoxContainer.new()
		volume.panel.add_child(orientation)
		orientation.hide()
		volume._add_menu_button(root, "Orientation", volume._show_menu.bind(orientation))
		volume._add_menu_button(orientation, "Portrait", _window_orientation.bind(Vector2i(432, 768)))
		volume._add_menu_button(orientation, "Landscape", _window_orientation.bind(Vector2i(1280, 720)))
		volume._add_menu_button(orientation, "Back", volume._show_menu.bind(root))
		menu_header(orientation, "Orientation")
	var accessibility := VBoxContainer.new()
	volume.panel.add_child(accessibility)
	accessibility.hide()
	volume._add_menu_button(root, "Accessibility", volume._show_menu.bind(accessibility))
	volume._add_menu_button(accessibility, "Observe without HUD", set_observation.bind(true))
	reduce_motion = volume.settings.get_value("accessibility", "reduce_ui_motion", false) == true
	var motion := CheckButton.new()
	motion.text = "Reduce menu motion"
	motion.custom_minimum_size.y = 54.0
	motion.set_pressed_no_signal(reduce_motion)
	volume.connect_menu_button(motion, _toggle_ui_motion.bind(motion))
	accessibility.add_child(motion)
	volume._add_menu_button(accessibility, "Back", volume._show_menu.bind(root))
	menu_header(accessibility, "Accessibility")
	volume._add_menu_button(root, "Back", volume.panel.hide)
	menu_header(root, "Settings")
	var controls := audio.get_children().slice(0, -1)
	menu_header(audio, "Audio")
	audio_scroll = ScrollContainer.new()
	audio_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	audio_scroll.follow_focus = true
	audio_body = VBoxContainer.new()
	audio_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	audio_scroll.add_child(audio_body)
	audio.add_child(audio_scroll)
	for control in controls:
		control.reparent(audio_body, false)
	if volume.orientation_menu != null:
		menu_header(volume.orientation_menu, "Orientation")

func _toggle_ui_motion(toggle: CheckButton) -> void:
	reduce_motion = not reduce_motion
	toggle.set_pressed_no_signal(reduce_motion)
	volume.settings.set_value("accessibility", "reduce_ui_motion", reduce_motion)
	volume._save()

func _window_orientation(target: Vector2i) -> void:
	var window := get_window()
	var desktop := DisplayServer.screen_get_usable_rect(window.current_screen)
	var scale := minf(1.0, minf(float(desktop.size.x - 36) / target.x, float(desktop.size.y - 72) / target.y))
	if window.mode == Window.MODE_WINDOWED:
		window.size = Vector2i(Vector2(target) * scale)
		window.position = desktop.get_center() - window.size / 2

func menu_header(menu: VBoxContainer, title: String) -> void:
	var back: Button = menu.get_child(-1)
	var row := HBoxContainer.new()
	row.name = "MenuHeader"
	var label := RoomTheme.heading(title)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	menu.add_child(row)
	menu.move_child(row, 0)
	back.reparent(row, false)
	row.move_child(back, 0)
	back.text = "‹  Back"
	back.custom_minimum_size = Vector2(92, 54)

func request_layout() -> void:
	_refresh.call_deferred()

func set_room_controls(shown: bool) -> void:
	room_controls_visible = shown
	_update_room_hud()

func set_observation(enabled: bool) -> void:
	volume.panel.hide()
	observing = enabled
	_update_room_hud()
	if discovery != null:
		if discovery.m3 != null:
			discovery.m3._sync_hint()
		else:
			discovery.sync_notices()
	if companion != null:
		companion._refresh_panel()
	if discovery != null and discovery.actor.relationship != null:
		discovery.actor.relationship._room_changed()
	if enabled:
		restore.grab_focus.call_deferred()
	else:
		volume.grab_focus.call_deferred()
	request_layout()

func _update_room_hud() -> void:
	var shown := room_controls_visible and not observing
	for control in [volume, sound, customization_bar, dock]:
		control.visible = shown
	if restore != null:
		restore.visible = room_controls_visible and observing
	var meter := get_node_or_null("DeveloperAnnoyanceMeter") as Control
	if meter != null:
		meter.visible = shown
	if discovery != null and discovery.actor.spatial != null and (observing or discovery.m3 == null):
		discovery.actor.spatial.show_help(shown)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if observing:
			set_observation(false)
		elif volume.panel != null and volume.panel.visible:
			volume.panel.hide()
		else:
			return
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and is_node_ready() and _uses_safe_area():
		_refresh()

func _uses_safe_area() -> bool:
	return OS.has_feature("android") or (OS.has_feature("ios") and OS.has_feature("manual_ios_orientation"))

func _refresh() -> void:
	if not is_instance_valid(restore) or volume.panel == null:
		return
	var viewport := get_viewport().get_visible_rect()
	_place(HudSafeArea.from_window(get_viewport(), get_window()) if _uses_safe_area() else viewport)

func _place_dock(safe: Rect2) -> void:
	var columns := 6 if safe.size.x >= 585 else 3
	var rows := floori(float(MENU_ORDER.size()) / columns)
	var cell := Vector2(minf(108.0, floorf((safe.size.x - 2 * MARGIN - 16.0) / columns)), 69)
	var width := cell.x * columns
	var height := cell.y * rows
	var bottom := safe.end.y - MARGIN
	customization_bar.position = Vector2(safe.get_center().x - width / 2, bottom - height - 6.0)
	customization_bar.size = Vector2(width, height)
	dock.position = customization_bar.position - Vector2(8, 6)
	dock.size = customization_bar.size + Vector2(16, 12)
	for button: Button in customization_bar.get_children():
		_place_dock_button(button, button.text, columns, cell)
	_place_dock_button(volume, "Settings", columns, cell)

func _place_dock_button(button: Button, title: String, columns: int, cell: Vector2) -> void:
	var slot := MENU_ORDER.find(title)
	if slot < 0:
		return
	if button.theme_type_variation != "DockButton":
		RoomTheme.dock_button(button, title)
	var location := Vector2(slot % columns, floori(float(slot) / columns)) * cell
	button.custom_minimum_size.x = maxf(0.0, cell.x - 4.0)
	button.add_theme_font_size_override("font_size", 18 if cell.x < 99.0 else 20)
	button.reset_size()
	button.size = cell - Vector2(4, 6)
	button.position = location + Vector2(2, 3)
	if button == volume:
		button.position += customization_bar.position

func _place(safe: Rect2) -> void:
	var panel: PanelContainer = volume.panel
	var opened := panel.is_visible_in_tree()
	shade.position = safe.position
	shade.size = safe.size
	sound.position = Vector2(safe.end.x - MARGIN - sound.size.x, safe.position.y + MARGIN)
	restore.position = Vector2(safe.end.x - MARGIN - restore.size.x, safe.position.y + MARGIN)
	_place_dock(safe)
	var meter := get_node_or_null("DeveloperAnnoyanceMeter")
	if meter != null:
		meter.visible = room_controls_visible and not observing and not opened
		meter.place(safe, dock.position.y)
	if discovery != null:
		discovery.position_notices(safe)
		if discovery.actor.relationship != null:
			discovery.actor.relationship.place(safe, dock.position.y)
	if companion != null:
		var panel_bottom := customization_bar.position.y
		var approach: Control = null if discovery == null or discovery.actor.relationship == null \
			else discovery.actor.relationship.prompt
		if approach != null and approach.visible:
			panel_bottom = minf(panel_bottom, approach.position.y)
		companion.place_panel(safe, panel_bottom)
	if not opened:
		if active_page != null:
			_fade_shade(false)
			volume.panel_anchor.grab_focus.call_deferred()
			active_page = null
		return
	if active_page == null:
		_fade_shade(true)
	var available := customization_bar.position.y - safe.position.y - 2.0 * MARGIN
	var width := minf(safe.size.x - 2.0 * MARGIN, 500.0)
	if discovery != null:
		discovery.fit_book(available)
	if audio_scroll != null:
		var height := maxf(54.0, available - 108.0)
		audio_scroll.custom_minimum_size.y = minf(height, audio_body.get_combined_minimum_size().y)
	for page: Control in panel.get_children():
		if not page.visible:
			continue
		if page.has_method("fit_menu"):
			page.fit_menu(available)
		page.custom_minimum_size.x = maxf(0.0, width - 36.0)
		if active_page != page:
			_fade_page(page)
	panel.reset_size()
	var center := safe.get_center().x
	if safe.size.x >= 950.0:
		center = safe.end.x - MARGIN - maxf(width, panel.size.x) / 2.0
	panel.position = Vector2(center - panel.size.x / 2.0,
		maxf(safe.position.y + MARGIN, customization_bar.position.y - panel.size.y - 16.0)) - volume.position

func _fade_page(page: Control) -> void:
	if transition != null:
		transition.kill()
	if active_page != null:
		active_page.modulate.a = 1.0
	active_page = page
	if reduce_motion:
		return
	page.modulate.a = 0.72
	transition = create_tween()
	transition.tween_property(page, "modulate:a", 1.0, 0.14)

func _fade_shade(opened: bool) -> void:
	if shade_transition != null:
		shade_transition.kill()
	shade.mouse_filter = Control.MOUSE_FILTER_STOP if opened else Control.MOUSE_FILTER_IGNORE
	if reduce_motion:
		shade.visible = opened
		shade.modulate.a = 1.0
		return
	if opened and not shade.visible:
		shade.modulate.a = 0.0
		shade.show()
	shade_transition = create_tween()
	shade_transition.tween_property(shade, "modulate:a", 1.0 if opened else 0.0, 0.14)
	if not opened:
		shade_transition.tween_callback(shade.hide)
