extends "check.gd"
## Verify the isolated match with the real pose, camera, input and timing.
const Tactics := preload("tactics.gd")
const Memory := preload("memory.gd")

func advance(seconds: float):
	game.step(seconds*(1.6 if game.slow and game.mode in ["brace","cut","reply","hop","taunt","toy"] else 1.0))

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
	if game.mixed: assert(game.parry_axis.dot(normal.normalized())>0.99)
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
			var d: Vector2 = game.direction()
			var heading := d.normalized()
			# The blade's narrow local X axis is normal to its cutting plane.
			# A broadside sword can pass the tip and swipe tests on its own.
			var normal := eye.basis*Vector3(heading.y,heading.x,0)
			var loaded_face: Vector3 = game.rig.sword.global_basis.x
			assert(absf(absf(loaded_face.dot(normal))-cos(deg_to_rad(9.0)))<0.001)
			if origin==0: await snapshot("wind-%d"%i)
			# Both brass end caps must stay above the floor through the low draw.
			for frame in 9:
				var launch: Vector2 = game.visible_tip()
				margin = minf(margin,minf(launch.x,game.screen.x-launch.x)/game.unit)
				for side in [-1,1]:
					var cap: Vector3 = game.rig.sword.to_global(Vector3(0,side*0.405,0.269))
					assert(cap.y>0.09)
				advance(game.OPEN/9)
			var first: Vector2 = game.screen_point(game.rig.LENGTH)
			var closest := INF
			var best := -1
			var last_tip := first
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
				var guard: Vector2 = game.screen_point(game.Motion.GUARD)
				assert(absf(game.rig.sword.global_basis.x.dot(normal))>0.9999)
				assert(guard.direction_to(tip).dot(-heading)>0.999)
				assert(a.direction_to(b).dot(-heading)>0.999)
				assert(absf((tip-centre).cross(heading))<game.unit)
				for side in [-1,1]:
					var cap: Vector3 = game.rig.sword.to_global(Vector3(0,side*0.405,0.269))
					assert(cap.y>0.09)
					if d==Vector2.UP:
						var top: Vector2 = game.camera.unproject_position(cap+Vector3.UP*0.09)
						assert(top.y>60*game.unit)
				if d.y!=0:
					assert((tip-last_tip).dot(heading)>=-0.01)
					last_tip = tip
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
			if d.y!=0: assert((at-first).dot(heading)>90*game.unit)
			assert((at-first).dot(d.normalized())>63*game.unit)
			var near := Geometry2D.get_closest_point_to_segment(centre,game.steel.edge[0],game.steel.edge[1])
			worst_aim = maxf(worst_aim,near.distance_to(centre)/game.unit)
			advance(0.018)
			assert(game.mode=="miss" and game.tactics.blob==1)
			assert((centre+game.contact*game.unit).distance_to(near)<3*game.unit)
			advance(0.081)
			if origin==0: await snapshot("miss-%d"%i)
			var travel: Vector2 = game.screen_point(game.rig.LENGTH)-first
			assert(game.visible_tip().distance_to(first+travel)<0.01)
			assert(absf(travel.cross(heading))<game.unit)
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

func fading_cuts():
	# Near the end of a miss, even a wide display can have less than two
	# pixels of slash left. Exercise the renderer's polygon requirement.
	for direction in game.Steel.CUTS:
		var axis: Vector2 = direction.normalized()
		var across := Vector2(-axis.y,axis.x)
		if axis.x<0: across = -across
		for frame in [0,108,211,212,213]:
			var u: float = frame/216.0
			var length := 1280.0/maxf(absf(axis.x)*0.45,absf(axis.y))
			var extent := 416.0 if axis.x==0 else length*0.6
			var front := lerpf(0,extent,smoothstep(0,0.36,u))
			var back := lerpf(-extent,front,smoothstep(0.12,1,u))
			for size in [19.8,16.2,9.0]:
				var width: float = size*1280/360*(1.0-smoothstep(0.18,1,u))
				if width<=0.09 or front-back<=1: continue
				var path: PackedVector2Array = game.miss_outline(axis,across,length,back,front,width)
				assert(Geometry2D.triangulate_polygon(path).size()==3*(path.size()-2))
				assert(path[path.size()>>1].length()<0.001)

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

func predictions():
	var habits := Tactics.new()
	for side in [-1,1,-1,-1]: habits.observe(side)
	assert(habits.hunch()==-1)
	var first: Dictionary = habits.decide(0)
	assert(first.guard==-1)
	habits.reveal_guard(-1)
	for t in [0.54,0.72,0.27,0.36]: habits.intercept(t,-1,false)
	assert(habits.hunch()==Tactics.HESITATE)
	habits.known = 255
	for i in 2: assert(habits.decide(0).answer==0)
	var wait: Dictionary = habits.decide(0)
	assert(wait.answer==Tactics.HESITATE and wait.cuts.size()==1 and habits.hunch()==0)
	var novice := Tactics.new(-1,0,Tactics.HESITATE)
	assert(novice.decide(0).answer==0)
	habits = Tactics.new()
	habits.intercept(0.99,1,true)
	assert(habits.hunch()==0)
	habits.intercept(0.9,2,true)
	assert(habits.hunch()==Tactics.SINGLE)
	habits.blocks = 4
	habits.next_step = 1
	var solo: Dictionary = habits.decide(0.54)
	assert(solo.answer==Tactics.SINGLE and solo.cuts==[0] and solo.hop==-1 and habits.hunch()==0)
	habits = Tactics.new(-1,255,1)
	habits.blob = 9
	habits.resolve("miss")
	assert(habits.hunch()==0)

func saved_record(base: String) -> Memory:
	var restored := Memory.new()
	restored.restore(base)
	assert(restored.warning.is_empty())
	return restored

func rematch():
	# A real early rhythm and four deliberate replies, then interrupt this match.
	var base := "res://test-round-rematch-%s-" % Time.get_ticks_usec()
	var old := base+"old-"
	var source := FileAccess.open(old+"1.json",FileAccess.WRITE)
	var legacy := JSON.stringify({"generation":1,"memory":{"duel":true,"touches":6,"victories":1}})
	source.store_string(legacy)
	source.close()
	game.record = Memory.new()
	game.record.restore(base,old)
	assert(game.record.data.touches==6 and game.record.tea())
	var stale := saved_record(base)
	begin(3)
	for turn in 4:
		while game.mode!="reply":
			land()
			if game.mode=="brace": advance(game.wind)
			parry(3)
		tap(body(-1),3)
		if turn<3: advance(0.81)
	assert(game.tactics.you==4 and game.record.points()==1)
	assert(game.record.data.bet==-1 and game.record.data.known>0)
	stale.save()
	assert(not stale.warning.is_empty())
	game.record = saved_record(base)
	assert(game.record.points()==1 and game.record.data.touches==10)
	assert(game.record.data.bet==-1 and game.record.data.victories==1)
	assert(FileAccess.get_file_as_string(old+"1.json")==legacy)
	game.x = 0.0
	game.change("reading")
	game.pose()
	assert(game.pastime.mug.visible and game.pastime.hands.visible)
	await snapshot("rematch-tea")
	begin(-1)
	assert(game.tactics.you==0 and game.tactics.blob==0)
	parry(-1)
	assert(game.guard==-1 and game.record.data.bet==0)
	await snapshot("rematch-guard")
	tap(body(1))
	assert(game.tactics.you==1 and game.record.data.touches==11)
	advance(0.81)
	land()
	advance(game.wind)
	parry(3)
	assert(game.offer_toy() and game.can_unlock())
	await snapshot("toy-unlock")
	tap(game.toy_button().get_center(),3)
	assert(game.mode=="toy" and game.tactics.you==1 and game.record.points()==0)
	var saved := saved_record(base)
	assert(saved.data.touches==11 and saved.data.skills==[Memory.TOY] and not saved.unlock())
	advance(0.45)
	await snapshot("toy")
	tap(game.menu_at())
	var left: float = game.toy_cooldown
	advance(0.54)
	assert(game.paused and game.toy_cooldown==left)
	await snapshot("rematch-pause")
	tap(game.button(2).get_center())
	tap(body(-1),3)
	tap(body(-1),3)
	assert(game.mode=="hit" and game.record.data.tricked and game.record.data.touches==12)
	advance(0.81)
	land()
	advance(game.wind)
	parry(3,true)
	assert(game.guard==0 and not game.offer_toy())
	# A torn latest write leaves the last complete outcome available.
	var latest := base+str(game.record.generation%2)+".json"
	var damaged := FileAccess.open(latest,FileAccess.WRITE)
	damaged.store_string("{")
	damaged.close()
	var backup := saved_record(base)
	assert(backup.generation==game.record.generation-1 and backup.data.touches==12)
	assert(backup.data.skills==[Memory.TOY])
	for name in [old+"1.json",base+"0.json",base+"1.json"]:
		assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(name))==OK)

func timing():
	# Transfer an early-block suspicion into slower play. Swiping during
	# the checked wind-up cannot pre-pay the coming strike.
	game.record = Memory.new()
	game.record.data.known = 255
	game.record.data.bet = Tactics.HESITATE
	game.record.data.skills = [Memory.TOY,Memory.LONGER,Memory.REBOUND]
	game.record.data.tricked = true
	game.slow = true
	game.x = 0.0
	game.change("reading")
	game.pose()
	await snapshot("rematch-book")
	tap(body(1))
	advance(1.35)
	assert(game.mode=="brace" and game.plan.answer==Tactics.HESITATE)
	assert(game.plan.cuts.size()==1 and is_equal_approx(game.wind,1.26))
	advance(1.035)
	assert(game.mode=="brace" and game.record.data.bet==0)
	await snapshot("check")
	send(3,"down",body(-1))
	send(3,"drag",body(1))
	send(3,"up",body(1))
	advance(0.234)
	assert(game.mode=="cut" and is_zero_approx(game.phase), "Mode %s phase %f paused %s plan %s"%[game.mode,game.phase,game.paused,game.plan])
	advance(1.071)
	assert(game.mode=="cut")
	advance(0.018)
	assert(game.mode=="miss" and game.tactics.blob==1)
	advance(0.81)
	land()
	advance(game.wind)
	parry(3)
	tap(game.toy_button().get_center(),3)
	assert(game.mode=="toy" and is_equal_approx(game.lure,1.98))
	advance(1.99)
	assert(game.mode=="toy" and game.bouncing and not game.rebound)
	advance(0.91)
	assert(game.mode=="escape" and game.tactics.you==0 and game.record.data.touches==0)
	game.slow = false
	game.x = 0
	game.change("reading")
	game.pose()
	game.record = Memory.new()

func page_tap(key: String):
	if picture: await RenderingServer.frame_post_draw
	else: await get_tree().process_frame
	assert(game.scraps.buttons.has(key),key)
	tap(game.scraps.buttons[key].get_center(),3)

func combined(win: bool):
	game.record = Memory.new()
	game.mixed = true
	game.taunt_trial = false
	game.slow = false
	game.paused = false
	game.change("reading")
	game.pose()
	var id := 3 if win else -1
	assert(game.entry_cue()==0)
	if not win:
		advance(4.5)
		assert(game.entry_cue()==1.0)
		await snapshot("entry-poke")
		advance(4.5)
		assert(game.entry_cue()==0)
		tap(Vector2(36,72)*game.unit,id)
		assert(game.mode=="reading" and game.entry_cue()==1.0)
	tap(game.screen/2,id)
	assert(game.entry_cue()==0)
	advance(1.36)
	var leads := []
	for turn in 10:
		land()
		assert(game.mode=="brace")
		assert(game.boxing==(turn==0))
		if not game.boxing and not game.ranged: leads.append(game.direction())
		advance(game.wind)
		assert(game.mode=="cut")
		if game.ranged:
			assert(turn>=3 and turn<=8 and game.shot.root.visible)
			assert(not game.rig.fist.visible and not game.gloves.gloves[0].visible)
			var before: int = game.record.data.touches
			if win:
				advance(1.08)
				assert(not game.shot.props.bat.visible)
				await snapshot("duel-water")
				var at: Vector2 = game.shot.centre
				send(id,"down",at-Vector2.RIGHT*99*game.unit)
				send(id,"drag",at+Vector2.RIGHT*99*game.unit)
				assert(game.mode=="block")
				advance(0.81)
				await snapshot("duel-splash")
				advance(0.459)
				send(id,"up",body(1))
				assert(game.mode=="reply" and game.record.data.touches==before)
				assert(not (game.record.data.feats & 256))
				tap(body(1),id)
				assert(game.mode=="hit" and game.record.data.touches==before+1)
				game.pose()
				assert(game.shot.props.bat.visible)
				assert(game.camera.unproject_position(game.shot.props.bat.position).distance_to(body(1))<1)
				assert(game.record.data.feats & 256 and game.record.data.souvenir==8)
				await snapshot("soaking-earned")
			else:
				advance(2.25)
				assert(game.mode=="miss" and game.record.data.touches==before)
		elif not win: advance(1.17)
		else:
			if game.boxing:
				while game.mode=="cut":
					advance(0.63)
					var center: Vector2 = game.gloves.center
					assert(game.gloves.radius>24*game.unit and not game.rig.fist.visible)
					var offset: Vector2 = Vector2.RIGHT*81*game.unit
					await snapshot("punch-"+str(game.gloves.punch))
					if turn==0:
						# Horizontal, but wholly outside the visible top edge.
						var ring: float = game.gloves.target_radius(game.unit)
						var above: Vector2 = center+Vector2.UP*(ring+4*game.unit)
						send(id,"down",above-offset)
						send(id,"drag",above+offset)
						send(id,"up",above+offset)
						assert(game.mode=="cut")
						# The next stroke clips the inside of the white rim.
						# Its first short event must not count as a full swipe.
						var rim: Vector2 = center+Vector2.UP*(ring-1.8*game.unit)
						send(id,"down",rim)
						send(id,"drag",rim+Vector2.RIGHT*24*game.unit)
						assert(game.mode=="cut")
						send(id,"drag",rim+offset)
						send(id,"up",rim+offset)
						assert(game.mode=="block")
					if game.gloves.punch!=game.gloves.RISE:
						# The same sideways sweep must not beat a hook or a jab.
						send(id,"down",center-offset)
						send(id,"drag",center+offset)
						send(id,"up",center+offset)
						assert(game.mode=="cut")
						offset = Vector2.DOWN*72*game.unit
					if game.gloves.punch==game.gloves.JAB:
						send(id,"down",center)
						send(id,"cancel",center)
						assert(game.mode=="cut")
						tap(center,id)
					elif turn!=0:
						send(id,"down",center-offset)
						send(id,"drag",center+offset)
						send(id,"up",center+offset)
					assert(game.mode=="block")
					advance(0.207)
					if game.gloves.punch==game.gloves.RISE: await snapshot("bop")
					advance(0.252)
					if game.mode=="brace": advance(game.wind)
			else:
				if turn==2: assert(game.plan.has("finish"))
				parry(id,true)
				if turn==2: assert(not game.boxing and game.record.data.feats & 8)
			assert(game.mode=="reply")
			if turn==2:
				advance(0.207)
				await snapshot("double-take")
			tap(body(1),id)
			assert(game.mode=="hit")
			if turn<2: await snapshot("glove-tap" if game.boxing else "pommel-tap")
		if picture and not win and turn==1:
			assert(game.mode=="miss" and game.tactics.misses==2)
			await snapshot("speed-hint")
			game.slow = true
			game.hud.queue_redraw()
			await snapshot("already-slow")
			game.slow = false
			game.hud.queue_redraw()
		if turn==2:
			advance(0.45)
			await snapshot("frustrated" if win else "pleased")
			advance(0.36)
		else: advance(0.81)
	assert(game.mode=="result" and leads.size()==8 and game.record.data.known==255)
	assert(game.record.data.victories==int(win) and game.record.data.losses==int(not win))
	advance(0.81)
	await snapshot("ending-"+str(win))
	advance(1.89)
	if win:
		assert(game.scraps.page=="reward" and game.record.points()==1)
		advance(0.63)
		await snapshot("key-spin")
		advance(0.54)
		await snapshot("prize")
		await page_tap(Memory.TOY)
		assert(game.scraps.page=="demo" and game.record.points()==0)
		advance(0.54)
		await snapshot("duck-explain")
		await page_tap("result")
		assert(game.record.data.feats & 128 and game.record.data.feats & 4)
	assert(game.scraps.page=="result")
	advance(0.72)
	if win: await snapshot("promotion")
	advance(2.97)
	await snapshot("summary-"+str(win))
	if win:
		await page_tap("earned")
		await snapshot("jade")
		await page_tap("result")
		assert(game.scraps.revealed==game.scraps.stamps.size() and game.scraps.elapsed>1.8)
	await page_tap("album")
	await snapshot("album-"+str(win))
	await page_tap("8")
	advance(0.18)
	assert(game.scraps.selected==8 and bool(game.record.data.feats & 256)==win)
	await snapshot("water-sketch-"+str(win))
	await page_tap("result")
	await page_tap("rest")
	assert(game.mode=="reading" and game.scraps.page=="")
	if win:
		assert(game.record.data.souvenir==8)
		await snapshot("umbrella")
	game.mixed = false
	print("Mixed match win=",win," sword leads=",leads)

func first_point():
	game.mixed = true
	for branch in Memory.PATHS.size():
		var m := Memory.new()
		m.data.calm = branch==2
		for n in 10: m.record(true,false)
		game.record = m
		game.scraps.offer(game,true)
		game.scraps.mid_round = false
		if not m.data.calm: advance(0.9)
		await get_tree().process_frame
		if picture: await RenderingServer.frame_post_draw
		var choices: Dictionary = game.scraps.buttons
		assert(choices.size()==4 and choices.has("continue"))
		for path in Memory.PATHS: assert(choices.has(path[0]))
		var key: String = Memory.PATHS[branch][0]
		var target: Vector2 = choices[key].get_center()
		m.warning = "Unable to save · practice only"
		tap(target)
		assert(m.points()==1 and m.data.news and game.scraps.page=="reward")
		m.warning = ""
		tap(target,3)
		tap(target,3)
		assert(game.scraps.page=="demo" and m.data.skills==[key] and not m.data.news)
		assert(m.points()==0 and game.tricks.path==branch)
		advance(0.9)
		await snapshot("first-trick-%d"%branch)
		await page_tap("continue")
	game.tricks.path = 0
	game.mixed = false
	game.record = Memory.new()

func carry_over():
	var base := "res://test-round-build3-%s-" % Time.get_ticks_usec()
	var m := Memory.new()
	m.restore(base)
	for i in 6: m.record(true,false)
	m.record(false,true)
	m.save()
	m = saved_record(base)
	assert(m.data.losses==1 and m.data.touches==6 and m.points()==0)
	for i in 2: m.record(true,false)
	game.record = m
	game.mixed = true
	assert(game.scraps.goal(game).begins_with("2 more hits"))
	game.scraps.show(game,"")
	tap(game.screen/2)
	advance(1.36)
	advance(game.wind)
	parry(-1,true)
	tap(body(1))
	advance(0.81)
	assert(game.boxing)
	advance(game.wind)
	advance(0.90)
	var center: Vector2 = game.gloves.center
	send(-1,"down",center-Vector2.UP*54)
	send(-1,"drag",center+Vector2.UP*54)
	send(-1,"up",center)
	assert(game.mode=="cut")
	send(-1,"down",center-Vector2.RIGHT*72)
	send(-1,"drag",center+Vector2.RIGHT*72)
	send(-1,"up",center)
	assert(game.mode=="block" and game.perfect)
	advance(0.459)
	tap(body(1))
	advance(0.81)
	assert(game.scraps.page=="reward" and game.tactics.you==2)
	var restored := saved_record(base)
	assert(restored.data.news and restored.data.feats & 4 and restored.points()==1)
	game.record = restored
	advance(1.26)
	await page_tap(Memory.TOY)
	await page_tap("continue")
	assert(game.scraps.page=="" and game.tactics.you==2 and not game.boxing)
	assert(not saved_record(base).data.news and not restored.unlock())
	for skill in [Memory.REBOUND,Memory.LONGER]:
		for i in 10: restored.record(true,false)
		restored.save()
		game.scraps.offer(game,true)
		advance(1.26)
		await snapshot("upgrade-"+skill)
		await page_tap(skill)
		assert(not restored.unlock(skill))
		restored = saved_record(base)
		assert(skill in restored.data.skills and restored.points()==0)
		advance(1.62)
		await snapshot("demo-"+skill)
		game.record = restored
		game.scraps.show(game,"")
	assert(game.scraps.goal(game).begins_with("10 more hits") and restored.available(Memory.DECOY))
	game.scraps.earn(game,8)
	game.record.save()
	var wet = saved_record(base)
	assert(wet.data.feats & 256 and wet.data.souvenir==8 and wet.data.skills.size()==3)
	game.scraps.earn(game,8)
	assert(game.scraps.stamps.count(8)==1)
	game.mixed = false
	game.x = 0
	game.change("reading")
	game.pose()
	game.record = Memory.new()
	print("Verified carry-over after loss, pending point, purchase, upgrades and perfect uppercut")

func replay_choices():
	game.mixed = true
	game.record = Memory.new()
	var m: Dictionary = game.record.data
	m.touches = 30
	m.skills = [Memory.TOY]
	m.losses = 1
	game.change("reading")
	game.pose()
	tap(game.screen/2)
	advance(1.36)
	assert(not game.boxing and not game.offer_toy())
	# Wind-up swipes on two consecutive attacks trigger a readable fake.
	for i in 2:
		land()
		send(-1,"down",game.screen/2-Vector2.RIGHT*72)
		for j in 9: send(-1,"drag",game.screen/2+Vector2.RIGHT*(j-3)*18)
		send(-1,"up",game.screen/2)
		advance(game.wind)
		if game.boxing:
			advance(0.63)
			var at: Vector2 = game.gloves.center
			send(3,"down",at-Vector2.RIGHT*54)
			send(3,"drag",at+Vector2.RIGHT*54)
			send(3,"up",at)
			advance(0.46)
		else: parry(-1)
		assert(game.mode=="reply")
		advance(1.26)
		advance(0.81)
	land()
	assert(game.feinting() and not game.offer_toy())
	advance(0.36)
	await snapshot("fake")
	advance(game.wind)
	parry(-1,true)
	assert(game.mode=="reply" and game.guard==0)
	tap(body(1))
	assert(game.tactics.you==1)
	# Ordinary purchased duck interrupts an incoming punch without a free point.
	game.x = 0
	game.change("reading")
	m.losses = 0
	game.pose()
	tap(game.screen/2)
	advance(1.36)
	advance(0.54)
	assert(game.boxing and game.offer_toy())
	await snapshot("interrupt")
	tap(game.toy_button().get_center())
	advance(0.45)
	assert(game.mode=="toy" and not game.sent_back and game.tactics.you==0)
	tap(body(1))
	assert(game.tactics.you==1 and m.tricked and m.feats & 32 and not (m.feats & 4))
	advance(0.81)
	assert(not game.offer_toy())
	for upgraded in [false,true]:
		game.x = 0
		game.change("reading")
		game.pose()
		m.tricked = true
		if upgraded: m.skills.append(Memory.REBOUND)
		tap(game.screen/2)
		advance(1.36)
		advance(0.54)
		tap(game.toy_button().get_center())
		advance(0.36)
		assert(game.sent_back)
		tap(body(1))
		assert(game.mode=="toy" and game.tactics.you==0)
		await snapshot("kick-"+str(upgraded))
		advance(0.54)
		if upgraded:
			assert(game.bouncing and not game.sent_back)
			tap(body(1))
			assert(game.tactics.you==1)
		else: assert(game.mode=="escape")
		advance(0.81)
	game.record = Memory.new()
	game.mixed = false
	game.x = 0
	game.change("reading")
	game.pose()
	game.mixed = true
	game.record.data.streak = 3
	game.record.data.blocks = 12
	game.record.data.victories = 3
	game.record.data.souvenir = 7
	game.pose()
	await snapshot("training")
	assert(game.gloves.gloves[0].visible)
	tap(game.screen/2)
	advance(1.08)
	assert(not game.gloves.gloves[0].visible)
	game.mixed = false
	game.record = Memory.new()
	game.change("reading")
	game.pose()
	print("Checked rematch opener, training, feint, interruption, wary kick and rebound")

func distance_choices():
	var events := 0
	var strings := {}
	for visit in 6:
		for style in 10:
			var rival := Tactics.new()
			var pattern := ""
			var seen := {}
			var steps := 0
			while not rival.over():
				steps += 1
				assert(steps<45)
				var choice := rival.distance(steps,visit)
				pattern += ["s","b","w"][choice]
				if choice==Tactics.SWORD:
					var action := rival.decide(0)
					var lead: int = action.cuts[0]
					if seen.size()<8: assert(not seen.has(lead))
					seen[lead] = true
					if action.easy: assert(action.cuts.size()==1 and action.answer==0)
				var outcome := "miss" if style==0 or (style>1 and steps%style==0) else "hit"
				if style==7 and steps%3==0: outcome = "escape"
				if style==8 and choice==Tactics.FAR: outcome = "away"
				if style==9 and choice==Tactics.SWORD and steps%3==0: outcome = "guarded"
				rival.remember(outcome,0,outcome=="hit" and choice==Tactics.FAR)
				rival.resolve(outcome)
			assert(seen.size()==8 and rival.throws>=1 and rival.gloves>=1)
			assert("ww" not in pattern and "bb" not in pattern)
			if style<2: assert(steps==10)
			strings[pattern] = true
			events += steps
	assert(strings.size()>=9)
	print("Checked 60 complete range schedules, ",events," exchanges and ",strings.size()," distinct patterns")

func learned_swipe():
	game.mixed = true
	game.record = Memory.new()
	for axis in [Tactics.SWEEP,Tactics.CHOP]:
		var rival := Tactics.new()
		for i in 3: rival.remember("escape",axis,false)
		assert(rival.hunch()==0)
		rival.remember("escape",Tactics.CHOP if axis==Tactics.SWEEP else Tactics.SWEEP,false)
		assert(rival.hunch()==axis)
		game.tactics = Tactics.new(-1,255,rival.hunch())
		game.tactics.gloves = 1
		game.exchanges = 1
		var choice: Dictionary = game.choose_gloves()
		assert(choice.answer==axis and game.tactics.hunch()==0)
		assert(choice.cuts==[game.gloves.HOOK if axis==Tactics.SWEEP else game.gloves.RISE])
		assert(not game.choose_gloves().has("fake"))
	# The second normal close turn still teaches the authored jab-hook pair.
	game.tactics = Tactics.new()
	game.visit = 0
	game.exchanges = 4
	game.tactics.gloves = 1
	game.tactics.turns = 3
	game.tactics.you = 2
	game.tactics.blob = 1
	game.tactics.previous_range = Tactics.SWORD
	game.tactics.last_close = 1
	game.tactics.throws = 1
	game.tactics.last_throw = 3
	game.early_swings = 0
	game.x = 0
	game.prepare()
	assert(game.boxing and game.plan.cuts==[game.gloves.JAB,game.gloves.HOOK])
	for kind in [game.gloves.JAB,game.gloves.HOOK]:
		advance(game.wind)
		advance(0.54)
		assert(game.mode=="cut" and game.gloves.punch==kind)
		var pos: Vector2 = game.gloves.center
		if kind==game.gloves.JAB:
			send(-1,"down",pos)
			send(-1,"cancel",pos)
			assert(game.mode=="cut")
			tap(pos)
		else:
			send(3,"down",pos-Vector2.RIGHT*72)
			send(3,"drag",pos+Vector2.RIGHT*72)
			send(3,"up",pos)
			assert(game.mode=="cut")
			send(3,"down",pos-Vector2.DOWN*72)
			send(3,"drag",pos+Vector2.DOWN*72)
			send(3,"up",pos)
		assert(game.mode=="block")
		advance(0.459)
	assert(game.mode=="reply" and game.tactics.you==2)
	game.change("reading")
	game.boxing = false
	game.mixed = false
	game.record = Memory.new()
	game.pose()

func read_fakes():
	# Give him two previous glove exchanges. Recovery should take precedence.
	game.mixed = true
	for visit in range(4):
		for struggles in [false,true]:
			game.tactics = Tactics.new()
			game.tactics.misses = 2 if struggles else 0
			game.tactics.gloves = 3
			game.visit = visit
			game.exchanges = 11
			var choice: Dictionary = game.choose_gloves()
			assert(choice.has("fake")==(not struggles))
			if struggles: assert(choice.cuts.size()==1)
	# Use the interactive drill's scheduler, then exercise each gesture on
	# the real projection. Nothing can bank a contact before the reload.
	game.practice_feints = true
	const F = preload("feint.gd")
	for direction: Vector2 in game.Steel.CUTS:
		var loaded = game.Motion.loaded(direction,0.54)
		var p = F.blade(game.Motion.drawn(),direction,0.54,F.RESET+F.RELOAD)
		assert(is_equal_approx(p.twist,loaded.twist) and is_equal_approx(p.dip,loaded.dip))
		assert(is_equal_approx(p.yaw,loaded.yaw) and is_equal_approx(p.lift,loaded.lift))
	for i in 5:
		game.record = Memory.new()
		game.record.data.calm = i==2
		game.slow = i%2==1
		game.x = 0
		game.change("reading")
		game.pose()
		var id := 3 if i%2==1 else -1
		tap(game.screen/2,id)
		game.exchanges = maxi(0,2*i-1)
		if i==0: game.tactics.observe(0)
		advance(1.36)
		assert(game.feinting() and game.trick==i+1)
		assert(absi(game.plan.bait_guard)==1)
		assert(is_equal_approx(game.wind,F.RESET+F.RELOAD))
		advance(0.765)
		await snapshot("bait-"+str(i))
		var at: Vector2 = game.screen/2
		if game.boxing:
			var pad = game.gloves.gloves[0 if game.gloves.hand>0 else 1]
			at = game.camera.unproject_position(pad.position)
		send(id,"down",at)
		if not game.boxing: send(id,"drag",at+Vector2.DOWN*63*game.unit)
		advance(0.315)
		assert(game.took_bait and game.wink>0.9 and not game.offer_toy())
		assert(game.record.data.blocks==0 and game.tactics.blob==0)
		assert(game.gloves.gloves[0].visible==game.boxing and game.rig.fist.visible!=game.boxing)
		await snapshot("wink-"+str(i))
		advance(0.45)
		assert(not game.feinting() and game.mode=="brace" and is_zero_approx(game.wink))
		await snapshot("reload-"+str(i))
		advance(0.19)
		assert(game.mode=="cut" and game.trace.is_empty())
		send(id,"up",at)
		if game.boxing:
			var late := i%2==0
			advance(0.90 if late else 0.54)
			await snapshot("live-"+str(i))
			var g = game.gloves
			if g.punch==g.JAB: tap(g.center,id)
			else:
				var offset: Vector2 = (Vector2.RIGHT if g.punch==g.RISE else Vector2.DOWN)*72*game.unit
				send(id,"down",g.center-offset)
				send(id,"drag",g.center+offset)
				send(id,"up",g.center+offset)
			assert(game.mode=="block" and game.perfect==late)
			advance(0.459)
			assert((game.guard==0)==late)
		else:
			parry(id)
			assert(game.guard!=0)
		assert(game.mode=="reply")
		tap(body(-1 if game.guard>=0 else 1),id)
		assert(game.mode=="hit" and game.tactics.you==1 and game.record.data.blocks==1)
		advance(0.81)
		# Ignore a decoy, then interrupt the actual attack. Don't replay the trick.
		advance(1.08)
		assert(is_zero_approx(game.wink))
		advance(0.72)
		assert(game.mode=="cut")
		var expected: int = game.plan.cuts[0]
		game.layout()
		assert(game.mode=="brace" and not game.feinting() and game.plan.cuts[0]==expected)
		advance(game.wind)
		advance(1.09)
		assert(game.tactics.blob==1 and game.record.data.blocks==1)
		advance(0.81)
	game.slow = false
	game.practice_feints = false
	game.mixed = false
	game.boxing = false
	game.record = Memory.new()
	game.change("reading")
	game.pose()
	print("Checked five decoys, wink, held gesture, fresh counter, guard, perfect, reload and rotation")

func pressure_reads():
	# Count only prior attempts. A switch of side beats a settled bet.
	for pattern in [[-1,1,-1,1],[1,-1,1,-1],[0,0,0,0]]:
		var read := Tactics.new()
		read.real_turn = 5
		read.recent_hits = 2
		for side in pattern: read.observe(side)
		var choice := read.decide(0)
		if pattern[0]==0:
			assert(absi(choice.guard)==1 and read.hunch()==0)
		else: assert(choice.guard==pattern[0])
		read.reveal_guard(choice.guard)
		assert(read.hunch()==0)
		assert(read.decide(0).answer==0)
	var uncertain := Tactics.new()
	uncertain.real_turn = 5
	for side in [-1,1,1,-1]: uncertain.observe(side)
	assert(uncertain.hunch()==0)
	# A block on the first blow of a pair cannot erase a losing streak.
	var relief := Tactics.new()
	relief.real_turn = 4
	relief.resolve("miss")
	relief.blocked(false)
	relief.resolve("miss")
	assert(relief.relief() and relief.decide(0).easy)
	relief.resolve("hit")
	assert(not relief.relief())

func glove_response(id: int,when := 0.54):
	advance(when)
	var target: Vector2 = game.gloves.center
	if game.gloves.punch==game.gloves.JAB: tap(target,id)
	else:
		var axis := Vector2.DOWN if game.gloves.punch==game.gloves.HOOK else Vector2.RIGHT
		var span: Vector2 = axis*72*game.unit
		send(id,"down",target-span)
		send(id,"drag",target+span)
		send(id,"up",target+span)
	assert(game.mode=="block")
	advance(game.gloves.RECOVER+0.009)

func check_cover():
	var lane: float = game.x
	var side: int = game.guard
	for x in [-0.54,0.0,0.54]:
		game.x = x
		for sign_x in [-1,1]:
			game.guard = sign_x
			game.pose()
			assert(game.behind_guard(body(0)) and game.behind_guard(body(sign_x)))
			assert(game.on_body(body(-sign_x)) and not game.behind_guard(body(-sign_x)))
	game.x = lane
	game.guard = side
	game.pose()

func pressure_test():
	game.mixed = true
	game.record = Memory.new()
	game.slow = false
	game.paused = false
	game.x = 0
	game.change("reading")
	game.pose()
	# Deflect two attacks cleanly. An opening sword plus a new follow-up
	# is a single exchange. A held stroke cannot meet the second object.
	begin(3)
	assert(game.boxing and game.gloves.punch==game.gloves.RISE)
	glove_response(3)
	tap(body(0),3)
	advance(0.81)
	land()
	advance(game.wind)
	parry(3)
	tap(body(0),3)
	advance(0.81)
	assert(game.exchanges==3 and game.tactics.you==2 and game.plan.has("finish"))
	var punch: int = game.plan.finish
	# Check the three responses, then leave a different read in memory.
	# Changing it now must not change the punch already in this combination.
	for pair in [[0,game.gloves.JAB],[Tactics.CHOP,game.gloves.RISE],[Tactics.SWEEP,game.gloves.HOOK]]:
		game.tactics.last_stroke = pair[0]
		assert(game.switch_punch()==pair[1])
	if punch==game.gloves.HOOK: game.tactics.last_stroke = Tactics.CHOP
	advance(game.wind)
	parry(3,false,true)
	assert(game.mode=="brace" and game.boxing and game.gloves.punch==punch)
	assert(game.exchanges==3 and game.cut==0 and game.tactics.you==2)
	advance(0.45)
	await snapshot("press-close")
	advance(game.wind)
	send(3,"up",game.gloves.center)
	assert(game.mode=="cut")
	tap(game.menu_at())
	await page_tap("surrender")
	await page_tap("resume")
	assert(not game.paused and game.mode=="brace" and game.exchanges==3)
	assert(game.gloves.punch==punch and game.tactics.you==2 and not game.tactics.over())
	advance(game.wind)
	glove_response(3)
	assert(game.mode=="reply" and game.tactics.you==2)
	tap(body(0),3)
	advance(0.81)
	assert(game.ranged and game.exchanges==4)
	advance(game.wind)
	advance(1.08)
	var at: Vector2 = game.shot.centre
	send(3,"down",at-Vector2.RIGHT*99*game.unit)
	send(3,"drag",at+Vector2.RIGHT*99*game.unit)
	send(3,"up",at)
	advance(1.269)
	tap(body(0),3)
	assert(game.mode=="hit" and game.tactics.you==4)
	advance(0.81)
	var prediction: int = game.plan.guard
	assert(absi(prediction)==1)
	while game.mode!="reply":
		land()
		advance(game.wind)
		parry(3)
	assert(game.disc.visible and game.behind_guard(body(0)) and game.guard==prediction)
	check_cover()
	await snapshot("read-middle")
	var press: Vector2 = body(0)
	send(3,"down",press)
	assert(game.mode=="guarded" and game.record.data.touches==4)
	advance(0.306)
	assert(game.current.gaze*prediction>0 and game.mode=="guarded")
	await snapshot("caught-again")
	advance(0.504)
	assert(game.exchanges==6 and game.boxing and game.plan.counter)
	var sequence: Array = game.plan.cuts.duplicate()
	assert(sequence[0]==game.gloves.JAB and sequence.size()==2)
	game.tactics.catches += 1
	assert(game.choose_gloves().cuts==[sequence[1],sequence[0]])
	game.tactics.catches -= 1
	assert(game.gloves.hand==prediction)
	assert(game.tactics.blob==0 and game.tactics.you==4)
	advance(0.54)
	await snapshot("counter")
	advance(game.wind)
	send(3,"up",game.gloves.center)
	assert(game.mode=="cut")
	advance(0.45)
	var fist: int = 1 if prediction>0 else 0
	var pad: Vector3 = game.gloves.gloves[fist].position
	var depth: float = game.current.depth
	game.layout()
	assert(game.mode=="brace" and game.plan.cuts==sequence and game.exchanges==6)
	assert(game.gloves.hand==prediction)
	assert(not game.rig.fist.visible, "Re-cueing a counter must not draw the stowed sword.")
	assert(game.gloves.gloves[fist].visible and game.gloves.gloves[fist].position.is_equal_approx(pad))
	assert(is_equal_approx(game.current.depth,depth))
	await snapshot("counter-recue")
	advance(game.wind)
	glove_response(3)
	assert(game.mode=="brace" and game.cut==1 and game.gloves.hand==-prediction)
	advance(game.wind)
	advance(game.IMPACT-0.009)
	assert(game.mode=="cut" and game.tactics.blob==0)
	advance(0.018)
	assert(game.mode=="miss" and game.tactics.blob==1 and game.record.data.touches==4)
	game.boxing = false
	game.mixed = false
	game.record = Memory.new()
	game.x = 0
	game.change("reading")
	game.pose()
	print("Checked repeated centre, committed glove change, counter rush and score")

func exits():
	game.mixed = true
	game.slow = false
	var base := "res://test-exits-%s-"%Time.get_ticks_usec()
	game.record = saved_record(base)
	var m: Dictionary = game.record.data
	m.victories = 7
	m.losses = 5
	m.streak = 2
	m.best = 2
	m.touches = 20
	m.feats = 3
	m.skills.append(Memory.TOY)
	game.record.save()
	for score in [0,9]:
		for give in [false,true]:
			var id := 3 if give else -1
			var action := "surrender" if give else "quit"
			var before: int = m.losses
			var streak: int = m.streak
			tap(game.screen/2,id)
			assert(game.mode=="notice" and game.visit==7+before)
			advance(0.54)
			await snapshot("tally")
			advance(0.9)
			land()
			game.tactics.you = score
			game.tactics.blob = score
			tap(game.menu_at(),id)
			await snapshot("pause")
			await page_tap(action)
			var frozen: float = game.phase
			game.layout()
			game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
			advance(0.9)
			assert(game.paused and game.phase==frozen and m.losses==before)
			await snapshot(action)
			await page_tap("resume")
			assert(not game.paused and game.pointer==game.NONE and game.phase==frozen)
			tap(game.menu_at(),id)
			await page_tap(action)
			if score==9 and give: game.record.warning = "Unable to save · practice only"
			await page_tap("confirm")
			game.leave_match(give)
			assert(m.losses==before+int(give) and m.victories==7 and m.touches==20)
			assert(m.streak==(0 if give else streak))
			assert(game.tactics.you==score and game.tactics.blob==score)
			if give:
				assert(game.mode=="result" and game.tactics.over())
				advance(0.72)
				await snapshot("conceded")
				advance(1.89)
				assert(game.scraps.page=="result")
				if score==9:
					assert(saved_record(base).data.losses==before)
					await snapshot("retry")
					await page_tap("retry")
					advance(0.09)
				await snapshot("concession-score")
				await page_tap("rest")
			assert(game.mode=="reading" and not game.paused and not game.shot.root.visible)
			var restored := saved_record(base)
			assert(restored.data.victories==7 and restored.data.losses==before+int(give))
			assert(restored.points()==1 and restored.data.skills==[Memory.TOY] and restored.data.feats==3)
	for slot in ["0","1"]:
		assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(base+slot+".json"))==OK)
	# A concession between the tenth hit and the prize must still offer it once.
	game.record = Memory.new()
	game.opening = -1
	begin(3)
	glove_response(3)
	game.record.data.touches = 9
	tap(body(0),3)
	assert(game.mode=="hit")
	tap(game.menu_at())
	await page_tap("surrender")
	await page_tap("confirm")
	advance(2.61)
	assert(game.scraps.page=="reward" and game.record.points()==1)
	advance(1.08)
	await page_tap("result")
	assert(game.record.data.losses==1 and not game.record.data.news)
	assert(game.record.data.touches==10 and game.record.prefix.is_empty())
	await page_tap("rest")
	game.record = Memory.new()
	game.mixed = false
	game.pose()
	print("Checked exits, retained progress, save retry and match totals ",game.screen)

func build_six():
	var base := "res://test-six-%s-"%Time.get_ticks_usec()
	var old: Dictionary = Memory.new().data
	old.skills = [Memory.TOY,Memory.REBOUND]
	old.touches = 30
	for key in Memory.OPTIONAL: old.erase(key)
	var f := FileAccess.open(base+"0.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"generation":2,"memory":old}))
	f.close()
	var m := saved_record(base)
	assert(m.points()==1 and m.data.style and not m.data.haptics)
	assert(not m.unlock(Memory.MASTER))
	assert(m.unlock(Memory.WIDE) and not m.unlock(Memory.LONGER))
	m.data.daily = {"date":"2001-01-01","id":0,"count":4}
	game.challenges.begin(m.data)
	assert(m.data.daily.count==0)
	m.data.daily = {"date":Time.get_date_string_from_system(),"id":0,"count":4}
	for n in 2: game.challenges.event(m.data,0)
	for n in 4: game.challenges.returned(m.data)
	m.save()
	m = saved_record(base)
	assert(m.data.days==1 and m.data.dares==2 and m.data.returns==4 and m.points()==0)
	m.data.touches = 120
	for path in Memory.PATHS:
		for item in path:
			if item not in m.data.skills: assert(m.unlock(item))
	assert(saved_record(base).data.skills.size()==12 and m.points()==0)
	game.record = m
	game.mixed = true
	game.tricks.reset()
	for item in m.data.skills:
		assert(game.tricks.use(game,item))
		if item in [Memory.WIDE,Memory.MASTER]: assert(game.tricks.use(game,item))
		assert(not game.tricks.use(game,item))
	game.record = Memory.new()
	game.slow = false
	game.x = 0
	game.paused = false
	game.boxing = false
	game.ranged = false
	game.change("reading")
	game.pose()
	tap(game.screen/2)
	game.tactics.turns = 5
	game.plan = {"cuts":[0],"guard":0,"answer":0,"hop":-1,"easy":false,"goal":0.0}
	game.cut = 0
	game.took_bait = false
	game.brace()
	advance(game.wind)
	parry(3)
	assert(game.buckler.raised)
	await snapshot("shield")
	var lure: Vector2 = body(-game.guard)
	var before: int = game.guard
	send(3,"down",lure-Vector2.RIGHT*before*99*game.unit)
	send(3,"drag",lure)
	send(3,"up",lure)
	assert(game.baited and game.guard==-before and game.tactics.you==0)
	advance(1.54)
	assert(game.mode=="bash")
	send(3,"down",game.buckler.origin-Vector2.RIGHT*90*game.unit)
	advance(0.72)
	send(3,"drag",game.buckler.origin+Vector2.RIGHT*90*game.unit)
	send(3,"up",game.buckler.origin)
	assert(game.mode=="bash")
	await snapshot("bash")
	tap(game.menu_at())
	var frozen: float = game.phase
	advance(1.8)
	assert(game.phase==frozen)
	await page_tap("album")
	await page_tap("challenges")
	await snapshot("dares")
	await page_tap("dare5")
	await snapshot("challenge-rebound")
	await page_tap("sketches")
	await page_tap("pause")
	await page_tap("settings")
	await snapshot("preferences")
	await page_tap("pause")
	await page_tap("shop")
	await page_tap("path1")
	await snapshot("defence")
	await page_tap("pause")
	tap(game.button(2).get_center())
	assert(not game.paused and game.phase==0)
	advance(0.72)
	var at: Vector2 = game.buckler.origin
	var v: Vector2 = Vector2.RIGHT*90*game.unit
	send(3,"down",at-v)
	send(3,"drag",at+v)
	send(3,"up",at+v)
	assert(game.mode=="topple")
	advance(0.459)
	assert(game.mode=="reply" and not game.guard)
	game.tactics.you = 8
	game.tactics.blob = 9
	tap(body(0))
	advance(0.81)
	assert(game.mode=="hit" and game.tactics.you==9 and not game.decider)
	await snapshot("match-point")
	advance(0.99)
	assert(game.decider)
	game.record.data.skills = [Memory.RESCUE]
	game.resolve("miss")
	assert(game.mode=="escape" and game.tactics.blob==9)
	game.resolve("miss")
	assert(game.tactics.blob==10 and game.record.data.losses==1)
	game.change("reading")
	game.x = 0
	game.boxing = false
	game.ranged = false
	game.pose()
	tap(game.screen/2)
	game.record.data.skills = [Memory.DOUBLE,Memory.BREAK]
	assert(game.tricks.used.is_empty())
	game.guard = 1
	game.change("reply")
	game.pose()
	tap(game.camera.unproject_position(game.disc.global_position))
	assert(game.guard==0 and game.tactics.you==0 and not game.tricks.ready(game,Memory.DOUBLE))
	game.guard = -1
	game.pose()
	var centre: Vector2 = game.camera.unproject_position(game.disc.global_position)
	send(3,"down",centre-Vector2.RIGHT*126*game.unit)
	send(3,"drag",centre)
	send(3,"up",centre)
	assert(not game.guard and not game.tricks.ready(game,Memory.BREAK))
	tap(body(0))
	assert(game.tactics.you==1)
	game.guard = -1
	game.change("reply")
	game.pose()
	tap(body(1))
	advance(0.342)
	assert(game.current.gaze>0 and game.mode=="hit")
	advance(0.18)
	assert(game.current.gaze<0 and game.tactics.you==2)
	await snapshot("wrong-guard")
	game.mixed = false
	game.boxing = false
	game.ranged = false
	game.x = 0
	game.guard = 0
	game.record = Memory.new()
	game.tricks.path = 0
	game.change("reading")
	game.pose()
	print("Checked shield, counter, match point, old saves, 12 skills, daily rollover and prizes ",game.screen)

func initiative():
	game.record = Memory.new()
	game.mixed = true
	game.change("reading")
	game.pose()
	tap(game.screen/2)
	var memory := Tactics.new()
	for i in 7: memory.observe(1)
	assert(memory.lean==7)
	memory.reveal_guard(1)
	assert(memory.hunch()==1)
	for i in 4: memory.observe(-1)
	assert(memory.hunch()==-1)
	for attempt in 3:
		game.plan = {"cuts":[0,1],"guard":0,"goal":0.0,"easy":false,"answer":0,"hop":-1}
		game.cut = 1
		game.boxing = false
		game.ranged = false
		for i in 3: game.tempo.block()
		game.brace()
		advance(0.36)
		assert(game.tempo.live(game))
		if attempt==1: await snapshot("rush-read")
		var point := body(0)
		var id := 3 if attempt==0 else -1
		send(id,"down",point+Vector2.RIGHT*(117 if attempt<2 else -117)*game.unit)
		send(id,"drag",point)
		send(id,"up",point)
		assert(game.mode==("guarded" if attempt==1 else "hit"))
		assert(not game.tempo.ready)
		if attempt==0:
			advance(0.135)
			await snapshot("rush-hit")
	assert(game.tactics.you==2 and game.record.data.touches==2)
	assert(game.record.data.best_chain==9)
	game.record = Memory.new()
	game.tempo.begin(game.record.data)
	game.mixed = false
	game.change("reading")
	game.pose()
	print("Checked initiative, prediction, reversal and retained chain")

func check_sound():
	var fx = game.effects
	assert(game.muted)
	game.cue("cover")
	assert(not game.voice.playing)
	for key in fx.PUBLIC:
		assert(ResourceLoader.exists("res://"+fx.PUBLIC[key]+".wav"))
	game.muted = false
	game.cue("water")
	var wet = game.voice.stream
	game.cue("drip")
	assert(game.voice.playing and fx.tail.playing and game.voice.stream==wet)
	if fx.samples.has("drip") and fx.samples.drip.size()>1:
		var first = fx.tail.stream
		game.cue("drip")
		assert(fx.tail.stream!=first)
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(not game.voice.playing and not fx.tail.playing)
	game.paused = false
	game.change("notice")
	game.cue("book")
	game.cue("touch")
	tap(game.menu_at())
	assert(game.paused and not fx.tail.playing and not game.voice.playing)
	tap(game.button(1).get_center())
	assert(game.muted)
	game.cue("stamp")
	assert(not fx.tail.playing)
	tap(game.button(2).get_center())
	assert(not game.paused)
	game.change("reading")
	game.record = Memory.new()
	game.pose()
	print("Checked desktop or fallback cues, water tail, focus, pause and mute")

func run(room):
	game = room
	var rival_checks := preload("check_rival.gd").new()
	if "--balance" in OS.get_cmdline_user_args():
		rival_checks.balance(self)
		get_tree().quit(0)
		return
	if DisplayServer.get_name()=="headless": check_sound()
	game.mixed = false
	picture = DisplayServer.get_name()!="headless"
	get_tree().create_timer(36).timeout.connect(func(): get_tree().quit(1))
	assert(not get_node_or_null("/root/SaveStore"))
	assert(game.record.prefix.is_empty())
	predictions()
	fading_cuts()
	pressure_reads()
	distance_choices()
	var sizes := [get_window().size] if picture else [Vector2i(450,756),Vector2i(900,504)]
	for size in sizes:
		if not picture: get_window().size = size
		game.layout()
		await all_cuts()
		for id in [-1,3]:
			# Both gesture runs start with the same, unfamiliar opponent.
			game.record = Memory.new()
			game.slow = id>=0
			await play(id)
		game.slow = false
		game.record = Memory.new()
		await interruptions()
		var trial: bool = game.taunt_trial
		game.record = Memory.new()
		shutout(true)
		assert(game.record.data.victories==1 and game.record.data.best==1 and game.record.points()==1)
		assert(game.record.tea() and game.record.data.known==255)
		shutout(false)
		assert(game.record.data.losses==1 and game.record.data.streak==0 and game.record.points()==1)
		assert(not game.record.tea())
		await rematch()
		await timing()
		await combined(false)
		await combined(true)
		await first_point()
		await carry_over()
		await replay_choices()
		learned_swipe()
		await read_fakes()
		await pressure_test()
		await exits()
		await build_six()
		await initiative()
		await rival_checks.checks(self)
		game.taunt_trial = trial
	print("Checked learning, tea, rematch guard, backing up, earned toy, cooldown, upgrades, settings and timing")
	print("Checked match directions, pairs, triples, step, guard, perfect break, touch, mouse, pause, both outcomes and replay")
	get_tree().quit(0)
