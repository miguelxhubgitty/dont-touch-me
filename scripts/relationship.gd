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
const RETREAT_SPEED := 180.0
const REFUSAL_SECONDS := 2.7
const REFUSAL_POSE_SECONDS := 0.9
const MORE_SECONDS := 9.0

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
var side := -1.0
var aura_visible := false
var safe_area := Rect2()
var dock_top := 0.0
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
	_position_prompt()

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

func _available(allow_finishing_idle := false) -> bool:
	var partner = actor.companion
	return not actor.asleep and not actor.sleep_due(actor.idle_time) and not partner.rest.drowsy() \
		and partner.rest.wake_remaining <= 0.0 and actor.reaction == actor.Reaction.NONE \
		and not actor.jump_returning and (allow_finishing_idle or actor.active_idle == actor.SpecialIdle.NONE) \
		and not actor.discovery.hum_requested and partner._grounded()

func _room_changed() -> void:
	if not _room_visible():
		cancel()
		if actor.spatial != null and actor.spatial.furniture.arranging:
			_restore_view()
	else:
		_refresh()

func holds_idle() -> bool:
	return phase in [Phase.MOVE, Phase.NEAR, Phase.PET, Phase.MORE] \
		or (phase == Phase.WATCH and actor.active_idle == actor.SpecialIdle.NONE) or is_retreating()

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
	if not _available(true) or actor.annoyance > approach_annoyance_limit or actor.clock < next_approach:
		_enter(Phase.SPACE)
		return
	retry_hint = false
	comfortable_at_start = comfortable()
	_enter(Phase.WATCH, invited)
	if invited:
		caption.text = "It leans toward you. Come a little closer?"

func try_welcome() -> bool:
	if welcomed or phase != Phase.ROOM or not comfortable() or actor.companion.room_time < welcome_at \
		or actor.clock < next_approach or not _room_visible() or not _available() or actor.annoyance > 0.0 \
		or actor.discovery.blocks_activity_offer():
		return false
	welcomed = true
	begin(true)
	return true

func move_closer() -> void:
	if not _room_visible() or not _can_move_closer():
		return
	camera_level += 1
	var center: Vector2 = actor.global_transform * actor.body_position
	camera_focus.x = clampf(center.x / maxf(1.0, actor.last_size.x), 0.18, 0.82)
	match phase:
		Phase.ROOM:
			begin()
		Phase.WATCH:
			_enter(Phase.MOVE)

func _can_move_closer() -> bool:
	return camera_level < CLOSEST and (phase == Phase.ROOM \
		or (phase == Phase.WATCH and may_move and _available() and actor.annoyance <= 0.0))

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
	if may_invite and not offered_repeat and _can_pet():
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
	_refresh()

func _start_retreat() -> void:
	var room = actor.spatial
	if room == null or is_retreating() or not _available() or actor.clock < next_approach:
		return
	room.refresh_navigation(actor.last_size)
	var origin: Vector2 = room.ground_point(actor)
	var area: Rect2 = room.bounds(actor.last_size)
	for offset in [Vector2(-side * 72.0, -126.0), Vector2(0.0, -126.0),
		Vector2(side * 90.0, -90.0), Vector2(-side * 90.0, 0.0), Vector2(side * 90.0, 0.0)]:
		var goal: Vector2 = (origin + offset).clamp(area.position, area.end)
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
	var blend := 1.0 if hud.reduce_motion else 1.0 - exp(-8.0 * delta)
	camera_amount = lerpf(previous, float(camera_level), blend)
	if absf(camera_amount - camera_level) < 0.002:
		camera_amount = camera_level
	var size := view.get_visible_rect().size
	var extra := CAMERA_ZOOM * camera_amount
	var target_offset := -camera_focus * CAMERA_ZOOM * camera_level
	camera_offset = camera_offset.lerp(target_offset, blend)
	if camera_offset.distance_to(target_offset) < 0.0001:
		camera_offset = target_offset
	var shift := (size * camera_offset).clamp(-size * extra, Vector2.ZERO)
	view.canvas_transform = Transform2D(0.0, Vector2.ONE * (1.0 + extra), 0.0, shift) * base_canvas
	if previous != camera_amount and actor.companion.panel.visible:
		hud.request_layout()

func tick(delta: float) -> void:
	if not _room_visible():
		cancel()
	else:
		if not prompt.visible:
			_refresh()
		if refusal_time > 0.0:
			refusal_time = move_toward(refusal_time, 0.0, delta)
			if refusal_time == 0.0:
				_refresh()
		_advance_gesture(delta)
		var petting := phase == Phase.PET
		pet_pose = move_toward(pet_pose, 1.0 if petting else 0.0, delta * (9.0 if petting else 1.8))
		pet_rock = pet_rock.lerp(rub_direction * rub_strength if petting else Vector2.ZERO, 1.0 - exp(-18.0 * delta))
		rub_strength = move_toward(rub_strength, 0.0, delta * 2.7)
	_update_view(delta)
	if prompt.visible and dock_top > 0.0:
		_position_prompt()
	var has_cue: bool = actor.annoyance > 0.0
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
		and (not _available(phase == Phase.WATCH) or actor.annoyance > approach_annoyance_limit):
		_enter(Phase.SPACE)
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
	prompt.visible = _room_visible()
	if not prompt.visible:
		return
	closer.disabled = not _can_move_closer()
	farther.disabled = camera_level == 0
	caption.visible = phase != Phase.ROOM or retry_hint or refusal_time > 0.0 or camera_level == CLOSEST
	match phase:
		Phase.ROOM:
			caption.text = "Give it space before trying again." if camera_level == CLOSEST else "Try getting closer when it’s settled."
		Phase.WATCH:
			caption.text = "It’s watching. Let it notice you." if not may_move else "It noticed you. Move closer?"
			if not may_move and actor.active_idle != actor.SpecialIdle.NONE:
				caption.text = "Let it finish. Wait here or give space."
		Phase.MOVE: caption.text = "A little closer…"
		Phase.NEAR:
			caption.text = "It leans in. Hold and gently rub to pet."
		Phase.SPACE:
			if save_failed:
				caption.text = "This moment couldn’t be saved."
			elif actor.asleep:
				caption.text = "It’s asleep. Give it a little room."
			elif actor.annoyance > 0.0:
				caption.text = "It wants some room. Try again when it settles."
			elif actor.companion.rest.drowsy() or actor.companion.rest.wake_remaining > 0.0:
				caption.text = "It’s sleepy. Try when it’s awake and settled."
			elif actor.clock < next_approach:
				caption.text = "It needs a short break. Wait a moment before trying again."
			elif not _available():
				caption.text = "Maybe later. Try again when it’s still."
			elif facts.approached:
				caption.text = "That’s close enough for now. Give it space, then try again later."
			else:
				caption.text = "A little more space, please."
		Phase.PET: caption.text = "It leans into your touch. Release to stop."
		Phase.MORE: caption.text = "It liked that. Another rub?"
		Phase.AFTER:
			caption.text = "It settles beside you." if contact_completed else "You gave it space."
			if save_failed:
				caption.text = "This moment couldn’t be saved."
	if refusal_time > 0.0:
		if actor.asleep:
			caption.text = "It’s asleep. Let it rest."
		else:
			caption.text = "It wants space. Wait for a welcome."
	hud.request_layout()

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
		actor.contact_squint = pet_pose
		actor.eye_open = lerpf(actor.eye_open, 0.88, pet_pose)
		actor.gaze = actor.gaze.lerp(Vector2(rock.x * 22.0, 7.0), pet_pose)
		actor.body_angle += rock.x * 0.21
		var squeeze := (0.07 + rock.length() * 0.07 + rock.y * 0.036) * pet_pose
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
	var irritation: float = actor.annoyance / 100.0
	if irritation > 0.0 and not actor.asleep and actor.reaction == actor.Reaction.NONE:
		var tint := Color("b78763").lerp(Color("a05244"), irritation)
		tint.a = 0.10 + irritation * 0.16
		draw_set_transform(ground, 0.0, Vector2(1.0, 0.18))
		draw_circle(Vector2.ZERO, 120.0, tint)
