extends ProgressBar
## Read-only HUD for the isolated developer playtest.

const RoomTheme := preload("res://scripts/room_ui_theme.gd")

var read_annoyance: Callable
var caption := Label.new()

func _ready() -> void:
	name = "DeveloperAnnoyanceMeter"
	max_value = 100.0
	step = 0.0
	show_percentage = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	add_theme_stylebox_override("background", RoomTheme.surface(Color("f3e9dc"), 8, 0))
	add_theme_stylebox_override("fill", RoomTheme.surface(Color("79584b"), 8, 0))
	caption.add_theme_color_override("font_color", RoomTheme.INK)
	caption.add_theme_font_size_override("font_size", 19)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caption)
	caption.position.y = -27.0
	size = Vector2(144.0, 16.0)
	_process(0.0)

func place(safe: Rect2, dock_top: float) -> void:
	var y := dock_top - 25.0 if safe.size.x >= 540.0 else safe.position.y + 198.0
	position = Vector2(safe.position.x + 18.0, maxf(safe.position.y + 27.0, y))

func _process(_delta: float) -> void:
	value = read_annoyance.call()
	caption.text = "Annoyance  %d" % roundi(value)
