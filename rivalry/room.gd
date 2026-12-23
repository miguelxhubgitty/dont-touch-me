extends Node2D

const INK = Color("302c30")
const PAPER = Color("fff7ed")
const WOOD = Color("c69062")
const STEEL = Color("9daebc")
const RED = Color("cf6249")
const HOME = Vector2(225,260)
const SLOTS = [85,225,365]
const PROPS = [Vector2(225,209),Vector2(225,264),Vector2(225,299)]
var checking = OS.get_cmdline_user_args().has("--verify")
var memory = {"stage":0,"wins":[],"laps":0,"real":1,"removed":[],"pokes":0,"muted":false,"slow":false,"away":0,"mod":""}
var clock := 0.0
var phase := 0.0
var mode := "idle"
var pos := HOME
var start := HOME
var goal := HOME
var misses := 0
var drag := -1
var origin := Vector2.ZERO
var offset := Vector2.ZERO
var knocks := 0
var repair := 0.0
var flash := 0.0
var impact := Vector2.ZERO
var settings := false
var audio := {}
var voice := AudioStreamPlayer.new()
var generation := 0
var status := ""
var distracted := 0.0
var save_prefix := "user://rival"
var scale_ui := 1.0
var center := Vector2.ZERO

func _ready():
	if "--guest" in OS.get_cmdline_user_args():
		save_prefix = "res://guest-"
	add_child(voice)
	for cue in ["tap_success","tap_miss","jump_land","box_raise","box_lower","squish","slide","sign_settle"]:
		audio[cue] = AudioStreamWAV.load_from_file(ProjectSettings.globalize_path("res://"+cue+".wav"))
	voice.volume_db = -9
	if checking:
		save_prefix = "res://test-round-"
		verify.call_deferred()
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
	for key in ["stage","real","laps","pokes"]:
		memory[key] = int(memory[key])
	memory.removed = memory.removed.map(func(v): return int(v))
	var away = Time.get_unix_time_from_system()-memory.away
	if generation and away >= 300 and memory.removed.is_empty():
		adapt(away)
	reset_room()

func save():
	generation += 1
	memory.away = Time.get_unix_time_from_system()
	var f = FileAccess.open(save_prefix+"%d.json" % (generation%2),FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"generation":generation,"memory":memory}))
		f.flush()
	if not f or f.get_error()!=OK:
		status = "Cannot save this round"

func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		drag = -1
		offset = Vector2.ZERO
		if is_node_ready():
			save()

func adapt(away):
	var choices = [["right","left"],["feint","guard"],["string","peek"],["repair","guard"],["blink","swap"]][memory.stage]
	var learned = {"rush":"guard","lift":"string","catch":"feint","pull":"repair","observe":"blink","bait":"guard"}
	for tactic in memory.wins:
		if memory.wins.count(tactic)>=3 and learned.get(tactic,"") in choices:
			memory.mod = learned[tactic]
			return
	if away>=14400 or memory.laps>0:
		memory.mod = choices.pick_random()
	elif away>=300:
		memory.mod = choices[0]

func reset_room():
	distracted = 0
	misses = 0
	knocks = 0
	pos = HOME
	if memory.stage==0 and memory.mod in ["left","right"]:
		pos.x += 72 if memory.mod=="right" else -72
	if memory.stage==4:
		pos.x = SLOTS[memory.real]
	drag = -1
	offset = Vector2.ZERO
	if (memory.stage==3 and 2 in memory.removed) or (memory.stage==2 and 3 in memory.removed):
		state("exposed")
		return
	repair = 4 if memory.stage==3 and not memory.removed.is_empty() and 2 not in memory.removed else 0
	misses = 0
	knocks = 0
	drag = -1
	offset = Vector2.ZERO
	state("idle")
	save()

func cue(key,pitch=1.0):
	if not memory.muted:
		voice.stream = audio[key]
		voice.pitch_scale = pitch
		voice.play()

func state(next):
	mode = next
	phase = 0

func win(tactic):
	state("caught")
	cue("tap_success",0.86)
	memory.wins.append(tactic)
	if memory.wins.size()>18:
		memory.wins.pop_front()
	memory.stage = (memory.stage+1)%5
	if memory.stage==0:
		memory.laps += 1
	memory.pokes = 0
	memory.removed = []
	memory.real = randi_range(0,2)
	memory.mod = ""
	adapt(0)
	if memory.stage==1 and memory.wins.count("catch")>=2:
		memory.mod = "feint"
	save()

func dodge():
	start = pos
	goal = Vector2(90 if pos.x>225 else 360,260)
	if memory.mod=="feint" and misses==0:
		goal.x = 126 if goal.x>225 else 324
	misses += 1
	state("coil")
	cue("tap_miss")

func _process(dt):
	if not checking and not settings:
		step(minf(dt,0.09))
	queue_redraw()

func step(dt):
	clock += dt
	distracted = maxf(0,distracted-dt)
	if memory.stage==3 and mode=="idle":
		pos.x = move_toward(pos.x,54 if distracted>0 else 225,450*dt)
	phase += dt
	flash -= dt
	var pace = 1.6 if memory.slow else 1.0
	match mode:
		"caught":
			if phase>0.36:
				state("notebook" if memory.stage==0 else "sulk")
				cue("squish",0.75)
		"sulk","notebook":
			if phase>(2.25 if mode=="notebook" else 0.81):
				reset_room()
		"poke","slap":
			if phase>0.36:
				state("idle")
		"coil":
			if phase>0.24*pace:
				state("hop")
				cue("slide")
		"hop":
			var u = minf(1,phase/(0.42*pace))
			pos = start.lerp(goal,smoothstep(0,1,u))-Vector2(0,sin(u*PI)*(12 if memory.slow else 63))
			if u>=1:
				pos = goal
				state("open")
				cue("jump_land")
		"open":
			if memory.stage!=0 and phase>(0.54+0.18*misses)*pace:
				state("idle")
		"idle":
			if memory.stage==1 and phase>2.7 and memory.mod!="guard":
				state("taunt")
			if memory.stage==2 and phase>(6.3 if memory.mod=="peek" else 4.5):
				state("peek")
		"taunt","peek":
			if phase>1.35*pace:
				state("idle")
		"collapse":
			if phase>0.72:
				state("exposed")
				cue("box_lower")
	if memory.stage==3 and repair>0 and drag<0 and mode=="idle" and distracted<=0:
		repair -= dt
		if repair<=0 and not memory.removed.is_empty():
			memory.removed.pop_back()
			misses += 1
			cue("box_lower")
			save()

func _input(event):
	if event is InputEventMouseButton and event.button_index==1:
		if event.pressed and event.position.distance_to(Vector2(get_viewport_rect().size.x-32,32))<27:
			settings = not settings
			drag = -1
			offset = Vector2.ZERO
			return
		var p = (event.position-center)/scale_ui
		if settings:
			if event.pressed and abs(p.x-225)<129 and abs(p.y-180)<66:
				if p.y<180:
					memory.muted = not memory.muted
					voice.stop()
				else:
					memory.slow = not memory.slow
				save()
			return
		if event.pressed:
			press(p)
		else:
			release_prop(p)
	elif event is InputEventMouseMotion and drag>=0:
		offset = (event.position-center)/scale_ui-origin

func press(p):
	if mode in ["caught","sulk","notebook","collapse"]:
		return
	impact = p
	flash = 0.27
	var hit = ((p-pos)/Vector2(58,51)).length()<=1
	match memory.stage:
		0,1:
			if mode=="coil" and memory.stage==1:
				state("slap")
				cue("squish")
			elif mode in ["coil","hop","slap"]:
				cue("tap_miss")
			elif hit and memory.stage==0 and memory.pokes<4:
				memory.pokes += 1
				state("poke")
				cue("tap_success",1.2-memory.pokes*0.09)
				save()
			elif hit and mode in ["open","taunt"]:
				win("bait" if mode=="taunt" else "catch")
			elif hit and misses>=3:
				win("rush")
			elif hit:
				dodge()
			elif memory.stage==1 and abs(p.x-pos.x)<100 and abs(p.y-pos.y)<72:
				dodge()
			else:
				cue("tap_miss")
		2:
			if mode=="exposed" or (mode=="peek" and p.y>245):
				if hit:
					win("lift" if mode=="exposed" else "bait")
			elif Rect2(142,156,198,149).has_point(p):
				drag = 3
				origin = p
				cue("sign_settle",1.45)
		3:
			if mode=="exposed" or (pos.x<102 and p.x<107) or (0 in memory.removed and p.y<244) or (1 in memory.removed and p.y>245):
				if hit:
					win("bait" if pos.x<102 else "pull")
					return
			if p.distance_to(Vector2(52,315))<41:
				distracted = 1.08 if memory.mod=="guard" else 1.8
				cue("sign_settle")
				return
			for i in [2,1,0]:
				if i not in memory.removed and abs(p.x-225)<124 and abs(p.y-PROPS[i].y)<32:
					origin = p
					drag = i
					cue("box_raise")
					return
		4:
			for i in 3:
				if i not in memory.removed and (p-Vector2(SLOTS[i],260)).length()<58:
					if i==memory.real:
						win("observe" if memory.removed.is_empty() else "rush")
					else:
						memory.removed.append(i)
						state("taunt")
						cue("squish")
						save()
					return

func release_prop(p):
	if drag<0:
		return
	var d = p-origin
	if drag==3:
		if memory.mod=="string" and knocks==0 and d.length()>36:
			knocks = 1
			cue("slide")
		elif d.y < -45 or abs(d.x)>54:
			memory.removed.append(3)
			save()
			state("exposed")
			cue("box_raise")
		else:
			knocks += 1
			if knocks>=3:
				state("peek")
	elif d.length()>45:
		memory.removed.append(drag)
		if drag==2:
			state("collapse")
			cue("slide")
		else:
			repair = (1.35 if memory.mod=="repair" else 2.7)+misses
		save()
	drag = -1
	offset = Vector2.ZERO

func oval(p,r,c):
	var points = PackedVector2Array()
	for i in 36:
		points.append(p+Vector2.RIGHT.rotated(TAU*i/36)*r)
	draw_colored_polygon(points,c)

func box(p,s,c,r=12):
	var style = StyleBoxFlat.new()
	style.bg_color = c
	style.set_corner_radius_all(r)
	style.set_border_width_all(3)
	style.border_color = INK
	draw_style_box(style,Rect2(p-s/2,s))

func label(p,s):
	draw_string(ThemeDB.fallback_font,p-Vector2(120,0),s,HORIZONTAL_ALIGNMENT_CENTER,240,18,INK)

func blob(at,fake=-1):
	var real = fake<0
	var bounce = sin(clock*3)*2 if real else 0.0
	var eyes = 1.0
	var lean = 0.0
	var look = Vector2.ZERO
	var smug = false
	var angry = false
	if real:
		if fmod(clock,3.6)<0.14:
			eyes = 0.09
		match mode:
			"poke","caught":
				bounce = -21*cos(phase*20)*maxf(0,1-phase*2.8)
				eyes = 1.45 if memory.pokes<2 else 0.36
			"coil":
				bounce = -15
				look.x = sign(goal.x-at.x)*11
				if memory.mod=="feint" and misses==1:
					look.x *= -1
			"hop":
				bounce = 7
			"open":
				bounce = -12*maxf(0,1-phase*6)
				smug = phase>0.33
			"taunt":
				smug = true
				lean = sin(phase*12)*8
				bounce = abs(sin(phase*9))*8
			"sulk","notebook":
				bounce = -17*minf(1,phase*4)
				angry = true
				lean = sin(phase*36)*2
			"idle":
				angry = memory.stage==0 and memory.pokes>=2
				if memory.stage==0 and memory.pokes==4:
					bounce = -10
				if memory.stage==4:
					look.x = sin(clock*2)*6
					if fmod(clock,4)>3:
						lean = sin(clock*26)*3
		if drag==3:
			bounce += clampf(-offset.y*0.36,0,24)
	elif fake==0 or memory.mod=="blink":
		eyes = 0.09 if fmod(clock,1.8)<0.12 else 1
	if not real and memory.mod=="swap":
		lean = sin(clock*2)*3
	var head = at+Vector2(lean,-bounce)
	oval(Vector2(at.x,310),Vector2(62,9),Color(0.22,0.12,0.07,0.12))
	var points = PackedVector2Array()
	for i in 64:
		var a = TAU*i/64
		var y = sin(a)
		points.append(at+Vector2(lean+cos(a)*(53-bounce*0.37)*(1+y*0.23),y*(44+bounce/2)-bounce/2+3))
	draw_colored_polygon(points,INK if real else Color("393438"))
	for side in [-1,1]:
		var eye = head+Vector2(side*17,-6)+look
		if smug:
			draw_arc(eye,6,PI,TAU,12,PAPER,4,true)
		else:
			oval(eye,Vector2(5.6,10*eyes),PAPER)
			if angry:
				draw_line(eye+Vector2(-side*8,-4),eye+Vector2(side*8,-12),INK,5)
	if fake==2 or fake==1:
		draw_line(at+Vector2(25,28),at+Vector2(34,17),WOOD,2)
	if mode=="slap" and real:
		var hand = at.lerp(impact,sin(phase*8.7))
		draw_line(at,hand,INK,15,true)
		oval(hand,Vector2(17,12),INK)

func pot(p):
	box(p+Vector2(82,-9),Vector2(54,16),WOOD,7)
	box(p,Vector2(148,106),STEEL,22)
	box(p+Vector2(0,47),Vector2(158,16),Color("ccd6db"),7)
	draw_line(p+Vector2(-51,-31),p+Vector2(-51,26),PAPER,6,true)
	draw_line(p+Vector2(-37,-34),p+Vector2(-37,-12),PAPER,3,true)

func _draw():
	var screen = get_viewport_rect().size
	scale_ui = minf(screen.x/450,(screen.y-54)/360)
	center = screen/2-Vector2(225,194)*scale_ui
	draw_rect(Rect2(Vector2.ZERO,screen),PAPER)
	var boundary = center.y+scale_ui*229
	draw_rect(Rect2(0,boundary,screen.x,screen.y),Color("edddcc"))
	draw_line(Vector2(0,boundary),Vector2(screen.x,boundary),Color("dac5b1"),3)
	for i in [-1,0,1]:
		draw_circle(Vector2(screen.x-32+i*8,32),2.5,INK)
	draw_set_transform(center,0,Vector2.ONE*scale_ui)
	if mode in ["caught","sulk","notebook"]:
		blob(pos)
		if mode=="caught":
			for i in 7:
				var ray = Vector2.UP.rotated((i-3)*0.45)
				draw_line(pos+ray*66,pos+ray*(72+phase*81),RED,4,true)
		elif mode=="notebook":
			box(pos+Vector2(0,28),Vector2(81,54),PAPER,5)
			for i in 3:
				draw_line(pos+Vector2(-26,17+i*10),pos+Vector2(12,17+i*10),WOOD,2)
			var pencil = pos+Vector2(sin(phase*18)*15,24)
			draw_line(pencil,pencil+Vector2(33,-42),RED,6,true)
		elif memory.stage==3:
			pot(Vector2(118,278+sin(phase*12)*6))
		elif memory.stage==4:
			box(Vector2(225,308),Vector2(243,25),WOOD)
		elif memory.stage==2:
			draw_arc(pos+Vector2(0,-63),12,PI,TAU,12,RED,4)
	elif memory.stage==4:
		for i in 3:
			var at = Vector2(SLOTS[i],260)
			if i in memory.removed:
				oval(at+Vector2(0,45),Vector2(54,7),INK)
			else:
				blob(at,-1 if i==memory.real else i)
	else:
		blob(pos)
		if memory.stage==2:
			var hat = Vector2(225,244)
			if mode=="exposed":
				hat = Vector2(89,152)
			elif drag==3:
				hat += offset.limit_length(135)
			elif mode=="peek":
				hat.y -= 59
			else:
				hat.x += maxf(flash,0)*sin(clock*81)*18
				if memory.mod=="string" and knocks==0:
					for side in [-1,1]:
						draw_line(hat+Vector2(side*60,0),hat+Vector2(side*102,72),RED,5)
			pot(hat)
		if memory.stage==3:
			if mode=="idle" and pos.x==225 and 0 not in memory.removed:
				for side in [-1,1]:
					oval(Vector2(225+side*16,178+sin(clock*3)*3),Vector2(11,16),INK)
					oval(Vector2(225+side*16,174+sin(clock*3)*3),Vector2(5,8),PAPER)
			box(Vector2(72,308),Vector2(54,9),WOOD)
			box(Vector2(46,316),Vector2(65,36),STEEL)
			box(Vector2(46,300),Vector2(72,9),PAPER)
			for i in 3:
				if i in memory.removed:
					continue
				var board = PROPS[i]+(offset if drag==i else Vector2.ZERO)
				if mode in ["collapse","exposed"]:
					board.x += (-171 if i==0 else 171)*minf(1,phase*2 if mode=="collapse" else 1)
					board.y = lerpf(board.y,320,minf(1,phase*2 if mode=="collapse" else 1))
				box(board,Vector2(235,36 if i==2 else 58),[WOOD,Color("a6b7a4"),Color("a77755")][i])
				for side in [-1,1]:
					draw_circle(board+Vector2(side*96,0),4,INK)
				if i==2:
					for j in [-1,1]:
						draw_line(board+Vector2(0,7),board+Vector2(j*9,-4),PAPER,3)
	if flash>0:
		draw_arc(impact,27-flash*54,0,TAU,36,Color(0.78,0.33,0.21,flash*3),3,true)
	if settings:
		box(Vector2(225,180),Vector2(270,144),PAPER,24)
		label(Vector2(225,153),"Sound off" if memory.muted else "Sound on")
		label(Vector2(225,221),"Slower play" if memory.slow else "Normal speed")
	if status:
		label(Vector2(225,90),status)

func verify():
	reset_room()
	for round_id in 2:
		for stage in 5:
			assert(memory.stage==stage)
			await get_tree().process_frame
			if DisplayServer.get_name()!="headless":
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("res://view%d.png"%stage)
			match stage:
				0,1:
					if stage==0:
						for i in 4:
							press(pos)
							step(0.4)
					press(pos)
					assert(mode=="coil")
					step(0.4)
					step(0.8)
					assert(mode=="open")
					press(pos)
				2:
					for i in 2:
						if mode!="exposed":
							press(HOME)
							release_prop(HOME-Vector2(0,90))
					reset_room()
					assert(mode=="exposed")
					press(pos)
				3:
					press(PROPS[2])
					release_prop(PROPS[2]+Vector2(90,0))
					assert(mode=="collapse")
					step(1)
					reset_room()
					assert(mode=="exposed")
					press(pos)
				4:
					press(Vector2(SLOTS[(memory.real+1)%3],260))
					assert(memory.removed.size()==1)
					press(pos)
			assert(mode=="caught")
			step(0.54)
			step(3)
	assert(memory.laps==2)
	memory.laps = -1
	generation = 0
	restore()
	assert(memory.laps==2 and memory.wins.size()==10)
	memory.stage = 2
	memory.wins.append("lift")
	adapt(300)
	assert(memory.mod=="string")
	memory.stage = 0
	press(HOME)
	memory.stage = 1
	reset_room()
	press(pos)
	press(pos)
	assert(mode=="slap")
	memory.stage = 3
	reset_room()
	press(Vector2(52,315))
	step(0.54)
	press(pos)
	assert(mode=="caught")
	voice.stop()
	voice.stream = null
	await get_tree().create_timer(0.3).timeout
	print("Rivalry PASS: two complete cycles")
	get_tree().quit()
