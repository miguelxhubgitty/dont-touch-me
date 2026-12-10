extends Node2D
## A voluntary room interaction. Save only acknowledged relationship facts.

const SECTION := "relationship"
const DEFAULTS := {"approached": false, "gave_space": false}
const RoomTheme := preload("res://scripts/room_ui_theme.gd")
enum Phase { ROOM, WATCH, MOVE, NEAR, SPACE, PET, AFTER }

@export var watch_seconds := 1.8
@export var move_seconds := 0.9
@export var contact_seconds := 1.8
@export var answer_seconds := 18.0
@export var retry_seconds := 9.0
@export var welcome_at := 27.0
@export var approach_annoyance_limit := 9.0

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
var pet_entry_lean := 0.0
var retry_hint := false
var side := -1.0
var aura_visible := false
var safe_area := Rect2()
var dock_top := 0.0

var prompt := PanelContainer.new()
var caption := Label.new()
var action := Button.new()
var leave := Button.new()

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
	for button in [action, leave]:
		button.custom_minimum_size.y = 54.0
		choices.add_child(button)
	content.add_child(choices)
	prompt.add_child(content)
	hud.add_child(prompt)
	prompt.minimum_size_changed.connect(hud.request_layout)
	prompt.resized.connect(hud.request_layout)
	prompt.gui_input.connect(hud.volume._consume_touch.bind(prompt))
	hud.volume.connect_menu_button(action, _act)
	hud.volume.connect_menu_button(leave, give_space)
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
	return "Choose Approach gently in the room. Give it time to notice you before moving closer."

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
	else:
		_refresh()

func holds_idle() -> bool:
	return phase in [Phase.MOVE, Phase.NEAR, Phase.PET] \
		or (phase == Phase.WATCH and actor.active_idle == actor.SpecialIdle.NONE)

func is_interacting() -> bool:
	return phase != Phase.ROOM

func handle_key(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_cancel") and phase != Phase.ROOM:
		cancel(true)
		return true
	if event is InputEventKey and event.pressed and not event.echo and prompt.visible and phase == Phase.ROOM \
		and (event.keycode == KEY_G or event.physical_keycode == KEY_G):
		begin()
		if leave.is_visible_in_tree():
			leave.grab_focus.call_deferred()
		return true
	return false

func begin(invited := false) -> void:
	if not _room_visible() or phase != Phase.ROOM:
		return
	save_failed = false
	contact_completed = false
	if not _available(true) or actor.annoyance > approach_annoyance_limit or actor.clock < next_approach:
		_enter(Phase.SPACE)
		return
	retry_hint = false
	comfortable_at_start = comfortable()
	var center: Vector2 = actor.get_global_transform_with_canvas() * actor.body_position
	side = -1.0 if center.x > 0.5 * actor.last_size.x else 1.0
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

func _act() -> void:
	match phase:
		Phase.ROOM: begin()
		Phase.WATCH:
			if may_move and _available() and actor.annoyance <= 0.0:
				_enter(Phase.MOVE)
		Phase.NEAR:
			if comfortable_at_start and comfortable() and _available() and actor.annoyance <= 0.0:
				pet_entry_lean = 0.45 * smoothstep(0.0, 0.45, elapsed)
				_enter(Phase.PET)

func give_space() -> void:
	if phase == Phase.SPACE:
		_remember("gave_space")
		next_approach = actor.clock + retry_seconds
		_enter(Phase.AFTER)
	elif phase != Phase.ROOM:
		cancel(true)

func cancel(restore_focus := false) -> void:
	if phase == Phase.ROOM:
		_refresh()
		return
	var focused := action.has_focus() or leave.has_focus()
	phase = Phase.ROOM
	elapsed = 0.0
	_refresh()
	if restore_focus and focused and action.is_visible_in_tree():
		action.grab_focus.call_deferred()

func tick(delta: float) -> void:
	if not _room_visible():
		cancel()
	else:
		if not prompt.visible:
			_refresh()
		_advance_gesture(delta)
		if dock_top > 0.0:
			_position_prompt()
	var has_cue: bool = phase != Phase.ROOM or actor.annoyance > 0.0
	if has_cue or aura_visible:
		queue_redraw()
	aura_visible = has_cue

func _advance_gesture(delta: float) -> void:
	if phase == Phase.ROOM:
		return
	elapsed += delta
	if phase in [Phase.WATCH, Phase.MOVE, Phase.NEAR, Phase.PET] \
		and (not _available(phase == Phase.WATCH) or actor.annoyance > approach_annoyance_limit):
		if phase == Phase.PET:
			cancel()
		else:
			_enter(Phase.SPACE)
		return
	match phase:
		Phase.WATCH:
			if not may_move and elapsed >= watch_seconds and _available():
				if actor.annoyance > 0.0:
					_enter(Phase.SPACE)
				else:
					may_move = true
					elapsed = 0.0
					_refresh()
					if leave.has_focus():
						action.grab_focus.call_deferred()
		Phase.MOVE:
			if elapsed >= move_seconds:
				_remember("approached")
				_enter(Phase.NEAR if comfortable_at_start and comfortable() else Phase.SPACE)
		Phase.PET:
			if actor.annoyance > 0.0:
				cancel()
			elif elapsed >= contact_seconds:
				contact_completed = true
				next_approach = actor.clock + retry_seconds
				_enter(Phase.AFTER)
		Phase.AFTER:
			if elapsed >= contact_seconds:
				cancel()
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
	var focus := action.has_focus() or leave.has_focus()
	phase = next
	if next == Phase.SPACE:
		retry_hint = true
	elapsed = 0.0
	may_move = allow_now
	_refresh()
	if focus:
		(action if action.visible and not action.disabled else leave).grab_focus.call_deferred()

func _refresh() -> void:
	prompt.visible = _room_visible()
	if not prompt.visible:
		return
	action.visible = phase in [Phase.ROOM, Phase.WATCH, Phase.NEAR]
	leave.visible = phase not in [Phase.ROOM, Phase.AFTER]
	leave.text = "Stop" if phase == Phase.PET else "Give space"
	action.disabled = phase == Phase.WATCH and not may_move
	caption.visible = phase != Phase.ROOM
	match phase:
		Phase.ROOM: action.text = "Try approaching again" if retry_hint else "Approach gently"
		Phase.WATCH:
			caption.text = "It’s watching. Let it notice you." if not may_move else "It noticed you. Move closer?"
			if not may_move and actor.active_idle != actor.SpecialIdle.NONE:
				caption.text = "Let it finish. Wait here or give space."
			action.text = "Move closer"
		Phase.MOVE: caption.text = "A little closer…"
		Phase.NEAR:
			caption.text = "It leans in. A gentle pet is welcome."
			action.text = "Pet gently"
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
		Phase.PET: caption.text = "It settles into your touch."
		Phase.AFTER:
			caption.text = "It settles beside you." if contact_completed else "You gave it space."
			if save_failed:
				caption.text = "This moment couldn’t be saved."
	hud.request_layout()

func apply_expression() -> void:
	if not _available() or (phase == Phase.ROOM and actor.annoyance <= 0.0):
		return
	var irritation: float = actor.annoyance / 100.0
	if irritation > 0.0:
		actor.eye_open = minf(actor.eye_open, 1.0 - irritation * 0.54)
		actor.gaze = actor.gaze.lerp(Vector2(side * -12.0, -3.0), 0.24 + irritation * 0.4)
	elif phase == Phase.WATCH or phase == Phase.MOVE:
		actor.gaze = Vector2(side * 10.0, 3.0)
	elif phase in [Phase.NEAR, Phase.PET] or (phase == Phase.AFTER and contact_completed):
		var lean := 0.45 * smoothstep(0.0, 0.45, elapsed)
		if phase == Phase.PET:
			lean = lerpf(pet_entry_lean, 1.0, smoothstep(0.0, contact_seconds * 0.22, elapsed))
			lean -= 0.64 * smoothstep(contact_seconds * 0.7, contact_seconds, elapsed)
		elif phase == Phase.AFTER:
			lean = 0.36 * (1.0 - smoothstep(0.0, 0.9, elapsed))
		actor.gaze = actor.gaze.lerp(Vector2(side * 7.0, 5.0), lean)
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
	if phase in [Phase.WATCH, Phase.MOVE, Phase.NEAR, Phase.PET]:
		draw_set_transform(Vector2.ZERO)
		var distance := 179.0
		if phase == Phase.MOVE:
			distance = lerpf(179.0, 117.0, smoothstep(0.0, move_seconds, elapsed))
		elif phase in [Phase.NEAR, Phase.PET]:
			distance = 117.0
		draw_circle(ground + Vector2(side * distance, 8.0), 6.0, Color("a58266"))
