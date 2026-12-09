extends RefCounted
## Room travel for the isolated playtest. The blob still owns all reaction paths.

const Floor := preload("res://scripts/room_floor.gd")
const WALK_SPEED := 288.0
const LIFT_SPEED := 180.0
const ROOM_HEIGHT := 1280.0

class Decoration extends Node2D:
	var actor: Node2D
	var title: bool

	func _draw() -> void:
		if title:
			actor._draw_intro(self)
		else:
			actor._draw_ground_shadow(self, actor.spatial.elevation)

var depth := 0.0
var elevation := 0.0
var target_id := ""
var lowering := false
var perspective := false
var layout: Dictionary
var furniture: Node2D
var help := Label.new()
var title := Decoration.new()
var shadow := Decoration.new()
var status := ""

func setup(actor: Node2D, room: Node2D, hud: CanvasLayer) -> void:
	furniture = room
	layout = room.room_layout.spatial
	room.set_as_top_level(true)
	for decoration in [title, shadow]:
		decoration.actor = actor
		decoration.top_level = true
		decoration.z_as_relative = false
		actor.add_child(decoration)
	title.title = true
	title.z_index = -100
	shadow.z_index = -1
	help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_color_override("font_color", Color("#514b45"))
	help.add_theme_font_size_override("font_size", 16)
	hud.add_child(help)
	help.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	help.offset_top = 107.0
	help.offset_bottom = 161.0
	perspective = "--dtm-spatial-perspective" in OS.get_cmdline_user_args()

static func project_ground(point: Vector2, viewport: Vector2) -> Vector2:
	return Vector2(viewport.x * 0.5 + point.x, Floor.baseline(viewport.y) + point.y * viewport.y / ROOM_HEIGHT)

static func ground_from_view(point: Vector2, viewport: Vector2) -> Vector2:
	return Vector2(point.x - viewport.x * 0.5, (point.y - Floor.baseline(viewport.y)) * ROOM_HEIGHT / viewport.y)

func bounds(viewport: Vector2) -> Rect2:
	var margin := float(layout.side_margin)
	if perspective:
		margin *= maxf(1.0, float(layout.scale_range[1]))
	var half_width := maxf(0.0, viewport.x * 0.5 - margin)
	var rows: Array = layout.walk_rows
	var far_depth := (float(rows[0]) - Floor.BASELINE_FRACTION) * ROOM_HEIGHT
	var near_depth := (float(rows[1]) - Floor.BASELINE_FRACTION) * ROOM_HEIGHT
	return Rect2(-half_width, far_depth, half_width * 2.0, near_depth - far_depth)

func room_scale(at_depth: float, viewport: Vector2) -> float:
	if not perspective:
		return 1.0
	var area := bounds(viewport)
	var blend := clampf(inverse_lerp(area.position.y, area.end.y, at_depth), 0.0, 1.0)
	return lerpf(float(layout.scale_range[0]), float(layout.scale_range[1]), blend)

func reset() -> void:
	depth = 0.0
	elevation = 0.0
	lowering = false
	target_id = ""
	status = ""

func on_poke() -> void:
	if not target_id.is_empty():
		status = "Approach interrupted"
	target_id = ""
	lowering = elevation > 0.0

func request_approach(actor: Node2D) -> void:
	var target: Dictionary = furniture.spatial_approach()
	if actor.reaction != 0 or actor.jump_returning or actor.asleep:
		status = "Wait until the blob is awake and settled"
	elif target.is_empty() or not _reachable(target.point, actor.last_size):
		status = "No reachable furniture anchor"
	else:
		target_id = target.id
		lowering = elevation > 0.0
		status = "Approaching furniture"
		actor.intro_alpha = 0.0

func _reachable(point: Vector2, viewport: Vector2) -> bool:
	var area := bounds(viewport)
	return point.is_equal_approx(point.clamp(area.position, area.end))

func move(actor: Node2D, delta: float, direction: Vector2, lift: float) -> void:
	if lowering:
		elevation = move_toward(elevation, 0.0, LIFT_SPEED * delta)
		lowering = elevation > 0.0
	if actor.reaction != 0 or actor.jump_returning or actor.asleep:
		if not target_id.is_empty():
			target_id = ""
			status = "Approach cancelled"
		return
	var viewport: Vector2 = actor.last_size
	var ground := Vector2(actor.anchor.x - viewport.x * 0.5, depth)
	var next := ground
	var manual := not direction.is_zero_approx() or not is_zero_approx(lift)
	if manual:
		target_id = ""
		status = ""
		actor.intro_alpha = 0.0
		next += direction.limit_length() * WALK_SPEED * delta
		if not lowering:
			elevation = clampf(elevation + lift * LIFT_SPEED * delta, 0.0, float(layout.max_elevation))
	elif not target_id.is_empty():
		var target: Dictionary = furniture.spatial_approach()
		if target.get("id", "") != target_id or not _reachable(target.point, viewport):
			target_id = ""
			status = "Furniture anchor unavailable"
		elif not lowering:
			next = ground.move_toward(target.point, WALK_SPEED * delta)
			if next.is_equal_approx(target.point):
				target_id = ""
				status = "At furniture anchor"
	else:
		return
	var area := bounds(viewport)
	next = next.clamp(area.position, area.end)
	depth = next.y
	actor.set_spatial_ground(project_ground(next, viewport))

func sync_display(actor: Node2D) -> void:
	var factor := room_scale(depth, actor.last_size)
	var pivot := Vector2(actor.body_position.x, actor.anchor.y)
	actor.scale = Vector2.ONE * factor
	actor.position = pivot * (1.0 - factor) - Vector2(0.0, elevation * factor)
	furniture.sync_spatial_display(actor.anchor.y, self)
	title.queue_redraw()
	shadow.queue_redraw()
	help.text = "WASD move   Q/E lower/lift   F approach   P perspective\nX %d   Z %d   Y %d   ·   %s%s" % [
		roundi(actor.body_position.x - actor.last_size.x * 0.5), roundi(depth),
		roundi(actor.reaction_elevation + elevation), "Perspective" if perspective else "Orthographic",
		"" if status.is_empty() else "   ·   " + status]
