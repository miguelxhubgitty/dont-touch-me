extends RefCounted
## Orthographic room plane, shared by the existing blob grounding and room decor.

const BASELINE_FRACTION := 0.58
const SHADOW_DROP := 5.0
const SHADOW_COLOR := Color(0.35, 0.31, 0.24, 0.075)

static func baseline(height: float) -> float:
	return height * BASELINE_FRACTION

static func ground(height: float) -> float:
	return baseline(height) + SHADOW_DROP
