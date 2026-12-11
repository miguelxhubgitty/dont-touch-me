extends Node2D
## A voluntary room interaction. Save only acknowledged relationship facts.

const SECTION := "relationship"
const DEFAULTS := {"approached": false, "gave_space": false}
const RoomTheme := preload("res://scripts/room_ui_theme.gd")
enum Phase { ROOM, WATCH, MOVE, NEAR, SPACE, PET, AFTER, MORE }

const NO_POINTER := -2
const MOUSE_POINTER := -1
const CAMERA_ZOOM := 0.18
const CLOSEST := 2
## How far past each side of the room a close view may pan, as a share of the window width.
const OVERSCAN := 0.27
const RETREAT_SPEED := 180.0
const REFUSAL_SECONDS := 2.7
const REFUSAL_POSE_SECONDS := 0.9
const MORE_SECONDS := 9.0
const HINT_SECONDS := 3.6
const PURR_SECONDS := 1.8
const DELIGHT_SECONDS := 3.6
## The readiness glow: a warm floor light while the blob invites a rub. It fades in and breathes slowly.
const READY_COLOR := Color("e2bd6b")
const READY_FADE_SECONDS := 0.45
const READY_BREATH_SECONDS := 2.7
## Ground-anchored room the close camera keeps visible when it can, including a full stretch or a worn hat.
const FRAME := Rect2(Vector2(-126.0, -243.0), Vector2(252.0, 261.0))
## The resting silhouette with its shadow, which the close camera always keeps whole.
const BODY := Rect2(Vector2(-126.0, -198.0), Vector2(252.0, 216.0))
## Height kept clear above the dock for the approach prompt, so caption changes never move the view.
const PROMPT_RESERVE := 153.0

@export var watch_seconds := 1.8
@export var move_seconds := 0.9
@export var contact_seconds := 1.8
@export var answer_seconds := 18.0
@export var retry_seconds := 9.0
@export var welcome_at := 27.0
@export var approach_annoyance_limit := 9.0
@export var hold_seconds := 0.18
@export var stroke_distance := 18.0
@export var tap_slop := 9.0

var actor
var hud
var store: Node
var facts: Dictionary
var phase := Phase.ROOM
var elapsed := 0.0
var next_approach := 0.0
var welcomed := false
var comfortable_at_start := false
var may_move := false
var save_failed := false
var contact_completed := false
var offered_repeat := false
var refusal_time := 0.0
var refusal_side := 1.0
var rub_direction := Vector2.ZERO
var pet_rock := Vector2.ZERO
var rub_strength := 0.0
var pet_pose := 0.0
var retry_hint := false
var hint_time := 0.0
var hint_text := ""
var refusal_travel := 0.0
var side := -1.0
var aura_visible := false
var ready_glow := 0.0
## Longest an accepted approach or contact may hold the rest clock. Past it, ordinary tiredness resumes
## and the blob withdraws as before.
const REST_HOLD_LIMIT := 36.0
var rest_hold := 0.0
var safe_area := Rect2()
var dock_top := 0.0
var controls_size := Vector2.ZERO
var pointer := NO_POINTER
var pointer_started := 0.0
var pointer_position := Vector2.ZERO
var pointer_travel := 0.0
var pointer_can_pet := false
var pointer_cancelled := false
var pointer_rubbed := false
var owns_camera := false
var base_canvas := Transform2D.IDENTITY
var camera_amount := 0.0
var camera_level := 0
var camera_focus := Vector2(0.5, 0.52)
## The view chosen when the player last changed the step. It holds still while the blob moves, and
## is only nudged (or zoomed out) when the blob would otherwise leave it.
var held_level := -1
var held_size := Vector2.ZERO
var held_extra := 0.0
var held_shift := Vector2.ZERO
var held_reserve := 0.0
var camera_offset := Vector2.ZERO
var retreat_path := PackedVector2Array()
var retreat_revision := -1

var prompt := PanelContainer.new()
var caption := Label.new()
var closer := Button.new()
var farther := Button.new()

func setup(blob, room_hud) -> void:
	actor = blob
	hud = room_hud
	store = get_node("/root/SaveStore")
	facts = store.register(SECTION, 1, DEFAULTS, validate)
	show_behind_parent = true
	prompt.name = "GentleApproach"
	prompt.theme = hud.skin
	prompt.add_theme_stylebox_override("panel", RoomTheme.surface(RoomTheme.PAPER, 18, 9))
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(caption)
	var choices := HBoxContainer.new()
	choices.alignment = BoxContainer.ALIGNMENT_CENTER
	choices.add_theme_constant_override("separation", 9)
	closer.text = "Closer"
	farther.text = "Farther"
	for button in [closer, farther]:
		button.custom_minimum_size = Vector2(108.0, 54.0)
		choices.add_child(button)
	content.add_child(choices)
	prompt.add_child(content)
	hud.add_child(prompt)
	prompt.minimum_size_changed.connect(hud.request_layout)
	prompt.resized.connect(hud.request_layout)
	prompt.gui_input.connect(hud.volume._consume_touch.bind(prompt))
	hud.volume.connect_menu_button(closer, move_closer)
	hud.volume.connect_menu_button(farther, give_space)
	hud.volume.panel.visibility_changed.connect(func():
		if hud.volume.panel.visible:
			cancel()
		else:
			_refresh())
	if actor.spatial != null:
		actor.spatial.furniture.arrangement_changed.connect(_room_changed)
	if actor.discovery.m3 != null:
		actor.discovery.m3.hint.visibility_changed.connect(_room_changed)
		actor.discovery.m3.store_card.visibility_changed.connect(_room_changed)
		actor.discovery.m3.add_relationship_help()
	_refresh()

static func validate(data) -> bool:
	return data is Dictionary and data.get("approached") is bool and data.get("gave_space") is bool

func comfortable() -> bool:
	return facts.approached and (facts.gave_space or actor.discovery.receipts.has(actor.discovery.SPACE) \
		or not actor.companion.memory.last.is_empty())

func handbook_note() -> String:
	if comfortable():
		return "It’s comfortable with you. When it’s calm, approach gently and let it choose whether to be petted."
	if facts.approached:
		return "It remembers your gentle approach. Notice its boundaries or share a tune to get to know it."
	return "Choose Closer in the room. Give it time to notice you before moving closer again."

func place(safe: Rect2, bottom: float) -> void:
	safe_area = safe
	dock_top = bottom
	caption.custom_minimum_size.x = minf(370.0, safe.size.x - 54.0)
	prompt.reset_size()
	if not caption.visible:
		controls_size = prompt.size
	_position_prompt()

## The part of the room the player's chosen close view shows between the top controls and the approach
## prompt, in room space. Empty at the full view.
func held_view_rect() -> Rect2:
	if held_level <= 0 or camera_level <= 0 or not owns_camera or not safe_area.has_area() or dock_top <= 0.0:
		return Rect2()
	var shown := Transform2D(0.0, Vector2.ONE * (1.0 + held_extra), 0.0,
		_clamp_shift(held_shift, held_size, held_extra)) * base_canvas
	return shown.affine_inverse() * _frame_bounds()

## Where Closer and Farther sit in the full view, in room space. Empty while they are hidden.
func control_rect() -> Rect2:
	if dock_top <= 0.0 or not prompt.visible or not controls_size.x > 0.0:
		return Rect2()
	var canvas := base_canvas if owns_camera else get_viewport().canvas_transform
	var screen := Rect2(safe_area.get_center().x - controls_size.x * 0.5, dock_top - 12.0 - controls_size.y,
		controls_size.x, controls_size.y)
	return canvas.affine_inverse() * screen

func _position_prompt() -> void:
	var point := Vector2(safe_area.get_center().x - prompt.size.x * 0.5, dock_top - prompt.size.y - 12.0)
	var bounds := Rect2(actor.body_position - Vector2(117.0, 161.0), Vector2(234.0, 172.0))
	var body: Rect2 = actor.get_global_transform_with_canvas() * bounds
	if Rect2(point, prompt.size).intersects(body):
		var side_x := safe_area.position.x + 18.0 if body.get_center().x > safe_area.get_center().x \
			else safe_area.end.x - prompt.size.x - 18.0
		var side_point := Vector2(side_x, point.y)
		if Rect2(side_point, prompt.size).intersects(body):
			point.y = maxf(safe_area.position.y + 81.0, body.position.y - prompt.size.y - 9.0)
		else:
			point = side_point
	prompt.position = point

func _room_visible() -> bool:
	var book = actor.discovery
	return not hud.observing and actor.companion.room_visible() and not book.store_open() \
		and not book.guide_pending() and actor.companion.phase == actor.companion.Phase.ROOM

## Closer and Farther stay on screen beside an activity offer; there they change only the view.
func _controls_visible() -> bool:
	var book = actor.discovery
	var partner = actor.companion
	return not hud.observing and partner.room_visible() and not book.store_open() and not book.guide_pending() \
		and partner.phase in [partner.Phase.ROOM, partner.Phase.OFFER]

func _resting() -> bool:
	var rest = actor.companion.rest
	return actor.asleep or actor.sleep_due(actor.idle_time) or rest.drowsy() or rest.wake_remaining > 0.0

## Why the blob is not ready right now, ignoring trust. Empty when nothing in its state stands in the way.
func _state_reason() -> String:
	var mood := _mood_reason()
	return mood if not mood.is_empty() else _busy_reason()

func _mood_reason() -> String:
	if actor.asleep:
		return "It’s asleep. Let it rest and try after it wakes."
	if _resting():
		return "It’s sleepy. Try again once it’s awake and settled."
	if actor.companion.rest.near_sleep():
		return "It’s getting sleepy. Try again after its nap."
	if actor.annoyance > 0.0:
		return "It wants some room. Try again when it settles."
	if actor.clock < next_approach:
		return "It needs a short break. Try again in %d s." % ceili(next_approach - actor.clock)
	return ""

func _busy_reason() -> String:
	if actor.reaction != actor.Reaction.NONE or actor.jump_returning:
		return "It’s still reacting. Wait a moment."
	if actor.discovery.hum_requested:
		return "It’s humming. Try again after its tune."
	if actor.active_idle != actor.SpecialIdle.NONE:
		return "It’s busy. Try again when it finishes."
	if not actor.companion._grounded():
		return "It’s on the move. Try again when it stops."
	return ""

func _trust_reason() -> String:
	if comfortable():
		return ""
	if not facts.approached:
		return "It doesn’t know you yet. Choose Closer and let it notice you."
	return "It isn’t ready for touch yet. When it asks for space, choose Farther."

func _available(allow_finishing_idle := false) -> bool:
	var partner = actor.companion
	return not actor.asleep and not actor.sleep_due(actor.idle_time) and not partner.rest.drowsy() \
		and partner.rest.wake_remaining <= 0.0 and actor.reaction == actor.Reaction.NONE \
		and not actor.jump_returning and (allow_finishing_idle or actor.active_idle == actor.SpecialIdle.NONE) \
		and not actor.discovery.hum_requested and partner._grounded()

func _room_changed() -> void:
	if not _room_visible():
		cancel()
		if prompt.visible != _controls_visible():
			_refresh()
		if actor.spatial != null and actor.spatial.furniture.arranging:
			_restore_view()
	else:
		_refresh()

## An approach the blob has let the player make, and the contact after it, may finish before ordinary
## rest: the companion pauses its tiredness meanwhile, for at most REST_HOLD_LIMIT seconds. The blob can
## still withdraw, for annoyance, a refusal or a reaction, at any time.
func holds_rest() -> bool:
	return phase in [Phase.MOVE, Phase.NEAR, Phase.PET, Phase.MORE] and rest_hold < REST_HOLD_LIMIT

func holds_idle() -> bool:
	return phase in [Phase.MOVE, Phase.NEAR, Phase.PET, Phase.MORE] \
		or (phase == Phase.WATCH and actor.active_idle == actor.SpecialIdle.NONE) or is_retreating()

## Discovery notices wait while the approach line is speaking, so the two never compete.
func holds_notices() -> bool:
	return refusal_time > 0.0 or phase in [Phase.WATCH, Phase.MOVE, Phase.NEAR, Phase.SPACE, Phase.PET, Phase.MORE]

func is_interacting() -> bool:
	return phase != Phase.ROOM or refusal_time > 0.0

func handle_key(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_cancel") and phase != Phase.ROOM:
		cancel(true)
		return true
	if event is InputEventKey and event.pressed and not event.echo and prompt.visible \
		and (event.keycode == KEY_G or event.physical_keycode == KEY_G):
		move_closer()
		return true
	return false

func begin(invited := false) -> void:
	if not _room_visible() or phase != Phase.ROOM:
		return
	save_failed = false
	contact_completed = false
	offered_repeat = false
	var center: Vector2 = actor.global_transform * actor.body_position
	side = -1.0 if center.x > 0.5 * actor.last_size.x else 1.0
	if _resting() or actor.annoyance > approach_annoyance_limit or actor.clock < next_approach:
		_enter(Phase.SPACE)
		return
	if not _available(true) or actor.companion.rest.near_sleep():
		# Busy or nearly asleep, not unwilling: explain briefly and keep Closer ready for another try.
		_hint(_state_reason())
		return
	retry_hint = false
	comfortable_at_start = comfortable()
	_enter(Phase.WATCH, invited)
	if invited:
		caption.text = "It leans toward you. Come a little closer?"

func try_welcome() -> bool:
	if welcomed or phase != Phase.ROOM or not comfortable() or actor.companion.room_time < welcome_at \
		or actor.clock < next_approach or not _room_visible() or not _available() or actor.annoyance > 0.0 \
		or actor.discovery.blocks_activity_offer() or actor.companion.rest.near_sleep():
		return false
	welcomed = true
	begin(true)
	return true

func move_closer() -> void:
	if not _can_move_closer():
		return
	if camera_level < CLOSEST:
		camera_level += 1
		var center: Vector2 = actor.global_transform * actor.body_position
		camera_focus.x = clampf(center.x / maxf(1.0, actor.last_size.x), 0.18, 0.82)
	if not _room_visible():
		_refresh()
		return
	match phase:
		Phase.ROOM:
			begin()
		Phase.WATCH:
			_enter(Phase.MOVE)

func _can_move_closer() -> bool:
	if not _controls_visible():
		return false
	if not _room_visible():
		return camera_level < CLOSEST
	match phase:
		Phase.ROOM:
			return true # At the closest view, Closer still starts a new approach.
		Phase.WATCH:
			return may_move and _available() and actor.annoyance <= 0.0
	return false

func _can_pet() -> bool:
	return _room_visible() and comfortable_at_start and comfortable() and _available() and actor.annoyance <= 0.0

func begin_pointer(event: InputEvent) -> bool:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return false
	var id := NO_POINTER
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		id = MOUSE_POINTER
	elif event is InputEventScreenTouch and event.pressed and not event.canceled:
		id = event.index
	if id == NO_POINTER or not actor.contains_touch(event.position):
		return false
	if pointer != NO_POINTER:
		return true # One contact at a time.
	pointer = id
	pointer_started = actor.clock
	pointer_position = event.position
	pointer_travel = 0.0
	pointer_can_pet = phase in [Phase.NEAR, Phase.MORE] and _can_pet()
	pointer_cancelled = false
	pointer_rubbed = false
	return true

func track_pointer(event: InputEvent) -> bool:
	if pointer == NO_POINTER or event.device == InputEvent.DEVICE_ID_EMULATION:
		return false
	if event is InputEventMouseMotion and pointer == MOUSE_POINTER:
		_track_motion(event.position)
	elif event is InputEventScreenDrag and event.index == pointer:
		_track_motion(event.position)
	elif event is InputEventMouseButton and pointer == MOUSE_POINTER and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			_release_pointer(event.position)
	elif event is InputEventScreenTouch and event.index == pointer:
		if not event.pressed or event.canceled:
			_release_pointer(event.position, event.canceled)
	else:
		return false
	return true

func _track_motion(point: Vector2) -> void:
	if pointer_cancelled:
		return
	var delta: Vector2 = actor.get_canvas_transform().affine_inverse().basis_xform(point - pointer_position)
	pointer_position = point
	pointer_travel += delta.length()
	var ready: bool = pointer_travel >= stroke_distance * 2.0 \
		or (actor.clock - pointer_started >= hold_seconds and pointer_travel >= stroke_distance)
	if not actor.contains_touch(point):
		pointer_cancelled = true
		if phase == Phase.PET:
			_finish_contact(false)
		elif ready and not pointer_rubbed:
			_reject_rub(delta.x)
		return
	if ready and not pointer_rubbed:
		pointer_rubbed = true
		if pointer_can_pet and phase in [Phase.NEAR, Phase.MORE] and _can_pet():
			refusal_time = 0.0
			pet_pose = 0.72
			_enter(Phase.PET)
		else:
			_reject_rub(delta.x)
	elif pointer_rubbed and phase != Phase.PET:
		# Rubbing on after a refusal turns it away again once the previous turn has finished.
		refusal_travel += delta.length()
		if refusal_time <= REFUSAL_SECONDS - REFUSAL_POSE_SECONDS and refusal_travel >= stroke_distance * 2.0:
			_reject_rub(delta.x)
	if phase == Phase.PET and delta.length_squared() > 0.25:
		rub_direction = delta.normalized()
		rub_strength = maxf(rub_strength, clampf(delta.length() / 9.0, 0.45, 1.0))

func _release_pointer(point: Vector2, cancelled := false) -> void:
	if not cancelled:
		_track_motion(point)
	var tapped: bool = not cancelled and not pointer_cancelled and not pointer_rubbed and actor.clock - pointer_started < hold_seconds \
		and pointer_travel <= tap_slop
	pointer = NO_POINTER
	if phase == Phase.PET:
		if cancelled:
			cancel()
		else:
			_finish_contact()
	elif tapped:
		actor._handle_player_touch(point)

func _finish_contact(may_invite := true) -> void:
	contact_completed = true
	if may_invite and not offered_repeat and _can_pet() and not actor.companion.rest.near_sleep():
		offered_repeat = true
		_enter(Phase.MORE)
	else:
		next_approach = actor.clock + retry_seconds
		_enter(Phase.AFTER)

func _reject_rub(direction: float) -> void:
	if not _room_visible():
		return
	refusal_side = -signf(direction) if absf(direction) > 0.5 else -side
	refusal_time = REFUSAL_SECONDS
	refusal_travel = 0.0
	_refresh()

func _hint(text: String) -> void:
	hint_text = text
	hint_time = HINT_SECONDS
	retry_hint = true
	_refresh()

func _start_retreat() -> void:
	var room = actor.spatial
	if room == null or is_retreating() or not _available() or actor.clock < next_approach:
		return
	room.refresh_navigation(actor.last_size)
	var origin: Vector2 = room.ground_point(actor)
	# Straight back first: it visibly moves away from the player, and the held view need not follow.
	for offset in [Vector2(0.0, -126.0), Vector2(-side * 72.0, -126.0), Vector2(side * 72.0, -90.0),
		Vector2(-side * 90.0, 0.0), Vector2(side * 90.0, 0.0)]:
		var goal: Vector2 = room.keep_visible(origin + offset, actor.last_size)
		if goal.distance_to(origin) < 45.0:
			continue
		var path: PackedVector2Array = room.navigation.route(origin, goal)
		if not path.is_empty() and room.RoomNavigation.length(origin, path) <= 270.0:
			retreat_path = path
			retreat_revision = room.navigation.revision
			return

func is_retreating() -> bool:
	return not retreat_path.is_empty()

func retreat_step(ground: Vector2, delta: float) -> Vector2:
	if not _room_visible() or retreat_revision != actor.spatial.navigation.revision:
		retreat_path.clear()
		return ground
	var goal := retreat_path[0]
	var next := ground.move_toward(goal, RETREAT_SPEED * delta)
	if next.is_equal_approx(goal):
		retreat_path.remove_at(0)
	return next

func give_space() -> void:
	camera_level = maxi(0, camera_level - 1)
	if phase == Phase.SPACE:
		_remember("gave_space")
		next_approach = actor.clock + retry_seconds
		_enter(Phase.AFTER)
	elif phase == Phase.PET:
		pointer = NO_POINTER
		_finish_contact(false)
	elif phase == Phase.MORE:
		next_approach = actor.clock + retry_seconds
		_enter(Phase.AFTER)
	elif phase != Phase.ROOM:
		cancel(true)
	else:
		_refresh()

func cancel(restore_focus := false) -> void:
	pointer = NO_POINTER
	retreat_path.clear()
	pet_pose = 0.0
	pet_rock = Vector2.ZERO
	refusal_time = 0.0
	hint_time = 0.0
	rub_strength = 0.0
	rub_direction = Vector2.ZERO
	if phase == Phase.ROOM:
		_refresh()
		return
	var focused := closer.has_focus() or farther.has_focus()
	phase = Phase.ROOM
	elapsed = 0.0
	_refresh()
	if restore_focus and focused and closer.is_visible_in_tree():
		closer.grab_focus.call_deferred()

func _restore_view() -> void:
	if owns_camera:
		get_viewport().canvas_transform = base_canvas
		owns_camera = false
	camera_amount = 0.0
	camera_offset = Vector2.ZERO
	held_level = -1

func _exit_tree() -> void:
	_restore_view()

func _update_view(delta: float) -> void:
	if actor.spatial != null and actor.spatial.furniture.arranging:
		_restore_view()
		return
	if camera_level == 0 and camera_amount < 0.002:
		_restore_view()
		return
	var view := get_viewport()
	if not owns_camera:
		base_canvas = view.canvas_transform
		owns_camera = true
	var previous := camera_amount
	var previous_offset := camera_offset
	var blend := 1.0 if hud.reduce_motion else 1.0 - exp(-8.0 * delta)
	var size := view.get_visible_rect().size
	var fit := _fitting_extra(CAMERA_ZOOM * camera_level)
	var reserve := _offer_reserve()
	# Reframed only when the player changes the step, the window changes, or an offer opens or closes.
	if camera_level != held_level or size != held_size or reserve != held_reserve:
		held_level = camera_level
		held_size = size
		held_reserve = reserve
		held_extra = fit
		# Framed low, so stepping back into the room has space without a pan.
		var low := INF if safe_area.has_area() and dock_top > 0.0 else -size.y * camera_focus.y * held_extra
		held_shift = _framed_shift(size, held_extra, Vector2(-size.x * camera_focus.x * held_extra, low))
	elif _player_moves_blob():
		held_extra = minf(held_extra, fit)
		held_shift = _framed_shift(size, held_extra, held_shift)
	var target_extra := held_extra
	var target_amount := target_extra / CAMERA_ZOOM
	camera_amount = lerpf(previous, target_amount, blend)
	if absf(camera_amount - target_amount) < 0.002:
		camera_amount = target_amount
	var extra := CAMERA_ZOOM * camera_amount
	var target_offset := held_shift / size
	camera_offset = camera_offset.lerp(target_offset, blend)
	if camera_offset.distance_to(target_offset) < 0.0001:
		camera_offset = target_offset
	var shift := _clamp_shift(size * camera_offset, size, extra)
	view.canvas_transform = Transform2D(0.0, Vector2.ONE * (1.0 + extra), 0.0, shift) * base_canvas
	if (previous != camera_amount or previous_offset != camera_offset) and actor.companion.panel.visible:
		hud.request_layout()

## Whether the player's own action is moving the blob, so a held view may follow it: a poke reaction,
## or an approach or contact phase. The blob's own walking, activities and refusal retreat never move
## the view the player chose (plans/close-view-stationary.md).
func _player_moves_blob() -> bool:
	var room = actor.spatial
	if is_retreating() or (room != null and (room.walking or room.activities.active())):
		return false
	return actor.reaction != actor.Reaction.NONE or phase != Phase.ROOM

func _frame_bounds() -> Rect2:
	var top := 54.0 + _offer_reserve()
	return Rect2(safe_area.position.x + 9.0, safe_area.position.y + top, safe_area.size.x - 18.0,
		dock_top - 12.0 - PROMPT_RESERVE - safe_area.position.y - top)

## Extra room above the blob while an activity offer is open, so its bubble fits over the head.
func _offer_reserve() -> float:
	var partner = actor.companion
	if partner == null or partner.phase != partner.Phase.OFFER or not partner.panel.visible:
		return 0.0
	return partner.OFFER_TOP - 54.0 + partner.panel.size.y + partner.OFFER_GAP + partner.OFFER_TAIL

func _room_rect(local: Rect2) -> Rect2:
	return base_canvas * actor.global_transform * Rect2(actor.anchor + local.position, local.size)

## The requested zoom, reduced only when the blob is so large (near the front of a narrow room) that
## its silhouette could not otherwise fit between the controls.
func _fitting_extra(extra: float) -> float:
	if extra <= 0.0 or not safe_area.has_area() or dock_top <= 0.0:
		return extra
	var area := _frame_bounds()
	var body := _room_rect(BODY)
	var largest := minf(area.size.x / maxf(1.0, body.size.x), area.size.y / maxf(1.0, body.size.y)) - 1.0
	return clampf(largest, 0.0, extra)

## Moves a view shift just enough to keep the blob (with headroom when it fits, otherwise its
## silhouette) between the top controls and the approach prompt. Vertically it stays inside the room;
## sideways it may reach into the drawn overscan.
func _framed_shift(size: Vector2, extra: float, start: Vector2) -> Vector2:
	var shift := start
	if safe_area.has_area() and dock_top > 0.0:
		var scale := 1.0 + extra
		var area := _frame_bounds()
		var wide := _room_rect(FRAME)
		var body := _room_rect(BODY)
		shift.x = _contain(shift.x, wide.position.x * scale, wide.end.x * scale, body.position.x * scale,
			body.end.x * scale, area.position.x, area.end.x)
		shift.y = _contain(shift.y, wide.position.y * scale, wide.end.y * scale, body.position.y * scale,
			body.end.y * scale, area.position.y, area.end.y)
	return _clamp_shift(shift, size, extra)

static func _contain(value: float, wide_low: float, wide_high: float, low: float, high: float,
	start: float, finish: float) -> float:
	var least := start - wide_low
	var most := finish - wide_high
	if least > most:
		least = start - low
		most = finish - high
	return (least + most) * 0.5 if least > most else clampf(value, least, most)

static func _clamp_shift(shift: Vector2, size: Vector2, extra: float) -> Vector2:
	var side := size.x * OVERSCAN * minf(1.0, extra / CAMERA_ZOOM)
	return Vector2(clampf(shift.x, -size.x * extra - side, side), clampf(shift.y, -size.y * extra - side, 0.0))

func tick(delta: float) -> void:
	rest_hold = rest_hold + delta if holds_rest() else (0.0 if phase == Phase.ROOM else rest_hold)
	if not _room_visible():
		if phase != Phase.ROOM or pointer != NO_POINTER or refusal_time > 0.0 or hint_time > 0.0 or is_retreating():
			cancel()
		if prompt.visible != _controls_visible() or (prompt.visible and caption.visible) \
			or (prompt.visible and closer.disabled != not _can_move_closer()):
			_refresh()
	else:
		if not prompt.visible:
			_refresh()
		refusal_time = move_toward(refusal_time, 0.0, delta)
		hint_time = move_toward(hint_time, 0.0, delta)
		_advance_gesture(delta)
		if prompt.visible and (caption.visible != _caption_shown() or (caption.visible and caption.text != _caption_text())):
			_refresh()
		var petting := phase == Phase.PET
		pet_pose = move_toward(pet_pose, 1.0 if petting else 0.0, delta * (9.0 if petting else 1.8))
		pet_rock = pet_rock.lerp(rub_direction * rub_strength if petting else Vector2.ZERO, 1.0 - exp(-18.0 * delta))
		rub_strength = move_toward(rub_strength, 0.0, delta * 2.7)
	_update_view(delta)
	if prompt.visible and dock_top > 0.0:
		_position_prompt()
	var inviting := _room_visible() and phase in [Phase.NEAR, Phase.MORE]
	ready_glow = (1.0 if inviting else 0.0) if hud.reduce_motion \
		else move_toward(ready_glow, 1.0 if inviting else 0.0, delta / READY_FADE_SECONDS)
	var has_cue: bool = actor.annoyance > 0.0 or ready_glow > 0.0
	if has_cue or aura_visible:
		queue_redraw()
	aura_visible = has_cue

func _advance_gesture(delta: float) -> void:
	if phase == Phase.ROOM:
		return
	elapsed += delta
	if phase in [Phase.PET, Phase.MORE] and not _can_pet():
		pointer_cancelled = true
		pointer_rubbed = true
		_enter(Phase.SPACE)
		_reject_rub(rub_direction.x)
		return
	if phase in [Phase.WATCH, Phase.MOVE, Phase.NEAR] \
		and (not _available(phase == Phase.WATCH) or actor.annoyance > approach_annoyance_limit \
			or (phase == Phase.WATCH and actor.companion.rest.near_sleep())):
		if _resting() or actor.annoyance > 0.0:
			_enter(Phase.SPACE)
		else:
			# Distracted or nearly asleep, not unwilling: end the approach, say why, and keep Closer ready.
			var reason := _state_reason()
			cancel()
			_hint(reason if not reason.is_empty() else "It got distracted. Try Closer again.")
		return
	match phase:
		Phase.WATCH:
			if (not may_move or camera_level == CLOSEST) and elapsed >= watch_seconds and _available():
				if actor.annoyance > 0.0:
					_enter(Phase.SPACE)
				elif camera_level == CLOSEST:
					_enter(Phase.MOVE)
				else:
					may_move = true
					elapsed = 0.0
					_refresh()
		Phase.MOVE:
			if elapsed >= move_seconds:
				_remember("approached")
				_enter(Phase.NEAR if comfortable_at_start and comfortable() else Phase.SPACE)
		Phase.PET:
			return
		Phase.MORE:
			if elapsed >= MORE_SECONDS:
				next_approach = actor.clock + retry_seconds
				_enter(Phase.AFTER)
			return
		Phase.AFTER:
			if elapsed >= contact_seconds:
				_enter(Phase.ROOM)
			return
		_:
			pass
	if elapsed >= answer_seconds:
		cancel()

func _remember(fact: String) -> void:
	if facts[fact]:
		return
	var draft := facts.duplicate()
	draft[fact] = true
	if store.commit_sections({SECTION: draft}):
		facts = draft
		if actor.discovery.m3 != null:
			actor.discovery.m3.expanded.refresh()
	else:
		save_failed = true

func _enter(next: Phase, allow_now := false) -> void:
	var focus := closer.has_focus() or farther.has_focus()
	phase = next
	if next == Phase.SPACE:
		retry_hint = true
		_start_retreat()
	elapsed = 0.0
	may_move = allow_now
	_refresh()
	if focus:
		var next_focus := closer if not closer.disabled else farther
		if not next_focus.disabled:
			next_focus.grab_focus.call_deferred()

func _refresh() -> void:
	prompt.visible = _controls_visible()
	if not prompt.visible:
		return
	closer.disabled = not _can_move_closer()
	farther.disabled = camera_level == 0
	caption.visible = _caption_shown()
	caption.text = _caption_text()
	hud.request_layout()

func _caption_shown() -> bool:
	return _room_visible() and (phase != Phase.ROOM or retry_hint or refusal_time > 0.0 or hint_time > 0.0 \
		or camera_level > 0)

func _caption_text() -> String:
	if save_failed and phase in [Phase.SPACE, Phase.AFTER]:
		return "This moment couldn’t be saved."
	var reason := _state_reason()
	if refusal_time > 0.0:
		if actor.asleep:
			return "It’s asleep. Let it rest."
		var retry := reason if not reason.is_empty() else _trust_reason()
		if retry.is_empty():
			retry = "Choose Closer and wait for it to lean in first."
		return "It wants space. " + retry
	match phase:
		Phase.ROOM:
			if hint_time > 0.0:
				return hint_text
			if not reason.is_empty():
				return reason
			var trust := _trust_reason()
			return trust if not trust.is_empty() else "It looks settled. Try Closer."
		Phase.WATCH:
			if not may_move and actor.active_idle != actor.SpecialIdle.NONE:
				return "Let it finish. Wait here or give space."
			return "It’s watching. Let it notice you." if not may_move else "It noticed you. Move closer?"
		Phase.MOVE:
			return "A little closer…"
		Phase.NEAR:
			return "It leans in. Hold and gently rub to pet."
		Phase.SPACE:
			var mood := _mood_reason()
			if not mood.is_empty():
				return mood
			if not comfortable():
				return "It’s asking for space. Choose Farther; it will remember."
			if not reason.is_empty():
				return reason
			return "That’s close enough for now. Give it space, then try again later."
		Phase.PET:
			return "It’s loving this. Keep rubbing, or release to stop." if elapsed >= DELIGHT_SECONDS \
				else "It leans into your touch. Release to stop."
		Phase.MORE:
			return "It liked that. Another rub?"
		Phase.AFTER:
			return "It settles beside you." if contact_completed else "You gave it space."
	return caption.text

func apply_expression() -> void:
	if not _available() or (phase == Phase.ROOM and actor.annoyance <= 0.0 and refusal_time <= 0.0):
		return
	var irritation: float = actor.annoyance / 100.0
	if refusal_time > 0.0:
		var age := REFUSAL_SECONDS - refusal_time
		var recoil := smoothstep(0.0, 0.108, age) * (1.0 - smoothstep(0.45, REFUSAL_POSE_SECONDS, age))
		actor.eye_open = minf(actor.eye_open, 1.0 - 0.59 * recoil)
		actor.gaze = actor.gaze.lerp(Vector2(refusal_side * 27.0, -4.0), recoil)
		if not hud.reduce_motion:
			actor.body_angle += refusal_side * 0.18 * recoil
	elif irritation > 0.0:
		actor.eye_open = minf(actor.eye_open, 1.0 - irritation * 0.54)
		actor.gaze = actor.gaze.lerp(Vector2(side * -12.0, -3.0), 0.24 + irritation * 0.4)
	elif phase == Phase.WATCH or phase == Phase.MOVE:
		actor.gaze = Vector2(side * 10.0, 3.0)
	elif phase == Phase.MORE:
		var perk := smoothstep(0.0, 0.18, elapsed)
		actor.eye_open = lerpf(actor.eye_open, 1.18, perk)
		actor.contact_squint = pet_pose * 0.36
		actor.gaze = actor.gaze.lerp(Vector2(side * 13.5, -11.0), perk)
		if not hud.reduce_motion:
			var stretch := Vector2(-0.045, 0.081) * perk
			actor.idle_scale_offset += stretch
			actor.body_scale += stretch * actor.idle_scale_factor
			actor.body_angle += side * 0.081 * perk
	elif phase == Phase.PET or (phase == Phase.AFTER and contact_completed):
		var rock := pet_rock if not hud.reduce_motion else Vector2.ZERO
		# A contented sway keeps a held pet alive between strokes; Reduced Motion keeps only the face.
		var purr := 0.0
		if phase == Phase.PET and not hud.reduce_motion:
			purr = sin(elapsed * TAU / PURR_SECONDS) * smoothstep(0.45, 1.8, elapsed)
		actor.contact_squint = pet_pose
		actor.eye_open = lerpf(actor.eye_open, 0.88, pet_pose)
		actor.gaze = actor.gaze.lerp(Vector2(rock.x * 22.0, 7.0), pet_pose)
		actor.body_angle += rock.x * 0.21 + purr * 0.036
		var squeeze := (0.07 + rock.length() * 0.07 + rock.y * 0.036 + absf(purr) * 0.027) * pet_pose
		var shape := Vector2(squeeze, -squeeze * 1.18)
		actor.idle_scale_offset += shape
		actor.body_scale += shape * actor.idle_scale_factor
	elif phase == Phase.NEAR:
		var lean := 0.45 * smoothstep(0.0, 0.45, elapsed)
		actor.gaze = actor.gaze.lerp(Vector2(side * 7.0, 5.0), lean)
		if not hud.reduce_motion:
			actor.body_angle += side * 0.105 * lean
		var settle := Vector2(0.045, -0.055) * lean
		actor.idle_scale_offset += settle
		actor.body_scale += settle * actor.idle_scale_factor
		actor.eye_open = minf(actor.eye_open, 1.0 - 0.73 * lean)

func _draw() -> void:
	if actor == null:
		return
	var ground: Vector2 = actor.body_position + Vector2(0, 5)
	if ready_glow > 0.0:
		var breath := 0.0 if hud.reduce_motion else sin(actor.clock * TAU / READY_BREATH_SECONDS)
		var glow := READY_COLOR
		draw_set_transform(ground, 0.0, Vector2(1.0, 0.2))
		for ring: float in [1.27, 1.09, 0.91]:
			glow.a = (0.09 + 0.036 * breath) * ready_glow * (0.6 if ring > 1.2 else 1.0)
			draw_circle(Vector2.ZERO, 126.0 * ring, glow, true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
	var irritation: float = actor.annoyance / 100.0
	if irritation > 0.0 and not actor.asleep and actor.reaction == actor.Reaction.NONE:
		var tint := Color("b78763").lerp(Color("a05244"), irritation)
		tint.a = 0.10 + irritation * 0.16
		draw_set_transform(ground, 0.0, Vector2(1.0, 0.18))
		draw_circle(Vector2.ZERO, 120.0, tint)
