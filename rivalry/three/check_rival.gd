extends RefCounted
## Lab only. Drive the normal input handlers on a real duel, advancing time
## in steps. Reaction delays are hypotheses, not calibrated player data.
const Memory := preload("memory.gd")
const Tactics := preload("tactics.gd")
var h
var d
var id := -1
var rng := RandomNumberGenerator.new()
var sequences := []
var charges := 0

func begin(points: int):
	d.record = Memory.new()
	d.record.data.proficiency = points
	d.mixed = true
	d.paused = false
	d.slow = false
	d.ranged = false
	d.shot.root.visible = false
	d.boxing = false
	d.x = 0
	d.scraps.show(d,"")
	d.clear_pointer()
	d.change("reading")
	d.pose()
	h.tap(d.screen/2,id)
	assert(d.mode=="notice")

func checks(host):
	h = host
	d = h.game
	for i in 6:
		begin(i*18)
		assert(d.tactics.rival.level==i+1)
	var t = d.tactics
	var r = t.rival
	for score in [0,3,6,8,9]:
		t.you = score
		t.blob = score
		r.escalate(t)
		assert(r.stage==[0,3,6,8,9].find(score))
	assert(not r.guides(d))
	h.tap(d.menu_at())
	assert(d.paused)
	await h.snapshot("rival-pause")
	await h.page_tap("settings")
	await h.page_tap("assist")
	assert(r.guides(d))
	await h.snapshot("rival-assist")
	await h.page_tap("assist")
	await h.page_tap("pause")
	h.tap(d.button(2).get_center())
	assert(not d.paused and not r.guides(d))
	t.misses = 2
	assert(r.guides(d))
	t.misses = 0
	t.last_outcome = "guarded"
	t.previous_range = t.SWORD
	assert(t.distance(6,1)==t.CLOSE and t.counter)
	assert(not d.choose_gloves().cuts.is_empty())
	assert(t.distance(7,1)==t.SWORD and not t.counter)
	t.you = 6
	t.blob = 6
	r.escalate(t)
	d.exchanges = 8
	d.plan = {"cuts":[0],"answer":0,"easy":false,"guard":0,"hop":-1}
	r.shield_reads = 3
	r.plan_attack(d)
	assert(d.plan.guard==-t.covered_side and r.shield_reads==0 and d.plan.pressure_guard)
	r.shield_reads = 0
	for i in 3:
		d.exchanges = 9+i*3
		d.plan = {"cuts":[0],"answer":0,"easy":false,"guard":0,"hop":-1}
		r.remembered = 3
		r.next_pose = i
		r.plan_attack(d)
		assert(d.plan.bluff==i and d.plan.has("finish"))
		d.plan.bait_guard = -1
		d.cut = 0
		d.brace()
		if h.picture and i==1:
			for time in [0.18009,0.189,0.225,0.36,0.54,0.90,1.125,1.161,1.16991]:
				d.phase = time
				d.pose()
				await RenderingServer.frame_post_draw
			d.phase = 0
		h.advance(0.63)
		assert(d.bait_live())
		assert(d.rig.sword.to_global(Vector3(0,0,d.Model.LENGTH)).y>0.09)
		if i==1: assert(d.rig.sword.to_global(Vector3(0,0,d.Model.LENGTH)).x<d.rig.fist.global_position.x)
		await h.snapshot("bluff-%d"%i)
		h.tap(h.body(0))
		assert(d.mode=="brace" and d.took_bait and t.blob==6 and t.you==6)
		d.restart_cut()
		assert(not d.feinting())
		h.advance(d.wind-d.phase+0.009)
		assert(d.mode=="cut")
		for j in d.plan.cuts.size():
			h.parry(id)
			if not d.boxing: h.advance(d.wind+0.009)
		assert(d.mode=="brace" and d.boxing and d.plan.rush)
		h.advance(d.wind+0.009)
		h.advance(0.54)
		if d.gloves.punch==d.gloves.JAB: h.tap(d.gloves.center,id)
		else: swipe(d.gloves.center,(Vector2.RIGHT if d.gloves.punch==d.gloves.RISE else Vector2.DOWN)*81*d.unit)
		assert(d.mode=="block" and d.guard!=0)
		d.boxing = false
		d.guard = 0
		d.took_bait = false
	d.plan = {"cuts":[0,1],"answer":0,"easy":false,"guard":0,"hop":-1,"finish":d.gloves.JAB}
	d.cut = 0
	d.brace()
	for j in 2:
		assert(d.cut==j and not d.boxing)
		h.advance(d.wind+0.009)
		h.parry(id)
	assert(d.boxing and d.cut==0 and d.gloves.punch==d.gloves.JAB and d.mode=="brace")
	d.exchanges += 3
	d.boxing = true
	t.counter = false
	d.plan = d.choose_gloves()
	r.plan_attack(d)
	d.brace()
	h.advance(0.45)
	assert(d.rig.fist.visible and not d.gloves.gloves[0].visible)
	assert(d.rig.sword.to_global(Vector3(0,0,d.Model.LENGTH)).y>0.09)
	await h.snapshot("draw-bait")
	h.advance(0.81)
	assert(not d.rig.fist.visible and d.gloves.gloves[0].visible)
	await h.snapshot("draw-answer")
	d.exchanges += 3
	d.boxing = false
	d.ranged = true
	d.plan = {"easy":false}
	r.plan_attack(d)
	d.shot.begin(d,1)
	h.advance(1.71)
	await h.snapshot("dummy-throw")
	assert(d.wind>d.shot.WIND)
	h.advance(0.45)
	assert(d.mode=="brace")
	h.advance(d.wind-d.phase+0.009)
	assert(d.mode=="cut")
	r.fast_replies = 3
	r.shield_reads = 2
	r.remembered = 2
	var base := "res://test-round-seven-%s-"%Time.get_ticks_usec()
	d.record.prefix = base
	d.checkpoint()
	var restored := Memory.new()
	restored.restore(base)
	assert(restored.data.proficiency==90 and restored.data.eager==3 and restored.data.bypass==2 and restored.data.rhythm==2)
	for slot in 2:
		if FileAccess.file_exists(base+str(slot)+".json"):
			DirAccess.remove_absolute(base+str(slot)+".json")
	begin(0)
	t = d.tactics
	for i in 10: t.rival.parry(0.54,false)
	t.you = 10
	t.rival.outcome(d,"hit")
	assert(d.record.data.proficiency==18 and t.rival.level==1)
	t.surrendered = true
	t.rival.outcome(d,"miss")
	assert(d.record.data.proficiency==18)
	begin(90)
	d.tactics.blob = 10
	d.tactics.rival.outcome(d,"miss")
	assert(d.record.data.proficiency==81)
	await cheek_checks()
	await pressure_checks()
	await paired_swipes()
	await learned_opener()
	await heavy_rhythm()
	await clean_parries()
	await closing_reads()
	begin(0)
	d.mixed = false
	d.change("reading")
	d.pose()
	print("PASS rival bands, counter, stage, assists, five bluffs, interruption, save and rematch")

func cheek_checks():
	for side in [-1,1]:
		begin(90)
		var t = d.tactics
		t.you = 6
		t.blob = 5
		t.gloves = 2
		t.real_turn = 8
		d.exchanges = 8
		t.rival.escalate(t)
		t.observe(side)
		t.observe(side)
		assert(t.hunch()==0)
		t.observe(side)
		d.plan = t.decide(0)
		t.rival.shield_reads = 3
		t.covered_side = side
		t.rival.plan_attack(d)
		assert(d.plan.pressure_guard and d.plan.guard==side)
		d.boxing = true
		d.plan = d.choose_gloves()
		t.rival.plan_attack(d)
		assert(d.plan.guard==side)
		t.observe(-side)
		assert(d.plan.guard==side)
		d.cut = 0
		d.brace()
		for i in d.plan.cuts.size():
			h.advance(d.wind+0.009)
			h.glove_response(id)
		assert(d.mode=="reply" and d.guard==side and not d.behind_guard(h.body(-side)))
		await h.snapshot("boxing-read-%d"%side)
		h.tap(h.body(-side),id)
		assert(t.you==7 and d.mode=="hit")
		t.misses = 2
		assert(d.choose_gloves().guard==0)

func sword_plan(turn: int):
	d.exchanges = turn
	d.cut = 0
	d.took_bait = false
	d.guard = 0
	d.boasting = false
	d.plan = {"cuts":[0],"answer":0,"easy":false,"guard":0,"hop":-1}

func cross_sword(wrong: bool):
	var a: Vector2 = d.steel.edge[0]
	var b: Vector2 = d.steel.edge[1]
	var axis := a.direction_to(b)
	# Cross through real steel in both cases. The shallow stroke is not a parry.
	swipe(a.lerp(b,0.54),axis.rotated(0.27 if wrong else PI/2)*81*d.unit)

func paired_swipes():
	for pointer in [-1,3]:
		id = pointer
		begin(90)
		var t = d.tactics
		var r = t.rival
		t.previous_range = t.SWORD
		t.gloves = 1
		t.throws = 1
		for turn in [4,5,6]:
			sword_plan(turn)
			d.brace()
			h.advance(d.wind)
			h.advance(0.36)
			if turn!=5:
				if id==3: cross_sword(true)
				else: swipe(d.screen/2,Vector2(143,59)*d.unit)
				assert(d.mode=="cut" and d.wrong_axis!=Vector2.ZERO)
			else:
				swipe(d.screen/2+Vector2.DOWN*90*d.unit,Vector2.RIGHT*81*d.unit)
				swipe(d.screen/2,Vector2.RIGHT*9*d.unit)
				assert(d.wrong_axis==Vector2.ZERO)
			h.advance(0.09)
			cross_sword(false)
			assert(d.mode=="block" and r.repeated_pair()==(turn==6))
			h.advance(0.36)
			h.tap(h.body(1),id)
			assert(d.mode=="hit")
		d.prepare()
		assert(d.boxing and d.trick==d.Feint.DRAW and d.plan.cuts==[d.gloves.JAB])
		assert(not r.repeated_pair())
		h.advance(0.63)
		swipe(h.body(0),Vector2.RIGHT*81*d.unit)
		h.advance(0.27)
		assert(d.took_bait and d.wink>0 and t.blob==0)
		if id==3: await h.snapshot("nemesis-grin")
		d.restart_cut()
		h.advance(d.wind-d.phase+0.009)
		assert(d.mode=="cut" and d.gloves.punch==d.gloves.JAB)
		h.advance(0.27)
		swipe(d.gloves.center,Vector2.RIGHT*81*d.unit)
		assert(d.mode=="cut")
		h.glove_response(id,0.18)
		assert(d.mode=="reply" and d.guard!=0)
		h.tap(h.body(-d.guard),id)
		assert(t.you==4 and t.blob==0)
		# A three-cut chain after ordinary boxing used to leave him waiting
		# an extra turn despite seeing the same correction on all three cuts.
		begin(90)
		t = d.tactics
		r = t.rival
		t.gloves = 2
		t.throws = 1
		t.previous_range = t.SWORD
		t.last_close = 9
		r.last_fake = 8
		r.escalate(t)
		for i in 3: r.sword_defense(Vector2.RIGHT,Vector2.DOWN)
		assert(r.choose_range(t,11)==t.CLOSE and r.jab_turn==11)
		for i in 2: r.sword_defense(Vector2.DOWN,Vector2.LEFT)
		t.last_close = 11
		r.choose_range(t,13)
		assert(r.jab_turn==11 and r.repeated_pair())
		t.misses = 2
		r.escalate(t)
		assert(r.choose_range(t,14)==-1 and r.jab_turn==11)
		r.outcome(d,"miss")
		assert(not r.repeated_pair())
		var slant := Vector2.DOWN.rotated(PI/8)
		r.sword_defense(Vector2.RIGHT,slant)
		r.sword_defense(Vector2.RIGHT,Vector2.DOWN.rotated(-PI/8))
		assert(not r.repeated_pair())
		r.sword_defense(-slant,Vector2.LEFT)
		assert(r.repeated_pair())
		begin(72)
		for i in 3: d.tactics.rival.sword_defense(Vector2.RIGHT,Vector2.DOWN)
		assert(not d.tactics.rival.repeated_pair())
	id = -1
	print("PASS paired corrections provoke a committed, beatable draw and jab only at Nemesis")

func learned_opener():
	for early in [true,false]:
		begin(90)
		var t = d.tactics
		t.previous_range = t.FAR
		t.gloves = 1
		t.throws = 1
		t.blocks = 3
		t.you = 3
		d.exchanges = 4
		var r = t.rival
		r.remembered = 2 if early else 0
		r.fast_replies = 0 if early else 2
		d.prepare()
		assert(d.plan.has("fake")==early and d.plan.has("finish")!=early)
		assert(r.heavy_count==0 and r.last_extended<0 and d.plan.cuts.size()==1)
		assert(not r.read_sword(d))
		var committed: Dictionary = d.plan.duplicate(true)
		h.advance(0.63 if early else 0.36)
		await h.snapshot("nemesis-fake" if early else "nemesis-link")
		d.restart_cut()
		assert(d.plan==committed)
		h.advance(d.wind-d.phase+0.009)
		h.parry(-1)
		if not early:
			assert(d.boxing and d.plan.rush and d.mode=="brace")
			h.advance(d.wind)
			h.glove_response(-1)
		assert(d.mode=="reply")
		h.tap(h.body(0))
		assert(t.you==4)
	begin(90)
	sword_plan(8)
	var rival = d.tactics.rival
	rival.remembered = 3
	d.tactics.misses = 2
	rival.escalate(d.tactics)
	assert(not rival.read_sword(d))
	d.tactics.misses = 0
	rival.escalate(d.tactics)
	d.plan.answer = 1
	assert(not rival.read_sword(d))
	print("PASS Nemesis learned lead, cooldown, relief, committed answer, range switch and recovery")

func heavy_rhythm():
	for early in [false,true]:
		begin(90)
		var r = d.tactics.rival
		r.remembered = 2 if early else 0
		var first_wind := 0.0
		for turn in [3,6]:
			sword_plan(turn)
			assert(r.charge(d))
			var held: bool = early==(turn==3)
			assert(d.plan.held==held)
			d.brace()
			var wind: float = d.wind
			if turn==3: first_wind = wind
			else: assert(is_equal_approx(absf(first_wind-wind),0.36))
			h.advance(0.81/r.pace)
			if turn==3: await h.snapshot("charge-hold" if held else "charge-direct")
			h.advance((wind-0.81)/r.pace-0.009)
			assert(d.mode=="brace")
			h.advance(0.018)
			assert(d.mode=="cut")
			d.restart_cut()
			assert(d.wind==wind and d.plan.held==held)
			h.advance(wind)
			h.advance(1.071)
			assert(d.mode=="cut" and d.tactics.blob==0)
			cross_sword(false)
			assert(d.mode=="block" and d.perfect)
			h.advance(d.RECOVER)
			assert(d.mode=="reply")
		assert(r.heavy_count==2)
	print("PASS Nemesis heavy rhythms, re-cue and unchanged late defense")

func clean_parries():
	for trial in 5:
		var corrected := trial in [0,1,4]
		var late := trial in [0,2,4]
		var top := trial!=4
		id = 3 if late else -1
		begin(90 if top else 72)
		d.record.data.skills.append(Memory.MASTER)
		d.record.data.skills.append(Memory.RIPOSTE)
		sword_plan(6)
		d.plan.cuts = [0,2]
		d.plan.chain = true
		# The third block offers a rush. Its reminder must leave the parry
		# result visible, especially if the second cut is still coming.
		d.tempo.block()
		d.tempo.block()
		d.brace()
		h.advance(d.wind)
		h.advance(0.36)
		if corrected: cross_sword(true)
		h.advance(0.54 if late else 0.405)
		cross_sword(false)
		var clean := not top or not corrected
		assert(d.mode=="block" and d.perfect==clean and d.more!=clean)
		assert(d.tricks.used.get(Memory.MASTER,0)==int(clean and not late))
		assert(d.tempo.ready)
		if trial==0: await h.snapshot("corrected-block")
		if trial==2: await h.snapshot("clean-break")
		h.tap(h.body(0),id)
		assert(d.tactics.you==int(clean) and d.tricks.used.get(Memory.RIPOSTE,0)==int(clean))
		if clean: continue
		h.advance(0.36)
		assert(d.mode=="brace" and d.cut==1 and d.wrong_axis==Vector2.ZERO)
		h.advance(d.wind)
		h.parry(id,true)
		assert(d.mode=="reply" and d.perfect and d.tactics.blob==0)
	id = -1
	print("PASS Nemesis correction keeps the block, clean gold, shortened combo and perk accounting")

func closing_reads():
	for side in [-1,1]:
		for score in [8,9]:
			begin(90)
			var t = d.tactics
			t.you = score
			t.blob = 7
			t.gloves = 2
			t.throws = 1
			t.previous_range = t.FAR
			d.exchanges = 13
			t.observe(side)
			t.observe(side)
			assert(t.next_guess()==0)
			t.blob = score
			assert(t.next_guess()==side and t.hunch()==0)
			d.prepare()
			assert(d.plan.guard==side and not d.plan.has("fake") and not d.plan.has("heavy"))
			h.advance(0.27)
			if score==9: await h.snapshot("decider-look-%d"%side)
			h.advance(d.wind)
			t.observe(-side)
			assert(d.plan.guard==side)
			h.parry(id)
			assert(d.mode=="reply" and d.guard==side and not d.behind_guard(h.body(-side)))
			if score==9: await h.snapshot("decider-shield-%d"%side)
			h.tap(h.body(side if score==8 else -side),id)
			if score==8:
				assert(d.mode=="guarded" and t.you==8 and t.blob==8)
				assert(t.distance(15,1)==t.CLOSE and t.counter)
			else:
				assert(d.mode=="hit" and t.you==10 and t.blob==9)
		begin(72)
		d.tactics.you = 9
		d.tactics.blob = 9
		d.tactics.observe(side)
		d.tactics.observe(side)
		assert(d.tactics.next_guess()==0)
	print("PASS Nemesis 8-8 catch, boxing counter, 9-9 switch, committed shield and lower bands")

func pressure_checks():
	for i in 6:
		begin(i*18)
		var r = d.tactics.rival
		assert(is_equal_approx(r.pace,1.0+0.06*i))
		var total := 0
		for n in range(3,21):
			sword_plan(n)
			if r.charge(d):
				total += 1
				sword_plan(n+1)
				assert(not r.charge(d))
		assert(total==[0,0,1,2,3,4][i])
		sword_plan(24)
		d.brace()
		h.advance(0.81/r.pace-0.009)
		assert(d.mode=="brace")
		h.advance(0.018)
		h.advance(1.071)
		assert(d.mode=="cut")
	for trial in 4:
		begin(90)
		sword_plan(4)
		var t = d.tactics
		t.turns = 6
		t.blob = 8
		assert(not t.rival.charge(d))
		t.blob = 7
		assert(t.rival.charge(d))
		d.brace()
		h.advance(0.72)
		if trial==0: await h.snapshot("heavy")
		if trial==1:
			d.record.data.skills.append(Memory.TOY)
			assert(d.offer_toy())
			h.tap(d.toy_button().get_center(),id)
			assert(d.mode=="toy" and t.blob==7)
			continue
		h.advance(0.54)
		assert(d.mode=="cut")
		d.restart_cut()
		assert(t.rival.heavy_count==1 and d.plan.heavy)
		h.advance(d.wind)
		if trial==2:
			h.parry(3)
			h.advance(1.35)
			assert(d.mode=="reply" and not d.guard and not d.buckler.raised)
			h.tap(h.body(0),3)
			assert(t.you==1 and t.blob==7)
		else:
			if trial==3: d.record.data.skills.append(Memory.RESCUE)
			h.advance(1.09)
			if trial==3: assert(t.blob==7 and d.mode=="escape")
			else: assert(t.blob==9 and t.misses==1 and t.rival.mistakes==1)
	for perfect in [false,true]:
		begin(90)
		sword_plan(9)
		d.tactics.blocks = 3
		d.tactics.rival.stage = 3
		assert(d.tactics.rival.reserve_chain(d))
		d.tactics.rival.chain(d)
		assert(d.plan.cuts.size()==5 and d.plan.chain)
		d.brace()
		h.advance(0.45)
		if not perfect: await h.snapshot("combo")
		for j in 5:
			assert(d.cut==j and d.mode=="brace")
			if j>0:
				assert(d.wind<=0.36)
				assert(d.tempo.offered==(j>=3))
			h.advance(d.wind)
			h.parry(3 if perfect else -1,perfect)
			if perfect: break
		assert(d.mode=="reply" and d.cut==(0 if perfect else 4))
	print("PASS speed, charge limits, double hit, interrupt, rescue, recovery, five cuts and perfect break")

func swipe(p: Vector2,offset: Vector2):
	h.send(id,"down",p-offset)
	h.send(id,"drag",p+offset)
	h.send(id,"up",p+offset)

func play(band: int,style: int,imprecise: bool,reply_style := "") -> Vector3i:
	begin(band*18)
	var fakes := 0
	var fell := false
	var side := 1
	# Use one independent latency distribution per style. A fake can cost
	# attention, but it never directly changes a score.
	for tick in 540:
		if d.tactics.over(): return Vector3i(d.tactics.you,d.tactics.blob,fakes)
		if d.scraps.page!="":
			d.record.data.news = false
			d.scraps.show(d,"")
			d.prepare()
		match d.mode:
			"notice": h.advance(1.36)
			"hop": h.advance(0.39)
			"brace":
				if d.cut==0 and d.plan.has("chain"): sequences[d.plan.cuts.size()] += 1
				if d.plan.has("heavy"): charges += 1
				var fake: bool = d.trick!=d.Feint.NONE or d.plan.has("dummy_throw")
				fell = fake and rng.randf() < [0.72,0.45,0.27,1.0][style]
				if fake: fakes += 1
				if fell:
					h.advance(0.63)
					swipe(h.body(0),Vector2.RIGHT*81*d.unit)
				h.advance(d.wind-d.phase+0.009)
			"cut":
				var delay: float = [0.90,0.81,0.72,0.36][style]+rng.randf_range(-0.36,0.36)
				if fell: delay += 0.36
				if d.cut>0: delay += 0.09
				if d.ranged: delay += 0.54
				if imprecise:
					# Recognition and re-aim cost for changes of weapon and axis.
					if d.plan.has("rush") or d.plan.has("counter") or d.cut>0: delay += 0.135
					if fake_cost(): delay += 0.09
				h.advance(maxf(0.18,delay))
				if d.mode!="cut": continue
				var error := Vector2.ZERO
				if imprecise:
					error = Vector2(rng.randfn(),rng.randfn())*float([18,13.5,9,0][style])*d.unit
				if style==3:
					for j in 12:
						h.tap(h.body(0),id)
						h.advance(0.09)
						if d.mode!="cut": break
				elif d.ranged: swipe(d.shot.centre+error,Vector2.RIGHT*90*d.unit)
				elif d.boxing:
					if d.gloves.punch==d.gloves.JAB: h.tap(d.gloves.center+error,id)
					else: swipe(d.gloves.center+error,(Vector2.RIGHT if d.gloves.punch==d.gloves.RISE else Vector2.DOWN)*72*d.unit)
				else:
					var edge: PackedVector2Array = d.steel.edge
					var angle := rng.randfn(0,0.36) if imprecise else 0.0
					swipe(edge[0].lerp(edge[1],0.54)+error,edge[0].direction_to(edge[1]).orthogonal().rotated(angle)*54*d.unit)
				if d.mode=="cut": h.advance(2.16)
			"block": h.advance(1.35 if d.ranged else 0.54)
			"reply":
				h.advance(0.27 if style!=0 else 0.54)
				if reply_style=="read":
					side = -d.guard if d.guard else (1 if d.tactics.you%2 else -1)
				elif reply_style=="repeat": side = 1
				elif d.guard and rng.randf() < [0.63,0.81,0.90,0.0][style]: side = -d.guard
				h.tap(h.body(side),id)
				if d.mode=="reply": h.advance(1.8)
			"bash","glance": h.advance(1.62)
			"hit","miss","guarded","escape","away": h.advance(1.71)
			_: assert(false,d.mode)
	assert(false,"match did not terminate")
	return Vector3i.ZERO

func fake_cost() -> bool:
	return d.trick!=d.Feint.NONE or d.plan.has("dummy_throw")

func balance(host):
	h = host
	d = h.game
	for pair in [[0,0],[2,1],[5,2],[5,3],[0,2],[5,1],[0,0,1],[2,1,1],[5,2,1],[0,2,1],[5,1,1]]:
		sequences = [0,0,0,0,0,0]
		charges = 0
		var wins := 0
		var total := Vector3i.ZERO
		for i in 36:
			id = -1 if i%2==0 else 3
			seed(720+i)
			rng.seed = 810+i
			var result := play(pair[0],pair[1],pair.size()==3)
			assert(maxi(result.x,result.y)==10)
			total += result
			wins += int(result.x==10)
		print("BALANCE band ",pair[0]+1," style ",pair[1]," noise ",pair.size()==3," wins ",wins,"/36 totals player/blob/fakes ",total)
		print("Heavy attempts ",charges,". Announced chains of 2/3/4/5 ",sequences.slice(2))
	# Keep aim and reaction assumptions identical. Only the decision after
	# a block changes. Count caught taps, points conceded and wins.
	for band in [0,5]:
		for choice in ["repeat","read"]:
			var denied := 0
			var wins := 0
			var conceded := 0
			for i in 36:
				seed(720+i)
				rng.seed = 810+i
				id = -1 if i%2==0 else 3
				var result := play(band,1,true,choice)
				assert(maxi(result.x,result.y)==10)
				denied += d.tactics.catches
				conceded += result.y
				wins += int(result.x==10)
			print("REPLY band ",band+1," ",choice," wins ",wins,"/36 catches ",denied," conceded ",conceded)
	print("PASS balance input runs")
