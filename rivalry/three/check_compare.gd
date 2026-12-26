extends "res://three/check.gd"
## The lab must change only one thing at a time. Exercise the visible buttons
## with the same mouse and touch events as a swipe, plus desktop switching.
func key(code: Key):
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	game._input(e)

func body() -> Vector2:
	return game.camera.unproject_position(game.rig.actor.to_global(Vector3(0,0.9,0.72)))

func start_trial(index: int, id: int):
	tap(game.tab(index).get_center(),id)
	assert(game.mode=="brace" and game.selected==index and game.trace.is_empty())
	game.step(game.wind)
	assert(game.mode=="cut")

func compare_paths():
	var camera: Transform3D = game.camera.global_transform
	var reference: Array[Transform3D] = []
	var release: Transform3D
	for index in 3:
		start_trial(index,3)
		game.step(game.OPEN)
		if index==0: release = game.rig.sword.global_transform
		else: assert(release.is_equal_approx(game.rig.sword.global_transform))
		var nearest := INF
		var best := 0
		var span := INF
		var margin := INF
		for i in 55:
			assert(game.camera.global_transform.is_equal_approx(camera))
			var actual: Transform3D = game.rig.sword.global_transform
			if index==1: reference.append(actual)
			if index==2: assert(actual.is_equal_approx(reference[i]))
			var tip: Vector3 = game.rig.sword.to_global(Vector3(0,0,game.rig.LENGTH))
			assert(is_equal_approx(tip.distance_to(game.rig.fist.global_position),game.rig.LENGTH))
			var at: Vector2 = game.screen_point(game.rig.LENGTH)
			margin = minf(margin,minf(minf(at.x,game.screen.x-at.x),minf(at.y,game.screen.y-at.y))/game.unit)
			var distance := camera.origin.distance_to(tip)
			if distance<nearest:
				nearest = distance
				best = i
			var a: Vector2 = game.steel.edge[0]
			var b: Vector2 = game.steel.edge[1]
			span = minf(span,a.distance_to(b)/game.unit)
			assert(a.distance_to(game.screen_point(0.387))<0.01)
			assert(b.distance_to(game.screen_point(game.rig.LENGTH-0.09))<0.01)
			if i in [0,27,45,54]: await snapshot("abc-%d-%d"%[index,i])
			if i<54: game.step(0.899/54)
		var centre: Vector2 = game.screen/2
		var point := Geometry2D.get_closest_point_to_segment(centre,game.steel.edge[0],game.steel.edge[1])
		var offset := point.distance_to(centre)/float(game.unit)
		print("ABC ",index," ",game.screen," nearest sample ",best," of 54, distance ",nearest," min span ",span," margin ",margin," final offset ",offset)
		assert(span>54 and margin>9 and nearest>0.45)
		if index==0: assert(best<36)
		else: assert(best==54 and offset<18)
		assert(game.mode=="cut")
		game.step(0.002)
		assert(game.mode=="miss")
		game.step(0.081)
		await snapshot("abc-%d-miss"%index)
		for i in 36:
			var tip: Vector3 = game.rig.sword.to_global(Vector3(0,0,game.rig.LENGTH))
			if index!=0: assert(camera.origin.distance_to(tip)>=nearest-0.018)
			game.step(0.018)
		assert(game.mode=="ready")

func gestures():
	for id in [-1,3]:
		for index in 3:
			for t in [0.27,0.63,1.062]:
				start_trial(index,id)
				game.step(t)
				var a: Vector2 = game.steel.edge[0]
				var b: Vector2 = game.steel.edge[1]
				var mid := a.lerp(b,0.54)
				var normal: Vector2 = a.direction_to(b).orthogonal()*45*game.unit
				tap(mid,id)
				assert(game.mode=="cut")
				var blade: Transform3D = game.rig.sword.global_transform
				send(id,"down",mid-normal)
				send(id,"drag",mid+normal)
				assert(game.mode=="block" and game.anchor.distance_to(mid)<1)
				game.step(0.072)
				assert(game.rig.sword.global_transform.is_equal_approx(blade))
				if t==1.062 and id<0: await snapshot("abc-%d-block"%index)
				game.step(0.207)
				send(id,"up",body())
				assert(game.mode=="reply")
				tap(body(),id)
				assert(game.mode=="hit")
				game.step(0.81)
				assert(game.mode=="ready" and game.rig.actor.global_position.z==0)

func switching():
	start_trial(0,-1)
	game.step(0.63)
	send(-1,"down",game.screen/2)
	key(KEY_C)
	send(-1,"up",Vector2.ZERO)
	assert(game.selected==2 and game.mode=="brace" and game.pointer==game.NONE)
	game.step(0.9)
	game.step(0.9)
	tap(game.tab(1).get_center(),3)
	assert(game.selected==1 and game.mode=="brace" and game.rig.actor.global_position.z==0)
	game.step(0.9)
	tap(game.menu_at())
	assert(game.paused)
	tap(game.button(0).get_center())
	tap(game.button(2).get_center())
	assert(game.slow and not game.paused)
	key(KEY_A)
	game.step(1.0)
	assert(game.selected==0 and game.mode=="brace")
	game.step(0.36)
	assert(game.mode=="cut")
	game.layout()
	assert(game.mode=="brace" and game.slow)
	game.slow = false
	key(KEY_B)
	game.step(0.9)
	game.step(1.17)
	game.step(0.81)
	tap(body(),1)
	assert(game.mode=="brace" and game.selected==1)
	key(KEY_SPACE)
	assert(game.phase==0 and game.selected==1)

func run(room):
	game = room
	picture = DisplayServer.get_name()!="headless"
	get_tree().create_timer(27).timeout.connect(func(): get_tree().quit(1))
	assert(game.mode=="ready" and not get_node_or_null("/root/SaveStore"))
	var sizes := [get_window().size] if picture else [Vector2i(450,756),Vector2i(900,504)]
	for size in sizes:
		if not picture: get_window().size = size
		game.layout()
		await snapshot("abc-ready")
		await compare_paths()
		await gestures()
		switching()
	print("ABC comparison finished")
	get_tree().quit(0)
