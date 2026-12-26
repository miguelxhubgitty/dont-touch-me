extends "res://three/check.gd"
## Verify the isolated match with the real pose, camera, input and timing.
const Tactics := preload("res://three/tactics.gd")

func advance(seconds: float):
	game.step(seconds*(1.6 if game.slow and game.mode in ["brace","cut","reply","hop","taunt"] else 1.0))

func body(side: int) -> Vector2:
	return game.camera.unproject_position(game.rig.actor.to_global(Vector3(side*0.495,0.90,0.738)))

func parry(id: int, late := false, hold := false):
	assert(game.mode=="cut")
	advance(0.99 if late else 0.54)
	var a: Vector2 = game.steel.edge[0]
	var b: Vector2 = game.steel.edge[1]
	var mid := a.lerp(b,0.54)
	var normal: Vector2 = a.direction_to(b).orthogonal()*45*game.unit
	send(id,"down",mid-normal)
	send(id,"drag",mid+normal)
	assert(game.mode=="block" and game.perfect==late)
	assert(game.anchor.distance_to(mid)<1 and game.rig.actor.global_position.z>0)
	var held: Transform3D = game.rig.sword.global_transform
	advance(0.081)
	assert(game.rig.sword.global_transform.is_equal_approx(held))
	advance(0.198)
	assert(is_zero_approx(game.rig.actor.global_position.z))
	assert(is_equal_approx(game.rig.actor.global_position.x,game.x))
	if hold: return
	send(id,"drag",body(1))
	send(id,"up",body(1))
	assert(game.mode in ["reply","hop","brace"])

func all_cuts():
	var low := INF
	var margin := INF
	var floor_y := INF
	var worst_aim := 0.0
	var eye: Transform3D = game.camera.global_transform
	var centre: Vector2 = game.screen/2
	for origin in [0.0,-0.54,0.54]:
		game.x = origin
		for i in 8:
			game.tactics = Tactics.new()
			game.plan = {"cuts":[i],"goal":origin,"hop":-1,"guard":0,"easy":false}
			game.cut = 0
			game.brace()
			advance(game.wind)
			if origin==0: await snapshot("wind-%d"%i)
			# Both brass end caps must stay above the floor through the low draw.
			for frame in 9:
				for side in [-1,1]:
					var cap: Vector3 = game.rig.sword.to_global(Vector3(0,side*0.405,0.269))
					assert(cap.y>0.09)
				advance(game.OPEN/9)
			var first: Vector2 = game.screen_point(game.rig.LENGTH)
			var closest := INF
			var best := -1
			var d: Vector2 = game.direction()
			for sample in 55:
				assert(game.camera.global_transform.is_equal_approx(eye))
				var tip: Vector2 = game.visible_tip()
				if absf(tip.x-centre.x)<99*game.unit: assert(tip.y>63*game.unit)
				var end: Vector3 = game.rig.sword.to_global(Vector3(0,0,game.rig.LENGTH))
				assert(is_equal_approx(end.distance_to(game.rig.fist.global_position),game.rig.LENGTH))
				var distance := eye.origin.distance_to(game.rig.sword.to_global(game.rig.TIP))
				if distance<closest:
					closest = distance
					best = sample
				floor_y = minf(floor_y,end.y)
				var clearance := minf(minf(tip.x,game.screen.x-tip.x),minf(tip.y,game.screen.y-tip.y))
				margin = minf(margin,clearance/game.unit)
				var a: Vector2 = game.steel.edge[0]
				var b: Vector2 = game.steel.edge[1]
				assert(a.distance_to(game.screen_point(0.387))<0.01)
				assert(b.distance_to(game.screen_point(game.rig.LENGTH-0.09))<0.01)
				low = minf(low,a.distance_to(b)/game.unit)
				assert(game.rig.base_shadow.global_position.z==game.rig.actor.global_position.z)
				if origin==0 and sample in [0,27,45,54]:
					await snapshot("cut-%d-%d"%[i,sample])
				if sample<54: advance(0.899/54)
			assert(best==54 and closest>0.45 and closest<0.9)
			# At the deadline the steel threatens the viewer. It only crosses
			# to the far side on a miss, during the visible follow-through.
			var at: Vector2 = game.screen_point(game.rig.LENGTH)
			assert((at-first).dot(d.normalized())>63*game.unit)
			var near := Geometry2D.get_closest_point_to_segment(centre,game.steel.edge[0],game.steel.edge[1])
			worst_aim = maxf(worst_aim,near.distance_to(centre)/game.unit)
			advance(0.018)
			assert(game.mode=="miss" and game.tactics.blob==1)
			assert((centre+game.contact*game.unit).distance_to(near)<3*game.unit)
			advance(0.081)
			if origin==0: await snapshot("miss-%d"%i)
			var travel: Vector2 = game.screen_point(game.rig.LENGTH)-first
			if d.x!=0: assert(travel.x*d.x>135*game.unit)
			if d.y!=0: assert(travel.y*d.y>90*game.unit)
			for frame in 36:
				var end: Vector3 = game.rig.sword.to_global(Vector3(0,0,game.rig.LENGTH))
				assert(eye.origin.distance_to(game.rig.sword.to_global(game.rig.TIP))>=closest-0.018)
				floor_y = minf(floor_y,end.y)
				advance(0.018)
			assert(is_zero_approx(game.rig.actor.global_position.z))
			assert(is_equal_approx(game.rig.actor.global_position.x,origin))
	print("3D match ",game.screen," max offset ",worst_aim," min span, screen margin (logical px), tip height ",Vector3(low,margin,floor_y))
	game.x = 0.0
	game.change("reading")
	game.pose()
	assert(worst_aim<18 and low>54 and margin>9 and floor_y>0.09)

func land():
	if game.mode=="hop": advance(game.STEP+0.009)

func shutout(win: bool):
	game.taunt_trial = false
	var old: int = game.opening
	begin(-1)
	assert(old!=game.opening)
	var seen := []
	var axes := []
	for turn in 10:
		assert(game.mode=="cut")
		if turn<8:
			assert(game.direction() not in seen)
			seen.append(game.direction())
			if turn<4:
				var d: Vector2 = game.direction()
				assert(-d not in axes)
				axes.append(d)
		if win:
			parry(-1,true)
			tap(body(1))
		else: advance(1.17)
		advance(0.81)
		land()
		if turn<9: advance(game.wind)
	assert(game.mode=="result" and seen.size()==8)
	assert(game.tactics.you==(10 if win else 0) and game.tactics.blob==(0 if win else 10))
	print("Shutout player win=",win," leads=",seen)
	advance(2.7)

func play(id: int):
	begin(id)
	var saw_hop := false
	var saw_guard := false
	var beat_guard := false
	var saw_triple := false
	var seen := []
	while game.mode=="cut":
		if game.plan.cuts.size()==3: saw_triple = true
		for i in game.plan.cuts.size():
			if i>0: advance(game.wind)
			assert(game.mode=="cut" and game.cut==i)
			if i==0: seen.append(game.plan.cuts[i])
			else: assert(game.plan.cuts[i] in seen)
			parry(id)
			if game.mode=="hop":
				var before: float = game.x
				advance(0.225)
				assert(game.rig.actor.position.y>0.21)
				await snapshot("sidestep")
				advance(0.234)
				assert(absf(game.x-before)>0.45 and game.mode=="brace")
				saw_hop = true
		assert(game.mode=="reply")
		var score: int = game.tactics.you
		if game.guard:
			assert(game.guard==-1 and game.behind_guard(body(-1)) and not game.behind_guard(body(1)))
			await snapshot("guard")
			if not saw_guard:
				tap(body(-1),id)
				assert(game.mode=="guarded" and game.tactics.you==score)
				saw_guard = true
			else:
				tap(body(1),id)
				assert(game.mode=="hit" and game.tactics.you==score+1)
				beat_guard = true
		else:
			tap(body(-1),id)
			tap(body(-1),id)
			assert(game.mode=="hit" and game.tactics.you==score+1)
		advance(0.81)
		if game.mode=="result": break
		land()
		advance(game.wind)
	assert(game.tactics.you==10 and game.tactics.blob==0 and game.mode=="result")
	assert(saw_guard and beat_guard and saw_hop and saw_triple and seen.size()>=8)
	await snapshot("win")
	advance(2.7)
	assert(game.mode=="reading" and not game.rig.fist.visible)

func interruptions():
	begin(3)
	assert(game.tactics.you==0 and game.tactics.blob==0)
	advance(0.45)
	send(3,"down",game.screen/2)
	send(4,"drag",Vector2(0,0))
	send(4,"up",Vector2(0,0))
	assert(game.pointer==3 and game.mode=="cut")
	game.layout()
	assert(game.mode=="brace" and game.pointer==game.NONE)
	advance(0.9)
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(game.paused and game.mode=="brace")
	tap(game.button(2).get_center())
	advance(0.9)
	tap(game.menu_at())
	assert(game.paused and game.mode=="brace")
	tap(game.button(2).get_center())
	advance(0.9)
	assert(game.tactics.turns==1)
	for i in 2:
		parry(3)
		advance(1.26)
		assert(game.mode=="escape")
		advance(0.81)
		land()
		advance(0.9)
	assert(game.plan.cuts.size()==2)
	parry(3,true)
	assert(game.mode=="reply" and game.guard==0 and not game.more)
	await snapshot("perfect")
	tap(body(1))
	advance(0.81)
	assert(game.tactics.you==1)
	var lost_chain := false
	var saw_easy := false
	while not game.tactics.over():
		land()
		assert(game.mode=="brace")
		if game.plan.easy:
			assert(game.plan.cuts.size()==1 and game.wind>1)
			saw_easy = true
		advance(game.wind)
		if game.plan.cuts.size()>1 and not lost_chain:
			parry(-1,false,true)
			if game.mode=="hop": advance(game.STEP)
			advance(game.wind)
			# Holding through the reload and swiping again still belongs
			# to the consumed stroke. A fresh press is required.
			advance(0.54)
			var a: Vector2 = game.steel.edge[0]
			var b: Vector2 = game.steel.edge[1]
			var n: Vector2 = a.direction_to(b).orthogonal()*54*game.unit
			send(-1,"drag",(a+b)/2-n)
			send(-1,"drag",(a+b)/2+n)
			send(-1,"up",(a+b)/2+n)
			assert(game.mode=="cut")
			lost_chain = true
		var before: int = game.tactics.blob
		advance(1.17)
		assert(game.mode=="miss" and game.tactics.blob==before+1)
		advance(0.81)
		if game.mode=="taunt":
			if game.tactics.blob==3:
				tap(body(1))
				assert(game.mode=="hit" and game.tactics.you==2)
				advance(0.81)
			else: advance(1.26)
	assert(lost_chain and saw_easy and game.mode=="result" and game.tactics.blob==10)
	advance(2.7)
	assert(game.mode=="reading")

func run(room):
	game = room
	picture = DisplayServer.get_name()!="headless"
	get_tree().create_timer(36).timeout.connect(func(): get_tree().quit(1))
	assert(not get_node_or_null("/root/SaveStore"))
	var sizes := [get_window().size] if picture else [Vector2i(450,756),Vector2i(900,504)]
	for size in sizes:
		if not picture: get_window().size = size
		game.layout()
		await all_cuts()
		for id in [-1,3]:
			game.slow = id>=0
			await play(id)
		game.slow = false
		await interruptions()
		var trial: bool = game.taunt_trial
		shutout(true)
		shutout(false)
		game.taunt_trial = trial
	print("Checked match directions, pairs, triples, step, guard, perfect break, touch, mouse, pause, both outcomes and replay")
	get_tree().quit(0)
