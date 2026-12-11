extends RefCounted
## Shared presentation for the room HUD, menus, Store, and contextual cards.

const INK := Color("302823")
const MUTED := Color("665448")
const PAPER := Color("fcf6ed")
const CREAM := Color("f3e9dc")
const LINE := Color("d9c9b8")
const SELECTED := Color("665346")
const ICONS := {
	"Handbook": preload("res://assets/ui/navigation/handbook.png"),
	"Activities": preload("res://assets/ui/navigation/activities.png"),
	"Wardrobe": preload("res://assets/ui/navigation/wardrobe.png"),
	"Room": preload("res://assets/ui/navigation/room.png"),
	"Settings": preload("res://assets/ui/navigation/settings.png"),
	"Help": preload("res://assets/ui/navigation/help.png"),
}
const DISCOVERIES := {
	"humming": preload("res://assets/ui/navigation/humming.png"),
	"sleeping": preload("res://assets/ui/navigation/sleeping.png"),
	"personal-space": preload("res://assets/ui/navigation/personal-space.png"),
}

static func surface(fill: Color = PAPER, radius := 18, inset := 18) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = LINE
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, inset)
	return style

static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 24
	theme.set_color("font_color", "Label", INK)
	theme.set_color("font_outline_color", "Label", PAPER)
	for state in ["font_color", "font_hover_color", "font_focus_color"]:
		theme.set_color(state, "Button", INK)
		theme.set_color(state, "CheckButton", INK)
	theme.set_color("font_pressed_color", "CheckButton", INK)
	theme.set_color("font_disabled_color", "Button", MUTED)
	theme.set_color("font_pressed_color", "Button", Color.WHITE)
	theme.set_color("font_hover_pressed_color", "Button", Color.WHITE)
	var panel := surface()
	panel.shadow_color = Color("624b3228")
	panel.shadow_size = 5
	panel.shadow_offset = Vector2(0, 3)
	theme.set_stylebox("panel", "PanelContainer", panel)
	theme.set_stylebox("normal", "Button", surface(CREAM, 14, 8))
	theme.set_stylebox("hover", "Button", surface(Color("ebdccb"), 14, 8))
	theme.set_stylebox("pressed", "Button", surface(SELECTED, 14, 8))
	theme.set_stylebox("hover_pressed", "Button", surface(SELECTED, 14, 8))
	theme.set_stylebox("disabled", "Button", surface(Color("f8f1e8"), 14, 8))
	var focus := surface(Color.TRANSPARENT, 14, 0)
	focus.border_color = Color("8d5b3f")
	focus.set_border_width_all(3)
	theme.set_stylebox("focus", "Button", focus)
	theme.set_font_size("font_size", "DockButton", 20)
	theme.set_type_variation("DockButton", "Button")
	theme.set_stylebox("normal", "DockButton", surface(Color.TRANSPARENT, 14, 0))
	theme.get_stylebox("normal", "DockButton").set_border_width_all(0)
	theme.set_stylebox("hover", "DockButton", surface(Color("ebdccb"), 14, 0))
	theme.set_stylebox("pressed", "DockButton", surface(SELECTED, 14, 0))
	theme.set_stylebox("hover_pressed", "DockButton", surface(SELECTED, 14, 0))
	theme.set_constant("icon_max_width", "DockButton", 39)
	theme.set_constant("h_separation", "Button", 8)
	theme.set_constant("separation", "VBoxContainer", 12)
	theme.set_constant("separation", "HBoxContainer", 9)
	theme.set_constant("h_separation", "HFlowContainer", 9)
	theme.set_constant("v_separation", "HFlowContainer", 9)
	theme.set_stylebox("slider", "HSlider", surface(Color("e9dccf"), 7, 5))
	theme.set_stylebox("grabber_area", "HSlider", surface(Color("a08673"), 7, 5))
	var grabber := preload("res://assets/ui/navigation/slider.png")
	theme.set_icon("grabber", "HSlider", grabber)
	theme.set_icon("grabber_highlight", "HSlider", grabber)
	return theme

static func heading(text: String, font_size := 33) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	return label

static func dock_button(button: Button, name: String) -> void:
	button.theme_type_variation = "DockButton"
	button.icon = ICONS[name]
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.clip_text = true
	# Dock buttons already show their name; a repeated tooltip only covers the neighboring label.
	if button.tooltip_text == name:
		button.tooltip_text = ""

static func illustration(texture: Texture2D, dimension := 69) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.custom_minimum_size = Vector2(dimension, dimension)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture
