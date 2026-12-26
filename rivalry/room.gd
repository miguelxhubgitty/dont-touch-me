extends Node2D

const INK = Color("302c30")
const PAPER = Color("fff7ed")
const WOOD = Color('c69062')
const STEEL = Color("9daebc")
const RED = Color("cf6249")
const HOME = Vector2(225,260)
var checking = OS.get_cmdline_user_args().has("--verify")
var memory = {"round_blocks":0,"result":"","victories":0,"losses":0,"streak":0,"best":0,"rushes":0,"touches":0,"blocks":0,"skills":[],"side":-1,"stage":0,"wins":[],"laps":0,"real":1,"removed":[],"pokes":0,"muted":false,"slow":false,"away":0,"mod":""}
const SKILLS = ["Wind-up toy","Longer lure","Rebound"]
const MINT = Color("387569")
const GOLD = Color("ffca68")
var tree_open = false

var mode = "quiet"
var you = 0
var blob = 0
var turn = 0
const SWORD = 3
const SLOW_START = 0.18
const GOLD_START = 0.81
const IMPACT = 1.08
var mixed = "--mixed" in OS.get_cmdline_user_args()
var perfect = false
var tracing = false
const NONE := -2
const MOUSE := -1
var book_start := Vector2.ZERO
var book_spread := 1.0
var book_scale := 0.51
var pointer := NONE
const MIN_STROKE := 32.0
var motion_total := 0.0
var pending_contact: Variant = null
var contact_time := 0.0
var trace := PackedVector2Array()
var previous_edge := PackedVector2Array()
var sample_clock := 0.0
var missed := 0
var reduced := false
var reading := false
var book_x := 57.0
var next_cut := 0
var sword := preload("res://rivalry/sword.gd").new()
var trail = 0.0
var spark = Vector2.ZERO
var attack = 0
var side = 1
var guard = ""
var answered_guard = false
var zoom = 1.0
var rebound = false
var cooldown = 0.0
var lure_time = 0.0
var clock := 0.0
var phase := 0.0
var pos := HOME
var goal := HOME
var flash := 0.0
var impact := Vector2.ZERO
var settings := false
var audio := {}
var voice := AudioStreamPlayer.new()
var test_audio
var generation := 0
var status := ""
var save_prefix := "user://rival"
var scale_ui := 1.0
var center := Vector2.ZERO

var rival = preload("res://rivalry/rival.gd").new()
var wall := Node2D.new()

func _ready():
	wall.z_index = -2
	add_child(wall)
	wall.draw.connect(draw_wall)
	add_child(rival)
	layout()
	get_viewport().size_changed.connect(layout)
	if "--guest" in OS.get_cmdline_user_args():
		save_prefix = "res://guest-"
	add_child(voice)
	for cue in ["tap_success","tap_miss","jump_land","box_raise","box_lower","squish","slide","sign_settle"]:
		audio[cue] = load("res://"+cue+".wav")
	voice.volume_db = -9
	if checking:
		test_audio = load("res://audio_test_cleanup.gd").new()
		save_prefix = "res://test-round-"
		verify.call_deferred()
	elif "--fresh" in OS.get_cmdline_user_args() or OS.has_feature("web"):
		save_prefix = ""
		quiet(-1 if mixed else 0)
	else:
		restore()

func restore():
	for i in 2:
		var file = FileAccess.open(save_prefix+"%d.json" % i,FileAccess.READ)
		if file:
			var data = JSON.parse_string(file.get_as_text())
			if data is Dictionary and data.get("generation",0) > generation and data.has("memory"):
				generation = int(data.generation)
				memory.merge(data.memory,true)
	if generation and not memory.has("duel"):
		memory.touches = memory.laps*9+memory.stage+memory.pokes+(4 if memory.stage>0 else 0)
	for key in ["round_blocks","victories","losses","streak","best","rushes","touches","blocks","side","stage","real","laps","pokes"]:
		memory[key] = int(memory[key])
	memory.removed = memory.removed.map(func(v): return int(v))
	quiet()

func save():
	if save_prefix.is_empty():
		return
	memory.duel = true
	generation += 1
	memory.away = Time.get_unix_time_from_system()
	var f = FileAccess.open(save_prefix+"%d.json" % (generation%2),FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"generation":generation,"memory":memory}))
		f.flush()
	if not f or f.get_error()!=OK:
		status = "Cannot save this round"

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel_pointer()
	if not checking and what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and playing():
		tree_open = false
		settings = true

func cue(key,pitch=1.0):
	if not memory.muted:
		voice.stream = audio[key]
		voice.pitch_scale = pitch
		voice.play()
		if checking: test_audio.observe(voice)

func state(next):
	reset_stroke()
	if not mixed and next=="glare":
		side = 1 if pos.x<=225 else -1
		sword.begin(self,next_cut)
		book_x = 57.0 if side==1 else 393.0
	mode = next
	rival.on_state(self)
	phase = 0

func quiet(choice=-1):
	reading = false
	sword.active = false
	sword.miss_line.clear()
	you = 0
	blob = 0
	turn = 0
	next_cut = 0
	cooldown = 0
	rebound = false
	guard = ""
	flash = 0
	zoom = 1.0 if memory.slow else 1.22
	state("quiet")
	rival.relax(randi_range(0,5) if choice<0 else choice)

func pace():
	return 1.6 if memory.slow else 1.0

func progress():
	return clampf(phase/(pace()*(1.53 if turn==0 else 1.26-0.027*maxi(you,blob))),0,1)

func prepare():
	guard = ""
	side = 1 if pos.x<=225 else -1
	attack = (turn+memory.victories+memory.losses)%3
	if memory.blocks>=3 and turn>0:
		attack = (3-attack)%3
	if not mixed:
		attack = SWORD
		sword.begin(self,next_cut)
		next_cut = (next_cut+1) % sword.CUTS.size()
	perfect = false
	state("windup")
	cue("box_raise")

func target():
	var u = progress()
	if attack==2:
		return pos+Vector2(0,-18*u)
	if attack==0:
		return pos+Vector2(side*(72+45*sin(PI*u)),-54+63*u)
	return pos+Vector2(side*(45+99*u),-36-36*sin(PI*u))

func radius():
	return 26+progress()*24

func guard_up():
	turn += 1
	side = memory.side
	guard = ["shield","field","parry","gap","dodge"][((turn-1)+memory.losses+memory.victories)%5]
	goal = Vector2(324 if pos.x<=225 else 126,260)
	state("guard")

func gap():
	return pos.x+sin(phase*3/pace())*54

func protected(p):
	match guard:
		"shield":
			if mixed: return (p.x-pos.x)*side>=-4
			var offset = (p-shield_centre()).abs()-Vector2(7,22)
			return offset.max(Vector2.ZERO).length()<=32
		"field": return true
		"parry": return fmod(phase/pace(),1.17)<0.63
		"gap": return abs(p.x-gap())>25
	return false

func score(player):
	guard = ""
	if player:
		sword.miss_line.clear()
		answered_guard = mode in ["guard","toy"]
		you += 1
		memory.touches += 1
		memory.side = 1 if impact.x>=pos.x else -1
		state("hit")
		cue("tap_success")
	else:
		blob += 1
		state("boast")
		cue("squish")
	if you==10 or blob==10:
		if player:
			memory.victories += 1
			memory.streak += 1
			memory.best = maxi(memory.best,memory.streak)
		else:
			memory.losses += 1
			memory.streak = 0
		state("result")
	save()

func _process(dt):
	if not checking and not settings and not tree_open:
		step(minf(dt,0.09))
	queue_redraw()

func step(dt):
	var before = pos.x
	phase += dt
	clock += dt
	flash -= dt
	trail -= dt
	cooldown = maxf(0,cooldown-dt)
	match mode:
		"quiet":
			if rival.pastime==5:
				pos.x = move_toward(pos.x,315 if phase<2 else 135,90*dt)
			if phase>2.7 and not rival.stride.activities.active() and rival.active_idle==rival.SpecialIdle.NONE and (rival.pastime!=4 or phase>12) and (rival.pastime!=5 or phase>4):
				if rival.asleep:
					state("waking")
					rival.react(rival.Reaction.WAKE,1)
				else:
					quiet((rival.pastime+randi_range(1,5))%6)
		"waking":
			if phase>1.35: quiet(3)
		"provoked":
			if phase>=0.63: state("glare")
		"glare":
			zoom = 1 if memory.slow else lerpf(1.22,1.0,smoothstep(0,0.81,phase))
			if phase>=0.9: prepare()
		"windup":
			if phase>=sword.WIND*pace():
				state("attack")
				cue("slide")
		"attack":
			if attack==SWORD:
				if phase>=IMPACT*pace():
					sword.miss()
					missed += 1
					score(false)
			elif progress()>=1: score(false)
		"clash":
			if phase>=sword.HOLD+sword.BOUNCE:
				if perfect:
					state("counter")
				else:
					guard_up()
					guard = "shield" if turn%2 else "dodge"
		"counter":
			if phase>=1.17*pace(): guard_up()
		"boast","hit":
			if phase>=0.72:
				if mode=="hit" and answered_guard: prepare()
				else: guard_up()
		"guard":
			pos.x = move_toward(pos.x,goal.x,(216 if guard=="dodge" else 126)*dt/pace())
			if phase>=(1.98-0.072*maxi(you,blob))*pace(): prepare()
		"toy":
			if phase>=lure_time:
				if rebound:
					rebound = false
					phase = 0
					lure_time = 0.9*pace()
					cue("jump_land")
				else: prepare()
		"result":
			if phase>3.6: state("retire")
		"retire":
			pos.x = move_toward(pos.x,225,135*dt)
			if not memory.slow: zoom = 1+0.22*smoothstep(0,1.08,phase)
			if phase>1.08: quiet(rival.pastime)
	var actor_dt = dt
	if attack==SWORD and mode=="attack" and phase>=SLOW_START*pace(): actor_dt *= 0.12
	if mode=="clash" and phase<sword.HOLD: actor_dt = 0
	sword.update(self)
	wall.queue_redraw()
	rival.perform(self,actor_dt,pos.x-before)

func reset_stroke():
	tracing = false
	previous_edge = PackedVector2Array()
	motion_total = 0.0
	pending_contact = null

func cancel_pointer():
	pointer = NONE
	reset_stroke()
	trace.clear()
	trail = 0.0

func _input(event):
	if not (event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	# Ignore a synthetic second delivery, even if it arrives after the real release.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var mouse := event is InputEventMouse
	var id: int = MOUSE if mouse else event.index
	var p: Vector2 = (event.position-center)/scale_ui
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		if pointer == id and tracing:
			if mouse and not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
				cancel_pointer()
				return
			stroke(p)
		return
	if mouse and event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.canceled:
		if pointer == id: cancel_pointer()
	elif event.pressed:
		if pointer != NONE: return
		pointer = id
		press(p)
	elif pointer == id:
		stroke(p)
		reset_stroke()
		pointer = NONE

func playing():
	return mode in ["guard","windup","attack","clash","hit","boast","counter","toy"]

func begin_stroke(p):
	tracing = true
	trace = PackedVector2Array([p])
	previous_edge = sword.edge if crossing_window() else PackedVector2Array()
	sample_clock = clock

func crossing_window():
	return mode=="attack" and attack==SWORD and phase >= SLOW_START*pace() and phase < IMPACT*pace()

func stroke(p: Vector2):
	if not tracing or tree_open or settings: return
	var a := trace[-1]
	if a.is_equal_approx(p): return
	if clock-sample_clock > 0.12:
		previous_edge = PackedVector2Array()
		motion_total = 0.0
		pending_contact = null
		trace = PackedVector2Array([a])
	trace.append(p)
	if trace.size()>27: trace.remove_at(0)
	trail = 0.18
	sample_clock = clock
	motion_total += a.distance_to(p)
	if mode=="attack" and attack==SWORD:
		if not crossing_window():
			motion_total = 0.0
			previous_edge = PackedVector2Array()
			return
		var at = sword.crossing(a,p,previous_edge)
		previous_edge = sword.edge
		# A high-rate pointer may cross just before the minimum travel. Confirm
		# that same stroke without rewarding a held contact or upgrading its timing.
		if pending_contact != null and phase-contact_time > sword.HOLD:
			pending_contact = null
		if at != null and pending_contact == null:
			pending_contact = at
			contact_time = phase
		if motion_total < MIN_STROKE or pending_contact == null: return
		spark = Geometry2D.get_closest_point_to_segment(pending_contact,sword.edge[0],sword.edge[1])
		if spark.distance_to(pending_contact)>9.0: return
		perfect = contact_time >= GOLD_START * pace()
		sword.catch_pose()
		memory.blocks += 1
		missed = 0
		state("clash")
		cue("jump_land",1.45 if perfect else 1.08)
	elif mode in ["guard","counter","toy"]:
		# Test only this piece of the actual path. The intervening curve may have missed him.
		var at = Geometry2D.get_closest_point_to_segment(pos,a,p)
		if motion_total >= MIN_STROKE and rival.contains_touch(center+at*scale_ui):
			reset_stroke()
			press(at)
			reset_stroke()

func pause_at() -> Vector2:
	return Vector2(410,43) if mixed else (Vector2(get_viewport_rect().size.x,0)-center)/scale_ui + Vector2(-32,32)

func shield_centre() -> Vector2:
	return pos+Vector2(side*35,0)

func draw_trace():
	if trace.size()<2 or trail<=0: return
	for i in range(1,trace.size()):
		var thickness = 2.0+5.0*i/trace.size()
		draw_line(trace[i-1],trace[i],Color(MINT,trail*5),thickness,true)
		draw_line(trace[i-1],trace[i],Color(PAPER,trail*4),thickness*0.32,true)

func press(p):
	reset_stroke()
	if settings:
		if abs(p.x-225)<142 and p.y>=90 and p.y<252:
			if p.y<144:
				memory.muted = not memory.muted
				voice.stop()
			elif p.y<198:
				var normalized = phase/pace()
				memory.slow = not memory.slow
				if mode in ["windup","attack","counter","guard"]: phase = normalized*pace()
			else:
				reduced = not reduced
			save()
		else: settings = false
		return
	if tree_open:
		buy(p)
		return
	impact = p
	if mode in ["quiet","waking"]:
		if rival.contains_touch(center+p*scale_ui):
			reading = not mixed and rival.pastime==0 and rival.stride.activities.active()
			if reading:
				var reader = rival.stride.activities.routine()
				var held: float = reader.held()
				reading = held>0.0
				book_start = (rival.to_global(reader.held_point(held,-45.0))-center)/scale_ui
				book_spread = reader.book_open()
				book_scale = rival.scale.x/scale_ui
			state("provoked")
			cue("tap_success")
		return
	if not playing(): return
	if p.distance_to(pause_at())<27:
		settings = true
		return
	if not sword.active and abs(p.y-97)<23:
		if abs(p.x-146)<70: tree_open = true
		elif abs(p.x-304)<70 and mode=="guard" and cooldown<=0 and not memory.skills.is_empty():
			lure_time = ((1.08 if memory.get("tricked",false) else 1.89)+(0.9 if "Longer lure" in memory.skills else 0))*pace()
			rebound = "Rebound" in memory.skills
			guard = ""
			cooldown = 8.1
			state("toy")
			cue("slide")
		return
	if (mode=="attack" and attack==SWORD) or mode in ["guard","counter","toy"]:
		begin_stroke(p)
		if mode=="attack": return
	if mode=="attack":
		if p.distance_to(target())<=radius()+9 or (attack==2 and rival.contains_touch(center+p*scale_ui)):
			memory.blocks += 1
			state("counter")
			cue("jump_land")
		return
	if mode not in ["counter","guard","toy"]: return
	if guard=="field" and p.distance_to(pos+Vector2(0,-78))<32:
		tracing = false
		guard = ""
		cue("box_lower")
		return
	if not rival.contains_touch(center+p*scale_ui): return
	if protected(p):
		tracing = false
		flash = 0.36
		if guard=="shield": side *= -1
		cue("tap_miss")
		return
	memory.tricked = mode=="toy"
	score(true)

func points():
	return int(memory.touches/10.0)-memory.skills.size()

func buy(p):
	if p.y<78 or p.y>287:
		tree_open = false
		return
	for i in 3:
		var at = skill_at(i)
		if abs(p.x-at.x)<90 and abs(p.y-at.y)<29 and points()>0 and SKILLS[i] not in memory.skills:
			if i==0 or SKILLS[0] in memory.skills:
				memory.skills.append(SKILLS[i])
				save()
				cue("sign_settle")
				tree_open = false
			return

func skill_at(i):
	return [Vector2(225,132),Vector2(126,224),Vector2(324,224)][i]

func box(p,s,c,r=12):
	var style = StyleBoxFlat.new()
	style.bg_color = c
	style.set_corner_radius_all(r)
	style.set_border_width_all(3)
	style.border_color = INK
	draw_style_box(style,Rect2(p-s/2,s))

func label(p,s):
	draw_string(ThemeDB.fallback_font,p-Vector2(120,0),s,HORIZONTAL_ALIGNMENT_CENTER,240,18,INK)

func layout():
	cancel_pointer()
	var screen = get_viewport_rect().size
	scale_ui = minf(screen.x/450,(screen.y-54)/360)
	center = screen/2-Vector2(225,194)*scale_ui
	wall.queue_redraw()
	rival.perform(self,0,0)

func draw_wall():
	var screen = get_viewport_rect().size
	wall.draw_rect(Rect2(Vector2.ZERO,screen),PAPER)
	var boundary = center.y+scale_ui*229
	wall.draw_rect(Rect2(0,boundary,screen.x,screen.y),Color("edddcc"))
	wall.draw_line(Vector2(0,boundary),Vector2(screen.x,boundary),Color("dac5b1"),3)
	if sword.active:
		wall.draw_set_transform(center+Vector2(sword.foot.x,308)*scale_ui,0,Vector2(sword.size.x*0.049,0.8)*scale_ui)
		wall.draw_circle(Vector2.ZERO,10,Color("44311a17"),true,-1,true)
		wall.draw_set_transform(center,0,Vector2.ONE*scale_ui)
		if sword.behind: sword.draw_weapon(wall)
		wall.draw_set_transform(Vector2.ZERO)
	elif sword.stowing:
		wall.draw_set_transform(center,0,Vector2.ONE*scale_ui)
		sword.draw_weapon(wall)
		wall.draw_set_transform(Vector2.ZERO)

func snapshot(tag):
	if DisplayServer.get_name()!="headless":
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://duel-"+tag+".png")

func words(at,value,size,color):
	draw_string(ThemeDB.fallback_font,at-Vector2(215,0),value,HORIZONTAL_ALIGNMENT_CENTER,430,size,color)

func draw_skills():
	box(Vector2(225,184),Vector2(422,311),PAPER,22)
	words(Vector2(225,65),"Skills    -    %d available" % points(),22,INK)
	words(Vector2(225,89),"Earn one point every 10 touches",16,MINT)
	for i in [1,2]:
		draw_line(skill_at(0),skill_at(i),WOOD,4,true)
	for i in 3:
		var at = skill_at(i)
		var owned = SKILLS[i] in memory.skills
		var available = points()>0 and (i==0 or not memory.skills.is_empty())
		box(at,Vector2(182,62),MINT if owned else (GOLD if available else PAPER))
		words(at+Vector2(0,-3),SKILLS[i],17,PAPER if owned else INK)
		words(at+Vector2(0,18),["Distract him","+0.9 seconds","Bounces back"][i],14,PAPER if owned else MINT)
	words(Vector2(225,278),"Tap a gold skill to spend 1 point",16,INK)
	words(Vector2(225,315),"Back to duel",18,MINT)

func _draw():
	draw_set_transform(center,0,Vector2.ONE*scale_ui)
	if reading and mode!="quiet":
		draw_book()
	if sword.active:
		draw_sword()
	draw_trace()
	if mode=="result":
		var won = you==10
		words(Vector2(225,48),"You win!" if won else "Blob wins!",29,MINT if won else RED)
		words(Vector2(225,84),"%d   -   %d" % [you,blob],25,INK)
		words(Vector2(225,118),"Wins %d    Losses %d    Best streak %d" % [memory.victories,memory.losses,memory.best],17,INK)
		words(Vector2(225,166),"I was busy!" if won else "Now leave me alone.",19,INK)
	if not playing(): return
	if status: words(Vector2(225,14),status,13,RED)
	if tree_open:
		draw_skills()
		return
	if settings:
		box(Vector2(225,184),Vector2(328,297),PAPER,24)
		words(Vector2(225,72),"Swipe the blade, then tap him",17,INK)
		for n in 3:
			box(Vector2(225,117+54*n),Vector2(284,48),Color("f4e9db"))
		label(Vector2(225,123),"Sound off" if memory.muted else "Sound on")
		label(Vector2(225,177),"Slower play" if memory.slow else "Normal speed")
		label(Vector2(225,231),"Reduced motion" if reduced else "Full motion")
		words(Vector2(225,295),"Tap here to resume",17,MINT)
		return
	if mixed:
		words(Vector2(225,38),"FIRST TO 10",14,MINT)
		words(Vector2(225,66),"You   %d     /     %d   Blob" % [you,blob],24,INK)
		for i in [-1,0,1]:
			draw_circle(Vector2(410+i*8,43),2.7,INK)
	else:
		draw_duel_hud()
		if sword.active:
			if mode == "counter": words(Vector2(225,360),"Perfect! Strike back!",19,MINT)
			elif mode == "boast": words(Vector2(225,360),"My point!",19,INK)
			return
	box(Vector2(146,97),Vector2(140,39),GOLD if points()>0 else PAPER)
	words(Vector2(146,103),"Skills  -  %d"%points(),16,INK)
	var ready = mode=="guard" and cooldown<=0 and not memory.skills.is_empty()
	box(Vector2(304,97),Vector2(140,39),MINT if ready else PAPER)
	var action = "Throw toy" if ready else "Toy resting"
	if cooldown>0: action = "Toy  %ds"%ceili(cooldown)
	if memory.skills.is_empty(): action = "%d / 10 hits"%(memory.touches%10)
	words(Vector2(304,103),action,16,PAPER if ready else INK)
	var hint = ""
	match mode:
		"windup":
			words(pos+Vector2(0,-81),"!",32,RED)
			hint = ["Swat","Slime shot","Charge"][attack]+" incoming!"
		"attack":
			var at = target()
			var r = radius()
			if attack==0:
				draw_line(pos,at,INK,18,true)
				draw_circle(at,r,INK)
				for i in [-1,0,1]:
					draw_circle(at+Vector2(i*r*0.57,-r*0.78),r*0.39,INK)
			elif attack==1:
				draw_circle(at,r,INK)
				draw_circle(at,r-3,MINT)
				draw_arc(at,r*0.6,PI,PI*1.5,14,PAPER,5,true)
			else: r += 15
			draw_arc(at,r+6,0,TAU,54,RED,3,true)
			draw_arc(at,r+10,-PI/2,TAU*(1-progress())-PI/2,54,GOLD,4,true)
			hint = ["Tap the hand!","Tap the slime!","Block his charge!"][attack]
		"counter": hint = "Perfect! Strike back!" if perfect else "Blocked! Tap him!"
		"toy":
			draw_circle(pos+Vector2(-72,18-abs(sin(phase*10))*36),18,GOLD)
			hint = "Distracted!"
		"hit": hint = "Skill point earned!" if memory.touches%10==0 else ["Hey!","Oh, come on!","Seriously?"][you%3]
		"boast": hint = ["Too slow!","My point!","Had enough?"][blob%3]
		"guard":
			hint = "Tap him!"
			if guard=="shield":
				var at = shield_centre()
				box(at,Vector2(78,108),MINT,32)
				draw_circle(at,15,GOLD)
			if guard=="field":
				draw_circle(pos,78,Color(0.22,0.62,0.62,0.19))
				draw_arc(pos,78,0,TAU,54,MINT,4,true)
				draw_circle(pos+Vector2(0,-78),21,GOLD)
				hint = "Break the field!"
			if guard=="parry" and protected(pos):
				draw_arc(pos,72,0,TAU,54,RED,6,true)
				hint = "Wait..."
			if guard=="gap":
				for j in [-1,1]:
					var edge = gap()+j*25
					var end = pos.x+j*115
					box(Vector2((edge+end)/2,260),Vector2(abs(end-edge),108),STEEL,9)
			if flash>0: hint = "Guarded!"
	words(Vector2(225,372),hint,19,INK)

func draw_sword():
	sword.draw_face(self)
	if not sword.behind:
		sword.draw_weapon(self)
	if mode == "clash":
		sword.draw_impact(self,spark,phase,perfect)
	elif mode in ["boast", "result"] and sword.miss_line.size() > 1:
		var alpha := 1.0-smoothstep(0.12,0.32,phase)
		draw_polyline(sword.miss_line,Color(RED,alpha),10,true)
		draw_polyline(sword.miss_line,Color(PAPER,alpha),4,true)
	elif crossing_window():
		if turn == 0 and memory.blocks == 0 and not reduced:
			var f := smoothstep(SLOW_START,0.54,phase/pace())
			var edge = sword.edge
			var at = edge[0].lerp(edge[1],0.67)
			var norm = (edge[1]-edge[0]).normalized().orthogonal()
			var to = at+norm*(f-0.5)*117
			draw_line(at-norm*58,to,Color(MINT,1.0-f),4,true)
			draw_circle(to,7,Color(PAPER,1.0-f))
		if missed >= 2 or reduced:
			words(Vector2(225,361),"Swipe across the steel",18,MINT)

func draw_book():
	var t := phase if mode == "provoked" else 0.63+phase if mode == "glare" else 1.53
	var rest := smoothstep(0.72,1.44,t)
	var destination := 57.0 if pos.x<=225 else 393.0
	if mode != "provoked": destination = book_x
	var at := book_start.lerp(Vector2(destination,303),rest)
	var close := smoothstep(0.44,0.89,t)
	var book_size := Vector2.ONE.lerp(Vector2(2.04,0.42),close)*book_scale
	draw_set_transform(center+scale_ui*at,-0.12*sin(PI*rest),scale_ui*book_size)
	rival.Book.outside(self,Vector2.ZERO,book_spread*(1.0-close),-1.0,1.0)
	draw_set_transform(center,0,Vector2.ONE*scale_ui)

func draw_duel_hud():
	var pause_point := pause_at()
	for i in [-1,0,1]:
		draw_circle(pause_point+Vector2(i*8,0),2.7,INK)
	var left := -center.x/scale_ui
	var score_x := left + 108 if left < -54 else 225.0
	words(Vector2(score_x,pause_point.y+6),"You   %d    /    %d   Blob" % [you,blob],18,INK)

func mouse_stroke(a,b):
	var down = InputEventMouseButton.new()
	down.button_index = 1
	down.position = center+a*scale_ui
	down.pressed = true
	_input(down)
	var motion = InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = center+b*scale_ui
	_input(motion)
	down.pressed = false
	down.position = motion.position
	_input(down)

func finger(id: int, at: Vector2, kind: String):
	var event
	if kind=="drag":
		event = InputEventScreenDrag.new()
	else:
		event = InputEventScreenTouch.new()
		event.pressed = kind=="down"
		event.canceled = kind=="cancel"
	event.position = center+at*scale_ui
	event.index = id
	_input(event)

func verify_contacts():
	mixed = false
	for fps in [30,60,120]:
		for direction in [-1,1]:
			pos = Vector2(225-direction*90,260)
			quiet(0)
			next_cut = 1 if direction<0 else 0
			prepare()
			step(sword.WIND*pace())
			step(0.36*pace())
			var a := sword.edge[0]
			var b := sword.edge[1]
			var axis := a.direction_to(b)
			var normal: Vector2 = axis.orthogonal()*direction
			var mid := a.lerp(b,0.63)
			var blocks: int = memory.blocks
			# The endpoint chord crosses the blade. The real path goes around its tip.
			finger(3,mid-normal*54,"down")
			finger(3,b+axis*45-normal*54,"drag")
			finger(3,b+axis*45+normal*54,"drag")
			finger(3,mid+normal*54,"up")
			mouse_stroke(sword.grip-normal*54,sword.grip+normal*54)
			mouse_stroke(mid-normal*9,mid+normal*9)
			assert(mode=="attack" and memory.blocks==blocks)
			mouse_stroke(pause_at(),pause_at())
			assert(settings)
			finger(3,Vector2(225,295),"down")
			finger(3,mid-normal*54,"drag")
			finger(3,mid+normal*54,"up")
			assert(not settings and mode=="attack" and pointer==NONE)
			for abort in ["cancel","resize","focus"]:
				finger(3,mid-normal*54,"down")
				finger(4,mid+normal*54,"drag")
				finger(4,mid+normal*54,"up")
				assert(pointer==3 and mode=="attack")
				if abort=="cancel": finger(3,mid,"cancel")
				elif abort=="resize": layout()
				else: _notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
				finger(3,mid+normal*54,"up")
				assert(mode=="attack" and pointer==NONE)
			# Move at the same speed over different tick rates, on the moving edge.
			finger(3,mid-normal*63,"down")
			var previous := sword.last_tip
			for frame in range(1,fps/3+1):
				step(1.0/fps)
				previous = sword.last_tip
				finger(3,mid+normal*(frame*720.0/fps-63),"drag")
				if mode=="clash": break
			assert(mode=="clash" and not perfect and memory.blocks==blocks+1)
			var hold := sword.grip
			step(0.081)
			assert(sword.grip.is_equal_approx(hold) and sword.last_tip.is_equal_approx(previous))
			assert(Geometry2D.get_closest_point_to_segment(spark,sword.edge[0],sword.edge[1]).distance_to(spark)<0.1)
			step(0.21)
			finger(3,pos,"drag")
			finger(3,pos,"up")
			assert(you==0 and blob==0 and mode=="guard")
			var exposed = pos-Vector2(side*27,0)
			var duplicate = InputEventMouseButton.new()
			duplicate.device = InputEvent.DEVICE_ID_EMULATION
			duplicate.button_index = MOUSE_BUTTON_LEFT
			duplicate.position = center+exposed*scale_ui
			duplicate.pressed = true
			_input(duplicate)
			assert(pointer==NONE and you==0)
			finger(3,exposed,"down")
			finger(3,exposed,"up")
			assert(you==1 and mode=="hit")
			quiet(0)
			prepare()
			step(sword.WIND*pace())
			step(0.9*pace())
			mid = sword.edge[0].lerp(sword.edge[1],0.5)
			finger(2,mid,"down")
			step(0.21*pace())
			finger(2,mid,"up")
			assert(blob==1 and mode=="boast" and memory.blocks==blocks+1)
			quiet(0)
			prepare()
			step(sword.WIND*pace())
			step(0.54*pace())
			mid = sword.edge[0].lerp(sword.edge[1],0.54)
			normal = sword.edge[0].direction_to(sword.edge[1]).orthogonal()
			finger(1,mid-normal*18,"down")
			finger(1,mid+normal*3,"drag")
			assert(mode=="attack")
			finger(1,mid+normal*18,"up")
			assert(mode=="clash" and memory.blocks==blocks+2)
	print("Gesture PASS: both sides, curved miss, grip, short and subdivided strokes, menus, cancellation, duplicate events, moving edge at 30/60/120 Hz, hold, release, reply and stationary miss")
	return true

func verify_sweeps():
	mixed = false
	for renderer in 2:
		rival.use_adobe_idle = renderer==0
		rival.use_adobe_reactions = renderer==0
		memory.slow = renderer==1
		pos = HOME
		quiet(0)
		# Follow the real interruption and first wind-up, then let eight swings finish.
		step(0.72)
		assert(rival.stride.activities.routine().get_script()==rival.Book)
		press(pos)
		assert(reading and book_spread==1.0)
		step(0.63)
		step(0.9)
		var seen := []
		for cut in 8:
			assert(mode=="windup" and sword.direction not in seen)
			var travel := sword.direction
			seen.append(travel)
			if cut<2: assert(absf(travel.x)==1.0)
			elif cut<4: assert(absf(travel.y)==1.0)
			else: assert(is_equal_approx(absf(travel.x),absf(travel.y)))
			step(sword.WIND*pace())
			step(SLOW_START*pace())
			var start := sword.edge[0].lerp(sword.edge[1],0.5)
			var previous := start
			var across_body := false
			var tip := sword.last_tip
			# Include the opening frame and stop 1 ms short of a miss.
			for sample in 21:
				if sample>0: step(minf(0.045*pace(),(IMPACT-0.001)*pace()-phase))
				assert(crossing_window() and not sword.behind and sword.direction==travel)
				var mid := sword.edge[0].lerp(sword.edge[1],0.5)
				if cut<2:
					# Follow the visible point, mirrored into rightward room coordinates.
					var p := sword.last_tip
					if sample>=7: assert((p-tip).dot(travel)>0)
					tip = p
					if travel.x<0: p.x = 450-p.x
					if sample==0: assert(p.distance_to(Vector2(101,211))<4)
					if sample==4: assert(p.distance_to(Vector2(81,252))<9)
					if sample==12: assert(p.distance_to(Vector2(189,289))<12)
					if sample==20:
						assert(p.distance_to(Vector2(333,292))<4)
						assert((tip-pos).dot(travel)>sword.size.x/2)
					assert(sword.edge[0].distance_to(sword.edge[1])>54)
				else:
					assert((mid-previous).dot(travel)>=0)
				previous = mid
				var overlap := Geometry2D.get_closest_point_to_segment(pos,sword.edge[0],sword.edge[1])
				across_body = across_body or rival.contains_touch(center+overlap*scale_ui)
				for vertex in sword.OUTLINE:
					var at := sword.point(vertex[0],vertex[1],3)
					assert(Rect2(9,45,432,297).has_point(at) and at.distance_to(pause_at())>27)
			assert(across_body)
			if cut>=2: assert((previous-start).dot(travel)>108)
			step(0.009*pace())
			assert(mode=="boast" and blob==cut+1)
			step(0.72)
			step(2.07*pace())
		assert(sword.direction==seen[0])
		# Intercept each path in both timing windows. Keep contact and tip fixed
		# through the hold even when the projection is angled towards the viewer.
		quiet(0)
		for cut in 8:
			prepare()
			step(sword.WIND*pace())
			step((0.36 if renderer==0 else 0.90)*pace())
			var tip := sword.last_tip
			var mid := sword.edge[0].lerp(sword.edge[1],0.54)
			var normal := sword.edge[0].direction_to(sword.edge[1]).orthogonal()*54
			if renderer==0:
				mouse_stroke(mid-normal,mid+normal)
			else:
				finger(4,mid+normal,"down")
				finger(4,mid-normal,"drag")
				finger(4,mid-normal,"up")
			assert(mode=="clash" and perfect==(renderer==1))
			step(0.081)
			assert(sword.last_tip.is_equal_approx(tip) and spark.distance_to(mid)<0.1)
			step(0.216)
			assert(mode==("guard" if renderer==0 else "counter"))
	# The blade and finger pass between two touch samples. By the second
	# sample the steel has already travelled beyond the finger's old position.
	memory.slow = false
	quiet(0)
	prepare()
	step(sword.WIND)
	step(0.63)
	var contact := sword.edge[0].lerp(sword.edge[1],0.5)
	finger(2,contact+Vector2(54,0),"down")
	finger(2,contact+Vector2(2,0),"drag")
	assert(mode=="attack")
	step(0.054)
	finger(2,contact-Vector2(45,0),"up")
	assert(mode=="clash")
	print("Sweep PASS: mirrored low tip arcs, eight ordered directions over the original body, two renderers, visible bounds, misses, regular and gold catches")
	return true

func verify_sword():
	mixed = false
	for mirror in 2:
		memory.slow = mirror==1
		rival.use_adobe_idle = mirror==0
		rival.use_adobe_reactions = mirror==0
		pos = Vector2(135+180*mirror,260)
		quiet(0)
		next_cut = mirror
		prepare()
		step(0.72*pace())
		await snapshot("ready%d"%mirror)
		step(0.18*pace())
		step(0.45*pace())
		assert(mode=="attack" and attack==SWORD)
		await snapshot("blade%d"%mirror)
		var b = [sword.edge[0],(sword.edge[1]-sword.edge[0]).normalized()]
		var mid = sword.edge[0].lerp(sword.edge[1],0.63)
		var cross_vec = b[1].orthogonal()*54
		mouse_stroke(mid,mid)
		mouse_stroke(mid-b[1]*36,mid+b[1]*36)
		assert(mode=="attack")
		mouse_stroke(mid-cross_vec,mid+cross_vec)
		assert(mode=="clash" and not perfect)
		step(0.045)
		await snapshot("caught%d"%mirror)
		step(0.315)
		assert(guard=="shield" and blob==0 and you==0)
		await snapshot("shield%d"%mirror)
		press(pos+Vector2(side*21,0))
		assert(mode=="guard" and you==0)
		step(2.16*pace())
		step(0.9*pace())
		step(0.9*pace())
		b = [sword.edge[0],(sword.edge[1]-sword.edge[0]).normalized()]
		mid = sword.edge[0].lerp(sword.edge[1],0.63)
		cross_vec = b[1].orthogonal()*54
		await snapshot("gold%d"%mirror)
		mouse_stroke(mid+cross_vec,mid-cross_vec)
		assert(mode=="clash" and perfect)
		step(0.36)
		step(0.36)
		await snapshot("opening%d"%mirror)
		mouse_stroke(pos-Vector2(72,0),pos+Vector2(72,0))
		assert(you==1 and blob==0)
		prepare()
		step(0.9*pace())
		step(1.17*pace())
		assert(blob==1 and you==1)
		prepare()
		step(0.9*pace())
		step(0.45*pace())
		b = [sword.edge[0],(sword.edge[1]-sword.edge[0]).normalized()]
		mid = sword.edge[0].lerp(sword.edge[1],0.63)
		cross_vec = b[1].orthogonal()*54
		mouse_stroke(mid-cross_vec,mid+cross_vec)
		step(0.36)
		assert(guard=="dodge")
		var prior = pos
		step(0.36)
		if prior!=goal: assert(pos!=prior)
	return true

func verify():
	get_tree().create_timer(25).timeout.connect(func(): get_tree().quit(1))
	assert(get_node_or_null("/root/SaveStore")==null)
	mixed = true
	for renderer in 2:
		rival.use_adobe_idle = renderer==0
		rival.use_adobe_reactions = renderer==0
		for i in 6:
			quiet(i)
			for frame in 45: step(0.03)
			assert(mode=="quiet")
			await snapshot("rest%d-%d"%[renderer,i])
			press(Vector2(20,60))
			assert(mode=="quiet")
			press(pos)
			assert(mode=="provoked" and not rival.stride.activities.active())
			step(0.72)
			step(1)
			assert(mode=="windup" and you==0 and blob==0)
			if i<5:
				step(0.9)
				step(0.45)
				press(target())
				assert(mode=="counter" and blob==0)
				step(0.54)
		for point in 10:
			step(0.9)
			step(0.45)
			assert(mode=="attack")
			await snapshot("strike%d"%attack)
			if renderer==0:
				press(target())
				assert(mode=="counter")
				step(0.36)
				await snapshot("counter")
				press(pos)
				assert(you==point+1 and blob==0)
			else:
				step(1.8)
				assert(blob==point+1 and you==0)
			if point<9:
				step(0.81)
				assert(mode=="guard")
				step(2.16)
				assert(mode=="windup")
		assert(mode=="result")
		await snapshot("verdict%d"%renderer)
		step(4)
		step(1.2)
		assert(mode=="quiet")
	assert(points()==1)
	buy(skill_at(0))
	generation = 0
	restore()
	assert(memory.victories==1 and memory.losses==1 and mode=="quiet" and points()==0)
	memory.slow = true
	guard_up()
	assert(guard=="parry")
	press(pos)
	assert(you==0 and blob==0)
	step(1.17)
	press(pos)
	assert(you==1)
	step(0.9)
	assert(mode=="windup")
	step(1.35)
	step(1)
	assert(mode=="attack")
	press(target())
	step(2)
	assert(mode=="guard")
	press(Vector2(304,97))
	assert(mode=="toy")
	step(0.36)
	press(pos)
	assert(you==2 and memory.tricked)
	quiet(0)
	for frame in 1800: step(0.03)
	assert(mode=="quiet")
	var passed = verify_contacts() and verify_sweeps() and await verify_sword()
	voice.stop()
	voice.stream = null
	if passed: print("Sword + duel PASS: six pastimes, interrupts, blocks, both outcomes and reload")
	await test_audio.finish(get_tree(),0 if passed else 1)
