extends "res://scripts/activities/activity.gd"
## Knitting beside a stool: pick up the needles (the yarn ball stays on the floor, joined by a strand),
## knit in a steady rhythm while a swatch grows, watch the ball roll off halfway, put the work down.
## Nothing is kept: the swatch is gone and the ball rolls home.

const KNIT_TIME := 5.4
const STITCH := 0.45
const ROW_TIME := 1.8
const ROLL_AT := 2.7
const ROLL_TIME := 0.9
const WATCH_TIME := 0.45
const ROLL_BACK := 0.45
## How far the ball rolls (art px of the stool), shortened to stay on screen and clear of other furniture.
const ROLL := Vector2(36.0, 54.0)
const BALL := 15.0
const YARN := Color("c86b5a")
const YARN_DARK := Color("9e4c3e")
const YARN_LIGHT := Color("e39a88")
const NEEDLE := Color("b98a52")
const KNOB := Color("7a5a36")

var roll := 0.0
var rest_ref: WeakRef

func receipt() -> String:
	return "knitting"

func rest_name() -> String:
	return "yarn"

func begin(movement, _target: Dictionary) -> void:
	var piece = movement.furniture.pieces.get(ctl.piece_id)
	rest_ref = weakref(piece.rests.yarn) if piece != null else null
	roll = 0.0
	if ctl.reduce_motion() or piece == null:
		return
	var wanted: float = ctl.rng.randf_range(ROLL.x, ROLL.y)
	while wanted > 0.0 and not _roll_clear(movement, piece.rests.yarn, wanted):
		wanted -= 9.0
	roll = maxf(wanted, 0.0)

## The ball's end point stays on screen and outside every footprint but its own stool's.
func _roll_clear(movement, rest, distance: float) -> bool:
	var canvas: Transform2D = actor.get_viewport().get_canvas_transform()
	var screen := Rect2(Vector2.ZERO, actor.get_viewport().get_visible_rect().size).grow(-27.0)
	var size: Vector2 = actor.last_size
	var from: Vector2 = movement.ground_from_view(movement.furniture.to_local(rest.to_global(Vector2.ZERO)), size)
	var end_global: Vector2 = rest.to_global(Vector2(ctl.side * distance, 0.0))
	if not screen.has_point(canvas * end_global):
		return false
	var to: Vector2 = movement.ground_from_view(movement.furniture.to_local(end_global), size)
	for footprint: Rect2 in movement.navigation.footprints:
		if not footprint.has_point(from) and footprint.has_point(to):
			return false
	return true

func step(_movement, ground: Vector2, _delta: float) -> Vector2:
	var P = ctl.Phase
	match ctl.phase:
		P.REACH:
			if ctl.elapsed >= REACH_TIME:
				ctl.enter(P.KNIT)
		P.KNIT:
			if ctl.elapsed >= KNIT_TIME:
				ctl.enter(P.RETURN)
		P.RETURN:
			if ctl.elapsed >= REACH_TIME:
				ctl.finish(true)
	return ground

func ended(_done: bool) -> void:
	roll = 0.0

func held() -> float:
	var P = ctl.Phase
	match ctl.phase:
		P.REACH:
			return lift(true)
		P.KNIT:
			return 1.0
		P.RETURN:
			return lift(false)
	return 0.0

## How far the ball is from home: out with an easing roll, back as the work is put down.
func rolled() -> float:
	if roll <= 0.0:
		return 0.0
	var t: float = ctl.elapsed
	match ctl.phase:
		ctl.Phase.KNIT:
			var u := clampf((t - ROLL_AT) / ROLL_TIME, 0.0, 1.0)
			return roll * (1.0 - (1.0 - u) * (1.0 - u))
		ctl.Phase.RETURN:
			return roll * (1.0 - smoothstep(0.0, ROLL_BACK, t))
	return 0.0

## While the ball rolls and for a beat after, the blob stops knitting and watches it.
func watching() -> bool:
	var t: float = ctl.elapsed
	return roll > 0.0 and ctl.phase == ctl.Phase.KNIT and t >= ROLL_AT and t < ROLL_AT + ROLL_TIME + WATCH_TIME

func _stitch_pulse() -> float:
	if ctl.phase != ctl.Phase.KNIT or watching():
		return 0.0
	return sin(PI * fposmod(ctl.elapsed, STITCH) / STITCH)

func _rows() -> float:
	if ctl.phase == ctl.Phase.KNIT:
		return 1.0 + 3.0 * clampf(ctl.elapsed / (ROW_TIME * 3.0), 0.0, 1.0)
	return 4.0 if ctl.phase == ctl.Phase.RETURN else 1.0

func look(rest, using: bool) -> void:
	rest.alpha = 1.0 - held() if using else 1.0
	rest.shift = Vector2(ctl.side * rolled(), 0.0) if using else Vector2.ZERO
	rest.state.spin = rest.shift.x / BALL

func apply_pose() -> void:
	var P = ctl.Phase
	match ctl.phase:
		P.REACH, P.RETURN:
			reach_pose(ctl.phase == P.RETURN)
		P.KNIT:
			if watching():
				var ball := _ball_point()
				var toward: Vector2 = (ball - actor.body_position).normalized() if ball.is_finite() else Vector2(ctl.side, 0.5)
				actor.gaze = toward * Vector2(18.0, 9.0)
				actor.eye_open = maxf(actor.eye_open, 1.15)
				return
			actor.body_angle += 0.045 * sin(ctl.elapsed * TAU / (STITCH * 2.0))
			ctl.shape(Vector2(0.018, -0.018) * _stitch_pulse())
			actor.gaze = Vector2(0.0, 10.0)
			actor.eye_open = minf(actor.eye_open, 0.85)

## The ball in the blob's space, or INF when its stool is gone.
func _ball_point() -> Vector2:
	var rest = rest_ref.get_ref() if rest_ref != null else null
	if rest == null or not is_instance_valid(rest):
		return Vector2.INF
	return ctl.prop.to_local(rest.to_global(Vector2(0.0, -BALL)))

func draw(canvas: CanvasItem) -> void:
	var h := held()
	if h <= 0.0:
		return
	var tint := Color(1, 1, 1, h)
	var center := held_point(h, -33.0)
	var pulse := _stitch_pulse()
	# The swatch hangs below the crossing and grows a row at a time.
	var rows := _rows()
	var swatch := Rect2(center + Vector2(-19.5, 4.5), Vector2(39.0, 7.0 * rows))
	canvas.draw_rect(swatch, YARN * tint)
	for row in range(1, int(rows) + 1):
		var y := swatch.position.y + 7.0 * row - 3.5
		if y < swatch.end.y:
			canvas.draw_line(Vector2(swatch.position.x + 2.0, y), Vector2(swatch.end.x - 2.0, y), YARN_LIGHT * tint, 1.5)
	# The strand from the work to the ball, sagging a little.
	var ball := _ball_point()
	if ball.is_finite():
		var from := swatch.position + Vector2(4.0, swatch.size.y)
		var points := PackedVector2Array()
		for index in range(13):
			var u := index / 12.0
			points.append(from.lerp(ball, u) + Vector2(0.0, 27.0 * sin(PI * u)))
		canvas.draw_polyline(points, YARN_DARK * tint, 2.5, true)
	# Two needles crossing in front, ticking against each other with each stitch.
	for direction: float in [-1.0, 1.0]:
		var angle := direction * (0.55 + 0.14 * pulse)
		var along := Vector2.from_angle(-PI * 0.5 + angle) * 36.0
		canvas.draw_line(center - along * 0.6, center + along, NEEDLE * tint, 4.0, true)
		canvas.draw_circle(center + along, 4.0, KNOB * tint)

## The ball on the floor (rolled and spun by look()) and, unless held, the needles stuck into it.
static func draw_rest(rest) -> void:
	var middle := Vector2(0.0, -BALL)
	var spin: float = rest.state.get("spin", 0.0)
	rest.draw_circle(middle, BALL, YARN)
	for wrap in range(3):
		var a := spin + wrap * PI / 3.0
		rest.draw_arc(middle, BALL * (0.45 + 0.18 * wrap), a, a + PI * 0.8, 10, YARN_DARK, 2.0, true)
	if rest.alpha > 0.0:
		var tint := Color(1, 1, 1, rest.alpha)
		for tip: Vector2 in [Vector2(30.0, -48.0), Vector2(16.0, -54.0)]:
			rest.draw_line(middle + Vector2(2.0, -2.0), tip, NEEDLE * tint, 3.0, true)
			rest.draw_circle(tip, 3.0, KNOB * tint)
