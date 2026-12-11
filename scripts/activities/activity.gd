extends RefCounted
## One autonomous routine: when it can run, its phases after the approach, its pose layer and its props.
## RoomActivities (scripts/room_activities.gd) owns scheduling, the furniture approach, interruption
## and the shared state (kind, phase, elapsed, piece_id, stand, side). See plans/room-activities-batch2.md.

const RoomNavigation := preload("res://scripts/customization/room_navigation.gd")
## Lifting a prop from its furniture, or putting it back.
const REACH_TIME := 0.63

## The controller, held weakly: it owns this routine, so a strong link both ways would never be freed.
var _owner: WeakRef
var ctl:
	get:
		return _owner.get_ref()
	set(value):
		_owner = weakref(value)
var actor: Node2D:
	get:
		return ctl.actor

## The Handbook receipt recorded when the routine finishes.
func receipt() -> String:
	return ""

## How many draws it gets among the eligible activities.
func weight() -> int:
	return 2

## The furniture prop it uses, or "" (zoomies use none).
func rest_name() -> String:
	return ""

func allowed_with_reduced_motion() -> bool:
	return true

## A start target, or {} when it cannot run now. Furniture routines use the nearest reachable spot.
func target(movement, ground: Vector2) -> Dictionary:
	return ctl.furniture_target(movement, ground, rest_name())

## Called once the blob stands at its spot (or at once, for routines with no approach).
func begin(_movement, _target: Dictionary) -> void:
	pass

## The first phase after arriving.
func first_phase() -> int:
	return ctl.Phase.REACH

## One frame after the approach. Returns where the blob's ground point should go this frame.
func step(_movement, ground: Vector2, _delta: float) -> Vector2:
	return ground

func apply_pose() -> void:
	pass

## Props in the blob's own space (drawn just above its body).
func draw(_canvas: CanvasItem) -> void:
	pass

## Props that outlast the routine in the blob's space (falling crumbs). Drawn every frame.
func draw_always(_canvas: CanvasItem) -> void:
	pass

## Called when the routine ends, completed or interrupted.
func ended(_done: bool) -> void:
	pass

## Updates one of its resting props for this frame. using: it belongs to the piece in use right now.
func look(rest, using: bool) -> void:
	rest.alpha = 1.0 - held() if using else 1.0

## How far its prop is in the blob's hands: 0 at rest on the furniture, 1 held.
func held() -> float:
	return 0.0

## Lift and put-back curves shared by the furniture routines.
func lift(rise: bool) -> float:
	var t: float = ctl.elapsed
	return smoothstep(0.27, 0.54, t) if rise else 1.0 - smoothstep(0.09, 0.36, t)

## The lean toward the furniture while lifting or returning a prop.
func reach_pose(returning: bool) -> void:
	var reach := sin(PI * clampf(ctl.elapsed / REACH_TIME, 0.0, 1.0))
	ctl.shape(Vector2(0.036, -0.045) * reach)
	actor.body_angle += ctl.side * 0.144 * reach
	actor.gaze = actor.gaze.lerp(Vector2(ctl.side * 18.0, 9.0), reach)
	if returning:
		actor.gaze = actor.gaze.lerp(Vector2(0.0, 10.0), 1.0 - reach)

## Where a held prop sits in front of the body: beside the furniture at first, centred once held.
func held_point(h: float, height: float) -> Vector2:
	return actor.body_position + Vector2(ctl.side * 9.0 * (1.0 - h), height + 18.0 * (1.0 - h))

## One beat (0..1..0) of a repeated motion that starts at `at` and lasts `length`, or 0 outside it.
static func beat(t: float, at: float, length: float) -> float:
	return sin(PI * (t - at) / length) if t >= at and t < at + length else 0.0
