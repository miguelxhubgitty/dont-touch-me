extends "res://three/check.gd"
## Exercises the standalone return without saving, including a slow edge crossing.
func advance(duration: float):
	game.step(duration*(1.6 if game.slow and game.mode in ["brace","cut","block","glance","reply"] else 1.0))

func throw_once(id: int):
	assert(game.mode in ["reading","ready"])
	tap(game.screen/2,id)
	if game.mode=="notice": advance(1.36)
	assert(game.mode=="brace")
	advance(0.99)
	await snapshot("fort")
	advance(0.72)
	await snapshot("throw")
	advance(0.369)
	assert(game.mode=="cut" and game.shot.props.ball.visible)
	advance(0.45)
	await snapshot("arc")
	for i in 46:
		var at: Vector3 = game.shot.incoming(game,game.shot.REACH*i/45.0)
		var high: Vector2 = game.camera.unproject_position(at+Vector3.UP*0.468)
		assert(high.y>54*game.unit)
	advance(0.369)
	assert(game.phase>game.shot.REACH and game.shot.radius>36*game.unit)
	assert(game.shot.centre.distance_to(game.screen/2)<game.shot.radius)
	assert(not game.shot.props.bat.visible)

func sweep(id: int, side: int, offset: float):
	var mid: Vector2 = game.shot.centre+Vector2.DOWN*game.shot.radius*offset
	var step_x: Vector2 = Vector2.RIGHT*side*game.shot.radius*0.27
	send(id,"down",mid-step_x*7)
	for i in range(-6,8):
		send(id,"drag",mid+step_x*i)
	send(id,"up",mid+step_x*7)

func verify(id: int):
	var score := Vector2i(game.tactics.you,game.tactics.blob)
	var side := 1 if id<0 else -1
	await throw_once(id)
	await snapshot("in-range")
	var bat: Node3D = game.shot.props.bat
	var off: Vector2 = game.shot.centre+Vector2.DOWN*game.shot.radius*1.8
	send(id,"down",off)
	advance(0.045)
	assert(not bat.visible)
	send(id,"drag",off+Vector2.RIGHT*54*game.unit)
	advance(0.018)
	assert(bat.visible)
	advance(0.198)
	assert(not bat.visible)
	send(id,"up",off+Vector2.RIGHT*54*game.unit)
	sweep(id,side,1.35)
	assert(game.mode=="cut")
	sweep(id,side,0.09)
	assert(game.mode=="block" and signf(game.shot.stroke.x)==side)
	assert(bat.visible)
	assert(game.camera.unproject_position(game.shot.props.bat.position).distance_to(game.anchor)<1.0)
	await snapshot("contact")
	advance(0.18)
	assert(signf(game.shot.props.ball.position.x-game.shot.origin.x)==side)
	await snapshot("return")
	advance(0.63)
	await snapshot("smash")
	advance(0.459)
	assert(game.mode=="reply" and not game.shot.props.plank.visible)
	assert(not bat.visible)
	assert(game.shot.soaked)
	await snapshot("opening")
	advance(0.315)
	await snapshot("wet-blink")
	tap(game.screen/2,id)
	tap(game.screen/2,id)
	assert(game.mode=="hit" and game.tactics.you==score.x+1)
	advance(0.9)
	await throw_once(id)
	sweep(id,-side,0.864)
	assert(game.mode=="glance")
	advance(0.18)
	await snapshot("glance")
	advance(0.72)
	advance(0.9)
	assert(game.mode=="ready" and game.tactics.you==score.x+1 and game.tactics.blob==score.y)
	# Pause, resize and loss of focus re-cue the throw. No old contact survives.
	await throw_once(id)
	send(id,"down",game.shot.centre-Vector2.RIGHT*54*game.unit)
	game.layout()
	assert(game.mode=="brace" and game.pointer==game.NONE)
	advance(0.81)
	advance(0.9)
	tap(game.menu_at(),id)
	assert(game.paused and game.mode=="brace")
	tap(game.button(2).get_center(),id)
	assert(not game.paused)
	advance(0.81)
	advance(0.9)
	game._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(game.mode=="brace")
	game.paused = false
	advance(0.81)
	send(id,"down",game.screen/2-Vector2.RIGHT*90*game.unit)
	advance(0.9)
	send(id,"drag",game.shot.centre)
	send(id,"up",game.shot.centre)
	tap(game.shot.centre,id)
	assert(game.mode=="cut")
	advance(0.9)
	assert(game.mode=="miss" and game.tactics.blob==score.y+1)
	advance(0.27)
	await snapshot("splat")
	advance(0.63)
	advance(0.9)
	advance(3.6)
	assert(game.mode=="ready" and game.tactics.blob==score.y+1)
	await snapshot("again")
	# A held return cannot pay for its own counter.
	await throw_once(id)
	send(id,"down",game.shot.centre+Vector2.UP*108*game.unit)
	send(id,"drag",game.shot.centre+Vector2.DOWN*108*game.unit)
	assert(game.mode=="block")
	advance(1.26)
	send(id,"up",game.screen/2)
	assert(game.mode=="reply")
	advance(1.26)
	advance(0.9)
	assert(game.mode=="ready" and game.tactics.you==score.x+1 and game.tactics.blob==score.y+1)
	print("Checked clean return, glance, miss, interruption, background, held swipe and timeout ",id," ",game.screen)

func run(room):
	game = room
	picture = DisplayServer.get_name()!="headless"
	get_tree().create_timer(27).timeout.connect(func(): get_tree().quit(1))
	assert(not get_node_or_null("/root/SaveStore") and game.muted)
	for size in ([get_window().size] if picture else [Vector2i(450,756),Vector2i(900,504),Vector2i(390,844),Vector2i(844,390)]):
		if not picture: get_window().size = size
		game.layout()
		for id in [-1,3]:
			game.slow = id>=0
			await verify(id)
	get_tree().quit(0)
