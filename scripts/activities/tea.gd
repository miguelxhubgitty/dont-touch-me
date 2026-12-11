extends "res://scripts/activities/activity.gd"
## A tea break at a side table: lift the cup, blow twice, sip twice, a contented sigh, cup back.
## The saucer stays on the table, and its steam is thinner for a while afterwards.

const BLOW_TIME := 1.8
const PUFFS := [0.27, 1.08]
const PUFF_TIME := 0.54
const SIP_TIME := 2.7
const ONE_SIP := 1.35
const SIGH_TIME := 0.9
const THIN_TIME := 4.5
const CUP := Color("f3eee5")
const CUP_SHADE := Color("d8cbb8")
const TEA := Color("8d5f3f")
const SAUCER := Color("e6ddcf")
const STEAM := Color(0.47, 0.43, 0.40, 0.34)

## Piece key -> effects_time when that cup's steam is full again.
var thin_until := {}

func receipt() -> String:
	return "tea"

func rest_name() -> String:
	return "cup"

func step(_movement, ground: Vector2, _delta: float) -> Vector2:
	var P = ctl.Phase
	var t: float = ctl.elapsed
	match ctl.phase:
		P.REACH:
			if t >= REACH_TIME:
				ctl.enter(P.BLOW)
		P.BLOW:
			if t >= BLOW_TIME:
				ctl.enter(P.SIP)
		P.SIP:
			if t >= SIP_TIME:
				ctl.enter(P.SIGH)
		P.SIGH:
			if t >= SIGH_TIME:
				ctl.enter(P.RETURN)
		P.RETURN:
			if t >= REACH_TIME:
				ctl.finish(true)
	return ground

func ended(done: bool) -> void:
	if done:
		thin_until[ctl.piece_id] = ctl.effects_time + THIN_TIME

func held() -> float:
	var P = ctl.Phase
	match ctl.phase:
		P.REACH:
			return lift(true)
		P.BLOW, P.SIP, P.SIGH:
			return 1.0
		P.RETURN:
			return lift(false)
	return 0.0

func puff() -> float:
	if ctl.phase != ctl.Phase.BLOW:
		return 0.0
	var amount := 0.0
	for at: float in PUFFS:
		amount = maxf(amount, beat(ctl.elapsed, at, PUFF_TIME))
	return amount

func sip() -> float:
	if ctl.phase != ctl.Phase.SIP:
		return 0.0
	return beat(ctl.elapsed, 0.0, ONE_SIP) + beat(ctl.elapsed, ONE_SIP, ONE_SIP)

func look(rest, using: bool) -> void:
	rest.alpha = 1.0 - held() if using else 1.0
	var steam := 1.0
	var until: float = thin_until.get(rest.get_parent().key, -INF)
	if ctl.effects_time < until:
		steam = lerpf(0.27, 1.0, smoothstep(until - THIN_TIME, until, ctl.effects_time))
	rest.state.steam = steam * rest.alpha
	rest.state.time = ctl.effects_time

func apply_pose() -> void:
	var P = ctl.Phase
	var t: float = ctl.elapsed
	match ctl.phase:
		P.REACH, P.RETURN:
			reach_pose(ctl.phase == P.RETURN)
		P.BLOW:
			var p := puff()
			ctl.shape(Vector2(0.054, -0.054) * p)
			actor.eye_open = minf(actor.eye_open, 1.0 - 0.45 * p)
			actor.gaze = Vector2(0.0, 10.0)
		P.SIP:
			var tip := sip()
			ctl.shape(Vector2(-0.018, 0.036) * tip)
			actor.body_position.y -= 4.5 * tip
			actor.body_angle += 0.09 * ctl.side * tip
			actor.eye_open = minf(actor.eye_open, 1.0 - 0.95 * tip)
			actor.gaze = Vector2(0.0, 6.0)
		P.SIGH:
			var s := sin(PI * clampf(t / SIGH_TIME, 0.0, 1.0))
			ctl.shape(Vector2(0.063, -0.054) * s)
			actor.contact_squint = maxf(actor.contact_squint, 0.6 * s)
			actor.gaze = actor.gaze.lerp(Vector2(0.0, 8.0), s)

func draw(canvas: CanvasItem) -> void:
	var h := held()
	if h <= 0.0:
		return
	var tip := sip()
	var center := held_point(h, -33.0) + Vector2(0.0, -15.0 * tip)
	var angle: float = -ctl.side * 0.45 * tip
	canvas.draw_set_transform(center, angle)
	draw_cup(canvas, 1.5, h)
	canvas.draw_set_transform(Vector2.ZERO)
	# Steam from the held cup: bent aside by each puff, and one small cloud with the sigh.
	var top := center + Vector2(0.0, -42.0)
	var bend := puff() * 36.0
	var strength := h * (1.0 - tip)
	draw_steam(canvas, top, 1.35, strength, ctl.effects_time, bend)
	if ctl.phase == ctl.Phase.SIGH:
		var rise := clampf(ctl.elapsed / SIGH_TIME, 0.0, 1.0)
		canvas.draw_circle(top + Vector2(0.0, -18.0 - 54.0 * rise), 9.0 + 9.0 * rise, STEAM * Color(1, 1, 1, 1.0 - rise))

## A cup standing on its base at the origin; size 1 is the resting cup in the table's art space.
static func draw_cup(canvas: CanvasItem, size: float, alpha: float) -> void:
	var tint := Color(1, 1, 1, alpha)
	var w := 15.0 * size
	var h := 24.0 * size
	var body := PackedVector2Array([Vector2(-w, -h), Vector2(w, -h), Vector2(w * 0.78, -2.0 * size), Vector2(-w * 0.78, -2.0 * size)])
	canvas.draw_arc(Vector2(w * 0.95, -h * 0.55), 7.0 * size, -PI * 0.5, PI * 0.5, 12, CUP_SHADE * tint, 3.5 * size)
	canvas.draw_colored_polygon(body, CUP * tint)
	canvas.draw_polyline(body + PackedVector2Array([body[0]]), CUP_SHADE * tint, 1.5 * size)
	canvas.draw_colored_polygon(ellipse(Vector2(0.0, -h), Vector2(w - 1.5, 3.5 * size)), TEA * tint)

static func draw_steam(canvas: CanvasItem, origin: Vector2, size: float, strength: float, time: float, bend: float) -> void:
	if strength <= 0.01:
		return
	for wisp in range(2):
		var points := PackedVector2Array()
		var x0 := (wisp - 0.5) * 9.0 * size
		for step in range(9):
			var u := step / 8.0
			var sway := sin(u * 5.0 + time * 2.7 + wisp * 2.0) * 4.5 * size * u
			points.append(origin + Vector2(x0 + sway + bend * u * u, -u * 36.0 * size))
		canvas.draw_polyline(points, STEAM * Color(1, 1, 1, strength), 3.0 * size / 1.35, true)

static func ellipse(center: Vector2, radii: Vector2, count := 24) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(count):
		var a := TAU * index / count
		points.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	return points

## Saucer always; the cup fades while it is held; steam thins after a tea break.
static func draw_rest(rest) -> void:
	rest.draw_colored_polygon(ellipse(Vector2(0.0, 1.0), Vector2(25.0, 5.0)), SAUCER)
	if rest.alpha > 0.0:
		draw_cup(rest, 1.0, rest.alpha)
	draw_steam(rest, Vector2(0.0, -27.0), 1.0, rest.state.get("steam", 1.0), rest.state.get("time", 0.0), 0.0)
