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
