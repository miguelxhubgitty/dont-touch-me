extends "res://scripts/activities/activity.gd"
## A little snack on the woven mat: sit, three bites of a biscuit with crumbs falling to the mat,
## chewing between bites, then a happy wiggle. The plate is whole again afterwards (no depletion).

const Tea := preload("res://scripts/activities/tea.gd")
const SIT_TIME := 0.45
const BITE_TIME := 0.36
const CHEW_TIME := 0.9
const SAVOR_TIME := 1.35
const BITES := 3
## Crumbs fall this long, then rest on the mat and fade out by CRUMB_TIME.
const FALL_TIME := 0.27
const CRUMB_TIME := 4.5
const REFILL_TIME := 1.8
const RADIUS := 24.0
const NOTCH := 14.0
## Bites come from the top of the biscuit (the side facing the mouth).
const NOTCH_ANGLES := [-PI * 0.3, -PI * 0.72, -PI * 0.5]
const BISCUIT := Color("d6a35c")
const BISCUIT_EDGE := Color("b5803f")
const PLATE := Color("f1ece2")
const PLATE_RIM := Color("cdbfa9")

var bites := 0
var bitten := false
## Falling and resting crumbs: start (blob space), land (blob space and canvas), birth time, piece.
var crumbs: Array[Dictionary] = []
## Piece key -> effects_time when the biscuit on its plate was put back.
var refilled_at := {}

func receipt() -> String:
	return "snack"

func rest_name() -> String:
	return "plate"

func first_phase() -> int:
	return ctl.Phase.SIT

func begin(_movement, _target: Dictionary) -> void:
	bites = 0
	bitten = false

func step(_movement, ground: Vector2, _delta: float) -> Vector2:
	var P = ctl.Phase
	var t: float = ctl.elapsed
	match ctl.phase:
		P.SIT:
			if t >= SIT_TIME:
				ctl.enter(P.BITE)
		P.BITE:
			if not bitten and t >= BITE_TIME * 0.5:
				bitten = true
				bites += 1
				_drop_crumbs()
			if t >= BITE_TIME:
				ctl.enter(P.CHEW)
		P.CHEW:
			if t >= CHEW_TIME:
				bitten = false
				ctl.enter(P.BITE if bites < BITES else P.SAVOR)
		P.SAVOR:
			if t >= SAVOR_TIME:
				ctl.finish(true)
	return ground

func ended(done: bool) -> void:
	# Interrupted: the biscuit is back on the plate at once. Finished: it reappears gently.
	refilled_at[ctl.piece_id] = ctl.effects_time if done else -INF
	bites = 0

func held() -> float:
	var P = ctl.Phase
	match ctl.phase:
		P.SIT:
			return smoothstep(0.09, 0.36, ctl.elapsed)
		P.BITE, P.CHEW, P.SAVOR:
			return 1.0
	return 0.0

## How much of the held biscuit is still visible (the last morsel goes in while chewing).
func remains() -> float:
	if ctl.phase == ctl.Phase.SAVOR or (ctl.phase == ctl.Phase.CHEW and bites >= BITES):
		return 0.0 if ctl.phase == ctl.Phase.SAVOR else 1.0 - smoothstep(0.18, 0.54, ctl.elapsed)
	return 1.0

func _biscuit_point() -> Vector2:
	var lean := 0.0
	if ctl.phase == ctl.Phase.BITE:
		lean = sin(PI * clampf(ctl.elapsed / BITE_TIME, 0.0, 1.0))
	return held_point(held(), -24.0) + Vector2(0.0, -12.0 * lean)

func _drop_crumbs() -> void:
	var rng: RandomNumberGenerator = ctl.rng
	var from := _biscuit_point() + Vector2(0.0, -RADIUS * 0.6)
	var born: float = ctl.effects_time - (FALL_TIME if ctl.reduce_motion() else 0.0)
	for index in range(rng.randi_range(2, 4)):
		var land := Vector2(actor.body_position.x + rng.randf_range(-63.0, 63.0), actor.anchor.y + rng.randf_range(-9.0, 9.0))
		crumbs.append({"start": from + Vector2(rng.randf_range(-12.0, 12.0), 0.0), "land": land,
			"canvas": ctl.prop.to_global(land), "born": born, "piece": ctl.piece_id, "size": rng.randf_range(3.6, 5.4)})

func apply_pose() -> void:
	var P = ctl.Phase
	var t: float = ctl.elapsed
	var sitting := smoothstep(0.0, SIT_TIME, t) if ctl.phase == P.SIT else 1.0
	ctl.shape(Vector2(0.036, -0.045) * sitting)
	match ctl.phase:
		P.SIT:
			ctl.shape(Vector2(0.054, -0.063) * sin(PI * clampf(t / SIT_TIME, 0.0, 1.0)))
			actor.gaze = actor.gaze.lerp(Vector2(ctl.side * 14.0, 10.0), sitting)
		P.BITE:
			var u := clampf(t / BITE_TIME, 0.0, 1.0)
			if u < 0.5:
				ctl.shape(Vector2(-0.027, 0.054) * sin(PI * u * 2.0))
				actor.eye_open = maxf(actor.eye_open, 1.15)
			else:
				ctl.shape(Vector2(0.081, -0.081) * sin(PI * (u - 0.5) * 2.0))
			actor.gaze = Vector2(0.0, 10.0)
		P.CHEW:
			var wobble := sin(t * TAU * 3.6) * (1.0 - smoothstep(0.63, CHEW_TIME, t))
			ctl.shape(Vector2(0.036, -0.018) * wobble)
			actor.contact_squint = maxf(actor.contact_squint, 0.27)
		P.SAVOR:
			var settle := 1.0 - smoothstep(SAVOR_TIME - 0.36, SAVOR_TIME, t)
			actor.body_angle += 0.09 * sin(t * TAU * 2.2) * settle
			ctl.shape(Vector2(0.018, -0.027) * sin(t * TAU * 4.4) * settle)
			actor.contact_squint = maxf(actor.contact_squint, 0.6 * settle)

func draw(canvas: CanvasItem) -> void:
	var h := held()
	var left := remains()
	if h <= 0.0 or left <= 0.0:
		return
	draw_biscuit(canvas, _biscuit_point(), RADIUS, mini(bites, BITES), h * left)

## Falling crumbs, in the blob's space (they land on the mat, which draws them from then on).
func draw_always(canvas: CanvasItem) -> void:
	var now: float = ctl.effects_time
	for crumb: Dictionary in crumbs:
		var age: float = now - crumb.born
		if age >= 0.0 and age < FALL_TIME:
			var u := age / FALL_TIME
			canvas.draw_rect(Rect2(crumb.start.lerp(crumb.land, u * u) - Vector2.ONE * crumb.size * 0.5, Vector2.ONE * crumb.size), BISCUIT_EDGE)

func look(rest, using: bool) -> void:
	var now: float = ctl.effects_time
	var key: String = rest.get_parent().key
	rest.alpha = 1.0 - held() if using else clampf((now - refilled_at.get(key, -INF)) / REFILL_TIME, 0.0, 1.0)
	var resting: Array = []
	for crumb: Dictionary in crumbs.duplicate():
		var age: float = now - crumb.born
		if age > FALL_TIME + CRUMB_TIME:
			crumbs.erase(crumb)
		elif crumb.piece == key and age >= FALL_TIME:
			var fade := 1.0 - smoothstep(CRUMB_TIME - 1.35, CRUMB_TIME, age - FALL_TIME)
			if not crumb.has("local"):
				crumb.local = rest.get_global_transform().affine_inverse() * crumb.canvas # Stays with the mat.
			resting.append([crumb.local, crumb.size, fade])
	rest.state.crumbs = resting

## A round biscuit with `bitten` bites out of its top.
static func draw_biscuit(canvas: CanvasItem, center: Vector2, radius: float, bitten: int, alpha: float) -> void:
	var tint := Color(1, 1, 1, alpha)
	var notches: Array[Vector2] = []
	for index in range(bitten):
		notches.append(Vector2.from_angle(NOTCH_ANGLES[index]) * radius)
	var outline := PackedVector2Array()
	for index in range(40):
		var direction := Vector2.from_angle(TAU * index / 40.0)
		var reach := radius
		for notch: Vector2 in notches:
			var along := direction.dot(notch)
			var inside := along * along - notch.length_squared() + NOTCH * NOTCH
			if inside > 0.0:
				var near := along - sqrt(inside)
				if (direction * reach).distance_to(notch) < NOTCH:
					reach = minf(reach, maxf(near, 1.5))
		outline.append(center + direction * reach)
	canvas.draw_colored_polygon(outline, BISCUIT * tint)
	canvas.draw_polyline(outline + PackedVector2Array([outline[0]]), BISCUIT_EDGE * tint, 2.0, true)
	for dot: Vector2 in [Vector2(-8, 4), Vector2(7, 8), Vector2(0, -3), Vector2(-3, 12)]:
		var keep := true
		for notch: Vector2 in notches:
			keep = keep and dot.distance_to(notch) > NOTCH + 2.0
		if keep:
			canvas.draw_circle(center + dot, 1.8, BISCUIT_EDGE * tint)

## The plate at the mat's corner, its biscuit (unless held or not yet back) and resting crumbs.
static func draw_rest(rest) -> void:
	rest.draw_colored_polygon(Tea.ellipse(Vector2.ZERO, Vector2(31.0, 8.0)), PLATE_RIM)
	rest.draw_colored_polygon(Tea.ellipse(Vector2(0.0, -1.0), Vector2(27.0, 6.0)), PLATE)
	if rest.alpha > 0.0:
		var tint := Color(1, 1, 1, rest.alpha)
		rest.draw_colored_polygon(Tea.ellipse(Vector2(0.0, -4.0), Vector2(14.0, 5.0)), BISCUIT_EDGE * tint)
		rest.draw_colored_polygon(Tea.ellipse(Vector2(0.0, -5.5), Vector2(13.0, 4.0)), BISCUIT * tint)
	for crumb: Array in rest.state.get("crumbs", []):
		var size: float = crumb[1] * 0.8
		rest.draw_rect(Rect2(crumb[0] - Vector2.ONE * size * 0.5, Vector2.ONE * size), BISCUIT_EDGE * Color(1, 1, 1, crumb[2]))
