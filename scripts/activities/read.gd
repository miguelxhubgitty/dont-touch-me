extends "res://scripts/activities/activity.gd"
## Reading at a side table or stool: lift the book, read with two page turns, put it back.

const READ_TIME := 5.4
const PAGE_TURNS := [1.8, 3.6]
const PAGE_TURN_TIME := 0.45
const LINE_TIME := 0.9
const COVER := Color("3f6e73")
const COVER_DARK := Color("2c5257")
const PAGE := Color("fffdf8")
const PAGE_SHADE := Color("e8e1d3")
const LINES := Color("aaa395")

func receipt() -> String:
	return "reading"

func rest_name() -> String:
	return "book"

func step(_movement, ground: Vector2, _delta: float) -> Vector2:
	var P = ctl.Phase
	match ctl.phase:
		P.REACH:
			if ctl.elapsed >= REACH_TIME:
				ctl.enter(P.READ)
		P.READ:
			if ctl.elapsed >= READ_TIME:
				ctl.enter(P.RETURN)
		P.RETURN:
			if ctl.elapsed >= REACH_TIME:
				ctl.finish(true)
	return ground

## 0 at rest on the furniture, 1 held open in front of the blob.
func held() -> float:
	var P = ctl.Phase
	match ctl.phase:
		P.REACH:
			return lift(true)
		P.READ:
			return 1.0
		P.RETURN:
			return lift(false)
	return 0.0

## How open the held book is (it opens after the lift and closes before going back).
func book_open() -> float:
	var P = ctl.Phase
	match ctl.phase:
		P.REACH:
			return smoothstep(0.45, REACH_TIME, ctl.elapsed)
		P.READ:
			return 1.0
		P.RETURN:
			return 1.0 - smoothstep(0.0, 0.18, ctl.elapsed)
	return 0.0

## Progress (0..1) of a page turn, or -1 between turns.
func page_turn() -> float:
	if ctl.phase != ctl.Phase.READ:
		return -1.0
	for at: float in PAGE_TURNS:
		if ctl.elapsed >= at and ctl.elapsed < at + PAGE_TURN_TIME:
			return (ctl.elapsed - at) / PAGE_TURN_TIME
	return -1.0

func apply_pose() -> void:
	var P = ctl.Phase
	match ctl.phase:
		P.REACH, P.RETURN:
			reach_pose(ctl.phase == P.RETURN)
		P.READ:
			var turn := page_turn()
			var line := fposmod(ctl.elapsed, LINE_TIME) / LINE_TIME
			# Carry the eyes back to the margin on the last beat or with the page itself.
			var line_start: float = ctl.elapsed - line * LINE_TIME
			var begin := 0.0
			var turning_next := false
			for at: float in PAGE_TURNS:
				if is_equal_approx(line_start, at):
					begin = PAGE_TURN_TIME / LINE_TIME
				if is_equal_approx(line_start + LINE_TIME, at):
					turning_next = true
			var scan := lerpf(-9.0, 9.0, smoothstep(begin, 0.85, line))
			if not turning_next:
				scan = lerpf(scan, -9.0, smoothstep(0.85, 1.0, line))
			if turn >= 0.0:
				scan = lerpf(9.0, -9.0, smoothstep(0.0, 1.0, turn))
				actor.body_position.y += 3.0 * sin(PI * turn)
			actor.gaze = Vector2(scan, 10.0)
			actor.eye_open = minf(actor.eye_open, 0.78)
			actor.body_angle += 0.027 * sin(ctl.elapsed * 1.2)
			ctl.shape(Vector2(0.018, -0.018))

func draw(canvas: CanvasItem) -> void:
	var h := held()
	if h > 0.0:
		draw_book(canvas, held_point(h, -45.0), book_open(), page_turn(), h)

## A small book in front of the body: closed (open = 0) or spread across two pages (open = 1).
static func draw_book(canvas: CanvasItem, center: Vector2, open: float, turn: float, alpha: float) -> void:
	var tint := Color(1, 1, 1, alpha)
	var half := Vector2(lerpf(24.0, 45.0, open), 31.5)
	var cover := Rect2(center - half - Vector2(3, 3), (half + Vector2(3, 3)) * 2.0)
	canvas.draw_rect(cover, COVER * tint)
	if open < 0.5:
		canvas.draw_rect(Rect2(cover.position, Vector2(7.0, cover.size.y)), COVER_DARK * tint)
		canvas.draw_rect(Rect2(cover.position + Vector2(14, 18), Vector2(cover.size.x - 24, 4.5)), PAGE_SHADE * tint)
		return
	var pages := Rect2(center - half, half * 2.0)
	canvas.draw_rect(pages, PAGE * tint)
	canvas.draw_line(Vector2(center.x, pages.position.y), Vector2(center.x, pages.end.y), PAGE_SHADE * tint, 3.0)
	for row in range(5):
		var y := pages.position.y + 13.5 + row * 9.0
		for page_side: float in [-1.0, 1.0]:
			var start := center.x + page_side * 7.0
			var stop := center.x + page_side * (half.x - 7.0 - (13.5 if row == 4 else 0.0))
			canvas.draw_line(Vector2(start, y), Vector2(stop, y), LINES * tint, 2.0)
	if turn >= 0.0:
		# The right page lifts and folds over the spine to the left.
		var width := half.x * cos(PI * turn)
		var lift_height := 9.0 * sin(PI * turn)
		var flap := PackedVector2Array([Vector2(center.x, pages.position.y), Vector2(center.x + width, pages.position.y - lift_height),
			Vector2(center.x + width, pages.end.y - lift_height), Vector2(center.x, pages.end.y)])
		canvas.draw_colored_polygon(flap, (PAGE if width >= 0.0 else PAGE_SHADE) * tint)
		canvas.draw_polyline(flap + PackedVector2Array([flap[0]]), PAGE_SHADE * tint, 1.5)

## The book lying closed on its furniture, in the piece's art space (seen from the front and above).
static func draw_rest(rest) -> void:
	if rest.alpha <= 0.0:
		return
	var tint := Color(1, 1, 1, rest.alpha)
	rest.draw_rect(Rect2(Vector2(-27, -9), Vector2(54, 13.5)), COVER * tint)
	rest.draw_rect(Rect2(Vector2(-24, -4.5), Vector2(48, 4.5)), PAGE * tint)
	rest.draw_rect(Rect2(Vector2(-27, -9), Vector2(54, 4.5)), COVER_DARK * tint)
