extends Node
## Runs only in the isolated playtest with --verify.
var game
var picture := false

func snapshot(tag: String):
	if not picture: return
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	assert(image.save_png("res://three-"+tag+".png")==OK)

func send(id: int, kind: String, p: Vector2):
	var event
	if id<0:
		if kind=="drag":
			event = InputEventMouseMotion.new()
			event.button_mask = MOUSE_BUTTON_MASK_LEFT
		else:
			event = InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
	else:
		event = InputEventScreenDrag.new() if kind=="drag" else InputEventScreenTouch.new()
		event.index = id
	if kind!="drag":
		event.pressed = kind=="down"
		event.canceled = kind=="cancel"
	event.position = p
	game._input(event)

func tap(p: Vector2, id := -1):
	send(id,"down",p)
	send(id,"up",p)

func begin(id: int):
	assert(game.mode=="reading")
	tap(game.screen/2,id)
	assert(game.mode=="notice")
	game.step(1.35)
	assert(game.mode=="brace")
	game.step(1.30)
	assert(game.mode=="cut")

func run(room):
	game = room
	picture = DisplayServer.get_name()!="headless"
	get_tree().create_timer(18).timeout.connect(func(): get_tree().quit(1))
	if not picture:
		get_window().size = Vector2i(450,756)
		game.layout()
	assert(not get_node_or_null("/root/SaveStore"))
	assert(game.mode=="reading" and game.rig.profile.size()>1)
	var centre: Vector2 = game.screen/2
	tap(centre*0.18)
	assert(game.mode=="reading")
	await snapshot("reader")
	begin(1)
	game.step(game.OPEN)
	await snapshot("sweep")
	var low := INF
	var high := 0.0
	var tip: Vector2 = game.screen_point(game.rig.LENGTH)
	var first := tip
	for i in 108:
		var a: Vector2 = game.steel.edge[0]
		var b: Vector2 = game.steel.edge[1]
		low = minf(low,a.distance_to(b))
		high = maxf(high,a.distance_to(b))
		var end: Vector3 = game.rig.sword.to_global(Vector3(0,0,game.rig.LENGTH))
		assert(is_equal_approx(end.distance_to(game.rig.fist.global_position),game.rig.LENGTH))
		assert(end.y>0.09 and game.rig.fist.visible)
		var p: Vector2 = game.camera.unproject_position(end)
		assert(Rect2(Vector2.ZERO,game.screen).grow(-9*game.unit).has_point(p))
		assert(p.x>=tip.x-0.1)
		tip = p
		if i==54:
			assert(absf(p.x-centre.x)<18*game.unit and p.y>centre.y+99*game.unit)
			await snapshot("front")
		if i<107: game.step(1.0/120)
	assert(low>63*game.unit and low>high*0.63)
	assert(first.x<centre.x-162*game.unit and tip.x>centre.x+162*game.unit)
	print("3D sweep ",game.screen," swipe span ",snappedf(low,0.1)," to ",snappedf(high,0.1))
	game.step(0.018)
	assert(game.mode=="miss")
	await snapshot("miss")
	game.step(1.8)
	# Each type of pointer can hit early, across the front or late.
	for id in [-1,3]:
		game.slow = id>=0
		var pace := 1.6 if game.slow else 1.0
		for t in [0.27,0.63,0.99]:
			begin(id)
			game.step(t*pace)
			var a: Vector2 = game.steel.edge[0]
			var b: Vector2 = game.steel.edge[1]
			var axis := a.direction_to(b)
			var across: Vector2 = axis.orthogonal()*54*game.unit
			var mid := a.lerp(b,0.54)
			tap(mid,id)
			send(id,"down",a)
			send(id,"up",b)
			send(id,"down",mid-across*0.12)
			send(id,"up",mid+across*0.12)
			send(id,"down",mid-across)
			send(id,"drag",mid+across*0.27)
			assert(game.mode=="block" and game.anchor.distance_to(mid)<0.9)
			var held: Transform3D = game.rig.sword.global_transform
			game.step(0.081)
			assert(game.rig.sword.global_transform.is_equal_approx(held))
			if id<0 and t==0.63: await snapshot("block")
			game.step(0.198)
			assert(game.mode=="reply")
			send(id,"drag",centre)
			send(id,"up",centre)
			tap(centre*0.36,id)
			assert(game.mode=="reply")
			if id<0 and t==0.63: await snapshot("opening")
			tap(centre,id)
			assert(game.mode=="hit")
			game.step(0.162)
			if id<0 and t==0.63: await snapshot("counter")
			game.step(1.53)
	game.slow = false
	begin(2)
	game.step(0.63)
	var focus: Vector2 = game.steel.edge[0].lerp(game.steel.edge[1],0.5)
	var span: Vector2 = Vector2(63,0)*game.unit
	for abort in ["cancel","resize","focus"]:
		send(2,"down",focus+span)
		send(4,"drag",focus-span)
		send(4,"up",focus-span)
		assert(game.pointer==2)
		if abort=="resize": game.layout()
		elif abort=="cancel": send(2,"cancel",focus)
		else: game._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
		send(2,"up",focus-span)
		assert(game.mode=="cut" and game.pointer==game.NONE)
	assert(game.paused)
	tap(game.button(2).get_center(),1)
	tap(game.menu_at())
	assert(game.paused)
	tap(game.button(2).get_center(),1)
	assert(not game.paused)
	# Cross against travel while the blade moves between two touch events.
	send(2,"down",focus+span)
	game.step(0.045)
	send(2,"up",focus-span)
	assert(game.mode=="block")
	# A rotation cancels a drag, preserves the camera angle and, during hit
	# stop, places the spark on the reprojected blade.
	if not picture:
		var size := get_window().size
		var held_camera: Transform3D = game.camera.global_transform
		get_window().size = Vector2i(900,504)
		game.layout()
		assert(game.screen==Vector2(900,504) and game.camera.global_transform==held_camera)
		var projected := Geometry2D.get_closest_point_to_segment(game.anchor,game.steel.edge[0],game.steel.edge[1])
		assert(projected.distance_to(game.anchor)<1)
		get_window().size = size
		game.layout()
	game.step(0.36)
	game.step(1.26)
	assert(game.mode=="escape")
	game.step(1.8)
	assert(game.mode=="reading" and not game.rig.fist.visible)
	print("PASS 3D reader, rigid swing, mouse/touch, miss, counter, timeout, replay, pause and cancellation")
	get_tree().quit(0)
