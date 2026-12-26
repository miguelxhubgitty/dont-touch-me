extends "res://scripts/blob_animationplayer.gd"
## Room owns input, travel and time. Alpha owns the rendered pose and outline.
const SIZE := 0.42
var stride := SpatialMovement.new()
var defence := Vector2.ONE
var tilt := 0.0
var pastime := 0
var sword_pose := false

# Keep the original reading routine and page-turn timing. Only this room sees
# the back of the book, including the moment it leaves the reader's hands.
class Book:
	extends "res://scripts/activities/read.gd"

	func draw(canvas: CanvasItem) -> void:
		var h := held()
		if h>0.0: outside(canvas,held_point(h,-45.0),book_open(),page_turn(),h)

	static func outside(canvas: CanvasItem, at: Vector2, spread: float, turn: float, alpha: float):
		var tint := Color(1,1,1,alpha)
		var spine := at-Vector2(23*(1.0-spread),0)
		var rise := 7.0*spread
		var top := spine-Vector2(0,30)
		var bottom := spine+Vector2(0,33)
		# A turned leaf peeks out above the binding, facing away from the viewer.
		if turn>=0.0:
			var crest := top+Vector2(-43*cos(PI*turn),-rise-12*sin(PI*turn))
			canvas.draw_colored_polygon(PackedVector2Array([top,crest,at+Vector2(0,12)]),PAGE_SHADE*tint)
		for side in [-1,1]:
			var width: float = 51*spread if side<0 else 51.0
			if width<2: continue
			var outer := Vector2(side*width,-rise)
			var face := PackedVector2Array([top,top+outer,bottom+outer,bottom])
			canvas.draw_line(top-Vector2(0,2),top+outer-Vector2(0,2),PAGE*tint,5,true)
			canvas.draw_colored_polygon(face,(COVER if side>0 else Color("365f65"))*tint)
			face.append(top)
			canvas.draw_polyline(face,COVER_DARK*tint,2.7,true)
		canvas.draw_line(top,bottom,COVER_DARK*tint,9,true)
		canvas.draw_line(top+Vector2(2,0),bottom+Vector2(2,0),Color("638685")*tint,2,true)
		var tab := bottom+Vector2(10,-rise*0.2)
		canvas.draw_colored_polygon(PackedVector2Array([tab-Vector2(0,7),tab+Vector2(8,-7),tab+Vector2(8,10),tab+Vector2(4,7),tab+Vector2(0,10)]),Color("cf6249")*tint)

func _ready():
	super._ready()
	intro_alpha = 0
	stride.activities.setup(self)
	var reader := Book.new()
	reader.ctl = stride.activities
	stride.activities.routines[stride.activities.Kind.READ] = reader
	audio_manager.muted = true
	room_sound.process_mode = Node.PROCESS_MODE_DISABLED
	process_mode = Node.PROCESS_MODE_DISABLED
	z_index = -1

func _exit_tree():
	# The activity prop is parented here. The other spatial decorations are unused.
	for node in [stride.title,stride.shadow,stride.overlay,stride.help]:
		node.free()

func _process(_delta):
	pass

func _input(_event):
	pass

func _unhandled_input(_event):
	pass

func _stage_for(time: float) -> IdleStage:
	return IdleStage.ASLEEP if asleep else IdleStage.SETTLING

func _pointer_to_actor(point: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse()*point

func react(which, side):
	idle_time = 0
	_reset_special_idle()
	touch_flash = 1
	begin_reaction(which,get_global_transform_with_canvas()*(anchor+Vector2(side,0)))

func relax(choice):
	var activities = stride.activities
	activities.interrupt()
	pastime = choice
	asleep = false
	idle_time = 0
	_reset_special_idle()
	next_idle_at = INF
	match choice:
		0,1,2:
			activities.kind = [activities.Kind.READ,activities.Kind.TEA,activities.Kind.KNIT][choice]
			# Already seated with the prop. No companion furniture or save required.
			activities._arrive({"furniture":{"pieces":{}}},{})
		3:
			active_idle = SpecialIdle.HUMMING
			special_idle_started = 0
		4:
			asleep = true
			idle_stage = IdleStage.ASLEEP

func on_state(room):
	if not room.mixed and room.mode in ["glare","windup","attack","clash","counter"]:
		return
	var side = room.impact.x-room.pos.x
	match room.mode:
		"provoked":
			stride.activities.interrupt()
			react(Reaction.WAKE if asleep else [Reaction.SIDE_EYE,Reaction.SHAKE,Reaction.SERIOUSLY,Reaction.IRRITATED,Reaction.WAKE,Reaction.BLINK][pastime],side)
		"glare": react(Reaction.IRRITATED,side)
		"windup": react(Reaction.SIDE_EYE,side)
		"attack": react([Reaction.SHAKE,Reaction.PUFFER_HUFF,Reaction.SQUISH,Reaction.IRRITATED][room.attack],side)
		"clash": react(Reaction.SHAKE if room.perfect else Reaction.BLINK,side)
		"counter": react(Reaction.SIDE_EYE,side)
		"hit": react([Reaction.BLINK,Reaction.SQUISH,Reaction.TURN,Reaction.IRRITATED,Reaction.SERIOUSLY][mini(4,int(room.you/2.0))],side)
		"boast": react(Reaction.PUFFER_HUFF,side)
		"result": react(Reaction.SERIOUSLY if room.you==10 else Reaction.PUFFER_HUFF,side)
		"toy": react(Reaction.TURN,side)

func _update_pose():
	super._update_pose()
	if stride!=null and stride.activities.active():
		stride.activities.apply_pose()

func body_size(room) -> Vector2:
	return Vector2(235,192)*defence*SIZE*room.zoom

func perform(room,dt,travel):
	var activities = stride.activities
	if room.mode!="quiet":
		idle_time = 0
	elif activities.active():
		activities.advance_effects(dt)
		activities.step(null,Vector2.ZERO,dt)
	advance(dt)
	if sword_pose and not room.sword.active:
		# Blend from the held silhouette into the normal walking or reaction scale.
		defence = room.sword.size / (Vector2(235,192)*SIZE*room.zoom)
	sword_pose = room.sword.active
	if sword_pose:
		# Compose the drawn or procedural outline onto the same feet and lean as the grip.
		# Invert the current idle pose so breathing cannot drift during a catch.
		var local := visual.transform * breathing.transform if uses_authored_visual() else displayed_transform()
		var frame := Transform2D(0, Vector2.ONE*room.scale_ui, 0, room.center)
		transform = frame * room.sword.body_transform() * local.affine_inverse()
		eyes.visible = false
		queue_redraw()
		return
	if not is_zero_approx(skew):
		skew = 0.0
	var shape := Vector2.ONE
	var angle := 0.0
	var hop := 0.0
	match room.mode:
		"result":
			if room.blob==10 and not room.memory.slow:
				hop = abs(sin(room.phase*8))*18*maxf(0,1-room.phase/2)
			elif room.you==10:
				shape = Vector2(1.09,0.81)
		"windup": angle = -room.side*0.18*smoothstep(0,0.63,room.phase)
		"clash": shape = Vector2(1.14,0.78)
		"counter": shape = Vector2(1.05,0.94)
		"attack":
			if room.attack==room.SWORD:
				angle = room.side*0.18
			elif room.attack==2:
				shape *= 1+room.progress()*0.54
		"toy": angle = -0.15
	if travel!=0:
		stride.walk_fraction = fposmod(stride.walk_fraction+absf(travel)/SIZE/stride.STRIDE_LENGTH,1)
		stride.walk_hop = stride.HOP_HEIGHT*pow(sin(PI*stride.walk_fraction),2)
		shape *= stride.walk_shape()
		hop = stride.walk_hop*SIZE
	var blend := 1-exp(-18*dt)
	defence = defence.lerp(shape,blend)
	tilt = lerpf(tilt,angle if not room.memory.slow else 0.0,blend)
	rotation = tilt
	scale = defence*SIZE*room.scale_ui*room.zoom
	position = room.center+(room.pos+Vector2(0,44-hop))*room.scale_ui-transform.basis_xform(anchor)

func _draw():
	if not sword_pose:
		super._draw()
	elif not uses_authored_visual():
		draw_set_transform_matrix(displayed_transform())
		draw_colored_polygon(_silhouette(), INK)

func _draw_ground_shadow(canvas: CanvasItem, extra_height := 0.0, ground_offset := Vector2.ZERO) -> void:
	var room = get_parent()
	var rise = (room.HOME.y-room.pos.y)/scale.y*room.scale_ui
	super._draw_ground_shadow(canvas,extra_height+rise,ground_offset+Vector2(0,rise))
