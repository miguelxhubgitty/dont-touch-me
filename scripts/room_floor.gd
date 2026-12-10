extends RefCounted
## Projected room plane, shared by blob grounding, decor and the Arrange guide.

const BASELINE_FRACTION := 0.58
const SHADOW_DROP := 5.0
const SHADOW_COLOR := Color(0.35, 0.31, 0.24, 0.075)

static func baseline(height: float) -> float:
	return height * BASELINE_FRACTION

static func ground(height: float) -> float:
	return baseline(height) + SHADOW_DROP

static func floor_rect(size: Vector2, geometry: Dictionary) -> Rect2:
	var rows: Array = geometry.floor_rows
	var sides: Array = geometry.floor_lateral
	var back := Vector2(sides[0], rows[0]) * size
	var front := Vector2(sides[1], rows[1]) * size
	return Rect2(back, front - back)

static func draw_shadow(canvas: CanvasItem, center: Vector2, radii: Vector2) -> void:
	canvas.draw_set_transform(center, 0.0, radii)
	var ink := SHADOW_COLOR
	for radius: float in [1.17, 1.0, 0.79]:
		ink.a = 0.036 if radius == 1.17 else 0.05
		canvas.draw_circle(Vector2.ZERO, radius, ink, true, -1.0, true)
	canvas.draw_set_transform(Vector2.ZERO)
