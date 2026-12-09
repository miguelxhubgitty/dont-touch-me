extends ProgressBar
## Read-only HUD for the isolated developer playtest.

var read_annoyance: Callable

func _ready() -> void:
	name = "DeveloperAnnoyanceMeter"
	max_value = 100.0
	step = 0.0
	show_percentage = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = 18.0
	offset_right = 162.0
	offset_top = -36.0
	offset_bottom = -18.0
	_process(0.0)

func _process(_delta: float) -> void:
	value = read_annoyance.call()
