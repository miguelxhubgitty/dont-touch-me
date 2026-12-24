extends "res://scripts/blob_animationplayer.gd"
## Room owns input, travel and time. Alpha owns the rendered pose and outline.
const POKES = [Reaction.BLINK, Reaction.SIDE_EYE, Reaction.SQUISH, Reaction.IRRITATED]
const CAUGHT = [Reaction.PUFFER_HUFF, Reaction.SHAKE, Reaction.FLATTEN, Reaction.TURN, Reaction.SERIOUSLY,
	Reaction.TURN, Reaction.PUFFER_HUFF, Reaction.SHAKE, Reaction.FLATTEN, Reaction.SERIOUSLY]
const SIZE := 0.42
var stride := SpatialMovement.new()
var defence := Vector2.ONE
var tilt := 0.0
var peek_height := 0.0

func _ready():
	super._ready()
	intro_alpha = 0
	audio_manager.muted = true
	room_sound.process_mode = Node.PROCESS_MODE_DISABLED
	process_mode = Node.PROCESS_MODE_DISABLED
	z_index = -1

func _exit_tree():
	# Only walk_shape is used. SpatialMovement.setup normally parents these.
	for node in [stride.title,stride.shadow,stride.overlay,stride.help,stride.activities.prop]:
		node.free()

func _process(_delta):
	pass

func _input(_event):
	pass

func _unhandled_input(_event):
	pass

func _stage_for(time: float) -> IdleStage:
	return IdleStage.SETTLING if time < 3 else IdleStage.AWAKE

func _pointer_to_actor(point: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse()*point

func react(which, side):
	idle_time = 0
	_reset_special_idle()
	touch_flash = 1
	begin_reaction(which,get_global_transform_with_canvas()*(anchor+Vector2(side,0)))

func on_state(room):
	var side = room.impact.x-room.pos.x
	match room.mode:
		"poke": react(POKES[room.memory.pokes-1], side)
		"caught": react(CAUGHT[room.memory.stage], side)
		"windup": react(Reaction.SIDE_EYE, side)
		"sweep": react(Reaction.SHAKE, side)
		"off_balance": react(Reaction.SQUISH, side)
		"result": react(Reaction.SERIOUSLY if room.memory.result=="won" else Reaction.PUFFER_HUFF, side)
		"blocked": react(Reaction.SIDE_EYE, side)
		"toy": react(Reaction.TURN, side)
		"slap": react(Reaction.SHAKE, side)
		"coil": react(Reaction.SQUISH, side)
		"taunt": react(Reaction.PUFFER_HUFF, side)
		"peek": react(Reaction.SIDE_EYE, side)
		"collapse": react(Reaction.WAKE, side)
		"notebook": react(Reaction.SERIOUSLY, side)

func perform(room,dt,travel):
	# Do not let companion sleep or a stretch expose a protected target.
	if room.memory.stage>=2 or room.mode!="idle":
		idle_time = 0
	advance(dt)
	var shape := Vector2.ONE
	var angle := 0.0
	var hop := 0.0
	match room.mode:
		"result":
			if room.memory.result=="lost":
				hop = abs(sin(room.phase*8))*18*maxf(0,1-room.phase/2) if not room.memory.slow else 0
			else:
				shape = Vector2(1.09,0.81)
		"windup": angle = -0.18 if room.impact.x>=room.pos.x else 0.18
		"off_balance": shape = Vector2(1.12,0.78)
		"coil": shape = Vector2(1.12,0.77)
		"hop":
			shape = Vector2(0.9,1.14)
			angle = signf(room.goal.x-room.start.x)*0.15
		"open": shape = Vector2(1.1,0.87).lerp(Vector2.ONE,minf(1,room.phase*6))
		"taunt": angle = sin(room.phase*12)*0.12
		"sulk","notebook": shape = Vector2(1.04,0.88)
		"slap": angle = signf(room.impact.x-room.pos.x)*0.24
	if room.drag==3:
		shape.y += clampf(-room.offset.y/270,0,0.25)
	if travel!=0:
		stride.walk_fraction = fposmod(stride.walk_fraction+absf(travel)/SIZE/stride.STRIDE_LENGTH,1)
		stride.walk_hop = stride.HOP_HEIGHT*pow(sin(PI*stride.walk_fraction),2)
		shape *= stride.walk_shape()
		hop = stride.walk_hop*SIZE
	var blend := 1-exp(-18*dt)
	var watching = room.memory.stage==3 and room.mode=="idle" and room.memory.removed.is_empty() and room.pos.x==225 and room.drag<0
	peek_height = lerpf(peek_height,88+sin(clock*3)*3 if watching else 0,blend)
	defence = defence.lerp(shape,blend)
	tilt = lerpf(tilt,angle if not room.memory.slow else 0.0,blend)
	rotation = tilt
	scale = defence*SIZE*room.scale_ui
	position = room.center+(room.pos+Vector2(0,44-hop-peek_height))*room.scale_ui-transform.basis_xform(anchor)

func _draw_ground_shadow(canvas: CanvasItem, extra_height := 0.0, ground_offset := Vector2.ZERO) -> void:
	var room = get_parent()
	var rise = (room.HOME.y-room.pos.y+peek_height)/scale.y*room.scale_ui
	super._draw_ground_shadow(canvas,extra_height+rise,ground_offset+Vector2(0,rise))
